extends RefCounted

const STApi = preload("res://addons/shipthis-v2/services/api.gd")


static func result_has_expected_shape(ctx: TestRunnerContext) -> void:
	var r := STApi._result(true, OK, 200, {"id": "1"}, "ok")
	ctx.expect(r.get("ok"), true)
	ctx.expect(r.get("error"), OK)
	ctx.expect(r.get("code"), 200)
	ctx.expect(r.get("data"), {"id": "1"})
	ctx.expect(r.get("message"), "ok")


static func is_success_matches_2xx(ctx: TestRunnerContext) -> void:
	ctx.expect(STApi.is_success(200), true)
	ctx.expect(STApi.is_success(299), true)
	ctx.expect(STApi.is_success(199), false)
	ctx.expect(STApi.is_success(300), false)
	ctx.expect(STApi.is_success(401), false)


static func error_message_extracts_api_error(ctx: TestRunnerContext) -> void:
	ctx.expect(STApi._error_message('{"error":"Nope"}'), "Nope")
	ctx.expect(STApi._error_message(""), "no response body")
	ctx.expect(STApi._error_message("plain text failure"), "plain text failure")


static func upload_error_message_extracts_s3_details(ctx: TestRunnerContext) -> void:
	ctx.expect(STApi._upload_error_message(
		'<Error><Code>AccessDenied</Code><Message>Nope</Message></Error>'),
		"AccessDenied - Nope")
	ctx.expect(STApi._upload_error_message(""), "no response body")
	ctx.expect(STApi._upload_error_message("garbage response"), "garbage response")


static func zip_headers_include_length_and_type(ctx: TestRunnerContext) -> void:
	var headers := STApi._zip_headers(PackedByteArray([1, 2, 3]))
	ctx.expect(headers.has("Content-Type: application/zip"), true)
	ctx.expect(headers.has("Content-Length: 3"), true)


static func body_text_handles_bytes_and_strings(ctx: TestRunnerContext) -> void:
	var bytes := "hello".to_utf8_buffer()
	ctx.expect(STApi._body_text(bytes), "hello")
	ctx.expect(STApi._body_text("world"), "world")
