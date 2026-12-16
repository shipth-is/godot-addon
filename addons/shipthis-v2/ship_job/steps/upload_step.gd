@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Uploads the zip produced by ZipStep. With an injected upload_url it streams
## a raw HTTP PUT over StreamPeerTCP/StreamPeerTLS so progress is byte-accurate
## and the zip never has to be buffered in memory. Without one it simulates
## progress so the mock export flow still completes end to end.

const CHUNK_SIZE := 65536  # 64KB chunks
const PROGRESS_THROTTLE_MS := 100  # Max 10 progress updates per second
const TIMEOUT_SECONDS := 30.0

var _tcp: StreamPeerTCP
var _tls: StreamPeerTLS
var _stream: StreamPeer
var _cancelled := false


func _init() -> void:
	self.label = "Uploading to server"
	self.weight = 0.7


func run(ctx: STShipContext) -> Error:
	var url := ctx.upload_url
	if url.is_empty():
		url = str(ctx.config.get("upload_url", ""))
	if url.is_empty():
		self.logged.emit(STPlugin.LogLevel.DEBUG, "No upload_url configured - simulating upload")
		await _mock_upload(ctx)
		return OK

	var parts := _parse_url(url)
	if parts.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "Invalid upload URL: %s" % url)
		return ERR_INVALID_PARAMETER
	if ctx.cancelled:
		return FAILED

	var file := FileAccess.open(ctx.zip_path, FileAccess.READ)
	if file == null:
		self.logged.emit(STPlugin.LogLevel.ERROR, "Missing zip: %s, this is probably not your fault, rather a bug on the ShipThis Addon, please open an bug report https://github.com/shipth-is/godot-addon/issues/new" % ctx.zip_path)
		return ERR_FILE_NOT_FOUND
	var total_bytes := file.get_length()

	var start_time := Time.get_ticks_msec()
	self.progressed.emit(0.0)
	self.logged.emit(STPlugin.LogLevel.INFO, "Uploading %d bytes to %s" % [total_bytes, url])

	_cancelled = false
	var result: Dictionary = await _upload(file, parts, total_bytes, ctx)
	file.close()
	_close_stream()

	var err := int(result.get("error", FAILED)) as Error
	var code := int(result.get("code", 0))
	if err != OK:
		if _cancelled or ctx.cancelled:
			self.logged.emit(STPlugin.LogLevel.INFO, "Upload cancelled")
		elif code > 0:
			self.logged.emit(STPlugin.LogLevel.INFO, "Upload failed (HTTP %d)" % code)
		else:
			self.logged.emit(STPlugin.LogLevel.INFO, "Upload failed: %s" % error_string(err))
		return err

	self.progressed.emit(1.0)
	var elapsed := (Time.get_ticks_msec() - start_time) / 1000.0
	var sent_bytes := int(result.get("sent_bytes", 0))
	var speed_mbps := 0.0 if elapsed < 0.001 else float(sent_bytes) / elapsed / 1024.0 / 1024.0
	self.logged.emit(STPlugin.LogLevel.INFO, "Upload finished (HTTP %d, %.1f MB/s)" % [code, speed_mbps])
	return OK


func cancel() -> void:
	_cancelled = true
	_close_stream()


static func is_success(code: int) -> bool:
	return code >= 200 and code < 300


## Streams the file to the endpoint and waits for the response status line.
## Always returns a Dictionary: error, code, sent_bytes.
func _upload(file: FileAccess, parts: Dictionary, total_bytes: int, ctx: STShipContext) -> Dictionary:
	var err := await _connect(parts)
	if err != OK:
		return {"error": err, "code": 0, "sent_bytes": 0}

	err = _send_headers(parts, total_bytes)
	if err != OK:
		return {"error": err, "code": 0, "sent_bytes": 0}

	var sent_bytes := 0
	var last_progress_time := 0
	var upload_start := Time.get_ticks_msec()

	while sent_bytes < total_bytes:
		if _cancelled or ctx.cancelled:
			return {"error": FAILED, "code": 0, "sent_bytes": sent_bytes}
		if _timed_out(upload_start):
			return {"error": ERR_TIMEOUT, "code": 0, "sent_bytes": sent_bytes}

		var stream := _stream
		if stream == null:
			return {"error": FAILED, "code": 0, "sent_bytes": sent_bytes}
		if _tls != null:
			_tls.poll()

		var chunk := file.get_buffer(mini(CHUNK_SIZE, total_bytes - sent_bytes))
		if chunk.is_empty():
			break

		var written_result := stream.put_partial_data(chunk)
		if written_result[0] != OK:
			return {"error": ERR_CONNECTION_ERROR, "code": 0, "sent_bytes": sent_bytes}

		var bytes_written := int(written_result[1])
		sent_bytes += bytes_written
		if bytes_written < chunk.size():
			file.seek(file.get_position() - (chunk.size() - bytes_written))

		var now := Time.get_ticks_msec()
		if now - last_progress_time >= PROGRESS_THROTTLE_MS:
			last_progress_time = now
			var fraction := float(sent_bytes) / float(total_bytes) if total_bytes > 0 else 1.0
			# Hold back the last fraction until the server confirms the upload.
			self.progressed.emit(clampf(fraction, 0.0, 0.99))
			await self.yield_frame()  # Let the UI repaint and cancellation run.

	var code := await _read_status_code()
	return {
		"error": OK if is_success(code) else ERR_QUERY_FAILED,
		"code": code,
		"sent_bytes": sent_bytes,
	}


## Opens the TCP connection and, for HTTPS, completes the TLS handshake.
## Polls without blocking so the caller can keep yielding to the main loop.
func _connect(parts: Dictionary) -> Error:
	if _cancelled:
		return FAILED

	var start := Time.get_ticks_msec()
	_tcp = StreamPeerTCP.new()
	var err := _tcp.connect_to_host(str(parts.host), int(parts.port))
	if err != OK:
		return ERR_CANT_CONNECT

	while _tcp.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		if _cancelled:
			return FAILED
		if _timed_out(start):
			return ERR_TIMEOUT
		_tcp.poll()
		await self.yield_frame()

	if _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return ERR_CANT_CONNECT

	_stream = _tcp
	if bool(parts.is_https):
		_tls = StreamPeerTLS.new()
		err = _tls.connect_to_stream(_tcp, str(parts.host))
		if err != OK:
			return ERR_CONNECTION_ERROR

		while _tls.get_status() == StreamPeerTLS.STATUS_HANDSHAKING:
			if _cancelled:
				return FAILED
			if _timed_out(start):
				return ERR_TIMEOUT
			_tls.poll()
			await self.yield_frame()

		if _tls.get_status() != StreamPeerTLS.STATUS_CONNECTED:
			return ERR_CONNECTION_ERROR
		_stream = _tls

	return OK


func _send_headers(parts: Dictionary, total_bytes: int) -> Error:
	var host := str(parts.host)
	var port := int(parts.port)
	if port != (443 if bool(parts.is_https) else 80):
		host += ":%d" % port

	var headers := "PUT %s HTTP/1.1\r\n" % str(parts.path)
	headers += "Host: %s\r\n" % host
	headers += "Content-Type: application/octet-stream\r\n"
	headers += "Content-Length: %d\r\n" % total_bytes
	headers += "Connection: close\r\n"
	headers += "\r\n"

	if _stream == null:
		return FAILED
	return _stream.put_data(headers.to_utf8_buffer())


## Only the status line is needed, so stop as soon as the headers arrive.
func _read_status_code() -> int:
	var response := PackedByteArray()
	var start := Time.get_ticks_msec()

	while not _timed_out(start):
		if _cancelled:
			return 0
		var stream := _stream
		if stream == null:
			return 0
		if _tls != null:
			_tls.poll()

		var available := stream.get_available_bytes()
		if available > 0:
			var chunk := stream.get_data(available)
			if chunk[0] == OK:
				response.append_array(chunk[1])
			if _find_header_end(response) != -1:
				break
		elif _tcp != null and (_tcp.get_status() == StreamPeerTCP.STATUS_NONE or _tcp.get_status() == StreamPeerTCP.STATUS_ERROR):
			break

		await self.yield_frame()

	var text := response.get_string_from_ascii()
	var header_end := text.find("\r\n\r\n")
	if header_end == -1:
		return 0
	var status_line := text.substr(0, header_end).split("\r\n")[0]
	var fields := status_line.split(" ", false)
	if fields.size() < 2:
		return 0
	return str(fields[1]).to_int()


func _close_stream() -> void:
	if _tls != null:
		_tls.disconnect_from_host()
	if _tcp != null:
		_tcp.disconnect_from_host()


static func _timed_out(start_ms: int) -> bool:
	return Time.get_ticks_msec() - start_ms >= TIMEOUT_SECONDS * 1000.0


static func _find_header_end(data: PackedByteArray) -> int:
	return data.get_string_from_ascii().find("\r\n\r\n")


## Parses a URL into its components.
## Returns: {host, port, path, is_https} or empty dict on error.
static func _parse_url(url: String) -> Dictionary:
	var is_https := url.begins_with("https://")
	var is_http := url.begins_with("http://")
	if not is_https and not is_http:
		return {}

	var remainder := url.substr(8 if is_https else 7)
	var path_start := remainder.find("/")
	var host_port: String
	var path: String
	if path_start == -1:
		host_port = remainder
		path = "/"
	else:
		host_port = remainder.substr(0, path_start)
		path = remainder.substr(path_start)

	var port_start := host_port.rfind(":")
	var host: String
	var port: int
	if port_start == -1:
		host = host_port
		port = 443 if is_https else 80
	else:
		host = host_port.substr(0, port_start)
		port = host_port.substr(port_start + 1).to_int()

	if host.is_empty() or port <= 0:
		return {}
	return {
		"host": host,
		"port": port,
		"path": path,
		"is_https": is_https,
	}


func _mock_upload(ctx: STShipContext) -> void:
	for fraction in [0.25, 0.5, 0.75, 1.0]:
		if ctx.cancelled:
			return
		self.progressed.emit(fraction)
		await self.yield_frame()
