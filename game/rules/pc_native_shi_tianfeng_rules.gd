extends RefCounted
## Native PC 4.6.1.0: GangGeng 1410 / SiJian 1411, including the
## zero-cost first Beishui and additive taxes on the next actual use.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_shi_tianfeng"
const ASK := "pc_native_shi_tianfeng_choice"
const PLAY := "pc_native_ganggeng"
const GENG := "shi_ganggeng"
const SI := "shi_sijian"


static func _begin(sim, seat: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": seat, "effect": key, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, GENG) and not sim._hero_turn.used.has(GENG)
			and sim._players[actor].hand.size() >= 2 and not Ledger.seats(sim, actor, false).is_empty()):
		options.append(sim._opt(PLAY, -1, -1, GENG, GENG))


static func start_play(sim, actor: int) -> void:
	_begin(sim, actor, GENG, "geng_cards", {"selected": []})


static func _queue(sim, row: Dictionary) -> void:
	if not sim._v5_state.has("b6_tian_queue"):
		sim._v5_state.b6_tian_queue = []
	sim._v5_state.b6_tian_queue.append(row)


static func hand_empty(sim, actor: int) -> void:
	if sim._present(actor) and sim._has_skill(actor, SI):
		_queue(sim, {"actor": actor, "type": "si_options", "dying": _any_dying(sim)})


static func _any_dying(sim) -> bool:
	return sim._players.any(func(p: Dictionary) -> bool: return p.alive and int(p.hp) <= 0)


static func _used(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	return int(p.get("b6_si_used", 0)) if p.get("b6_si_turn", -1) == sim._turn else 0


static func _offer(sim, actor: int, dying: bool) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, SI) or _used(sim, actor) >= 2:
		return false
	_begin(sim, actor, SI, "si_options", {"dying": dying})
	return true


static func dying(sim, rescue: Dictionary) -> bool:
	if rescue.get("b6_si_seen", false):
		return false
	rescue.b6_si_seen = true
	return _offer(sim, int(rescue.target), true)


static func observe_use(sim, event: Dictionary, kind: String) -> void:
	if kind == "respond" and event.get("card") not in ["shan", "tao", "wuxie", "jiu"]:
		return
	var actor := int(event.get("actor", -1))
	if actor < 0:
		return
	var p: Dictionary = sim._players[actor]
	var amount := int(p.get("b6_si_tax", 0))
	if amount <= 0:
		return
	p.erase("b6_si_tax")
	if kind == "use" and not sim._frames.is_empty():
		var f: Dictionary = sim._frames.back()
		if f.kind == "card" and int(f.source) == actor and f.effect == event.get("card"):
			f.b6_si_tax = amount
			return
	_queue(sim, {"actor": actor, "type": "si_pay", "amount": amount})


static func after_card(sim, f: Dictionary) -> void:
	if f.has("b6_si_tax"):
		_queue(sim, {"actor": int(f.source), "type": "si_pay", "amount": int(f.b6_si_tax)})


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b6_tian_queue", [])
	while not queue.is_empty():
		var row: Dictionary = queue.pop_front()
		var actor := int(row.actor)
		if row.type == "si_options":
			if _offer(sim, actor, bool(row.dying)):
				return true
		elif sim._present(actor) and not Ledger.he(sim, actor).is_empty():
			_begin(sim, actor, SI, "si_pay", {"remaining": int(row.amount)})
			return true
	return false


static func turn_end(sim) -> bool:
	if not sim._hero_turn.has("b6_geng_recipient"):
		return false
	var peer := int(sim._hero_turn.b6_geng_recipient)
	sim._hero_turn.erase("b6_geng_recipient")
	var actor: int = sim._active
	if not sim._present(actor) or not sim._present(peer):
		return false
	if Ledger.seats(sim, actor).all(func(seat: int) -> bool: return sim._players[peer].hand.size() >= sim._players[seat].hand.size()):
		sim._draw(actor, 1)
		return true
	if sim._zone_choices(peer, true, actor).is_empty():
		return false
	_begin(sim, actor, GENG, "geng_strip", {"target": peer})
	return true


static func _zone_options(sim, f: Dictionary, actor: int) -> Array[Dictionary]:
	var options: Array[Dictionary] = sim._zone_choices(int(f.target), true, actor)
	for op: Dictionary in options:
		op.skill = f.effect
		op.id += ":" + String(f.effect)
	return options


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var options: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"geng_cards":
			for id: int in sim._players[actor].hand:
				if not f.selected.has(id):
					options.append(Ledger.op(sim, f, "select", id))
			if f.selected.size() >= 2:
				options.append(Ledger.op(sim, f, "commit"))
		"geng_peer", "si_target":
			for peer: int in Ledger.seats(sim, actor, false):
				options.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"geng_strip":
			optional = false
			options = _zone_options(sim, f, actor)
		"si_options":
			var peers := Ledger.seats(sim, actor, false)
			if not peers.is_empty():
				options.append(Ledger.op(sim, f, "tax"))
			if sim._present(sim._active):
				options.append(Ledger.op(sim, f, "draw", -1, sim._active))
				if not f.dying and not _any_dying(sim) and not peers.is_empty():
					var op := Ledger.op(sim, f, "beishui")
					op.amount = int(sim._players[actor].get("b6_si_beishui", 0))
					options.append(op)
		"si_pay":
			optional = false
			for id: int in Ledger.he(sim, actor):
				options.append(Ledger.op(sim, f, "discard", id, actor))
	Ledger.ask(sim, f, actor, options, optional, ASK)
	if sim._choice.has("stage") and f.step == "geng_cards":
		sim._choice.selected_cards = f.selected.duplicate()
	if sim._choice.has("stage") and f.step == "si_pay":
		sim._choice.amount = f.remaining


static func _commit_si(sim, actor: int, peer: int, draw_cards: bool, double: bool) -> void:
	var p: Dictionary = sim._players[actor]
	p.b6_si_used = _used(sim, actor) + 1
	p.b6_si_turn = sim._turn
	Ledger.skill(sim, actor, SI)
	if peer >= 0:
		var target: Dictionary = sim._players[peer]
		target.b6_si_tax = int(target.get("b6_si_tax", 0)) + 1
		sim._emit("skill_mark", {"actor": actor, "target": peer, "skill": SI, "amount": target.b6_si_tax})
	if draw_cards and sim._present(sim._active):
		sim._draw(sim._active, 2)
	if double and sim._present(actor):
		var cost := int(p.get("b6_si_beishui", 0))
		p.b6_si_beishui = cost + 1
		if cost > 0:
			CV.lose_hp(sim, actor, cost, SI)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"geng_cards":
			if op.action == "commit":
				f.step = "geng_peer"
			else:
				f.selected.append(int(op.card))
		"geng_peer":
			sim._frames.pop_back()
			var peer := int(op.target)
			sim._hero_turn.used[GENG] = true
			sim._hero_turn.b6_geng_recipient = peer
			Ledger.skill(sim, actor, GENG)
			for id: int in f.selected:
				sim._take(actor, id, false)
			sim._gain_hand_many(peer, f.selected)
			sim._emit("skill_give", {"actor": actor, "target": peer, "skill": GENG, "amount": f.selected.size()})
		"geng_strip":
			sim._frames.pop_back()
			sim._remove_zone_card(int(f.target), op, GENG, actor)
		"si_options":
			if op.action == "draw":
				sim._frames.pop_back()
				_commit_si(sim, actor, -1, true, false)
			else:
				f.double = op.action == "beishui"
				f.step = "si_target"
		"si_target":
			sim._frames.pop_back()
			_commit_si(sim, actor, int(op.target), bool(f.double), bool(f.double))
		"si_pay":
			f.remaining -= 1
			if f.remaining <= 0 or Ledger.he(sim, actor).size() <= 1:
				sim._frames.pop_back()
			sim._discard_held(actor, int(op.card), SI)
