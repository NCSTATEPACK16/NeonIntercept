extends NeonTestCase
## S4.3: a bot plays waves 6–8 through Main with every VFX pool live; none ever exceeds its cap.

const SEED := 4242
const START_WAVE := 6
const TICKS := 3600
const TICKS_PER_FRAME := 6


func test_vfx_pools_never_exceed_their_caps() -> void:
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	if not expect_true(main != null, "Main boots"):
		return
	await wait_frames(1)
	main.run.auto_step = false
	main.run.start_run(SEED, [] as Array[SimSpawn], START_WAVE)
	var bot := AutoPilot.new(SEED, Catalog.bot_skill(&"veteran"))
	var max_pulses := 0
	var max_waves := 0
	var max_ghosts := 0
	for t: int in TICKS:
		if main.run.state == RunController.State.DRAFT:
			main.run.pick(0)
		if main.run.is_run_over():
			break
		for c: FireCommand in bot.think(main.run.sim):
			main.run.sim.queue_command(c)
		main.run.advance_ticks(1)
		max_pulses = maxi(max_pulses, main.fx.pulse_count())
		max_waves = maxi(max_waves, main.shockwave.wave_count())
		if t % TICKS_PER_FRAME == 0:
			await wait_frames(1)
			max_ghosts = maxi(max_ghosts, main.entities.ghost_count())
	expect_gt(main.sparks.bursts, 50, "the run made plenty of sparks")
	expect_eq(main.sparks.emitter_count(), SparkPool.POOL_SIZE, "spark emitters stay pooled")
	expect_true(max_pulses <= FxLayer.MAX_PULSES, "FX pulses ≤ %d (max %d)" % [FxLayer.MAX_PULSES, max_pulses])
	expect_gt(max_pulses, 0, "pulses were used")
	expect_true(max_waves <= ShockwavePost.MAX_WAVES, "shockwaves ≤ 8 (max %d)" % max_waves)
	expect_eq(max_waves, ShockwavePost.MAX_WAVES, "the shockwave pool filled up at some point")
	expect_true(max_ghosts <= EntityLayer.MAX_GHOSTS, "trail ghosts ≤ %d (max %d)" % [EntityLayer.MAX_GHOSTS, max_ghosts])
	expect_gt(max_ghosts, 0, "trail ghosts were used")
