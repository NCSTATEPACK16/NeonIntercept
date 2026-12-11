class_name UpgradeIcon
extends RefCounted
## Procedural vector icons for upgrade cards and the HUD strip, one per synergy tag (DESIGN §9/§13):
## flak burst, plasma swirl, converging rails, defense dome, economy magazine, control bolt.


static func tag_color(tag: String) -> Color:
	match tag:
		"flak":
			return Palette.FLAK
		"plasma":
			return Palette.PLASMA_A
		"rail":
			return Palette.RAIL
		"defense":
			return Palette.SHIELD
		"economy":
			return Palette.RARITY_RARE
	return Palette.ARC


static func rarity_color(def: UpgradeDef) -> Color:
	if def.trade_off:
		return Palette.RARITY_TRADEOFF
	match def.rarity:
		UpgradeDef.Rarity.UNCOMMON:
			return Palette.RARITY_UNCOMMON
		UpgradeDef.Rarity.RARE:
			return Palette.RARITY_RARE
	return Palette.RARITY_COMMON


static func main_tag(def: UpgradeDef) -> String:
	return def.tags[0] if not def.tags.is_empty() else "control"


## Draws the icon for `tag` centred at `c`, fitting a box of half-size `r`.
static func draw(ci: CanvasItem, tag: String, c: Vector2, r: float, color: Color, width: float = 2.0) -> void:
	match tag:
		"flak":
			ci.draw_circle(c, r * 0.28, Color(color, 0.35))
			Neon.circle(ci, c, r * 0.28, color, 0.5, 20)
			for k: int in 8:
				var dir := Vector2.from_angle(TAU * float(k) / 8.0)
				ci.draw_line(c + dir * r * 0.45, c + dir * r * (0.75 if k % 2 == 0 else 0.62), color, width, true)
		"plasma":
			ci.draw_circle(c, r * 0.22, Color(color, 0.5))
			for k: int in 3:
				var rr := r * (0.4 + 0.2 * float(k))
				var a0 := float(k) * 1.9
				Neon.arc(ci, c, rr, a0, a0 + PI * 1.2, color, 0.5, 18)
		"rail":
			var tip := c + Vector2(0.0, -r * 0.7)
			for side: float in [-1.0, 1.0]:
				var base := c + Vector2(side * r * 0.6, r * 0.7)
				var ctrl := c + Vector2(side * r * 0.75, -r * 0.1)
				var pts := PackedVector2Array()
				for i: int in 9:
					var u := float(i) / 8.0
					pts.append(base.lerp(ctrl, u).lerp(ctrl.lerp(tip, u), u))
				ci.draw_polyline(pts, color, width, true)
			ci.draw_line(tip + Vector2(-r * 0.2, 0.0), tip + Vector2(r * 0.2, 0.0), color, width, true)
			ci.draw_line(tip + Vector2(0.0, -r * 0.2), tip + Vector2(0.0, r * 0.2), color, width, true)
		"defense":
			var base_y := c.y + r * 0.55
			var dome := PackedVector2Array()
			for i: int in 17:
				dome.append(Vector2(c.x, base_y) + Vector2.from_angle(PI + PI * float(i) / 16.0) * r * 0.8)
			ci.draw_colored_polygon(dome, Color(color, 0.18))
			ci.draw_polyline(dome, color, width, true)
			ci.draw_line(Vector2(c.x - r * 0.9, base_y), Vector2(c.x + r * 0.9, base_y), color, width, true)
			for k: int in 3:
				var hx := c.x + r * (-0.35 + 0.35 * float(k))
				Neon.circle(ci, Vector2(hx, base_y - r * 0.32), r * 0.14, Color(color, 0.8), 0.4, 6)
		"economy":
			for k: int in 3:
				var rect := Rect2(c + Vector2(-r * 0.6 + r * 0.45 * float(k), -r * 0.6), Vector2(r * 0.3, r * 1.2))
				ci.draw_rect(rect, Color(color, 0.2), true)
				ci.draw_rect(rect, color, false, width)
				ci.draw_circle(rect.position + Vector2(rect.size.x * 0.5, r * 0.18), r * 0.08, color)
		_:
			var bolt := PackedVector2Array([c + Vector2(r * 0.2, -r * 0.8), c + Vector2(-r * 0.3, r * 0.05),
				c + Vector2(r * 0.1, r * 0.05), c + Vector2(-r * 0.2, r * 0.8), c + Vector2(r * 0.4, -r * 0.15),
				c + Vector2(0.0, -r * 0.15), c + Vector2(r * 0.2, -r * 0.8)])
			ci.draw_colored_polygon(bolt, Color(color, 0.25))
			ci.draw_polyline(bolt, color, width, true)


## Small stack pips: filled for owned, a bright ring for the stack this card would add.
static func draw_pips(ci: CanvasItem, center: Vector2, owned: int, max_stacks: int, adding: bool, color: Color,
		pip: float = 7.0) -> void:
	if max_stacks <= 1 and not adding:
		return
	var count := maxi(max_stacks, owned + (1 if adding else 0))
	var gap := pip * 2.6
	var x0 := center.x - gap * float(count - 1) * 0.5
	for k: int in count:
		var at := Vector2(x0 + gap * float(k), center.y)
		if k < owned:
			ci.draw_circle(at, pip, color)
		elif k == owned and adding:
			ci.draw_circle(at, pip, Color(color, 0.35))
			Neon.circle(ci, at, pip, Palette.BLAST_CORE_A, 0.5, 12)
		else:
			Neon.circle(ci, at, pip, Color(color, 0.45), 0.3, 12)


## Roman numeral for a stack count (II / III) shown on cards.
static func roman(n: int) -> String:
	match n:
		1:
			return "I"
		2:
			return "II"
		3:
			return "III"
	return str(n)
