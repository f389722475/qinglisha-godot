extends RefCounted
## Native PC 1262–1263 (Lu Xun), 1348–1349 (Guo Jia), 1355 (Guo Huai).
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Special := preload("res://rules/pc_special_tricks.gd")
const FRAME := "pc_native_mougong_deck"
const ASK := "pc_native_mougong_deck_choice"
const QIAN := "mou_qianxun"
const LIAN := "mou_lianying"
const TIAN := "mou_tiandu"
const YI := "mou_yiji"
const JING := "mou_jingce"
const QIAN_PILE := "mou_qian_reserve"
const JING_PILE := "mou_jingce"
const POSITIONS := [3, 6, 9]
const TRICKS := ["juedou", "guohe", "shunshou", "jiedao", "huogong", "tiesuo", "nanman", "wanjian", "wugu", "taoyuan", "wuzhong"]


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _frame(sim, actor: int, skill: String, stage: String, extra := {}) -> void:
	var row := {"source": actor, "target": -1, "effect": skill, "step": stage}
	row.merge(extra, true)
	sim._new_frame(FRAME, row)


static func _targets(sim, actor: int, trick: String) -> Array[int]:
	return Ledger.seats(sim, actor).filter(func(seat: int) -> bool:
		return sim._native_target_allowed(actor, seat, trick, false))


static func _trick_opt(sim, f: Dictionary, trick: String, targets: Array, collateral := -1) -> Dictionary:
	var op: Dictionary = sim._opt("deck_cast", -1, int(targets[0]), trick, f.effect)
	op.targets = targets.duplicate()
	op.collateral_victim = collateral
	op.id += ":" + str(targets) + ":" + str(collateral)
	var names: Array[String] = []
	for peer: int in targets:
		names.append(String(sim._hero_profile(sim._players[peer].hero).get("name", "座位%d" % peer)))
	op.label = "对%s使用【%s】" % ["、".join(names), C.card_name(trick)] if not C.has_group_targets(trick) else "使用【%s】" % C.card_name(trick)
	if collateral >= 0:
		op.label += "（杀向%s）" % String(sim._hero_profile(sim._players[collateral].hero).get("name", "座位%d" % collateral))
	return op


static func _trick_options(sim, f: Dictionary, actor: int, trick: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	if sim._native_no_more_uses(actor):
		return opts
	var peers := _targets(sim, actor, trick)
	match trick:
		"wuzhong":
			if peers.has(actor):
				opts.append(_trick_opt(sim, f, trick, [actor]))
		"nanman", "wanjian", "wugu", "taoyuan", "putiantongqing":
			if C.PC_AOE_RESPONSES.has(trick):
				peers.erase(actor)
			if not peers.is_empty() and (trick != "putiantongqing" or sim._supports_special_card(trick)):
				opts.append(_trick_opt(sim, f, trick, peers))
		"tiesuo":
			for i in peers.size():
				opts.append(_trick_opt(sim, f, trick, [peers[i]]))
				for j in range(i + 1, peers.size()):
					opts.append(_trick_opt(sim, f, trick, [peers[i], peers[j]]))
		"jiedao":
			for peer: int in peers:
				if actor != peer and int(sim._players[peer].weapon) >= 0:
					var weapon: String = sim._equipment(peer, "weapon")
					for victim: int in Ledger.seats(sim, peer, false):
						if sim._sha_in_range(peer, victim, weapon):
							opts.append(_trick_opt(sim, f, trick, [peer], victim))
		"huogong":
			for peer: int in peers:
				if not sim._players[peer].hand.is_empty():
					opts.append(_trick_opt(sim, f, trick, [peer]))
		"juedou", "guohe", "shunshou":
			for peer: int in peers:
				if peer == actor or sim._native_blocked_target(peer, trick):
					continue
				if trick == "guohe" and sim._zone_choices(peer, true, actor).is_empty():
					continue
				if trick == "shunshou" and (not sim._can_dismantle(sim._players[peer]) or not sim._native_virtual_snatch_reach(actor, peer)):
					continue
				opts.append(_trick_opt(sim, f, trick, [peer]))
		_:
			if sim._supports_special_card(trick) and C.Special.CARDS.has(trick):
				var raw: Array[Dictionary] = []
				Special.append_options(sim, raw, actor, -1, trick)
				for candidate: Dictionary in raw:
					var targets: Array = candidate.get("targets", [int(candidate.target)])
					if candidate.action == "use" and targets.all(func(seat: int) -> bool: return peers.has(seat)):
						opts.append(_trick_opt(sim, f, trick, targets))
	return opts


static func _trick_names(sim, f: Dictionary, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for trick: String in TRICKS + C.Special.CARDS.keys():
		if not _trick_options(sim, f, actor, trick).is_empty():
			var op: Dictionary = sim._opt("deck_trick", -1, -1, trick, f.effect)
			op.label = C.card_name(trick)
			opts.append(op)
	return opts


static func on_trick_effect(sim, f: Dictionary, actor: int) -> bool:
	var name := String(f.effect)
	var card_kind := String(C.definition(name).get("kind", ""))
	if (actor < 0 or not sim._present(actor) or not sim._has_skill(actor, QIAN)
			or card_kind not in ["trick", "delayed"] or (card_kind == "delayed" and not f.get("delay_resolution", false))
			or actor == int(f.source)):
		return false
	var p: Dictionary = sim._players[actor]
	var notes: Array = p.get("b30_qian_notes", [])
	if notes.has(name):
		return false
	notes.append(name)
	p.b30_qian_notes = notes
	sim._emit("skill", {"actor": actor, "source": f.source, "skill": QIAN, "record": name})
	if Ledger.he(sim, actor).is_empty():
		return false
	_frame(sim, actor, QIAN, "qian_store", {"cards": [], "amount": mini(5, notes.size())})
	return true


static func play_open(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, QIAN) and not p.get("b30_qian_notes", []).is_empty() and int(p.get("b30_qian_phase", -1)) != _phase(sim):
		p.b30_qian_phase = _phase(sim)
		_frame(sim, actor, QIAN, "qian_remove")
		return true
	if not sim._has_skill(actor, TIAN) or int(p.get("b30_tian_phase", -1)) == _phase(sim):
		return false
	p.b30_tian_phase = _phase(sim)
	if p.get("b30_tian_yin", false):
		p.b30_tian_yin = false
		Ledger.skill(sim, actor, TIAN)
		_frame(sim, actor, TIAN, "tian_judged_wait")
		sim._begin_variant_judge(actor, TIAN)
		return true
	if p.hand.size() >= 2 and not _trick_names(sim, {"effect": TIAN}, actor).is_empty():
		_frame(sim, actor, TIAN, "tian_cost", {"cards": []})
		return true
	return false


static func judged(sim, f: Dictionary, actor: int, id: int, taken: bool) -> void:
	sim._frames.pop_back()
	if id < 0:
		return
	var face := Wu.face(sim, actor, id, true)
	sim._emit("judge", {"actor": actor, "effect": TIAN, "shown": face, "red": C.is_red(face.suit)})
	if not taken:
		sim._gain_hand(actor, id, TIAN)
		sim._emit("skill_gain", {"actor": actor, "skill": TIAN, "shown": face, "amount": 1})
		CV.after_gain(sim, actor, 1)
	if sim._players[actor].get("b30_tian_suits", []).has(face.suit):
		sim._new_frame("damage", {"source": -1, "target": actor, "material": -1, "effect": TIAN, "amount": 1})


static func note_loss(sim, actor: int, id: int, detached_judgment := false) -> void:
	if sim._turn < 1 or not sim._present(actor) or not sim._has_skill(actor, LIAN, true):
		return
	var p: Dictionary = sim._players[actor]
	if not detached_judgment and not sim._is_hand_material(actor, id) and not sim._equip_slots().any(func(slot: String) -> bool: return int(p.get(slot, -1)) == id):
		return
	if int(p.get("b30_loss_turn", -1)) != sim._turn:
		p.b30_loss_turn = sim._turn
		p.b30_loss = 0
	p.b30_loss = int(p.b30_loss) + 1


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	if f.get("b30_yi_asked", false) or not sim._present(actor) or not sim._has_skill(actor, YI):
		return false
	f.b30_yi_asked = true
	_frame(sim, actor, YI, "yiji_offer", {"amount": 2})
	return true


static func dying(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	var p: Dictionary = sim._players[actor]
	if not sim._has_skill(actor, YI) or int(p.get("b30_dying_round", -1)) == sim._round:
		return false
	p.b30_dying_round = sim._round
	_frame(sim, actor, YI, "yiji_offer", {"amount": 1})
	return true


static func _end_lian(sim, active: int) -> bool:
	for seat: int in Ledger.seats(sim, active, false):
		var p: Dictionary = sim._players[seat]
		if (not sim._has_skill(seat, LIAN) or int(p.get("b30_lian_offer", -1)) == sim._turn
				or int(p.get("b30_loss_turn", -1)) != sim._turn or int(p.get("b30_loss", 0)) <= 0):
			continue
		p.b30_lian_offer = sim._turn
		if not sim._deck.is_empty() or not sim._discard.is_empty():
			_frame(sim, seat, LIAN, "mou_ly_offer", {"amount": mini(5, int(p.b30_loss))})
			return true
	return false


static func at_turn_end(sim, active: int) -> bool:
	for seat: int in Ledger.seats(sim, active):
		var pile := Ledger.pile(sim, seat, QIAN_PILE)
		if not pile.is_empty():
			var cards := pile.duplicate()
			pile.clear()
			sim._gain_hand_many(seat, cards)
			sim._emit("skill_gain", {"actor": seat, "skill": QIAN, "amount": cards.size()})
			CV.after_gain(sim, seat, cards.size())
			return true
	if _end_lian(sim, active):
		return true
	if sim._present(active) and sim._has_skill(active, JING) and not Ledger.pile(sim, active, JING_PILE).is_empty():
		_frame(sim, active, JING, "jing_card", {"predictions": []})
		return true
	return false


static func _pending(sim) -> Dictionary:
	return sim._v5_state.get("b30_jing_predictions", {})


static func note_gain(sim, recipient: int, id: int) -> void:
	var pending := _pending(sim)
	if not pending.has(id):
		return
	var row: Dictionary = pending[id]
	pending.erase(id)
	if pending.is_empty():
		sim._v5_state.erase("b30_jing_predictions")
	if recipient == int(row.recipient) and sim._present(int(row.owner)):
		var queue: Array = sim._v5_state.get("b30_jing_reward", [])
		queue.append(row)
		sim._v5_state.b30_jing_reward = queue


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b30_jing_reward", [])
	if queue.is_empty():
		return false
	var row: Dictionary = queue.pop_front()
	if queue.is_empty():
		sim._v5_state.erase("b30_jing_reward")
	var owner := int(row.owner)
	if sim._present(owner) and sim._has_skill(owner, JING):
		_jing_reward(sim, owner, row)
	return true


static func _jing_reward(sim, owner: int, row: Dictionary) -> void:
	sim._emit("skill", {"actor": owner, "target": row.recipient, "skill": JING, "amount": row.amount})
	sim._draw(owner, int(row.amount))


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, JING) or sim._hero_turn.used.has("b30_jing_prepare"):
		return false
	sim._hero_turn.used.b30_jing_prepare = true
	if not Ledger.pile(sim, actor, JING_PILE).is_empty():
		return false
	var pending := _pending(sim)
	var none: Array[Dictionary] = []
	for id: int in pending.keys():
		var row: Dictionary = pending[id]
		if int(row.owner) == actor:
			pending.erase(id)
			if int(row.recipient) == -1:
				none.append(row)
	if pending.is_empty():
		sim._v5_state.erase("b30_jing_predictions")
	for row: Dictionary in none:
		_jing_reward(sim, actor, row)
	var cards := _top(sim, 3)
	if not cards.is_empty():
		Ledger._assign(sim, actor, JING_PILE, cards)
		sim._emit("skill_pile", {"actor": actor, "skill": JING, "pile": JING_PILE,
			"cards": cards.map(func(id: int) -> Dictionary: return sim._public_card(id)), "amount": cards.size()})
	return true


static func _top(sim, amount: int) -> Array[int]:
	var cards: Array[int] = []
	for _i in range(amount):
		var id: int = sim._pop_draw()
		if id < 0:
			break
		cards.append(id)
	return cards


static func _finish_jing(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var pile := Ledger.pile(sim, owner, JING_PILE)
	var pending := _pending(sim)
	var bottom: Array[int] = []
	for row: Dictionary in f.predictions:
		var id := int(row.card)
		var slot: int = POSITIONS[int(row.amount) - 1] - 1
		pile.erase(id)
		if slot <= sim._deck.size():
			sim._deck.insert(slot, id)
		else:
			bottom.append(id)
		pending[id] = row
	sim._deck.append_array(bottom)
	sim._v5_state.b30_jing_predictions = pending
	sim._frames.pop_back()
	sim._emit("skill", {"actor": owner, "skill": JING, "amount": f.predictions.size()})


static func project(sim, actor: int, state: Dictionary, owned: bool) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has("b30_qian_notes"):
		state.qianxun_records = p.b30_qian_notes.duplicate()
	if p.has("b30_tian_yin"):
		state.tiandu_yin = p.b30_tian_yin
	if owned:
		var predictions: Array = _pending(sim).values().filter(func(row: Dictionary) -> bool: return int(row.owner) == actor)
		if not predictions.is_empty():
			state.jingce_predictions = predictions.duplicate(true)


static func _store_qian(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var pile := Ledger.pile(sim, actor, QIAN_PILE)
	var lion := false
	sim._native_move_begin()
	for id: int in f.cards:
		lion = sim._take(actor, id, false) or lion
		pile.append(id)
	sim._native_move_end()
	Ledger._assign(sim, actor, QIAN_PILE, pile)
	sim._frames.pop_back()
	sim._emit("skill_pile", {"actor": actor, "skill": QIAN, "pile": QIAN_PILE, "amount": f.cards.size()})
	if lion:
		sim._heal(actor, actor, "baiyin")


static func _distribute(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	sim._frames.pop_back()
	var receivers := Ledger.seats(sim, owner)
	if f.effect == YI:
		sim._native_move_begin()
		for peer: int in receivers:
			for id: int in f.allocations.get(peer, []):
				sim._take(owner, id)
		sim._native_move_end()
	for peer: int in receivers:
		var ids: Array = f.allocations.get(peer, [])
		if ids.is_empty():
			continue
		if f.effect == LIAN:
			for id: int in ids:
				f.hero_private.erase(id)
		sim._gain_hand_many(peer, ids, f.effect)
		sim._emit("skill_given", {"actor": owner, "target": peer, "skill": f.effect, "amount": ids.size()})
		CV.after_gain(sim, peer, ids.size())
	for id: int in f.get("hero_private", []):
		sim._to_discard(id)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		for id: int in f.get("hero_private", []):
			sim._to_discard(id)
		return
	var p: Dictionary = sim._players[actor]
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"qian_store", "tian_cost":
			var grabbing: bool = f.step == "qian_store"
			var pool: Array = Ledger.he(sim, actor) if grabbing else p.hand
			if f.cards.size() < (int(f.amount) if grabbing else 2):
				for id: int in pool:
					if not f.cards.has(id):
						opts.append(Ledger.op(sim, f, "select", id))
			if (grabbing and not f.cards.is_empty()) or (not grabbing and f.cards.size() == 2):
				opts.append(Ledger.op(sim, f, "commit"))
		"qian_remove":
			for trick: String in p.b30_qian_notes:
				var op: Dictionary = sim._opt("qian_remove", -1, -1, trick, QIAN)
				op.label = "移除【%s】的记录" % C.card_name(trick)
				opts.append(op)
		"tian_trick":
			opts = _trick_names(sim, f, actor)
			optional = false
		"deck_cast":
			opts = _trick_options(sim, f, actor, String(f.trick))
			optional = f.effect == QIAN
		"mou_ly_offer", "yiji_offer":
			opts.append(Ledger.op(sim, f, "invoke"))
		"deck_assign":
			opts = Ledger._select(sim, f, f.cards)
			if f.effect == YI or f.cards.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
			optional = false
		"deck_receiver":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, actor, f.effect == LIAN))
			optional = f.effect == YI
		"jing_card":
			var ids := Ledger.pile(sim, actor, JING_PILE).filter(func(id: int) -> bool:
				return not f.predictions.any(func(item: Dictionary) -> bool: return int(item.card) == id))
			opts = Ledger._select(sim, f, ids)
			optional = false
		"jing_receiver":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, actor))
			var no_one: Dictionary = Ledger.op(sim, f, "jing_none")
			no_one.label = "预测不被任何角色获得"
			opts.append(no_one)
			optional = false
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty() and f.step in ["deck_assign", "jing_card"]:
		var material: Array = f.hero_private if f.effect == LIAN else Ledger.pile(sim, actor, JING_PILE) if f.effect == JING else []
		sim._choice.materials = material.map(func(id: int) -> Dictionary: return sim._public_card(id))
	if not sim._choice.is_empty() and f.has("amount"):
		sim._choice.amount = f.amount
	if not sim._choice.is_empty() and f.effect == JING:
		sim._choice.position = POSITIONS[f.predictions.size()]


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		if f.step == "deck_receiver":
			f.step = "deck_assign"
		else:
			sim._frames.pop_back()
		return
	var p: Dictionary = sim._players[actor]
	match String(f.step):
		"qian_store":
			if op.action == "commit":
				_store_qian(sim, f)
			else:
				f.cards.append(int(op.card))
		"qian_remove":
			p.b30_qian_notes.erase(String(op.effective))
			f.trick = String(op.effective)
			f.step = "deck_cast"
			Ledger.skill(sim, actor, QIAN)
		"tian_cost":
			if op.action == "select":
				f.cards.append(int(op.card))
			else:
				Ledger.skill(sim, actor, TIAN)
				p.b30_tian_yin = true
				var suits: Array = p.get("b30_tian_suits", [])
				for id: int in f.cards:
					var suit := String(Wu.suit(sim, actor, id))
					if not suits.has(suit):
						suits.append(suit)
				p.b30_tian_suits = suits
				f.step = "tian_trick"
				sim._native_move_begin()
				for id: int in f.cards:
					sim._discard_held(actor, id, TIAN)
				sim._native_move_end()
		"tian_trick":
			f.trick = String(op.effective)
			f.step = "deck_cast"
		"deck_cast":
			sim._frames.pop_back()
			sim._native_virtual_trick(actor, String(f.trick), op.targets, [], f.effect, int(op.collateral_victim), 0, actor)
		"mou_ly_offer", "yiji_offer":
			Ledger.skill(sim, actor, String(f.effect))
			f.allocations = {}
			f.step = "deck_assign"
			if f.effect == LIAN:
				f.hero_private = _top(sim, int(f.amount))
				f.cards = f.hero_private.duplicate()
			else:
				var receipt: Array[int] = []
				sim._draw(actor, int(f.amount), receipt)
				f.cards = receipt.filter(func(id: int) -> bool: return p.hand.has(id))
				if Ledger.seats(sim, actor, false).is_empty():
					sim._frames.pop_back()
		"deck_assign":
			if op.action == "commit":
				_distribute(sim, f)
			else:
				f.assign = int(op.card)
				f.step = "deck_receiver"
		"deck_receiver":
			var peer := int(op.target)
			var ids: Array = f.allocations.get(peer, [])
			ids.append(int(f.assign))
			f.allocations[peer] = ids
			f.cards.erase(int(f.assign))
			f.step = "deck_assign"
			if f.cards.is_empty():
				_distribute(sim, f)
		"jing_card":
			f.predicting = int(op.card)
			f.step = "jing_receiver"
		"jing_receiver":
			f.predictions.append({"card": int(f.predicting), "owner": actor,
				"recipient": int(op.target), "amount": f.predictions.size() + 1})
			if f.predictions.size() == Ledger.pile(sim, actor, JING_PILE).size():
				_finish_jing(sim, f)
			else:
				f.step = "jing_card"
