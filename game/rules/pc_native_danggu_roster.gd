extends RefCounted
## Native 手杀 4.6.1.0: 1159 党锢, roster / offer / reply. No board mutations here.
## gs_specialSpell_spellConfigData.lua (types 1..5), UIJieDangDlg.lua 66..122 / 194..204 / 243..254.
## The retail client consumes offers; only offline_* uses the supplementary local pairing policy.

const OWNER := 730
const DEAD_OWNER := 752
const SPELL := 1159
const DRAW_ON_RETURN := 1
const IDS := [731, 732, 733, 734, 735, 736, 737, 738, 739, 740]
const NAMES := ["张让", "赵忠", "孙璋", "毕岚", "夏恽", "韩悝", "栗嵩", "段珪", "郭胜", "高望"]
const SKILLS := [1161, 1162, 1163, 1164, 1165, 1166, 1167, 1168, 1169, 1187]
const DEAD := [741, 742, 743, 744, 745, 746, 747, 748, 749, 750]
const MAX_DEPUTIES := 5
const OFFLINE_FIXED_MUTEX := {734: 736, 736: 734, 738: 739, 739: 738}


static func fresh() -> Array:
	return IDS.duplicate()


static func portrait(id: int, resting: bool) -> int:
	if id == OWNER:
		return DEAD_OWNER if resting else OWNER
	var i := IDS.find(id)
	return (-1 if i < 0 else int(DEAD[i]) if resting else id)


static func skill_id(id: int) -> int:
	var i := IDS.find(id)
	return -1 if i < 0 else int(SKILLS[i])


static func valid_pile(pile: Array) -> bool:
	if pile.size() % 2 != 0 or pile.size() > IDS.size():
		return false
	var seen := {}
	for id: Variant in pile:
		if typeof(id) != TYPE_INT or not id in IDS or seen.has(id):
			return false
		seen[id] = true
	return true


## Native dialog cuts 'datas' into the full candidate list and a suffix of vetoed IDs.
## A vetoed candidate normally appears TWICE, once in the prefix and once in the suffix.
## Do not treat the suffix as additional deputies, nor remove an unused candidate from the pile.
static func read_dialog(pile: Array, rep: Dictionary) -> Dictionary:
	if not valid_pile(pile) or pile.size() < 2:
		return {}
	var main: Variant = rep.get("param")
	var n: Variant = rep.get("param2")
	var data: Variant = rep.get("datas")
	if typeof(main) != TYPE_INT or not main in pile or typeof(n) != TYPE_INT or typeof(data) != TYPE_ARRAY:
		return {}
	if n < 1 or n > MAX_DEPUTIES or n >= pile.size() or data.size() < n or data.size() > 2 * n:
		return {}
	var shown: Array = data.slice(0, n)
	var veto: Array = data.slice(n)
	var seen := {}
	for id: Variant in shown:
		if typeof(id) != TYPE_INT or not id in pile or id == main or seen.has(id):
			return {}
		seen[id] = true
	var barred := {}
	for id: Variant in veto:
		if typeof(id) != TYPE_INT or not seen.has(id) or barred.has(id):
			return {}
		barred[id] = true
	if seen.size() == barred.size():
		return {}
	return {"main": main, "shown": shown, "veto": veto}


## Adapt the native configuration callback {mainChar, subChars=[{id,Mutex},...]} to dialog fields.
static func config_fields(result: Dictionary) -> Dictionary:
	var subs: Variant = result.get("subChars")
	if typeof(subs) != TYPE_ARRAY or not result.has("mainChar"):
		return {}
	var ids: Array = []
	var barred: Array = []
	for sub: Variant in subs.slice(0, MAX_DEPUTIES):
		if typeof(sub) != TYPE_DICTIONARY or typeof(sub.get("id")) != TYPE_INT or typeof(sub.get("Mutex")) != TYPE_INT or not sub.Mutex in [0, 1]:
			return {}
		ids.append(sub.id)
		if sub.Mutex == 1:
			barred.append(sub.id)
	return {"param": result.mainChar, "param2": ids.size(), "datas": ids + barred}


## Re-validate against the authoritative current pile, not a UI-side preview.
## Commits only the two revealed attendants; change of skills, trigger timing and drawing are board work.
static func select_pair(pile: Array, rep: Dictionary, deputy: int) -> Dictionary:
	var offer := read_dialog(pile, rep)
	if offer.is_empty() or not deputy in offer.shown or deputy in offer.veto:
		return {}
	var main: int = offer.main
	var remaining := pile.duplicate()
	remaining.erase(main)
	remaining.erase(deputy)
	return {"pair": [main, deputy], "skill_ids": [skill_id(main), skill_id(deputy)], "remaining": remaining}


## The shipped app returns without generating type-2 results. For offline games we follow
## mobile/skill.js mbdanggu: per-match directed exclusions, at most one visible veto per offer,
## mandatory incompatible pair takes priority; last two pair without a veto.
## The caller must persist this table once per match and use the game RNG, never UI entropy.
static func offline_conflicts(rng) -> Dictionary:
	var out := {}
	for id: int in IDS:
		var pool: Array = IDS.duplicate()
		pool.erase(id)
		var size: int = rng.pick(pool.size() + 1)
		rng.shuffle(pool)
		out[id] = pool.slice(0, size)
	return out


static func offline_fields(pile: Array, rng, conflicts: Dictionary) -> Dictionary:
	if not valid_pile(pile) or pile.size() < 2:
		return {}
	var roll := pile.duplicate()
	rng.shuffle(roll)
	var main: int = roll.pop_back()
	var deputies := roll.slice(0, mini(4, roll.size()))
	var veto := -1
	if deputies.size() > 1:
		var fixed: int = int(OFFLINE_FIXED_MUTEX.get(main, -1))
		if fixed in deputies:
			veto = fixed
		else:
			var candidates: Array = []
			for id: int in deputies:
				if id in conflicts.get(main, []):
					candidates.append(id)
			if not candidates.is_empty():
				veto = int(candidates[rng.pick(candidates.size())])
	var subs: Array = []
	for id: int in deputies:
		subs.append({"id": id, "Mutex": int(id == veto)})
	return config_fields({"mainChar": main, "subChars": subs})
