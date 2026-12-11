class_name AudioBuses
extends RefCounted
## The Music and SFX buses (both send to Master) and the settings volume sliders (DESIGN §13/§14).

const MUSIC := &"Music"
const SFX := &"SFX"
const MASTER := &"Master"
## Slider 0 mutes; anything above maps linearly to gain, floored here.
const MIN_LINEAR := 0.0001


static func ensure() -> void:
	for bus_name: StringName in [MUSIC, SFX]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, MASTER)


## Bus volumes from the 0..1 sliders (0 mutes).
static func set_volumes(master: float, music: float, sfx: float) -> void:
	ensure()
	set_level(MASTER, master)
	set_level(MUSIC, music)
	set_level(SFX, sfx)


static func set_level(bus_name: StringName, level: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var v := clampf(level, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, v <= 0.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, MIN_LINEAR)))


## The slider level a bus is at now (0 when muted).
static func level(bus_name: StringName) -> float:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0 or AudioServer.is_bus_mute(idx):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(idx))
