extends RefCounted

## Single entry point for every interaction with the shipth.is API.
## Turns HTTP requests into transparent, semantic methods and normalizes
## their outcomes into one result shape. All HTTP work is delegated to
## STHttpClient (res://addons/shipthis-v2/utils/http_client.gd); an optional
## ctx is forwarded only to honour cancellation.

const STAuth = preload("res://addons/shipthis-v2/services/auth.gd")
const STHttpClient = preload("res://addons/shipthis-v2/utils/http_client.gd")


var _client := STHttpClient.new()


## Every method returns:
##   {ok: bool, error: Error, code: int, data: Variant, message: String}
## `data` is the parsed JSON body on success, `message` is a human-readable
## description of the failure (or success) for logging.
static func _result(ok: bool, error: Error, code: int, data: Variant, message: String) -> Dictionary:
	return {"ok": ok, "error": error, "code": code, "data": data, "message": message}


## Requests an upload ticket for a project.
## Returns data: {id, url}.
func get_upload_ticket(project_id: String, ctx = null) -> Dictionary:
	var token := STAuth.get_token()
	if token.is_empty():
		return _result(false, ERR_INVALID_PARAMETER, 0, {},
			"Not logged in to ShipThis: run `shipthis login` first")
	if project_id.is_empty():
		return _result(false, ERR_INVALID_PARAMETER, 0, {},
			"No project id found in shipthis.json")
	return await _request("/upload/%s/url" % project_id, HTTPClient.METHOD_POST,
		"{}", ctx, true)


## Starts a cloud build for an uploaded ticket.
## Returns data: Array of jobs.
func start_job(ticket_id: String, options: Dictionary, ctx = null) -> Dictionary:
	if ticket_id.is_empty():
		return _result(false, ERR_INVALID_PARAMETER, 0, [],
			"No upload ticket: cannot start the build")
	var token := STAuth.get_token()
	if token.is_empty():
		return _result(false, ERR_INVALID_PARAMETER, 0, [],
			"Not logged in to ShipThis: run `shipthis login` first")
	return await _request("/upload/start/%s" % ticket_id, HTTPClient.METHOD_POST,
		JSON.stringify(options), ctx, true)


## Uploads the raw zip bytes to the signed upload URL. The signed URL is the
## credential, so no Authorization header is sent here. `content` is kept as
## PackedByteArray all the way through (request_binary) to avoid corruption.
func upload_zip(upload_url: String, content: PackedByteArray, ctx = null) -> Dictionary:
	var result: Dictionary = await _client.request_binary(upload_url,
		HTTPClient.METHOD_PUT, _zip_headers(content), content, ctx)

	var err := int(result.get("error", FAILED)) as Error
	var code := int(result.get("code", 0))
	var cancelled := ctx != null and bool(ctx.cancelled)
	if cancelled:
		return _result(false, FAILED, code, null, "Cancelled")
	if err != OK:
		return _result(false, err if err != FAILED else ERR_CANT_CONNECT, code, null,
			"Upload failed: %s" % error_string(err))
	if not is_success(code):
		var text := _body_text(result.get("body", PackedByteArray()))
		return _result(false, ERR_QUERY_FAILED, code, null,
			"Upload failed (HTTP %d): %s" % [code, _upload_error_message(text)])
	return _result(true, OK, code, null, "Upload complete")


## Fetches a page of existing log entries for a job. Used before subscribing
## to the live log socket so entries emitted before we connected are not lost.
## Returns data: {data: Array of log entries, nextCursor: String}.
func get_job_logs(project_id: String, job_id: String, ctx = null, page_size := 100, cursor := "") -> Dictionary:
	if project_id.is_empty() or job_id.is_empty():
		return _result(false, ERR_INVALID_PARAMETER, 0, {},
			"Missing project or job id: cannot fetch logs")
	var path := "/projects/%s/jobs/%s/logs/?pageSize=%d" % [project_id, job_id, page_size]
	if not cursor.is_empty():
		path += "&cursor=%s" % cursor
	return await _request(path, HTTPClient.METHOD_GET, "", ctx, true)


## Fetches a single job's current state. A status fallback for the case where
## a job:updated websocket event arrives before we subscribe (or is missed).
func get_job(project_id: String, job_id: String, ctx = null) -> Dictionary:
	if project_id.is_empty() or job_id.is_empty():
		return _result(false, ERR_INVALID_PARAMETER, 0, {},
			"Missing project or job id: cannot fetch job")
	return await _request("/projects/%s/jobs/%s" % [project_id, job_id],
		HTTPClient.METHOD_GET, "", ctx, true)


## Low-level passthrough for future endpoints. Uses the same auth/JSON
## handling as the semantic methods above.
func post(path: String, body: Dictionary = {}, ctx = null) -> Dictionary:
	return await _request(path, HTTPClient.METHOD_POST, JSON.stringify(body), ctx, true)


## Shared request implementation for JSON endpoints. Builds the URL, headers
## and parses the response; normalizes every outcome into the common result.
func _request(path: String, method: int, body: String, ctx = null, use_auth := true) -> Dictionary:
	var url := "%s%s" % [STAuth.get_api_url(), path]
	var headers := PackedStringArray(["Content-Type: application/json"])
	if use_auth:
		headers.append("Authorization: Bearer %s" % STAuth.get_token())

	var result: Dictionary = await _client.request(url, method, headers, body, ctx)

	var cancelled := ctx != null and bool(ctx.cancelled)
	if cancelled:
		return _result(false, FAILED, 0, null, "Cancelled")

	var err := int(result.get("error", FAILED)) as Error
	var code := int(result.get("code", 0))
	if err != OK:
		return _result(false, err if err != FAILED else ERR_CANT_CONNECT, code, null,
			error_string(err))

	var text := _body_text(result.get("body", ""))
	if not is_success(code):
		return _result(false, ERR_QUERY_FAILED, code, null, _error_message(text))

	var json := JSON.new()
	if json.parse(text) != OK or (not json.data is Dictionary and not json.data is Array):
		return _result(false, ERR_INVALID_DATA, code, null,
			"Invalid response from server")
	return _result(true, OK, code, json.data, "")


static func _zip_headers(content: PackedByteArray) -> PackedStringArray:
	return PackedStringArray([
		"Content-Type: application/zip",
		"Content-Length: %d" % content.size(),
	])


static func _body_text(body: Variant) -> String:
	if body is PackedByteArray:
		return (body as PackedByteArray).get_string_from_utf8()
	return str(body)


static func is_success(code: int) -> bool:
	return code >= 200 and code < 300


## Pull a human-readable message out of a JSON API error body when possible.
static func _error_message(body: String) -> String:
	if body.is_empty():
		return "no response body"
	var json := JSON.new()
	if json.parse(body) != OK:
		return body.substr(0, 200)
	var parsed: Variant = json.data
	if parsed is Dictionary and (parsed as Dictionary).has("error"):
		return str((parsed as Dictionary).get("error"))
	return body.substr(0, 200)


## S3/Spaces send a small XML body on failed uploads. Pull <Code>/<Message>
## out so the log says why the upload was rejected instead of just "400".
static func _upload_error_message(body: String) -> String:
	if body.is_empty():
		return "no response body"
	var code := _xml_tag(body, "Code")
	var message := _xml_tag(body, "Message")
	var detail := ""
	if not code.is_empty():
		detail = code
	if not message.is_empty():
		detail = "%s - %s" % [detail, message] if not detail.is_empty() else message
	return detail if not detail.is_empty() else body.substr(0, 200)


static func _xml_tag(body: String, tag: String) -> String:
	var regex := RegEx.new()
	regex.compile("<%s>([^<]+)</%s>" % [tag, tag])
	var match_result := regex.search(body)
	return match_result.get_string(1) if match_result != null else ""
