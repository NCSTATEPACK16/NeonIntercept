class_name TallyPanel
extends Control
## The wave tally (DESIGN §8/§13), under the WAVE CLEAR / PERFECT banner: one line per bonus that
## counts up in turn (cities, unused ammo, PERFECT), then the total. Shows during WAVE_CLEAR and TALLY.

const LINE_SECONDS := 0.35
const LINE_STAGGER := 0.3
const LINE_HEIGHT := 46.0
const WIDTH := 620.0
const TEXT_SIZE := 30
const TOP_SHARE := 0.48

var run: RunController
var safe_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)
## Seconds since the tally appeared (real time).
var elapsed: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(controller: RunController) -> void:
	run = controller
	run.state_changed.connect(_on_state)


func apply_layout(safe: Rect2) -> void:
	safe_rect = safe


func _on_state(s: RunController.State) -> void:
	if s == RunController.State.WAVE_CLEAR:
		elapsed = 0.0


func showing() -> bool:
	return run != null and run.sim != null and run.sim.last_tally != null and not run.paused \
		and (run.state == RunController.State.WAVE_CLEAR or run.state == RunController.State.TALLY)


## [label, points] for each tally line, total last.
static func lines(t: WaveTally) -> Array[Array]:
	var out: Array[Array] = []
	out.append(["CITIES  %d" % t.cities, t.city_points])
	out.append(["AMMO  %d" % t.ammo, t.ammo_points])
	if t.perfect:
		out.append(["PERFECT", t.perfect_points])
	out.append(["TOTAL", t.total])
	return out


## The value line `i` shows `seconds` after the tally appeared (count-up, staggered).
static func shown_value(i: int, points: int, seconds: float) -> int:
	var u := clampf((seconds - LINE_STAGGER * float(i)) / LINE_SECONDS, 0.0, 1.0)
	return roundi(float(points) * u)


func _process(delta: float) -> void:
	if showing():
		elapsed += delta
	queue_redraw()


func _draw() -> void:
	if not showing():
		return
	var t := run.sim.last_tally
	var font := ThemeDB.fallback_font
	var x := safe_rect.get_center().x - WIDTH * 0.5
	var y := safe_rect.position.y + safe_rect.size.y * TOP_SHARE
	var rows := lines(t)
	for i: int in rows.size():
		if elapsed < LINE_STAGGER * float(i):
			break
		var label := str(rows[i][0])
		var points := int(rows[i][1])
		var is_total := i == rows.size() - 1
		var color := Palette.HUD_TEXT
		if label == "PERFECT":
			color = Palette.RARITY_RARE
		elif is_total:
			color = Palette.CITY_LINE
		var row_y := y + LINE_HEIGHT * float(i) + (10.0 if is_total else 0.0)
		if is_total:
			draw_line(Vector2(x, row_y - 34.0), Vector2(x + WIDTH, row_y - 34.0), Color(Palette.CITY_LINE, 0.4), 1.5)
		draw_string(font, Vector2(x, row_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, color)
		draw_string(font, Vector2(x, row_y), "+%d" % shown_value(i, points, elapsed), HORIZONTAL_ALIGNMENT_RIGHT,
			WIDTH, TEXT_SIZE, color)
