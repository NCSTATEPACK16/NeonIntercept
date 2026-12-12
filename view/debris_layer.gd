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

enum RingKind { SHOCK, SMOKE }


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
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _neon: NeonBatch = NeonBatch.new()
var _fills: FillBatch = FillBatch.new()


func _ready() -> void:
	use_additive_blend()
	rng.seed = RNG_SEED


func on_events(events: Array[SimEvent]) -> void:
	for e: SimEvent in events:
		match e.type:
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
	return shards.size() + rings.size() + flashes.size()


func clear() -> void:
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
	for s: Shard in shards:
		var k := s.age / s.life
		var heat := clampf(1.0 - s.age / SHARD_COOL, 0.0, 1.0)
		var c := s.color.lerp(Palette.BLAST_CORE_A, heat)
		c.a = 1.0 - k * k
		var half := Vector2.from_angle(s.angle) * s.length * 0.5 * (1.0 - 0.4 * k)
		_neon.add_line(s.pos - half, s.pos + half, c, SHARD_TUBE)
	_fills.flush(self)
	_neon.flush(self)
