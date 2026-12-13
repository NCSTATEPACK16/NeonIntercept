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
const SECONDS_PER_DAY := 86400
## v3 initials top-10 (D044).
const LEADERBOARD_SIZE := 10
const INITIALS_LEN := 3
const INITIALS_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const DEFAULT_INITIALS := "AAA"
## v3.4: the best run's replay (ReplayLog.encode() ints); a bigger list isn't trusted.
const REPLAY_MAX_INTS := 4 + 5 * ReplayLog.MAX_OPS

var data: Dictionary = defaults()
## Where the last load came from: "file", "backup" or "defaults".
var loaded_from: String = "defaults"


static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"records": {"high_score": 0, "best_wave": 0, "runs": 0, "victories": 0, "best_combo": 0},
		"daily": {"date": "", "official_score": -1, "practice_best": 0, "streak": 0, "best_streak": 0,
			"last_official": ""},
		"unlocks": {"endless": false},
		"settings": {"crt": true, "afterglow": true, "shake": 1.0, "reduce_flashes": false,
			"reduce_motion": false, "color_safe": false, "master": 1.0, "music": 0.8, "sfx": 1.0, "show_fps": false},
		"profile": {"initials": DEFAULT_INITIALS},
		"history": [],
		"leaderboard": [],
		"replay": [],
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
	for section: String in ["records", "daily", "unlocks", "settings", "profile"]:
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
	var profile: Dictionary = out["profile"]
	profile["initials"] = clean_initials(str(profile["initials"]))
	var replay_ints: Variant = raw.get("replay", [])
	if typeof(replay_ints) == TYPE_ARRAY and (replay_ints as Array).size() <= REPLAY_MAX_INTS:
		var ints: Array = []
		for v: Variant in replay_ints as Array:
			if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
				ints.clear()
				break
			ints.append(int(v))
		out["replay"] = ints
	var board: Variant = raw.get("leaderboard", [])
	if typeof(board) == TYPE_ARRAY:
		var rows: Array = []
		for entry: Variant in board as Array:
			if typeof(entry) == TYPE_DICTIONARY:
				var row := _board_entry(entry as Dictionary)
				if int(row["score"]) > 0:
					rows.append(row)
		# Highest first; a stable sort keeps the older of two equal scores above.
		var sorted: Array = []
		for row: Variant in rows:
			sorted.insert(_board_slot(sorted, int((row as Dictionary)["score"])), row)
		out["leaderboard"] = sorted.slice(0, LEADERBOARD_SIZE)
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


static func _board_entry(src: Dictionary) -> Dictionary:
	var out := {"initials": DEFAULT_INITIALS, "score": 0, "wave": 0, "mode": MODE_RUN, "utc": ""}
	for key: Variant in out.keys():
		if src.has(key):
			out[key] = _coerce(src[key], out[key])
	out["initials"] = clean_initials(str(out["initials"]))
	return out


## Where a new `score` goes in a board sorted highest first: below every equal or higher score.
static func _board_slot(board: Array, score: int) -> int:
	var i := 0
	while i < board.size() and int((board[i] as Dictionary)["score"]) >= score:
		i += 1
	return i


## Three characters from INITIALS_CHARS, upper-cased; anything else is dropped and the rest is
## padded from DEFAULT_INITIALS ("ab" → "ABA", "" → "AAA").
static func clean_initials(text: String) -> String:
	var out := ""
	for ch: String in text.to_upper():
		if out.length() < INITIALS_LEN and INITIALS_CHARS.contains(ch):
			out += ch
	return out + DEFAULT_INITIALS.substr(out.length())


# ---------------------------------------------------------------- records

func records() -> Dictionary:
	return data["records"]


func daily() -> Dictionary:
	return data["daily"]


func settings() -> Dictionary:
	return data["settings"]


func history() -> Array:
	return data["history"]


func leaderboard() -> Array:
	return data["leaderboard"]


## The initials the next board entry starts with (the last ones entered).
func initials() -> String:
	var profile: Dictionary = data["profile"]
	return str(profile["initials"])


## Whether `score` would make the top 10.
func qualifies(score: int) -> bool:
	var board := leaderboard()
	if score <= 0:
		return false
	return board.size() < LEADERBOARD_SIZE or score > int((board[board.size() - 1] as Dictionary)["score"])


## Adds a qualifying score under the current initials; returns its 0-based rank, or -1.
func add_score(score: int, wave: int, mode: String, utc_time: String) -> int:
	if not qualifies(score):
		return -1
	var board := leaderboard()
	var at := _board_slot(board, score)
	board.insert(at, {"initials": initials(), "score": score, "wave": wave, "mode": mode, "utc": utc_time})
	while board.size() > LEADERBOARD_SIZE:
		board.pop_back()
	return at


## Renames the entry at `rank` and remembers the initials for next time. False for a bad rank.
func set_initials(rank: int, text: String) -> bool:
	var board := leaderboard()
	if rank < 0 or rank >= board.size():
		return false
	var clean := clean_initials(text)
	(board[rank] as Dictionary)["initials"] = clean
	var profile: Dictionary = data["profile"]
	profile["initials"] = clean
	return true


## The best run's replay as ReplayLog.encode() ints ([] for none). The save layer doesn't decode
## it: ReplayLog.decode() validates it where it is played.
func replay() -> Array:
	return data["replay"]


func set_replay(ints: Array) -> void:
	data["replay"] = ints.duplicate()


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
## "daily": DAILY_NONE | DAILY_OFFICIAL | DAILY_PRACTICE, "streak": the daily streak after an official
## run (else 0), "rank": the run's 0-based place in the top 10 (else -1)}.
func record_run(score: int, wave: int, victory: bool, seed_value: int, best_combo: int, mode: String,
		utc_date: String, utc_time: String) -> Dictionary:
	var r := records()
	var result := {"high_score": score > int(r["high_score"]), "best_wave": wave > int(r["best_wave"]),
		"endless_unlocked": false, "daily": DAILY_NONE, "streak": 0, "rank": -1}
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
		if result["daily"] == DAILY_OFFICIAL:
			result["streak"] = int(daily()["streak"])
	result["rank"] = add_score(score, wave, mode, utc_time)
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
		_extend_streak(utc_date)
		return DAILY_OFFICIAL
	d["practice_best"] = maxi(int(d["practice_best"]), score)
	return DAILY_PRACTICE


## v3 (D043): an official Daily Strike on the day after the last one extends the streak; any
## other day starts a new streak of 1.
func _extend_streak(utc_date: String) -> void:
	var d := daily()
	var last := str(d["last_official"])
	if last == utc_date:
		return
	d["streak"] = int(d["streak"]) + 1 if last != "" and last == day_before(utc_date) else 1
	d["best_streak"] = maxi(int(d["best_streak"]), int(d["streak"]))
	d["last_official"] = utc_date


## The streak still alive on `utc_date`: kept while the last official Daily Strike was today or
## yesterday, 0 once a day has been missed.
func streak(utc_date: String) -> int:
	var d := daily()
	var last := str(d["last_official"])
	if last == "" or (last != utc_date and last != day_before(utc_date)):
		return 0
	return int(d["streak"])


## The UTC date before "YYYY-MM-DD" ("" for anything that isn't a date).
static func day_before(utc_date: String) -> String:
	var parts := utc_date.split("-")
	if parts.size() != 3 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return ""
	var year := int(parts[0])
	var month := int(parts[1])
	var day := int(parts[2])
	if year < 1970 or month < 1 or month > 12 or day < 1 or day > days_in_month(year, month):
		return ""
	var unix := Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day, "hour": 12,
		"minute": 0, "second": 0})
	if Time.get_date_string_from_unix_time(unix) != utc_date:
		return ""  # e.g. "2026-1-5": a real day, but not in the save's zero-padded form.
	return Time.get_date_string_from_unix_time(unix - SECONDS_PER_DAY)


static func days_in_month(year: int, month: int) -> int:
	if month == 2:
		var leap := (year % 4 == 0 and year % 100 != 0) or year % 400 == 0
		return 29 if leap else 28
	return 30 if month in [4, 6, 9, 11] else 31


## Whether today's Daily Strike already has its official score.
func daily_done(utc_date: String) -> bool:
	var d := daily()
	return str(d["date"]) == utc_date and int(d["official_score"]) >= 0
