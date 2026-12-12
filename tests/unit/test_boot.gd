extends NeonTestCase
## Walking-skeleton checks (S1.1): locked project settings, Main.tscn boots, touch routing.


func test_locked_project_settings() -> void:
	expect_eq(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")), "gl_compatibility", "renderer")
	expect_eq(str(ProjectSettings.get_setting("display/window/stretch/mode")), "canvas_items", "stretch mode")
	expect_eq(str(ProjectSettings.get_setting("display/window/stretch/aspect")), "expand", "stretch aspect")
	expect_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width")), 1440, "viewport width")
	expect_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height")), 1080, "viewport height")
	expect_true(bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch")),
		"touch must emulate mouse so Control nodes keep working")


func test_main_scene_boots() -> void:
	var main := instantiate_scene("res://scenes/Main.tscn")
	if not expect_true(main != null, "Main.tscn instantiates"):
		return
	await wait_frames(3)
	expect_true(main.is_inside_tree(), "Main is inside the tree")
	expect_eq(str(main.name), "Main", "root node name")


## Input routing (DECISIONS D006): a real mouse click fires once; a finger press fires once even
## though Godot also emits an emulated mouse event (device == DEVICE_ID_EMULATION); and a
## browser-synthesised "real" click arriving right after a tap is ignored.
## If headless never dispatches Input.parse_input_event, switch to tree.root.push_input() and push
## the emulated mouse event yourself. Keep the assertions.
func test_input_routing_one_shot_per_press() -> void:
	var main := instantiate_scene("res://scenes/Main.tscn") as Main
	if not expect_true(main != null, "Main.tscn instantiates as Main"):
		return
	await wait_frames(2)
	# V2.1: boot opens the title over the attract battle; a tap there never fires.
	expect_eq(main.run.state, RunController.State.TITLE, "boot shows the title")
	expect_eq(WebHooks.last_state, "TITLE", "WebHooks TITLE")
	_press_mouse(Vector2(300.0, 300.0))
	await wait_frames(2)
	expect_eq(main.shots_fired(), 0, "a click on the title fires nothing")
	expect_true(main.start_mode(RunModes.Mode.RUN), "DEPLOY starts a run")
	_press_mouse(Vector2(300.0, 300.0))
	await wait_frames(2)
	expect_eq(main.shots_fired(), 1, "one real mouse click -> one shot")
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = Vector2(720.0, 400.0)
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	await wait_frames(2)
	expect_eq(main.shots_fired(), 2, "one touch press -> one more shot (emulated mouse ignored)")
	_press_mouse(Vector2(720.0, 400.0))
	await wait_frames(2)
	expect_eq(main.shots_fired(), 2, "browser-style click right after a tap is ignored")


func _press_mouse(at: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.device = 0
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = at
	Input.parse_input_event(click)
	Input.flush_buffered_events()
