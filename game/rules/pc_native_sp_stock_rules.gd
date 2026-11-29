extends RefCounted
## PC SP draw, storage and equipment-only choices. Each stored or peeked
## material has exactly one physical zone, including during a prompt.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")

const FRAME := "pc_native_sp_stock"
const ASK := "pc_native_sp_stock_choice"
const YIN := "sp_yinbing"
const JUE := "sp_juedi"
const TUN := "sp_tunchu"
const SHU := "sp_shuliang"
const XUN := "sp_xunxun"
const WANG := "sp_wangxi"
const BI := "sp_biluan"
const LI := "sp_lixia"
const QIAO := "sp_jiqiao"
const LING := "sp_linglong"
const SOLDIERS := "引兵"
const FOOD := "粮"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _start(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage, "picked": []}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _option(sim, f: Dictionary, action: String, label: String, id := -1, target := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, id, target)
	row.label = label
	return row


static func _card(sim, f: Dictionary, action: String, id: int, selected := false, material := true) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var prefix := "移除 " if selected else "选择 "
	var row := _option(sim, f, action, prefix + "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))], id)
	row.selected = selected
	row.direct_material = material
	return row


static func _ask(sim, f: Dictionary, actor: int, options: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, options, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func hand_bonus(sim, actor: int) -> int:
	if not sim._has_skill(actor, LING):
		return 0
	var p: Dictionary = sim._players[actor]
	return int(int(p.get("offensive_mount", -1)) < 0 and int(p.get("defensive_mount", -1)) < 0 and int(p.get("combined_mount", -1)) < 0)


static func armor(sim, actor: int) -> String:
	return "bagua" if sim._has_skill(actor, LING) else ""


static func provides(sim, actor: int, skill: String, ownership: bool) -> bool:
	return skill == "qicai" and sim._has_skill(actor, LING, ownership)


static func sha_forbidden(sim, actor: int) -> bool:
	return not Ledger.pile(sim, actor, FOOD).is_empty() and sim._has_skill(actor, TUN)


static func distance_bonus(sim, from: int, to: int) -> int:
	return 0 if from == to else int(sim._players[to].get("b55_inbound_distance", 0))


static func _inbound(sim, actor: int, delta: int, key: String) -> void:
	var p: Dictionary = sim._players[actor]
	p.b55_inbound_distance = int(p.get("b55_inbound_distance", 0)) + delta
	sim._emit("skill_mark", {"actor": actor, "skill": key, "mark": "其他角色到你的距离", "amount": p.b55_inbound_distance})


static func _field_factions(sim) -> int:
	var distinct := {}
	for seat: int in Ledger.seats(sim, sim._active):
		distinct[sim._effective_faction(seat)] = true
	return distinct.size()


static func draw_open(sim, actor: int) -> bool:
	if not sim._present(actor) or sim._hero_turn.get("b55_skip_draw", false):
		return false
	if sim._has_skill(actor, XUN) and not sim._hero_turn.get("b55_xun_seen", false):
		sim._hero_turn.b55_xun_seen = true
		if not sim._deck.is_empty() or not sim._discard.is_empty():
			_start(sim, actor, XUN, "xun_offer")
			return true
	if sim._has_skill(actor, BI) and not sim._hero_turn.get("b55_bi_seen", false):
		sim._hero_turn.b55_bi_seen = true
		for peer: int in Ledger.seats(sim, actor, false):
			if sim._distance(peer, actor) == 1:
				_start(sim, actor, BI, "bi_offer", {"count": _field_factions(sim)})
				return true
	if sim._has_skill(actor, TUN) and not sim._hero_turn.get("b55_tun_seen", false):
		sim._hero_turn.b55_tun_seen = true
		if Ledger.pile(sim, actor, FOOD).is_empty():
			_start(sim, actor, TUN, "tun_offer")
			return true
	return false


static func skipped_draw(sim) -> bool:
	return bool(sim._hero_turn.get("b55_skip_draw", false))


static func draw_bonus(sim) -> int:
	return 2 if sim._hero_turn.get("b55_tun_bonus", false) else 0


static func finish_draw(sim, actor: int) -> bool:
	if not sim._hero_turn.get("b55_tun_bonus", false) or sim._hero_turn.get("b55_tun_stored", false):
		return false
	sim._hero_turn.b55_tun_stored = true
	if not sim._present(actor) or sim._players[actor].hand.is_empty():
		return false
	_start(sim, actor, TUN, "tun_store")
	return true


static func _nonbasic(sim, seat: int) -> Array[int]:
	return Ledger.he(sim, seat).filter(func(id: int) -> bool: return C.definition(sim._cards[id].type).kind != "basic")


static func _equip_materials(sim, seat: int) -> Array[int]:
	return Ledger.he(sim, seat).filter(func(id: int) -> bool: return C.definition(sim._cards[id].type).kind in sim._equip_slots())


static func play_open(sim, actor: int) -> bool:
	if not sim._has_skill(actor, QIAO) or int(sim._hero_turn.get("b55_qiao_seen", -1)) == _epoch(sim):
		return false
	sim._hero_turn.b55_qiao_seen = _epoch(sim)
	if _equip_materials(sim, actor).is_empty():
		return false
	_start(sim, actor, QIAO, "qiao_store")
	return true


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, JUE) or sim._hero_turn.get("b55_jue_seen", false):
		return false
	sim._hero_turn.b55_jue_seen = true
	if Ledger.pile(sim, actor, SOLDIERS).is_empty():
		return false
	_start(sim, actor, JUE, "jue_target")
	return true


static func offer_end(sim, actor: int) -> bool:
	if sim._present(actor) and sim._has_skill(actor, YIN) and not sim._hero_turn.get("b55_yin_seen", false):
		sim._hero_turn.b55_yin_seen = true
		if not _nonbasic(sim, actor).is_empty():
			_start(sim, actor, YIN, "yin_store")
			return true
	if not sim._present(actor):
		return false
	var pos := int(sim._hero_turn.get("b55_end_cursor", 0))
	while pos < sim._seat_count * 2:
		var seat: int = sim._seat_offset(actor, pos >> 1)
		var branch := pos % 2
		pos += 1
		sim._hero_turn.b55_end_cursor = pos
		if not sim._present(seat):
			continue
		if branch == 0 and sim._has_skill(seat, SHU) and not Ledger.pile(sim, seat, FOOD).is_empty() and sim._players[actor].hand.size() < int(sim._players[actor].hp):
			_start(sim, seat, SHU, "shu_grain", {"target": actor})
			return true
		if branch == 1 and seat != actor and sim._has_skill(seat, LI) and not sim._native_attack_contains(actor,seat,sim._distance(actor, seat) <= sim._attack_reach(actor, sim._equipment(actor, "weapon"))):
			_start(sim, seat, LI, "li_draw", {"target": actor})
			return true
	return false


static func after_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var target := int(f.target)
	if (not f.get("b55_yin_hit", false) and sim._present(target) and sim._has_skill(target, YIN)
			and f.effect in ["sha", "juedou"] and not Ledger.pile(sim, target, SOLDIERS).is_empty()):
		f.b55_yin_hit = true
		_start(sim, target, YIN, "yin_drop")
		return true
	if source < 0 or source == target or not sim._present(source) or not sim._present(target):
		return false
	var amount := int(f.get("amount", 1))
	var it := int(f.get("b55_wang_cursor", 0))
	while it < amount * 2:
		var owner := source if it % 2 == 0 else target
		var peer := target if owner == source else source
		it += 1
		f.b55_wang_cursor = it
		if sim._has_skill(owner, WANG):
			_start(sim, owner, WANG, "wang_offer", {"target": peer})
			return true
	return false


static func _remove_pile(sim, owner: int, key: String, card: int, skill: String) -> void:
	Ledger.pile(sim, owner, key).erase(card)
	sim._to_discard(card)
	Ledger.pile_changed(sim, true)
	sim._emit("pile_discard", {"actor": owner, "skill": skill, "pile": key, "shown": sim._public_card(card)})


static func _top_cards(sim, f: Dictionary, count: int) -> void:
	f.peeked = []
	for i in range(count):
		var id: int = sim._pop_draw()
		if id < 0:
			break
		sim._ordering.append(id)
		f.peeked.append(id)


static func _xun_done(sim, f: Dictionary) -> void:
	for id: int in f.peeked:
		sim._ordering.erase(id)
	for i in range(f.top.size() - 1, -1, -1):
		sim._deck.push_front(int(f.top[i]))
	sim._deck.append_array(f.bottom)
	sim._emit("deck_adjusted", {"actor": f.source, "skill": XUN, "top": f.top.size(), "bottom": f.bottom.size()})
	sim._frames.pop_back()


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if not sim._present(actor) or (target >= 0 and not sim._present(target)):
		if f.has("peeked"):
			for id: int in f.peeked:
				sim._discard_ordered(id, false)
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"xun_offer":
			opts.append(_option(sim, f, "sp_p_xun_start", "观看牌堆顶的四张牌"))
			_ask(sim, f, actor, opts, true, "恂恂：从四张牌中选两张置顶，其余置底")
		"xun_top", "xun_bottom":
			var remaining: Array = f.peeked.filter(func(id: int) -> bool: return id not in f.top and id not in f.bottom)
			if remaining.is_empty():
				_xun_done(sim, f)
				return
			for id: int in remaining:
				opts.append(_card(sim, f, "sp_p_xun_choose", id, false, false))
			_ask(sim, f, actor, opts, false, "恂恂：按顺序选牌置顶（已选 %d 张）" % f.top.size() if f.step == "xun_top"
				else "恂恂：按从上到下的顺序排列牌堆底")
		"bi_offer":
			opts.append(_option(sim, f, "sp_p_bi", "放弃摸牌，距离增加 %d" % int(f.count)))
			_ask(sim, f, actor, opts, true, "避乱：增加其他角色到你的距离")
		"tun_offer":
			opts.append(_option(sim, f, "sp_p_tun", "多摸两张牌"))
			_ask(sim, f, actor, opts, true, "屯储：多摸两张牌，随后可储存任意张手牌为粮")
		"yin_store", "tun_store", "qiao_store":
			var pool: Array = sim._players[actor].hand if f.step == "tun_store" else (_nonbasic(sim, actor) if f.step == "yin_store" else _equip_materials(sim, actor))
			for id: int in pool:
				opts.append(_card(sim, f, "sp_p_pick", id, id in f.picked))
			if not f.picked.is_empty():
				opts.append(_option(sim, f, "sp_p_commit", "确定这 %d 张牌" % f.picked.size()))
			var label: String = {"yin_store":"引兵：选择任意张非基本牌放在武将牌上",
				"tun_store":"屯储：选择任意张手牌为粮，有粮时不能使用杀",
				"qiao_store":"机巧：选装备牌弃置，再亮出两倍数量的牌"}[f.step]
			_ask(sim, f, actor, opts, true, label)
		"yin_drop", "shu_grain":
			var grain: bool = f.step == "shu_grain"
			for id: int in Ledger.pile(sim, actor, FOOD if grain else SOLDIERS):
				opts.append(_card(sim, f, "sp_p_drop", id, false, false))
			_ask(sim, f, actor, opts, grain, "输粮：可弃一张粮，令" + _name(sim, target) + "摸两张" if grain
				else "引兵：受到杀或决斗伤害，移去一张引兵牌")
		"jue_target":
			opts.append(_option(sim, f, "sp_p_jue_self", "弃掉所有引兵牌，将手牌摸至体力上限"))
			for peer: int in Ledger.seats(sim, actor, false):
				if int(sim._players[peer].hp) <= int(sim._players[actor].hp):
					opts.append(_option(sim, f, "sp_p_jue_gift", "交给 " + _name(sim, peer), -1, peer))
			_ask(sim, f, actor, opts, false, "绝地：弃置引兵补牌，或交给一名体力值不大于你的其他角色")
		"wang_offer":
			opts.append(_option(sim, f, "sp_p_wang", "与" + _name(sim, target) + "各摸一张牌", -1, target))
			_ask(sim, f, actor, opts, true, "是否发动忘隙？")
		"li_draw":
			opts.append(_option(sim, f, "sp_p_li_draw", "你摸一张牌", -1, actor))
			opts.append(_option(sim, f, "sp_p_li_draw", "其摸一张牌", -1, target))
			_ask(sim, f, actor, opts, false, "礼下：选择摸牌角色，然后其他角色与你的距离-1")


static func _qiao_pay(sim, actor: int, ids: Array) -> void:
	sim._native_move_begin()
	for id: int in ids:
		sim._discard_held(actor, id, QIAO)
	sim._native_move_end()
	var cards: Array[int] = []
	var faces: Array[Dictionary] = []
	for i in range(ids.size() * 2):
		var id: int = sim._pop_draw()
		if id < 0:
			break
		sim._ordering.append(id)
		cards.append(id)
		faces.append(sim._public_card(id))
	sim._emit("show_cards", {"actor": actor, "skill": QIAO, "cards": faces})
	var tricks: Array[int] = []
	for id: int in cards:
		if C.definition(sim._cards[id].type).kind in ["trick", "delayed"]:
			sim._ordering.erase(id)
			tricks.append(id)
		else:
			sim._discard_ordered(id, false)
	sim._gain_hand_many(actor, tricks, QIAO)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var peer := int(f.target)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_p_xun_start":
			Ledger.skill(sim, actor, XUN)
			_top_cards(sim, f, 4)
			f.top = []
			f.bottom = []
			f.step = "xun_top"
		"sp_p_xun_choose":
			if f.step == "xun_top":
				f.top.append(id)
				if f.top.size() == 2:
					f.step = "xun_bottom"
			else:
				f.bottom.append(id)
		"pc_deck_order":
			f.top.assign(op.top)
			f.bottom.assign(op.bottom)
			_xun_done(sim, f)
		"sp_p_bi":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, BI)
			sim._hero_turn.b55_skip_draw = true
			_inbound(sim, actor, int(f.count), BI)
		"sp_p_tun":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, TUN)
			sim._hero_turn.b55_tun_bonus = true
		"sp_p_pick":
			if id in f.picked:
				f.picked.erase(id)
			else:
				f.picked.append(id)
		"sp_p_commit":
			sim._frames.pop_back()
			if f.effect == QIAO:
				Ledger.skill(sim, actor, QIAO)
				_qiao_pay(sim, actor, f.picked)
			else:
				if f.effect == YIN:
					Ledger.skill(sim, actor, YIN)
				Ledger._park(sim, actor, FOOD if f.effect == TUN else SOLDIERS, f.picked, actor, f.effect)
		"sp_p_drop":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, f.effect)
			_remove_pile(sim, actor, FOOD if f.effect == SHU else SOLDIERS, id, f.effect)
			if f.effect == SHU:
				sim._draw(peer, 2)
		"sp_p_jue_self":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, JUE)
			for card: int in Ledger.pile(sim, actor, SOLDIERS).duplicate():
				_remove_pile(sim, actor, SOLDIERS, card, JUE)
			sim._draw(actor, maxi(0, int(sim._players[actor].max_hp) - sim._players[actor].hand.size()))
		"sp_p_jue_gift":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, JUE)
			var target := int(op.target)
			var cards: Array = Ledger.pile(sim, actor, SOLDIERS).duplicate()
			Ledger._redeem(sim, actor, SOLDIERS, cards, target)
			sim._heal(actor, target, JUE)
			sim._draw(target, cards.size())
		"sp_p_wang":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, WANG)
			sim._draw(actor, 1)
			sim._draw(peer, 1)
		"sp_p_li_draw":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, LI)
			sim._draw(int(op.target), 1)
			_inbound(sim, actor, -1, LI)
