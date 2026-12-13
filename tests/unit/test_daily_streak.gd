extends NeonTestCase
## v3.2 (D043): the Daily Strike streak counts consecutive UTC days with an official attempt. It
## survives a save roundtrip, sanitises bad types, shows on the DAILY button and stays alive until
## a whole UTC day is missed.

const PATH := "user://neon_save_streak.json"
const TIME := "2026-12-11T09:30:00"


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	for p: String in [PATH, SaveGame.backup_path(PATH), SaveGame.temp_path(PATH)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _daily(g: SaveGame, date: String, score: int = 1000) -> Dictionary:
	return g.record_run(score, 6, false, 5, 2, SaveGame.MODE_DAILY, date, TIME)


func test_day_before() -> void:
	expect_eq(SaveGame.day_before("2026-12-12"), "2026-12-11", "plain day")
	expect_eq(SaveGame.day_before("2026-03-01"), "2026-02-28", "end of February")
	expect_eq(SaveGame.day_before("2028-03-01"), "2028-02-29", "leap year")
	expect_eq(SaveGame.day_before("2027-01-01"), "2026-12-31", "new year")
	expect_eq(SaveGame.day_before(""), "", "empty")
	expect_eq(SaveGame.day_before("nonsense"), "", "not a date")
	expect_eq(SaveGame.day_before("2026-13-40"), "", "impossible date")
	expect_eq(SaveGame.day_before("2026-02-30"), "", "no 30 February")
	expect_eq(SaveGame.day_before("2026-1-5"), "", "not zero-padded")
	expect_eq(SaveGame.days_in_month(2100, 2), 28, "2100 is not a leap year")
	expect_eq(SaveGame.days_in_month(2000, 2), 29, "2000 is")


func test_consecutive_days_extend_the_streak() -> void:
	var g := SaveGame.new()
	expect_eq(g.streak("2026-12-10"), 0, "no streak yet")
	expect_eq(int(_daily(g, "2026-12-10")["streak"]), 1, "day one")
	expect_eq(int(_daily(g, "2026-12-10")["streak"]), 0, "practice reports no streak")
	expect_eq(g.streak("2026-12-10"), 1, "still one after practice")
	expect_eq(int(_daily(g, "2026-12-11")["streak"]), 2, "day two")
	expect_eq(int(_daily(g, "2026-12-12")["streak"]), 3, "day three")
	expect_eq(g.streak("2026-12-12"), 3, "alive today")
	expect_eq(g.streak("2026-12-13"), 3, "alive tomorrow, before playing")
	expect_eq(g.streak("2026-12-14"), 0, "a missed day breaks it")
	expect_eq(int(_daily(g, "2026-12-14")["streak"]), 1, "a new streak starts at one")
	expect_eq(int(g.daily()["best_streak"]), 3, "best streak kept")


func test_normal_runs_do_not_touch_the_streak() -> void:
	var g := SaveGame.new()
	_daily(g, "2026-12-10")
	var r := g.record_run(500, 3, false, 1, 1, SaveGame.MODE_RUN, "2026-12-11", TIME)
	expect_eq(int(r["streak"]), 0, "not a daily")
	expect_eq(g.streak("2026-12-11"), 1, "unchanged")


func test_streak_roundtrip_and_sanitise() -> void:
	var g := SaveGame.new()
	_daily(g, "2026-12-11")
	_daily(g, "2026-12-12")
	expect_eq(g.save_to(PATH), OK, "saved")
	var back := SaveGame.new()
	back.load_from(PATH)
	expect_eq(back.streak("2026-12-12"), 2, "streak survives a roundtrip")
	expect_eq(int(back.daily()["best_streak"]), 2, "best survives")
	var bad := SaveGame.sanitise({"daily": {"streak": "lots", "best_streak": 4.0, "last_official": 7}})
	var d: Dictionary = bad["daily"]
	expect_eq(d["streak"], 0, "bad streak -> default")
	expect_eq(d["best_streak"], 4, "float -> int")
	expect_eq(d["last_official"], "", "bad date -> default")
	var old := SaveGame.sanitise({"daily": {"date": "2026-12-01", "official_score": 10, "practice_best": 0}})
	expect_eq((old["daily"] as Dictionary)["streak"], 0, "a pre-v3 save gains a zero streak")


func test_labels() -> void:
	expect_eq(RunModes.daily_subtitle(false, "2026-12-12", 0), "OFFICIAL  ·  2026-12-12", "no streak shows the date")
	expect_eq(RunModes.daily_subtitle(false, "2026-12-12", 4), "OFFICIAL  ·  STREAK 4", "streak replaces the date")
	expect_eq(RunModes.daily_subtitle(true, "2026-12-12", 4), "PRACTICE  ·  STREAK 4", "practice")
	expect_eq(TitleScreen.records_text(900, 7, 3, 2), "BEST 900  ·  BEST WAVE 7  ·  RUNS 3  ·  DAILY STREAK 2",
		"records line shows a live streak")
	expect_eq(TitleScreen.records_text(900, 7, 3), "BEST 900  ·  BEST WAVE 7  ·  RUNS 3", "no streak, no suffix")
