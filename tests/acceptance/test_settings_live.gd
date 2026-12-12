extends NeonTestCase
## S4.6: every setting (CRT, afterglow, shake, reduce motion/flashes, colour-safe, volumes, show
## FPS) applies live the moment it changes and persists through SaveStore (DESIGN §13–§15).


func _reload() -> Dictionary:
	var fresh := SaveGame.new()
	fresh.load_from(SaveStore.path)
	return fresh.settings()


func test_settings_apply_live_and_persist() -> void:
	SaveStore.use_path(SaveStore.path)
	SaveStore.game = SaveGame.new()
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	await wait_frames(2)
	var defaults: Dictionary = SaveGame.defaults()["settings"]
	var heard: Array[String] = []
	var listener := func(key: String, _value: Variant) -> void: heard.append(key)
	SaveStore.setting_changed.connect(listener)

	main.set_setting("crt", false)
	expect_false(main.crt.visible, "CRT off hides the pass at once")
	main.set_setting("afterglow", false)
	expect_false(main.afterglow.enabled, "afterglow off stops the buffer")
	expect_false(main.fx_echo.visible, "and hides the echo layer")
	main.set_setting("shake", 0.35)
	expect_near(main.feel.shake_setting, 0.35, 0.0001, "shake slider applies")
	main.set_setting("reduce_motion", true)
	expect_true(main.feel.reduce_motion, "reduce motion applies")
	main.set_setting("reduce_flashes", true)
	expect_true(FxSettings.reduce_flashes, "reduce flashes applies")
	main.set_setting("color_safe", true)
	expect_true(Palette.color_safe, "colour-safe applies")
	main.set_setting("master", 0.5)
	main.set_setting("music", 0.25)
	main.set_setting("sfx", 0.0)
	expect_near(AudioBuses.level(AudioBuses.MASTER), 0.5, 0.001, "master volume applies")
	expect_near(AudioBuses.level(AudioBuses.MUSIC), 0.25, 0.001, "music volume applies")
	expect_eq(AudioBuses.level(AudioBuses.SFX), 0.0, "sfx at 0 mutes")
	main.set_setting("show_fps", true)
	expect_true(main.hud.show_fps, "show FPS applies")
	expect_eq(heard.size(), 10, "one change signal per setting")

	var saved := _reload()
	expect_eq(saved["crt"], false, "crt persisted")
	expect_eq(saved["afterglow"], false, "afterglow persisted")
	expect_near(float(saved["shake"]), 0.35, 0.0001, "shake persisted")
	expect_eq(saved["reduce_motion"], true, "reduce motion persisted")
	expect_eq(saved["reduce_flashes"], true, "reduce flashes persisted")
	expect_eq(saved["color_safe"], true, "colour-safe persisted")
	expect_near(float(saved["master"]), 0.5, 0.0001, "master persisted")
	expect_near(float(saved["music"]), 0.25, 0.0001, "music persisted")
	expect_near(float(saved["sfx"]), 0.0, 0.0001, "sfx persisted")
	expect_eq(saved["show_fps"], true, "show FPS persisted")

	main.set_setting("not_a_setting", 1)
	expect_eq(heard.size(), 10, "unknown keys are ignored")

	# Back to defaults: live state follows, and nothing leaks into later tests.
	for key: Variant in defaults.keys():
		main.set_setting(str(key), defaults[key])
	expect_true(main.crt.visible, "CRT back on")
	expect_true(main.afterglow.enabled, "afterglow back on")
	expect_false(FxSettings.reduce_flashes, "flashes back")
	expect_false(Palette.color_safe, "palette back")
	expect_near(AudioBuses.level(AudioBuses.SFX), 1.0, 0.001, "sfx unmuted")
	expect_eq(_reload(), defaults, "defaults persisted")
	SaveStore.setting_changed.disconnect(listener)
