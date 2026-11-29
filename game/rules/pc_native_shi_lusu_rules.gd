extends RefCounted
## Native PC 4.6.1.0: ShiHaoShi 1447 and ShiDiMeng 1448. Lending
## changes access, not possession. Actual ownership stays in the lender's hand.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "pc_native_shi_lusu"
const ASK := "pc_native_shi_lusu_choice"
const PLAY := "pc_native_shi_dimeng"
const HAO := "shi_haoshi"
const DI := "shi_dimeng"


static func _lenders(sim, actor: int) -> Array[int]:
	var result: Array[int] = []
	for lender: int in sim._v5_state.get("b7_lenders", []):
		if lender != actor and sim._present(lender) and sim._players[lender].get("b7_hao_to", -1) == actor:
			result.append(lender)
	return result


static func origin(sim, actor: int, id: int) -> int:
	if id < 0 or sim._players[actor].hand.has(id):
		return actor
	for lender: int in _lenders(sim, actor):
		if sim._players[lender].hand.has(id):
			return lender
	return actor


static func append_usable(sim, actor: int, ids: Array[int]) -> Array[int]:
	for lender: int in _lenders(sim, actor):
		ids.append_array(sim._players[lender].hand)
	return ids


static func project(sim, actor: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for lender: int in _lenders(sim, actor):
		var ids: Array = sim._players[lender].hand
		result.append({"owner": lender, "cards": ids.map(sim._public_card)})
	return result


static func turn_begin(sim, actor: int) -> void:
	if not sim._players[actor].has("b7_hao_to"):
		return
	sim._players[actor].erase("b7_hao_to")
	sim._v5_state.get("b7_lenders", []).erase(actor)


static func lender_empty(sim, actor: int, lender: int) -> void:
	var p: Dictionary = sim._players[lender]
	if not p.hand.is_empty() or p.get("b7_hao_to", -1) != actor or int(p.get("b7_hao_refill", 0)) >= 2:
		return
	p.b7_hao_refill = int(p.get("b7_hao_refill", 0)) + 1
	var pending: Array = sim._v5_state.get("b7_hao_refills", [])
	pending.append(lender)
	sim._v5_state.b7_hao_refills = pending


static func flush(sim) -> void:
	var pending: Array = sim._v5_state.get("b7_hao_refills", [])
	while not pending.is_empty():
		var actor := int(pending.pop_front())
		if sim._present(actor) and sim._players[actor].hand.size() < 3:
			Ledger.skill(sim, actor, HAO)
			sim._draw(actor, 3 - sim._players[actor].hand.size())


static func _start(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func at_end(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, HAO) or sim._hero_turn.asked.has(HAO)
			or sim._hero_turn.get("turned_skip", false) or Ledger.seats(sim, actor, false).is_empty()):
		return false
	sim._hero_turn.asked[HAO] = true
	_start(sim, actor, HAO, "hao_peer")
	return true


static func _can_exchange(sim, a: int, b: int) -> bool:
	var x: int = sim._players[a].hand.size()
	var y: int = sim._players[b].hand.size()
	return a != b and x + y > 0 and absi(x - y) <= 3


static func _pairs(sim, actor: int) -> Array[Array]:
	var peers := Ledger.seats(sim, actor)
	var result: Array[Array] = []
	for i in peers.size():
		for j in range(i + 1, peers.size()):
			if _can_exchange(sim, peers[i], peers[j]):
				result.append([peers[i], peers[j]])
	return result


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, DI) and not Turn.play_once_used(sim, DI) and not _pairs(sim, actor).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, DI, DI))


static func start_play(sim, actor: int) -> void:
	_start(sim, actor, DI, "di_pair")


static func _exchange(sim, actor: int, a: int, b: int, f: Dictionary) -> void:
	Turn.mark_play_once(sim, DI)
	Ledger.skill(sim, actor, DI)
	var counts: Array = sim._native_swap_hands(a, b)
	sim._emit("skill_exchange", {"actor": actor, "target": a, "second": b, "counts": counts, "skill": DI})
	f.target = -1 if counts[0] == counts[1] else (a if counts[1] < counts[0] else b)
	f.count = maxi(0, int(sim._players[actor].max_hp) - int(sim._players[actor].hp))
	f.step = "di_choice"


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var options: Array[Dictionary] = []
	match String(f.step):
		"hao_peer":
			for peer: int in Ledger.seats(sim, actor, false):
				options.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"di_pair":
			for pair: Array in _pairs(sim, actor):
				var op := Ledger.op(sim, f, "pair", -1, int(pair[0]))
				op.targets = pair.duplicate()
				op.id += ":%d" % int(pair[1])
				options.append(op)
		"di_choice":
			options.append(Ledger.op(sim, f, "draw", -1, int(f.target)))
			options.append(Ledger.op(sim, f, "discard_pay", -1, actor))
		"di_pay":
			for id: int in Ledger.he(sim, actor):
				if not f.paid.has(id):
					options.append(Ledger.op(sim, f, "select", id, actor))
	Ledger.ask(sim, f, actor, options, f.step in ["hao_peer", "di_pair", "di_pay"], ASK)
	if not sim._choice.is_empty() and f.step in ["di_choice", "di_pay"]:
		sim._choice.amount = int(f.get("pay_count", f.count))
		if f.step == "di_pay":
			sim._choice.selected_cards = f.paid.duplicate()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		if f.step == "di_pay":
			f.erase("paid")
			f.erase("pay_count")
			f.step = "di_choice"
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"hao_peer":
			sim._frames.pop_back()
			var peer := int(op.target)
			sim._players[actor].b7_hao_to = peer
			sim._players[actor].b7_hao_refill = 0
			var lenders: Array = sim._v5_state.get("b7_lenders", [])
			if not lenders.has(actor):
				lenders.append(actor)
			sim._v5_state.b7_lenders = lenders
			Ledger.skill(sim, actor, HAO)
			sim._emit("skill_mark", {"actor": actor, "target": peer, "skill": HAO})
		"di_pair":
			_exchange(sim, actor, int(op.targets[0]), int(op.targets[1]), f)
		"di_choice":
			if op.action == "draw" or int(f.count) == 0 or Ledger.he(sim, actor).is_empty():
				sim._frames.pop_back()
				if op.action == "draw" and int(f.target) >= 0 and int(f.count) > 0:
					sim._draw(int(f.target), int(f.count))
			else:
				f.step = "di_pay"
				f.pay_count = mini(int(f.count), Ledger.he(sim, actor).size())
				f.paid = []
		"di_pay":
			f.paid.append(int(op.card))
			if f.paid.size() == int(f.pay_count):
				sim._frames.pop_back()
				for id: int in f.paid:
					sim._discard_held(actor, id, DI)
