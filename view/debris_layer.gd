class_name DebrisLayer
extends ViewLayer
## V2.2 destruction: every kill breaks into its own vector silhouette. The enemy's outline is cut
## into short neon shards that fly out from the blast centre with spin, drag and a little gravity,
## starting white-hot and cooling to the enemy's colour. Each kill also gets a 2-frame white core
## flash, a fast shock ring and a slow smoke ring that lingers (the layered explosion timeline in
## docs/V2_PLAN.md). Bunkers, boss plates and boss cores get more and bigger pieces; a destroyed
## city throws rubble that arcs up and falls. Everything is pooled, capped and drawn as one
## NeonBatch plus one FillBatch (DESIGN §16). Presentation only: its RNG is the layer's own.

const MAX_SHARDS := 360
const MAX_RINGS := 64
const MAX_FLASHES := 32
## Shards: outline pieces at most SHARD_MAX_LEN long, flung SHARD_SPEED_MIN..MAX px/s outwards.
const SHARD_MAX_LEN := 16.0
const SHARD_SPEED_MIN := 90.0
const SHARD_SPEED_MAX := 260.0
const SHARD_SPIN := 9.0
const SHARD_DRAG := 2.6
const SHARD_GRAVITY := 140.0
const SHARD_LIFE_MIN := 0.55
const SHARD_LIFE_MAX := 1.05
## Seconds a shard takes to cool from white to its enemy colour.
const SHARD_COOL := 0.14
## Enemies are still falling when they die: shards keep some of that.
const INHERIT_FALL := 70.0
const SHARD_TUBE := 0.85
## Boss parts: the outline scale and speed boost.
const BOSS_SCALE := 3.2
const BOSS_SPEED := 1.6
const PLATE_SCALE := 1.6
## City rubble.
const RUBBLE := 14
const RUBBLE_UP_MIN := 120.0
const RUBBLE_UP_MAX := 300.0
const RUBBLE_SIDE := 140.0
const RUBBLE_GRAVITY := 620.0
const RUBBLE_LIFE := 1.3
## Core flash (Reduce Flashes skips it): radius × the enemy size, for FLASH_LIFE s (2 frames).
const FLASH_LIFE := 0.035
const FLASH_SCALE := 2.4
## Shock ring: fast and thin. Smoke ring: slow, dim, drifting up.
const SHOCK_LIFE := 0.26
const SHOCK_REACH := 70.0
const SMOKE_LIFE := 1.4
const SMOKE_REACH := 46.0
const SMOKE_RISE := 28.0
const SMOKE_ALPHA := 0.22
const SMOKE_COLOR := Color("8FA6D9")
const RNG_SEED := 1983
const MAX_FLARES := 48
## V2.3 shooting. Muzzle flare: a 4-point star at the launch point (tall up, short sideways).
const MUZZLE_LIFE := 0.11
const MUZZLE_UP := 64.0
const MUZZLE_SIDE := 26.0
## Launch smoke: LAUNCH_PUFFS small smoke rings that drift up and out from the silo.
const LAUNCH_PUFFS := 3
const PUFF_LIFE := 0.9
const PUFF_REACH := 16.0
const PUFF_DRIFT := 46.0
## Anamorphic flare: a horizontal lens streak across every friendly blast (Reduce Flashes: none).
const FLARE_LIFE := 0.24
const FLARE_WIDTH := 9.0
const FLARE_CORE := 2.2
const FLARE_LENGTHS: Dictionary = {WeaponDef.Kind.FLAK: 150.0, WeaponDef.Kind.PLASMA: 230.0, WeaponDef.Kind.RAIL: 120.0}

enum RingKind { SHOCK, SMOKE, PUFF }
enum FlareKind { MUZZLE, ANAMORPHIC }


class Flare:
	var pos: Vector2
	var kind: FlareKind
	var age: float = 0.0
	var life: float
	var length: float
	var color: Color


class Shard:
	var pos: Vector2
	var vel: Vector2
	var angle: float
	var spin: float
	var length: float
	var age: float = 0.0
	var life: float
	var color: Color
	var gravity: float


class Ring:
	var pos: Vector2
	var drift: Vector2 = Vector2.ZERO
	var kind: RingKind
	var age: float = 0.0
	var life: float
	var reach: float
	var color: Color


class Flash:
	var pos: Vector2
	var radius: float
	var age: float = 0.0


## Hit-stop slows debris with the rest of the VFX; visual QA freezes it at 0.
var feel_scale: float = 1.0
var age_scale: float = 1.0
var shards: Array[Shard] = []
var rings: Array[Ring] = []
var flashes: Array[Flash] = []
var flares: Array[Flare] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _neon: NeonBatch = NeonBatch.new()
var _fills: FillBatch = FillBatch.new()


func _ready() -> void:
	use_additive_blend()
	rng.seed = RNG_SEED


func on_events(events: Array[SimEvent]) -> void:
	var s := sim()
	for e: SimEvent in events:
		match e.type:
			SimEvent.Type.FIRED:
				if s != null and e.battery >= 0 and e.battery < s.batteries.size():
					var b := s.batteries[e.battery]
					launch(b.launch_point(), Palette.battery_color(b.def.kind))
			SimEvent.Type.EXPLOSION:
				if s != null and e.battery >= 0 and e.battery < s.batteries.size():
					var kind := s.batteries[e.battery].def.kind
					flare(e.pos, float(FLARE_LENGTHS.get(kind, 150.0)), Palette.battery_color(kind))
			SimEvent.Type.ENEMY_DESTROYED:
				shatter(e.pos, e.kind)
			SimEvent.Type.BOSS_PLATE_BROKEN:
				burst(e.pos, silhouette(EnemyDef.Kind.BUNKER), PLATE_SCALE, 1.2, Palette.threat(Palette.BOSS), 1.3)
			SimEvent.Type.BOSS_DEFEATED:
				var kind := e.value as EnemyDef.Kind
				burst(e.pos, silhouette(kind), BOSS_SCALE, BOSS_SPEED, kill_color(kind), 2.2)
			SimEvent.Type.CITY_DESTROYED:
				rubble(e.pos)


## Breaks a destroyed enemy of `kind` at `at` into its outline.
func shatter(at: Vector2, kind: EnemyDef.Kind) -> void:
	var scale := 1.6 if kind == EnemyDef.Kind.BUNKER else 1.0
	burst(at, silhouette(kind), scale, 1.0, kill_color(kind), scale)


## Cuts `outline` (local polylines, pointing down) at `at` into shards, plus flash and rings.
## `size` scales the flash and rings.
func burst(at: Vector2, outline: Array[PackedVector2Array], scale: float, speed: float, color: Color,
		size: float) -> void:
	var tilt := rng.randf_range(-0.5, 0.5)
	for line: PackedVector2Array in outline:
		for k: int in line.size() - 1:
			var a := (line[k] * scale).rotated(tilt)
			var b := (line[k + 1] * scale).rotated(tilt)
			var pieces := maxi(1, ceili(a.distance_to(b) / SHARD_MAX_LEN))
			for p: int in pieces:
				var pa := a.lerp(b, float(p) / float(pieces))
				var pb := a.lerp(b, float(p + 1) / float(pieces))
				var mid := (pa + pb) * 0.5
				var out := mid.normalized() if mid.length() > 0.5 else Vector2.from_angle(rng.randf() * TAU)
				var v := out * rng.randf_range(SHARD_SPEED_MIN, SHARD_SPEED_MAX) * speed
				v = v.rotated(rng.randf_range(-0.35, 0.35)) + Vector2(0.0, INHERIT_FALL)
				_add_shard(at + mid, v, (pb - pa).angle(), pa.distance_to(pb), color, SHARD_GRAVITY,
					rng.randf_range(SHARD_LIFE_MIN, SHARD_LIFE_MAX) * (1.0 + 0.25 * (size - 1.0)))
	if not FxSettings.reduce_flashes:
		_add_flash(at, 8.0 * FLASH_SCALE * size)
	_add_ring(at, RingKind.SHOCK, SHOCK_LIFE, SHOCK_REACH * size, color)
	_add_ring(at, RingKind.SMOKE, SMOKE_LIFE * (1.0 + 0.3 * (size - 1.0)), SMOKE_REACH * size, SMOKE_COLOR)


## A shot leaves a silo at `at`: a muzzle star and puffs of launch smoke.
func launch(at: Vector2, color: Color) -> void:
	if not FxSettings.reduce_flashes:
		_add_flare(at, FlareKind.MUZZLE, MUZZLE_LIFE, MUZZLE_UP, color)
	for i: int in LAUNCH_PUFFS:
		var side := -1.0 if i % 2 == 0 else 1.0
		var drift := Vector2(side * rng.randf_range(0.3, 1.0), -rng.randf_range(0.6, 1.0)) * PUFF_DRIFT
		_add_ring(at + Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-4.0, 4.0)), RingKind.PUFF,
			PUFF_LIFE * rng.randf_range(0.7, 1.0), PUFF_REACH * rng.randf_range(0.7, 1.2), SMOKE_COLOR)
		rings[rings.size() - 1].drift = drift


## A horizontal lens streak `length` px each side of a blast at `at` (none under Reduce Flashes).
func flare(at: Vector2, length: float, color: Color) -> void:
	if FxSettings.reduce_flashes:
		return
	_add_flare(at, FlareKind.ANAMORPHIC, FLARE_LIFE, length, color)


func _add_flare(at: Vector2, kind: FlareKind, life: float, length: float, color: Color) -> void:
	if flares.size() >= MAX_FLARES:
		flares.remove_at(0)
	var f := Flare.new()
	f.pos = at
	f.kind = kind
	f.life = life
	f.length = length
	f.color = color
	flares.append(f)


## A falling city: chunks of skyline thrown up that arc back down, and a big smoke ring.
func rubble(at: Vector2) -> void:
	for i: int in RUBBLE:
		var v := Vector2(rng.randf_range(-RUBBLE_SIDE, RUBBLE_SIDE), -rng.randf_range(RUBBLE_UP_MIN, RUBBLE_UP_MAX))
		_add_shard(at + Vector2(rng.randf_range(-30.0, 30.0), rng.randf_range(-20.0, 0.0)), v, rng.randf() * TAU,
			rng.randf_range(6.0, 16.0), Palette.CITY_LINE, RUBBLE_GRAVITY, RUBBLE_LIFE * rng.randf_range(0.7, 1.0))
	_add_ring(at, RingKind.SMOKE, SMOKE_LIFE * 1.5, SMOKE_REACH * 2.5, SMOKE_COLOR)


func _add_shard(at: Vector2, v: Vector2, angle: float, length: float, color: Color, gravity: float, life: float) -> void:
	if shards.size() >= MAX_SHARDS:
		shards.remove_at(0)
	var s := Shard.new()
	s.pos = at
	s.vel = v
	s.angle = angle
	s.spin = rng.randf_range(-SHARD_SPIN, SHARD_SPIN)
	s.length = length
	s.life = life
	s.color = color
	s.gravity = gravity
	shards.append(s)


func _add_ring(at: Vector2, kind: RingKind, life: float, reach: float, color: Color) -> void:
	if rings.size() >= MAX_RINGS:
		rings.remove_at(0)
	var r := Ring.new()
	r.pos = at
	r.kind = kind
	r.life = life
	r.reach = reach
	r.color = color
	rings.append(r)


func _add_flash(at: Vector2, radius: float) -> void:
	if flashes.size() >= MAX_FLASHES:
		flashes.remove_at(0)
	var f := Flash.new()
	f.pos = at
	f.radius = radius
	flashes.append(f)


## The shard colour of an enemy kind (threat palette, colour-safe aware).
static func kill_color(kind: EnemyDef.Kind) -> Color:
	return FxLayer.enemy_color(kind)


## Each kind's outline as local polylines, nose pointing down (+y). Sizes follow EntityLayer.
static func silhouette(kind: EnemyDef.Kind) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	match kind:
		EnemyDef.Kind.MIRV:
			for k: int in 3:
				var off := Vector2.from_angle(TAU * float(k) / 3.0) * 9.0
				out.append(_arrow(off, 0.8))
		EnemyDef.Kind.MIRV_CHILD:
			out.append(_arrow(Vector2.ZERO, 0.7))
		EnemyDef.Kind.BUNKER:
			out.append(_ngon(6, 14.0, 0.0))
			out.append(_ngon(6, 7.0, 0.0))
		EnemyDef.Kind.EMP_DRONE:
			out.append(_ngon(4, 11.0, 0.0))
			out.append(PackedVector2Array([Vector2(-20.0, -8.0), Vector2(-12.0, -12.0)]))
			out.append(PackedVector2Array([Vector2(12.0, -12.0), Vector2(20.0, -8.0)]))
		EnemyDef.Kind.STEALTH:
			out.append(PackedVector2Array([Vector2(-12.0, -8.0), Vector2(0.0, 16.0), Vector2(12.0, -8.0),
				Vector2(0.0, -2.0), Vector2(-12.0, -8.0)]))
		EnemyDef.Kind.LANCER, EnemyDef.Kind.MOTHERSHIP, EnemyDef.Kind.CARRIER:
			out.append(_ngon(10, 18.0, 0.0))
			out.append(_ngon(5, 9.0, 0.3))
		_:
			out.append(_arrow(Vector2.ZERO, 1.0))
	return out


static func _arrow(at: Vector2, scale: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0.0, 14.0) * scale, at + Vector2(7.0, -8.0) * scale,
		at + Vector2(0.0, -3.0) * scale, at + Vector2(-7.0, -8.0) * scale, at + Vector2(0.0, 14.0) * scale])


static func _ngon(sides: int, radius: float, phase: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k: int in sides + 1:
		pts.append(Vector2.from_angle(phase + TAU * float(k) / float(sides)) * radius)
	return pts


## Shards per kill of `kind` (tests, budgets).
static func shard_count_for(kind: EnemyDef.Kind) -> int:
	var scale := 1.6 if kind == EnemyDef.Kind.BUNKER else 1.0
	var n := 0
	for line: PackedVector2Array in silhouette(kind):
		for k: int in line.size() - 1:
			n += maxi(1, ceili((line[k] * scale).distance_to(line[k + 1] * scale) / SHARD_MAX_LEN))
	return n


func active() -> int:
	return shards.size() + rings.size() + flashes.size() + flares.size()


func clear() -> void:
	flares.clear()
	shards.clear()
	rings.clear()
	flashes.clear()


## Advances every piece by `delta` seconds of effect time and drops the finished ones.
func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	var drag := exp(-SHARD_DRAG * delta)
	var live: Array[Shard] = []
	for s: Shard in shards:
		s.age += delta
		if s.age >= s.life:
			continue
		s.vel *= drag
		s.vel.y += s.gravity * delta
		s.pos += s.vel * delta
		s.angle += s.spin * delta
		live.append(s)
	shards = live
	var live_rings: Array[Ring] = []
	for r: Ring in rings:
		r.age += delta
		if r.age < r.life:
			live_rings.append(r)
	rings = live_rings
	var live_flashes: Array[Flash] = []
	for f: Flash in flashes:
		f.age += delta
		if f.age < FLASH_LIFE:
			live_flashes.append(f)
	flashes = live_flashes
	var live_flares: Array[Flare] = []
	for f: Flare in flares:
		f.age += delta
		if f.age < f.life:
			live_flares.append(f)
	flares = live_flares


func _process(delta: float) -> void:
	advance(delta * feel_scale * age_scale)
	super._process(delta)


func _draw() -> void:
	for f: Flash in flashes:
		_fills.add_circle(f.pos, f.radius, Color(Palette.BLAST_CORE_A, 0.95))
	for r: Ring in rings:
		var k := r.age / r.life
		match r.kind:
			RingKind.SHOCK:
				var ease_k := 1.0 - pow(1.0 - k, 3.0)
				_neon.add_arc(r.pos, maxf(2.0, r.reach * ease_k), 0.0, TAU, Color(r.color, 0.9 * (1.0 - k)), 0.45, 32)
			RingKind.SMOKE:
				var ease_k := 1.0 - pow(1.0 - k, 2.0)
				var at := r.pos + Vector2(0.0, -SMOKE_RISE * k)
				var alpha := SMOKE_ALPHA * (1.0 - k) * minf(1.0, k * 8.0)
				_neon.add_arc(at, maxf(2.0, r.reach * (0.35 + 0.65 * ease_k)), 0.0, TAU, Color(r.color, alpha), 0.9, 24)
				_fills.add_circle(at, maxf(2.0, r.reach * (0.3 + 0.6 * ease_k)), Color(r.color, alpha * 0.25), 20)
			RingKind.PUFF:
				var ease_k := 1.0 - pow(1.0 - k, 2.0)
				var at := r.pos + r.drift * ease_k
				var alpha := 0.34 * (1.0 - k) * minf(1.0, k * 10.0)
				_fills.add_circle(at, r.reach * (0.5 + 0.9 * ease_k), Color(r.color, alpha * 0.4), 16)
				_neon.add_arc(at, r.reach * (0.5 + 0.9 * ease_k), 0.0, TAU, Color(r.color, alpha), 0.5, 16)
	for s: Shard in shards:
		var k := s.age / s.life
		var heat := clampf(1.0 - s.age / SHARD_COOL, 0.0, 1.0)
		var c := s.color.lerp(Palette.BLAST_CORE_A, heat)
		c.a = 1.0 - k * k
		var half := Vector2.from_angle(s.angle) * s.length * 0.5 * (1.0 - 0.4 * k)
		_neon.add_line(s.pos - half, s.pos + half, c, SHARD_TUBE)
	for f: Flare in flares:
		_draw_flare(f)
	_fills.flush(self)
	_neon.flush(self)


func _draw_flare(f: Flare) -> void:
	var k := f.age / f.life
	var fade := 1.0 - k
	match f.kind:
		FlareKind.ANAMORPHIC:
			var half := f.length * (0.6 + 0.4 * (1.0 - pow(1.0 - k, 3.0)))
			var pts := PackedVector2Array([f.pos - Vector2(half, 0.0), f.pos, f.pos + Vector2(half, 0.0)])
			_fills.add_strip(pts, PackedColorArray([Color(f.color, 0.0), Color(f.color, 0.55 * fade),
				Color(f.color, 0.0)]), FLARE_WIDTH * (1.0 - 0.5 * k))
			_fills.add_strip(pts, PackedColorArray([Color(Palette.BLAST_CORE_A, 0.0), Color(Palette.BLAST_CORE_A, fade),
				Color(Palette.BLAST_CORE_A, 0.0)]), FLARE_CORE)
		FlareKind.MUZZLE:
			var up := f.length * (1.0 - 0.3 * k)
			var side := MUZZLE_SIDE * (1.0 - 0.3 * k)
			var white := Color(Palette.BLAST_CORE_A, fade)
			var tint := Color(f.color, 0.6 * fade)
			_fills.add_strip(PackedVector2Array([f.pos + Vector2(0.0, 6.0), f.pos, f.pos + Vector2(0.0, -up)]),
				PackedColorArray([Color(tint, 0.0), white, Color(tint, 0.0)]), 5.0 * fade + 1.0)
			_fills.add_strip(PackedVector2Array([f.pos - Vector2(side, 0.0), f.pos, f.pos + Vector2(side, 0.0)]),
				PackedColorArray([Color(tint, 0.0), white, Color(tint, 0.0)]), 3.0 * fade + 1.0)
			_fills.add_circle(f.pos, 7.0 * fade + 1.0, Color(Palette.BLAST_CORE_A, 0.8 * fade), 12)
