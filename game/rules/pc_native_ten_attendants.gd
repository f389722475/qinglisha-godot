extends RefCounted
## 730. Life cycle only. A resting seat is ineligible for ALL normal target windows,
## but still participates in victory arithmetic and its next *regular* seat rotation.
const R := preload("res://rules/pc_native_danggu_roster.gd")
const DANG := "scs_danggu"
const MO := "scs_mowang"
const KEYS := ["scs_taoluan", "scs_chiyan", "scs_zimou", "scs_picai", "scs_yaozhuo", "scs_xiaolu", "scs_kuiji", "scs_chihe", "scs_niqu", "scs_miaoyu"]
const FRAME := "b89_danggu"
const ASK := "pc_native_danggu_choice"


static func _open_pair(sim, actor: int, revived: bool) -> void:
	var p: Dictionary = sim._players[actor]
	if not sim._v5_state.has("b89_conflict"):
		sim._v5_state.b89_conflict = R.offline_conflicts(sim._rng)
	var raw := R.offline_fields(p.b89_pile, sim._rng, sim._v5_state.b89_conflict)
	sim._new_frame(FRAME, {"source": actor, "target": actor, "effect": DANG, "rep": raw, "revived": revived})


static func setup(sim) -> bool:
	for p: Dictionary in sim._players:
		var actor := int(p.id)
		if p.alive and sim._has_skill(actor, DANG) and not p.has("b89_pile"):
			p.b89_pile = R.fresh()
			_open_pair(sim, actor, false)
			return true
	return false


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var p: Dictionary = sim._players[actor]
	var offer := R.read_dialog(p.b89_pile, f.rep)
	assert(not offer.is_empty())
	var choices: Array[Dictionary] = []
	for id: int in offer.shown:
		if id not in offer.veto:
			var op: Dictionary = sim._opt("danggu_pair", -1, -1, str(id), DANG)
			op.label = R.NAMES[R.IDS.find(id)]
			choices.append(op)
	if offer.shown.size() == 1:
		choose(sim, actor, choices[0], f)
		return
	sim._open(ASK, actor, choices, f)
	sim._choice.stage = "pair"
	sim._choice.hint = "党锢 · 为%s选择一名常侍" % R.NAMES[R.IDS.find(offer.main)]
	sim._choice.main_attendant = offer.main
	sim._choice.attendant_candidates = offer.shown.duplicate()
	sim._choice.mutex_attendants = offer.veto.duplicate()
	if not offer.veto.is_empty():
		var rejected := PackedStringArray()
		for id: int in offer.veto:
			rejected.append(R.NAMES[R.IDS.find(id)])
		sim._choice.hint += "（互斥：" + "、".join(rejected) + "）"


static func choose(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	var change := R.select_pair(p.b89_pile, f.rep, int(op.effective))
	if change.is_empty():
		return
	p.b89_pile = change.remaining
	p.b89_pair = change.pair
	p.b89_keys = []
	for id: int in change.pair:
		p.b89_keys.append(KEYS[R.IDS.find(id)])
	sim._frames.pop_back()
	sim._emit("skill", {"actor": actor, "skill": DANG, "pair": change.pair.duplicate(), "remaining_count": change.remaining.size()})
	for key: String in p.b89_keys:
		sim._emit("gain_skill", {"actor": actor, "skill": key, "grantor": DANG})
	if f.revived:
		sim._draw(actor, R.DRAW_ON_RETURN)


static func _release(sim, seat: int) -> void:
	var p: Dictionary = sim._players[seat]
	var old: Array = p.get("b89_keys", [])
	if old.is_empty():
		return
	p.b89_keys = []
	for key: String in old:
		sim._emit("lose_skill", {"actor": seat, "skill": key, "grantor": DANG})


static func waiting(p: Dictionary) -> bool:
	return bool(p.get("b89_rest", false))


static func turn_next(sim, origin: int) -> int:
	for off in range(1, sim._seat_count + 1):
		var peer: int = sim._seat_offset(origin, off)
		if sim._present(peer) or waiting(sim._players[peer]):
			return peer
	return -1


static func enter_rest(sim, target: int, reason: String) -> bool:
	var p: Dictionary = sim._players[target]
	if not p.alive or reason == "possession" or not sim._has_skill(target, MO):
		return false
	if int(p.max_hp) <= 0 or not sim._has_skill(target, DANG) or p.get("b89_pile", []).is_empty():
		# Final death uses the ordinary reveal/rewards/winner pipeline.
		_release(sim, target)
		p.erase("b89_pair")
		return false
	p.b89_rest = true
	p.b89_left_turn = sim._turn
	p.alive = false
	p.hp = 0
	p.linked = false
	p.wine_ready = false
	if p.has("hero_face_down"):
		p.hero_face_down = false
	_release(sim, target)
	sim._emit("attendant_rest", {"actor": target, "skill": MO, "pair": p.get("b89_pair", []).duplicate()})
	# Only the disposal shared with a real departure; do not reveal identity, award kills,
	# activate a real kill reward or end the match. Do not discard the remaining attendant IDs.
	sim._clear_departed_cards(target, reason)
	return true


static func return_if_due(sim, seat: int) -> bool:
	var p: Dictionary = sim._players[seat]
	if not waiting(p) or int(p.get("b89_left_turn", sim._turn)) >= sim._turn:
		return false
	p.erase("b89_rest")
	p.erase("b89_pair")
	p.alive = true
	p.hp = p.max_hp
	sim._emit("attendant_return", {"actor": seat, "skill": MO, "hp": int(p.hp)})
	if sim._has_skill(seat, DANG) and not p.get("b89_pile", []).is_empty():
		_open_pair(sim, seat, true)
	return true


static func turn_end(sim, seat: int) -> bool:
	if not sim._present(seat) or not sim._has_skill(seat, MO) or sim._hero_turn.get("b89_mo_done", false):
		return false
	sim._hero_turn.b89_mo_done = true
	sim._emit("skill", {"actor": seat, "skill": MO})
	sim._kill(-1, seat, MO)
	return true


static func project(sim, seat: int, out: Dictionary) -> void:
	var p: Dictionary = sim._players[seat]
	if not p.has("b89_pile"):
		return
	var rest := waiting(p)
	out.attendant_resting = rest
	out.attendant_remaining = p.b89_pile.duplicate()
	out.attendant_pair = p.get("b89_pair", []).duplicate()
	out.attendant_faces = out.attendant_pair.map(func(id: int) -> int: return R.portrait(id, rest))
	out.attendant_names = out.attendant_pair.map(func(id: int) -> String: return R.NAMES[R.IDS.find(id)])
	if not p.alive and not rest:
		out.attendant_faces = [R.DEAD_OWNER]
	for key: String in p.get("b89_keys", []):
		var keys: Array = out.get("gained_skills", [])
		if key not in keys:
			keys.append(key)
		out.gained_skills = keys
