extends RefCounted
## PC 4.6.1.0: 闪袭 1649 / 绮胄 1650. “应机” follows a real card ID;
## the glossary moves every marked hand card to discard at turn end.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_shi_heqi"
const ASK := "pc_native_shi_heqi_choice"
const SHAN := "shi_shanxi"
const QI := "shi_qizhou"


static func marked(sim, id: int) -> bool:
	return sim._v5_state.get("b9_yingji", {}).has(id)


static func clear_mark(sim, id: int) -> void:
	var marks: Dictionary = sim._v5_state.get("b9_yingji", {})
	marks.erase(id)


static func _mark(sim, id: int) -> void:
	var marks: Dictionary = sim._v5_state.get("b9_yingji", {})
	marks[id] = true
	sim._v5_state.b9_yingji = marks


static func _draw_marked(sim, actor: int) -> void:
	var ids: Array[int] = []
	sim._draw(actor, 2, ids)
	for id: int in ids:
		_mark(sim, id)
	if not ids.is_empty():
		sim._emit("skill_mark", {"actor": actor, "target": actor, "skill": QI, "amount": ids.size()})


static func draw_phase(sim, actor: int) -> void:
	if sim._has_skill(actor, QI) and not sim._hero_turn.asked.has("b9_qi_draw") and sim._present(actor):
		sim._hero_turn.asked.b9_qi_draw = true
		Ledger.skill(sim, actor, QI)
		_draw_marked(sim, actor)


static func note_field(sim, target: int) -> void:
	if sim._hero_turn.get("turn", -1) != sim._turn or not sim._present(target) or not sim._has_skill(target, QI):
		return
	var queue: Array = sim._v5_state.get("b9_qi_field", [])
	queue.append(target)
	sim._v5_state.b9_qi_field = queue


static func _targets(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor).filter(func(seat: int) -> bool:
		return sim._players[seat].hand.any(func(id: int) -> bool: return not marked(sim, id)))


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b9_qi_field", [])
	while not queue.is_empty():
		var actor := int(queue.pop_front())
		if sim._present(actor) and sim._has_skill(actor, QI) and not _targets(sim, actor).is_empty():
			sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": QI, "step": "qi_peer"})
			return true
	return false


static func _taken(sim, actor: int, target: int, id: int) -> void:
	Ledger.skill(sim, actor, QI)
	var p: Dictionary = sim._players[actor]
	var pending := bool(p.get("b9_qi_reward", false))
	p.b9_qi_reward = sim._cards[id].type == "sha"
	_mark(sim, id)
	sim._emit("skill_mark", {"actor": actor, "target": target, "skill": QI, "amount": 1})
	if pending:
		_draw_marked(sim, actor)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var options: Array[Dictionary] = []
	match String(f.step):
		"qi_peer":
			for seat: int in _targets(sim, actor):
				options.append(Ledger.op(sim, f, "choose_peer", -1, seat))
		"qi_card":
			if int(f.target) == actor:
				for id: int in sim._players[actor].hand:
					if not marked(sim, id):
						options.append(Ledger.op(sim, f, "select", id, actor))
			else:
				for i: int in f.slots.size():
					var op := Ledger.op(sim, f, "mark_back", -1, int(f.target))
					op.slot = i
					op.id += ":%d" % i
					options.append(op)
	Ledger.ask(sim, f, actor, options, true, ASK)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		if f.step == "qi_card":
			f.target = -1
			f.erase("slots")
			f.step = "qi_peer"
		else:
			sim._frames.pop_back()
		return
	if f.step == "qi_peer":
		f.target = int(op.target)
		if int(f.target) != actor:
			f.slots = sim._players[int(f.target)].hand.filter(func(id: int) -> bool: return not marked(sim, id))
			sim._rng.shuffle(f.slots)
		f.step = "qi_card"
		return
	sim._frames.pop_back()
	var id := int(op.card) if int(f.target) == actor else int(f.slots[int(op.slot)])
	_taken(sim, actor, int(f.target), id)


static func _phase_targets(sim, actor: int) -> Array:
	var p: Dictionary = sim._players[actor]
	return p.get("b9_shan_targets", []) if p.get("b9_shan_phase", -1) == sim._v5_state.get("b9_phase", 0) else []


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, SHAN):
		return
	var targets := _phase_targets(sim, actor)
	for id: int in sim._native_shared_cards(actor, sim._hand_materials(actor)):
		if not marked(sim, id) or not sim._native_material_allowed(actor, id):
			continue
		for peer: int in Ledger.seats(sim, actor, false):
			if not targets.has(peer):
				options.append(sim._opt("use", id, peer, "juedou", SHAN))


static func note_duel(sim, actor: int, peer: int) -> void:
	var p: Dictionary = sim._players[actor]
	var targets := _phase_targets(sim, actor)
	targets.append(peer)
	p.b9_shan_targets = targets
	p.b9_shan_phase = sim._v5_state.get("b9_phase", 0)


static func end_turn(sim) -> bool:
	var marks: Dictionary = sim._v5_state.get("b9_yingji", {})
	if marks.is_empty() or sim._hero_turn.get("b9_yingji_cleanup", false):
		return false
	sim._hero_turn.b9_yingji_cleanup = true
	var moved := false
	for actor: int in Ledger.seats(sim, sim._active):
		for id: int in sim._players[actor].hand.duplicate():
			if not marks.has(id):
				continue
			# The native glossary says "置入弃牌堆", not "弃置".
			sim._take(actor, id, true)
			sim._to_discard(id)
			sim._emit("card_moved", {"actor": actor, "to": "discard", "skill": QI, "shown": sim._public_card(id)})
			moved = true
	marks.clear()
	return moved
