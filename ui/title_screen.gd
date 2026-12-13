class_name TitleScreen
extends Control
## V2.1 title screen, drawn over the attract battle (RunController.attract, State.TITLE): cinematic
## letterbox bars with a travelling glint, the TitleLogo build-in, and three buttons: DEPLOY (big,
## centred at DEPLOY_Y, where the web smoke test taps), DAILY STRIKE and ENDLESS (locked until the
## first victory). Records sit in the bottom bar; a blinking DEMO tag sits top-right (the top-left
## 120×80 stays free). It shows itself while the run is in TITLE and fades out over FADE_SECONDS
## once a run starts. v3 (D044): once the save has a top 10, the logo and a HIGH SCORES board take
## turns in the logo's place (board_mix()). Purely visual: Main hit-tests taps through hit().

const MODES: Array[RunModes.Mode] = [RunModes.Mode.RUN, RunModes.Mode.DAILY, RunModes.Mode.ENDLESS]
## Letterbox bar height as a share of the window height (about 2.35:1 on a 4:3 window).
const BAR_SHARE := 0.11
const BAR_ALPHA := 0.94
const FADE_SECONDS := 0.6
## DEPLOY's centre as a share of the safe rect's height (the smoke test taps 55 %).
const DEPLOY_Y := 0.55
const DEPLOY_SIZE := Vector2(460.0, 116.0)
const SMALL_Y := 0.715
const SMALL_SIZE := Vector2(330.0, 88.0)
const SMALL_GAP := 36.0
const LABEL_HEIGHT := 44.0
const SMALL_LABEL_HEIGHT := 26.0
const SUB_HEIGHT := 14.0
const INFO_HEIGHT := 16.0
const DEMO_HEIGHT := 18.0
const DEMO_HZ := 1.2
## Corner brackets: arm length, and how far they breathe out from the button.
const BRACKET := 22.0
const BRACKET_BREATHE := 6.0
const BREATHE_HZ := 0.9
## The buttons appear once the logo has mostly landed.
const MENU_DELAY := 0.9
const MENU_IN := 0.35
const GLINT_SPEED := 0.22
## v3 board cycle: first shown BOARD_FIRST s into the title, then BOARD_HOLD s of board for every
## LOGO_HOLD s of logo, cross-fading over BOARD_FADE s.
const BOARD_FIRST := 7.0
const BOARD_HOLD := 6.0
const LOGO_HOLD := 9.0
const BOARD_FADE := 0.5
const BOARD_TITLE_HEIGHT := 30.0
const BOARD_ROW_HEIGHT := 20.0
const BOARD_ROW_STEP := 36.0
const BOARD_COLUMN_GAP := 70.0
const BOARD_ROWS := 5
## The board sits on a dark panel so the attract battle behind it can't swallow the rows.
const BOARD_PAD := Vector2(48.0, 26.0)
const BOARD_PANEL_ALPHA := 0.8

var run: RunController
var logo: TitleLogo
var safe_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)
## 0 hidden … 1 fully shown.
var fade: float = 0.0
var time: float = 0.0
## Visual QA freezes the clocks.
var age_scale: float = 1.0
## Visual QA: no fades; the title is fully up or fully gone at once.
var instant: bool = false
var _was_showing: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func bind(controller: RunController, title_logo: TitleLogo) -> void:
	run = controller
	logo = title_logo


func apply_layout(safe: Rect2) -> void:
	safe_rect = safe
	queue_redraw()


## True while the title should be up: the attract battle is running and the game isn't paused.
func wanted() -> bool:
	return run != null and run.state == RunController.State.TITLE


## True once the menu is fully up (keyboard and the build-in skip use it).
func interactive() -> bool:
	return wanted() and fade >= 0.5 and time >= MENU_DELAY


## True while the buttons take taps: the whole time the run is in TITLE, so a tap on DEPLOY never
## waits for the fade or the build-in.
func accepting() -> bool:
	return wanted()


## Restarts the build-in (a fresh visit to the title).
func replay() -> void:
	time = 0.0
	if logo != null:
		logo.replay()


## Skips the build-in: logo landed, menu up (a tap during the build-in, or ?autotest=1).
func skip_intro() -> void:
	time = maxf(time, MENU_DELAY + MENU_IN)
	if logo != null:
		logo.time = maxf(logo.time, TitleLogo.build_seconds())


## Jumps to the current target with no fade (QA, tests).
func snap() -> void:
	fade = 1.0 if wanted() else 0.0
	_sync()


func button_rect(i: int) -> Rect2:
	var c := safe_rect.get_center().x
	if i == 0:
		var y := safe_rect.position.y + safe_rect.size.y * DEPLOY_Y
		return Rect2(Vector2(c - DEPLOY_SIZE.x * 0.5, y - DEPLOY_SIZE.y * 0.5), DEPLOY_SIZE)
	var total := SMALL_SIZE.x * 2.0 + SMALL_GAP
	var x := c - total * 0.5 + (SMALL_SIZE.x + SMALL_GAP) * float(i - 1)
	var sy := safe_rect.position.y + safe_rect.size.y * SMALL_Y
	return Rect2(Vector2(x, sy - SMALL_SIZE.y * 0.5), SMALL_SIZE)


## The mode whose button is at `at`, or -1. A locked ENDLESS still reports (Main refuses it).
func hit(at: Vector2) -> int:
	if not accepting():
		return -1
	for i: int in MODES.size():
		if button_rect(i).grow(8.0).has_point(at):
			return MODES[i]
	return -1


func _process(delta: float) -> void:
	var target := 1.0 if wanted() else 0.0
	if target > 0.0 and fade <= 0.0:
		replay()
	fade = target if instant else move_toward(fade, target, delta / FADE_SECONDS)
	time += delta * age_scale
	_sync()
	if visible:
		queue_redraw()


## 0 = the logo, 1 = the HIGH SCORES board, at title time `t` (cross-fades at the edges).
static func board_mix(t: float) -> float:
	var into := t - BOARD_FIRST
	if into < 0.0:
		return 0.0
	var phase := fmod(into, BOARD_HOLD + LOGO_HOLD)
	if phase >= BOARD_HOLD:
		return 0.0
	return minf(smoothstep(0.0, BOARD_FADE, phase), 1.0 - smoothstep(BOARD_HOLD - BOARD_FADE, BOARD_HOLD, phase))


## The board's share right now: none while the save has no top 10.
func board_share() -> float:
	return board_mix(time) if not SaveStore.game.leaderboard().is_empty() else 0.0


## One board row: "1  ACE  48210  W11" plus a mode tag (DAILY / ENDLESS).
static func board_row(rank: int, row: Dictionary) -> String:
	var out := "%d  %s  %d  W%d" % [rank + 1, str(row["initials"]), int(row["score"]), int(row["wave"])]
	match str(row["mode"]):
		SaveGame.MODE_DAILY:
			out += "  DAILY"
		SaveGame.MODE_ENDLESS:
			out += "  ENDLESS"
	return out


func _sync() -> void:
	visible = fade > 0.0
	if logo != null and (visible or _was_showing):
		logo.visible = visible
		logo.modulate.a = fade * (1.0 - board_share())
		# Leaving: the logo lifts and grows slightly as it fades.
		var lift := 1.0 - fade
		logo.scale = Vector2.ONE * (1.0 + 0.08 * lift)
		logo.pivot_offset = logo.center()
		logo.position = Vector2(0.0, -40.0 * lift)
	_was_showing = visible


## 0..1: the menu's entrance at time `t`.
static func menu_progress(t: float) -> float:
	return clampf((t - MENU_DELAY) / MENU_IN, 0.0, 1.0)


func _draw() -> void:
	var full := get_rect()
	var bar := full.size.y * BAR_SHARE * smoothstep(0.0, 1.0, fade)
	var batch := NeonBatch.new()
	draw_rect(Rect2(full.position, Vector2(full.size.x, bar)), Color(Palette.BG_TOP, BAR_ALPHA))
	draw_rect(Rect2(Vector2(full.position.x, full.end.y - bar), Vector2(full.size.x, bar)), Color(Palette.BG_TOP, BAR_ALPHA))
	var edge := Color(Palette.CITY_LINE, 0.35 * fade)
	batch.add_line(Vector2(full.position.x, bar), Vector2(full.end.x, bar), edge, 0.4)
	batch.add_line(Vector2(full.position.x, full.end.y - bar), Vector2(full.end.x, full.end.y - bar), edge, 0.4)
	# A glint runs along each bar edge in opposite directions.
	var g := fmod(time * GLINT_SPEED, 1.0)
	var gx := full.position.x + full.size.x * g
	var glint := Color(Palette.BLAST_CORE_A, 0.8 * fade)
	batch.add_line(Vector2(gx - 60.0, bar), Vector2(gx + 60.0, bar), glint, 0.5)
	var gx2 := full.end.x - full.size.x * g
	batch.add_line(Vector2(gx2 - 60.0, full.end.y - bar), Vector2(gx2 + 60.0, full.end.y - bar), glint, 0.5)
	# DEMO tag, top right inside the bar (v3.4: the replay tag and its live score during a replay).
	var tag := demo_tag()
	var replaying := run != null and run.replay != null
	if replaying or fmod(time * DEMO_HZ, 1.0) < 0.6:
		VectorFont.add_to(batch, tag, Vector2(safe_rect.end.x - 24.0 - VectorFont.measure(tag, DEMO_HEIGHT),
			maxf(bar * 0.5 - DEMO_HEIGHT * 0.5, safe_rect.position.y + 12.0)), DEMO_HEIGHT,
			Color(Palette.RARITY_RARE if replaying else Palette.HUD_WARN, fade))
	var board := board_share() * fade
	if board > 0.0:
		_board(batch, board)
	var menu := menu_progress(time) * fade
	if menu > 0.0:
		for i: int in MODES.size():
			_button(batch, i, menu)
		_records(batch, full, bar, menu)
	batch.flush(self)


func _button(batch: NeonBatch, i: int, k: float) -> void:
	var m := MODES[i]
	var rect := button_rect(i)
	# Entrance: buttons rise 30 px into place.
	rect.position.y += 30.0 * (1.0 - k)
	var locked := m == RunModes.Mode.ENDLESS and not SaveStore.game.endless_unlocked()
	var color := Palette.CITY_LINE
	if m == RunModes.Mode.DAILY:
		color = Palette.RARITY_RARE
	elif locked:
		color = Palette.CITY_DEAD
	draw_rect(rect, Color(Palette.BG_TOP, 0.82 * k))
	draw_rect(rect, Color(color, 0.10 * k))
	batch.add_closed(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x, rect.end.y)]), Color(color, 0.55 * k), 0.4)
	var b := BRACKET_BREATHE * (0.5 + 0.5 * sin(time * TAU * BREATHE_HZ)) if i == 0 else 0.0
	var r := rect.grow(4.0 + b)
	var arm := BRACKET
	var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var dirs: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for n: int in 4:
		var p := corners[n]
		batch.add_polyline(PackedVector2Array([p + Vector2(dirs[n].x * arm, 0.0), p, p + Vector2(0.0, dirs[n].y * arm)]),
			Color(color, k), 0.8)
	var label := RunModes.label(m)
	var h := LABEL_HEIGHT if i == 0 else SMALL_LABEL_HEIGHT
	var c := rect.get_center()
	VectorFont.add_to(batch, label, Vector2(c.x - VectorFont.measure(label, h) * 0.5, c.y - h * 0.5 - SUB_HEIGHT * 0.6),
		h, Color(color, k))
	var sub := _sub(m, locked)
	VectorFont.add_to(batch, sub, Vector2(c.x - VectorFont.measure(sub, SUB_HEIGHT) * 0.5, c.y + h * 0.5 + 2.0),
		SUB_HEIGHT, Color(color, 0.75 * k))


func _sub(m: RunModes.Mode, locked: bool) -> String:
	match m:
		RunModes.Mode.DAILY:
			var today := SaveStore.utc_date()
			return RunModes.daily_subtitle(SaveStore.game.daily_done(today), today, SaveStore.game.streak(today))
		RunModes.Mode.ENDLESS:
			return "WIN A RUN TO UNLOCK" if locked else "SCORE ONLY"
	return "15 WAVES  ·  TAP TO START"


## "DEMO PLAY", or "REPLAY · BEST RUN  12345" while the attract replays the saved best run.
func demo_tag() -> String:
	if run != null and run.replay != null and run.sim != null:
		return "REPLAY · BEST RUN  %d" % run.sim.score
	return "DEMO PLAY"


func _board(batch: NeonBatch, k: float) -> void:
	var rows := SaveStore.game.leaderboard()
	var c := Vector2(safe_rect.get_center().x, safe_rect.position.y + safe_rect.size.y * TitleLogo.CENTER_Y)
	var top := c.y - (BOARD_TITLE_HEIGHT + BOARD_ROW_STEP * float(BOARD_ROWS)) * 0.5
	var title := "HIGH SCORES"
	VectorFont.add_to(batch, title, Vector2(c.x - VectorFont.measure(title, BOARD_TITLE_HEIGHT) * 0.5, top),
		BOARD_TITLE_HEIGHT, Color(Palette.RARITY_RARE, k))
	var half := VectorFont.measure(title, BOARD_TITLE_HEIGHT) * 0.5 + 24.0
	var rule_y := top + BOARD_TITLE_HEIGHT * 0.5
	var y0 := top + BOARD_TITLE_HEIGHT + (BOARD_ROW_STEP - BOARD_ROW_HEIGHT)
	var left_w := _column_width(rows)
	var right_w := _column_width(rows, BOARD_ROWS)
	var half_w := maxf(left_w, right_w) + BOARD_COLUMN_GAP * 0.5 + BOARD_PAD.x
	var panel := Rect2(Vector2(c.x - half_w, top - BOARD_PAD.y),
		Vector2(half_w * 2.0, BOARD_TITLE_HEIGHT + BOARD_ROW_STEP * float(BOARD_ROWS) + BOARD_PAD.y * 2.0))
	draw_rect(panel, Color(Palette.BG_TOP, BOARD_PANEL_ALPHA * k))
	batch.add_closed(PackedVector2Array([panel.position, Vector2(panel.end.x, panel.position.y), panel.end,
		Vector2(panel.position.x, panel.end.y)]), Color(Palette.RARITY_RARE, 0.35 * k), 0.4)
	var rule := maxf(half_w - half - BOARD_PAD.x * 0.5, 0.0)
	batch.add_line(Vector2(c.x - half - rule, rule_y), Vector2(c.x - half, rule_y), Color(Palette.RARITY_RARE, 0.6 * k), 0.4)
	batch.add_line(Vector2(c.x + half, rule_y), Vector2(c.x + half + rule, rule_y), Color(Palette.RARITY_RARE, 0.6 * k), 0.4)
	for i: int in mini(rows.size(), BOARD_ROWS * 2):
		var column := i / BOARD_ROWS
		var line := board_row(i, rows[i] as Dictionary)
		var x := c.x + BOARD_COLUMN_GAP * 0.5 if column == 1 else c.x - BOARD_COLUMN_GAP * 0.5 - left_w
		var y := y0 + BOARD_ROW_STEP * float(i % BOARD_ROWS)
		# Rows land one after another as the board fades in.
		var row_k := clampf(k * 1.6 - float(i) * 0.06, 0.0, 1.0)
		var color := Palette.BLAST_CORE_A if i == 0 else Palette.CITY_LINE
		VectorFont.add_to(batch, line, Vector2(x - 24.0 * (1.0 - row_k), y), BOARD_ROW_HEIGHT, Color(color, row_k))


## The widest row of a column (rows from..from+BOARD_ROWS), so the columns sit either side of
## the centre.
func _column_width(rows: Array, from: int = 0) -> float:
	var w := 0.0
	for i: int in range(from, mini(rows.size(), from + BOARD_ROWS)):
		w = maxf(w, VectorFont.measure(board_row(i, rows[i] as Dictionary), BOARD_ROW_HEIGHT))
	return w


func _records(batch: NeonBatch, full: Rect2, bar: float, k: float) -> void:
	var r := SaveStore.game.records()
	var info := records_text(int(r["high_score"]), int(r["best_wave"]), int(r["runs"]),
		SaveStore.game.streak(SaveStore.utc_date()))
	var y := full.end.y - bar * 0.5 - INFO_HEIGHT * 0.5
	y = minf(y, safe_rect.end.y - INFO_HEIGHT - 12.0)
	VectorFont.add_to(batch, info, Vector2(safe_rect.get_center().x - VectorFont.measure(info, INFO_HEIGHT) * 0.5, y),
		INFO_HEIGHT, Color(Palette.HUD_TEXT, 0.7 * k))


static func records_text(high: int, best_wave: int, runs: int, streak: int = 0) -> String:
	if runs <= 0:
		return "SIX CITIES  ·  THREE BATTERIES  ·  FIFTEEN WAVES"
	var out := "BEST %d  ·  BEST WAVE %d  ·  RUNS %d" % [high, best_wave, runs]
	if streak > 0:
		out += "  ·  DAILY STREAK %d" % streak
	return out
