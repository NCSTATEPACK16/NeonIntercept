class_name SimMirv
extends SimEnemy
## MIRV Splitter (DESIGN §6): flies straight; on crossing its jittered split line (aux) BattleSim
## replaces it with 3 warheads aimed at 3 distinct targets. Killed before the split = no children.


func split_y() -> float:
	return aux


func update(_sim: BattleSim, dt: float) -> Step:
	age_ticks += 1
	if advance(dt):
		return Step.IMPACT
	return Step.SPLIT if pos.y >= split_y() else Step.FLYING
