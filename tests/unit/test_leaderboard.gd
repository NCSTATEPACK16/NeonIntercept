extends NeonTestCase
## v3.3 (D044): the initials top 10 in the save, and the initials editor model.

const PATH := "user://neon_save_board.json"
const TIME := "2026-12-12T20:00:00"


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	for p: String in [PATH, SaveGame.backup_path(PATH), SaveGame.temp_path(PATH)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _scores(g: SaveGame) -> Array[int]:
	var out: Array[int] = []
	for row: Variant in g.leaderboard():
		out.append(int((row as Dictionary)["score"]))
	return out


func test_clean_initials() -> void:
	expect_eq(SaveGame.clean_initials("ace"), "ACE", "upper-cased")
	expect_eq(SaveGame.clean_initials("a!c?e"), "ACE", "junk dropped")
	expect_eq(SaveGame.clean_initials("ab"), "ABA", "padded from the default")
	expect_eq(SaveGame.clean_initials(""), "AAA", "empty is the default")
	expect_eq(SaveGame.clean_initials("r2d2"), "R2D", "digits kept, three characters")


func test_board_orders_caps_and_ranks() -> void:
	var g := SaveGame.new()
	expect_false(g.qualifies(0), "a zero score never qualifies")
	expect_eq(g.add_score(500, 3, SaveGame.MODE_RUN, TIME), 0, "first entry is rank 0")
	expect_eq(g.add_score(900, 5, SaveGame.MODE_RUN, TIME), 0, "a higher score goes on top")
	expect_eq(g.add_score(500, 4, SaveGame.MODE_DAILY, TIME), 2, "a tie goes below the older score")
	for i: int in 7:
		g.add_score(100 + i, 1, SaveGame.MODE_RUN, TIME)
	expect_eq(g.leaderboard().size(), SaveGame.LEADERBOARD_SIZE, "full at ten")
	expect_false(g.qualifies(99), "below the tenth (100) doesn't qualify")
	expect_false(g.qualifies(100), "equal to the tenth doesn't either")
	expect_true(g.qualifies(101), "above the tenth does")
	expect_eq(g.add_score(450, 2, SaveGame.MODE_RUN, TIME), 3, "a new fourth place")
	expect_eq(g.leaderboard().size(), SaveGame.LEADERBOARD_SIZE, "still ten")
	expect_eq(_scores(g), [900, 500, 500, 450, 106, 105, 104, 103, 102, 101] as Array[int], "sorted, lowest dropped")


func test_initials_follow_the_profile() -> void:
	var g := SaveGame.new()
	var rank := g.add_score(700, 6, SaveGame.MODE_RUN, TIME)
	expect_eq(str((g.leaderboard()[rank] as Dictionary)["initials"]), "AAA", "default initials")
	expect_true(g.set_initials(rank, "kat"), "renamed")
	expect_eq(str((g.leaderboard()[rank] as Dictionary)["initials"]), "KAT", "cleaned and stored")
	expect_eq(g.initials(), "KAT", "remembered")
	var next := g.add_score(800, 7, SaveGame.MODE_RUN, TIME)
	expect_eq(str((g.leaderboard()[next] as Dictionary)["initials"]), "KAT", "the next entry starts with them")
	expect_false(g.set_initials(42, "ZZZ"), "a bad rank is refused")


func test_record_run_reports_the_rank() -> void:
	var g := SaveGame.new()
	var r := g.record_run(1200, 4, false, 9, 2, SaveGame.MODE_RUN, "2026-12-12", TIME)
	expect_eq(int(r["rank"]), 0, "first run ranks")
	expect_eq(int(g.record_run(0, 1, false, 9, 0, SaveGame.MODE_RUN, "2026-12-12", TIME)["rank"]), -1,
		"a zero run doesn't")
	var row: Dictionary = g.leaderboard()[0]
	expect_eq(int(row["wave"]), 4, "wave stored")
	expect_eq(str(row["mode"]), SaveGame.MODE_RUN, "mode stored")
	expect_eq(str(row["utc"]), TIME, "time stored")


func test_board_roundtrip_and_sanitise() -> void:
	var g := SaveGame.new()
	g.set_initials(g.add_score(300, 2, SaveGame.MODE_RUN, TIME), "BOB")
	g.set_initials(g.add_score(600, 3, SaveGame.MODE_ENDLESS, TIME), "AMY")
	expect_eq(g.save_to(PATH), OK, "saved")
	var back := SaveGame.new()
	back.load_from(PATH)
	expect_eq(_scores(back), [600, 300] as Array[int], "board survives")
	expect_eq(str((back.leaderboard()[0] as Dictionary)["initials"]), "AMY", "initials survive")
	expect_eq(back.initials(), "AMY", "profile survives")
	var rows: Array = []
	for i: int in 14:
		rows.append({"initials": "x%d" % i, "score": 10 * i, "wave": "w", "mode": 3})
	rows.append("junk")
	rows.append({"initials": "neg", "score": -5})
	var clean := SaveGame.sanitise({"leaderboard": rows, "profile": {"initials": "??"}})
	var board: Array = clean["leaderboard"]
	expect_eq(board.size(), SaveGame.LEADERBOARD_SIZE, "capped at ten; junk and non-positive dropped")
	expect_eq(int((board[0] as Dictionary)["score"]), 130, "sorted highest first")
	expect_eq(str((board[0] as Dictionary)["initials"]), "X13", "initials cleaned")
	expect_eq(int((board[0] as Dictionary)["wave"]), 0, "bad wave -> default")
	expect_eq(str((board[0] as Dictionary)["mode"]), SaveGame.MODE_RUN, "bad mode -> default")
	expect_eq(str((clean["profile"] as Dictionary)["initials"]), "AAA", "bad profile initials -> default")
	var old := SaveGame.sanitise({"records": {"high_score": 5}})
	expect_eq((old["leaderboard"] as Array).size(), 0, "a pre-v3 save gains an empty board")


func test_entry_model() -> void:
	var e := InitialsEntry.new(2, "KAT")
	expect_eq(e.text(), "KAT", "starts from the given initials")
	expect_false(e.focused, "unfocused until touched")
	e.cycle(0, 1)
	expect_eq(e.text(), "LAT", "up steps K -> L")
	e.cycle(1, -1)
	expect_eq(e.text(), "L9T", "down from A wraps to 9")
	expect_eq(e.cursor, 1, "cycling moves the cursor")
	e.cycle(2, 1)
	e.cycle(2, -1)
	expect_eq(e.letter(2), "T", "up then down is a no-op")
	var before := e.revision
	e.cursor = 0
	expect_true(e.type_char("z"), "typing a letter")
	expect_eq(e.text(), "Z9T", "typed, upper-cased")
	expect_eq(e.cursor, 1, "and advanced")
	expect_true(e.focused, "typing focuses")
	expect_true(e.revision > before, "a change bumps the revision")
	expect_false(e.type_char("!"), "junk refused")
	expect_false(e.type_char("ab"), "one character at a time")
	e.type_char("0")
	e.type_char("Q")
	e.type_char("W")
	expect_eq(e.text(), "Z0W", "the last slot keeps taking keys")
	e.back()
	e.back()
	e.back()
	expect_eq(e.cursor, 0, "back stops at the first slot")
	e.move(5)
	expect_eq(e.cursor, 2, "move clamps")


func test_title_board_cycle_and_rows() -> void:
	expect_eq(TitleScreen.board_mix(0.0), 0.0, "logo first")
	expect_eq(TitleScreen.board_mix(TitleScreen.BOARD_FIRST - 0.01), 0.0, "logo until BOARD_FIRST")
	expect_eq(TitleScreen.board_mix(TitleScreen.BOARD_FIRST + TitleScreen.BOARD_HOLD * 0.5), 1.0, "then the board")
	expect_eq(TitleScreen.board_mix(TitleScreen.BOARD_FIRST + TitleScreen.BOARD_HOLD + 1.0), 0.0, "then the logo again")
	var again := TitleScreen.BOARD_FIRST + TitleScreen.BOARD_HOLD + TitleScreen.LOGO_HOLD + TitleScreen.BOARD_HOLD * 0.5
	expect_eq(TitleScreen.board_mix(again), 1.0, "and round again")
	var mid := TitleScreen.board_mix(TitleScreen.BOARD_FIRST + TitleScreen.BOARD_FADE * 0.5)
	expect_true(mid > 0.0 and mid < 1.0, "cross-fades")
	expect_eq(TitleScreen.board_row(0, {"initials": "ACE", "score": 48210, "wave": 11, "mode": "run"}),
		"1  ACE  48210  W11", "a run row")
	expect_eq(TitleScreen.board_row(3, {"initials": "ZED", "score": 900, "wave": 20, "mode": "endless"}),
		"4  ZED  900  W20  ENDLESS", "a tagged row")
	expect_eq(ModePanel.punch_scale(0.0), 1.0 + ModePanel.PUNCH, "punch starts big")
	expect_eq(ModePanel.punch_scale(1.0), 1.0, "and settles")
