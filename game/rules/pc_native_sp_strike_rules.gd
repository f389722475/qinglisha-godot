extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
## PC identity SP group. See the phase-03 source index: MouKui (603),
## ShiChou (287), DuanBing/FenXun (2103/2104), KuangFu (2111),
## FuQi (374), XiaoGuo (2100), XingLuan (823) and JiLi (12016).
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_sp_strike"
const ASK := "pc_native_sp_strike_choice"
const PLAY := "pc_native_sp_strike_play"

const MOU := "sp_moukui"
const ZHUI := "sp_zhuiji"
const CHOU := "sp_shichou"
const DUAN := "sp_duanbing"
const FEN := "sp_fenxun"
const KUANG := "sp_kuangfu"
const FU := "sp_fuqi"
const JIAO := "sp_jiaozi"
const XIAO := "sp_xiaoguo"
const XING := "sp_xingluan"
const JI := "sp_jili"

const USE_COUNT := "b50_jili_count"
const USE_TURN := "b50_jili_turn"
const DRAW_QUEUE := "b50_jili_queue"
const FEN_TARGET := "b50_fenxun_peer"
const FEN_TURN := "b50_fenxun_turn"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _start(sim, actor: int, key: String, opts: Dictionary = {}) -> void:
	var fields := {"source": actor, "target": -1, "effect": key}
	fields.merge(opts, true)
	sim._new_frame(FRAME, fields)


static func _label(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _card_name(sim, id: int) -> String:
	var face: Dictionary = sim._public_card(id)
	return "%s%s【%s】" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]


static func _card_option(sim, f: Dictionary, action: String, id: int, label: String, target := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, target)
	op.label = label + _card_name(sim, id)
	# Selecting own HE material is different from choosing a hidden opponent card.
	op.direct_material = true
	return op


static func _ask(sim, f: Dictionary, actor: int, options: Array[Dictionary], hint: String, optional := false) -> void:
	Ledger.ask(sim, f, actor, options, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func _zone(sim, owner: int, discarder: int, key: String, role: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for op: Dictionary in sim._zone_choices(owner, false, discarder):
		var slot := String(op.action).trim_prefix("remove_")
		if role == "equipment" and op.action == "hidden":
			continue
		var hidden: bool = op.action == "hidden"
		var id := -1 if hidden else int(sim._players[owner][slot])
		op.skill = key
		op.zone_move = op.action
		op.action = "sp_strike_zone"
		op.label = "选择一张手牌（暗置）" if hidden else "选择装备 " + _card_name(sim, id)
		result.append(op)
	return result


static func distance_one(sim, actor: int, peer: int) -> bool:
	if actor == peer or not sim._present(actor) or not sim._present(peer):
		return false
	var p: Dictionary = sim._players[actor]
	if int(p.get(FEN_TURN, -1)) == sim._turn and int(p.get(FEN_TARGET, -1)) == peer:
		return true
	return sim._has_skill(actor, ZHUI) and int(sim._players[peer].hp) <= int(p.hp)


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	if sim._has_skill(actor, FEN) and int(sim._hero_turn.used.get(FEN, -1)) != _epoch(sim) and not Ledger.he(sim, actor).is_empty() and not Ledger.seats(sim, actor, false).is_empty():
		var op: Dictionary = sim._opt(PLAY, -1, -1, FEN, FEN)
		op.label = "奋迅 · 弃一张牌，本回合与一人距离为 1"
		options.append(op)


static func begin_play(sim, actor: int, op: Dictionary) -> void:
	if op.skill == FEN:
		_start(sim, actor, FEN, {"step": "fen_cost"})


static func offer_extra(sim, card: Dictionary) -> bool:
	var actor := int(card.source)
	if not sim._present(actor):
		return false
	for key: String in [DUAN, CHOU]:
		var seen: Dictionary = card.get("b50_extra_sha", {})
		if seen.has(key) or not sim._has_skill(actor, key):
			continue
		seen[key] = true
		card.b50_extra_sha = seen
		var cap := 1 if key == DUAN else maxi(0, int(sim._players[actor].max_hp) - int(sim._players[actor].hp))
		if cap == 0 or _extra_targets(sim, card, actor, key).is_empty():
			continue
		_start(sim, actor, key, {"step": "extra_choose", "cap": cap, "selected": [], "parent_card": card})
		return true
	return false


static func _extra_targets(sim, card: Dictionary, actor: int, key: String) -> Array[int]:
	var weapon: String = sim._equipment(actor, "weapon")
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return (peer not in card.sha_targets and sim._sha_in_range(actor, peer, weapon, false, key == DUAN)
			and sim._native_target_allowed(actor, peer, "sha") and (key != DUAN or sim._distance(actor, peer) == 1)))


static func offer_moukui(sim, card: Dictionary, target: int) -> bool:
	var actor := int(card.source)
	var idx := int(card.declare_index)
	if not sim._present(actor) or not sim._present(target) or not sim._has_skill(actor, MOU):
		return false
	var seen: Dictionary = card.get("b50_moukui_seen", {})
	if seen.has(idx):
		return false
	seen[idx] = true
	card.b50_moukui_seen = seen
	_start(sim, actor, MOU, {"step": "mou_offer", "target": target, "parent_card": card, "occurrence": idx})
	return true


static func on_dodged(sim, card: Dictionary) -> bool:
	if not card.has("sha_targets"):
		return false
	var idx := int(card.index) - 1
	var armed: Dictionary = card.get("b50_moukui_armed", {})
	if not armed.has(idx):
		return false
	armed.erase(idx)
	var attacker := int(card.source)
	var defender := int(card.target)
	if not sim._present(attacker) or not sim._present(defender) or _zone(sim, attacker, defender, MOU, "").is_empty():
		return false
	_start(sim, defender, MOU, {"step": "mou_retaliate", "target": attacker})
	return true


static func _mou_arm(f: Dictionary) -> void:
	var card: Dictionary = f.parent_card
	var armed: Dictionary = card.get("b50_moukui_armed", {})
	armed[int(f.occurrence)] = true
	card.b50_moukui_armed = armed


static func no_reply(sim, card: Dictionary, responder: int) -> bool:
	var actor := int(card.get("b11_last_counter", card.source)) if card.step == "counter" else int(card.source)
	if actor < 0 or actor == responder or not sim._present(actor) or not sim._present(responder) or not sim._has_skill(actor, FU):
		return false
	# FuQi.lua:24 calls getDistance(targetPlayer, srcPlayer), not the reverse.
	# This is a response restriction, never a target restriction.
	return (card.get("b11_last_counter", -1) >= 0 or card.effect == "sha"
		or C.definition(card.effect).get("kind", "") == "trick") and sim._distance(responder, actor) <= 1


static func _most_cards(sim, actor: int) -> bool:
	var n: int = sim._players[actor].hand.size()
	return Ledger.seats(sim, actor, false).all(func(peer: int) -> bool: return int(sim._players[peer].hand.size()) < n)


static func boost_damage(sim, f: Dictionary, redirected: bool) -> void:
	var source := int(f.source)
	var target := int(f.target)
	var bonus := 0
	if not redirected and source >= 0 and sim._present(source) and sim._has_skill(source, JIAO) and _most_cards(sim, source):
		Ledger.skill(sim, source, JIAO)
		bonus += 1
	if sim._present(target) and sim._has_skill(target, JIAO) and _most_cards(sim, target):
		Ledger.skill(sim, target, JIAO)
		bonus += 1
	if bonus != 0:
		f.amount = int(f.get("amount", 1)) + bonus


static func after_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var target := int(f.target)
	if (f.effect != "sha" or f.has("chain_from") or f.get("hero_damage_transfer", false) or f.get("b50_kuangfu_seen", false)
			or source < 0 or not sim._present(source) or not sim._present(target) or not sim._has_skill(source, KUANG)):
		return false
	f.b50_kuangfu_seen = true
	if _zone(sim, target, source, KUANG, "equipment").is_empty():
		return false
	_start(sim, source, KUANG, {"step": "kuang_choose", "target": target})
	return true


static func after_card(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if (actor != sim._active or sim._phase != "play" or not sim._present(actor) or f.get("delay_resolution", false)
			or f.get("b50_xing_check", false) or sim._native_declared_targets(f).size() != 1 or not sim._has_skill(actor, XING)
			or int(sim._hero_turn.used.get(XING, -1)) == _epoch(sim)):
		return false
	f.b50_xing_check = true
	if not _sixes(sim).is_empty():
		_start(sim, actor, XING, {"step": "xing_pick"})
		return true
	return false


static func _sixes(sim) -> Array[int]:
	var result: Array[int] = []
	for id: int in sim._deck:
		if int(sim._cards[id].rank) == 6:
			result.append(id)
	return result


static func observe_use(sim, kind: String, event: Dictionary) -> void:
	if kind not in ["use", "respond"]:
		return
	var actor := int(event.get("actor", -1))
	if actor < 0 or not sim._present(actor):
		return
	var p: Dictionary = sim._players[actor]
	if int(p.get(USE_TURN, -1)) != sim._turn:
		p[USE_TURN] = sim._turn
		p[USE_COUNT] = 0
	p[USE_COUNT] = int(p[USE_COUNT]) + 1
	if not sim._has_skill(actor, JI):
		return
	var reach: int = sim._attack_reach(actor, sim._equipment(actor, "weapon"))
	if int(p[USE_COUNT]) == reach:
		var pending: Array = sim._v5_state.get(DRAW_QUEUE, [])
		pending.append([actor, reach])
		sim._v5_state[DRAW_QUEUE] = pending


static func flush(sim) -> bool:
	var pending: Array = sim._v5_state.get(DRAW_QUEUE, [])
	while not pending.is_empty():
		var entry: Array = pending.pop_front()
		if pending.is_empty():
			sim._v5_state.erase(DRAW_QUEUE)
		if sim._present(int(entry[0])):
			_start(sim, int(entry[0]), JI, {"step": "jili_offer", "amount": int(entry[1])})
			return true
	return false


static func offer_end(sim, seat: int) -> bool:
	if not sim._present(seat):
		return false
	var cursor := int(sim._hero_turn.get("b50_xiaoguo_cursor", 1))
	while cursor < sim._seat_count:
		var actor: int = sim._seat_offset(seat, cursor)
		cursor += 1
		sim._hero_turn.b50_xiaoguo_cursor = cursor
		if sim._present(actor) and sim._has_skill(actor, XIAO) and not _family(sim, actor, "basic").is_empty():
			_start(sim, actor, XIAO, {"step": "xiao_cost", "target": seat})
			return true
	return false


static func _family(sim, actor: int, category: String) -> Array[int]:
	return Ledger.he(sim, actor).filter(func(id: int) -> bool:
		var kind := String(C.definition(sim._cards[id].type).get("kind", ""))
		return kind == "basic" if category == "basic" else kind in sim._equip_slots())


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	if not sim._present(actor) or (peer >= 0 and not sim._present(peer)):
		sim._frames.pop_back()
		return
	var options: Array[Dictionary] = []
	match String(f.step):
		"fen_cost":
			for id: int in Ledger.he(sim, actor):
				options.append(_card_option(sim, f, "sp_fen_bill", id, "弃 "))
			_ask(sim, f, actor, options, "奋迅：请选择一张牌", true)
		"fen_peer":
			for target: int in Ledger.seats(sim, actor, false):
				var op := Ledger.op(sim, f, "sp_fen_peer", int(f.payment), target)
				op.label = _label(sim, target)
				options.append(op)
			_ask(sim, f, actor, options, "奋迅：选择一名其他角色", true)
		"extra_choose":
			var key := String(f.effect)
			var title := "短兵" if key == DUAN else "誓仇"
			for target: int in _extra_targets(sim, f.parent_card, actor, key):
				if target not in f.selected and f.selected.size() >= int(f.cap):
					continue
				var op := Ledger.op(sim, f, "sp_extra_pick", -1, target)
				op.selected = target in f.selected
				op.label = ("已选 " if op.selected else "追加 ") + _label(sim, target)
				options.append(op)
			if not f.selected.is_empty():
				var op := Ledger.op(sim, f, "sp_extra_commit")
				op.label = "确定追加 %d 人" % f.selected.size()
				options.append(op)
			_ask(sim, f, actor, options, "%s：追加至多 %d 个【杀】的合法目标" % [title, int(f.cap)], true)
		"mou_offer":
			var draw := Ledger.op(sim, f, "sp_mou_draw", -1, peer)
			draw.label = "摸一张牌"
			options.append(draw)
			if not _zone(sim, peer, actor, MOU, "").is_empty():
				var discard := Ledger.op(sim, f, "sp_mou_offer_discard", -1, peer)
				discard.label = "弃置其一张牌"
				options.append(discard)
			_ask(sim, f, actor, options, "谋溃：对%s选择一项" % _label(sim, peer), true)
		"mou_discard", "mou_retaliate":
			_ask(sim, f, actor, _zone(sim, peer, actor, MOU, ""), "谋溃：弃置%s一张手牌或装备牌" % _label(sim, peer))
		"kuang_choose":
			_ask(sim, f, actor, _zone(sim, peer, actor, KUANG, "equipment"), "狂斧：选择%s的一张装备牌" % _label(sim, peer), true)
		"kuang_commit":
			var slot := String(f.slot)
			if int(sim._players[peer][slot]) < 0:
				sim._frames.pop_back()
				return
			if not sim._native_area_closed(actor, slot):
				var equip := Ledger.op(sim, f, "sp_kuang_equip", -1, peer)
				equip.label = "置入你的装备区"
				options.append(equip)
			var discard := Ledger.op(sim, f, "sp_kuang_discard", -1, peer)
			discard.label = "弃置之"
			options.append(discard)
			_ask(sim, f, actor, options, "狂斧：如何处理此装备？")
		"xiao_cost":
			for id: int in _family(sim, actor, "basic"):
				options.append(_card_option(sim, f, "sp_xiao_pay", id, "弃 "))
			_ask(sim, f, actor, options, "骁果：可以弃一张基本牌，令%s选择" % _label(sim, peer), true)
		"xiao_reply":
			for id: int in _family(sim, peer, "equipment"):
				options.append(_card_option(sim, f, "sp_xiao_yield", id, "弃 "))
			var hit := Ledger.op(sim, f, "sp_xiao_hit", -1, actor)
			hit.label = "受到1点伤害"
			options.append(hit)
			_ask(sim, f, peer, options, "骁果：弃置一张装备牌，或受到1点伤害")
		"xing_pick":
			var take := Ledger.op(sim, f, "sp_xing_take")
			take.label = "从牌堆获得一张点数为6的牌"
			_ask(sim, f, actor, [take], "是否发动兴乱？", true)
		"jili_offer":
			var draw := Ledger.op(sim, f, "sp_jili_draw")
			draw.label = "摸 %d 张牌" % int(f.amount)
			_ask(sim, f, actor, [draw], "是否发动蒺藜？", true)


static func material_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if f.effect != FEN or d.stage != "fen_cost":
		return {}
	var peers := Ledger.seats(sim, actor, false)
	return MaterialEdit.make(MaterialEdit.cards(d, "sp_fen_bill"), 1, 1, peers) if not peers.is_empty() else {}


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == MaterialEdit.COMMIT:
		f.payment = int(op.materials[0])
		var joint := op.duplicate()
		joint.action = "sp_fen_peer"
		apply(sim, actor, joint, f)
		return
	var peer := int(f.target)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_extra_pick":
			var seat := int(op.target)
			if seat in f.selected:
				f.selected.erase(seat)
			else:
				f.selected.append(seat)
		"sp_extra_commit":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, f.effect)
			f.parent_card.sha_targets.append_array(f.selected)
			sim._emit("targets_added", {"actor": actor, "card": "sha", "skill": f.effect, "targets": f.selected.duplicate()})
		"sp_fen_bill":
			f.payment = int(op.card)
			f.step = "fen_peer"
		"sp_fen_peer":
			sim._frames.pop_back()
			sim._hero_turn.used[FEN] = _epoch(sim)
			sim._players[actor][FEN_TARGET] = int(op.target)
			sim._players[actor][FEN_TURN] = sim._turn
			Ledger.skill(sim, actor, FEN)
			sim._discard_held(actor, int(f.payment), FEN)
		"sp_mou_draw":
			_mou_arm(f)
			sim._frames.pop_back()
			Ledger.skill(sim, actor, MOU)
			sim._draw(actor, 1)
		"sp_mou_offer_discard":
			f.step = "mou_discard"
		"sp_strike_zone":
			if f.step == "kuang_choose":
				f.slot = String(op.zone_move).trim_prefix("remove_")
				f.step = "kuang_commit"
				return
			if f.step == "mou_discard":
				_mou_arm(f)
			var move := op.duplicate()
			move.action = op.zone_move
			sim._frames.pop_back()
			Ledger.skill(sim, actor, MOU)
			sim._remove_zone_card(peer, move, MOU, actor)
		"sp_kuang_equip", "sp_kuang_discard":
			var slot := String(f.slot)
			sim._frames.pop_back()
			Ledger.skill(sim, actor, KUANG)
			if op.action == "sp_kuang_discard":
				sim._discard_equipment(peer, slot, KUANG, false, actor)
			else:
				var id := int(sim._players[peer][slot])
				if sim._native_sp_vehicle_stays(peer, id, KUANG):
					return
				var lion: bool = sim._take(peer, id, true)
				sim._ordering.append(id)
				sim._equip_ordered(actor, id)
				if lion:
					sim._heal(peer, peer, "baiyin")
		"sp_xiao_pay":
			f.step = "xiao_reply"
			Ledger.skill(sim, actor, XIAO)
			sim._discard_held(actor, int(op.card), XIAO)
		"sp_xiao_yield":
			sim._frames.pop_back()
			sim._discard_held(actor, int(op.card), XIAO)
			if sim._present(int(f.source)):
				sim._draw(int(f.source), 1)
		"sp_xiao_hit":
			sim._frames.pop_back()
			sim._new_frame("damage", {"source": int(f.source), "target": actor, "effect": XIAO, "material": -1, "amount": 1})
		"sp_xing_take":
			sim._frames.pop_back()
			var sixes := _sixes(sim)
			if not sixes.is_empty():
				var id := int(sixes[sim._rng.pick(sixes.size())])
				sim._hero_turn.used[XING] = _epoch(sim)
				Ledger.skill(sim, actor, XING)
				sim._deck.erase(id)
				sim._gain_hand(actor, id, XING)
		"sp_jili_draw":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, JI)
			sim._draw(actor, int(f.amount))
