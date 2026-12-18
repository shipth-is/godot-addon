extends RefCounted

const STHttpClient = preload("res://addons/shipthis-v2/utils/http_client.gd")


static func invalid_url_fails(ctx: TestRunnerContext) -> void:
	var client := STHttpClient.new()
	var result: Dictionary = await client.request("not a url")
	ctx.expect(int(result.get("error", OK)), ERR_INVALID_PARAMETER)
	ctx.expect(int(result.get("code", 0)), 0)
	ctx.expect(str(result.get("body", "x")), "")
