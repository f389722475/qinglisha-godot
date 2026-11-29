extends RefCounted
## 823/824. PC gs_specialSpell 1365–1370; mode 15/16 has no GongLi partners.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Equip := preload("res://rules/pc_native_sp_foundry_rules.gd")
const Loss := preload("res://rules/pc_card_variant_rules.gd")
const MAN := "you_manjuan"
const YANG := "you_yangming"
const YAN := "you_yance"
const FANG := "you_fangqiu"
const GONG_PANG := "you_gongli_pangtong"
const GONG_GE := "you_gongli_zhugeliang"
const FRAME := "b86_counsel"
const ASK := "pc_native_you_counsel_choice"
const TOKENS := {"basic": "基本", "trick": "锦囊", "equip": "装备", "red": "红色", "black": "黑色"}


static func _row(seat: int, key: String, step_name: String, fields := {}) -> Dictionary:
	var f := {"source": seat, "target": -1, "effect": key, "step": step_name}
	f.merge(fields, true)
	return f


static func _later(sim, f: Dictionary) -> void:
	var q: Array = sim._v5_state.get("b86_queue", [])
	q.append(f)
	sim._v5_state.b86_queue = q


static func gain(sim, seat: int, ids: Array, source: String) -> void:
	if (ids.size() > 1 and source != MAN and sim._has_skill(seat, MAN)
			and (int(sim._players[seat].get("b86_round", -1)) != sim._round or int(sim._players[seat].get("b86_used", 0)) < 5)):
		_later(sim, _row(seat, MAN, "top", {"gained": ids.duplicate(), "picks": []}))


static func _color(suit: String) -> String:
	return "" if suit not in C.SUITS else "red" if C.is_red(suit) else "black"


static func _event_color(event: Dictionary) -> String:
	var colors: Array[String] = []
	var faces: Array = [event.shown] if event.has("shown") else event.get("materials", [])
	for face: Variant in faces:
		if face is Dictionary:
			var color := _color(String(face.get("suit", "")))
			if color not in colors:
				colors.append(color)
	return colors[0] if colors.size() == 1 else ""


static func _settle(sim, seat: int, complete: bool, queue := true) -> void:
	var owner: Dictionary = sim._players[seat]
	var plan: Dictionary = owner.get("b86_plan", {})
	if plan.is_empty():
		return
	owner.erase("b86_plan")
	var n := int(plan.hits)
	var length: int = plan.values_list.size()
	var bonus := int(bool(plan.get("public", false)) and complete)
	var f := _row(seat, YAN, "settle", {"hits": n, "length": length, "bonus": bonus, "style": plan.style})
	if queue:
		_later(sim, f)
	else:
		sim._new_frame(FRAME, f)


static func observe(sim, kind: String, event: Dictionary) -> void:
	var name := String(event.get("card", ""))
	if kind != "use" and not (kind == "respond" and name in ["tao", "shan", "wuxie", "jiu"]):
		return
	for p: Dictionary in sim._players:
		var plan: Dictionary = p.get("b86_plan", {})
		if not p.alive or plan.is_empty():
			continue
		var i := int(plan.index)
		var value := _event_color(event) if plan.style == "color" else Equip.bucket(name)
		var hit: bool = value == plan.values_list[i]
		plan.index = i + 1
		if hit:
			plan.hits = int(plan.hits) + 1
			if plan.hits <= 5:
				_later(sim, _row(int(p.id), YAN, "hit_draw"))
		if plan.index == plan.values_list.size():
			_settle(sim, int(p.id), true)


static func flush(sim) -> bool:
	var q: Array = sim._v5_state.get("b86_queue", [])
	while not q.is_empty():
		var row: Dictionary = q.pop_front()
		var seat := int(row.source)
		if not sim._present(seat):
			continue
		if row.effect == MAN:
			var p: Dictionary = sim._players[seat]
			if (not sim._has_skill(seat, MAN) or (int(p.get("b86_round", -1)) == sim._round and int(p.get("b86_used", 0)) >= 5)
					or not row.gained.any(func(id: int) -> bool: return id in p.hand)):
				continue
		sim._new_frame(FRAME, row)
		return true
	return false


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func hand_leaves(sim, seat: int) -> void:
	if seat != sim._active or sim._phase != "play" or not sim._has_skill(seat, YANG):
		return
	var p: Dictionary = sim._players[seat]
	if int(p.get("b86_loss_epoch", -1)) != _epoch(sim):
		p.b86_loss_epoch = _epoch(sim)
		p.b86_loss = 0
	p.b86_loss += 1


static func discarded(sim, id: int) -> void:
	if sim._active < 0:
		return
	var state: Dictionary = sim._v5_state
	if int(state.get("b86_discard_turn", -1)) != sim._turn:
		state.b86_discard_turn = sim._turn
		state.b86_suits = []
	var suit := String(sim._cards[id].suit)
	if suit in C.SUITS and suit not in state.b86_suits:
		state.b86_suits.append(suit)


static func wants_end(sim, seat: int) -> bool:
	var p: Dictionary = sim._players[seat]
	return (sim._present(seat) and sim._has_skill(seat, YANG) and int(p.get("b86_loss_epoch", -1)) == _epoch(sim)
		and int(p.get("b86_loss", 0)) >= 3 and int(sim._v5_state.get("b86_discard_turn", -1)) == sim._turn
		and not sim._v5_state.get("b86_suits", []).is_empty() and int(p.get("b86_yang_seen", -1)) != _epoch(sim))


static func end_play(sim, seat: int) -> bool:
	if not wants_end(sim, seat):
		return false
	sim._players[seat].b86_yang_seen = _epoch(sim)
	sim._new_frame(FRAME, _row(seat, YANG, "yang_offer"))
	return true


static func round_open(sim) -> bool:
	if sim._round != 1:
		return false
	for seat: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[seat]
		if sim._has_skill(seat, YAN) and not p.get("b86_first", false):
			p.b86_first = true
			sim._new_frame(FRAME, _row(seat, YAN, "offer"))
			return true
	return false


static func prepare(sim, seat: int) -> bool:
	var p: Dictionary = sim._players[seat]
	if (not sim._present(seat) or not sim._has_skill(seat, YAN) or int(p.get("b86_yan_round", -1)) == sim._round
			or int(p.get("b86_prepare", -1)) == sim._turn):
		return false
	p.b86_prepare = sim._turn
	sim._new_frame(FRAME, _row(seat, YAN, "offer"))
	return true


static func project(sim, seat: int, viewer: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[seat]
	var plan: Dictionary = p.get("b86_plan", {})
	if sim._has_skill(seat, YAN):
		state.yance_count = int(p.get("b86_n", 3))
		state.fangqiu_used = bool(p.get("b86_revealed", false))
	if not plan.is_empty():
		state.yance = {"style": plan.style, "index": plan.index, "hits": plan.hits, "total": plan.values_list.size()}
		if bool(plan.get("public", false)) or seat == viewer:
			state.yance.prediction = plan.values_list.duplicate()


static func _op(sim, f: Dictionary, act: String, label: String, value := "", id := -1, target := -1) -> Dictionary:
	var row := Ledger.op(sim, f, act, id, target)
	row.label = label
	row.direct_material = id >= 0
	if not value.is_empty():
		row.value = value
		row.id += ":" + value
	return row


static func _ask(sim, f: Dictionary, rows: Array[Dictionary], hint: String, optional := false) -> void:
	Ledger.ask(sim, f, int(f.source), rows, optional, ASK)
	sim._choice.hint = hint


static func _gain_matching(sim, seat: int, key: String, number: int) -> void:
	var pool: Array[int] = []
	for id: int in sim._deck:
		var c: Dictionary = sim._cards[id]
		if _color(String(c.suit)) == key or Equip.bucket(String(c.type)) == key:
			pool.append(id)
	var acquired: Array[int] = []
	for i in mini(number, pool.size()):
		var at: int = sim._rng.pick(pool.size())
		var id: int = pool.pop_at(at)
		sim._deck.erase(id)
		acquired.append(id)
	sim._gain_hand_many(seat, acquired, YAN)


static func _put(sim, f: Dictionary) -> void:
	var seat := int(f.source)
	var p: Dictionary = sim._players[seat]
	var picks: Array = f.picks.filter(func(id: int) -> bool: return id in p.hand)
	sim._frames.pop_back()
	if picks.is_empty():
		return
	if int(p.get("b86_round", -1)) != sim._round:
		p.b86_round = sim._round
		p.b86_used = 0
	p.b86_used += 1
	Ledger.skill(sim, seat, MAN)
	var reward: Array[int] = []
	sim._native_move_begin()
	for id: int in picks:
		sim._take(seat, id)
	for at in range(picks.size() - 1, -1, -1):
		sim._deck.push_front(picks[at])
	sim._native_move_end()
	for id: int in picks:
		if reward.size() == 5:
			break
		var kind := Equip.bucket(String(sim._cards[id].type))
		var pool: Array = sim._discard.filter(func(c: int) -> bool: return Equip.bucket(String(sim._cards[c].type)) != kind)
		if not pool.is_empty():
			var found: int = pool[sim._rng.pick(pool.size())]
			sim._discard.erase(found)
			reward.append(found)
	sim._gain_hand_many(seat, reward, MAN)


static func _release_yang(sim, seat: int) -> void:
	var held := Ledger.pile(sim, seat, YANG)
	while not held.is_empty():
		sim._to_discard(int(held.pop_front()))


static func _printed(sim, f: Dictionary) -> Array[Dictionary]:
	var seat := int(f.source)
	var rows: Array[Dictionary] = []
	for id: int in Ledger.pile(sim, seat, YANG):
		if sim._cards[id].suit in f.spent or sim._native_no_more_uses(seat):
			continue
		for offered: Dictionary in sim._play_options(seat, -1, "", id, false):
			var option := offered.duplicate(true)
			option.action = "yang_use"
			option.direct_material = true
			var names: Array[String] = []
			for peer: int in option.get("targets", [option.target]):
				if peer >= 0:
					names.append(String(sim._hero_profile(sim._players[peer].hero).name))
			if int(option.get("collateral_victim", -1)) >= 0:
				names.append(String(sim._hero_profile(sim._players[int(option.collateral_victim)].hero).name))
			option.label = "使用【%s】%s" % [C.card_name(String(option.effective)), " → " + "、".join(names) if not names.is_empty() else ""]
			rows.append(option)
	return rows


static func _finish_score(sim, f: Dictionary) -> void:
	var seat := int(f.source)
	var p: Dictionary = sim._players[seat]
	sim._frames.pop_back()
	if f.hits == f.length:
		p.b86_n = mini(7, int(p.get("b86_n", 3)) + 1 + int(f.bonus))
		if f.bonus > 0 and f.length > 3:
			p.b86_revealed = false
		var drawn: Array[int] = []
		sim._draw(seat, 2 + int(f.bonus), drawn, YAN)


static func step(sim, f: Dictionary) -> void:
	var seat := int(f.source)
	var p: Dictionary = sim._players[seat]
	if not sim._present(seat):
		sim._frames.pop_back()
		if f.effect == YANG:
			_release_yang(sim, seat)
		return
	var opts: Array[Dictionary] = []
	match f.step:
		"top":
			for id: int in f.gained:
				if id in p.hand and id not in f.picks:
					opts.append(_op(sim, f, "man_pick", "第%d张 · %s" % [f.picks.size() + 1, C.card_name(String(sim._cards[id].type))], "", id))
			if not f.picks.is_empty():
				opts.append(_op(sim, f, "man_done", "按选择顺序放回牌堆顶"))
			_ask(sim, f, opts, "漫卷 · 选取刚获得的牌，先选者在最上方", true)
		"yang_offer":
			opts.append(_op(sim, f, "yang_begin", "发动养名"))
			_ask(sim, f, opts, "养名 · 本阶段失去至少三张手牌", true)
		"yang_use":
			opts = _printed(sim, f)
			if opts.is_empty():
				sim._frames.pop_back()
				_release_yang(sim, seat)
				return
			_ask(sim, f, opts, "养名 · 可依次使用不同花色的牌，取消则弃置余牌", true)
			sim._choice.materials = Ledger.pile(sim, seat, YANG).map(func(id: int) -> Dictionary: return sim._public_card(id))
		"offer":
			opts.append(_op(sim, f, "yan_trick", "从牌堆中随机获得一张锦囊"))
			if int(p.get("b86_n", 3)) > 0:
				opts.append(_op(sim, f, "yan_begin", "执行卧龙演策"))
			_ask(sim, f, opts, "演策 · 每轮限一次", true)
		"style", "reward", "predict":
			var style: bool = f.step == "style"
			var values := (["color", "category"] if style else ["red", "black"] if f.style == "color" else ["basic", "trick", "equip"])
			for token: String in values:
				opts.append(_op(sim, f, "yan_token", ("颜色" if token == "color" else "类别") if style else TOKENS[token], token))
			_ask(sim, f, opts, "选择预测方式" if style else ("选择获得牌的条件" if f.step == "reward" else "预测第%d/%d张" % [f.values_list.size() + 1, f.n]))
		"declare":
			if int(p.get("b86_n", 3)) <= 0:
				sim._frames.pop_back()
			else:
				f.n = int(p.get("b86_n", 3))
				f.values_list = []
				f.step = "style"
		"public":
			opts.append(_op(sim, f, "yan_public", "发动方遒：公布本次预测"))
			_ask(sim, f, opts, "方遒 · 公布预案会同时增加奖惩", true)
		"settle_end":
			_finish_score(sim, f)
		"hit_draw":
			sim._frames.pop_back()
			var drawn: Array[int] = []
			sim._draw(seat, 1, drawn, YAN)
		"settle":
			sim._emit("you_yance_result", {"actor": seat, "correct": f.hits, "total": f.length, "bonus": f.bonus})
			if f.hits * 2 < f.length:
				f.step = "pay"
				f.left = 2 + int(f.bonus)
				if f.hits == 0:
					p.b86_n = maxi(0, int(p.get("b86_n", 3)) - 1 - int(f.bonus))
					Loss.lose_hp(sim, seat, 1 + int(f.bonus), YAN)
			else:
				f.step = "reward"
		"pay":
			if f.left > 0:
				for id: int in sim._native_sp_discard_cards(seat, Ledger.he(sim, seat)):
					opts.append(_op(sim, f, "yan_drop", C.card_name(String(sim._cards[id].type)), "", id))
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_ask(sim, f, opts, "演策 · 弃置%d张牌" % f.left)
		_:
			sim._frames.pop_back()


static func apply(sim, seat: int, op: Dictionary, f: Dictionary) -> void:
	var p: Dictionary = sim._players[seat]
	match String(op.action):
		"man_pick":
			f.picks.append(int(op.card))
		"man_done":
			_put(sim, f)
		"yang_begin":
			Ledger.skill(sim, seat, YANG)
			var ids: Array[int] = []
			for i in sim._v5_state.b86_suits.size():
				var id: int = sim._pop_draw()
				if id < 0:
					break
				ids.append(id)
			Ledger._assign(sim, seat, YANG, ids)
			if not ids.is_empty():
				sim._emit("cards_revealed", {"actor": seat, "skill": YANG, "cards": ids.map(func(id: int) -> Dictionary: return sim._public_card(id))})
			f.spent = []
			f.step = "yang_use"
		"yang_use":
			var id := int(op.card)
			Ledger.pile(sim, seat, YANG).erase(id)
			f.spent.append(String(sim._cards[id].suit))
			sim._ordering.append(id)
			sim._play_card(seat, int(op.target), id, String(op.effective), String(op.skill), int(op.get("collateral_victim", -1)), false, op.get("targets", []), false, true, true)
		"yan_trick", "yan_begin":
			p.b86_yan_round = sim._round
			Ledger.skill(sim, seat, YAN)
			if op.action == "yan_trick":
				sim._frames.pop_back()
				_gain_matching(sim, seat, "trick", 1)
			else:
				f.step = "declare"
				_settle(sim, seat, false, false)
		"yan_token":
			if f.step == "style":
				f.style = String(op.value)
				f.step = "predict"
			elif f.step == "reward":
				f.step = "settle_end"
				_gain_matching(sim, seat, String(op.value), 1 + int(f.bonus))
			else:
				f.values_list.append(String(op.value))
				if f.values_list.size() >= f.n:
					p.b86_plan = {"style": f.style, "index": 0, "hits": 0, "values_list": f.values_list.duplicate(), "public": false}
					if sim._has_skill(seat, FANG) and not p.get("b86_revealed", false):
						f.step = "public"
					else:
						sim._frames.pop_back()
		"yan_public":
			p.b86_revealed = true
			p.b86_plan.public = true
			Ledger.skill(sim, seat, FANG)
			sim._emit("you_yance_reveal", {"actor": seat, "style": f.style, "prediction": f.values_list.duplicate()})
			sim._frames.pop_back()
		"yan_drop":
			f.left -= 1
			sim._discard_held(seat, int(op.card), YAN)
		_:
			sim._frames.pop_back()
			if f.effect == YANG:
				_release_yang(sim, seat)
