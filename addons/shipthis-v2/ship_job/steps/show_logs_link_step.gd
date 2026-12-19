@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Prints a clickable link to the build's jobs list in the editor Output panel.
## Runs just before TailLogsStep, once the job has been started. Optionally
## opens that URL in the browser (editor only) when the setting is enabled.

const STAuth = preload("res://addons/shipthis-v2/services/auth.gd")
const STSettings = preload("res://addons/shipthis-v2/settings.gd")


func _init() -> void:
	self.label = "Build logs"
	# Informational step: it does not move the progress bar.
	self.weight = 0.0


func run(ctx: STShipContext) -> Error:
	self.progressed.emit(0.0)

	var project_id := STAuth.get_project_id()
	if project_id.is_empty():
		self.logged.emit(STPlugin.LogLevel.WARN, "No project id: cannot show build logs link")
		self.progressed.emit(1.0)
		return OK

	var web_url := STAuth.get_web_url().trim_suffix("/")
	var short_id := project_id.substr(0, 8) if project_id.length() >= 8 else project_id
	var url := "%s/games/%s/job/%s/full" % [web_url, short_id, ctx.job_id]

	self.logged.emit(STPlugin.LogLevel.INFO, "View build logs: [url]%s[/url]" % url)

	if STSettings.open_logs_in_browser and not STSettings.is_headless:
		OS.shell_open(url)

	self.progressed.emit(1.0)
	return OK
