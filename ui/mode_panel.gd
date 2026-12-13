class_name ModePanel
extends Control
## Minimal mode selection on the Game Over / Victory screen (the title screen is S5): DEPLOY,
## DAILY STRIKE (official or practice today) and ENDLESS (locked until the first victory), plus the
## records line, NEW RECORD / unlock flares and a note when the browser won't keep the save.
## Purely visual: Main hit-tests taps through hit().

const BUTTON := Vector2(320.0, 96.0)
const GAP := 30.0
const TOP_SHARE := 0.62
const LABEL_SIZE := 28
const SUB_SIZE := 18
const INFO_SIZE := 22
const MODES: Array[RunModes.Mode] = [RunModes.Mode.RUN, RunModes.Mode.DAILY, RunModes.Mode.ENDLESS]

var run: RunController
var safe_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)
## The last record_run() result (NEW RECORD etc.).
var last_result: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(controller: RunController) -> void:
	run = controller


func apply_layout(safe: Rect2) -> void:
	safe_rect = safe


func showing() -> bool:
	return run != null and run.is_run_over() and not run.paused \
		and run.state_ticks >= roundi(Catalog.RETRY_DELAY_SECONDS / BattleSim.DT)


func button_rect(i: int) -> Rect2:
	var total := BUTTON.x * float(MODES.size()) + GAP * float(MODES.size() - 1)
	var x := safe_rect.get_center().x - total * 0.5 + (BUTTON.x + GAP) * float(i)
	return Rect2(Vector2(x, safe_rect.position.y + safe_rect.size.y * TOP_SHARE), BUTTON)


## The mode whose button is at `at`, or -1.
func hit(at: Vector2) -> int:
	if not showing():
		return -1
	for i: int in MODES.size():
		if button_rect(i).has_point(at):
			return MODES[i]
	return -1


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not showing():
		return
	var game := SaveStore.game
	var font := ThemeDB.fallback_font
	var today := SaveStore.utc_date()
	for i: int in MODES.size():
		var m := MODES[i]
		var rect := button_rect(i)
		var locked := m == RunModes.Mode.ENDLESS and not game.endless_unlocked()
		var color := Palette.CITY_DEAD if locked else Palette.CITY_LINE
		if m == RunModes.Mode.DAILY:
			color = Palette.RARITY_RARE
		draw_rect(rect, Color(Palette.BG_TOP, 0.9), true)
		draw_rect(rect, color, false, 3.0)
		draw_string(font, rect.position + Vector2(0.0, 44.0), RunModes.label(m), HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x, LABEL_SIZE, color)
		var sub := ""
		match m:
			RunModes.Mode.RUN:
				sub = "15 WAVES"
			RunModes.Mode.DAILY:
				sub = RunModes.daily_subtitle(game.daily_done(today), today, game.streak(today))
			RunModes.Mode.ENDLESS:
				sub = "LOCKED  ·  WIN A RUN" if locked else "SCORE ONLY"
		draw_string(font, rect.position + Vector2(0.0, 76.0), sub, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x,
			SUB_SIZE, Color(color, 0.8))
	var r := game.records()
	var info := "BEST %d  ·  BEST WAVE %d  ·  RUNS %d  ·  WINS %d" % [int(r["high_score"]), int(r["best_wave"]),
		int(r["runs"]), int(r["victories"])]
	var y := button_rect(0).end.y + 46.0
	draw_string(font, Vector2(safe_rect.position.x, y), info, HORIZONTAL_ALIGNMENT_CENTER, safe_rect.size.x,
		INFO_SIZE, Color(Palette.HUD_TEXT, 0.8))
	var flares := PackedStringArray()
	if bool(last_result.get("high_score", false)):
		flares.append("NEW RECORD")
	if bool(last_result.get("endless_unlocked", false)):
		flares.append("ENDLESS UNLOCKED")
	match str(last_result.get("daily", "")):
		SaveGame.DAILY_OFFICIAL:
			flares.append("DAILY STRIKE: OFFICIAL SCORE")
			if int(last_result.get("streak", 0)) > 1:
				flares.append("%d-DAY STREAK" % int(last_result["streak"]))
		SaveGame.DAILY_PRACTICE:
			flares.append("DAILY STRIKE: PRACTICE")
	if not flares.is_empty():
		draw_string(font, Vector2(safe_rect.position.x, button_rect(0).position.y - 24.0), "  ·  ".join(flares),
			HORIZONTAL_ALIGNMENT_CENTER, safe_rect.size.x, INFO_SIZE + 4, Palette.RARITY_RARE)
	if not SaveStore.persistent:
		draw_string(font, Vector2(safe_rect.position.x, y + 34.0), "THIS BROWSER WON'T KEEP YOUR RECORDS",
			HORIZONTAL_ALIGNMENT_CENTER, safe_rect.size.x, SUB_SIZE, Color(Palette.HUD_WARN, 0.8))
