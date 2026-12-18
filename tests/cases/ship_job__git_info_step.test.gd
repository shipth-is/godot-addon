extends RefCounted

const GitInfoStep = preload("res://addons/shipthis-v2/ship_job/steps/git_info_step.gd")
const STShipContext = preload("res://addons/shipthis-v2/ship_job/ship_context.gd")

const HASH := "ca8d37370fb344dd829eda1820166edc34b78458"
const OTHER_HASH := "1234567890abcdef1234567890abcdef12345678"
const ROOT := "user://shipthis-git-info-test"


static func declares_its_own_progress_weight(ctx: TestRunnerContext) -> void:
	var step := GitInfoStep.new()
	ctx.expect(step.label, "Reading git info")
	ctx.expect(is_equal_approx(step.weight, 0.05), true)
	step.free()


static func reads_branch_and_commit_from_a_loose_ref(ctx: TestRunnerContext) -> void:
	var project := _fixture("loose", "ref: refs/heads/develop\n", "refs/heads/develop", HASH)
	var setup := _make_step(project)
	var result: Error = await setup[0].run(setup[1])
	setup[0].free()
	_remove(project)

	ctx.expect(result, OK)
	ctx.expect(setup[1].git_branch, "develop")
	ctx.expect(setup[1].git_commit_hash, HASH)
	ctx.expect((setup[2] as Recorder).progress, [0.0, 1.0])
	ctx.expect((setup[2] as Recorder).logs.has("Git: develop @ " + HASH), true)


static func resolves_a_packed_ref(ctx: TestRunnerContext) -> void:
	var project := _fixture("packed", "ref: refs/heads/main\n", "", "")
	var git_dir := ProjectSettings.globalize_path(project).path_join(".git")
	_write(git_dir.path_join("packed-refs"), "# pack-refs with: peeled fully-peeled sorted \n%s refs/heads/main\n%s refs/tags/v1\n" % [OTHER_HASH, HASH])
	var setup := _make_step(project)
	var result: Error = await setup[0].run(setup[1])
	setup[0].free()
	_remove(project)

	ctx.expect(result, OK)
	ctx.expect(setup[1].git_branch, "main")
	ctx.expect(setup[1].git_commit_hash, OTHER_HASH)


static func reads_commit_from_a_detached_head(ctx: TestRunnerContext) -> void:
	var project := _fixture("detached", HASH + "\n", "", "")
	var setup := _make_step(project)
	var result: Error = await setup[0].run(setup[1])
	setup[0].free()
	_remove(project)

	ctx.expect(result, OK)
	ctx.expect(setup[1].git_branch, "")
	ctx.expect(setup[1].git_commit_hash, HASH)


static func missing_git_is_not_an_error(ctx: TestRunnerContext) -> void:
	var project := _fixture("missing", "", "", "")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(project).path_join(".git/HEAD"))
	var setup := _make_step(project)
	var result: Error = await setup[0].run(setup[1])
	setup[0].free()
	_remove(project)

	ctx.expect(result, OK)
	ctx.expect(setup[1].git_branch, "")
	ctx.expect(setup[1].git_commit_hash, "")
	ctx.expect((setup[2] as Recorder).logs.is_empty(), true)


static func head_without_a_matching_ref_is_not_an_error(ctx: TestRunnerContext) -> void:
	var project := _fixture("noref", "ref: refs/heads/ghost\n", "", "")
	var setup := _make_step(project)
	var result: Error = await setup[0].run(setup[1])
	setup[0].free()
	_remove(project)

	ctx.expect(result, OK)
	ctx.expect(setup[1].git_branch, "ghost")
	ctx.expect(setup[1].git_commit_hash, "")
	ctx.expect((setup[2] as Recorder).logs.is_empty(), true)


static func read_line_handles_missing_files(ctx: TestRunnerContext) -> void:
	ctx.expect(GitInfoStep._read_line(ProjectSettings.globalize_path("user://does-not-exist-head")), "")


class Recorder:
	var progress := []
	var logs := []

	func listen(step) -> void:
		step.progressed.connect(_on_progress)
		step.logged.connect(_on_log)

	func _on_progress(fraction: float) -> void:
		progress.append(snappedf(fraction, 0.001))

	func _on_log(_level, line: String) -> void:
		logs.append(line)


static func _make_step(project: String) -> Array:
	var step := GitInfoStep.new()
	var ctx := STShipContext.new()
	ctx.project_path = ProjectSettings.globalize_path(project)
	var recorder := Recorder.new()
	recorder.listen(step)
	return [step, ctx, recorder]


## Creates a project dir with .git/HEAD and optionally a loose ref file.
static func _fixture(name: String, head: String, ref: String, ref_hash: String) -> String:
	var project := ROOT.path_join(name)
	var git_dir := ProjectSettings.globalize_path(project).path_join(".git")
	DirAccess.make_dir_recursive_absolute(git_dir)
	if not head.is_empty():
		_write(git_dir.path_join("HEAD"), head)
	if not ref.is_empty():
		var ref_dir := git_dir.path_join(ref.get_base_dir())
		DirAccess.make_dir_recursive_absolute(ref_dir)
		_write(git_dir.path_join(ref), ref_hash + "\n")
	return project


static func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


static func _remove(project: String) -> void:
	# Remove the files a fixture may have created. user:// fixtures are cheap,
	# so no recursive directory removal is needed (DirAccess has no such call).
	var root := ProjectSettings.globalize_path(project)
	for rel in ["HEAD", "refs/heads/develop", "refs/heads/main", "packed-refs"]:
		var path := root.path_join(".git").path_join(rel)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
