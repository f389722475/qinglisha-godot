extends RefCounted
## Native PC 225/226: the training queue, shared 仁区 and real seat/card transfers.

const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_native_divine_diplomacy"
const ASK := "pc_native_divine_diplomacy_choice"
const PLAY := "pc_native_divine_diplomacy_play"
const WU := "shen_wuling"
const YOU := "shen_youyi"
const TA := "shen_tamo"
const DING := "shen_dingzhou"
const ZHI := "shen_zhimeng"
const ANIMALS := {"tiger": "虎", "deer": "鹿", "bear": "熊", "monkey": "猿", "crane": "鹤"}
const REPOSITORY_LIMIT := 6


static func _frame(sim, owner: int, target: int, key: String, stage: String, fields := {}) -> void:
	var data := {"source": owner, "target": target, "effect": key, "step": stage}
	data.merge(fields, true)
	sim._new_frame(FRAME, data)


static func needs_reseat(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._lord):
		if sim._has_skill(actor, TA):
			return true
	return false


static func offer_reseat(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._lord):
		var p: Dictionary = sim._players[actor]
		if sim._has_skill(actor, TA) and not p.get("b41_reseat_seen", false):
			p.b41_reseat_seen = true
			var order: Array[int] = []
			for seat in sim._seat_count:
				order.append(seat)
			_frame(sim, actor, -1, TA, "tamo_choose", {"order": order, "original": order.duplicate(), "picked": -1})
			return true
	return false


static func _reseat(sim, f: Dictionary) -> void:
	var order: Array = f.order
	var anchor := order.find(0)
	var changed: Array[Dictionary] = []
	var map := {}
	# Logical clockwise order can move the local player, but their session
	# remains viewer 0. Rotate the new circle back to that perspective.
	for seat in sim._seat_count:
		var old := int(order[(anchor + seat) % int(sim._seat_count)])
		map[old] = seat
		changed.append(sim._players[old])
	sim._players.assign(changed)
	for seat in sim._seat_count:
		sim._players[seat].id = seat
	sim._lord = int(map[sim._lord])
	sim._active = int(map[sim._active])
	var actor := int(map[int(f.source)])
	Ledger.skill(sim, actor, TA)
	sim._emit("seats_reassigned", {"actor": actor, "map": map, "lord": sim._lord})


static func animal(sim, seat: int) -> String:
	var order: Array = sim._players[seat].get("b41_wuqin", [])
	return "" if order.is_empty() else String(order[0])


static func no_delayed(sim, seat: int) -> bool:
	return seat >= 0 and animal(sim, seat) == "deer"


static func _emit_animal(sim, seat: int, kind: String) -> void:
	sim._emit("skill_mark", {"actor": seat, "skill": WU, "mark": ANIMALS.get(kind, "五灵"), "amount": int(not kind.is_empty())})


static func _enter(sim, actor: int) -> void:
	var name := animal(sim, actor)
	_emit_animal(sim, actor, name)
	match name:
		"deer":
			sim._heal(actor, actor, WU)
			sim._native_move_begin()
			var rows: Array = sim._players[actor].judgment.duplicate()
			for card: Dictionary in rows:
				sim._remove_judgment(actor, int(card.id), WU, actor)
			sim._native_move_end()
		"crane":
			sim._draw(actor, 3)
		"monkey":
			if not _monkey_options(sim, actor).is_empty():
				_frame(sim, actor, -1, WU, "wuling_monkey")


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or sim._hero_turn.get("b41_animal_seen", false):
		return false
	sim._hero_turn.b41_animal_seen = true
	var order: Array = sim._players[actor].get("b41_wuqin", [])
	if order.is_empty():
		return false
	order.pop_front()
	var before: int = sim._frames.size()
	_enter(sim, actor)
	return sim._frames.size() > before


static func teacher_death(sim, actor: int) -> void:
	for p: Dictionary in sim._players:
		if p.get("b41_wuqin_teacher", -1) == actor or int(p.id) == actor:
			var has_training: bool = not p.get("b41_wuqin", []).is_empty()
			p.erase("b41_wuqin_teacher")
			p.erase("b41_wuqin")
			if has_training:
				_emit_animal(sim, int(p.id), "")


static func _monkey_options(sim, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for seat: int in Ledger.seats(sim, actor, false):
		for op: Dictionary in sim._zone_choices(seat, false, actor):
			if not String(op.action).begins_with("remove_"):
				continue
			op.label = "获得%s的【%s】" % [sim._hero_profile(sim._players[seat].hero).name, C.card_name(op.effective)]
			opts.append(op)
	return opts


static func tiger(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if owner < 0 or not sim._present(owner) or animal(sim, owner) != "tiger" or f.has("chain_from"):
		return
	for index in range(sim._frames.size() - 2, -1, -1):
		var row: Dictionary = sim._frames[index]
		if row.kind == "card":
			var targets: Array = sim._native_declared_targets(row)
			if int(row.source) == owner and f.effect == row.effect and targets.size() == 1 and int(targets[0]) == int(f.target):
				f.amount = int(f.get("amount", 1)) + 1
				Ledger.skill(sim, owner, WU)
			return


static func bear(sim, target: int, n: int) -> int:
	var p: Dictionary = sim._players[target]
	if n <= 0 or animal(sim, target) != "bear" or p.get("b41_bear_turn", -1) == sim._turn:
		return n
	p.b41_bear_turn = sim._turn
	Ledger.skill(sim, target, WU)
	return maxi(0, n - 1)


static func repository(sim) -> Array:
	return sim._v5_state.get("b41_renku", [])


static func _you_candidates(sim) -> Array:
	return sim._hero_turn.get("v4_discarded", []).filter(func(id: int) -> bool: return id in sim._discard)


static func discard_end(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, YOU) or sim._hero_turn.get("b41_you_seen", false):
		return false
	sim._hero_turn.b41_you_seen = true
	var ids := _you_candidates(sim)
	if ids.is_empty():
		return false
	_frame(sim, actor, actor, YOU, "youyi_park", {"ids": ids})
	return true


static func _reposit(sim, actor: int, ids: Array) -> void:
	var pile := repository(sim)
	Ledger.skill(sim, actor, YOU)
	for id: int in ids:
		if id in sim._discard:
			sim._discard.erase(id)
			pile.append(id)
			if pile.size() > REPOSITORY_LIMIT:
				sim._to_discard(int(pile.pop_front()), "", true)
	sim._v5_state.b41_renku = pile
	sim._emit("skill_mark", {"actor": actor, "skill": YOU, "mark": "仁", "amount": pile.size()})


static func _consume_ren(sim, actor: int) -> void:
	var pile := repository(sim)
	sim._hero_turn.used[YOU] = _phase(sim)
	Ledger.skill(sim, actor, YOU)
	var had_cards:=not pile.is_empty()
	while not pile.is_empty():
		sim._to_discard(int(pile.pop_front()), "", true)
	sim._emit("skill_mark", {"actor": actor, "skill": YOU, "mark": "仁", "amount": 0})
	if sim._native_batch05() and had_cards:sim.Ren5.departed(sim)
	for seat: int in Ledger.seats(sim, actor):
		sim._heal(actor, seat, YOU)


static func _board(sim, seat: int) -> Array[int]:
	var p: Dictionary = sim._players[seat]
	var result: Array[int] = []
	for slot: String in sim._equip_slots():
		if int(p[slot]) >= 0:
			result.append(int(p[slot]))
	for row: Dictionary in p.judgment:
		result.append(int(row.id))
	return result


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _wuling_uses(sim) -> int:
	return int(sim._hero_turn.get("b41_wu_count", 0)) if int(sim._hero_turn.get("b41_wu_phase", -1)) == _phase(sim) else 0


static func _dingzhou_spec(sim, actor: int) -> Dictionary:
	if not sim._present(actor) or not sim._has_skill(actor, DING) \
			or int(sim._hero_turn.used.get(DING, -1)) == _phase(sim):
		return {}
	var own := Ledger.he(sim, actor)
	var peers: Array[int] = []
	var exact := {}
	var minimum := own.size()
	var maximum := 0
	for seat: int in Ledger.seats(sim, actor, false):
		var count := _board(sim, seat).size()
		if count > 0 and count <= own.size():
			peers.append(seat)
			exact[seat] = count
			minimum = mini(minimum, count)
			maximum = maxi(maximum, count)
	if peers.is_empty():
		return {}
	var spec := MaterialEdit.make(own, minimum, maximum, peers)
	spec.exact_by_target = exact
	return spec


static func dingzhou_edit(sim, actor: int, d: Dictionary) -> Dictionary:
	if not sim._native_106_skill_cast_rules() or d.get("kind") != "play" or int(d.get("actor", -1)) != actor:
		return {}
	return _dingzhou_spec(sim, actor)


static func _dingzhou_option(spec: Dictionary, wire: String) -> Dictionary:
	var opt := MaterialEdit.checked_choice(spec, wire)
	if not opt.is_empty():
		opt.action = PLAY
		opt.skill = DING
		opt.effective = DING
	return opt


static func dingzhou_receipt(sim, actor: int, d: Dictionary, wire: String) -> Dictionary:
	return _dingzhou_option(dingzhou_edit(sim, actor, d), wire)


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, WU) and _wuling_uses(sim) < 2:
		for seat: int in Ledger.seats(sim, actor):
			if animal(sim, seat).is_empty():
				opts.append(sim._opt(PLAY, -1, seat, WU, WU))
	if sim._has_skill(actor, YOU) and not repository(sim).is_empty() and int(sim._hero_turn.used.get(YOU, -1)) != _phase(sim):
		opts.append(sim._opt(PLAY, -1, -1, YOU, YOU))
	if sim._native_106_skill_cast_rules():
		var spec := _dingzhou_spec(sim, actor)
		if not spec.is_empty():
			for seat: int in spec.targets:
				# Advertise the skill and one legal AI fallback per target. A
				# bare portrait/card choice does not spend or advance the turn.
				var ids: Array[int] = spec.cards.slice(0, int(spec.exact_by_target[seat]))
				opts.append(_dingzhou_option(spec, MaterialEdit.option_id(ids, seat)))
		return
	if sim._has_skill(actor, DING) and int(sim._hero_turn.used.get(DING, -1)) != _phase(sim):
		var own_cards := Ledger.he(sim, actor).size()
		for seat: int in Ledger.seats(sim, actor, false):
			var count := _board(sim, seat).size()
			if count > 0 and own_cards >= count:
				opts.append(sim._opt(PLAY, -1, seat, DING, DING))


static func play(sim, actor: int, op: Dictionary) -> void:
	var peer := int(op.target)
	match String(op.skill):
		WU:
			_frame(sim, actor, peer, WU, "wuling_order", {"order": []})
		YOU:
			_consume_ren(sim, actor)
		DING:
			if sim._native_106_skill_cast_rules():
				_exchange_field(sim, actor, peer, op.materials)
			else:
				_frame(sim, actor, peer, DING, "dingzhou_pay", {"picked": [], "count": _board(sim, peer).size()})


static func _exchange_field(sim, actor: int, seat: int, outgoing: Array) -> void:
	var incoming := _board(sim, seat)
	sim._hero_turn.used[DING] = _phase(sim)
	Ledger.skill(sim, actor, DING)
	var heal_a := false
	var heal_b := false
	sim._native_move_begin()
	for id: int in outgoing:
		heal_a = sim._take(actor, id, id not in sim._players[actor].hand) or heal_a
	sim._gain_hand_many(seat, outgoing, DING)
	for id: int in incoming:
		if sim._detach_judgment(seat, id).is_empty():
			heal_b = sim._take(seat, id, true) or heal_b
	sim._gain_hand_many(actor, incoming, DING)
	sim._native_move_end()
	sim._emit("skill_given", {"actor": actor, "target": seat, "skill": DING, "amount": outgoing.size()})
	sim._emit("skill_taken", {"actor": actor, "target": seat, "skill": DING, "amount": incoming.size(),
		"materials": incoming.map(func(id: int) -> Dictionary: return sim._public_card(id))})
	if heal_a:
		sim._heal(actor, actor, "baiyin")
	if heal_b:
		sim._heal(seat, seat, "baiyin")
	CV.after_gain(sim, actor, incoming.size())
	CV.after_gain(sim, seat, outgoing.size())


static func turn_end(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, ZHI) or sim._hero_turn.get("b41_zhi_seen", false):
		return false
	sim._hero_turn.b41_zhi_seen = true
	_frame(sim, actor, -1, ZHI, "zhimeng_peer")
	return true


static func _split(sim, actor: int, peer: int) -> void:
	var left: Array = sim._players[actor].hand.duplicate()
	var right: Array = sim._players[peer].hand.duplicate()
	var cards := left + right
	sim._rng.shuffle(cards)
	var count := ceili(cards.size() / 2.0)
	var take_left := cards.slice(0, count).filter(func(id: int) -> bool: return id in right)
	var take_right := cards.slice(count).filter(func(id: int) -> bool: return id in left)
	sim._native_move_begin()
	for id: int in take_left:
		sim._take(peer, id)
	for id: int in take_right:
		sim._take(actor, id)
	sim._gain_hand_many(actor, take_left, ZHI)
	sim._gain_hand_many(peer, take_right, ZHI)
	sim._native_move_end()
	sim._emit("hands_redistributed", {"actor": actor, "target": peer, "skill": ZHI,
		"source_count": count, "target_count": cards.size() - count})
	CV.after_gain(sim, actor, take_left.size())
	CV.after_gain(sim, peer, take_right.size())


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"tamo_choose":
			for seat: int in f.order:
				if seat != sim._lord:
					var o: Dictionary = Ledger.op(sim, f, "choose_peer", -1, seat)
					o.label = "%s第%d席 · %s" % ["已选 " if int(f.picked) == seat else "", f.order.find(seat) + 1, sim._hero_profile(sim._players[seat].hero).name]
					opts.append(o)
			if f.order != f.original:
				var commit: Dictionary = Ledger.op(sim, f, "commit")
				commit.label = "应用新座次"
				opts.append(commit)
		"wuling_order":
			for key: String in ANIMALS:
				if key not in f.order:
					var o: Dictionary = sim._opt("wuling_choose", -1, int(f.target), key, WU)
					o.label = ANIMALS[key] + "戏"
					opts.append(o)
		"wuling_monkey":
			opts = _monkey_options(sim, owner)
			optional = false
		"youyi_park":
			opts.append(Ledger.op(sim, f, "invoke"))
		"dingzhou_pay":
			opts = Ledger._select(sim, f, Ledger.he(sim, owner).filter(func(id: int) -> bool: return id not in f.picked))
		"zhimeng_peer":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, owner, false).filter(func(seat: int) -> bool:
				return not sim._players[owner].hand.is_empty() or not sim._players[seat].hand.is_empty()))
	Ledger.ask(sim, f, owner, opts, optional, ASK)
	if not sim._choice.is_empty():
		match String(f.step):
			"tamo_choose":
				sim._choice.seat_plan = f.order.duplicate()
				sim._choice.selected_target = f.picked
			"wuling_order":
				sim._choice.training = f.order.map(func(key: String) -> String: return ANIMALS[key])
			"dingzhou_pay":
				sim._choice.amount = f.count
				sim._choice.selected_count = f.picked.size()
			"youyi_park":
				sim._choice.amount = f.ids.size()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var target := int(f.target)
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"tamo_choose":
			if op.action == "commit":
				sim._frames.pop_back()
				_reseat(sim, f)
			elif int(f.picked) < 0:
				f.picked = int(op.target)
			else:
				var a: int = f.order.find(int(f.picked))
				var b: int = f.order.find(int(op.target))
				var swap: int = f.order[b]
				f.order[b] = f.order[a]
				f.order[a] = swap
				f.picked = -1
		"wuling_order":
			f.order.append(String(op.effective))
			if f.order.size() == ANIMALS.size():
				sim._frames.pop_back()
				sim._hero_turn.b41_wu_count = _wuling_uses(sim) + 1
				sim._hero_turn.b41_wu_phase = _phase(sim)
				sim._players[target].b41_wuqin = f.order
				sim._players[target].b41_wuqin_teacher = actor
				Ledger.skill(sim, actor, WU)
				_enter(sim, target)
		"wuling_monkey":
			sim._frames.pop_back()
			sim._snatch_card(actor, int(op.target), op, WU)
		"youyi_park":
			sim._frames.pop_back()
			_reposit(sim, actor, f.ids)
		"dingzhou_pay":
			f.picked.append(int(op.card))
			if f.picked.size() == int(f.count):
				sim._frames.pop_back()
				_exchange_field(sim, actor, target, f.picked)
		"zhimeng_peer":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, ZHI)
			_split(sim, actor, int(op.target))
