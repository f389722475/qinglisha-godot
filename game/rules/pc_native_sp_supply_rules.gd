extends RefCounted
## Native PC: ZiShu/YingYuan, JunBing/QuJi, HongDe/DingPan and
## GuanChao/XunXian. Transfer and loss windows carry physical card IDs.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Parcel := preload("res://rules/pc_native_sp_parcel_rules.gd")
const FRAME := "pc_native_sp_supply"
const ASK := "pc_native_sp_supply_choice"
const PLAY := "pc_native_sp_supply_play"
const ZI := "sp_zishu"
const YING := "sp_yingyuan"
const JUN := "sp_junbing"
const QU := "sp_quji"
const HONG := "sp_hongde"
const DING := "sp_dingpan"
const TIDE := "sp_guanchao"
const XUN := "sp_xunxian"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _new(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage, "picked": [], "peers": []}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _queue(sim, actor: int, skill: String, extra := {}) -> void:
	var queue: Array = sim._v5_state.get("b65_supply_queue", [])
	queue.append({"actor": actor, "skill": skill, "extra": extra})
	sim._v5_state.b65_supply_queue = queue


static func note_gain(sim, actor: int, ids: Array, origin: String) -> void:
	clear_retained(sim, ids)
	if sim._active < 0 or not sim._present(actor) or ids.is_empty() or sim._phase in ["hero_setup", "opening_hand", "setup", "finished"]:
		return
	if ids.size() >= 2 and sim._has_skill(actor, HONG):
		_queue(sim, actor, HONG)
	if not sim._has_skill(actor, ZI):
		return
	if actor == sim._active:
		if origin != ZI:
			_queue(sim, actor, ZI)
	else:
		var p: Dictionary = sim._players[actor]
		if int(p.get("b65_zishu_turn", -1)) != sim._turn:
			p.b65_zishu_turn = sim._turn
			p.b65_zishu_cards = []
		for id: int in ids:
			if id not in p.b65_zishu_cards:
				p.b65_zishu_cards.append(id)


static func note_loss(sim, actor: int, ids: Array) -> void:
	if ids.size() >= 2 and sim._has_skill(actor, HONG):
		_queue(sim, actor, HONG)


static func end_tail(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._active, false):
		var p: Dictionary = sim._players[actor]
		if int(p.get("b65_zishu_turn", -1)) != sim._turn:
			continue
		var owned: Array = p.b65_zishu_cards.filter(func(id: int) -> bool: return id in p.hand)
		p.erase("b65_zishu_cards")
		p.erase("b65_zishu_turn")
		if owned.is_empty():
			continue
		Ledger.skill(sim, actor, ZI)
		sim._native_move_begin()
		for id: int in owned:
			sim._take(actor, id, true)
			sim._to_discard(id)
		sim._native_move_end()
		sim._emit("hand_settled", {"actor": actor, "skill": ZI, "amount": owned.size(),
			"materials": owned.map(func(id: int) -> Dictionary: return sim._public_card(id))})
		return true
	return false


static func _return_peers(sim, actor: int, skill: String) -> Array[int]:
	var n: int = sim._players[actor].hand.size()
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool:
		return skill == YING or sim._players[seat].hand.size() > n)


static func _ready_return(sim, actor: int, skill: String, card_type: String) -> bool:
	if actor < 0 or not sim._present(actor) or not sim._has_skill(actor, skill):
		return false
	if skill == YING:
		return actor == sim._active and card_type not in sim._hero_turn.get("b65_ying_used", []) and (
			C.definition(card_type).get("kind") in ["basic", "trick"])
	return actor != sim._active and actor not in sim._hero_turn.get("b65_xun_used", [])


static func note_card_finish(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var type := String(f.effect)
	var ids: Array = f.get("materials", [int(f.material)]).filter(func(id: int) -> bool: return id in sim._discard)
	if ids.is_empty() or f.get("delay_resolution", false):
		return
	for key: String in [YING, XUN]:
		if _ready_return(sim, actor, key, type):
			_queue(sim, actor, key, {"cards": ids, "card_type": type})


static func note_ordered_discard(sim, id: int) -> void:
	var pending: Dictionary = sim._v5_state.get("b65_xun_retained", {})
	if pending.has(id):
		var owner := int(pending[id])
		pending.erase(id)
		if _ready_return(sim, owner, XUN, "") and id in sim._discard:
			_queue(sim, owner, XUN, {"cards": [id], "card_type": ""})


static func clear_retained(sim, ids: Array) -> void:
	var pending: Dictionary = sim._v5_state.get("b65_xun_retained", {})
	for id: int in ids:
		pending.erase(id)


static func _faces(event: Dictionary) -> Array:
	var shown: Variant = event.get("shown")
	var rows: Variant = event.get("materials")
	return [shown] if shown is Dictionary else rows if rows is Array else []


static func observe(sim, kind: String, event: Dictionary) -> void:
	var actor := int(event.get("actor", -1))
	if actor < 0:
		return
	if kind == "respond" and _ready_return(sim, actor, XUN, ""):
		var resolved: Array[int] = []
		for card: Variant in _faces(event):
			if not card is Dictionary:
				continue
			var id := int(card.get("id", -1))
			if id in sim._discard:
				resolved.append(id)
			elif id in sim._ordering:
				var pending: Dictionary = sim._v5_state.get("b65_xun_retained", {})
				pending[id] = actor
				sim._v5_state.b65_xun_retained = pending
		if not resolved.is_empty():
			_queue(sim, actor, XUN, {"cards": resolved, "card_type": ""})
	elif kind == "use" and actor == sim._active and sim._phase == "play" and sim._has_skill(actor, TIDE):
		var tide: Dictionary = sim._hero_turn.get("b65_tide", {})
		if tide.is_empty() or int(tide.epoch) != _epoch(sim) or not tide.live:
			return
		var faces := _faces(event)
		var rank := int(faces[0].get("rank", 0)) if faces.size() == 1 and faces[0] is Dictionary else 0
		var previous := int(tide.get("rank", 0))
		if rank < 1 or (previous > 0 and (rank - previous) * int(tide.direction) <= 0):
			tide.live = false
			return
		tide.rank = rank
		_queue(sim, actor, TIDE)


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b65_supply_queue", [])
	while not queue.is_empty():
		var row: Dictionary = queue.pop_front()
		var actor := int(row.actor)
		var key := String(row.skill)
		if not sim._present(actor) or not sim._has_skill(actor, key):
			continue
		match key:
			ZI, TIDE:
				Ledger.skill(sim, actor, key)
				sim._native_sp_supply_draw(actor, key)
				return true
			HONG:
				_new(sim, actor, HONG, "hong_peer")
				return true
			XUN, YING:
				if not _ready_return(sim, actor, key, String(row.extra.card_type)) or _return_peers(sim, actor, key).is_empty():
					continue
				row.extra.cards = row.extra.cards.filter(func(id: int) -> bool: return id in sim._discard)
				if row.extra.cards.is_empty():
					continue
				_new(sim, actor, key, "return_peer", row.extra)
				return true
	return false


static func play_open(sim, actor: int) -> bool:
	var epoch := _epoch(sim)
	if not sim._has_skill(actor, TIDE) or int(sim._hero_turn.get("b65_tide_seen", -1)) == epoch:
		return false
	sim._hero_turn.b65_tide_seen = epoch
	_new(sim, actor, TIDE, "tide_mode")
	return true


static func offer_end(sim, active: int) -> bool:
	if not sim._present(active) or sim._players[active].hand.size() >= 2 or sim._hero_turn.get("turned_skip", false):
		return false
	var seen: Array = sim._hero_turn.get("b65_jun_seen", [])
	for owner: int in Ledger.seats(sim, active):
		if owner in seen or not sim._has_skill(owner, JUN):
			continue
		seen.append(owner)
		sim._hero_turn.b65_jun_seen = seen
		_new(sim, owner, JUN, "jun_offer", {"target": active})
		return true
	return false


static func _equips(sim, actor: int) -> Array[int]:
	var ids: Array[int] = []
	for slot: String in sim._equip_slots():
		var id := int(sim._players[actor][slot])
		if id >= 0:
			ids.append(id)
	return ids


static func _ding_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor).filter(func(seat: int) -> bool: return not _equips(sim, seat).is_empty())


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	var hurt := int(p.max_hp) - int(p.hp)
	if sim._has_skill(actor, QU) and hurt > 0 and sim._native_sp_discard_cards(actor, Ledger.he(sim, actor)).size() >= hurt and int(sim._hero_turn.used.get(QU, -1)) != _epoch(sim):
		var op: Dictionary = sim._opt(PLAY, -1, -1, QU, QU)
		op.label = "去疾 · 弃%d张，回复至多%d人" % [hurt, hurt]
		opts.append(op)
	if sim._has_skill(actor, DING) and not _ding_peers(sim, actor).is_empty():
		var quota: int = sim._players.filter(func(other: Dictionary) -> bool: return other.alive and other.role == "fan").size()
		var used := int(sim._hero_turn.get("b65_ding_used", 0)) if int(sim._hero_turn.get("b65_ding_epoch", -1)) == _epoch(sim) else 0
		if used < quota:
			var op: Dictionary = sim._opt(PLAY, -1, -1, DING, DING)
			op.label = "定叛 · 本阶段还可发动%d次" % (quota - used)
			opts.append(op)


static func begin_play(sim, actor: int, skill: String) -> void:
	if skill == QU:
		_new(sim, actor, QU, "qu_pick", {"count": int(sim._players[actor].max_hp) - int(sim._players[actor].hp)})
	else:
		_new(sim, actor, DING, "ding_peer")


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _opt(sim, f: Dictionary, action: String, label: String, card := -1, target := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, card, target)
	row.label = label
	return row


static func _selected_cards(sim, f: Dictionary, ids: Array, count: int, action: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in ids:
		var selected: bool = id in f.picked
		if selected or f.picked.size() < count:
			var card: Dictionary = sim._public_card(id)
			var label := "%s%s%s %s" % ["移除 " if selected else "选 ", C.SUITS.get(card.suit, ""), C.RANKS[int(card.rank)], C.card_name(card.type, card.get("nature", ""))]
			var op := _opt(sim, f, action, label, id)
			op.selected = selected
			op.direct_material = true
			opts.append(op)
	return opts


static func _open(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var peer := int(f.target)
	if not sim._present(owner) or (peer >= 0 and not sim._present(peer)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"return_peer", "hong_peer":
			var candidates := Ledger.seats(sim, owner, false) if f.effect == HONG else _return_peers(sim, owner, String(f.effect))
			for seat: int in candidates:
				opts.append(_opt(sim, f, "sp_sup_peer", _name(sim, seat), -1, seat))
			_open(sim, f, owner, opts, true, "选择一名其他角色" if f.effect == HONG else "选择获得已结算牌的其他角色")
		"tide_mode":
			opts.append(_opt(sim, f, "sp_sup_up", "点数严格递增"))
			opts.append(_opt(sim, f, "sp_sup_down", "点数严格递减"))
			_open(sim, f, owner, opts, true, "观潮：选择本阶段的牌点趋势")
		"jun_offer":
			opts.append(_opt(sim, f, "sp_sup_jun", "摸一张牌并交换手牌"))
			_open(sim, f, peer, opts, true, "郡兵：摸一张；若你不是技能拥有者，交出全部手牌并收回等量牌")
		"jun_send":
			var ids: Array = sim._players[peer].hand.duplicate()
			f.count = ids.size()
			f.step = "jun_return"
			if ids.is_empty():
				sim._frames.pop_back()
			else:
				Parcel._move(sim, peer, owner, ids, JUN)
		"jun_return", "qu_pick":
			var ids: Array[int] = Ledger.he(sim, owner) if f.effect == JUN else sim._native_sp_discard_cards(owner, Ledger.he(sim, owner))
			var count := mini(int(f.count), ids.size()) if f.effect == JUN else int(f.count)
			opts = _selected_cards(sim, f, ids, count, "sp_sup_card")
			if f.picked.size() == count:
				opts.append(_opt(sim, f, "sp_sup_jun_commit" if f.effect == JUN else "sp_sup_qu_next", "确定所选牌"))
			_open(sim, f, owner, opts, f.effect == QU, ("郡兵：交还" if f.effect == JUN else "去疾：弃置") + "%d张牌" % count)
		"qu_peers":
			for seat: int in Ledger.seats(sim, owner):
				if sim._can_recover(seat) and (seat in f.peers or f.peers.size() < int(f.count)):
					var row := _opt(sim, f, "sp_sup_qu_peer", _name(sim, seat), -1, seat)
					row.selected = seat in f.peers
					opts.append(row)
			if not f.peers.is_empty():
				opts.append(_opt(sim, f, "sp_sup_qu_commit", "回复所选角色"))
			_open(sim, f, owner, opts, true, "去疾：选择一至%d名已受伤的角色" % int(f.count))
		"ding_peer":
			for seat: int in _ding_peers(sim, owner):
				opts.append(_opt(sim, f, "sp_sup_ding", _name(sim, seat), -1, seat))
			_open(sim, f, owner, opts, true, "定叛：选择装备区内有牌的角色")
		"ding_choice":
			if _equips(sim, peer).is_empty():
				sim._frames.pop_back()
				return
			opts.append(_opt(sim, f, "sp_sup_ding_strip", "由发动者弃置我一张装备牌"))
			opts.append(_opt(sim, f, "sp_sup_ding_return", "收回装备区内所有牌并受到1点伤害"))
			_open(sim, f, peer, opts, false, "定叛：选择一项")
		"ding_strip":
			opts = _selected_cards(sim, f, _equips(sim, peer), 1, "sp_sup_ding_discard")
			_open(sim, f, owner, opts, false, "定叛：弃置其一张装备牌")


static func _give_many(sim, source: int, peer: int, ids: Array, skill: String) -> void:
	if ids.is_empty():
		return
	var heal := false
	sim._native_move_begin()
	for id: int in ids:
		heal = sim._take(source, id, id not in sim._players[source].hand) or heal
	sim._gain_hand_many(peer, ids, skill)
	sim._native_move_end()
	sim._emit("skill_given", {"actor": source, "target": peer, "skill": skill, "amount": ids.size()})
	if heal:
		sim._heal(source, source, "baiyin")
	CV.after_gain(sim, peer, ids.size())


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var owner := int(f.source)
	var peer := int(f.target)
	var id := int(op.card)
	var key := String(f.effect)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_sup_peer":
			peer = int(op.target)
			sim._frames.pop_back()
			Ledger.skill(sim, owner, key)
			if key == HONG:
				sim._draw(peer, 1)
				return
			var ids: Array = f.cards.filter(func(card: int) -> bool: return card in sim._discard)
			for card: int in ids:
				sim._discard.erase(card)
			if key == YING:
				var used: Array = sim._hero_turn.get("b65_ying_used", [])
				used.append(f.card_type)
				sim._hero_turn.b65_ying_used = used
			else:
				var used: Array = sim._hero_turn.get("b65_xun_used", [])
				used.append(owner)
				sim._hero_turn.b65_xun_used = used
			sim._gain_hand_many(peer, ids, key)
			CV.after_gain(sim, peer, ids.size())
		"sp_sup_up", "sp_sup_down":
			sim._frames.pop_back()
			Ledger.skill(sim, owner, TIDE)
			sim._hero_turn.b65_tide = {"epoch": _epoch(sim), "direction": 1 if op.action == "sp_sup_up" else -1, "live": true}
		"sp_sup_jun":
			Ledger.skill(sim, owner, JUN)
			if peer == owner:
				sim._frames.pop_back()
			else:
				f.step = "jun_send"
			sim._draw(peer, 1)
		"sp_sup_card":
			if id in f.picked:
				f.picked.erase(id)
			else:
				f.picked.append(id)
		"sp_sup_jun_commit":
			sim._frames.pop_back()
			_give_many(sim, owner, peer, f.picked, JUN)
		"sp_sup_qu_next":
			f.step = "qu_peers"
		"sp_sup_qu_peer":
			peer = int(op.target)
			if peer in f.peers:
				f.peers.erase(peer)
			else:
				f.peers.append(peer)
		"sp_sup_qu_commit":
			sim._frames.pop_back()
			sim._hero_turn.used[QU] = _epoch(sim)
			Ledger.skill(sim, owner, QU)
			var black: bool = f.picked.any(func(card: int) -> bool: return not C.is_red(Wu.suit(sim, owner, card)))
			sim._native_move_begin()
			for card: int in f.picked:
				sim._discard_held(owner, card, QU)
			sim._native_move_end()
			for seat: int in Ledger.seats(sim, owner):
				if seat in f.peers:
					sim._heal(owner, seat, QU)
			if black and sim._present(owner):
				CV.lose_hp(sim, owner, 1, QU)
		"sp_sup_ding":
			f.target = int(op.target)
			f.step = "ding_choice"
			var used := int(sim._hero_turn.get("b65_ding_used", 0)) if int(sim._hero_turn.get("b65_ding_epoch", -1)) == _epoch(sim) else 0
			sim._hero_turn.b65_ding_epoch = _epoch(sim)
			sim._hero_turn.b65_ding_used = used + 1
			Ledger.skill(sim, owner, DING)
			sim._draw(int(f.target), 1)
		"sp_sup_ding_strip":
			f.step = "ding_strip"
		"sp_sup_ding_discard":
			sim._frames.pop_back()
			sim._discard_held(peer, id, DING, false, false, owner)
		"sp_sup_ding_return":
			sim._frames.pop_back()
			var ids := _equips(sim, peer)
			_give_many(sim, peer, peer, ids, DING)
			sim._new_frame("damage", {"source": owner, "target": peer, "effect": DING, "material": -1, "amount": 1})
