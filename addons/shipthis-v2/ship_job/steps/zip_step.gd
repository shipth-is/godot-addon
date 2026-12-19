@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Zips exactly the files STGlob selects for the target platform.
## Uses the plugin's TEMP_DIR so the archive lands in res://.godot/shipth-is/.

const STGlob = preload("res://addons/shipthis-v2/utils/glob.gd")

const DEFAULT_ZIP_DIR := STPlugin.TEMP_DIR


func _init() -> void:
	self.label = "Zipping project"
	self.weight = 0.3


func run(ctx: STShipContext) -> Error:
	var files := STGlob.get_files_to_ship(
		ctx.project_path, ctx.target.to_lower(), ctx.warnings)

	for warning in ctx.warnings:
		self.logged.emit(STPlugin.LogLevel.WARN, warning)

	self.logged.emit(STPlugin.LogLevel.INFO, "Zipping %d files..." % files.size())

	if files.is_empty():
		return ERR_FILE_NOT_FOUND

	var zip_path := get_zip_path(ctx)
	DirAccess.make_dir_recursive_absolute(zip_path.get_base_dir())

	var zip := ZIPPacker.new()
	var err := zip.open(zip_path)
	if err != OK:
		self.logged.emit(STPlugin.LogLevel.ERROR, "Cannot create %s: %s" % [zip_path, error_string(err)])
		return err

	var total := files.size()
	var index := 0
	for relative in files:
		if ctx.cancelled: break

		err = write_entry(zip, ctx.project_path, relative)

		if err != OK:
			self.logged.emit(STPlugin.LogLevel.WARN, "Skipped %s: %s" % [relative, error_string(err)])

		index += 1
		self.progressed.emit(float(index) / float(total))

		if index % 8 == 0:
			await self.yield_frame(ctx)

	zip.close()
	if ctx.cancelled:
		cleanup(ctx)
		return FAILED

	ctx.zip_path = zip_path
	self.logged.emit(STPlugin.LogLevel.INFO, "Zip ready: %s" % zip_path)

	ctx.zip_file_md5 = hash_file(zip_path)
	self.logged.emit(STPlugin.LogLevel.DEBUG, "Zip SHA-256: %s" % ctx.zip_file_md5)
	return OK


## SHA-256 hex of the finished archive. The CLI calls this field zipFileMd5
## even though it hashes with sha256, so we keep the same name for parity.
static func hash_file(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var hash_ctx := HashingContext.new()
	if hash_ctx.start(HashingContext.HASH_SHA256) != OK:
		file.close()
		return ""
	while not file.eof_reached():
		var chunk := file.get_buffer(1024 * 1024)
		if chunk.is_empty():
			break
		if hash_ctx.update(chunk) != OK:
			break
	file.close()
	return hash_ctx.finish().hex_encode()


static func get_zip_dir() -> String:
	return ProjectSettings.globalize_path(DEFAULT_ZIP_DIR).trim_suffix("/")


static func get_zip_path(ctx: STShipContext) -> String:
	return get_zip_dir().path_join("shipthis-%s.zip" % ctx.target.to_lower())


## Writes one project-relative file into the archive. Kept synchronous so it
## can be exercised directly by tests.
static func write_entry(zip: ZIPPacker, project_path: String, relative: String) -> Error:
	var source := project_path.path_join(relative)
	var file := FileAccess.open(source, FileAccess.READ)
	if file == null:
		return ERR_FILE_CANT_OPEN
	var content := file.get_buffer(file.get_length())
	file.close()

	var err := zip.start_file(relative)
	if err != OK:
		return err
	err = zip.write_file(content)
	var close_err := zip.close_file()
	return err if err != OK else close_err


func cleanup(_ctx: STShipContext) -> void:
	if not _ctx.zip_path.is_empty() and FileAccess.file_exists(_ctx.zip_path):
		DirAccess.remove_absolute(_ctx.zip_path)
