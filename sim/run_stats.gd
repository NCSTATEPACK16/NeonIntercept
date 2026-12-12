class_name RunStats
extends RefCounted
## Numbers for the Game Over / Victory review (DESIGN §8).

## Shots fired (a Twin-Rail salvo is one shot).
var shots: int = 0
## Shots whose blast damaged at least one enemy.
var hits: int = 0
var kills: int = 0
## Kills credited to each battery (Flak, Plasma, Rail).
var intercepts_by_battery: Array[int] = [0, 0, 0]
var best_combo: int = 0
var waves_cleared: int = 0
var perfect_waves: int = 0
var tally_points: int = 0
## v3: kills made low over the cities (Catalog.CLOSE_CALL_Y).
var close_calls: int = 0


func accuracy() -> float:
	return float(hits) / float(shots) if shots > 0 else 0.0


func hash_parts() -> Array:
	return [shots, hits, kills, intercepts_by_battery, best_combo, waves_cleared, perfect_waves, tally_points, close_calls]
