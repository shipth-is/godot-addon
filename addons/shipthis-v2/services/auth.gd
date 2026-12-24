extends RefCounted

## Reads the auth state the CLI writes to ~/.shipthis.auth.json, plus the
## project id from shipthis.json. Kept in one place so future steps (start
## jobs, status polling, ...) can reuse the same credentials.

const STSettings = preload("res://addons/shipthis-v2/settings.gd")

const PRIMARY_DOMAIN := "shipth.is"
const AUTH_FILE_NAME := ".shipthis.auth.json"
const PROJECT_FILE_NAME := "shipthis.json"
const API_VERSION := "api/1.0.0"

## Overridable by tests; normally empty.
static var auth_file_path_override: String = ""
static var project_file_path_override: String = ""
static var api_url_override: String = ""
static var web_url_override: String = ""


## The CLI stores its login in the user's home directory.
static func get_auth_file_path() -> String:
	if not auth_file_path_override.is_empty():
		return auth_file_path_override
	var home := ""
	if OS.get_name() == "Windows":
		home = OS.get_environment("USERPROFILE")
	else:
		home = OS.get_environment("HOME")
	if home == "":
		home = OS.get_user_data_dir()
	return home.path_join(AUTH_FILE_NAME)


## JWT from shipThisUser.jwt in ~/.shipthis.auth.json.
## Returns an empty string when the user is not logged in.
static func get_token() -> String:
	var data := _read_json(get_auth_file_path())
	if data.is_empty():
		return ""

	var user: Variant = data.get("shipThisUser", null)
	if not user is Dictionary:
		return ""
	return str((user as Dictionary).get("jwt", ""))


## Bare project id from shipthis.json (project.id).
static func get_project_id() -> String:
	var path := project_file_path_override if not project_file_path_override.is_empty() else ProjectSettings.globalize_path("res://").path_join(PROJECT_FILE_NAME)
	var data := _read_json(path)
	if data.is_empty():
		return ""

	var project: Variant = data.get("project", null)
	if not project is Dictionary:
		return ""
	return str((project as Dictionary).get("id", ""))


## Builds the API base URL the same way the CLI does: public shipth.is domains
## get an `api.` prefix, custom domains are used as-is.
static func get_api_url() -> String:
	if not api_url_override.is_empty():
		return api_url_override
	var domain := STSettings.domain.strip_edges()
	if domain == "":
		domain = PRIMARY_DOMAIN

	var is_public := domain.contains(PRIMARY_DOMAIN)
	var api_domain := ("api." if is_public else "") + domain
	return "https://%s/%s" % [api_domain, API_VERSION]


## Builds the browser (web UI) base URL. Unlike the API/websocket hosts, the
## web UI has no subdomain prefix: public shipth.is and custom domains are
## used as-is.
static func get_web_url() -> String:
	if not web_url_override.is_empty():
		return web_url_override
	var domain := STSettings.domain.strip_edges()
	if domain == "":
		domain = PRIMARY_DOMAIN
	var scheme := "http" if is_localhost(domain) else "https"
	return "%s://%s/" % [scheme, domain]


## True for a loopback/localhost domain, which serves plain HTTP in local
## development. Matches `localhost`, `127.0.0.1`, `[::1]`, `*.localhost`,
## and hostnames with a port (e.g. `localhost:8080`).
static func is_localhost(domain: String) -> bool:
	var host := domain
	# Strip an optional port (and brackets for IPv6) before matching.
	if host.begins_with("["):
		var end := host.find("]")
		if end != -1:
			host = host.substr(1, end - 1)
	elif host.contains(":"):
		host = host.substr(0, host.find(":"))
	host = host.to_lower()
	return host == "localhost" or host == "127.0.0.1" or host == "::1" or host.ends_with(".localhost")


## Builds the websocket base URL the same way the CLI does: public shipth.is
## domains get a `ws.` prefix, custom domains are used as-is.
static func get_ws_url() -> String:
	var domain := STSettings.domain.strip_edges()
	if domain == "":
		domain = PRIMARY_DOMAIN

	var is_public := domain.contains(PRIMARY_DOMAIN)
	var ws_domain := ("ws." if is_public else "") + domain
	return "wss://%s" % ws_domain


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return {}
	return parsed as Dictionary
