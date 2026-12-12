extends Node
## Autoload `SaveStore`: the game's one SaveGame, loaded at boot from user://neon_save.json and
## written atomically after every change (DESIGN §15). Supplies the UTC clock for records. On the
## web, user:// lives in IndexedDB; `persistent` is false when the browser won't keep it (the run
## screens show a non-blocking note).

## Emitted after a setting changes and is saved; Main applies settings live from it.
signal setting_changed(key: String, value: Variant)

const DEFAULT_PATH := "user://neon_save.json"

var path: String = DEFAULT_PATH
var game: SaveGame = SaveGame.new()
var persistent: bool = true


func _ready() -> void:
	persistent = OS.is_userfs_persistent()
	game.load_from(path)


## Points the store at another file and loads it (the test runner uses a throwaway file).
func use_path(new_path: String) -> void:
	path = new_path
	game = SaveGame.new()
	game.load_from(path)


func save() -> Error:
	return game.save_to(path)


func utc_date() -> String:
	return Time.get_date_string_from_system(true)


func utc_time() -> String:
	return Time.get_datetime_string_from_system(true)


## Records a finished run and saves. See SaveGame.record_run for the result.
func record_run(score: int, wave: int, victory: bool, seed_value: int, best_combo: int, mode: String) -> Dictionary:
	var result := game.record_run(score, wave, victory, seed_value, best_combo, mode, utc_date(), utc_time())
	save()
	return result


func set_setting(key: String, value: Variant) -> void:
	if game.set_setting(key, value):
		save()
		setting_changed.emit(key, game.settings()[key])
