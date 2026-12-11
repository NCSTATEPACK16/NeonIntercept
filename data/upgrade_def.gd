class_name UpgradeDef
extends Resource
## One draftable upgrade (DESIGN §9). Built by Catalog; never authored as .tres.
## Its effect is data: `params` maps Modifiers effect keys to per-stack values, and the Modifiers
## aggregate folds them together. Gameplay never checks `id`.

enum Rarity { COMMON, UNCOMMON, RARE }

@export var id: StringName = &""
@export var display_name: String = ""
@export var rarity: Rarity = Rarity.COMMON
## 0 = unlimited (Rebuild City).
@export var max_stacks: int = 1
## Synergy tags for the card UI: flak, plasma, rail, defense, economy, control.
@export var tags: PackedStringArray = PackedStringArray()
## Card text; {key} is replaced by the param of that name (see describe()).
@export var text: String = ""
## Effect key -> per-stack value (see Modifiers.apply_param for the keys).
@export var params: Dictionary = {}
## Trade-off card (red frame): it also makes something worse.
@export var trade_off: bool = false


func is_unlimited() -> bool:
	return max_stacks <= 0


## True when `owned` more stacks can't be added.
func is_maxed(owned: int) -> bool:
	return not is_unlimited() and owned >= max_stacks


## The card text with real numbers from the params.
func describe() -> String:
	var values: Dictionary = {}
	for key: Variant in params:
		values[key] = format_value(params[key])
	return text.format(values)


static func format_value(v: Variant) -> String:
	if typeof(v) == TYPE_FLOAT:
		var f := float(v)
		if is_equal_approx(f, roundf(f)):
			return str(roundi(f))
		return String.num(f, 2)
	if typeof(v) == TYPE_BOOL:
		return "on" if bool(v) else "off"
	return str(v)


static func rarity_name(r: Rarity) -> String:
	match r:
		Rarity.UNCOMMON:
			return "UNCOMMON"
		Rarity.RARE:
			return "RARE"
	return "COMMON"
