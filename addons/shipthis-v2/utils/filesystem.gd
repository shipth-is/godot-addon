extends RefCounted


static func get_files_to_ship() -> Array:
	var files:= []

	var dir = DirAccess.open('res://')
	if !dir: return []

	dir.list_dir_begin()
	var entry:= dir.get_next()
	while entry != '':
		files.push_back(entry)

		entry = dir.get_next()
	dir.list_dir_end()

	return files
