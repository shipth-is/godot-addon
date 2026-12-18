extends RefCounted

## Small async HTTP helper built on HTTPClient. It yields to the main loop
## between polls in the editor and keeps polling synchronously in headless
## mode (where no frames are pumped). No dependency on the ship job: an
## optional ctx is used only to honour cancellation.

const STUrl := preload("res://addons/shipthis-v2/utils/url.gd")

const TIMEOUT_SECONDS := 30.0
const POLL_INTERVAL_MSEC := 10


## Performs a request and returns {error, code, body}.
## `ctx` is optional; pass an STShipContext only to honour cancellation.
func request(url: String, method := HTTPClient.METHOD_GET, headers := PackedStringArray(), body := "", ctx = null) -> Dictionary:
	var parsed := STUrl.new(url)
	if parsed.domain.is_empty():
		return {"error": ERR_INVALID_PARAMETER, "code": 0, "body": ""}

	var use_tls := parsed.scheme == "https"
	var port := parsed.port.to_int()
	if port <= 0:
		port = 443 if use_tls else 80

	var path := parsed.path if not parsed.path.is_empty() else "/"
	if not parsed.query.is_empty():
		path += "?" + parsed.query_string

	var client := HTTPClient.new()
	var err := OK
	if use_tls:
		err = client.connect_to_host(parsed.domain, port, TLSOptions.client(null))
	else:
		err = client.connect_to_host(parsed.domain, port)
	if err != OK:
		return {"error": ERR_CANT_CONNECT, "code": 0, "body": ""}

	var start := Time.get_ticks_msec()

	# Wait for the connection / TLS handshake.
	while client.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
		if _cancelled(ctx) or _timed_out(start):
			return {"error": ERR_TIMEOUT if _timed_out(start) else FAILED, "code": 0, "body": ""}
		client.poll()
		await _yield(ctx)

	if client.get_status() != HTTPClient.STATUS_CONNECTED:
		return {"error": ERR_CANT_CONNECT, "code": 0, "body": ""}

	err = client.request(method, path, PackedStringArray(headers), body)
	if err != OK:
		return {"error": ERR_CONNECTION_ERROR, "code": 0, "body": ""}

	# Wait for the response headers.
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		if _cancelled(ctx) or _timed_out(start):
			return {"error": ERR_TIMEOUT if _timed_out(start) else FAILED, "code": 0, "body": ""}
		client.poll()
		await _yield(ctx)

	if not client.has_response():
		return {"error": ERR_QUERY_FAILED, "code": 0, "body": ""}

	var code := client.get_response_code()
	var response_body := ""

	# Drain the response body, if any.
	if client.get_status() == HTTPClient.STATUS_BODY:
		while client.get_status() == HTTPClient.STATUS_BODY:
			if _cancelled(ctx) or _timed_out(start):
				return {"error": ERR_TIMEOUT if _timed_out(start) else FAILED, "code": code, "body": response_body}
			var chunk: Variant = client.read_response_body_chunk()
			if chunk is PackedByteArray:
				response_body += (chunk as PackedByteArray).get_string_from_utf8()
			client.poll()
			await _yield(ctx)

	client.close()
	return {"error": OK, "code": code, "body": response_body}


static func _cancelled(ctx) -> bool:
	if ctx == null:
		return false
	return bool(ctx.cancelled)


static func _timed_out(start_ms: int) -> bool:
	return Time.get_ticks_msec() - start_ms >= TIMEOUT_SECONDS * 1000.0


## Yield a frame so the UI can repaint, unless there is no UI to repaint
## (headless exports and unit tests), in which case keep polling synchronously.
## Deliberately independent of the ship job/context.
func _yield(_ctx = null) -> void:
	if DisplayServer.get_name() == "headless":
		OS.delay_msec(POLL_INTERVAL_MSEC)
	else:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			await tree.process_frame
