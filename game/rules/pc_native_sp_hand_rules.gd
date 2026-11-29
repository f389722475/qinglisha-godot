extends RefCounted
## PC SP card/target windows. Opponent hand faces are only in the requesting seat's
## private choice; hidden steals use the kernel's random, replayable hand selection.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Life := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")

const FRAME := "pc_native_sp_hand"
const ASK := "pc_native_sp_hand_choice"
const PLAY := "pc_native_sp_hand_play"
const CHONG := "sp_chongzhen"
const HUN := "sp_lihun"
const WEI := "sp_weikui"
const LI := "sp_lizhan"
const YUAN := "sp_yuanhu"
const PO := "sp_fengpo_1687"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _call(sim, owner: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": owner, "target": -1, "effect": key, "step": stage, "picked": []}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _make(sim, f: Dictionary, action: String, label: String, card := -1, target := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, card, target)
	row.label = label
	return row


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _face(sim, id: int) -> String:
	var card: Dictionary = sim._public_card(id)
	return "%s%s %s" % [C.SUITS.get(card.suit, ""), C.RANKS[int(card.rank)], C.card_name(card.type, card.get("nature", ""))]


static func _ask(sim, f: Dictionary, seat: int, rows: Array[Dictionary], optional: bool, title: String) -> void:
	Ledger.ask(sim, f, seat, rows, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = title


static func _card_op(sim, f: Dictionary, action: String, id: int, selected := false) -> Dictionary:
	var op := _make(sim, f, action, ("取消 " if selected else "选择 ") + _face(sim, id), id)
	op.selected = selected
	op.direct_material = true
	return op


static func _hand_peers(sim, actor: int, male := false) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return not sim._players[peer].hand.is_empty() and (not male or sim._visible_sex(peer) == 0))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var used: Dictionary = sim._hero_turn.used
	if sim._has_skill(actor, HUN) and int(used.get(HUN, -1)) != _epoch(sim) and not Ledger.he(sim, actor).is_empty() and not _hand_peers(sim, actor, true).is_empty():
		var op: Dictionary = sim._opt(PLAY, -1, -1, HUN, HUN)
		op.label = "离魂 · 弃牌翻面，暂取一名男性角色的手牌"
		opts.append(op)
	if sim._has_skill(actor, WEI) and int(used.get(WEI, -1)) != _epoch(sim):
		for peer: int in _hand_peers(sim, actor):
			opts.append(sim._opt(PLAY, -1, peer, WEI, WEI))


static func begin_play(sim, actor: int, op: Dictionary) -> void:
	if op.skill == HUN:
		_call(sim, actor, HUN, "hun_cost")
	else:
		var peer := int(op.target)
		sim._hero_turn.used[WEI] = _epoch(sim)
		_call(sim, actor, WEI, "wei_inspect", {"target": peer})
		Ledger.skill(sim, actor, WEI)
		Life.lose_hp(sim, actor, 1, WEI)


static func _give(sim, actor: int, peer: int, cards: Array, key: String) -> void:
	sim._native_move_begin()
	var heal := false
	for id: int in cards:
		if sim._take(actor, id, not sim._players[actor].hand.has(id)):
			heal = true
	sim._gain_hand_many(peer, cards, key)
	sim._native_move_end()
	sim._emit("skill_given", {"actor": actor, "target": peer, "skill": key, "amount": cards.size()})
	if heal:
		sim._heal(actor, actor, "baiyin")


static func wants_play_end(sim, actor: int) -> bool:
	return (sim._present(actor) and int(sim._hero_turn.get("b54_hun_phase", -1)) == _epoch(sim)
		and sim._hero_turn.has("b54_hun_peer"))


static func play_end(sim, actor: int) -> bool:
	if not wants_play_end(sim, actor):
		return false
	var peer := int(sim._hero_turn.b54_hun_peer)
	sim._hero_turn.erase("b54_hun_peer")
	if not sim._present(peer):
		return false
	var count := mini(maxi(0, int(sim._players[peer].hp)), Ledger.he(sim, actor).size())
	if count <= 0:
		return false
	_call(sim, actor, HUN, "hun_return", {"target": peer, "count": count})
	return true


static func distance_one(sim, actor: int, target: int) -> bool:
	var p: Dictionary = sim._players[actor]
	return int(p.get("b54_wei_turn", -1)) == sim._turn and int(p.get("b54_wei_peer", -1)) == target


static func mark_sha(f: Dictionary, form: String, cards: Array, hand_use: bool) -> void:
	if hand_use and cards.size() == 1 and form == "longdan":
		f.b54_chong_material = true


static func reply(sim, actor: int, target: int, form: String, hand_use: bool) -> void:
	if not hand_use or form != "longdan" or target < 0 or target == actor or not sim._present(target) or not sim._has_skill(actor, CHONG):
		return
	var queue: Array = sim._v5_state.get("b54_chong", [])
	queue.append([actor, target])
	sim._v5_state.b54_chong = queue


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b54_chong", [])
	while not queue.is_empty():
		var pair: Array = queue.pop_front()
		var seat := int(pair[0])
		var peer := int(pair[1])
		if sim._present(seat) and sim._present(peer) and not sim._players[peer].hand.is_empty():
			_call(sim, seat, CHONG, "chong_offer", {"target": peer})
			return true
	return false


static func _diamonds(sim, seat: int) -> int:
	var count := 0
	for id: int in sim._players[seat].hand:
		if Wu.suit(sim, seat, id) == "diamond":
			count += 1
	return count


static func _fengpo(sim, f: Dictionary, peer: int) -> bool:
	var owner := int(f.source)
	if f.get("b54_po_seen", false) or not sim._present(owner) or not sim._present(peer) or not sim._has_skill(owner, PO):
		return false
	f.b54_po_seen = true
	var p: Dictionary = sim._players[owner]
	if int(p.get("b54_po_phase", -1)) != _epoch(sim):
		p.b54_po_phase = _epoch(sim)
		p.b54_po_used = []
	if p.b54_po_used.size() >= 2:
		return false
	var count := _diamonds(sim, owner) + _diamonds(sim, peer)
	if count <= 0:
		return false
	_call(sim, owner, PO, "po_offer", {"target": peer, "count": count, "parent_card": f})
	return true


static func sha_declared(sim, f: Dictionary, target: int) -> bool:
	var owner := int(f.source)
	if not sim._present(owner) or not sim._present(target):
		return false
	if f.get("b54_chong_material", false) and sim._has_skill(owner, CHONG):
		var seen: Array = f.get("b54_chong_seen", [])
		var idx := int(f.declare_index)
		if not seen.has(idx):
			seen.append(idx)
			f.b54_chong_seen = seen
			if not sim._players[target].hand.is_empty():
				_call(sim, owner, CHONG, "chong_offer", {"target": target})
				return true
	return f.sha_targets.size() == 1 and _fengpo(sim, f, target)


static func before_duel(sim, f: Dictionary) -> bool:
	if f.effect != "juedou" or f.step != "start":
		return false
	var targets: Array = sim._native_declared_targets(f)
	return targets.size() == 1 and _fengpo(sim, f, int(targets[0]))


static func _equip_cards(sim, owner: int) -> Array[int]:
	return Ledger.he(sim, owner).filter(func(id: int) -> bool:
		var slot := String(C.definition(sim._cards[id].type).kind)
		return slot in sim._equip_slots() and not _equip_peers(sim, owner, slot).is_empty())


static func _equip_peers(sim, owner: int, slot: String) -> Array[int]:
	# YuanHu.lua:98–110 rejects an occupied equipment slot.
	return Ledger.seats(sim, owner).filter(func(peer: int) -> bool:
		return int(sim._players[peer].get(slot, -1)) < 0 and not sim._native_area_closed(peer, slot))


static func _yuan_victims(sim, receiver: int, owner: int) -> Array[int]:
	# YuanHu.lua:115–123 checks distance from recipient, not from Cao Hong.
	return Ledger.seats(sim, receiver, false).filter(func(peer: int) -> bool:
		return sim._distance(receiver, peer) <= 1 and not sim._zone_choices(peer, true, owner).is_empty())


static func offer_end(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, YUAN) or sim._hero_turn.get("b54_yuan_seen", false):
		return false
	sim._hero_turn.b54_yuan_seen = true
	if _equip_cards(sim, actor).is_empty():
		return false
	_call(sim, actor, YUAN, "yuan_equip")
	return true


static func end_tail(sim, actor: int) -> bool:
	if (not sim._present(actor) or sim._hero_turn.get("turned_skip", false)
			or not sim._has_skill(actor, LI) or sim._hero_turn.get("b54_li_seen", false)):
		return false
	sim._hero_turn.b54_li_seen = true
	for seat: int in Ledger.seats(sim, actor):
		if sim._can_recover(seat):
			_call(sim, actor, LI, "li_select")
			return true
	return false


static func _set_yuan(sim, f: Dictionary, owner: int, receiver: int) -> void:
	var id := int(f.card)
	var slot := String(f.slot)
	if sim._native_sp_vehicle_stays(owner, id, YUAN):
		sim._frames.pop_back()
		return
	sim._native_move_begin()
	var lion: bool = sim._take(owner, id, true)
	sim._ordering.append(id)
	sim._equip_ordered(receiver, id)
	sim._native_move_end()
	if lion:
		sim._heal(owner, owner, "baiyin")
	if int(sim._players[receiver][slot]) != id:
		sim._frames.pop_back()
	elif slot == "weapon":
		f.receiver = receiver
		f.step = "yuan_victim"
	else:
		sim._frames.pop_back()
		if slot == "armor":
			sim._draw(receiver, 1)
		elif slot.ends_with("_mount"):
			sim._heal(owner, receiver, YUAN)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if not sim._present(actor) or (target >= 0 and not sim._present(target)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"chong_offer":
			if sim._players[target].hand.is_empty():
				sim._frames.pop_back()
				return
			opts.append(_make(sim, f, "sp_h_chong_take", "获得一张未揭示的手牌", -1, target))
			_ask(sim, f, actor, opts, true, "冲阵：是否获得" + _name(sim, target) + "的一张手牌？")
		"hun_cost":
			for id: int in Ledger.he(sim, actor):
				opts.append(_card_op(sim, f, "sp_h_hun_cost", id))
			_ask(sim, f, actor, opts, true, "离魂：选择一张要弃置的牌")
		"hun_peer":
			for peer: int in _hand_peers(sim, actor, true):
				opts.append(_make(sim, f, "sp_h_hun_peer", _name(sim, peer), -1, peer))
			_ask(sim, f, actor, opts, true, "离魂：选择一名有手牌的男性角色")
		"hun_return":
			for id: int in Ledger.he(sim, actor):
				if f.picked.size() < int(f.count) or id in f.picked:
					opts.append(_card_op(sim, f, "sp_h_pick", id, id in f.picked))
			if f.picked.size() == int(f.count):
				opts.append(_make(sim, f, "sp_h_commit", "还给" + _name(sim, target)))
			_ask(sim, f, actor, opts, false, "离魂：选 %d 张牌交还（已选 %d）" % [int(f.count), f.picked.size()])
		"wei_inspect":
			var faces: PackedStringArray = []
			var dodge := false
			for id: int in sim._players[target].hand:
				faces.append(_face(sim, id))
				dodge = dodge or sim._cards[id].type == "shan"
			if dodge:
				opts.append(_make(sim, f, "sp_h_wei_sha", "有【闪】：视为使用普通杀", -1, target))
			else:
				for id: int in sim._players[target].hand:
					opts.append(_make(sim, f, "sp_h_wei_discard", "弃置 " + _face(sim, id), id, target))
			_ask(sim, f, actor, opts, false, "伪溃：仅你查看 " + " ｜ ".join(faces))
		"li_select":
			for peer: int in Ledger.seats(sim, actor):
				if sim._can_recover(peer):
					var op := _make(sim, f, "sp_h_li_pick", ("移除 " if peer in f.picked else "选 ") + _name(sim, peer), -1, peer)
					op.selected = peer in f.picked
					opts.append(op)
			if not f.picked.is_empty():
				opts.append(_make(sim, f, "sp_h_commit", "确定励战（%d 人）" % f.picked.size()))
			_ask(sim, f, actor, opts, true, "励战：选择任意名已受伤的角色")
		"yuan_equip":
			for id: int in _equip_cards(sim, actor):
				opts.append(_card_op(sim, f, "sp_h_yuan_equip", id))
			_ask(sim, f, actor, opts, true, "援护：选择一张装备牌")
		"yuan_receiver":
			for peer: int in _equip_peers(sim, actor, String(f.slot)):
				opts.append(_make(sim, f, "sp_h_yuan_peer", _name(sim, peer), -1, peer))
			_ask(sim, f, actor, opts, true, "援护：选择相应装备栏空置的一名角色")
		"yuan_victim":
			for peer: int in _yuan_victims(sim, int(f.receiver), actor):
				opts.append(_make(sim, f, "sp_h_yuan_victim", _name(sim, peer), -1, peer))
			_ask(sim, f, actor, opts, false, "援护：选择距离受援者1的一名角色")
		"yuan_remove":
			for zone: Dictionary in sim._zone_choices(target, true, actor):
				zone.label = {"hidden":"随机弃一张手牌", "remove_judgment":"弃判定牌", "remove_weapon":"弃武器", "remove_armor":"弃防具"}.get(String(zone.action), "弃装备")
				opts.append(zone)
			_ask(sim, f, actor, opts, false, "援护：选择该角色区域里的一张牌弃置")
		"po_offer":
			var used: Array = sim._players[actor].b54_po_used
			if "draw" not in used:
				opts.append(_make(sim, f, "sp_h_po_draw", "摸 %d 张牌" % int(f.count)))
			if "damage" not in used:
				opts.append(_make(sim, f, "sp_h_po_damage", "此牌伤害+%d" % int(f.count)))
			_ask(sim, f, actor, opts, true, "凤魄：你与此牌唯一目标的方片数之和为 %d" % int(f.count))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var target := int(op.target)
	if f.step == "yuan_remove":
		sim._frames.pop_back()
		sim._remove_zone_card(int(f.target), op, YUAN, actor)
		return
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_h_chong_take":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, CHONG)
			sim._snatch_card(actor, target, {"action":"hidden","card":-1}, CHONG)
		"sp_h_hun_cost":
			f.card = id
			f.step = "hun_peer"
		"sp_h_hun_peer":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, HUN)
			sim._hero_turn.used[HUN] = _epoch(sim)
			sim._hero_turn.b54_hun_phase = _epoch(sim)
			sim._hero_turn.b54_hun_peer = target
			sim._discard_held(actor, int(f.card), HUN)
			var p: Dictionary = sim._players[actor]
			p.hero_face_down = not p.get("hero_face_down", false)
			sim._emit("turn_over", {"actor": actor, "face_down": p.hero_face_down, "reason": HUN})
			_give(sim, target, actor, sim._players[target].hand.duplicate(), HUN)
		"sp_h_pick", "sp_h_li_pick":
			var pick := id if op.action == "sp_h_pick" else target
			if pick in f.picked:
				f.picked.erase(pick)
			else:
				f.picked.append(pick)
		"sp_h_commit":
			sim._frames.pop_back()
			if f.step == "hun_return":
				_give(sim, actor, int(f.target), f.picked, HUN)
			else:
				Ledger.skill(sim, actor, LI)
				for seat: int in Ledger.seats(sim, actor):
					if seat in f.picked:
						sim._draw(seat, 1)
		"sp_h_wei_sha":
			sim._frames.pop_back()
			var p: Dictionary = sim._players[actor]
			p.b54_wei_turn = sim._turn
			p.b54_wei_peer = target
			if sim._native_target_allowed(actor, target, "sha") and not sim._native_blocked_target(target, "sha") and not sim._native_sha_forbidden(actor):
				sim._native_sp_contest_sha(actor, target, WEI, false)
		"sp_h_wei_discard":
			sim._frames.pop_back()
			sim._discard_held(target, id, WEI, false, false, actor)
		"sp_h_yuan_equip":
			f.card = id
			f.slot = C.definition(sim._cards[id].type).kind
			f.step = "yuan_receiver"
		"sp_h_yuan_peer":
			Ledger.skill(sim, actor, YUAN)
			_set_yuan(sim, f, actor, target)
		"sp_h_yuan_victim":
			f.target = target
			f.step = "yuan_remove"
		"sp_h_po_draw", "sp_h_po_damage":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, PO)
			var p: Dictionary = sim._players[actor]
			if op.action == "sp_h_po_draw":
				p.b54_po_used.append("draw")
				sim._draw(actor, int(f.count))
			else:
				p.b54_po_used.append("damage")
				f.parent_card.b54_feng_damage = int(f.count)
