extends RefCounted
## Single-general offline branch of modern mode/single.js (chooseCharacterDianjiang, start, dieAfter).
## Turn/card resolution is provided by the native shared rules catalog, not by the mode.

const ID := "single.dianjiang"
const RULESET := "single-dianjiang-native-0.1"
const ROLES := ["zhu", "fan"]
const SEATS := 2
const INITIAL_HAND := 4

static func setup(local: String, opponent: String, goes_first: bool) -> Dictionary:
	if local == opponent:
		return {}
	return {"heroes": [local, opponent], "roles": ROLES.duplicate() if goes_first else ["fan", "zhu"]}


static func role_label(role: String) -> String:
	return {"zhu": "先手", "fan": "后手", "duel30_first": "先手", "duel30_second": "后手"}.get(role, "")


static func winner(players: Array[Dictionary]) -> String:
	for player in players:
		if player.alive:
			return "lord" if player.role == "zhu" else "fan"
	return "draw"
