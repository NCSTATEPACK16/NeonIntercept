class_name RunModes
extends RefCounted
## The three ways to play (DESIGN §7): a standard 15-wave run (DEPLOY), Endless (unlocked by the
## first victory: waves continue past 15, score only) and the Daily Strike (seeded by the UTC date,
## so everyone faces the same waves and draft offers; the first completed attempt is official).

enum Mode { RUN, ENDLESS, DAILY }

const DAILY_PREFIX := "NEON-"


## The Daily Strike run seed for a UTC date "YYYY-MM-DD": hash("NEON-" + date), kept positive.
static func daily_seed(utc_date: String) -> int:
	return (DAILY_PREFIX + utc_date).hash() & 0x7FFFFFFF


## The SaveGame mode string for history and records.
static func save_name(mode: Mode) -> String:
	match mode:
		Mode.ENDLESS:
			return SaveGame.MODE_ENDLESS
		Mode.DAILY:
			return SaveGame.MODE_DAILY
	return SaveGame.MODE_RUN


static func label(mode: Mode) -> String:
	match mode:
		Mode.ENDLESS:
			return "ENDLESS"
		Mode.DAILY:
			return "DAILY STRIKE"
	return "DEPLOY"


## Endless never ends in VICTORY; the other modes end after wave 15.
static func has_last_wave(mode: Mode) -> bool:
	return mode != Mode.ENDLESS


## The DAILY STRIKE button's second line: official or practice, and the live streak (v3, D043)
## in place of the date once there is one.
static func daily_subtitle(done: bool, utc_date: String, streak: int) -> String:
	var kind := "PRACTICE" if done else "OFFICIAL"
	if streak > 0:
		return "%s  ·  STREAK %d" % [kind, streak]
	return "%s  ·  %s" % [kind, utc_date]
