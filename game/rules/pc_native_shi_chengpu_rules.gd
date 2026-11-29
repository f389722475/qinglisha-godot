extends RefCounted
## PC 4.6.1.0: DuZuo 1613 / BiHan 1614.
## Award an existing fire Sha, and resume the same damage frame after payment.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_shi_chengpu"
const ASK := "pc_native_shi_chengpu_choice"
const DU := "shi_duzuo"
const BI := "shi_bihan"


static func note_gain(sim, seat: int, source_skill := "") -> void:
	if source_skill == DU or sim._hero_turn.get("turn", -1) != sim._turn or not sim._present(seat) or not sim._has_skill(seat, DU):
		return
	var pending: Array = sim._v5_state.get("b8_du_gain", [])
	if not pending.has(seat):
		pending.append(seat)
	sim._v5_state.b8_du_gain = pending


static func _pool(sim) -> Array[int]:
	var pool: Array[int] = []
	for zone: Array in [sim._deck, sim._discard]:
		for id: int in zone:
			if sim._cards[id].type == "sha" and sim._cards[id].get("nature") == "fire":
				pool.append(id)
	return pool


static func flush(sim) -> bool:
	var waiting: Array = sim._v5_state.get("b8_du_gain", [])
	while not waiting.is_empty():
		var actor := int(waiting.pop_front())
		if sim._present(actor) and sim._has_skill(actor, DU) and not _pool(sim).is_empty():
			sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": DU, "step": "du_peer"})
			return true
	return false


static func _discard_cost(sim, seat: int) -> int:
	var payer: Dictionary = sim._players[seat]
	return maxi(0, payer.hand.size() - maxi(0, int(payer.hp)))


static func _payers(sim, owner: int, target: int) -> Array[int]:
	var seats: Array[int] = [owner]
	if owner != target and sim._present(target):
		seats.append(target)
	if not sim._native_109_skill_cast_rules():
		return seats
	# BiHan.lua:216–228 disables either choice when handCardsCnt <= getCurrHp.
	return seats.filter(func(seat: int) -> bool: return _discard_cost(sim, seat) > 0)


static func reduce(sim, damage: Dictionary) -> bool:
	if damage.effect != "sha" or int(damage.b8_bi_amount) <= 0:
		return false
	if not damage.has("b8_bi_wait"):
		damage.b8_bi_wait = Ledger.seats(sim, sim._active).filter(func(seat: int) -> bool: return sim._has_skill(seat, BI))
	var waiting: Array = damage.b8_bi_wait
	var target := int(damage.target)
	while not waiting.is_empty():
		var owner := int(waiting.pop_front())
		if sim._present(owner) and sim._has_skill(owner, BI) and not _payers(sim, owner, target).is_empty():
			sim._new_frame(FRAME, {"source": owner, "target": target, "effect": BI, "step": "bi_peer",
				"damage": damage, "paid": []})
			return true
	return false


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"du_peer":
			for peer: int in Ledger.seats(sim, actor):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"bi_peer":
			for seat: int in _payers(sim, actor, int(f.target)):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, seat))
		"bi_pay":
			actor = int(f.payer)
			for id: int in sim._players[actor].hand:
				if not f.paid.has(id):
					opts.append(Ledger.op(sim, f, "select", id, actor))
	Ledger.ask(sim, f, actor, opts, f.step != "bi_pay", ASK)
	if not sim._choice.is_empty() and f.effect == BI:
		sim._choice.amount = int(f.damage.b8_bi_amount) if f.step == "bi_peer" else int(f.count)
		if f.step == "bi_pay":
			sim._choice.selected_cards = f.paid.duplicate()


static func _commit(sim, f: Dictionary) -> void:
	sim._frames.pop_back()
	for id: int in f.paid:
		sim._discard_held(int(f.payer), id, BI)
	f.damage.b8_bi_amount -= 1
	sim._emit("damage_modified", {"actor": int(f.source), "target": int(f.target), "skill": BI, "amount": -1})


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"du_peer":
			sim._frames.pop_back()
			var pool := _pool(sim)
			if pool.is_empty():
				return
			var id := pool[sim._rng.pick(pool.size())]
			if sim._deck.has(id):
				sim._deck.erase(id)
			else:
				sim._discard.erase(id)
			Ledger.skill(sim, actor, DU)
			sim._gain_hand(int(op.target), id, DU)
			sim._emit("skill_gain", {"actor": int(op.target), "amount": 1, "skill": DU})
		"bi_peer":
			Ledger.skill(sim, actor, BI)
			f.payer = int(op.target)
			f.count = _discard_cost(sim, int(f.payer))
			if int(f.count) == 0:
				_commit(sim, f)
			else:
				f.step = "bi_pay"
		"bi_pay":
			f.paid.append(int(op.card))
			if f.paid.size() == int(f.count):
				_commit(sim, f)
