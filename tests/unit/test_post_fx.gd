extends NeonTestCase
## S4.2: the CPU side of the shader passes. Shockwave rings spawn from sim events, never exceed 8,
## age out and pack into window pixels; Plasma fireballs follow the live Plasma clouds; CRT and
## Reduce Flashes follow the settings.


func _still_main() -> Main:
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	if main == null:
		return null
	main.run.auto_step = false
	return main


func test_shockwaves_spawn_from_blasts_and_stay_capped() -> void:
	var main := _still_main()
	if not expect_true(main != null, "Main boots"):
		return
	await wait_frames(1)
	var sw := main.shockwave
	sw.clear()
	var s := main.run.sim
	var d := s.batteries[0].def
	s.add_explosion(Vector2(400.0, 400.0), d.blast_radius, d.grow, d.hold, d.fade, d.damage, 0, 0, 1.0)
	main.run.advance_ticks(1)
	expect_eq(sw.wave_count(), 1, "one blast, one ring")
	expect_true(sw.visible, "the pass runs while a ring lives")
	for i: int in 11:
		s.add_explosion(Vector2(100.0 + 90.0 * i, 300.0), d.blast_radius, d.grow, d.hold, d.fade, d.damage, 0, 0, 1.0)
	main.run.advance_ticks(1)
	expect_eq(sw.wave_count(), ShockwavePost.MAX_WAVES, "never more than 8 rings")
	var packed := sw.packed_waves(Transform2D.IDENTITY)
	expect_eq(packed.size(), ShockwavePost.MAX_WAVES, "uniform array is always 8 long")
	sw.advance(ShockwavePost.LIFE + 0.01)
	expect_eq(sw.wave_count(), 0, "rings age out")
	expect_false(sw.visible, "and the full-screen pass switches off")


func test_bigger_events_make_bigger_rings() -> void:
	var sw := ShockwavePost.new()
	sw.add_wave(Vector2.ZERO, 0.0, ShockwavePost.CITY_RADIUS, ShockwavePost.CITY_AMP, ShockwavePost.CITY_LIFE)
	var flak := Vector4.ZERO
	var city := sw.packed_waves(Transform2D.IDENTITY)[0]
	sw.clear()
	sw.add_wave(Vector2.ZERO, 0.0, 200.0, ShockwavePost.AMP_MAX, ShockwavePost.LIFE)
	flak = sw.packed_waves(Transform2D.IDENTITY)[0]
	expect_gt(city.w, flak.w, "a lost city shakes harder than any blast")
	# A full pool keeps the strongest rings: a weak newcomer gives way.
	sw.clear()
	for i: int in ShockwavePost.MAX_WAVES:
		sw.add_wave(Vector2(i, 0.0), 0.0, 100.0, 10.0, 1.0)
	sw.add_wave(Vector2(99.0, 0.0), 0.0, 100.0, 1.0, 1.0)
	var kept := sw.packed_waves(Transform2D.IDENTITY)
	for v: Vector4 in kept:
		expect_near(v.w, 10.0, 0.001, "weak ring did not evict a strong one")
	sw.add_wave(Vector2(77.0, 0.0), 0.0, 100.0, 30.0, 1.0)
	expect_near(sw.packed_waves(Transform2D.IDENTITY)[ShockwavePost.MAX_WAVES - 1].w, 30.0, 0.001,
		"a strong ring replaces the weakest")
	# Window mapping scales radius and amplitude.
	sw.clear()
	sw.add_wave(Vector2(10.0, 20.0), 50.0, 50.0, 4.0, 1.0)
	var mapped := sw.packed_waves(Transform2D(0.0, Vector2(2.0, 2.0), 0.0, Vector2(5.0, 0.0)))[0]
	expect_eq(Vector2(mapped.x, mapped.y), Vector2(25.0, 40.0), "centre in window px")
	expect_near(mapped.z, 100.0, 0.001, "radius scaled")
	expect_near(mapped.w, 8.0, 0.001, "amplitude scaled")
	sw.free()


func test_plasma_layer_follows_plasma_clouds_only() -> void:
	var main := _still_main()
	if not expect_true(main != null, "Main boots"):
		return
	await wait_frames(1)
	var s := main.run.sim
	expect_eq(main.plasma.cloud_count(), 0, "no clouds at start")
	var p := s.batteries[1].def
	var f := s.batteries[0].def
	var cloud := s.add_explosion(Vector2(700.0, 400.0), p.blast_radius, p.grow, p.hold, p.fade, p.damage, 0, 1, 1.0)
	s.add_explosion(Vector2(300.0, 400.0), f.blast_radius, f.grow, f.hold, f.fade, f.damage, 0, 0, 1.0)
	main.run.advance_ticks(3)
	expect_eq(main.plasma.cloud_count(), 1, "the Plasma blast is a fireball, the Flak blast is not")
	var params := PlasmaLayer.cloud_params(cloud)
	expect_true(params.r >= 0.0 and params.r < 1.0, "seed in 0..1")
	expect_gt(params.a, 0.99, "full strength while growing")
	main.run.advance_ticks(roundi((p.grow + p.hold * 0.5) / BattleSim.DT))
	expect_eq(PlasmaLayer.cloud_params(cloud).g, 1.0, "flickers during the hold")


func test_crt_and_reduce_flashes_follow_settings() -> void:
	var main := _still_main()
	if not expect_true(main != null, "Main boots"):
		return
	await wait_frames(1)
	main.apply_settings({"crt": false, "reduce_flashes": true})
	expect_false(main.crt.visible, "CRT off hides the pass")
	expect_true(FxSettings.reduce_flashes, "reduce flashes on")
	expect_near(FxSettings.chroma_scale(), 0.5, 0.0001, "chroma halved")
	expect_eq(FxLayer.flash_color(Palette.FLAK, 1.0), Color(Palette.FLAK, 0.5), "no white flashes")
	main.apply_settings({"crt": true, "reduce_flashes": false})
	expect_true(main.crt.visible, "CRT on")
	expect_near(FxSettings.chroma_scale(), 1.0, 0.0001, "full chroma")
	expect_eq(FxLayer.flash_color(Palette.FLAK, 1.0), Palette.BLAST_CORE_A, "white flash back")
