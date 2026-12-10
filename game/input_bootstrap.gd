class_name InputBootstrap
extends RefCounted
## Registers the keyboard actions in code (CLAUDE.md: not in project.godot).

const ACTION_KEYS: Dictionary = {
	&"arm_flak": [KEY_1],
	&"arm_plasma": [KEY_2],
	&"arm_rail": [KEY_3],
	&"arm_auto": [KEY_Q],
	&"pause": [KEY_P, KEY_ESCAPE],
	&"restart": [KEY_R],
}


static func register() -> void:
	for action: StringName in ACTION_KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var keys: Array = ACTION_KEYS[action]
		for key: Key in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
