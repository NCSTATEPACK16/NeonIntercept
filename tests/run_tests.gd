extends SceneTree
## Headless test runner (verify gates G3 and G8).
##   godot --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd -- --dirs=res://tests/unit,res://tests/acceptance
## Options after `--`:  --dirs=a,b   --filter=<path substring>   --seeds=N   --watchdog=<seconds>
## Discovers test_*.gd files extending NeonTestCase and runs every test_* method (sync or async).
## Prints "PASS file::test" / "FAIL file::test: why" per test, then "TESTS PASS n/n" (quit 0)
## or "TESTS FAIL ..." (quit 1). A real-time watchdog quits 1 if the run hangs.

var _args: Dictionary = {}
var _watchdog_ms: int = 600_000
var _start_ms: int = 0
var _passed: int = 0
var _total: int = 0
var _failed: PackedStringArray = PackedStringArray()
var _finished: bool = false
## Tests never touch the player's save: the SaveStore autoload is pointed at a fresh throwaway file.
const TEST_SAVE_PATH := "user://neon_save_tests.json"


func _initialize() -> void:
	_start_ms = Time.get_ticks_msec()
	_args = _parse_args(OS.get_cmdline_user_args())
	if _args.has("watchdog"):
		_watchdog_ms = int(str(_args["watchdog"])) * 1000
	_run_all.call_deferred()


func _isolate_save() -> void:
	for path: String in [TEST_SAVE_PATH, SaveGame.backup_path(TEST_SAVE_PATH), SaveGame.temp_path(TEST_SAVE_PATH)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var store := root.get_node_or_null("/root/SaveStore")
	if store != null:
		store.call("use_path", TEST_SAVE_PATH)


func _process(_delta: float) -> bool:
	if not _finished and Time.get_ticks_msec() - _start_ms > _watchdog_ms:
		_finished = true
		print("TESTS FAIL watchdog: run exceeded %.0f s" % (_watchdog_ms / 1000.0))
		quit(1)
	return false


func _run_all() -> void:
	await process_frame  # let autoloads finish _ready()
	_isolate_save()
	var dirs := PackedStringArray(["res://tests/unit", "res://tests/acceptance"])
	if _args.has("dirs"):
		dirs = str(_args["dirs"]).split(",", false)
	var files := _discover(dirs, str(_args.get("filter", "")))
	if files.is_empty():
		print("TESTS FAIL no test files found in %s" % ", ".join(dirs))
		_finish(1)
		return
	for path: String in files:
		await _run_file(path)
		if _finished:
			return
	await process_frame
	await process_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans > 0:
		_failed.append("orphan nodes after the run: %d (free what tests and game code create)" % orphans)
		Node.print_orphan_nodes()
	var seconds := (Time.get_ticks_msec() - _start_ms) / 1000.0
	if _failed.is_empty():
		print("TESTS PASS %d/%d (%.1fs)" % [_passed, _total, seconds])
		_finish(0)
	else:
		for failure: String in _failed:
			print("  - " + failure)
		print("TESTS FAIL %d/%d passed (%.1fs)" % [_passed, _total, seconds])
		_finish(1)


func _run_file(path: String) -> void:
	var script := load(path) as GDScript
	if script == null:
		_record_fail(path, "<load>", "could not load test script")
		return
	var suite := script.new() as NeonTestCase
	if suite == null:
		_record_fail(path, "<new>", "test script must extend NeonTestCase")
		return
	suite.tree = self
	suite.args = _args
	var methods: Array[String] = []
	for info: Dictionary in suite.get_method_list():
		var candidate := str(info.get("name", ""))
		if candidate.begins_with("test_") and not methods.has(candidate):
			methods.append(candidate)
	methods.sort()
	for method_name: String in methods:
		_total += 1
		suite.reset_failures()
		var started := Time.get_ticks_msec()
		suite.before_each()
		await suite.call(method_name)
		suite.after_each()
		await suite.cleanup()
		var failures := suite.get_failures()
		if failures.is_empty():
			_passed += 1
			print("PASS %s::%s (%d ms)" % [path.get_file(), method_name, Time.get_ticks_msec() - started])
		else:
			_record_fail(path, method_name, "; ".join(failures))
		if _finished:
			return


func _discover(dirs: PackedStringArray, filter: String) -> PackedStringArray:
	var files := PackedStringArray()
	for dir_path: String in dirs:
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue  # a missing directory is fine early on (e.g. tests/acceptance before S1.5)
		var names := dir.get_files()
		names.sort()
		for file_name: String in names:
			if file_name.begins_with("test_") and file_name.ends_with(".gd"):
				var path := dir_path.path_join(file_name)
				if filter.is_empty() or path.contains(filter):
					files.append(path)
	return files


func _parse_args(raw: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	for arg: String in raw:
		if not arg.begins_with("--"):
			continue
		var body := arg.substr(2)
		var eq := body.find("=")
		if eq >= 0:
			out[body.substr(0, eq)] = body.substr(eq + 1)
		else:
			out[body] = "true"
	return out


func _record_fail(path: String, method_name: String, why: String) -> void:
	var line := "%s::%s: %s" % [path.get_file(), method_name, why]
	_failed.append(line)
	print("FAIL " + line)


func _finish(code: int) -> void:
	_finished = true
	quit(code)
