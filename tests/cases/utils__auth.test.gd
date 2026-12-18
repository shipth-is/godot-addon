extends RefCounted

const STAuth = preload("res://addons/shipthis-v2/services/auth.gd")

const AUTH_PATH := "user://shipthis-auth-test.json"
const PROJECT_PATH := "user://shipthis-project-test.json"


static func reads_jwt_from_auth_file(ctx: TestRunnerContext) -> void:
	STAuth.auth_file_path_override = ProjectSettings.globalize_path(AUTH_PATH)
	_write(AUTH_PATH, '{"shipThisUser":{"jwt":"a-test-jwt"}}')
	ctx.expect(STAuth.get_token(), "a-test-jwt")
	STAuth.auth_file_path_override = ""


static func reads_project_id_from_shipthis_json(ctx: TestRunnerContext) -> void:
	STAuth.project_file_path_override = ProjectSettings.globalize_path(PROJECT_PATH)
	_write(PROJECT_PATH, '{"project":{"id":"project-123"}}')
	ctx.expect(STAuth.get_project_id(), "project-123")
	STAuth.project_file_path_override = ""


static func missing_or_invalid_files_return_empty(ctx: TestRunnerContext) -> void:
	STAuth.auth_file_path_override = ProjectSettings.globalize_path("user://does-not-exist.json")
	ctx.expect(STAuth.get_token(), "")
	STAuth.auth_file_path_override = ""

	STAuth.project_file_path_override = ProjectSettings.globalize_path("user://does-not-exist.json")
	ctx.expect(STAuth.get_project_id(), "")
	STAuth.project_file_path_override = ""


static func builds_api_url_like_the_cli(ctx: TestRunnerContext) -> void:
	STAuth.api_url_override = ""
	ProjectSettings.set_setting("shipthis/general/domain", "")
	ctx.expect(STAuth.get_api_url(), "https://api.shipth.is/api/1.0.0")

	ProjectSettings.set_setting("shipthis/general/domain", "develop.shipth.is")
	ctx.expect(STAuth.get_api_url(), "https://api.develop.shipth.is/api/1.0.0")
	ProjectSettings.set_setting("shipthis/general/domain", "localhost:8080")
	ctx.expect(STAuth.get_api_url(), "https://localhost:8080/api/1.0.0")
	ProjectSettings.set_setting("shipthis/general/domain", "")

	STAuth.api_url_override = "http://127.0.0.1:1234/api/1.0.0"
	ctx.expect(STAuth.get_api_url(), "http://127.0.0.1:1234/api/1.0.0")
	STAuth.api_url_override = ""


static func builds_web_url_like_the_cli(ctx: TestRunnerContext) -> void:
	STAuth.web_url_override = ""
	ProjectSettings.set_setting("shipthis/general/domain", "")
	ctx.expect(STAuth.get_web_url(), "https://shipth.is/")

	ProjectSettings.set_setting("shipthis/general/domain", "develop.shipth.is")
	ctx.expect(STAuth.get_web_url(), "https://develop.shipth.is/")

	ProjectSettings.set_setting("shipthis/general/domain", "localhost:8080")
	ctx.expect(STAuth.get_web_url(), "http://localhost:8080/")

	ProjectSettings.set_setting("shipthis/general/domain", "127.0.0.1:3000")
	ctx.expect(STAuth.get_web_url(), "http://127.0.0.1:3000/")

	ProjectSettings.set_setting("shipthis/general/domain", "")

	STAuth.web_url_override = "http://127.0.0.1:1234/"
	ctx.expect(STAuth.get_web_url(), "http://127.0.0.1:1234/")
	STAuth.web_url_override = ""


static func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
