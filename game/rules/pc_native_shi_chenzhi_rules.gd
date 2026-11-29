extends RefCounted
## Native PC 4.6.1.0: QuanChong 1456 / RenXing 1457.
## Extra turns use the native turn scheduler and preserve the original
## successor, while skill counts are tied to genuine round/turn IDs.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_shi_chenzhi"
const ASK := "pc_native_shi_chenzhi_choice"
const QUAN := "shi_quanchong"
const REN := "shi_renxing"


static func at_end(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if (not sim._present(actor) or not sim._has_skill(actor, QUAN) or p.get("b7_quan_round", -1) == sim._round
			or sim._hero_turn.get("turned_skip", false)):
		return false
	p.b7_quan_round = sim._round
	Ledger.skill(sim, actor, QUAN)
	for id: int in Ledger.he(sim, actor):
		sim._discard_held(actor, id, QUAN)
	var seats: Array = sim._v5_state.get("b7_quan_extra", [])
	seats.append(actor)
	sim._v5_state.b7_quan_extra = seats
	return true


static func take_extra(sim, origin: int) -> Dictionary:
	var first := int(sim._hero_turn.get("v4_extra_to", -1))
	if first >= 0 and sim._present(first):
		return {}
	var queue: Array = sim._v5_state.get("b7_quan_extra", [])
	while not queue.is_empty():
		var seat := int(queue.pop_front())
		if not sim._present(seat):
			continue
		if sim._hero_extra_origin < 0:
			sim._hero_extra_origin = origin
		sim._v5_state.b7_quan_entry = seat
		sim._emit("extra_turn_selected", {"actor": seat, "skill": QUAN})
		return {"next": seat, "extra": true}
	return {}


static func turn_begin(sim, actor: int) -> bool:
	if sim._v5_state.get("b7_quan_entry", -1) != actor:
		return false
	sim._v5_state.erase("b7_quan_entry")
	if not sim._present(actor):
		return false
	var hp := int(sim._players[actor].hp)
	if Ledger.seats(sim, actor, false).any(func(peer: int) -> bool: return int(sim._players[peer].hp) >= hp):
		CV.lose_hp(sim, actor, 1, QUAN)
		return true
	return false


static func observe_sha(sim, row: Dictionary) -> void:
	var actor := int(row.get("actor", -1))
	if actor >= 0 and row.get("card") == "sha":
		sim._players[actor].b7_sha_turn = sim._turn


static func _ren_count(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	return int(p.get("b7_ren_count", 0)) if p.get("b7_ren_round", -1) == sim._round else 0


static func note_discard(sim, reason: String) -> void:
	if sim._phase == "discard" or reason.begins_with("recast") or reason in ["death", "death_judge", "possession", "ox_lost"] \
			or sim._v5_state.get("b7_ren_seen", -1) == sim._turn:
		return
	sim._v5_state.b7_ren_seen = sim._turn
	sim._v5_state.b7_ren_queue = Ledger.seats(sim, sim._active).filter(func(seat: int) -> bool:
		return sim._has_skill(seat, REN) and _ren_count(sim, seat) < 2)


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b7_ren_queue", [])
	while not queue.is_empty():
		var actor := int(queue.pop_front())
		if not sim._present(actor) or not sim._has_skill(actor, REN) or _ren_count(sim, actor) >= 2:
			continue
		sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": REN, "step": "ren_choice"})
		return true
	return false


static func _opts(sim, f: Dictionary, actor: int, peer: int) -> Array[Dictionary]:
	if peer == actor:
		var out: Array[Dictionary] = []
		for id: int in Ledger.he(sim, peer):
			out.append(Ledger.op(sim, f, "discard", id, peer))
		return out
	var opts: Array[Dictionary] = sim._zone_choices(peer, false, actor)
	for op: Dictionary in opts:
		op.skill = REN
		op.id += ":" + REN
	return opts


static func _eligible(sim, f: Dictionary, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor).filter(func(peer: int) -> bool:
		return sim._players[peer].get("b7_sha_turn", -1) != sim._turn and not _opts(sim, f, actor, peer).is_empty())


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"ren_choice":
			if sim._present(sim._active):
				opts.append(Ledger.op(sim, f, "draw", -1, sim._active))
			if not _eligible(sim, f, actor).is_empty():
				opts.append(Ledger.op(sim, f, "strip"))
		"ren_peers":
			for peer: int in _eligible(sim, f, actor):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"ren_pay":
			opts = _opts(sim, f, actor, int(f.target))
	Ledger.ask(sim, f, actor, opts, true, ASK)


static func _commit(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	p.b7_ren_count = _ren_count(sim, actor) + 1
	p.b7_ren_round = sim._round
	Ledger.skill(sim, actor, REN)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		match String(f.step):
			"ren_pay":
				f.target = -1
				f.step = "ren_peers"
			"ren_peers":
				f.step = "ren_choice"
			_:
				sim._frames.pop_back()
		return
	match String(f.step):
		"ren_choice":
			if op.action == "draw":
				sim._frames.pop_back()
				_commit(sim, actor)
				sim._draw(actor, 1)
				sim._draw(sim._active, 1)
			else:
				f.step = "ren_peers"
		"ren_peers":
			f.target = int(op.target)
			f.step = "ren_pay"
		"ren_pay":
			sim._frames.pop_back()
			_commit(sim, actor)
			if int(f.target) == actor:
				sim._discard_held(actor, int(op.card), REN)
			else:
				sim._remove_zone_card(int(f.target), op, REN, actor)
