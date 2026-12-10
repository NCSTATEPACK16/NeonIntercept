class_name CitySkyline
extends RefCounted
## Procedural three-tier skyline for one city (DESIGN §11), seeded so every city is unique and
## stable. Coordinates are relative to the city's base centre (y up is negative).

var outline: PackedVector2Array = PackedVector2Array()
## Pairs of points: each pair is a tiny horizontal dash drawn as a lit window.
var windows: PackedVector2Array = PackedVector2Array()
## Pairs of points: antenna masts.
var antennas: PackedVector2Array = PackedVector2Array()
var tips: PackedVector2Array = PackedVector2Array()
var rubble: PackedVector2Array = PackedVector2Array()


static func build(seed_value: int, half_width: float) -> CitySkyline:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var s := CitySkyline.new()
	s.outline.append(Vector2(-half_width, 0.0))
	s.rubble.append(Vector2(-half_width, 0.0))
	var x := -half_width
	var tallest := 0.0
	var tallest_x := 0.0
	while x < half_width - 6.0:
		var w := minf(rng.randf_range(9.0, 19.0), half_width - x)
		var centre := absf(x + w * 0.5) / half_width
		var tier_low := lerpf(52.0, 14.0, centre)
		var h := rng.randf_range(tier_low, tier_low * 1.35)
		s.outline.append(Vector2(x, -h))
		s.outline.append(Vector2(x + w, -h))
		s.rubble.append(Vector2(x + w * 0.5, -h * rng.randf_range(0.10, 0.28)))
		if h > tallest:
			tallest = h
			tallest_x = x + w * 0.5
		var cols := int(w / 5.0)
		var rows := int((h - 6.0) / 6.0)
		for r: int in rows:
			for c: int in cols:
				if rng.randf() < 0.55:
					var wx := x + 3.0 + float(c) * 5.0
					var wy := -6.0 - float(r) * 6.0
					s.windows.append(Vector2(wx, wy))
					s.windows.append(Vector2(wx + 2.0, wy))
		x += w
	s.outline.append(Vector2(half_width, 0.0))
	s.rubble.append(Vector2(half_width, 0.0))
	var mast := rng.randf_range(10.0, 20.0)
	s.antennas.append(Vector2(tallest_x, -tallest))
	s.antennas.append(Vector2(tallest_x, -tallest - mast))
	s.tips.append(Vector2(tallest_x, -tallest - mast))
	return s
