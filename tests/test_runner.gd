class_name TestRunnerContext
extends SceneTree

var _results: Dictionary = {}
var _cursor: Array = []

var _passing:= true

func _initialize() -> void:
	var tests:= _find_tests('./tests/cases/')

	for file: String in tests:
		var script = load(file) as Script
		var methods := PackedStringArray()
		for method_info in script.get_script_method_list():
			var name: String = method_info.name
			if not name.begins_with('_'):
				methods.append(name)

		if methods.is_empty():
			printerr('Error on <%s>: no tests detected, maybe parsing error?' % file)
			_passing = false

		for method: String in methods:
			_cursor = [file, method]
			print('%s :: %s' % _cursor)
			# Await so coroutine tests (e.g. socket uploads) finish before quit.
			# Awaiting a synchronous call returns immediately.
			await script.call(method, self)

	self.quit(0 if _passing else 1)


func _find_tests(root_path: String) -> PackedStringArray:
	var test_files:= PackedStringArray()

	var root_dir:= DirAccess.open(root_path)
	root_dir.list_dir_begin()
	var entry:= root_dir.get_next()
	while entry != '':
		if root_dir.current_is_dir():
			pass
		else: # file
			if entry.ends_with('.test.gd'):
				test_files.push_back(root_path.path_join(entry))

		entry = root_dir.get_next()
	root_dir.list_dir_end()

	return test_files


func get_fixture_path(name: String) -> String:
	return './tests/fixtures'.path_join(name)


func get_fixture_project(name: String) -> String:
	return get_fixture_path(name).path_join('project')


## Loads a text file as one entry per non-empty line.
func load_file_lines(path: String) -> PackedStringArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_passing = false
		printerr('Missing expected file: ', path)
		return PackedStringArray()

	var lines := PackedStringArray()
	for line in file.get_as_text().split('\n'):
		line = line.trim_suffix('\r')
		if not line.is_empty():
			lines.append(line)
	return lines


func expect(actual, expected = true)-> void:
	var file:= _results.get_or_add(_cursor[0], {}) as Dictionary
	var test:= file.get_or_add(_cursor[1], []) as Array

	var result: bool = actual == expected

	test.push_back(result)

	if result == false:
		_passing = false
		printerr('''
Error on <{file}>:
"{test}":

	Expected:
{expected}

	Actual:
{actual}
		'''.strip_edges().format({
			'file': _cursor[0],
			'test': _cursor[1].replace('_', ' '),
			'expected': JSON.stringify(expected, '  '),
			'actual': JSON.stringify(actual, '  '),
		}))

