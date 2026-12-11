class_name SaveGame
extends RefCounted
## The save file (DESIGN §15): schema v1 JSON with records, the Daily Strike state, unlocks,
## settings and a run history capped at 20. Writes are atomic (write <path>.tmp, check it parses,
## keep the previous good file as the backup, rename the temp over the file). Loading never crashes:
## a missing or corrupt file falls back to the backup, then to defaults. A version migration hook
## upgrades older files (v0: a flat {high_score, best_wave, runs} dictionary).
## Pure: the caller passes paths, dates and times, so tests run on throwaway files.

const VERSION := 1
const HISTORY_CAP := 20
const MODE_RUN := "run"
const MODE_ENDLESS := "endless"
const MODE_DAILY := "daily"
## record_run() daily outcomes.
const DAILY_NONE := ""
const DAILY_OFFICIAL := "official"
const DAILY_PRACTICE := "practice"

var data: Dictionary = defaults()
## Where the last load came from: "file", "backup" or "defaults".
var loaded_from: String = "defaults"


static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"records": {"high_score": 0, "best_wave": 0, "runs": 0, "victories": 0, "best_combo": 0},
		"daily": {"date": "", "official_score": -1, "practice_best": 0},
		"unlocks": {"endless": false},
		"settings": {"crt": true, "afterglow": true, "shake": 1.0, "reduce_flashes": false,
			"reduce_motion": false, "color_safe": false, "master": 1.0, "music": 0.8, "sfx": 1.0, "show_fps": false},
		"history": [],
	}


## "user://neon_save.json" -> "user://neon_save.bak.json"
static func backup_path(path: String) -> String:
	return path.get_basename() + ".bak." + path.get_extension()


static func temp_path(path: String) -> String:
	return path + ".tmp"


# ---------------------------------------------------------------- load / save

## Loads `path`, else its backup, else defaults. Never fails.
func load_from(path: String) -> String:
	var parsed := read_file(path)
	if not parsed.is_empty():
		data = parsed
		loaded_from = "file"
		return loaded_from
	parsed = read_file(backup_path(path))
	if not parsed.is_empty():
		data = parsed
		loaded_from = "backup"
		return loaded_from
	data = defaults()
	loaded_from = "defaults"
	return loaded_from


## A valid, migrated, sanitised save from `path`, or {} when missing or unreadable.
static func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	return parse(text)


## Parses save text: {} when it isn't a JSON object or can't be migrated.
static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var raw: Variant = json.data
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var migrated := migrate(raw as Dictionary)
	if migrated.is_empty():
		return {}
	return sanitise(migrated)


## Writes atomically. Returns OK or the first error.
func save_to(path: String) -> Error:
	var tmp := temp_path(path)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	if read_file(tmp).is_empty():
		return ERR_FILE_CORRUPT
	var dir_path := ProjectSettings.globalize_path(path.get_base_dir())
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path) and not read_file(path).is_empty():
		var copied := DirAccess.copy_absolute(abs_path, ProjectSettings.globalize_path(backup_path(path)))
		if copied != OK:
			return copied
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), abs_path)
	if err != OK and DirAccess.dir_exists_absolute(dir_path):
		# Some platforms refuse to rename over an existing file: the backup already holds it.
		DirAccess.remove_absolute(abs_path)
		err = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), abs_path)
	return err


# ---------------------------------------------------------------- migration

## The version hook: brings any known older layout up to VERSION. {} when it can't.
static func migrate(raw: Dictionary) -> Dictionary:
	var version := int(raw.get("version", 0))
	var out := raw.duplicate(true)
	if version == 0:
		out = _migrate_v0(out)
		version = 1
	if version > VERSION:
		return {}
	out["version"] = VERSION
	return out


## v0 (pre-release builds): a flat dictionary {high_score, best_wave, runs[, victories]}.
static func _migrate_v0(raw: Dictionary) -> Dictionary:
	var out := defaults()
	var records: Dictionary = out["records"]
	for key: String in ["high_score", "best_wave", "runs", "victories", "best_combo"]:
		if raw.has(key):
			records[key] = int(raw[key])
	var unlocks: Dictionary = out["unlocks"]
	unlocks["endless"] = int(records["victories"]) > 0
	return out


## Fills missing keys from defaults and coerces types, so the rest of the game can trust it.
static func sanitise(raw: Dictionary) -> Dictionary:
	var out := defaults()
	for section: String in ["records", "daily", "unlocks", "settings"]:
		var have: Variant = raw.get(section, {})
		if typeof(have) != TYPE_DICTIONARY:
			continue
		var dst: Dictionary = out[section]
		var src: Dictionary = have
		for key: Variant in dst.keys():
			if src.has(key):
				dst[key] = _coerce(src[key], dst[key])
	var hist: Variant = raw.get("history", [])
	if typeof(hist) == TYPE_ARRAY:
		var entries: Array = []
		for entry: Variant in hist as Array:
			if typeof(entry) == TYPE_DICTIONARY:
				entries.append(_history_entry(entry as Dictionary))
		out["history"] = entries.slice(maxi(0, entries.size() - HISTORY_CAP))
	return out


static func _coerce(value: Variant, like: Variant) -> Variant:
	match typeof(like):
		TYPE_BOOL:
			return bool(value) if typeof(value) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] else like
		TYPE_INT:
			return int(value) if typeof(value) in [TYPE_INT, TYPE_FLOAT] else like
		TYPE_FLOAT:
			return float(value) if typeof(value) in [TYPE_INT, TYPE_FLOAT] else like
		TYPE_STRING:
			return str(value) if typeof(value) == TYPE_STRING else like
	return like


static func _history_entry(src: Dictionary) -> Dictionary:
	var out := {"score": 0, "wave": 0, "victory": false, "seed": 0, "mode": MODE_RUN, "utc": ""}
	for key: Variant in out.keys():
		if src.has(key):
			out[key] = _coerce(src[key], out[key])
	return out


# ---------------------------------------------------------------- records

func records() -> Dictionary:
	return data["records"]


func daily() -> Dictionary:
	return data["daily"]


func settings() -> Dictionary:
	return data["settings"]


func history() -> Array:
	return data["history"]


func endless_unlocked() -> bool:
	var unlocks: Dictionary = data["unlocks"]
	return bool(unlocks["endless"])


func set_setting(key: String, value: Variant) -> bool:
	var s := settings()
	if not s.has(key):
		return false
	s[key] = _coerce(value, s[key])
	return true


## Records a finished run (score, wave reached, victory, seed, best combo, mode, UTC date and time).
## Returns what changed: {"high_score": bool, "best_wave": bool, "endless_unlocked": bool,
## "daily": DAILY_NONE | DAILY_OFFICIAL | DAILY_PRACTICE}.
func record_run(score: int, wave: int, victory: bool, seed_value: int, best_combo: int, mode: String,
		utc_date: String, utc_time: String) -> Dictionary:
	var r := records()
	var result := {"high_score": score > int(r["high_score"]), "best_wave": wave > int(r["best_wave"]),
		"endless_unlocked": false, "daily": DAILY_NONE}
	r["high_score"] = maxi(int(r["high_score"]), score)
	r["best_wave"] = maxi(int(r["best_wave"]), wave)
	r["runs"] = int(r["runs"]) + 1
	r["best_combo"] = maxi(int(r["best_combo"]), best_combo)
	if victory:
		r["victories"] = int(r["victories"]) + 1
		if not endless_unlocked():
			var unlocks: Dictionary = data["unlocks"]
			unlocks["endless"] = true
			result["endless_unlocked"] = true
	if mode == MODE_DAILY:
		result["daily"] = _record_daily(score, utc_date)
	var h := history()
	h.append({"score": score, "wave": wave, "victory": victory, "seed": seed_value, "mode": mode,
		"utc": utc_time})
	while h.size() > HISTORY_CAP:
		h.pop_front()
	return result


## The first completed Daily Strike of a UTC date is official; later ones are practice.
func _record_daily(score: int, utc_date: String) -> String:
	var d := daily()
	if str(d["date"]) != utc_date:
		d["date"] = utc_date
		d["official_score"] = -1
		d["practice_best"] = 0
	if int(d["official_score"]) < 0:
		d["official_score"] = score
		return DAILY_OFFICIAL
	d["practice_best"] = maxi(int(d["practice_best"]), score)
	return DAILY_PRACTICE


## Whether today's Daily Strike already has its official score.
func daily_done(utc_date: String) -> bool:
	var d := daily()
	return str(d["date"]) == utc_date and int(d["official_score"]) >= 0
