class_name FxLayer
extends ViewLayer
## Explosions (blast core + neon ring; Plasma cloud; red impact) and short pulses for kills,
## launches, dry fire and city hits. Additive blend.

const KILL_FLASH_LIFE := 0.22
const SPARK_LIFE := 0.5
const SPARKS := 10
const SPARK_LEN := 26.0
const MUZZLE_LIFE := 0.18
const CITY_FLASH_LIFE := 0.6
const MAX_PULSES := 96
const SPLIT_FLASH_LIFE := 0.45
const HIT_FLASH_LIFE := 0.3


class Pulse:
	var pos: Vector2
	var age: float = 0.0
	var life: float = 0.3
	var kind: int = 0
	var color: Color = Color.WHITE
	var size: float = 20.0
	var spin: float = 0.0


enum PulseKind { KILL, MUZZLE, DRY, CITY, SPLIT, HIT }

var _pulses: Array[Pulse] = []


func _ready() -> void:
	use_additive_blend()


func on_events(events: Array[SimEvent]) -> void:
	var s := sim()
	for e: SimEvent in events:
		match e.type:
			SimEvent.Type.ENEMY_DESTROYED:
				_add(e.pos, PulseKind.KILL, KILL_FLASH_LIFE + SPARK_LIFE, Palette.ENEMY_ICBM, 18.0, float(e.enemy_id))
			SimEvent.Type.FIRED:
				if s != null and e.battery >= 0:
					_add(s.batteries[e.battery].launch_point(), PulseKind.MUZZLE, MUZZLE_LIFE,
						Palette.battery_color(s.batteries[e.battery].def.kind), 16.0, 0.0)
			SimEvent.Type.DRY_FIRE:
				if s != null:
					for b: SimBattery in s.batteries:
						_add(b.launch_point() + Vector2(0.0, 40.0), PulseKind.DRY, 0.35, Palette.HUD_WARN, 30.0, 0.0)
			SimEvent.Type.MIRV_SPLIT:
				_add(e.pos, PulseKind.SPLIT, SPLIT_FLASH_LIFE, Palette.ENEMY_MIRV, 34.0, 0.0)
			SimEvent.Type.ENEMY_HIT:
				var hit := s.find_enemy(e.enemy_id) if s != null else null
				if hit != null:
					_add(e.pos, PulseKind.HIT, HIT_FLASH_LIFE, Palette.ENEMY_BUNKER, 22.0, float(e.enemy_id))
			SimEvent.Type.CITY_DESTROYED:
				_add(e.pos, PulseKind.CITY, CITY_FLASH_LIFE, Palette.HUD_WARN, 90.0, 0.0)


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


func _process(delta: float) -> void:
	super._process(delta)
	var i := 0
	while i < _pulses.size():
		_pulses[i].age += delta
		if _pulses[i].age >= _pulses[i].life:
			_pulses.remove_at(i)
		else:
			i += 1


func clear() -> void:
	_pulses.clear()


func _draw() -> void:
	var s := sim()
	if s != null:
		for x: SimExplosion in s.explosions:
			_draw_explosion(s, x)
	for p: Pulse in _pulses:
		_draw_pulse(p)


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
		draw_circle(x.pos, r, Color(Palette.ENEMY_ICBM, 0.22 * fade))
		Neon.circle(self, x.pos, r, Color(Palette.ENEMY_ICBM, fade), 0.8)
		return
	var kind := s.batteries[x.owner_battery].def.kind if x.owner_battery >= 0 else WeaponDef.Kind.FLAK
	if kind == WeaponDef.Kind.PLASMA:
		_draw_plasma(x, r, t, fade)
		return
	var ring := Palette.battery_color(kind)
	if t < BattleSim.DT * 2.0:
		draw_circle(x.pos, r * 1.6, Color(Palette.BLAST_CORE_A, 0.5))
	draw_circle(x.pos, r, Color(Palette.blast_core(u), 0.22 * fade))
	draw_circle(x.pos, r * 0.55, Color(Palette.blast_core(u * 0.6), 0.35 * fade))
	Neon.circle(self, x.pos, r, Color(ring, fade))
	Neon.circle(self, x.pos, r * 1.25 + 10.0 * u, Color(ring, 0.25 * fade), 0.5)


func _draw_plasma(x: SimExplosion, r: float, t: float, fade: float) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 9.0)
	var tint := Palette.PLASMA_A.lerp(Palette.PLASMA_B, pulse)
	draw_circle(x.pos, r, Color(tint, 0.16 * fade))
	draw_circle(x.pos, r * 0.7, Color(Palette.PLASMA_B, 0.12 * fade))
	draw_circle(x.pos, r * 0.35, Color(Palette.BLAST_CORE_A, 0.10 * fade))
	Neon.circle(self, x.pos, r, Color(Palette.PLASMA_A, fade), 1.0, 64)
	for k: int in 3:
		var rr := r * (0.45 + 0.17 * float(k))
		var a0 := t * (1.5 + float(k)) * (1.0 if k % 2 == 0 else -1.0)
		Neon.arc(self, x.pos, rr, a0, a0 + PI * 0.6, Color(Palette.PLASMA_B, 0.6 * fade), 0.5, 16)
		Neon.arc(self, x.pos, rr, a0 + PI, a0 + PI * 1.6, Color(Palette.PLASMA_B, 0.6 * fade), 0.5, 16)


func _draw_pulse(p: Pulse) -> void:
	var k := p.age / p.life
	match p.kind:
		PulseKind.KILL:
			var flash := clampf(1.0 - p.age / KILL_FLASH_LIFE, 0.0, 1.0)
			if flash > 0.0:
				draw_circle(p.pos, p.size * flash, Color(Palette.BLAST_CORE_A, 0.9 * flash))
			for i: int in SPARKS:
				var ang := TAU * float(i) / float(SPARKS) + p.spin
				var dir := Vector2.from_angle(ang)
				var a := p.pos + dir * (6.0 + SPARK_LEN * k)
				var b := a + dir * 8.0 * (1.0 - k)
				draw_line(a, b, Color(p.color, 1.0 - k), 2.0, true)
		PulseKind.MUZZLE:
			draw_circle(p.pos, p.size * (1.0 - k), Color(p.color, 0.8 * (1.0 - k)))
		PulseKind.DRY:
			Neon.circle(self, p.pos, p.size * (0.5 + k), Color(p.color, 1.0 - k), 0.6, 24)
		PulseKind.SPLIT:
			draw_circle(p.pos, p.size * (1.0 - k) * 0.6, Color(Palette.BLAST_CORE_A, 0.8 * (1.0 - k)))
			Neon.circle(self, p.pos, p.size * (0.3 + 1.4 * k), Color(p.color, 1.0 - k), 0.7, 32)
		PulseKind.HIT:
			Neon.circle(self, p.pos, p.size * (0.4 + 0.8 * k), Color(p.color, 1.0 - k), 0.6, 6)
			for i: int in 6:
				var dir := Vector2.from_angle(TAU * float(i) / 6.0 + p.spin)
				draw_line(p.pos + dir * 10.0 * (1.0 + k), p.pos + dir * 18.0 * (1.0 + k), Color(Palette.BLAST_CORE_B, 1.0 - k), 1.5, true)
		PulseKind.CITY:
			draw_circle(p.pos, p.size * (0.4 + k), Color(p.color, 0.35 * (1.0 - k)))
			Neon.circle(self, p.pos, p.size * (0.4 + 1.2 * k), Color(Palette.BLAST_CORE_C, 1.0 - k))
