extends NeonTestCase
## S4.1: the render stack's pure parts. VectorFont covers every HUD/popup character inside its cell,
## measures linearly, and is safe on unknown input; colour-safe mode turns every threat orange or
## yellow; the afterglow lives on its own canvas bits and follows the setting.

const REQUIRED := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+-×%:./!?·'"


func test_every_required_character_has_strokes_inside_the_cell() -> void:
	for i: int in REQUIRED.length():
		var c := REQUIRED[i]
		var strokes := VectorFont.glyph(c)
		if not expect_true(VectorFont.supports(c) and not strokes.is_empty(), "'%s' has strokes" % c):
			continue
		for stroke: PackedVector2Array in strokes:
			expect_true(stroke.size() >= 2, "'%s' strokes are lines" % c)
			for p: Vector2 in stroke:
				expect_true(p.x >= 0.0 and p.x <= VectorFont.CELL.x and p.y >= 0.0 and p.y <= VectorFont.CELL.y,
					"'%s' point %s inside the 4×6 cell" % [c, p])


func test_lowercase_maps_to_uppercase_and_unknowns_are_blank() -> void:
	expect_eq(VectorFont.glyph("w").size(), VectorFont.glyph("W").size(), "lowercase draws as uppercase")
	expect_true(VectorFont.glyph(" ").is_empty(), "space draws nothing")
	expect_true(VectorFont.glyph("~").is_empty(), "unknown characters draw nothing")
	expect_false(VectorFont.supports("~"), "and are reported unsupported")
	expect_eq(VectorFont.measure("", 40.0), 0.0, "empty text has no width")


func test_measure_scales_linearly_with_height() -> void:
	for text: String in ["0048210", "WAVE 6 / 15", "+1,000"]:
		var w20 := VectorFont.measure(text, 20.0)
		expect_gt(w20, 0.0, "'%s' has width" % text)
		expect_near(VectorFont.measure(text, 40.0), w20 * 2.0, 0.001, "'%s' width doubles with height" % text)
	expect_lt(VectorFont.measure("1.1", 30.0), VectorFont.measure("111", 30.0), "the dot is narrow")
	expect_near(VectorFont.tube_scale(1000.0), VectorFont.TUBE_MAX, 0.0001, "tube width is capped")
	expect_near(VectorFont.tube_scale(1.0), VectorFont.TUBE_MIN, 0.0001, "and floored")


func test_color_safe_turns_every_threat_orange_or_yellow() -> void:
	var threats: Array[Color] = [Palette.ENEMY_ICBM, Palette.ENEMY_MIRV, Palette.ENEMY_STEALTH,
		Palette.ENEMY_BUNKER, Palette.ENEMY_EMP, Palette.BOSS, Palette.BOSS_LANCER, Palette.BOSS_MOTHERSHIP]
	var was := Palette.color_safe
	Palette.color_safe = false
	for t: Color in threats:
		expect_eq(Palette.threat(t), t, "off: %s unchanged" % t.to_html())
	Palette.color_safe = true
	for t: Color in threats:
		var safe := Palette.threat(t)
		expect_true(Color(safe, 1.0) == Palette.SAFE_THREAT_A or Color(safe, 1.0) == Palette.SAFE_THREAT_B,
			"on: %s becomes a safe hue" % t.to_html())
		var faded := Palette.threat(Color(t, 0.25))
		expect_near(faded.a, 0.25, 0.0001, "alpha is kept for %s" % t.to_html())
		expect_eq(Color(faded, 1.0), Color(safe, 1.0), "a faded %s maps to the same hue" % t.to_html())
	expect_eq(Palette.threat(Palette.ENEMY_MIRV), Palette.SAFE_THREAT_B, "MIRV uses the second hue")
	expect_eq(Palette.threat(Palette.ENEMY_ICBM), Palette.SAFE_THREAT_A, "ICBM uses the first hue")
	Palette.color_safe = was


func test_afterglow_renders_only_the_fx_echo_and_follows_the_setting() -> void:
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	if not expect_true(main != null, "Main boots"):
		return
	await wait_frames(2)
	var buffer := main.afterglow.buffer
	expect_eq(buffer.canvas_cull_mask, Afterglow.FX_BIT | Afterglow.FADE_BIT, "buffer sees only the echo and fade")
	expect_eq(main.get_viewport().canvas_cull_mask & (Afterglow.FX_BIT | Afterglow.FADE_BIT), 0,
		"the main view never draws them")
	expect_eq(main.fx_echo.visibility_layer, Afterglow.FX_BIT, "FxEcho is on the FX bit")
	expect_true(main.fx.visibility_layer & 1 == 1, "the live Fx layer stays in the main view")
	main.apply_settings({"afterglow": false, "color_safe": true})
	expect_false(main.afterglow.visible, "afterglow off hides the overlay")
	expect_eq(buffer.render_target_update_mode, SubViewport.UPDATE_DISABLED, "and stops the buffer")
	expect_false(main.fx_echo.visible, "and the echo")
	expect_true(Palette.color_safe, "colour-safe applied")
	main.apply_settings({"afterglow": true, "color_safe": false})
	expect_true(main.afterglow.visible, "afterglow on")
	expect_eq(buffer.render_target_update_mode, SubViewport.UPDATE_ALWAYS, "buffer updating")
	expect_eq(buffer.render_target_clear_mode, SubViewport.CLEAR_MODE_ONCE, "and cleared once on enable")
	expect_false(Palette.color_safe, "colour-safe off")


func test_game_strings_use_only_supported_characters() -> void:
	var strings: Array[String] = ["PAUSED", "WAVE CLEAR", "PERFECT", "GAME OVER", "VICTORY", "+12500",
		TitleLogo.TITLE, TitleLogo.SUBTITLE]
	for k: int in 12:
		strings.append(FxLayer.combo_label(k))
	for mode: RunModes.Mode in [RunModes.Mode.RUN, RunModes.Mode.DAILY, RunModes.Mode.ENDLESS]:
		strings.append(Hud.wave_text(mode, 17))
	for text: String in strings:
		for i: int in text.length():
			expect_true(VectorFont.supports(text[i]), "'%s' in \"%s\" is drawable" % [text[i], text])
