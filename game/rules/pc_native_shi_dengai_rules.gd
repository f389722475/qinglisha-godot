extends RefCounted
## PC 4.6.1.0: ShiTunTian1542 / ShiZaoXian1543 / ShiJiXi1544.
## Charge is shared with the native pool; acquisition moves actual deck/discard cards.

const Charge := preload("res://rules/pc_native_charge_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Zhang := preload("res://rules/pc_native_shi_zhangyan_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
const FRAME := "pc_native_shi_dengai"
const ASK := "pc_native_shi_dengai_choice"
const PLAY := "pc_native_shi_tuntian"
const TUN := "shi_tuntian_1542"
const ZAO := "shi_zaoxian_1543"
const JI := "shi_jixi_1544"
const AWARDS := {3: "wuzhong", 5: "wuxie", 7: "wugu"}


static func note_loss(sim, actor: int, id: int) -> void:
	if (not sim._present(actor) or not sim._has_skill(actor, TUN) or not sim._players[actor].has("charge_cap")
			or int(sim._players[actor].charge) >= int(sim._players[actor].charge_cap) or sim._cards[id].type in Zhang.DAMAGE):
		return
	var pending: Dictionary = sim._v5_state.get("b8_tun_loss", {})
	pending[actor] = true
	sim._v5_state.b8_tun_loss = pending


static func flush_losses(sim) -> void:
	if not sim._v5_state.has("b8_tun_loss"):
		return
	var pending: Dictionary = sim._v5_state.b8_tun_loss
	sim._v5_state.erase("b8_tun_loss")
	for actor: int in Ledger.seats(sim, sim._active):
		if pending.has(actor) and sim._has_skill(actor, TUN) and int(sim._players[actor].charge) < int(sim._players[actor].charge_cap):
			Ledger.skill(sim, actor, TUN)
			Charge.change(sim, actor, 1, TUN)


static func turn_begin(sim, active: int) -> void:
	for actor: int in Ledger.seats(sim, active):
		var p: Dictionary = sim._players[actor]
		if not sim._has_skill(actor, TUN) or not p.has("charge_cap") or int(p.charge) != int(p.charge_cap):
			continue
		Ledger.skill(sim, actor, TUN)
		sim._draw(actor, 1)
		p.charge_cap += 1
		Charge.change(sim, actor, 0, TUN)


static func _start(sim, actor: int, skill: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": skill, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	if sim._has_skill(actor, TUN) and int(sim._players[actor].get("charge", 0)) > 0 and not Turn.play_once_used(sim, TUN):
		options.append(sim._opt(PLAY, -1, actor, TUN, TUN))


static func start_play(sim, actor: int) -> void:
	_start(sim, actor, TUN, "tun_amount")


static func _acquire(sim, seat: int, id: int, skill: String, show := false) -> void:
	if sim._deck.has(id):
		sim._deck.erase(id)
	else:
		sim._discard.erase(id)
	sim._gain_hand(seat, id)
	var ev := {"actor": seat, "amount": 1, "skill": skill}
	if show:
		ev.shown = sim._public_card(id)
	sim._emit("skill_gain", ev)


static func _spend(sim, actor: int, f: Dictionary) -> void:
	sim._frames.pop_back()
	Turn.mark_play_once(sim, TUN)
	var amount := int(f.amount)
	Ledger.skill(sim, actor, TUN)
	Charge.change(sim, actor, -amount, TUN)
	for peer: int in Ledger.seats(sim, actor):
		if not f.selected.has(peer):
			continue
		var pool: Array[int] = []
		for zone: Array in [sim._deck, sim._discard]:
			for card: int in zone:
				if sim._cards[card].suit == "heart":
					pool.append(card)
		if not pool.is_empty():
			_acquire(sim, peer, pool[sim._rng.pick(pool.size())], TUN)
	if sim._has_skill(actor, ZAO):
		var seen := false
		for threshold: int in AWARDS:
			if amount < threshold:
				break
			var index: int = sim._discard.find_custom(func(id: int) -> bool: return sim._cards[id].type == AWARDS[threshold])
			if index >= 0:
				if not seen:
					Ledger.skill(sim, actor, ZAO)
					seen = true
				_acquire(sim, actor, int(sim._discard[index]), ZAO, true)


static func _takeable(sim, actor: int, seat: int) -> bool:
	return (seat != actor and sim._present(seat) and sim._can_dismantle(sim._players[seat])
		and sim._native_target_allowed(actor, seat, "shunshou"))


static func track_card(sim, actor: int, targets: Array) -> void:
	if actor < 0 or not sim._present(actor) or not sim._has_skill(actor, JI):
		return
	var p: Dictionary = sim._players[actor]
	if p.get("b8_ji_turn", -1) != sim._turn:
		p.b8_ji_targets = []
		p.b8_ji_turn = sim._turn
	for peer: int in targets:
		if peer >= 0 and peer != actor and not p.b8_ji_targets.has(peer):
			p.b8_ji_targets.append(peer)


static func _jixi_targets(sim, actor: int) -> Array[int]:
	var p: Dictionary = sim._players[actor]
	var peers: Array[int] = []
	if p.get("b8_ji_turn", -1) == sim._turn:
		for peer: int in p.b8_ji_targets:
			if _takeable(sim, actor, peer):
				peers.append(peer)
	return peers


static func _discard_options(sim, actor: int, active: int, f: Dictionary) -> Array[Dictionary]:
	if actor == active:
		var own: Array[Dictionary] = []
		for id: int in Ledger.he(sim, actor):
			own.append(Ledger.op(sim, f, "discard", id, active))
		return own
	var out: Array[Dictionary] = sim._zone_choices(active, false, actor)
	for op: Dictionary in out:
		op.id += ":" + JI
		op.skill = JI
	return out


static func at_turn_end(sim, active: int) -> bool:
	if not sim._present(active) or sim._hero_turn.get("turned_skip", false):
		return false
	for actor: int in Ledger.seats(sim, active):
		var key := "%s:%d" % [JI, actor]
		if not sim._has_skill(actor, JI) or sim._hero_turn.asked.has(key) or _jixi_targets(sim, actor).is_empty():
			continue
		sim._hero_turn.asked[key] = true
		if _discard_options(sim, actor, active, {"effect": JI}).is_empty():
			continue
		_start(sim, actor, JI, "ji_cost", {"target": active, "selected": []})
		return true
	return false


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"tun_amount":
			for n: int in range(1, int(sim._players[actor].charge) + 1):
				var op := Ledger.op(sim, f, "charge_amount")
				op.amount = n
				op.id += ":%d" % n
				opts.append(op)
		"tun_peers", "ji_targets":
			var farm: bool = f.step == "tun_peers"
			var peers := Ledger.seats(sim, actor) if farm else _jixi_targets(sim, actor)
			if not farm or f.selected.size() < int(f.amount):
				for peer: int in peers:
					if not f.selected.has(peer):
						opts.append(Ledger.op(sim, f, "select_peer", -1, peer))
			if not f.selected.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"ji_cost":
			opts = _discard_options(sim, actor, int(f.target), f)
	Ledger.ask(sim, f, actor, opts, f.step != "ji_targets", ASK)
	if not sim._choice.is_empty() and f.has("selected"):
		sim._choice.selected_targets = f.selected.duplicate()
		sim._choice.amount = int(f.get("amount", 0))


static func _owns_input(f: Dictionary, d: Dictionary) -> bool:
	return d.get("kind") == ASK and f.get("kind") == FRAME and f.source == d.actor \
		and d.get("stage") == f.step and d.get("effect") == f.effect


static func own_cost(f: Dictionary, d: Dictionary) -> Dictionary:
	if not _owns_input(f, d) or f.effect != JI or f.step != "ji_cost" or f.target != d.actor:
		return {}
	return MaterialEdit.make(MaterialEdit.cards(d, "discard"), 1, 1)


static func charge_choice(f: Dictionary, d: Dictionary) -> Dictionary:
	if not _owns_input(f, d) or f.effect != TUN or f.step != "tun_amount":
		return {}
	var offers: Array[String] = []
	var cancel := ""
	for op: Dictionary in d.options:
		if op.action == "pass":
			cancel = String(op.id)
		elif op.action == "charge_amount" and int(op.amount) == offers.size() + 1:
			offers.append(String(op.id))
		else:
			return {}
	return {"offers": offers, "cancel": cancel,
		"hint": "你可以消耗任意点蓄力点，令至多等量名角色各获得1张红桃牌"} if not offers.is_empty() else {}


static func target_draft(f: Dictionary, d: Dictionary) -> Dictionary:
	if not _owns_input(f, d) or not f.get("selected", []).is_empty():
		return {}
	if f.effect == JI and f.step == "ji_targets":
		return TargetDraft.from_options(d, "select_peer", -1,
			"请选择任意名本回合成为过你使用牌目标的角色，视为对其使用【顺手牵羊】")
	if f.effect == TUN and f.step == "tun_peers":
		var cost := int(f.amount)
		return TargetDraft.from_options(d, "select_peer", cost, "请选择至多%d名角色各获得1张红桃牌" % cost)
	return {}


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		if f.step == "tun_peers":
			f.selected.clear()
			f.step = "tun_amount"
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"tun_amount":
			f.amount = int(op.amount)
			f.selected = []
			f.step = "tun_peers"
		"tun_peers":
			if op.action == TargetDraft.CANCEL:
				# Native optType=2 closes the portrait input; the local engine has
				# not yet consumed charge. Old sequential pass still returns to amount.
				sim._frames.pop_back()
			elif op.action in [TargetDraft.COMMIT, "commit"]:
				if op.action == TargetDraft.COMMIT: f.selected = op.targets
				_spend(sim, actor, f)
			else:
				f.selected.append(int(op.target))
		"ji_cost":
			Ledger.skill(sim, actor, JI)
			if int(f.target) == actor:
				var cost := int(op.materials[0]) if op.action == MaterialEdit.COMMIT else int(op.card)
				sim._discard_held(actor, cost, JI)
			else:
				var choice: Dictionary = op.zone_choices[0] if op.action == "pc_zone_group" else op
				sim._remove_zone_card(int(f.target), choice, JI, actor)
			f.step = "ji_targets"
		"ji_targets":
			if op.action == TargetDraft.CANCEL:
				# A separate cancel reply, not a zero-target use or a refund.
				sim._frames.pop_back()
				return
			if op.action in ["commit", TargetDraft.COMMIT]:
				sim._frames.pop_back()
				var picked: Array = op.targets if op.action == TargetDraft.COMMIT else f.selected
				var ordered := Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return peer in picked)
				sim._native_virtual_trick(actor, "shunshou", ordered, [], JI)
			else:
				f.selected.append(int(op.target))
