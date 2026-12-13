class_name ReplayLog
extends RefCounted
## v3.4 replay (D046): every call that changes a run's BattleSim, by tick. With the run seed this
## is the whole run, because the sim is deterministic (same seed + same calls at the same ticks ⇒
## the same run). Fire targets are quantised to 1/AIM_QUANTUM px before they reach the sim, so
## the log stores them exactly as small integers. Pure: no Nodes, files or clocks.

enum Op { FIRE, WAVE, DRAFT_OPEN, PICK, REROLL }

## Targets are multiples of 1/AIM_QUANTUM px (0.125 px: invisible, and exact in a float).
const AIM_QUANTUM := 8.0
const VERSION := 1
## A run longer than this many ops isn't kept (the save stays small: ~5 ints per op).
const MAX_OPS := 12000

var run_seed: int = 0
var mode: int = 0
var ticks: PackedInt32Array = PackedInt32Array()
var ops: PackedInt32Array = PackedInt32Array()
## FIRE: battery (AUTO = -1); WAVE: wave; PICK: card index; else 0.
var args: PackedInt32Array = PackedInt32Array()
## FIRE: the target × AIM_QUANTUM; WAVE: (score when the wave started, 0) as a desync check.
var xs: PackedInt32Array = PackedInt32Array()
var ys: PackedInt32Array = PackedInt32Array()


func _init(seed_value: int = 0, run_mode: int = 0) -> void:
	run_seed = seed_value
	mode = run_mode


static func quantize(target: Vector2) -> Vector2:
	return Vector2(roundf(target.x * AIM_QUANTUM), roundf(target.y * AIM_QUANTUM)) / AIM_QUANTUM


func size() -> int:
	return ops.size()


func full() -> bool:
	return ops.size() >= MAX_OPS


func add(tick: int, op: Op, arg: int = 0, x: int = 0, y: int = 0) -> void:
	if full():
		return
	ticks.append(tick)
	ops.append(op)
	args.append(arg)
	xs.append(x)
	ys.append(y)


## Records a (quantised) fire command.
func add_fire(c: FireCommand) -> void:
	add(c.tick, Op.FIRE, c.battery, roundi(c.target.x * AIM_QUANTUM), roundi(c.target.y * AIM_QUANTUM))


func fire_at(i: int) -> FireCommand:
	return FireCommand.new(ticks[i], args[i], Vector2(float(xs[i]), float(ys[i])) / AIM_QUANTUM)


## Flat ints for the save: a header, then per op [tick delta, op, arg] plus [x, y] for FIRE and
## [score] for WAVE.
func encode() -> Array[int]:
	var out: Array[int] = [VERSION, run_seed, mode, ops.size()]
	var last := 0
	for i: int in ops.size():
		out.append(ticks[i] - last)
		last = ticks[i]
		out.append(ops[i])
		out.append(args[i])
		if ops[i] == Op.FIRE:
			out.append(xs[i])
			out.append(ys[i])
		elif ops[i] == Op.WAVE:
			out.append(xs[i])
	return out


## The log from encode()'s ints, or null if they don't decode cleanly (wrong version, truncated,
## unknown op, ticks running backwards).
static func decode(data: Array) -> ReplayLog:
	if data.size() < 4:
		return null
	for v: Variant in data:
		if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
			return null
	if int(data[0]) != VERSION:
		return null
	var log := ReplayLog.new(int(data[1]), int(data[2]))
	var count := int(data[3])
	if count < 0 or count > MAX_OPS:
		return null
	var at := 4
	var tick := 0
	for _i: int in count:
		if at + 3 > data.size():
			return null
		var delta := int(data[at])
		var op := int(data[at + 1])
		var arg := int(data[at + 2])
		at += 3
		if delta < 0 or op < 0 or op > Op.REROLL:
			return null
		tick += delta
		var x := 0
		var y := 0
		if op == Op.FIRE:
			if at + 2 > data.size():
				return null
			x = int(data[at])
			y = int(data[at + 1])
			at += 2
		elif op == Op.WAVE:
			if at + 1 > data.size():
				return null
			x = int(data[at])
			at += 1
		log.add(tick, op as Op, arg, x, y)
	if at != data.size():
		return null
	return log
