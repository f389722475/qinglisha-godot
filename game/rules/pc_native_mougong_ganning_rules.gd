extends RefCounted
## PC 4.6.1.0: MouQiXi1107 and MouFenWei1108. Wei is a physical card in a
## general pile, not a skin badge or a placeholder protecting the whole trick.
const C := preload("res://content/identity_catalog.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_mougong_ganning"
const ASK := "pc_native_mougong_ganning_choice"
const PLAY := "pc_native_mougong_ganning_play"
const QI := "mou_qixi"
const QI_SPELL := 1107
const QI_STRIP := "qixi_strip"
const FEN := "mou_fenwei"
const PILE := "mou_wei:"


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _key(actor: int) -> String:
	return PILE + str(actor)


static func _peers(sim, actor: int, plan: Array) -> Array[int]:
	return Ledger.seats(sim, actor).filter(func(seat: int) -> bool:
		return Ledger.pile(sim, seat, _key(actor)).is_empty() and not plan.any(
			func(row: Dictionary) -> bool: return int(row.seat) == seat))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, QI) and int(sim._hero_turn.used.get(QI, -1)) != _phase(sim)
			and not sim._players[actor].hand.is_empty() and not Ledger.seats(sim, actor, false).is_empty()):
		if sim._native_104_skill_cast_rules():
			# MouQiXi1107:36–38,141–142,199–200: the authoritative cast
			# has exactly one selected other character, not a targetless activation.
			for target: int in Ledger.seats(sim, actor, false):
				opts.append(sim._opt(PLAY, -1, target, QI, QI))
		else:
			opts.append(sim._opt(PLAY, -1, -1, QI, QI))
	if (sim._has_skill(actor, FEN) and not sim._players[actor].get("b13_fen_used", false)
			and not Ledger.he(sim, actor).is_empty() and not _peers(sim, actor, []).is_empty()):
		opts.append(sim._opt(PLAY, -1, -1, FEN, FEN))


static func start_play(sim, actor: int, skill: String, target := -1) -> void:
	if skill == QI and sim._native_104_skill_cast_rules():
		if target < 0 or target >= sim._players.size() or actor == target or not sim._present(target):
			return
		sim._new_frame(FRAME, {"source": actor, "target": target, "effect": QI,
			"step": "qixi_guess", "failed": 0, "guesses": []})
		_begin_qixi(sim, actor)
		return
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": skill,
		"step": "qixi_peer" if skill == QI else "fen_cards", "failed": 0, "guesses": [], "plan": []})


static func _begin_qixi(sim, actor: int) -> void:
	sim._hero_turn.used[QI] = _phase(sim)
	Ledger.skill(sim, actor, QI)


static func _top_count(sim, actor: int, suit: String) -> bool:
	var counts := {"spade": 0, "heart": 0, "club": 0, "diamond": 0}
	for id: int in sim._players[actor].hand:
		var name := Wu.suit(sim, actor, id)
		if counts.has(name):
			counts[name] += 1
	return counts[suit] == counts.values().max()


static func _confirm_fen(sim, actor: int, plan: Array) -> void:
	sim._players[actor].b13_fen_used = true
	Ledger.skill(sim, actor, FEN)
	var lost_lion := false
	for row: Dictionary in plan:
		var id := int(row.card)
		var seat := int(row.seat)
		lost_lion = sim._take(actor, id, true) or lost_lion
		Ledger._assign(sim, seat, _key(actor), [id])
		sim._emit("skill_pile", {"actor": actor, "target": seat, "skill": FEN, "pile": "mou_wei",
			"amount": 1, "shown": sim._public_card(id)})
	if lost_lion:
		sim._heal(actor, actor, "baiyin")
	sim._draw(actor, plan.size())


static func before_card(sim, f: Dictionary, peers: Array) -> bool:
	var kind: String = C.definition(f.effect).get("kind", "")
	if f.step != "start" or kind not in ["trick", "delayed"] or f.get("delay_resolution", false):
		return false
	for seat: int in peers:
		if not sim._present(seat) or seat in f.get("b4_null_targets", []):
			continue
		for owner: int in Ledger.seats(sim, sim._active):
			var cards := Ledger.pile(sim, seat, _key(owner))
			if cards.is_empty():
				continue
			sim._new_frame(FRAME, {"source": owner, "target": seat, "effect": FEN, "step": "fen_defend",
				"card_use": f, "token": int(cards[0]), "trick": String(f.effect)})
			return true
	return false


static func cleanup(sim, victim: int) -> void:
	for p: Dictionary in sim._players:
		var piles: Dictionary = p.get("v5_piles", {})
		for key: String in piles.keys():
			if not key.begins_with(PILE) or (int(p.id) != victim and key != _key(victim)):
				continue
			for id: int in piles[key]:
				sim._to_discard(id)
				sim._emit("card_moved", {"actor": int(p.id), "to": "discard", "skill": FEN, "shown": sim._public_card(id)})
			piles.erase(key)


static func _resolve_wei(sim, f: Dictionary, action: String) -> void:
	var owner := int(f.source)
	var seat := int(f.target)
	var id := int(f.token)
	Ledger.skill(sim, owner, FEN)
	sim._players[seat].v5_piles.erase(_key(owner))
	if action == "fen_gain":
		sim._gain_hand(seat, id, FEN)
		sim._emit("skill_given", {"actor": owner, "target": seat, "skill": FEN, "shown": sim._public_card(id), "amount": 1})
		CV.after_gain(sim, seat, 1)
	else:
		sim._to_discard(id)
		var canceled: Array = f.card_use.get("b4_null_targets", [])
		canceled.append(seat)
		f.card_use.b4_null_targets = canceled
		f.card_use.b13_wei_canceled = true
		sim._emit("discard", {"actor": seat, "reason": FEN, "shown": sim._public_card(id)})
		sim._emit("card_ineffective", {"actor": int(f.card_use.source), "target": seat, "card": f.trick, "skill": FEN})


static func _labeled(opt: Dictionary, label: String) -> Dictionary:
	opt.label = label
	return opt


static func is_qixi_strip(d: Dictionary) -> bool:
	return d.get("kind") == ASK and d.get("effect") == QI and d.get("stage") == QI_STRIP


static func qixi_strip_spec(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if not is_qixi_strip(d) or f.kind != FRAME or f.effect != QI or f.step != QI_STRIP \
			or d.actor != f.source or d.target != f.target or d.actor == d.target \
			or not sim._present(int(d.actor)) or not sim._present(int(d.target)):
		return {}
	var hand_count: int = sim._players[int(d.target)].hand.size()
	return SkillZone.exact_group(d, hand_count, QI_SPELL, SkillZone.HAND | SkillZone.EQUIP | SkillZone.JUDGE, int(f.needed))


static func project_qixi_strip(sim, d: Dictionary, zone: Dictionary) -> void:
	# MouQiXi1107.lua:76,156–169. Even X=1 uses the exact group/Confirm form.
	var name := String(sim._hero_profile(sim._players[int(d.target)].hero).get("name", "目标角色"))
	d.hint = "你发动了【奇袭】，你弃%s%d张牌" % [name, int(zone.group.min)]
	zone.tip = d.hint
	zone.equip_order = [0, 1, 3, 2, 4] # UISelCardDlg:1111-1121
	zone.clock = true
	zone.no_cancel = true


static func project_qixi_retry(d: Dictionary) -> void:
	if d.get("effect") != QI or d.get("stage") != "qixi_retry":
		return
	d.pc_labeled_options = true
	d.pc_reply_clock = true
	d.hint = "你发动了【奇袭】，其猜测错误，你须选择一项"
	for op: Dictionary in d.options:
		op.label = "继续令其猜测" if op.action == "invoke" else "取消"


static func _discard_qixi_group(sim, actor: int, target: int, choices: Array) -> void:
	# Reserve distinct anonymous cards from the original hand before a
	# discard-triggered draw or move can alter the target's current zones.
	var hand: Array = sim._players[target].hand.duplicate()
	var hidden: Array[int] = []
	for row: Dictionary in choices:
		if row.action == "hidden":
			hidden.append(int(hand.pop_at(sim._rng.pick(hand.size()))))
	for row: Dictionary in choices:
		if row.action == "hidden":
			var id: int = hidden.pop_front()
			if id in sim._players[target].hand:
				sim._discard_held(target, id, QI, false, false, actor)
		elif row.action == "remove_judgment" or int(sim._players[target].get(String(row.action).trim_prefix("remove_"), -1)) == int(row.card):
			sim._remove_zone_card(target, row, QI, actor)


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var peer := int(f.target)
	var actor := owner
	var options: Array[Dictionary] = []
	var optional := false
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	match String(f.step):
		"qixi_peer":
			for seat: int in Ledger.seats(sim, owner, false):
				options.append(Ledger.op(sim, f, "choose_peer", -1, seat))
			optional = true
		"qixi_guess":
			actor = peer
			for suit: String in C.SUITS:
				if suit in f.guesses:
					continue
				var op := Ledger.op(sim, f, "qixi_guess", -1, peer)
				op.guess = suit
				op.id += ":" + suit
				options.append(_labeled(op, "%s %s" % [C.SUITS[suit], {"spade": "黑桃", "club": "梅花", "heart": "红桃", "diamond": "方片"}[suit]]))
		"qixi_retry":
			options.append(_labeled(Ledger.op(sim, f, "invoke", -1, peer), "令其再猜一次"))
			options.append(_labeled(Ledger.op(sim, f, "qixi_stop", -1, peer), "结束猜测并弃置区域牌"))
		QI_STRIP:
			if int(f.failed) > 0 and sim._present(peer):
				var h: Array = sim._players[peer].hand
				var choices: Array[Dictionary] = sim._zone_choices(peer, true, owner)
				if not f.has("stripped"):
					f.stripped = []
					f.needed = mini(int(f.failed), h.size() + choices.size() - int(not h.is_empty()))
				if int(f.needed) > 0:
					if sim._native_102_skill_cast_rules():
						options = choices
					else:
						for op: Dictionary in choices:
							if op.action == "hidden":
								if f.stripped.filter(func(old: Dictionary) -> bool: return old.action == "hidden").size() < h.size():
									options.append(op)
							elif not f.stripped.any(func(old: Dictionary) -> bool: return old.id == op.id):
								options.append(op)
		"fen_cards":
			var used: Array = f.plan.map(func(row: Dictionary) -> int: return int(row.card))
			if used.size() < 3 and not _peers(sim, owner, f.plan).is_empty():
				for id: int in Ledger.he(sim, owner):
					if not used.has(id):
						options.append(Ledger.op(sim, f, "select", id))
			if not used.is_empty():
				options.append(_labeled(Ledger.op(sim, f, "commit"), "置入威牌并摸牌"))
			optional = true
		"fen_peer":
			for seat: int in _peers(sim, owner, f.plan):
				options.append(Ledger.op(sim, f, "choose_peer", -1, seat))
			optional = true
		"fen_defend":
			options.append(_labeled(Ledger.op(sim, f, "fen_gain", -1, peer), "令其获得威牌"))
			options.append(_labeled(Ledger.op(sim, f, "fen_cancel", -1, peer), "弃置威牌，取消其作为此锦囊目标"))
	Ledger.ask(sim, f, actor, options, optional, ASK)
	if not sim._choice.is_empty():
		if f.step in ["fen_cards", "fen_peer"]:
			sim._choice.selected_cards = f.plan.map(func(row: Dictionary) -> int: return int(row.card))
		if f.step == "fen_defend":
			sim._choice.trick = f.trick


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var action := String(op.action)
	if action == "pass":
		if f.step == "fen_peer":
			f.step = "fen_cards"
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"qixi_peer":
			f.target = int(op.target)
			f.step = "qixi_guess"
			_begin_qixi(sim, actor)
		"qixi_guess":
			var owner := int(f.source)
			var suit := String(op.guess)
			f.guesses.append(suit)
			var correct := _top_count(sim, owner, suit)
			sim._emit("skill_guess", {"actor": actor, "target": owner, "skill": QI, "guess": suit, "correct": correct})
			if correct:
				var cards: Array = sim._players[owner].hand.map(func(id: int) -> Dictionary: return Wu.face(sim, owner, id))
				sim._emit("hand_revealed", {"actor": owner, "skill": QI, "cards": cards})
				f.step = QI_STRIP
			else:
				f.failed += 1
				f.step = "qixi_retry" if f.guesses.size() < C.SUITS.size() else QI_STRIP
		"qixi_retry":
			f.step = "qixi_guess" if action == "invoke" else QI_STRIP
		QI_STRIP:
			if sim._native_102_skill_cast_rules():
				sim._frames.pop_back()
				_discard_qixi_group(sim, actor, int(f.target), op.zone_choices)
				return
			f.stripped.append(op)
			if f.stripped.size() == int(f.needed):
				sim._frames.pop_back()
				for picked: Dictionary in f.stripped:
					sim._remove_zone_card(int(f.target), picked, QI, actor)
		"fen_cards":
			if action == "commit":
				sim._frames.pop_back()
				_confirm_fen(sim, actor, f.plan)
			else:
				f.card = int(op.card)
				f.step = "fen_peer"
		"fen_peer":
			f.plan.append({"card": int(f.card), "seat": int(op.target)})
			f.step = "fen_cards"
		"fen_defend":
			sim._frames.pop_back()
			_resolve_wei(sim, f, action)
