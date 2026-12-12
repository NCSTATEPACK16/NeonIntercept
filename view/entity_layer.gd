class_name EntityLayer
extends ViewLayer
## Enemies (one silhouette + trail per kind, DESIGN §6 "Read") and interceptors (bright tapered
## trails, target marks).

const ICBM_TIP := 11.0
const ICBM_BACK := 7.0
const ICBM_HALF := 5.0
const SMOKE_WIDTH := 3.0
const TRAIL_SAMPLES := 14
const TARGET_MARK := 6.0
## V2.3 lock-on bracket round each interceptor's aim point: four corners that close in from
## LOCK_OPEN × LOCK_SIZE to LOCK_SIZE and turn LOCK_TWIST rad to square as the shot flies, then
## blink over the last LOCK_BLINK share of the flight.
const LOCK_SIZE := 15.0
const LOCK_OPEN := 2.4
const LOCK_ARM := 7.0
const LOCK_TWIST := PI / 4.0
const LOCK_BLINK := 0.18
const LOCK_BLINK_HZ := 14.0
const MIRV_CLUSTER := 11.0
const MIRV_SPIN := 1.6
const CHILD_SCALE := 0.85
const BUNKER_SIZE := 18.0
const GLIDER_SPAN := 17.0
const GLIDER_LEN := 12.0
const GLIDER_TRAIL_SAMPLES := 18
const DRONE_SIZE := 13.0
const ROTOR_RADIUS := 9.0
const ROTOR_SPIN := 14.0
const CARRIER_HULL: Array[Vector2] = [Vector2(-130.0, -8.0), Vector2(-96.0, -34.0), Vector2(-30.0, -42.0),
	Vector2(30.0, -42.0), Vector2(96.0, -34.0), Vector2(130.0, -8.0), Vector2(104.0, 16.0), Vector2(44.0, 30.0),
	Vector2(-44.0, 30.0), Vector2(-104.0, 16.0)]
const LANCER_BODY: Array[Vector2] = [Vector2(0.0, -88.0), Vector2(13.0, -62.0), Vector2(21.0, -22.0),
	Vector2(17.0, 28.0), Vector2(9.0, 56.0), Vector2(0.0, 70.0), Vector2(-9.0, 56.0), Vector2(-17.0, 28.0),
	Vector2(-21.0, -22.0), Vector2(-13.0, -62.0)]
const MOTHERSHIP_HULL: Array[Vector2] = [Vector2(-152.0, 0.0), Vector2(-122.0, -26.0), Vector2(-52.0, -40.0),
	Vector2(52.0, -40.0), Vector2(122.0, -26.0), Vector2(152.0, 0.0), Vector2(112.0, 22.0), Vector2(46.0, 36.0),
	Vector2(-46.0, 36.0), Vector2(-112.0, 22.0)]
const IRIS_BLADES := 6
const RIM_LIGHTS := 10
const SHIELD_GAP := 12.0
const POD_SIDES := 6
const RADAR_DOTS := 24
const RADAR_STEP_TICKS := 12
const FROST_GAP := 7.0
const FROST_SPOKE := 5.0
const FROST_FADE_TICKS := 30.0
## Trails (DESIGN §10): interceptor trail points fade 0.9 → 0 over 0.8 s, tapered; enemy smoke
## shows the last SMOKE_SECONDS of travel. When an interceptor detonates its trail stays behind
## as a ghost and fades out (pool capped at MAX_GHOSTS).
const INTERCEPTOR_TRAIL_SECONDS := 0.8
const INTERCEPTOR_TRAIL_ALPHA := 0.9
const TAPER_WIDTHS: Array[float] = [0.8, 1.4, 2.2]
const SMOKE_SECONDS := 2.0
const MAX_GHOSTS := 48


class Ghost:
	var points: PackedVector2Array
	var color: Color
	var age: float = 0.0


var _ghosts: Array[Ghost] = []
## Last frame's interceptor trails by id (to leave a ghost when one disappears).
var _live_trails: Dictionary = {}
var _live_colors: Dictionary = {}
## Multiplies ghost ageing: QA freezes at 0; game feel slows to 20 % in a hit-stop.
var age_scale: float = 1.0
var feel_scale: float = 1.0


func _ready() -> void:
	use_additive_blend()


func _process(delta: float) -> void:
	super._process(delta)
	var i := 0
	while i < _ghosts.size():
		_ghosts[i].age += delta * age_scale * feel_scale
		if _ghosts[i].age >= INTERCEPTOR_TRAIL_SECONDS:
			_ghosts.remove_at(i)
		else:
			i += 1
	_track_ghosts()


## Interceptors that vanished since last frame leave their trail behind.
func _track_ghosts() -> void:
	var s := sim()
	var now: Dictionary = {}
	if s != null:
		for it: SimInterceptor in s.interceptors:
			now[it.id] = true
	for id: int in _live_trails.keys():
		if not now.has(id):
			if _ghosts.size() >= MAX_GHOSTS:
				_ghosts.remove_at(0)
			var g := Ghost.new()
			g.points = _live_trails[id]
			g.color = _live_colors[id]
			_ghosts.append(g)
			_live_trails.erase(id)
			_live_colors.erase(id)


func ghost_count() -> int:
	return _ghosts.size()


func clear_ghosts() -> void:
	_ghosts.clear()
	_live_trails.clear()
	_live_colors.clear()


## Draw-call batches (DESIGN §16), flushed at the end of _draw in this order: trails and smoke,
## then body fills, then neon outlines, then thin details (lines, beams, brackets).
var _trails: FillBatch = FillBatch.new()
var _fills: FillBatch = FillBatch.new()
var _neon: NeonBatch = NeonBatch.new()
var _details: LineBatch = LineBatch.new()


func _draw() -> void:
	_draw_all()
	_trails.flush(self)
	_fills.flush(self)
	_neon.flush(self)
	_details.flush(self)


func _draw_all() -> void:
	for g: Ghost in _ghosts:
		var fade := 1.0 - g.age / INTERCEPTOR_TRAIL_SECONDS
		_draw_tapered(g.points, Color(g.color, INTERCEPTOR_TRAIL_ALPHA * fade))
	var s := sim()
	if s == null:
		return
	if s.mods.radar:
		for e: SimEnemy in s.enemies:
			if not e.def.is_boss():
				_draw_predicted_path(e)
	for e: SimEnemy in s.enemies:
		draw_enemy(e)
	for it: SimInterceptor in s.interceptors:
		_draw_interceptor(s, it)


func draw_enemy(e: SimEnemy) -> void:
	match e.def.kind:
		EnemyDef.Kind.MIRV:
			_draw_mirv(e)
		EnemyDef.Kind.MIRV_CHILD:
			_draw_smoke(e, Palette.threat(Palette.ENEMY_MIRV), 0.8)
			_draw_arrowhead(e.pos, _dir(e), Palette.threat(Palette.ENEMY_MIRV), CHILD_SCALE)
		EnemyDef.Kind.BUNKER:
			_draw_bunker(e)
		EnemyDef.Kind.STEALTH:
			_draw_glider(e as SimGlider)
		EnemyDef.Kind.EMP_DRONE:
			_draw_drone(e as SimDrone)
		EnemyDef.Kind.CARRIER:
			_draw_carrier(e as SimCarrier)
		EnemyDef.Kind.LANCER:
			_draw_lancer(e as SimLancer)
		EnemyDef.Kind.MOTHERSHIP:
			_draw_mothership(e as SimMothership)
		_:
			_draw_smoke(e, Palette.threat(Palette.ENEMY_ICBM), 1.0)
			_draw_arrowhead(e.pos, _dir(e), Palette.threat(Palette.ENEMY_ICBM), 1.0)
	if e.is_slowed():
		_draw_frost(e)


## Overwatch Radar: a faint dotted line along where the enemy will fly if nothing hits it.
func _draw_predicted_path(e: SimEnemy) -> void:
	var color := Color(Palette.RADAR, 0.35)
	var prev := e.pos
	for i: int in range(1, RADAR_DOTS + 1):
		var at := e.predict(i * RADAR_STEP_TICKS, BattleSim.DT)
		if at.distance_to(prev) < 0.5:
			break
		_fills.add_circle(at, 1.4, color)
		prev = at


## Cryo Shells: an icy hexagonal rime with six crystal spokes around a slowed enemy.
func _draw_frost(e: SimEnemy) -> void:
	var r := e.radius + FROST_GAP
	var fade := clampf(float(e.slow_ticks) / FROST_FADE_TICKS, 0.25, 1.0)
	var hex := PackedVector2Array()
	for k: int in 7:
		hex.append(e.pos + Vector2.from_angle(TAU * float(k) / 6.0 + PI / 6.0) * r)
	_fills.add_circle(e.pos, r, Color(Palette.CRYO, 0.16 * fade))
	_details.add_polyline(hex, Color(Palette.CRYO, 0.85 * fade), 1.5)
	for k: int in 6:
		var dir := Vector2.from_angle(TAU * float(k) / 6.0)
		_details.add_line(e.pos + dir * r, e.pos + dir * (r + FROST_SPOKE), Color(Palette.CRYO, 0.7 * fade), 1.2)


## The four corners of the lock-on bracket at `target` for a shot `progress` (0..1) of the way.
static func lock_bracket(target: Vector2, progress: float) -> Array[PackedVector2Array]:
	var k := 1.0 - pow(1.0 - clampf(progress, 0.0, 1.0), 2.0)
	var half := LOCK_SIZE * lerpf(LOCK_OPEN, 1.0, k)
	var twist := LOCK_TWIST * (1.0 - k)
	var out: Array[PackedVector2Array] = []
	for n: int in 4:
		var a := twist + TAU * float(n) / 4.0
		var corner := target + Vector2(half, half).rotated(a)
		var in_x := Vector2(-LOCK_ARM, 0.0).rotated(a)
		var in_y := Vector2(0.0, -LOCK_ARM).rotated(a)
		out.append(PackedVector2Array([corner + in_x, corner, corner + in_y]))
	return out


## The last INTERCEPTOR_TRAIL_SECONDS of an interceptor's path, tail first.
static func interceptor_trail(it: SimInterceptor) -> PackedVector2Array:
	var p := minf(it.progress(), 1.0)
	var span := INTERCEPTOR_TRAIL_SECONDS / maxf(float(it.flight_ticks) * BattleSim.DT, BattleSim.DT)
	var tail := maxf(p - span, 0.0)
	var pts := PackedVector2Array()
	for i: int in TRAIL_SAMPLES + 1:
		pts.append(it.position_at(lerpf(tail, p, float(i) / float(TRAIL_SAMPLES))))
	return pts


## A glow plus a core that tapers toward the tail: the core is drawn in chunks of rising width.
func _draw_tapered(pts: PackedVector2Array, color: Color) -> void:
	if pts.size() < 2:
		return
	_trails.add_fading_strip(pts, Color(color, color.a * 0.28), 5.0)
	var n := pts.size() - 1
	var chunks := TAPER_WIDTHS.size()
	for c: int in chunks:
		var a := floori(float(n * c) / float(chunks))
		var b := floori(float(n * (c + 1)) / float(chunks))
		var seg := pts.slice(a, b + 1)
		var colors := PackedColorArray()
		for i: int in seg.size():
			colors.append(Color(color, color.a * float(a + i) / float(n)))
		_trails.add_strip(seg, colors, TAPER_WIDTHS[c])


func _dir(e: SimEnemy) -> Vector2:
	var d := e.heading()
	return d if d != Vector2.ZERO else Vector2.DOWN


func _draw_smoke(e: SimEnemy, color: Color, width_scale: float) -> void:
	var travelled := e.pos - e.origin
	var reach := maxf(e.speed, e.def.speed) * SMOKE_SECONDS
	var tail := e.origin if travelled.length() <= reach else e.pos - travelled.normalized() * reach
	var trail := PackedVector2Array([tail, tail.lerp(e.pos, 0.6), e.pos])
	var colors := PackedColorArray([Color(color, 0.0), Color(color, 0.12), Color(color, 0.45)])
	_trails.add_strip(trail, colors, SMOKE_WIDTH * 2.5 * width_scale)
	_trails.add_strip(trail, PackedColorArray([Color(color, 0.0), Color(color, 0.35), Color(color, 0.9)]), 1.2)


func _draw_arrowhead(at: Vector2, dir: Vector2, color: Color, scale: float) -> void:
	var perp := dir.orthogonal()
	var head := PackedVector2Array([at + dir * ICBM_TIP * scale, at - dir * ICBM_BACK * scale + perp * ICBM_HALF * scale,
		at - dir * (ICBM_BACK * 0.4 * scale), at - dir * ICBM_BACK * scale - perp * ICBM_HALF * scale])
	_fills.add_polygon(head, Color(color, 0.35))
	_neon.add_closed(head, color, 0.7)


## Amber tri-cluster: three small warheads circling a shared core, a thick amber trail and a
## ring that tightens as the split line nears.
func _draw_mirv(e: SimEnemy) -> void:
	var color := Palette.threat(Palette.ENEMY_MIRV)
	_draw_smoke(e, color, 1.4)
	var dir := _dir(e)
	var spin := anim_time * MIRV_SPIN
	for k: int in 3:
		var off := Vector2.from_angle(spin + TAU * float(k) / 3.0) * MIRV_CLUSTER * 0.55
		_draw_arrowhead(e.pos + off, dir, color, 0.8)
	_fills.add_circle(e.pos, 3.0, Color(Palette.BLAST_CORE_B, 0.9))
	var mirv := e as SimMirv
	if mirv != null:
		var left := clampf((mirv.split_y() - e.pos.y) / mirv.split_y(), 0.0, 1.0)
		_neon.add_arc(e.pos, MIRV_CLUSTER + 4.0 + 22.0 * left, 0.0, TAU, Color(color, 0.25 + 0.5 * (1.0 - left)), 0.45, 24)


## Orange armoured hexagon with plate seams; cracked plates (and sparks) after the first hit.
func _draw_bunker(e: SimEnemy) -> void:
	var color := Palette.threat(Palette.ENEMY_BUNKER)
	_draw_smoke(e, color, 1.8)
	var dir := _dir(e)
	var rot := dir.angle()
	var hex := PackedVector2Array()
	for k: int in 6:
		hex.append(e.pos + Vector2.from_angle(rot + TAU * float(k) / 6.0) * BUNKER_SIZE)
	_fills.add_polygon(hex, Color(color, 0.28))
	_neon.add_closed(hex, color, 0.9)
	var inner := PackedVector2Array()
	for k: int in 6:
		inner.append(e.pos + Vector2.from_angle(rot + TAU * float(k) / 6.0) * BUNKER_SIZE * 0.5)
	_neon.add_closed(inner, Color(color, 0.7), 0.5)
	_fills.add_circle(e.pos + dir * 4.0, 2.5, Color(Palette.BLAST_CORE_B, 0.9))
	if e.is_damaged():
		var crack := Palette.BLAST_CORE_B
		for k: int in [0, 2, 4]:
			var a := e.pos + Vector2.from_angle(rot + TAU * float(k) / 6.0) * BUNKER_SIZE
			var mid := e.pos + Vector2.from_angle(rot + TAU * float(k) / 6.0 + 0.35) * BUNKER_SIZE * 0.55
			_details.add_polyline(PackedVector2Array([a, mid, e.pos]), Color(crack, 0.85), 1.5)
		var flick := 0.5 + 0.5 * sin(anim_time * 23.0 + float(e.id))
		_fills.add_circle(e.pos - dir * BUNKER_SIZE, 2.0 + 2.0 * flick, Color(crack, 0.6 * flick))


## Grey chevron on a faint curved vapour trail. Off radar it vanishes, except for a flickering
## shimmer in the last 0.2 s before it reappears.
func _draw_glider(g: SimGlider) -> void:
	if g == null:
		return
	var color := Palette.threat(Palette.ENEMY_STEALTH)
	var dir := _dir(g)
	var perp := dir.orthogonal()
	var chevron := PackedVector2Array([g.pos - dir * GLIDER_LEN * 0.6 + perp * GLIDER_SPAN, g.pos + dir * GLIDER_LEN,
		g.pos - dir * GLIDER_LEN * 0.6 - perp * GLIDER_SPAN, g.pos - dir * GLIDER_LEN * 0.1])
	if g.is_visible():
		var pts := PackedVector2Array()
		for i: int in GLIDER_TRAIL_SAMPLES + 1:
			pts.append(g.point_at(g.u * float(i) / float(GLIDER_TRAIL_SAMPLES)))
		_trails.add_fading_strip(pts, Color(color, 0.35), 4.0)
		_fills.add_polygon(chevron, Color(color, 0.3))
		_neon.add_closed(chevron, color, 0.8)
		_fills.add_circle(g.pos + dir * 2.0, 2.0, Color(Palette.HUD_TEXT, 0.9))
	elif g.is_shimmering():
		var flick := 0.5 + 0.5 * sin(anim_time * 40.0 + float(g.id))
		var jitter := perp * sin(anim_time * 63.0) * 2.0
		var ghost := PackedVector2Array()
		for p: Vector2 in chevron:
			ghost.append(p + jitter)
		_neon.add_closed(ghost, Color(color, 0.25 + 0.3 * flick), 0.5)


## Green diamond with two spinning rotor arcs; a dashed line to its silo once it dives.
func _draw_drone(d: SimDrone) -> void:
	if d == null:
		return
	var color := Palette.threat(Palette.ENEMY_EMP)
	var diamond := PackedVector2Array([d.pos + Vector2(0.0, -DRONE_SIZE), d.pos + Vector2(DRONE_SIZE, 0.0),
		d.pos + Vector2(0.0, DRONE_SIZE), d.pos + Vector2(-DRONE_SIZE, 0.0)])
	_fills.add_polygon(diamond, Color(color, 0.25))
	_neon.add_closed(diamond, color, 0.8)
	_fills.add_circle(d.pos, 3.0, Color(Palette.BLAST_CORE_A, 0.9))
	var spin := anim_time * ROTOR_SPIN + float(d.id)
	for side: float in [-1.0, 1.0]:
		var hub := d.pos + Vector2(side * (DRONE_SIZE + ROTOR_RADIUS * 0.6), -DRONE_SIZE * 0.6)
		_neon.add_arc(hub, ROTOR_RADIUS, spin * side, spin * side + PI * 0.7, color, 0.45, 10)
		_neon.add_arc(hub, ROTOR_RADIUS, spin * side + PI, spin * side + PI * 1.7, color, 0.45, 10)
	if d.diving:
		var to := d.target_point
		var n := 12
		for i: int in n:
			if i % 2 == 0:
				var a := d.pos.lerp(to, float(i) / float(n))
				var b := d.pos.lerp(to, float(i + 1) / float(n))
				_details.add_line(a, b, Color(color, 0.35), 1.5)
	else:
		var tail := d.pos - Vector2(d.direction, 0.0) * 46.0
		_details.add_line(tail, d.pos - Vector2(d.direction, 0.0) * DRONE_SIZE, Color(color, 0.25), 3.0)


## Magenta faceted hull, three hexagonal pods and a core under a rotating shield while pods stand.
func _draw_carrier(c: SimCarrier) -> void:
	if c == null:
		return
	var color := Palette.threat(Palette.BOSS)
	var hull := PackedVector2Array()
	for v: Vector2 in CARRIER_HULL:
		hull.append(c.pos + v)
	_fills.add_polygon(hull, Color(color, 0.18))
	_neon.add_closed(hull, color, 1.1)
	for k: int in [1, 2, 3, 4, 7, 8]:
		_details.add_line(c.pos, c.pos + CARRIER_HULL[k] * 0.8, Color(color, 0.35), 1.5)
	var thrust := 0.6 + 0.4 * sin(anim_time * 11.0)
	for x: float in [-60.0, 60.0]:
		var nozzle := c.pos + Vector2(x, -40.0)
		_details.add_line(nozzle, nozzle + Vector2(0.0, -14.0 * thrust), Color(Palette.BLAST_CORE_B, 0.6), 4.0)
	for p: BossPart in c.parts:
		if not p.is_core:
			_draw_pod(c, p, color)
	var core := c.core()
	var at := c.part_pos(core)
	var pulse := 0.5 + 0.5 * sin(anim_time * 5.0)
	_fills.add_circle(at, core.radius, Color(color, 0.25 + 0.15 * pulse))
	_fills.add_circle(at, core.radius * 0.45, Color(Palette.BLAST_CORE_A, 0.6 + 0.3 * pulse))
	_neon.add_arc(at, core.radius, 0.0, TAU, color, 0.8, 32)
	_draw_hp_ticks(at + Vector2(0.0, -core.radius - 9.0), core.hp, core.max_hp, color)
	if c.is_shielded():
		var r := core.radius + SHIELD_GAP
		var spin := anim_time * 1.3
		for k: int in 6:
			var a := spin + TAU * float(k) / 6.0
			_neon.add_arc(at, r, a, a + TAU / 6.0 * 0.7, Color(Palette.CITY_LINE, 0.8), 0.5, 8)


## Coral faceted lance pointing down: a front plate at the tip, two flank fins, the core in the
## middle. While charging, a dashed line to the target city brightens and a ring fills at the tip.
func _draw_lancer(l: SimLancer) -> void:
	if l == null:
		return
	var color := Palette.threat(Palette.BOSS_LANCER)
	var s := sim()
	if l.is_charging() and s != null and l.target_city >= 0:
		_draw_charge(l, s.cities[l.target_city].target_point(), color)
	var body := PackedVector2Array()
	for v: Vector2 in LANCER_BODY:
		body.append(l.pos + v)
	_fills.add_polygon(body, Color(color, 0.2))
	_neon.add_closed(body, color, 1.0)
	_details.add_line(l.pos + LANCER_BODY[0], l.pos + LANCER_BODY[5], Color(color, 0.4), 1.5)
	for k: int in [2, 8]:
		_details.add_line(l.pos + LANCER_BODY[k], l.pos + LANCER_BODY[k] * Vector2(-0.2, 1.0) + Vector2(0.0, 30.0), Color(color, 0.3), 1.5)
	var front := l.parts[SimLancer.FRONT]
	_draw_plate(l.part_pos(front), PackedVector2Array([Vector2(0.0, -14.0), Vector2(15.0, -2.0), Vector2(9.0, 18.0),
		Vector2(0.0, 26.0), Vector2(-9.0, 18.0), Vector2(-15.0, -2.0)]), front, color)
	for k: int in [SimLancer.FLANK_LEFT, SimLancer.FLANK_RIGHT]:
		var p := l.parts[k]
		var side := signf(p.offset.x)
		_draw_plate(l.part_pos(p), PackedVector2Array([Vector2(-6.0 * side, -26.0), Vector2(16.0 * side, -6.0),
			Vector2(12.0 * side, 22.0), Vector2(-6.0 * side, 12.0)]), p, color)
	var core := l.core()
	var at := l.part_pos(core)
	var pulse := 0.5 + 0.5 * sin(anim_time * (4.0 + 10.0 * l.charge_fraction()))
	var guarded := l.plates_standing() > 0
	_fills.add_circle(at, core.radius * 0.8, Color(color, 0.25 + 0.2 * pulse))
	_fills.add_circle(at, core.radius * 0.35, Color(Palette.BLAST_CORE_A, 0.5 + 0.4 * pulse))
	_neon.add_arc(at, core.radius * 0.8, 0.0, TAU, Color(Palette.CITY_LINE, 0.6) if guarded else color, 0.6, 24)
	_draw_hp_ticks(at + Vector2(0.0, -core.radius - 16.0), core.hp, core.max_hp, color)


func _draw_plate(at: Vector2, shape: PackedVector2Array, p: BossPart, color: Color) -> void:
	var pts := PackedVector2Array()
	for v: Vector2 in shape:
		pts.append(at + v)
	if p.is_broken():
		_neon.add_closed(pts, Color(Palette.CITY_DEAD, 0.8), 0.4)
		var flick := 0.5 + 0.5 * sin(anim_time * 17.0 + at.x)
		_fills.add_circle(at, 2.0 + 2.0 * flick, Color(Palette.BLAST_CORE_C, 0.5 * flick))
		return
	_fills.add_polygon(pts, Color(color, 0.4))
	_neon.add_closed(pts, Palette.BLAST_CORE_B if p.hp < p.max_hp else color, 0.7)
	_draw_hp_ticks(at + Vector2(0.0, 2.0), p.hp, p.max_hp, Palette.HUD_TEXT)


func _draw_charge(l: SimLancer, city: Vector2, color: Color) -> void:
	var f := l.charge_fraction()
	var from := l.tip()
	var n := 24
	var crawl := fposmod(anim_time * 3.0, 1.0)
	for i: int in n:
		if (i + floori(crawl * 2.0)) % 2 == 0:
			_details.add_line(from.lerp(city, float(i) / float(n)), from.lerp(city, float(i + 1) / float(n)),
				Color(color, 0.25 + 0.6 * f), 1.0 + 3.0 * f)
	_neon.add_arc(from, 12.0, -PI * 0.5, -PI * 0.5 + TAU * f, color, 0.6, 24)
	var blink := 0.5 + 0.5 * sin(anim_time * (6.0 + 20.0 * f))
	var b := 30.0
	for sx: float in [-1.0, 1.0]:
		var corner := city + Vector2(sx * b, -b * 1.4)
		_details.add_polyline(PackedVector2Array([corner + Vector2(-sx * 12.0, 0.0), corner, corner + Vector2(0.0, 12.0)]),
			Color(color, 0.4 + 0.6 * blink), 2.0)


## Acid-lime wide hull with blinking rim lights and an iris bay that opens to show the glowing core.
func _draw_mothership(m: SimMothership) -> void:
	if m == null:
		return
	var color := Palette.threat(Palette.BOSS_MOTHERSHIP)
	var hull := PackedVector2Array()
	for v: Vector2 in MOTHERSHIP_HULL:
		hull.append(m.pos + v)
	_fills.add_polygon(hull, Color(color, 0.16))
	_neon.add_closed(hull, color, 1.0)
	_details.add_line(m.pos + Vector2(-140.0, -4.0), m.pos + Vector2(140.0, -4.0), Color(color, 0.3), 1.5)
	for k: int in RIM_LIGHTS:
		var u := float(k) / float(RIM_LIGHTS - 1)
		var at := m.pos + Vector2(lerpf(-120.0, 120.0, u), -22.0 + 10.0 * absf(u - 0.5))
		var on := fposmod(anim_time * 2.0 - u, 1.0) < 0.3
		_fills.add_circle(at, 2.5, Color(color, 0.95 if on else 0.3))
	var bay := m.core()
	var c := m.part_pos(bay)
	var f := m.bay_open_fraction()
	_fills.add_circle(c, bay.radius, Color(Palette.BG_TOP, 0.9))
	if f > 0.0:
		var pulse := 0.5 + 0.5 * sin(anim_time * 12.0)
		_fills.add_circle(c, bay.radius * 0.9 * f, Color(color, 0.35 + 0.25 * pulse))
		_fills.add_circle(c, bay.radius * 0.4 * f, Color(Palette.BLAST_CORE_A, 0.8))
	for k: int in IRIS_BLADES:
		var a0 := TAU * float(k) / float(IRIS_BLADES) + anim_time * 0.4
		var a1 := a0 + TAU / float(IRIS_BLADES)
		var inner := bay.radius * f
		var tip_pt := c + Vector2.from_angle((a0 + a1) * 0.5 + 0.5) * inner
		var blade := PackedVector2Array([c + Vector2.from_angle(a0) * bay.radius, c + Vector2.from_angle(a1) * bay.radius, tip_pt])
		_fills.add_polygon(blade, Color(color, 0.22))
		_details.add_polyline(blade, Color(color, 0.7), 1.2)
	_neon.add_arc(c, bay.radius, 0.0, TAU, color, 0.8, 32)
	_draw_hp_ticks(c + Vector2(0.0, bay.radius + 9.0), bay.hp, bay.max_hp, color)


func _draw_pod(c: SimCarrier, p: BossPart, color: Color) -> void:
	var at := c.part_pos(p)
	var hex := PackedVector2Array()
	for k: int in POD_SIDES:
		hex.append(at + Vector2.from_angle(TAU * float(k) / float(POD_SIDES) + PI / 6.0) * p.radius)
	if p.is_broken():
		_neon.add_closed(hex, Color(Palette.CITY_DEAD, 0.9), 0.5)
		var flick := 0.5 + 0.5 * sin(anim_time * 19.0 + p.offset.x)
		_fills.add_circle(at, 3.0 + 2.0 * flick, Color(Palette.BLAST_CORE_C, 0.5 * flick))
		return
	_fills.add_polygon(hex, Color(color, 0.35))
	_neon.add_closed(hex, Palette.PLASMA_B, 0.8)
	_fills.add_circle(at, 4.0, Color(Palette.BLAST_CORE_A, 0.9))
	_draw_hp_ticks(at + Vector2(0.0, p.radius + 8.0), p.hp, p.max_hp, color)


## A row of small pips: filled for remaining HP.
func _draw_hp_ticks(center: Vector2, hp: int, max_hp: int, color: Color) -> void:
	var w := 7.0
	var left := center.x - float(max_hp - 1) * w * 0.5
	for k: int in max_hp:
		var at := Vector2(left + float(k) * w, center.y)
		if k < hp:
			draw_rect(Rect2(at - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), Color(color, 0.95))
		else:
			draw_rect(Rect2(at - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), Color(color, 0.3), false, 1.0)


func _draw_interceptor(s: BattleSim, it: SimInterceptor) -> void:
	var color := Palette.battery_color(s.batteries[it.battery].def.kind)
	var pts := interceptor_trail(it)
	_live_trails[it.id] = pts
	_live_colors[it.id] = color
	_draw_tapered(pts, Color(color, INTERCEPTOR_TRAIL_ALPHA))
	_fills.add_circle(it.pos, 3.0, Color(Palette.BLAST_CORE_A, 0.95))
	_fills.add_circle(it.pos, 6.0, Color(color, 0.25))
	var t := it.target
	var mark := Color(color, 0.7)
	_details.add_line(t + Vector2(-TARGET_MARK, -TARGET_MARK), t + Vector2(TARGET_MARK, TARGET_MARK), mark, 1.5)
	_details.add_line(t + Vector2(-TARGET_MARK, TARGET_MARK), t + Vector2(TARGET_MARK, -TARGET_MARK), mark, 1.5)
	var progress := clampf(float(it.elapsed_ticks) / float(maxi(it.flight_ticks, 1)), 0.0, 1.0)
	var lock_alpha := 0.9
	if progress > 1.0 - LOCK_BLINK and sin(anim_time * TAU * LOCK_BLINK_HZ) < 0.0:
		lock_alpha = 0.35
	for corner: PackedVector2Array in lock_bracket(t, progress):
		_details.add_polyline(corner, Color(color, lock_alpha), 1.5)
