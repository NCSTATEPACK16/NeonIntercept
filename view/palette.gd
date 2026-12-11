class_name Palette
extends RefCounted
## DESIGN §11 palette tokens. Never write hex colours anywhere else.

const BG_TOP := Color("03050D")
const BG_HORIZON := Color("0A1030")
const GRID := Color("1B2A6B59")
const STAR := Color("CFE8FF")
const TERRAIN_FILL := Color("0B1533")
const TERRAIN_EDGE := Color("2F6BFF")
const CITY_LINE := Color("3DF5FF")
const CITY_WINDOW := Color("9CF7FF")
const CITY_DEAD := Color("2A3550")
const SILO_LINE := Color("7FD1FF")
const SILO_EMP := Color("FFD23D")
const SILO_OFFLINE := Color("FF3B5C")
const FLAK := Color("3DF5FF")
const PLASMA_A := Color("B26BFF")
const PLASMA_B := Color("FF4FD8")
const RAIL := Color("EAFBFF")
const ENEMY_ICBM := Color("FF3B5C")
const ENEMY_MIRV := Color("FFB020")
const ENEMY_STEALTH := Color("9AA4B8")
const ENEMY_BUNKER := Color("FF7A1A")
const ENEMY_EMP := Color("7CFF6B")
const BOSS := Color("FF2E88")
const BOSS_LANCER := Color("FF6F61")
const BOSS_MOTHERSHIP := Color("B8FF3D")
const BLAST_CORE_A := Color("FFFFFF")
const BLAST_CORE_B := Color("FFE08A")
const BLAST_CORE_C := Color("FF8A3D")
const HUD_TEXT := Color("E6FBFF")
const HUD_WARN := Color("FF3B5C")
const RARITY_COMMON := Color("9FB3C8")
const RARITY_UNCOMMON := Color("3DF5FF")
const RARITY_RARE := Color("FFB020")
const RARITY_TRADEOFF := Color("FF3B5C")
## Upgrade visuals (S3): cryo frost, city shield dome, chain arcs, CIWS tracer, radar paths.
const CRYO := Color("B8F4FF")
const SHIELD := Color("4DA6FF")
const ARC := Color("D9D2FF")
const TRACER := Color("FFE08A")
const RADAR := Color("7CFFB2")
## Colour-safe mode (DESIGN §11): every threat turns orange or yellow; the player stays blue/white.
const SAFE_THREAT_A := Color("FF9F1C")
const SAFE_THREAT_B := Color("FFD166")

## Set from the `color_safe` setting.
static var color_safe: bool = false


## The colour to draw threat token `token` with: itself, or its colour-safe stand-in.
## Shapes already differ per type, so two safe hues are enough.
static func threat(token: Color) -> Color:
	if not color_safe:
		return token
	var rgb := Color(token, 1.0)
	if rgb == ENEMY_MIRV or rgb == ENEMY_EMP or rgb == ENEMY_STEALTH or rgb == BOSS_MOTHERSHIP:
		return Color(SAFE_THREAT_B, token.a)
	return Color(SAFE_THREAT_A, token.a)


static func battery_color(kind: WeaponDef.Kind) -> Color:
	match kind:
		WeaponDef.Kind.PLASMA:
			return PLASMA_A
		WeaponDef.Kind.RAIL:
			return RAIL
	return FLAK


## White → yellow → orange over u in 0..1 (DESIGN §11 blast_core).
static func blast_core(u: float) -> Color:
	if u < 0.5:
		return BLAST_CORE_A.lerp(BLAST_CORE_B, u * 2.0)
	return BLAST_CORE_B.lerp(BLAST_CORE_C, (u - 0.5) * 2.0)
