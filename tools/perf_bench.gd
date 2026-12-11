extends SceneTree
## Performance pass (S4.6, DESIGN §16). Windowed: boots Main, lets the Veteran AutoPilot play a live
## W12 sky with no --fixed-fps, and reports fps, frame time, draw calls and object counts per frame,
## plus the headless sim-step bench (SimBench). Numbers go to docs/PERF.md.
##   godot --path . --resolution 1440x1080 -s res://tools/perf_bench.gd
##   godot --path . --resolution 2732x2048 -s res://tools/perf_bench.gd
## Run windowed (a real display); in the cloud that display is Xvfb + llvmpipe (software GL, D023),
## so the fps there is informational only.

const WAVE := 12
const SKILL := &"veteran"
const SECONDS := 6.0
const SIM_TICKS := 120


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bench := SimBench.run(SIM_TICKS)
	print("PERF sim_step avg=%.3fms p95=%.3fms max=%.3fms enemies=%d explosions=%d interceptors=%d objects_per_tick=%.2f" % [
		bench["avg_ms"], bench["p95_ms"], bench["max_ms"], bench["enemies"], bench["explosions"],
		bench["interceptors"], bench["objects_per_tick"]])
	if DisplayServer.get_name() == "headless":
		print("PERF windowed skipped (headless)")
		quit(0)
		return
	var store := root.get_node_or_null(^"/root/SaveStore")
	if store != null:
		store.call(&"use_path", "user://neon_save_qa.json")
	# Main is loaded at run time: it names the SaveStore autoload, which -s scripts compile before.
	var main := (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for _i: int in 30:
		await process_frame
	# 1) The busy frozen QA frame (W12 "chaos" sky): typical draw calls per frame (≤ 250, §16).
	await main.call(&"qa_prepare", "chaos")
	var chaos := 0
	for _i: int in 10:
		await process_frame
		chaos += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("PERF chaos_frame draw_calls_avg=%.0f" % (float(chaos) / 10.0))
	# 2) A live wave played by the bot, no fixed fps.
	await main.call(&"_qa_live", WAVE, SKILL)
	var frames := 0
	var draws := 0
	var max_draws := 0
	var prims := 0
	var worst_ms := 0.0
	var enemies_sum := 0
	var start := Time.get_ticks_usec()
	var last := start
	var objects_start := Performance.get_monitor(Performance.OBJECT_COUNT)
	while float(Time.get_ticks_usec() - start) < SECONDS * 1_000_000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		worst_ms = maxf(worst_ms, float(now - last) / 1000.0)
		last = now
		frames += 1
		var d := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		draws += d
		max_draws = maxi(max_draws, d)
		prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		enemies_sum += _enemies(main)
	var elapsed := float(Time.get_ticks_usec() - start) / 1_000_000.0
	var size := Vector2(DisplayServer.window_get_size())
	print("PERF renderer=\"%s / %s\" driver=%s window=%dx%d" % [RenderingServer.get_video_adapter_vendor(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(), roundi(size.x), roundi(size.y)])
	print("PERF frames=%d avg_fps=%.1f worst_frame=%.1fms draw_calls_avg=%.0f draw_calls_max=%d primitives_avg=%.0f objects_delta=%d enemies_avg=%.1f" % [
		frames, float(frames) / elapsed, worst_ms, float(draws) / float(maxi(frames, 1)), max_draws,
		float(prims) / float(maxi(frames, 1)),
		roundi(Performance.get_monitor(Performance.OBJECT_COUNT) - objects_start),
		float(enemies_sum) / float(maxi(frames, 1))])
	main.queue_free()
	await process_frame
	quit(0)


func _enemies(main: Node) -> int:
	var run := main.get(&"run") as RunController
	return run.sim.enemies.size() if run != null and run.sim != null else -1
