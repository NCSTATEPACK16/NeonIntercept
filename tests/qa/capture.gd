extends SceneTree
## Windowed visual QA capture (verify gate G7). Needs a real display; never run it --headless.
##   godot --path . --resolution 1440x1080 -s res://tests/qa/capture.gd -- --out=build/qa
## Boots Main.tscn and saves PNG frames plus luminance stats. Fails on blank frames.
## Scenarios: if Main implements `qa_scenarios() -> PackedStringArray` and `qa_prepare(name)`
## (which may be a coroutine), each scenario is prepared, allowed to settle, and saved as <name>.png.
## Prints "QA_FRAME name=... mean=... std=... file=..." per frame, then "CAPTURE PASS" or "CAPTURE FAIL".

var _out_dir: String = "build/qa"
var _failures: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("CAPTURE FAIL: needs a display; run without --headless")
		quit(1)
		return
	var out_abs := _out_dir
	if not _out_dir.is_absolute_path():
		out_abs = ProjectSettings.globalize_path("res://").path_join(_out_dir)
	DirAccess.make_dir_recursive_absolute(out_abs)
	var packed := load("res://scenes/Main.tscn") as PackedScene
	if packed == null:
		print("CAPTURE FAIL: cannot load res://scenes/Main.tscn")
		quit(1)
		return
	var store := root.get_node_or_null("/root/SaveStore")
	if store != null:
		# QA runs never write the player's save.
		store.call("use_path", "user://neon_save_qa.json")
	var main := packed.instantiate()
	root.add_child(main)
	await _settle(45)
	_capture("boot", out_abs)
	if main.has_method("qa_scenarios"):
		var scenarios: PackedStringArray = main.call("qa_scenarios")
		for scenario: String in scenarios:
			await main.call("qa_prepare", scenario)
			await _settle(20)
			_capture(scenario, out_abs)
	main.queue_free()
	await process_frame
	if _failures > 0:
		print("CAPTURE FAIL: %d problem frame(s)" % _failures)
		quit(1)
	else:
		print("CAPTURE PASS")
		quit(0)


func _settle(frames: int) -> void:
	for _i: int in frames:
		await process_frame
	await RenderingServer.frame_post_draw


func _capture(frame_name: String, out_abs: String) -> void:
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		_failures += 1
		print("CAPTURE problem: empty image for '%s'" % frame_name)
		return
	var file := out_abs.path_join(frame_name + ".png")
	image.save_png(file)
	var stats := _luma_stats(image)
	print("QA_FRAME name=%s mean=%.3f std=%.3f size=%dx%d file=%s" % [
		frame_name, stats.x, stats.y, image.get_width(), image.get_height(), file])
	if stats.y < 0.004:
		_failures += 1
		print("CAPTURE problem: frame '%s' looks blank (luma std %.4f)" % [frame_name, stats.y])


func _luma_stats(image: Image) -> Vector2:
	var width := image.get_width()
	var height := image.get_height()
	var total := 0.0
	var total_sq := 0.0
	var samples := 0
	for gy: int in 48:
		for gx: int in 64:
			var px := int((gx + 0.5) * width / 64.0)
			var py := int((gy + 0.5) * height / 48.0)
			var luma := image.get_pixel(px, py).get_luminance()
			total += luma
			total_sq += luma * luma
			samples += 1
	var mean := total / samples
	return Vector2(mean, sqrt(maxf(total_sq / samples - mean * mean, 0.0)))
