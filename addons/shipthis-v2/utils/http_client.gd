extends RefCounted

## Small async HTTP helper built on HTTPClient. It yields to the main loop
## between polls in the editor and keeps polling synchronously in headless
## mode (where no frames are pumped). No dependency on the ship job: an
## optional ctx is used only to honour cancellation.

const STSettings := preload("res://addons/shipthis-v2/settings.gd")
const STUrl := preload("res://addons/shipthis-v2/utils/url.gd")

const TIMEOUT_SECONDS := 30.0
const POLL_INTERVAL_MSEC := 10


## Performs a request and returns {error, code, body}, with body as a String.
## `ctx` is optional; pass an STShipContext only to honour cancellation.
func request(url: String, method := HTTPClient.METHOD_GET, headers := PackedStringArray(), body := "", ctx = null) -> Dictionary:
	var result: Dictionary = await _request_bytes(url, method, headers, body.to_utf8_buffer(), ctx)
	var raw: Variant = result.get("body", PackedByteArray())
	if raw is PackedByteArray:
		result["body"] = (raw as PackedByteArray).get_string_from_utf8()
	else:
		result["body"] = str(raw)
	return result


## Performs a request with a raw byte body and returns {error, code, body},
## with both the request and response bodies kept as PackedByteArray. Use this
## for binary payloads such as zip uploads, where a UTF-8 String would corrupt
## the data. `ctx` is optional; pass an STShipContext only to honour cancellation.
func request_binary(url: String, method := HTTPClient.METHOD_PUT, headers := PackedStringArray(), body := PackedByteArray(), ctx = null) -> Dictionary:
	return await _request_bytes(url, method, headers, body, ctx)


## Shared request implementation. Always yields {error, code, body}, where
## `body` is a PackedByteArray. The public wrappers turn it into the type a
## caller expects.
func _request_bytes(url: String, method: int, headers: PackedStringArray, body: PackedByteArray, ctx = null) -> Dictionary:
	var parsed := STUrl.new(url)
	if parsed.domain.is_empty():
		return {"error": ERR_INVALID_PARAMETER, "code": 0, "body": PackedByteArray()}

	var use_tls := parsed.scheme == "https"

	var path := parsed.path if not parsed.path.is_empty() else "/"
	if not parsed.query.is_empty():
		path += "?" + parsed.query_string

	var client := HTTPClient.new()
	var err := OK
	if use_tls:
		err = client.connect_to_host(parsed.domain, -1, TLSOptions.client(null))
	else:
		err = client.connect_to_host(parsed.domain, -1)
	if err != OK:
		return {"error": ERR_CANT_CONNECT, "code": 0, "body": PackedByteArray()}

	var start := Time.get_ticks_msec()

	# Wait for the connection / TLS handshake.
	while client.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
		if _cancelled(ctx) or _timed_out(start):
			return {"error": ERR_TIMEOUT if _timed_out(start) else FAILED, "code": 0, "body": PackedByteArray()}
		client.poll()
		await _yield()

	if client.get_status() != HTTPClient.STATUS_CONNECTED:
		return {"error": ERR_CANT_CONNECT, "code": 0, "body": PackedByteArray()}

	# request_raw sends the body byte-for-byte; request() only accepts a String,
	# which would corrupt a binary payload such as a zip.
	err = client.request_raw(method, path, PackedStringArray(headers), body)
	if err != OK:
		return {"error": ERR_CONNECTION_ERROR, "code": 0, "body": PackedByteArray()}

	# Wait for the response headers.
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		if _cancelled(ctx) or _timed_out(start):
			return {"error": ERR_TIMEOUT if _timed_out(start) else FAILED, "code": 0, "body": PackedByteArray()}
		client.poll()
		await _yield()

	if not client.has_response():
		return {"error": ERR_QUERY_FAILED, "code": 0, "body": PackedByteArray()}

	var code := client.get_response_code()
	var response_body := PackedByteArray()

	# Drain the response body, if any.
	if client.get_status() == HTTPClient.STATUS_BODY:
		while client.get_status() == HTTPClient.STATUS_BODY:
			if _cancelled(ctx) or _timed_out(start):
				return {"error": ERR_TIMEOUT if _timed_out(start) else FAILED, "code": code, "body": response_body}
			var chunk: Variant = client.read_response_body_chunk()
			if chunk is PackedByteArray:
				response_body.append_array(chunk as PackedByteArray)
			client.poll()
			await _yield()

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
func _yield() -> void:
	if STSettings.is_headless:
		OS.delay_msec(POLL_INTERVAL_MSEC)
	else:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			await tree.process_frame
