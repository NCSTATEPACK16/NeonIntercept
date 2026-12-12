class_name TitleLogo
extends Control
## The game's logo in the VectorFont (DESIGN §11): "NEON INTERCEPT" over "ARCADE MISSILE DEFENSE".
## V2.1: a cinematic build-in. Letters scan in one by one, dropping into place with a white strike
## flash, and the subtitle and its rules wipe out from the centre. After that the logo breathes and
## keeps a faint chromatic split, and a glint sweeps across it every GLINT_PERIOD seconds.
## TitleScreen shows it, fades it and restarts the build-in. Reduce Flashes drops the strike flash
## and the glint. The whole logo is one NeonBatch.

const TITLE := "NEON INTERCEPT"
const SUBTITLE := "ARCADE MISSILE DEFENSE"
const TITLE_HEIGHT := 104.0
const SUBTITLE_HEIGHT := 30.0
## Logo centre as a share of the safe rect's height.
const CENTER_Y := 0.30
const GAP := 46.0
## Width of the rules either side of the subtitle, and their gap from it.
const RULE := 120.0
const RULE_GAP := 26.0
## Build-in: letter i starts at i × LETTER_STAGGER, takes LETTER_IN to land, falling LETTER_DROP px.
const LETTER_STAGGER := 0.055
const LETTER_IN := 0.18
const LETTER_DROP := 26.0
const STRIKE_LIFE := 0.22
## The subtitle wipes out from the centre once the title has landed.
const SUB_DELAY := 0.25
const SUB_IN := 0.45
## Chromatic split: two tinted copies offset by ±CHROMA px.
const CHROMA := 3.0
const CHROMA_ALPHA := 0.32
## Glint: a soft vertical band that crosses the title every GLINT_PERIOD s, taking GLINT_CROSS s.
const GLINT_PERIOD := 4.5
const GLINT_CROSS := 0.7
const GLINT_WIDTH := 70.0
const GLINT_ALPHA := 0.85
const BREATHE_HZ := 0.35

var safe_rect: Rect2 = Rect2(Vector2.ZERO, Catalog.FIELD_SIZE)
var time: float = 0.0
## Visual QA freezes the logo at the end of its build-in.
var age_scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func apply_layout(safe: Rect2) -> void:
	safe_rect = safe
	queue_redraw()


## Restarts the build-in.
func replay() -> void:
	time = 0.0


## Jumps to the end of the build-in (QA captures).
func finish() -> void:
	time = build_seconds()


## Seconds until the title and the subtitle have fully landed.
static func build_seconds() -> float:
	return float(TITLE.length() - 1) * LETTER_STAGGER + LETTER_IN + SUB_DELAY + SUB_IN


## 0..1: how far letter `i` has landed at `t`.
static func letter_progress(i: int, t: float) -> float:
	return clampf((t - float(i) * LETTER_STAGGER) / LETTER_IN, 0.0, 1.0)


## 0..1: the subtitle's wipe at `t`.
static func subtitle_progress(t: float) -> float:
	var start := float(TITLE.length() - 1) * LETTER_STAGGER + LETTER_IN + SUB_DELAY
	return clampf((t - start) / SUB_IN, 0.0, 1.0)


## 0..1 glint strength for a letter at horizontal share `x_share` (0 = left edge) at `t`.
static func glint(x_share: float, t: float) -> float:
	var start := build_seconds()
	if t < start:
		return 0.0
	var phase := fmod(t - start, GLINT_PERIOD)
	if phase > GLINT_CROSS:
		return 0.0
	var sweep := phase / GLINT_CROSS * 1.4 - 0.2
	var d := (x_share - sweep) * TITLE_HEIGHT * float(TITLE.length()) * 0.5 / GLINT_WIDTH
	return exp(-d * d)


func center() -> Vector2:
	return Vector2(safe_rect.get_center().x, safe_rect.position.y + safe_rect.size.y * CENTER_Y)


func _process(delta: float) -> void:
	time += delta * age_scale
	if visible:
		queue_redraw()


func _draw() -> void:
	var batch := NeonBatch.new()
	var c := center()
	var width := VectorFont.measure(TITLE, TITLE_HEIGHT)
	var unit := TITLE_HEIGHT / VectorFont.CELL.y
	var origin := c - Vector2(width * 0.5, TITLE_HEIGHT * 0.5)
	var breathe := 0.88 + 0.12 * sin(time * TAU * BREATHE_HZ)
	var flashes := not FxSettings.reduce_flashes
	var x := origin.x
	for i: int in TITLE.length():
		var ch := TITLE[i]
		var k := letter_progress(i, time)
		if k > 0.0 and ch != " ":
			var ease_k := 1.0 - pow(1.0 - k, 3.0)
			var at := Vector2(x, origin.y - LETTER_DROP * (1.0 - ease_k))
			var base := Color(Palette.CITY_LINE, breathe * k)
			# Chromatic split once the letter has landed.
			if k >= 1.0:
				VectorFont.add_to(batch, ch, at + Vector2(-CHROMA, 0.0), TITLE_HEIGHT, Color(Palette.PLASMA_B, CHROMA_ALPHA))
				VectorFont.add_to(batch, ch, at + Vector2(CHROMA, 0.0), TITLE_HEIGHT, Color(Palette.FLAK, CHROMA_ALPHA))
			VectorFont.add_to(batch, ch, at, TITLE_HEIGHT, base)
			if flashes:
				var since := time - (float(i) * LETTER_STAGGER + LETTER_IN)
				var strike := 1.0 - since / STRIKE_LIFE if since >= 0.0 and since < STRIKE_LIFE else 0.0
				var g := glint((x - origin.x) / maxf(width, 1.0), time)
				var white := maxf(strike, g * GLINT_ALPHA)
				if white > 0.01:
					VectorFont.add_to(batch, ch, at, TITLE_HEIGHT, Color(Palette.BLAST_CORE_A, white))
		x += VectorFont.advance(ch) * unit
	var sub := subtitle_progress(time)
	if sub > 0.0:
		var sub_y := c.y + TITLE_HEIGHT * 0.5 + GAP
		var sub_alpha := sub
		VectorFont.add_to(batch, SUBTITLE, Vector2(c.x - VectorFont.measure(SUBTITLE, SUBTITLE_HEIGHT) * 0.5,
			sub_y - SUBTITLE_HEIGHT * 0.5), SUBTITLE_HEIGHT, Color(Palette.PLASMA_B, sub_alpha))
		var half := VectorFont.measure(SUBTITLE, SUBTITLE_HEIGHT) * 0.5 + RULE_GAP
		var reach := RULE * sub
		batch.add_line(Vector2(c.x - half - reach, sub_y), Vector2(c.x - half, sub_y), Color(Palette.PLASMA_A, sub_alpha), 0.6)
		batch.add_line(Vector2(c.x + half, sub_y), Vector2(c.x + half + reach, sub_y), Color(Palette.PLASMA_A, sub_alpha), 0.6)
	batch.flush(self)
