extends RefCounted
## Offline ModeViewsSingle Model 15 / 16. Standard identity, not the online
## teamed or seasonal variations of these rooms.

const Prints := preload("res://content/pc_military_prints.gd")
const EIGHT := "pc_military_eight"
const FIVE := "pc_military_five"
# Model 15 / Section 4 supports LuckCard (item 100301). Offline rooms
# provide one free replacement; there is no inventory or server allowance.
const LOCAL_OPENING_REDRAW := "once"
const MODES := {
	EIGHT: {
		"label": "8人军争", "source_mode": 15, "source_section": 4,
		"roles": ["zhu", "zhong", "zhong", "fan", "fan", "fan", "fan", "nei"],
		"ruleset": "original-pc-military-eight-v1", "replay": "last-original-pc-military-eight-v1.json",
	},
	FIVE: {
		"label": "5人军争", "source_mode": 16, "source_section": 3,
		"roles": ["zhu", "zhong", "fan", "fan", "nei"],
		"ruleset": "original-pc-military-five-v1", "replay": "last-original-pc-military-five-v1.json",
	},
}


static func roles(mode: String) -> Array:
	return MODES[mode].roles.duplicate()


static func seat_count(mode: String) -> int:
	return MODES[mode].roles.size()


static func has_face(card: String, nature: String) -> bool:
	return Prints.ROWS.any(func(row: Array) -> bool:
		return row[2] == card and (row[3] if row.size() == 4 else "") == nature)
