class_name WaveTally
extends RefCounted
## The end-of-wave bonus (DESIGN §8): surviving cities 100·m, unused ammo 5·m each, PERFECT
## (no city destroyed and no battery knocked offline this wave) +500·m. Each line is rounded once.

var wave: int = 0
var multiplier: float = 1.0
var cities: int = 0
var city_points: int = 0
var ammo: int = 0
var ammo_points: int = 0
var perfect: bool = false
var perfect_points: int = 0
var total: int = 0


static func compute(wave_number: int, cities_alive: int, unused_ammo: int, is_perfect: bool) -> WaveTally:
	var t := WaveTally.new()
	t.wave = wave_number
	t.multiplier = Catalog.wave_multiplier(wave_number)
	t.cities = cities_alive
	t.city_points = roundi(float(cities_alive * Catalog.TALLY_CITY_POINTS) * t.multiplier)
	t.ammo = unused_ammo
	t.ammo_points = roundi(float(unused_ammo * Catalog.TALLY_AMMO_POINTS) * t.multiplier)
	t.perfect = is_perfect
	t.perfect_points = roundi(float(Catalog.TALLY_PERFECT_POINTS) * t.multiplier) if is_perfect else 0
	t.total = t.city_points + t.ammo_points + t.perfect_points
	return t
