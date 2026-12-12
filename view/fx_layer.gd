class_name FxLayer
extends ViewLayer
## Explosions (blast core + neon ring; Plasma cloud; red impact) and short pulses for kills,
## launches, dry fire and city hits. Additive blend.

const KILL_FLASH_LIFE := 0.22
const SPARK_LIFE := 0.5
const SPARKS := 10
const SPARK_LEN := 26.0
const MUZZLE_LIFE := 0.18
## V2.3: the muzzle glow shrank (16 → 9 px) so DebrisLayer's muzzle star reads over it.
const MUZZLE_SIZE := 9.0
const CITY_FLASH_LIFE := 0.6
const MAX_PULSES := 96
const SPLIT_FLASH_LIFE := 0.45
const HIT_FLASH_LIFE := 0.3
const POINTS_LIFE := 0.9
const POINTS_SIZE := 22
const POINTS_RISE := 40.0
## Combo labels punch in (DESIGN §10): scale 1.6 → 1.0 over 120 ms, then rise and fade.
const PUNCH_SCALE := 1.6
const PUNCH_SECONDS := 0.12
const COMBO_LIFE := 1.1
const COMBO_BASE_SIZE := 26
const COMBO_SIZE_PER_K := 6
const COMBO_OFFSET := Vector2(0.0, -34.0)
## v3 close call (D042): a warning-coloured banner above the kill (above the combo label), kept clear
## of the screen edges. Close calls from one blast share one banner that totals them.
const CLOSE_CALL_LIFE := 1.2
const CLOSE_CALL_SIZE := 24
const CLOSE_CALL_OFFSET := Vector2(0.0, -96.0)
const CLOSE_CALL_MARGIN_X := 170.0
const LAUNCH_FLASH_LIFE := 0.5
const DEFLECT_LIFE := 0.25
const BOSS_BREAK_LIFE := 0.7
const FINALE_LIFE := 1.6
const BEAM_LIFE := 0.5
const BAY_FLASH_LIFE := 0.4
const CRYO_PULSE_LIFE := 0.5
const CRYO_PULSE_SIZE := 150.0
const ARC_LIFE := 0.35
const ARC_SEGMENTS := 7
const ARC_JITTER := 9.0
const TRACER_LIFE := 0.12
const SHIELD_FLASH_LIFE := 0.6
const REBUILD_FLASH_LIFE := 1.2
const COMBO_NAMES: Array[String] = ["", "", "DOUBLE", "TRIPLE"]
## Blast core (S4.2): a radial glow texture generated in code (white centre → transparent edge),
## tinted by the blast-core ramp. GLOW_SPREAD: glow size relative to the blast radius.
const GLOW_SIZE := 128
const GLOW_SPREAD := 1.35
const GLOW_ALPHA := 0.55
const HOT_SPREAD := 0.7
const HOT_ALPHA := 0.75


class Pulse:
	var pos: Vector2
	var age: float = 0.0
	var life: float = 0.3
	var kind: int = 0
	var color: Color = Color.WHITE
	var size: float = 20.0
	var spin: float = 0.0
	var text: String = ""
	## Combo labels: the explosion family they belong to (a newer label replaces an older one).
	var family: int = -1
	## Close-call banners: the family they total (one banner per blast, D042), and the running sums.
	var close_family: int = -1
	var close_count: int = 0
	var close_points: int = 0
	## BEAM: the other end.
	var from: Vector2 = Vector2.ZERO


## VectorFont cap height as a share of a TEXT pulse's nominal (font) size.
const TEXT_HEIGHT_SHARE := 0.72

enum PulseKind { KILL, MUZZLE, DRY, CITY, SPLIT, HIT, TEXT, RING, BEAM, ARC }

var _pulses: Array[Pulse] = []
static var _glow: GradientTexture2D = null
## Set on the afterglow echo (S4.1): it draws `mirror_of`'s pulses (the same array) and the same
## sim explosions into the afterglow buffer, never ages or adds pulses itself.
var mirror_of: FxLayer = null
## Multiplies how fast pulses age (visual QA freezes them at 0 to capture short-lived tracers).
var age_scale: float = 1.0
## Game feel: VFX run at 20 % during a hit-stop (GameFeel.vfx_scale()).
var feel_scale: float = 1.0


func _ready() -> void:
	use_additive_blend()


func on_events(events: Array[SimEvent]) -> void:
	var s := sim()
	for e: SimEvent in events:
		match e.type:
			SimEvent.Type.ENEMY_DESTROYED:
				_add(e.pos, PulseKind.KILL, KILL_FLASH_LIFE + SPARK_LIFE, Palette.threat(Palette.ENEMY_ICBM), 18.0, float(e.enemy_id))
				if e.points > 0:
					_add_text(e.pos, "+%d" % e.points, POINTS_LIFE, Palette.HUD_TEXT, POINTS_SIZE)
				if e.value >= 2:
					_drop_combo_label(e.family_id)
					_add_text(e.pos + COMBO_OFFSET, combo_label(e.value), COMBO_LIFE, Palette.RARITY_RARE,
						COMBO_BASE_SIZE + COMBO_SIZE_PER_K * e.value)
					_pulses[_pulses.size() - 1].family = e.family_id
			SimEvent.Type.CLOSE_CALL:
				_close_call(e)
			SimEvent.Type.FIRED:
				if s != null and e.battery >= 0:
					_add(s.batteries[e.battery].launch_point(), PulseKind.MUZZLE, MUZZLE_LIFE,
						Palette.battery_color(s.batteries[e.battery].def.kind), MUZZLE_SIZE, 0.0)
			SimEvent.Type.DRY_FIRE:
				if s != null:
					for b: SimBattery in s.batteries:
						_add(b.launch_point() + Vector2(0.0, 40.0), PulseKind.DRY, 0.35, Palette.HUD_WARN, 30.0, 0.0)
			SimEvent.Type.MIRV_SPLIT:
				_add(e.pos, PulseKind.SPLIT, SPLIT_FLASH_LIFE, Palette.threat(Palette.ENEMY_MIRV), 34.0, 0.0)
			SimEvent.Type.ENEMY_HIT:
				var hit := s.find_enemy(e.enemy_id) if s != null else null
				if hit != null:
					_add(e.pos, PulseKind.HIT, HIT_FLASH_LIFE, enemy_color(hit.def.kind), 22.0, float(e.enemy_id))
			SimEvent.Type.BOSS_LAUNCH:
				_add(e.pos, PulseKind.RING, LAUNCH_FLASH_LIFE, Palette.threat(Palette.BOSS), 60.0, 0.0)
			SimEvent.Type.BOSS_DEFLECT:
				_add(e.pos, PulseKind.RING, DEFLECT_LIFE, Palette.CITY_LINE, 20.0, 0.0)
			SimEvent.Type.BOSS_PLATE_BROKEN:
				_add(e.pos, PulseKind.KILL, KILL_FLASH_LIFE + SPARK_LIFE, Palette.BLAST_CORE_C, 26.0, float(e.value))
				if e.points > 0:
					_add_text(e.pos, "+%d" % e.points, POINTS_LIFE, Palette.HUD_TEXT, POINTS_SIZE)
			SimEvent.Type.BOSS_DEFEATED:
				_add(e.pos, PulseKind.CITY, BOSS_BREAK_LIFE, Palette.threat(Palette.BOSS), 160.0, 0.0)
			SimEvent.Type.LANCER_BEAM:
				var lancer := s.find_enemy(e.enemy_id) as SimLancer if s != null else null
				if lancer != null:
					_add(e.pos, PulseKind.BEAM, BEAM_LIFE, Palette.threat(Palette.BOSS_LANCER), 10.0, 0.0)
					_pulses[_pulses.size() - 1].from = lancer.tip()
			SimEvent.Type.BAY_OPEN:
				_add(e.pos, PulseKind.RING, BAY_FLASH_LIFE, Palette.threat(Palette.BOSS_MOTHERSHIP), 48.0, 0.0)
			SimEvent.Type.FINALE:
				_add(e.pos, PulseKind.RING, FINALE_LIFE, Palette.BLAST_CORE_A, 420.0, 0.0)
			SimEvent.Type.CITY_DESTROYED:
				_add(e.pos, PulseKind.CITY, CITY_FLASH_LIFE, Palette.HUD_WARN, 90.0, 0.0)
			SimEvent.Type.CRYO:
				_add(e.pos, PulseKind.RING, CRYO_PULSE_LIFE, Palette.CRYO, CRYO_PULSE_SIZE, 0.0)
			SimEvent.Type.ARC:
				_add(e.pos, PulseKind.ARC, ARC_LIFE, Palette.ARC, 2.0, float(e.enemy_id))
				_pulses[_pulses.size() - 1].from = e.from_pos
			SimEvent.Type.CIWS_SHOT:
				_add(e.pos, PulseKind.BEAM, TRACER_LIFE, Palette.TRACER, 3.0, 0.0)
				_pulses[_pulses.size() - 1].from = e.from_pos
			SimEvent.Type.SHIELD_ABSORB:
				_add(e.pos + Vector2(0.0, -40.0), PulseKind.RING, SHIELD_FLASH_LIFE, Palette.SHIELD, 90.0, 0.0)
			SimEvent.Type.EMP_BLOCKED:
				_add(e.pos, PulseKind.RING, SHIELD_FLASH_LIFE, Palette.SHIELD, 50.0, 0.0)
			SimEvent.Type.FUZED:
				_add(e.pos, PulseKind.SPLIT, SPLIT_FLASH_LIFE * 0.5, Palette.BLAST_CORE_B, 18.0, 0.0)
			SimEvent.Type.CITY_REBUILT:
				_add(e.pos + Vector2(0.0, -30.0), PulseKind.RING, REBUILD_FLASH_LIFE, Palette.CITY_LINE, 110.0, 0.0)


## The colour family of an enemy kind (hit sparks and flashes).
static func enemy_color(kind: EnemyDef.Kind) -> Color:
	match kind:
		EnemyDef.Kind.MIRV, EnemyDef.Kind.MIRV_CHILD:
			return Palette.threat(Palette.ENEMY_MIRV)
		EnemyDef.Kind.BUNKER:
			return Palette.threat(Palette.ENEMY_BUNKER)
		EnemyDef.Kind.STEALTH:
			return Palette.threat(Palette.ENEMY_STEALTH)
		EnemyDef.Kind.EMP_DRONE:
			return Palette.threat(Palette.ENEMY_EMP)
		EnemyDef.Kind.LANCER:
			return Palette.threat(Palette.BOSS_LANCER)
		EnemyDef.Kind.MOTHERSHIP:
			return Palette.threat(Palette.BOSS_MOTHERSHIP)
		EnemyDef.Kind.CARRIER:
			return Palette.threat(Palette.BOSS)
	return Palette.threat(Palette.ENEMY_ICBM)


## DOUBLE, TRIPLE, then ×4 … ×8 (DESIGN §8).
static func combo_label(k: int) -> String:
	if k < COMBO_NAMES.size():
		return COMBO_NAMES[k]
	return "×%d" % k


func _drop_combo_label(family: int) -> void:
	var i := 0
	while i < _pulses.size():
		if _pulses[i].kind == PulseKind.TEXT and _pulses[i].family == family:
			_pulses.remove_at(i)
		else:
			i += 1


## Combo labels currently on screen (tests).
func combo_labels() -> PackedStringArray:
	var out := PackedStringArray()
	for p: Pulse in _pulses:
		if p.kind == PulseKind.TEXT and p.family >= 0:
			out.append(p.text)
	return out


## "CLOSE CALL +60", or "CLOSE CALL ×2 +120" for several from one blast.
static func close_call_label(points: int, count: int = 1) -> String:
	if count > 1:
		return "CLOSE CALL ×%d +%d" % [count, points]
	return "CLOSE CALL +%d" % points


func _close_call(e: SimEvent) -> void:
	for p: Pulse in _pulses:
		if p.kind == PulseKind.TEXT and p.close_family >= 0 and p.close_family == e.family_id:
			p.close_count += 1
			p.close_points += e.points
			p.text = close_call_label(p.close_points, p.close_count)
			p.age = 0.0
			return
	_add_text(close_call_anchor(e.pos), close_call_label(e.points), CLOSE_CALL_LIFE, Palette.HUD_WARN, CLOSE_CALL_SIZE)
	var banner := _pulses[_pulses.size() - 1]
	banner.close_family = e.family_id
	banner.close_count = 1
	banner.close_points = e.points


## Close-call banners currently on screen (tests).
func close_call_labels() -> PackedStringArray:
	var out := PackedStringArray()
	for p: Pulse in _pulses:
		if p.kind == PulseKind.TEXT and p.close_family >= 0:
			out.append(p.text)
	return out


## Where the close-call banner sits: above the kill, with x kept inside the playfield margins.
static func close_call_anchor(kill_at: Vector2) -> Vector2:
	var at := kill_at + CLOSE_CALL_OFFSET
	at.x = clampf(at.x, CLOSE_CALL_MARGIN_X, Catalog.FIELD_SIZE.x - CLOSE_CALL_MARGIN_X)
	return at


func _add_text(at: Vector2, text: String, life: float, color: Color, size: int) -> void:
	_add(at, PulseKind.TEXT, life, color, float(size), 0.0)
	_pulses[_pulses.size() - 1].text = text


func _add(at: Vector2, kind: PulseKind, life: float, color: Color, size: float, spin: float) -> void:
	if _pulses.size() >= MAX_PULSES:
		_pulses.remove_at(0)
	var p := Pulse.new()
	p.pos = at
	p.kind = kind
	p.life = life
	p.color = color
	p.size = size
	p.spin = spin
	_pulses.append(p)


## Makes this layer the afterglow echo of `source`.
func mirror(source: FxLayer) -> void:
	mirror_of = source
	_pulses = source._pulses


func _process(delta: float) -> void:
	super._process(delta)
	if mirror_of != null:
		anim_time = mirror_of.anim_time
		age_scale = mirror_of.age_scale
		# Exponential moving average with AfterglowFade: buffer = buffer·(1−a) + a·fx, so still
		# FX converge to their real brightness and vanished FX linger and fade.
		modulate.a = 1.0 - exp(-delta / AfterglowFade.DECAY_SECONDS)
		return
	advance(delta * age_scale * feel_scale)


## Ages every pulse by `delta` seconds of effect time (visual QA steps it while frozen).
func advance(delta: float) -> void:
	var i := 0
	while i < _pulses.size():
		_pulses[i].age += delta
		if _pulses[i].age >= _pulses[i].life:
			_pulses.remove_at(i)
		else:
			i += 1


func clear() -> void:
	_pulses.clear()


func pulse_count() -> int:
	return _pulses.size()


var _neon: NeonBatch = NeonBatch.new()


func _draw() -> void:
	var s := sim()
	if s != null:
		for x: SimExplosion in s.explosions:
			_draw_explosion(s, x)
	for p: Pulse in _pulses:
		_draw_pulse(p)
	# Rings, arcs and popup text are one NeonBatch, drawn on top (DESIGN §16 draw calls).
	_neon.flush(self)


func _draw_explosion(s: BattleSim, x: SimExplosion) -> void:
	var r := x.radius_now
	if r <= 0.5:
		return
	var t := x.age_seconds(BattleSim.DT)
	var life := maxf(x.lifetime(), 0.001)
	var u := clampf(t / life, 0.0, 1.0)
	var fade := 1.0
	if t > x.grow + x.hold:
		fade = clampf(1.0 - (t - x.grow - x.hold) / maxf(x.fade, 0.001), 0.0, 1.0)
	if not x.harmful:
		draw_circle(x.pos, r, Color(Palette.threat(Palette.ENEMY_ICBM), 0.22 * fade))
		_neon.add_arc(x.pos, r, 0.0, TAU, Color(Palette.threat(Palette.ENEMY_ICBM), fade), 0.8, Neon.CIRCLE_SEGMENTS)
		return
	var kind := s.batteries[x.owner_battery].def.kind if x.owner_battery >= 0 else WeaponDef.Kind.FLAK
	if kind == WeaponDef.Kind.PLASMA and not x.drone_burst:
		_draw_plasma(x, r, t, fade)
		return
	var ring := Palette.ENEMY_EMP if x.drone_burst else Palette.battery_color(kind)
	if x.bomblet:
		# Cluster Flak: a thin tether back to the parent blast's centre, and its ring.
		draw_line(x.parent_pos, x.pos, Color(ring, 0.35 * fade), 1.0, true)
		_neon.add_arc(x.parent_pos, x.parent_pos.distance_to(x.pos), 0.0, TAU, Color(ring, 0.18 * fade), 0.4, 40)
	if t < BattleSim.DT * 2.0 and not FxSettings.reduce_flashes:
		draw_circle(x.pos, r * 1.6, Color(Palette.BLAST_CORE_A, 0.5))
	draw_glow(x.pos, r * GLOW_SPREAD, Color(Palette.blast_core(u), GLOW_ALPHA * fade))
	draw_glow(x.pos, r * HOT_SPREAD, Color(Palette.blast_core(u * 0.6), HOT_ALPHA * fade))
	_neon.add_arc(x.pos, r, 0.0, TAU, Color(ring, fade), 1.0, Neon.CIRCLE_SEGMENTS)
	_neon.add_arc(x.pos, r * 1.25 + 10.0 * u, 0.0, TAU, Color(ring, 0.25 * fade), 0.5, Neon.CIRCLE_SEGMENTS)


## The cloud's rim (its true hit radius) and counter-rotating arcs; PlasmaLayer draws the fire.
func _draw_plasma(x: SimExplosion, r: float, t: float, fade: float) -> void:
	_neon.add_arc(x.pos, r, 0.0, TAU, Color(Palette.PLASMA_A, fade), 1.0, 64)
	for k: int in 3:
		var rr := r * (0.45 + 0.17 * float(k))
		var a0 := t * (1.5 + float(k)) * (1.0 if k % 2 == 0 else -1.0)
		_neon.add_arc(x.pos, rr, a0, a0 + PI * 0.6, Color(Palette.PLASMA_B, 0.6 * fade), 0.5, 16)
		_neon.add_arc(x.pos, rr, a0 + PI, a0 + PI * 1.6, Color(Palette.PLASMA_B, 0.6 * fade), 0.5, 16)


func _draw_pulse(p: Pulse) -> void:
	var k := p.age / p.life
	match p.kind:
		PulseKind.KILL:
			# V2.2: the white core flash moved to DebrisLayer (2 frames, not 0.22 s: a long flash
			# reads as a light source); the radial sparks stay.
			for i: int in SPARKS:
				var ang := TAU * float(i) / float(SPARKS) + p.spin
				var dir := Vector2.from_angle(ang)
				var a := p.pos + dir * (6.0 + SPARK_LEN * k)
				var b := a + dir * 8.0 * (1.0 - k)
				draw_line(a, b, Color(p.color, 1.0 - k), 2.0, true)
		PulseKind.MUZZLE:
			draw_circle(p.pos, p.size * (1.0 - k), Color(p.color, 0.8 * (1.0 - k)))
		PulseKind.DRY:
			_neon.add_arc(p.pos, p.size * (0.5 + k), 0.0, TAU, Color(p.color, 1.0 - k), 0.6, 24)
		PulseKind.SPLIT:
			draw_circle(p.pos, p.size * (1.0 - k) * 0.6, flash_color(p.color, 0.8 * (1.0 - k)))
			_neon.add_arc(p.pos, p.size * (0.3 + 1.4 * k), 0.0, TAU, Color(p.color, 1.0 - k), 0.7, 32)
		PulseKind.HIT:
			_neon.add_arc(p.pos, p.size * (0.4 + 0.8 * k), 0.0, TAU, Color(p.color, 1.0 - k), 0.6, 6)
			for i: int in 6:
				var dir := Vector2.from_angle(TAU * float(i) / 6.0 + p.spin)
				draw_line(p.pos + dir * 10.0 * (1.0 + k), p.pos + dir * 18.0 * (1.0 + k), Color(Palette.BLAST_CORE_B, 1.0 - k), 1.5, true)
		PulseKind.BEAM:
			var w := p.size * (1.0 - k)
			draw_line(p.from, p.pos, Color(p.color, 0.35 * (1.0 - k)), w * 2.2, true)
			draw_line(p.from, p.pos, Color(Palette.BLAST_CORE_A, 1.0 - k), maxf(1.0, w * 0.5), true)
			draw_circle(p.pos, 40.0 * (0.5 + k), Color(p.color, 0.3 * (1.0 - k)))
		PulseKind.ARC:
			_draw_arc(p, k)
		PulseKind.RING:
			draw_circle(p.pos, p.size * k, Color(p.color, 0.12 * (1.0 - k)))
			_neon.add_arc(p.pos, maxf(1.0, p.size * k), 0.0, TAU, Color(p.color, 1.0 - k), 0.8, 48)
		PulseKind.TEXT:
			# Popups and combo labels in the stroke font (DESIGN §11); `size` is the cap height.
			var alpha := 1.0 - k * k
			var height := p.size * TEXT_HEIGHT_SHARE * (punch(p.age) if p.family >= 0 else 1.0)
			var at := p.pos + Vector2(0.0, -POINTS_RISE * k)
			VectorFont.add_to(_neon, p.text, at - Vector2(VectorFont.measure(p.text, height) * 0.5, height * 0.5), height,
				Color(p.color, alpha))
		PulseKind.CITY:
			draw_circle(p.pos, p.size * (0.4 + k), Color(p.color, 0.35 * (1.0 - k)))
			_neon.add_arc(p.pos, p.size * (0.4 + 1.2 * k), 0.0, TAU, Color(Palette.BLAST_CORE_C, 1.0 - k), 1.0, Neon.CIRCLE_SEGMENTS)


## The shared radial glow: bright centre, smooth falloff to nothing at the edge.
static func glow_texture() -> GradientTexture2D:
	if _glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.width = GLOW_SIZE
		_glow.height = GLOW_SIZE
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
	return _glow


## A soft additive glow of radius `radius` tinted `tint`.
func draw_glow(at: Vector2, radius: float, tint: Color) -> void:
	draw_texture_rect(glow_texture(), Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, tint)


## Combo label scale at `age` seconds: PUNCH_SCALE easing out to 1 over PUNCH_SECONDS.
static func punch(age: float) -> float:
	var k := clampf(age / PUNCH_SECONDS, 0.0, 1.0)
	return lerpf(PUNCH_SCALE, 1.0, 1.0 - (1.0 - k) * (1.0 - k))


## A white flash, or (Reduce Flashes) a dim flash in the event's own colour.
static func flash_color(tint: Color, alpha: float) -> Color:
	if FxSettings.reduce_flashes:
		return Color(tint, alpha * FxSettings.REDUCED_CHROMA)
	return Color(Palette.BLAST_CORE_A, alpha)


## Chain-lightning: a jagged bolt (seeded per target so it doesn't flicker) with a bright core.
func _draw_arc(p: Pulse, k: float) -> void:
	var pts := PackedVector2Array([p.from])
	var dir := p.pos - p.from
	var side := dir.orthogonal().normalized()
	for i: int in range(1, ARC_SEGMENTS):
		var f := float(i) / float(ARC_SEGMENTS)
		var wobble := sin(p.spin * 12.9898 + float(i) * 78.233) * ARC_JITTER
		pts.append(p.from + dir * f + side * wobble)
	pts.append(p.pos)
	var alpha := 1.0 - k
	draw_polyline(pts, Color(p.color, 0.35 * alpha), 6.0, true)
	draw_polyline(pts, Color(Palette.BLAST_CORE_A, alpha), 1.6, true)
