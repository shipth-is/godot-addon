@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Reads the project's git branch and commit hash into the context, the same
## git info the CLI sends when starting a job. A missing or unreadable .git is
## not an error: the CLI skips these fields in that case too.

const GIT_DIR := ".git"
const HEAD_FILE := "HEAD"


func _init() -> void:
	self.label = "Reading git info"
	self.weight = 0.05


func run(ctx: STShipContext) -> Error:
	self.progressed.emit(0.0)

	var git_dir := ctx.project_path.path_join(GIT_DIR)
	var head := _read_line(git_dir.path_join(HEAD_FILE))
	if not head.is_empty():
		if head.begins_with("ref: "):
			var ref := head.substr(5).strip_edges()
			ctx.git_branch = ref.trim_prefix("refs/heads/")
			ctx.git_commit_hash = _resolve_ref(git_dir, ref)
		elif head.length() >= 40:
			# Detached HEAD: the file holds the commit hash directly.
			ctx.git_commit_hash = head.substr(0, 40).to_lower()

		if not ctx.git_commit_hash.is_empty():
			var description := "Git: %s @ %s" % [ctx.git_branch, ctx.git_commit_hash] if not ctx.git_branch.is_empty() else "Git: detached HEAD at %s" % ctx.git_commit_hash
			self.logged.emit(STPlugin.LogLevel.DEBUG, description)

	self.progressed.emit(1.0)
	return OK


## First line of a small text file, or "" when it cannot be read.
static func _read_line(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var line := file.get_line().strip_edges()
	file.close()
	return line


## Resolve a ref to a commit hash via .git/refs/... or packed-refs.
static func _resolve_ref(git_dir: String, ref: String) -> String:
	var loose := _read_line(git_dir.path_join(ref))
	if loose.length() >= 40:
		return loose.substr(0, 40).to_lower()

	var packed_path := git_dir.path_join("packed-refs")
	if FileAccess.file_exists(packed_path):
		var file := FileAccess.open(packed_path, FileAccess.READ)
		if file != null:
			while not file.eof_reached():
				var line := file.get_line().strip_edges()
				if line.is_empty() or line.begins_with("#") or line.begins_with("^"):
					continue
				var parts := line.split(" ", false)
				if parts.size() == 2 and parts[1] == ref and parts[0].length() >= 40:
					file.close()
					return parts[0].substr(0, 40).to_lower()
			file.close()
	return ""
