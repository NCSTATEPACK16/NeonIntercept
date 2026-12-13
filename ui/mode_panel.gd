class_name ModePanel
extends Control
## Minimal mode selection on the Game Over / Victory screen (the title screen is S5): DEPLOY,
## DAILY STRIKE (official or practice today) and ENDLESS (locked until the first victory), plus the
## records line, NEW RECORD / unlock flares and a note when the browser won't keep the save.
## v3 (D044): a top-10 run gets the initials editor (three slots above the buttons; `entry`).
## Purely visual: Main hit-tests taps through hit() and tap_initials().

const BUTTON := Vector2(320.0, 96.0)
const GAP := 30.0
const TOP_SHARE := 0.62
const LABEL_SIZE := 28
const SUB_SIZE := 18
const INFO_SIZE := 22
const MODES: Array[RunModes.Mode] = [RunModes.Mode.RUN, RunModes.Mode.DAILY, RunModes.Mode.ENDLESS]
## Initials slots: size, gap, how far above the buttons, the letter height and chevron size.
const SLOT := Vector2(72.0, 86.0)
const SLOT_GAP := 16.0
const SLOT_ABOVE := 26.0
const SLOT_LETTER := 42.0
const SLOT_CHEVRON := 9.0
## A changed letter punches 25 % bigger and eases back over PUNCH_SECONDS.
const PUNCH := 0.25
const PUNCH_SECONDS := 0.18
const FLARE_ABOVE := 12.0

var run: RunController
var safe_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)
## The last record_run() result (NEW RECORD etc.).
var last_result: Dictionary = {}
## The initials editor for a top-10 run, else null.
var entry: InitialsEntry = null
var time: float = 0.0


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


## True while the initials editor is up and takes taps and keys.
func editing() -> bool:
	return entry != null and showing()


func slot_rect(i: int) -> Rect2:
	var total := SLOT.x * float(SaveGame.INITIALS_LEN) + SLOT_GAP * float(SaveGame.INITIALS_LEN - 1)
	var x := safe_rect.get_center().x - total * 0.5 + (SLOT.x + SLOT_GAP) * float(i)
	return Rect2(Vector2(x, button_rect(0).position.y - SLOT_ABOVE - SLOT.y), SLOT)


## A tap on a slot: its top half steps the letter up (A→B), the bottom half down. Focuses the
## editor. True when the tap was used.
func tap_initials(at: Vector2) -> bool:
	if not editing():
		return false
	for i: int in SaveGame.INITIALS_LEN:
		var r := slot_rect(i)
		if r.grow(6.0).has_point(at):
			entry.cycle(i, 1 if at.y < r.get_center().y else -1)
			entry.focused = true
			return true
	return false


func _process(delta: float) -> void:
	time += delta
	if entry != null:
		entry.since_change += delta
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
	var flare_y := button_rect(0).position.y - 24.0
	if editing():
		flares.append("TOP 10  ·  RANK %d" % (entry.rank + 1))
		flare_y = slot_rect(0).position.y - FLARE_ABOVE
		_draw_initials()
	if not flares.is_empty():
		draw_string(font, Vector2(safe_rect.position.x, flare_y), "  ·  ".join(flares),
			HORIZONTAL_ALIGNMENT_CENTER, safe_rect.size.x, INFO_SIZE + 4, Palette.RARITY_RARE)
	if not SaveStore.persistent:
		draw_string(font, Vector2(safe_rect.position.x, y + 34.0), "THIS BROWSER WON'T KEEP YOUR RECORDS",
			HORIZONTAL_ALIGNMENT_CENTER, safe_rect.size.x, SUB_SIZE, Color(Palette.HUD_WARN, 0.8))


## 1 + PUNCH right after a change, easing back to 1.
static func punch_scale(since: float) -> float:
	return 1.0 + PUNCH * (1.0 - smoothstep(0.0, PUNCH_SECONDS, since))


func _draw_initials() -> void:
	var batch := NeonBatch.new()
	for i: int in SaveGame.INITIALS_LEN:
		var r := slot_rect(i)
		var active := entry.focused and i == entry.cursor
		var color := Palette.RARITY_RARE if active else Palette.CITY_LINE
		draw_rect(r, Color(Palette.BG_TOP, 0.9), true)
		draw_rect(r, Color(color, 0.14 if active else 0.06), true)
		batch.add_closed(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
			Vector2(r.position.x, r.end.y)]), Color(color, 0.9 if active else 0.5), 0.5)
		var c := r.get_center()
		var k := SLOT_CHEVRON
		batch.add_polyline(PackedVector2Array([c + Vector2(-k, -r.size.y * 0.5 + k * 1.6),
			c + Vector2(0.0, -r.size.y * 0.5 + k * 0.6), c + Vector2(k, -r.size.y * 0.5 + k * 1.6)]), Color(color, 0.7), 0.5)
		batch.add_polyline(PackedVector2Array([c + Vector2(-k, r.size.y * 0.5 - k * 1.6),
			c + Vector2(0.0, r.size.y * 0.5 - k * 0.6), c + Vector2(k, r.size.y * 0.5 - k * 1.6)]), Color(color, 0.7), 0.5)
		var h := SLOT_LETTER * (punch_scale(entry.since_change) if i == entry.cursor else 1.0)
		var ch := entry.letter(i)
		var blink := active and fmod(time * 2.0, 1.0) < 0.5
		VectorFont.add_to(batch, ch, Vector2(c.x - VectorFont.measure(ch, h) * 0.5, c.y - h * 0.5), h,
			Palette.BLAST_CORE_A if blink else color)
	batch.flush(self)
