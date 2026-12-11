class_name VectorFont
extends RefCounted
## Stroke font (DESIGN §11): A–Z, 0–9 and `+-×%:./!?` (plus `·` and space) drawn as neon-tube
## polylines. Used for the title, score, wave banners and combo popups; small UI text keeps
## Godot's default font. Glyphs sit on a 4 × 6 cell (y down); lowercase draws as uppercase and
## unknown characters advance like a space.

const CELL := Vector2(4.0, 6.0)
## Horizontal advance per glyph, in cell units (monospaced so the score never jitters).
const ADVANCE := 5.5
## Punctuation and space are narrower.
const NARROW_ADVANCE := 3.0
const NARROW := ".:!·' "
## Neon tube scale per pixel of glyph height (DESIGN §11 widths 7 / 3.5 / 1.5 at scale 1).
const TUBE_PER_PX := 1.0 / 48.0
const TUBE_MIN := 0.3
const TUBE_MAX := 1.4

## Strokes per glyph: polylines separated by "|", points "x,y" separated by spaces.
const SOURCE: Dictionary = {
	"A": "0,6 0,2 2,0 4,2 4,6|0,4 4,4",
	"B": "0,3 0,0 3,0 4,1 4,2 3,3 0,3 0,6 3,6 4,5 4,4 3,3",
	"C": "4,1 3,0 1,0 0,1 0,5 1,6 3,6 4,5",
	"D": "0,0 0,6 3,6 4,5 4,1 3,0 0,0",
	"E": "4,0 0,0 0,6 4,6|0,3 3,3",
	"F": "4,0 0,0 0,6|0,3 3,3",
	"G": "4,1 3,0 1,0 0,1 0,5 1,6 3,6 4,5 4,3 2,3",
	"H": "0,0 0,6|4,0 4,6|0,3 4,3",
	"I": "1,0 3,0|2,0 2,6|1,6 3,6",
	"J": "4,0 4,5 3,6 1,6 0,5",
	"K": "0,0 0,6|4,0 0,4|1,3 4,6",
	"L": "0,0 0,6 4,6",
	"M": "0,6 0,0 2,3 4,0 4,6",
	"N": "0,6 0,0 4,6 4,0",
	"O": "1,0 3,0 4,1 4,5 3,6 1,6 0,5 0,1 1,0",
	"P": "0,6 0,0 3,0 4,1 4,2 3,3 0,3",
	"Q": "1,0 3,0 4,1 4,5 3,6 1,6 0,5 0,1 1,0|2,4 4,6",
	"R": "0,6 0,0 3,0 4,1 4,2 3,3 0,3|2,3 4,6",
	"S": "4,1 3,0 1,0 0,1 0,2 1,3 3,3 4,4 4,5 3,6 1,6 0,5",
	"T": "0,0 4,0|2,0 2,6",
	"U": "0,0 0,5 1,6 3,6 4,5 4,0",
	"V": "0,0 2,6 4,0",
	"W": "0,0 1,6 2,3 3,6 4,0",
	"X": "0,0 4,6|4,0 0,6",
	"Y": "0,0 2,3 4,0|2,3 2,6",
	"Z": "0,0 4,0 0,6 4,6",
	"0": "1,0 3,0 4,1 4,5 3,6 1,6 0,5 0,1 1,0|3,1 1,5",
	"1": "1,1 2,0 2,6|1,6 3,6",
	"2": "0,1 1,0 3,0 4,1 4,2 0,6 4,6",
	"3": "0,1 1,0 3,0 4,1 4,2 3,3 4,4 4,5 3,6 1,6 0,5|1,3 3,3",
	"4": "3,6 3,0 0,4 4,4",
	"5": "4,0 0,0 0,3 3,3 4,4 4,5 3,6 0,6",
	"6": "3,0 1,0 0,1 0,5 1,6 3,6 4,5 4,4 3,3 0,3",
	"7": "0,0 4,0 1,6",
	"8": "1,0 3,0 4,1 4,2 3,3 1,3 0,2 0,1 1,0|1,3 0,4 0,5 1,6 3,6 4,5 4,4 3,3",
	"9": "4,3 1,3 0,2 0,1 1,0 3,0 4,1 4,5 3,6 1,6",
	"+": "2,1.5 2,4.5|0.5,3 3.5,3",
	"-": "0.5,3 3.5,3",
	"×": "0.8,1.8 3.2,4.2|3.2,1.8 0.8,4.2",
	"%": "0,6 4,0|0,0 1,0 1,1 0,1 0,0|3,5 4,5 4,6 3,6 3,5",
	":": "1,1.6 1,2.2|1,4.6 1,5.2",
	".": "1,5.4 1,6",
	"/": "0,6 4,0",
	"!": "1,0 1,4|1,5.4 1,6",
	"?": "0,1 1,0 3,0 4,1 4,2 2,3.5 2,4.2|2,5.4 2,6",
	"·": "1,2.7 1,3.3",
	"'": "1,0 1,1.5",
}

static var _cache: Dictionary = {}


## The strokes of `c` in cell units (empty for space and unknown characters).
static func glyph(c: String) -> Array[PackedVector2Array]:
	var key := c.to_upper()
	if _cache.has(key):
		var hit: Array[PackedVector2Array] = []
		hit.assign(_cache[key])
		return hit
	var strokes: Array[PackedVector2Array] = []
	var src := str(SOURCE.get(key, ""))
	for part: String in src.split("|", false):
		var line := PackedVector2Array()
		for pair: String in part.split(" ", false):
			var xy := pair.split(",")
			line.append(Vector2(float(xy[0]), float(xy[1])))
		strokes.append(line)
	_cache[key] = strokes
	return strokes


static func supports(c: String) -> bool:
	return SOURCE.has(c.to_upper()) or c == " "


static func advance(c: String) -> float:
	return NARROW_ADVANCE if NARROW.contains(c) else ADVANCE


## Width of `text` drawn `height` px tall (no trailing gap).
static func measure(text: String, height: float) -> float:
	if text.is_empty():
		return 0.0
	var units := 0.0
	for i: int in text.length():
		units += advance(text[i])
	var last := text[text.length() - 1]
	units -= advance(last) - (1.0 if NARROW.contains(last) else CELL.x)
	return units * height / CELL.y


static func tube_scale(height: float) -> float:
	return clampf(height * TUBE_PER_PX, TUBE_MIN, TUBE_MAX)


## Draws `text` with its top-left corner at `origin`.
## The whole string is one NeonBatch: three draw calls however long it is (DESIGN §16).
static func draw(ci: CanvasItem, text: String, origin: Vector2, height: float, color: Color) -> void:
	var batch := NeonBatch.new()
	add_to(batch, text, origin, height, color)
	batch.flush(ci)


## Adds `text`'s strokes to `batch` (callers drawing several strings flush once).
static func add_to(batch: NeonBatch, text: String, origin: Vector2, height: float, color: Color) -> void:
	var unit := height / CELL.y
	var tube := tube_scale(height)
	var x := origin.x
	for i: int in text.length():
		var c := text[i]
		for stroke: PackedVector2Array in glyph(c):
			var pts := PackedVector2Array()
			for p: Vector2 in stroke:
				pts.append(Vector2(x + p.x * unit, origin.y + p.y * unit))
			if pts.size() == 2 and pts[0].is_equal_approx(pts[1]):
				pts[1] += Vector2(0.01, 0.0)
			batch.add_polyline(pts, color, tube)
		x += advance(c) * unit


## Draws `text` centred on `center` (both axes).
static func draw_centered(ci: CanvasItem, text: String, center: Vector2, height: float, color: Color) -> void:
	draw(ci, text, center - Vector2(measure(text, height) * 0.5, height * 0.5), height, color)


## Draws `text` with its right edge at `right_top.x` and its top at `right_top.y`.
static func draw_right(ci: CanvasItem, text: String, right_top: Vector2, height: float, color: Color) -> void:
	draw(ci, text, right_top - Vector2(measure(text, height), 0.0), height, color)
