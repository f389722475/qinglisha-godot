extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
## PC 4.6.1.0: physical judgment replacement, curse packets, rice and
## phase-specific Sha permissions. Judge requests remain in the kernel stack.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Life := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")

const FRAME := "pc_native_sp_judgment"
const ASK := "pc_native_sp_judgment_choice"
const PLAY := "pc_native_sp_judgment_play"
const ZHOU := "sp_zhoufu"
const YING := "sp_yingbing"
const HUAN := "sp_huanshi"
const HONG := "sp_hongyuan"
const MING := "sp_mingzhe"
const SHEN := "sp_shenxian"
const QIANG := "sp_qiangwu"
const YISHE := "sp_yishe"
const BU := "sp_bushi"
const MI := "sp_midao"
const QIANG_JUDGE := "pc_native_sp_qiangwu_judge"
const CURSE := "咒"
const RICE := "米"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _new(sim, owner: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": owner, "target": -1, "effect": key, "step": stage, "picked": []}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _opt(sim, f: Dictionary, action: String, label: String, id := -1, seat := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, id, seat)
	row.label = label
	return row


static func _card(sim, f: Dictionary, action: String, id: int, picked := false, direct := true) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var label := "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]
	var row := _opt(sim, f, action, ("移除 " if picked else "选 ") + label, id)
	row.selected = picked
	row.direct_material = direct
	return row


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint
		if f.has("judge"):
			sim._choice.shown = Wu.face(sim, int(f.judge.target), int(f.judge.judged), true)


static func movement(sim, joining: bool) -> void:
	var depth := int(sim._v5_state.get("b58_loss_depth", 0))
	if joining and depth == 0:
		sim._v5_state.b58_move_serial = int(sim._v5_state.get("b58_move_serial", 0)) + 1
	sim._v5_state.b58_loss_depth = maxi(0, depth + (1 if joining else -1))


static func true_discard(event: Dictionary) -> bool:
	var reason := String(event.get("reason", ""))
	return not reason in ["death", "replace", "possession", "recast"]


static func _enqueue(sim, owner: int, key: String, peer := -1, source := -1) -> void:
	var queue: Array = sim._v5_state.get("b58_queue", [])
	queue.append([owner, key, peer, source])
	sim._v5_state.b58_queue = queue


static func _effective_use(sim, kind: String, event: Dictionary) -> bool:
	if kind == "use":
		return true
	if kind != "respond":
		return false
	if event.get("card") == "shan":
		return not sim._frames.is_empty() and sim._frames.back().get("effect") == "sha"
	return event.get("card") in ["tao", "jiu", "wuxie"]


static func observe(sim, kind: String, event: Dictionary) -> void:
	var actor := int(event.get("actor", -1))
	if actor < 0:
		return
	if kind == "discard" and true_discard(event) and sim._present(actor):
		var face: Dictionary = event.get("shown", {})
		if int(face.get("id", -1)) not in sim._discard:
			return
		if actor != sim._active and C.is_red(String(face.get("suit", ""))) and sim._has_skill(actor, MING):
			_enqueue(sim, actor, MING)
		if C.definition(event.get("card", "")).get("kind") == "basic":
			var stock: Dictionary = sim._v5_state.get("b58_shen_seen", {})
			var grouped := int(sim._v5_state.get("b58_loss_depth", 0)) > 0
			var serial := int(sim._v5_state.get("b58_move_serial", -1)) if grouped else -int(event.seq)
			if int(stock.get(actor, 0)) != serial:
				stock[actor] = serial
				sim._v5_state.b58_shen_seen = stock
				for listener: int in Ledger.seats(sim, sim._active):
					if listener != sim._active and listener != actor and sim._has_skill(listener, SHEN):
						_enqueue(sim, listener, SHEN, -1, actor)
		return
	if kind not in ["use", "respond"]:
		return
	var shown: Variant = event.get("shown")
	var raw: Variant = event.get("materials")
	var materials: Array = [shown] if shown is Dictionary else raw if raw is Array else []
	var seen: Array[int] = []
	for face: Variant in materials:
		if not face is Dictionary:
			continue
		var id := int(face.get("id", -1))
		var lender := int(event.get("provider", actor))
		if id < 0 or id in seen or not C.is_red(String(face.get("suit", ""))):
			continue
		seen.append(id)
		if lender >= 0 and lender != sim._active and sim._present(lender) and sim._has_skill(lender, MING):
			_enqueue(sim, lender, MING)
	if not _effective_use(sim, kind, event):
		return
	var curse := Ledger.pile(sim, actor, CURSE)
	if curse.is_empty():
		return
	var owner := int(sim._players[actor].get("b58_curse_owner", -1))
	if owner < 0 or not sim._present(owner) or not sim._has_skill(owner, YING) or materials.is_empty():
		return
	var suit: String = sim._cards[int(curse[0])].suit
	if materials.all(func(face: Variant) -> bool: return face is Dictionary and face.get("suit", "") == suit):
		_enqueue(sim, owner, YING, actor, int(curse[0]))


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b58_queue", [])
	while not queue.is_empty():
		var row: Array = queue.pop_front()
		var owner := int(row[0])
		if not sim._present(owner):
			continue
		if not sim._has_skill(owner, String(row[1])):
			continue
		if row[1] == YING:
			var peer := int(row[2])
			var id := int(row[3])
			if sim._present(peer) and id in Ledger.pile(sim, peer, CURSE):
				Ledger.skill(sim, owner, YING)
				sim._draw(owner, 1)
				var p: Dictionary = sim._players[peer]
				p.b58_curse_draws = int(p.get("b58_curse_draws", 0)) + 1
				if int(p.b58_curse_draws) >= 2:
					var dropped := take_curse(sim, peer)
					sim._to_discard(dropped)
				return true
			continue
		_new(sim, owner, String(row[1]), "loss_draw")
		return true
	return false


static func _curse_peers(sim, owner: int) -> Array[int]:
	return Ledger.seats(sim, owner, false).filter(func(seat: int) -> bool: return Ledger.pile(sim, seat, CURSE).is_empty())


static func take_curse(sim, peer: int) -> int:
	var pile := Ledger.pile(sim, peer, CURSE)
	if pile.is_empty():
		return -1
	var id := int(pile.pop_front())
	var p: Dictionary = sim._players[peer]
	var owner := int(p.get("b58_curse_owner", -1))
	p.erase("b58_curse_owner")
	p.erase("b58_curse_draws")
	Ledger.pile_changed(sim, true)
	var rows: Dictionary = sim._hero_turn.get("b58_curse_removed", {})
	var targets: Array = rows.get(owner, [])
	if peer not in targets:
		targets.append(peer)
		rows[owner] = targets
		sim._hero_turn.b58_curse_removed = rows
	sim._emit("pile_removed", {"actor": peer, "source": owner, "skill": ZHOU, "shown": sim._public_card(id)})
	return id


static func turn_end(sim) -> bool:
	var rows: Dictionary = sim._hero_turn.get("b58_curse_removed", {})
	if rows.is_empty():
		return false
	for owner: int in Ledger.seats(sim, sim._active):
		var targets: Array = rows.get(owner, [])
		if targets.is_empty():
			continue
		while not targets.is_empty():
			var seat := int(targets.pop_front())
			if sim._present(seat) and sim._has_skill(owner, ZHOU):
				Ledger.skill(sim, owner, ZHOU)
				Life.lose_hp(sim, seat, 1, ZHOU)
				return true
	return false


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	for key: String in [ZHOU, QIANG]:
		if not sim._has_skill(actor, key) or int(sim._hero_turn.used.get(key, -1)) == _epoch(sim):
			continue
		if key == ZHOU and (sim._players[actor].hand.is_empty() or _curse_peers(sim, actor).is_empty()):
			continue
		if key == QIANG and sim._deck.is_empty() and sim._discard.is_empty():
			continue
		var row: Dictionary = sim._opt(PLAY, -1, -1, key, key)
		row.label = "咒缚 · 扣置一张手牌为咒" if key == ZHOU else "枪舞 · 判定后按点数修正杀"
		opts.append(row)


static func begin_play(sim, actor: int, key: String) -> void:
	if key == QIANG:
		sim._hero_turn.used[key] = _epoch(sim)
		Ledger.skill(sim, actor, QIANG)
		_new(sim, actor, QIANG, "qiang_judging")
		sim._begin_variant_judge(actor, QIANG_JUDGE)
	else:
		_new(sim, actor, ZHOU, "zhou_card")


static func qiang_judged(sim, f: Dictionary, actor: int, id: int, taken: bool) -> void:
	if id >= 0:
		var shown: Dictionary = Wu.face(sim, actor, id, true)
		sim._hero_turn.b58_qiang_epoch = _epoch(sim)
		sim._hero_turn.b58_qiang_rank = int(shown.rank)
		sim._emit("judge", {"actor": actor, "effect": QIANG, "shown": shown})
		if not taken:
			sim._to_discard(id, String(shown.suit), true)
	sim._frames.pop_back()


static func _qiang_compare(sim, actor: int, id: int) -> int:
	if id < 0 or actor != sim._active or sim._phase != "play" or int(sim._hero_turn.get("b58_qiang_epoch", -1)) != _epoch(sim):
		return 0
	return int(sim._cards[id].rank) - int(sim._hero_turn.b58_qiang_rank)


static func sha_range(sim, actor: int, id: int) -> bool:
	return _qiang_compare(sim, actor, id) < 0


static func sha_free(sim, actor: int, id: int) -> bool:
	return _qiang_compare(sim, actor, id) > 0


static func judge_offer(sim, f: Dictionary, owner: int) -> bool:
	if not sim._present(owner):
		return false
	var seen: Dictionary = f.get("b58_jdg_seen", {})
	for key: String in [HUAN, MI]:
		var token := "%s:%d" % [key, owner]
		if seen.has(token) or not sim._has_skill(owner, key):
			continue
		if (Ledger.he(sim, owner).is_empty() if key == HUAN else Ledger.pile(sim, owner, RICE).is_empty()):
			continue
		seen[token] = true
		f.b58_jdg_seen = seen
		_new(sim, owner, key, "huan_offer" if key == HUAN else "mi_pick", {"judge": f, "target": int(f.target)})
		return true
	return false


static func draw_offer(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, HONG) or sim._hero_turn.get("b58_hong_seen", false):
		return false
	sim._hero_turn.b58_hong_seen = true
	if Ledger.seats(sim, actor, false).is_empty():
		return false
	_new(sim, actor, HONG, "hong_choose")
	return true


static func draw_count(sim, amount: int) -> int:
	return maxi(0, amount - int(sim._hero_turn.has("b58_hong_targets")))


static func draw_tail(sim) -> void:
	if not sim._hero_turn.has("b58_hong_targets"):
		return
	var peers: Array = sim._hero_turn.b58_hong_targets
	sim._hero_turn.erase("b58_hong_targets")
	for seat: int in Ledger.seats(sim, sim._active, false):
		if seat in peers:
			sim._draw(seat, 1)


static func offer_end(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, YISHE) or sim._hero_turn.get("b58_rice_seen", false)
			or not Ledger.pile(sim, actor, RICE).is_empty()):
		return false
	sim._hero_turn.b58_rice_seen = true
	_new(sim, actor, YISHE, "yishe_offer")
	return true


static func after_damage(sim, f: Dictionary) -> bool:
	var attacker := int(f.source)
	var defender := int(f.target)
	var amount := int(f.get("amount", 1))
	var cursor := int(f.get("b58_rice_damage_cursor", 0))
	while cursor < amount * 2:
		var received := cursor % 2 == 0
		var owner := defender if received else attacker
		cursor += 1
		f.b58_rice_damage_cursor = cursor
		if (not received and attacker == defender) or not sim._present(defender):
			continue
		if owner < 0 or not sim._present(owner) or not sim._has_skill(owner, BU) or (received and not sim._has_skill(owner, YISHE)):
			continue
		if Ledger.pile(sim, owner, RICE).is_empty():
			continue
		_new(sim, owner, BU, "bu_rice", {"target": defender})
		return true
	return false


static func _rice_removed(sim, owner: int, id: int) -> void:
	Ledger.pile(sim, owner, RICE).erase(id)
	Ledger.pile_changed(sim, true)
	if Ledger.pile(sim, owner, RICE).is_empty() and sim._present(owner) and sim._has_skill(owner, YISHE):
		Ledger.skill(sim, owner, YISHE)
		sim._heal(owner, owner, YISHE)


static func _replace_judge(sim, f: Dictionary, owner: int, id: int) -> void:
	var judge: Dictionary = f.judge
	var prev := int(judge.judged)
	sim._discard_ordered(prev, false)
	sim._ordering.append(id)
	judge.judged = id
	judge.erase("b2_result_suit")
	sim._emit("judge_replaced", {"actor": owner, "target": int(judge.target), "skill": f.effect, "effect": judge.effect,
		"previous": sim._public_card(prev), "shown": Wu.face(sim, int(judge.target), id, true)})


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	if not sim._present(owner) or (target >= 0 and not sim._present(target)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"zhou_card":
			for id: int in sim._players[owner].hand:
				opts.append(_card(sim, f, "sp_j_zhou_id", id))
			_ask(sim, f, owner, opts, true, "咒缚：选择一张手牌")
		"zhou_peer":
			for peer: int in _curse_peers(sim, owner):
				opts.append(_opt(sim, f, "sp_j_zhou_peer", _name(sim, peer), -1, peer))
			_ask(sim, f, owner, opts, true, "咒缚：选择没有「咒」的其他角色")
		"loss_draw":
			opts.append(_opt(sim, f, "sp_j_loss_draw", "摸一张牌"))
			_ask(sim, f, owner, opts, true, "明哲：回合外因用、打或弃置失去红牌" if f.effect == MING else "甚贤：回合外其他角色弃置基本牌")
		"huan_offer":
			opts.append(_opt(sim, f, "sp_j_huan", "让判定角色选你的一张牌", -1, target))
			_ask(sim, f, owner, opts, true, "缓释：是否令判定角色从你的牌中选替换牌？")
		"huan_card":
			for id: int in Ledger.he(sim, owner):
				opts.append(_card(sim, f, "sp_j_huan_replace", id, false, false))
			_ask(sim, f, target, opts, false, "缓释：仅你查看并选取" + _name(sim, owner) + "的一张牌")
		"mi_pick", "bu_rice":
			for id: int in Ledger.pile(sim, owner, RICE):
				opts.append(_card(sim, f, "sp_j_take_rice", id, false, false))
			_ask(sim, f, target if f.step == "bu_rice" else owner, opts, true,
				"布施：是否获得一张米？" if f.step == "bu_rice" else "米道：是否以一张米代替当前判定牌？")
		"hong_choose":
			for peer: int in Ledger.seats(sim, owner, false):
				var picked: bool = peer in f.picked
				if picked or f.picked.size() < 2:
					var row := _opt(sim, f, "sp_j_pick_peer", ("移除 " if picked else "选 ") + _name(sim, peer), -1, peer)
					row.selected = picked
					opts.append(row)
			if not f.picked.is_empty():
				opts.append(_opt(sim, f, "sp_j_commit", "令 %d 人摸一张牌" % f.picked.size()))
			_ask(sim, f, owner, opts, true, "弘援：少摸一张，可令一至两名其他角色各摸一张")
		"yishe_offer":
			opts.append(_opt(sim, f, "sp_j_yishe", "摸二并存两张米"))
			_ask(sim, f, owner, opts, true, "义舍：是否发动？")
		"yishe_store":
			var count := mini(2, Ledger.he(sim, owner).size())
			if count == 0:
				sim._frames.pop_back()
				return
			for id: int in Ledger.he(sim, owner):
				if id in f.picked or f.picked.size() < count:
					opts.append(_card(sim, f, "sp_j_pick_id", id, id in f.picked))
			if f.picked.size() == count:
				opts.append(_opt(sim, f, "sp_j_commit", "存为「米」"))
			_ask(sim, f, owner, opts, false, "义舍：选 %d 张牌放置为米" % count)


static func material_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if f.effect != ZHOU or d.stage != "zhou_card":
		return {}
	var peers := _curse_peers(sim, actor)
	return MaterialEdit.make(MaterialEdit.cards(d, "sp_j_zhou_id"), 1, 1, peers) if not peers.is_empty() else {}


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == MaterialEdit.COMMIT:
		f.card = int(op.materials[0])
		var joint := op.duplicate()
		joint.action = "sp_j_zhou_peer"
		apply(sim, actor, joint, f)
		return
	var id := int(op.card)
	var peer := int(op.target)
	var owner := int(f.source)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_j_zhou_id":
			f.card = id
			f.step = "zhou_peer"
		"sp_j_zhou_peer":
			sim._frames.pop_back()
			sim._hero_turn.used[ZHOU] = _epoch(sim)
			Ledger.skill(sim, actor, ZHOU)
			sim._players[peer].b58_curse_owner = actor
			sim._players[peer].b58_curse_draws = 0
			Ledger._park(sim, peer, CURSE, [int(f.card)], actor, ZHOU)
		"sp_j_loss_draw":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, f.effect)
			sim._draw(actor, 1)
		"sp_j_huan":
			Ledger.skill(sim, actor, HUAN)
			f.step = "huan_card"
		"sp_j_huan_replace":
			var lion: bool = sim._take(owner, id, true)
			sim._frames.pop_back()
			_replace_judge(sim, f, owner, id)
			if lion:
				sim._heal(owner, owner, "baiyin")
		"sp_j_take_rice":
			sim._frames.pop_back()
			Ledger.skill(sim, owner, f.effect)
			_rice_removed(sim, owner, id)
			if f.effect == MI:
				_replace_judge(sim, f, owner, id)
			else:
				sim._gain_hand(actor, id, BU)
		"sp_j_pick_peer", "sp_j_pick_id":
			var pick := peer if op.action == "sp_j_pick_peer" else id
			if pick in f.picked:
				f.picked.erase(pick)
			else:
				f.picked.append(pick)
		"sp_j_commit":
			sim._frames.pop_back()
			if f.effect == HONG:
				Ledger.skill(sim, actor, HONG)
				sim._hero_turn.b58_hong_targets = f.picked.duplicate()
			else:
				Ledger._park(sim, owner, RICE, f.picked, owner, YISHE)
		"sp_j_yishe":
			Ledger.skill(sim, actor, YISHE)
			sim._draw(actor, 2)
			f.step = "yishe_store"
