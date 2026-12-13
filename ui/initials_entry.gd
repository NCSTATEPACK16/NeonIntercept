class_name InitialsEntry
extends RefCounted
## v3 initials editor state (D044): three slots over SaveGame.INITIALS_CHARS, a cursor and a focus
## flag. Taps cycle a slot (top half up, bottom half down) and focus the editor; while it is
## focused, keys type into it. ModePanel draws it and Main saves each change to the board entry.

## `rank`: the board entry being named (0-based).
var rank: int = -1
var cursor: int = 0
## Keyboard focus: set by a tap on a slot or an arrow key, cleared by Enter.
var focused: bool = false
## Bumped on every change (the view punches the slot that changed).
var revision: int = 0
## Seconds since the last change, for the punch (the view advances it).
var since_change: float = 99.0
var _letters: PackedInt32Array = PackedInt32Array()


func _init(entry_rank: int = -1, start: String = SaveGame.DEFAULT_INITIALS) -> void:
	rank = entry_rank
	var clean := SaveGame.clean_initials(start)
	_letters.resize(SaveGame.INITIALS_LEN)
	for i: int in SaveGame.INITIALS_LEN:
		_letters[i] = SaveGame.INITIALS_CHARS.find(clean[i])


func text() -> String:
	var out := ""
	for i: int in _letters.size():
		out += SaveGame.INITIALS_CHARS[_letters[i]]
	return out


func letter(slot: int) -> String:
	return SaveGame.INITIALS_CHARS[_letters[clampi(slot, 0, _letters.size() - 1)]]


## Steps `slot` by `dir` through A–Z then 0–9, wrapping; moves the cursor there.
func cycle(slot: int, dir: int) -> void:
	if slot < 0 or slot >= _letters.size():
		return
	var n := SaveGame.INITIALS_CHARS.length()
	_letters[slot] = posmod(_letters[slot] + dir, n)
	cursor = slot
	_changed()


## Moves the cursor by `dir`, clamped to the three slots.
func move(dir: int) -> void:
	cursor = clampi(cursor + dir, 0, _letters.size() - 1)
	focused = true


## Types one character into the cursor slot and advances. False if it isn't a valid character.
func type_char(ch: String) -> bool:
	var i := SaveGame.INITIALS_CHARS.find(ch.to_upper())
	if ch.length() != 1 or i < 0:
		return false
	_letters[cursor] = i
	cursor = mini(cursor + 1, _letters.size() - 1)
	focused = true
	_changed()
	return true


## Backspace: back one slot.
func back() -> void:
	cursor = maxi(cursor - 1, 0)
	focused = true


func _changed() -> void:
	revision += 1
	since_change = 0.0
