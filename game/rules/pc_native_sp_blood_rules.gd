extends RefCounted
## PC SP HP/awakening windows: real heals, damage, judgments and turn counters.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Awake := preload("res://rules/pc_native_divine_awakening_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")

const FRAME := "pc_native_sp_blood"
const ASK := "pc_native_sp_blood_choice"
const PLAY := "pc_native_sp_blood_play"
const LIANG := "sp_liangzhu"
const FAN := "sp_fanxiang"
const GONG := "sp_gongao"
const JU := "sp_juyi"
const ZHONG := "sp_weizhong"
const ZHEN := "sp_zhendu"
const QI := "sp_qiluan"
const ZHU := "sp_zhuhai"
const QIAN := "sp_qianxin"
const JIAN := "sp_jianyan"
const XIAN := "sp_xianfu"
const CHOU := "sp_chouce"
const CHOU_JUDGE := "pc_native_sp_chouce_judge"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _start(sim, actor: int, skill: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": skill, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, target := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, target)
	op.label = label
	return op


static func _card(sim, f: Dictionary, action: String, id: int) -> Dictionary:
	var card: Dictionary = sim._public_card(id)
	var op := _op(sim, f, action, "选 %s%s %s" % [C.SUITS.get(card.suit, ""), C.RANKS[int(card.rank)], C.card_name(card.type, card.get("nature", ""))], id)
	op.direct_material = true
	return op


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func setup(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[actor]
		if not p.has("b56_xianfu_peer") and sim._has_skill(actor, XIAN) and not Ledger.seats(sim, actor, false).is_empty():
			_start(sim, actor, XIAN, "xian_peer")
			return true
	return false


static func _queue(sim, kind: String, owner: int, peer: int, amount := 0) -> void:
	var queue: Array = sim._v5_state.get("b56_blood_queue", [])
	queue.append([kind, owner, peer, amount])
	sim._v5_state.b56_blood_queue = queue


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind == "damage":
		var source := int(event.get("actor", -1))
		if source >= 0 and int(event.get("amount", 0)) > 0:
			sim._players[source].b56_dealt_turn = sim._turn
		return
	if kind == "max_hp":
		var seat := int(event.get("target", event.get("actor", -1)))
		if seat >= 0 and int(event.get("amount", 0)) != 0 and sim._present(seat) and sim._has_skill(seat, ZHONG):
			_queue(sim, "weizhong", seat, -1)
		return
	if kind != "heal" or int(event.get("amount", 0)) <= 0:
		return
	var target := int(event.target)
	for seat: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[seat]
		if int(p.get("b56_xianfu_peer", -1)) == target and sim._has_skill(seat, XIAN) and sim._can_recover(seat):
			_queue(sim, "xian_heal", seat, target, int(event.amount))
		if target == sim._active and sim._phase in ["play", "play_end"] and sim._has_skill(seat, LIANG):
			_queue(sim, "liang", seat, target)


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b56_blood_queue", [])
	while not queue.is_empty():
		var rec: Array = queue.pop_front()
		var owner := int(rec[1])
		var peer := int(rec[2])
		if not sim._present(owner):
			continue
		match String(rec[0]):
			"weizhong":
				Ledger.skill(sim, owner, ZHONG)
				sim._draw(owner, 1)
				return true
			"xian_heal":
				if sim._can_recover(owner):
					Ledger.skill(sim, owner, XIAN)
					sim._heal(-1, owner, XIAN, int(rec[3]))
					return true
			"liang":
				_start(sim, owner, LIANG, "liang_pick", {"target": peer})
				return true
	return false


static func lost_skill(sim, actor: int, key: String) -> bool:
	return key == LIANG and sim._players[actor].get("b56_fan_used", false)


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, FAN) and not p.get("b56_fan_used", false):
		var eligible := false
		for seat: int in p.get("b56_liang_gifts", []):
			eligible = eligible or sim._can_recover(seat)
		if Awake.condition(sim, actor, FAN, eligible):
			p.b56_fan_used = true
			Ledger.skill(sim, actor, FAN)
			Awake.max_hp(sim, actor, 1, FAN)
			sim._heal(actor, actor, FAN)
			sim._emit("skill_lost", {"actor": actor, "skills": [LIANG], "reason": FAN})
			Turn.add_skill(sim, actor, "xiaoji", FAN)
			return true
	if sim._has_skill(actor, JU) and not p.get("b56_ju_used", false):
		if Awake.condition(sim, actor, JU, sim._can_recover(actor) and int(p.max_hp) > Ledger.seats(sim, actor).size()):
			p.b56_ju_used = true
			Ledger.skill(sim, actor, JU)
			sim._draw(actor, maxi(0, int(p.max_hp) - p.hand.size()))
			Turn.add_skill(sim, actor, "benghuai", JU)
			Turn.add_skill(sim, actor, ZHONG, JU)
			return true
	return false


static func death(sim, source: int, target: int) -> void:
	if source >= 0 and source != target and sim._present(source):
		var p: Dictionary = sim._players[source]
		p.b56_kills = 1 + (int(p.get("b56_kills", 0)) if int(p.get("b56_kill_turn", -1)) == sim._turn else 0)
		p.b56_kill_turn = sim._turn
	for actor: int in Ledger.seats(sim, sim._active):
		if sim._has_skill(actor, GONG):
			Ledger.skill(sim, actor, GONG)
			Awake.max_hp(sim, actor, 1, GONG)
			sim._heal(actor, actor, GONG)


static func play_open(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var ref: Dictionary = sim._hero_turn.get("b56_zhen_cursor", {})
	var pos := int(ref.get("next", 1)) if int(ref.get("epoch", -1)) == _epoch(sim) else 1
	while pos < sim._seat_count:
		var owner: int = sim._seat_offset(actor, pos)
		pos += 1
		sim._hero_turn.b56_zhen_cursor = {"epoch": _epoch(sim), "next": pos}
		if sim._present(owner) and sim._has_skill(owner, ZHEN) and not sim._players[owner].hand.is_empty():
			_start(sim, owner, ZHEN, "zhen_pay", {"target": actor})
			return true
	return false


static func offer_end(sim, actor: int) -> bool:
	if not sim._present(actor) or int(sim._players[actor].get("b56_dealt_turn", -1)) != sim._turn:
		return false
	var cursor := int(sim._hero_turn.get("b56_zhu_cursor", 1))
	while cursor < sim._seat_count:
		var owner: int = sim._seat_offset(actor, cursor)
		cursor += 1
		sim._hero_turn.b56_zhu_cursor = cursor
		if (sim._present(owner) and sim._has_skill(owner, ZHU)
				and sim._native_target_allowed(owner, actor, "sha") and not sim._native_blocked_target(actor, "sha")
				and not sim._native_sha_forbidden(owner) and not sim._native_sp_timed_sha_options(owner, actor).is_empty()):
			_start(sim, owner, ZHU, "zhu_sha", {"target": actor})
			return true
	return false


static func turn_end(sim, actor: int) -> bool:
	var cursor := int(sim._hero_turn.get("b56_qi_cursor", 0))
	while cursor < sim._seat_count:
		var owner: int = sim._seat_offset(actor, cursor)
		cursor += 1
		sim._hero_turn.b56_qi_cursor = cursor
		var p: Dictionary = sim._players[owner]
		if sim._present(owner) and sim._has_skill(owner, QI) and int(p.get("b56_kill_turn", -1)) == sim._turn and int(p.get("b56_kills", 0)) > 0:
			Ledger.skill(sim, owner, QI)
			sim._draw(owner, int(p.b56_kills) * 3)
			return true
	return false


static func after_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var target := int(f.target)
	if (source >= 0 and sim._present(source) and not f.get("b56_qian_seen", false)
			and not sim._players[source].get("b56_qian_used", false) and sim._has_skill(source, QIAN)
			and Awake.condition(sim, source, QIAN, sim._can_recover(source))):
		f.b56_qian_seen = true
		sim._players[source].b56_qian_used = true
		Ledger.skill(sim, source, QIAN)
		Awake.max_hp(sim, source, -1, QIAN)
		if sim._present(source):
			Turn.add_skill(sim, source, JIAN, QIAN)
		return true
	if not sim._present(target):
		return false
	var amount := int(f.get("amount", 1))
	var cursor := int(f.get("b56_xian_dealt", 0))
	while cursor < sim._seat_count:
		var owner: int = sim._seat_offset(sim._active, cursor)
		cursor += 1
		f.b56_xian_dealt = cursor
		if sim._present(owner) and int(sim._players[owner].get("b56_xianfu_peer", -1)) == target and sim._has_skill(owner, XIAN):
			Ledger.skill(sim, owner, XIAN)
			sim._new_frame("damage", {"source": -1, "target": owner, "effect": XIAN, "material": -1, "amount": amount})
			return true
	var asked := int(f.get("b56_chou_count", 0))
	if asked < amount and sim._has_skill(target, CHOU) and (not sim._deck.is_empty() or not sim._discard.is_empty()):
		f.b56_chou_count = asked + 1
		_start(sim, target, CHOU, "chou_offer")
		return true
	return false


static func _male(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor).filter(func(seat: int) -> bool: return sim._visible_sex(seat) == 0)


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, JIAN) and int(sim._hero_turn.used.get(JIAN, -1)) != _epoch(sim)
			and (not sim._deck.is_empty() or not sim._discard.is_empty()) and not _male(sim, actor).is_empty()):
		var op: Dictionary = sim._opt(PLAY, -1, -1, JIAN, JIAN)
		op.label = "荐言 · 搜索一种类别或颜色的牌"
		options.append(op)


static func begin_play(sim, actor: int) -> void:
	_start(sim, actor, JIAN, "jian_form")


static func judged(sim, f: Dictionary, actor: int, card: int, taken: bool) -> void:
	if card < 0:
		sim._frames.pop_back()
		return
	var suit: String = Wu.suit(sim, actor, card, true, true)
	sim._emit("judge", {"actor": actor, "effect": CHOU, "shown": Wu.face(sim, actor, card, true)})
	if not taken:
		sim._to_discard(card, suit, true)
	f.step = "chou_red" if C.is_red(suit) else "chou_black"


static func _match(sim, id: int, key: String) -> bool:
	var face: Dictionary = sim._cards[id]
	if key in ["red", "black"]:
		return C.is_red(face.suit) == (key == "red")
	var group: String = C.definition(face.type).kind
	if key == "equip":
		return group in sim._equip_slots()
	if key == "trick":
		return group in ["trick", "delayed"]
	return group == key


static func _search_cards(sim, f: Dictionary, owner: int, key: String) -> void:
	var faces: Array[Dictionary] = []
	var cards: Array[int] = []
	f.winner = -1
	while true:
		var id: int = sim._pop_draw()
		if id < 0:
			break
		sim._ordering.append(id)
		cards.append(id)
		faces.append(sim._public_card(id))
		if _match(sim, id, key):
			f.winner = id
			break
	sim._emit("show_cards", {"actor": owner, "skill": JIAN, "cards": faces})
	for id: int in cards:
		if id != int(f.winner):
			sim._discard_ordered(id, false)
	if int(f.winner) >= 0:
		f.step = "jian_recipient"
	else:
		sim._frames.pop_back()


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if not sim._present(actor) or (target >= 0 and not sim._present(target) and f.step != "liang_pick"):
		if f.has("winner") and int(f.winner) >= 0:
			sim._discard_ordered(int(f.winner), false)
		sim._frames.pop_back()
		return
	var out: Array[Dictionary] = []
	match String(f.step):
		"xian_peer":
			for seat: int in Ledger.seats(sim, actor, false):
				out.append(_op(sim, f, "sp_b_xian", _name(sim, seat), -1, seat))
			_ask(sim, f, actor, out, false, "先辅：指定一个角色，跟随其所受伤害和回复")
		"liang_pick":
			out.append(_op(sim, f, "sp_b_liang_self", "自己摸一张牌", -1, actor))
			if sim._present(target):
				out.append(_op(sim, f, "sp_b_liang_peer", "令其摸两张牌", -1, target))
			_ask(sim, f, actor, out, true, "良助：" + _name(sim, target) + "在其出牌阶段回复了体力")
		"zhen_pay":
			for id: int in sim._players[actor].hand:
				out.append(_card(sim, f, "sp_b_zhen", id))
			_ask(sim, f, actor, out, true, "鸩毒：弃一张手牌令其视为用酒，再造成一点伤害")
		"zhen_damage":
			sim._frames.pop_back()
			sim._new_frame("damage", {"source": actor, "target": target, "effect": ZHEN, "material": -1, "amount": 1})
		"zhu_sha":
			for opt: Dictionary in sim._native_sp_timed_sha_options(actor, target):
				out.append(opt)
			_ask(sim, f, actor, out, true, "诛害：可对该角色使用一张不受距离限制的杀")
		"jian_form":
			for key: String in ["basic", "trick", "equip", "red", "black"]:
				var op := _op(sim, f, "sp_b_jian_" + key, {"basic":"基本牌", "trick":"锦囊牌", "equip":"装备牌", "red":"红色牌", "black":"黑色牌"}[key])
				out.append(op)
			_ask(sim, f, actor, out, true, "荐言：选牌的类别或颜色")
		"jian_recipient":
			for seat: int in _male(sim, actor):
				out.append(_op(sim, f, "sp_b_jian_give", _name(sim, seat), -1, seat))
			if out.is_empty():
				sim._discard_ordered(int(f.winner), false)
			_ask(sim, f, actor, out, false, "荐言：令一名男性角色获得 " + C.card_name(sim._cards[int(f.winner)].type))
		"chou_offer":
			out.append(_op(sim, f, "sp_b_chou", "进行判定"))
			_ask(sim, f, actor, out, true, "筹策：是否判定？")
		"chou_red", "chou_black":
			for seat: int in Ledger.seats(sim, actor):
				if f.step == "chou_black" and sim._zone_choices(seat, true, actor).is_empty():
					continue
				out.append(_op(sim, f, "sp_b_chou_peer", _name(sim, seat), -1, seat))
			_ask(sim, f, actor, out, false, "筹策：选择弃置一张牌的角色" if f.step == "chou_black" else "筹策：选择摸牌角色（先辅目标摸二）")
		"chou_remove":
			for op: Dictionary in sim._zone_choices(target, true, actor):
				if op.action == "hidden" and actor == target:
					for id: int in sim._players[actor].hand:
						out.append(_card(sim, f, "sp_b_chou_own", id))
				else:
					var label: String = "弃一张未揭示的手牌" if op.action == "hidden" else "弃判定牌" if op.action == "remove_judgment" else "弃" + String(op.action).trim_prefix("remove_")
					op.label = label
					out.append(op)
			_ask(sim, f, actor, out, false, "筹策：选择区域内的一张牌弃置")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var a := String(op.action)
	var peer := int(op.target)
	if a == "pass":
		sim._frames.pop_back()
		return
	if f.step == "zhu_sha":
		sim._frames.pop_back()
		Ledger.skill(sim, actor, ZHU)
		sim._native_sp_timed_sha(actor, int(f.target), op)
		return
	if f.step == "chou_remove":
		sim._frames.pop_back()
		if a == "sp_b_chou_own":
			sim._discard_held(actor, int(op.card), CHOU)
		else:
			sim._remove_zone_card(int(f.target), op, CHOU, actor)
		return
	match a:
		"sp_b_xian":
			sim._frames.pop_back()
			sim._players[actor].b56_xianfu_peer = peer
			Ledger.skill(sim, actor, XIAN)
			sim._emit("skill_mark", {"actor": actor, "target": peer, "skill": XIAN, "mark": "先辅", "amount": 1})
		"sp_b_liang_self", "sp_b_liang_peer":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, LIANG)
			if a == "sp_b_liang_peer":
				var gifts: Array = sim._players[actor].get("b56_liang_gifts", [])
				if peer not in gifts:
					gifts.append(peer)
				sim._players[actor].b56_liang_gifts = gifts
			sim._draw(peer, 2 if a == "sp_b_liang_peer" else 1)
		"sp_b_zhen":
			f.step = "zhen_damage"
			Ledger.skill(sim, actor, ZHEN)
			sim._discard_held(actor, int(op.card), ZHEN)
			if sim._present(int(f.target)) and sim._native_target_allowed(int(f.target), int(f.target), "jiu"):
				sim._native_virtual_trick(int(f.target), "jiu", [int(f.target)], [], ZHEN, -1, 0, actor)
		"sp_b_jian_give":
			sim._frames.pop_back()
			sim._ordering.erase(int(f.winner))
			sim._gain_hand(peer, int(f.winner), JIAN)
			sim._emit("gain", {"actor": peer, "source": actor, "skill": JIAN, "amount": 1, "shown": sim._public_card(int(f.winner))})
		"sp_b_chou":
			Ledger.skill(sim, actor, CHOU)
			f.step = "chou_judging"
			sim._begin_variant_judge(actor, CHOU_JUDGE)
		"sp_b_chou_peer":
			if f.step == "chou_red":
				sim._frames.pop_back()
				sim._draw(peer, 2 if int(sim._players[actor].get("b56_xianfu_peer", -1)) == peer else 1)
			else:
				f.target = peer
				f.step = "chou_remove"
		_:
			if a.begins_with("sp_b_jian_"):
				sim._hero_turn.used[JIAN] = _epoch(sim)
				Ledger.skill(sim, actor, JIAN)
				_search_cards(sim, f, actor, a.trim_prefix("sp_b_jian_"))
