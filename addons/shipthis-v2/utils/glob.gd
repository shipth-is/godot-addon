class_name ShipThisGlob
extends RefCounted


static func get_files_to_ship(path: String) -> PackedStringArray:
	var files:= PackedStringArray()

	var dir = DirAccess.open(path)
	if !dir: return []

	dir.list_dir_begin()
	var entry:= dir.get_next()
	while entry != '':
		files.push_back(entry)

		entry = dir.get_next()
	dir.list_dir_end()

	return files
