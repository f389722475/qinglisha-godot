extends RefCounted
## PC 4.6.1.0: LveMing/TunJun, ZhaoHan/RangJie/YiZheng and
## TongQu/WanLan. These skills operate on field slots and draw boundaries.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Vital := preload("res://rules/pc_native_reaction_rules.gd")
const Compare := preload("res://rules/pc_native_pindian.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Board := preload("res://rules/pc_country_wei_completion_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Ward := preload("res://rules/pc_native_sp_ward_rules.gd")
const FRAME := "pc_native_sp_field"
const ASK := "pc_native_sp_field_choice"
const PLAY := "pc_native_sp_field_play"
const LVE := "sp_lueming"
const TUN := "sp_tunjun"
const HAN := "sp_zhaohan"
const RANG := "sp_rangjie"
const YI := "sp_yizheng"
const QU := "sp_tongqu"
const WAN := "sp_wanlan"
const JUDGE := "pc_native_sp_lueming_judge"
const CATEGORIES := {"basic": "基本牌", "trick": "锦囊牌", "equipment": "装备牌"}


static func _new(sim, actor: int, key: String, stage: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _canal(sim, owner: int) -> bool:
	return bool(sim._players[owner].get("b68_canal", false))


static func _set_canal(sim, owner: int, on: bool) -> void:
	if _canal(sim, owner) == on:
		return
	sim._players[owner].b68_canal = on
	sim._emit("marks_changed", {"actor": owner, "skill": QU, "mark": "渠", "count": int(on)})


static func setup(sim) -> void:
	if sim._v5_state.get("b68_canal_setup", false):
		return
	sim._v5_state.b68_canal_setup = true
	for owner: int in Ledger.seats(sim, sim._lord):
		if sim._has_skill(owner, QU):
			_set_canal(sim, owner, true)


static func project(sim, owner: int, state: Dictionary) -> void:
	if _canal(sim, owner):
		state.canal = true


static func _canal_peers(sim, actor: int, has_mark: bool) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return _canal(sim, seat) == has_mark)


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, HAN) and not sim._hero_turn.get("b68_zhaohan_seen", false):
		sim._hero_turn.b68_zhaohan_seen = true
		var step_num := int(p.get("b68_zhaohan_count", 0)) + 1
		p.b68_zhaohan_count = step_num
		if step_num <= 4:
			Ledger.skill(sim, actor, HAN)
			p.max_hp += 1
			sim._emit("max_hp", {"actor": actor, "target": actor, "card": HAN, "amount": 1})
			sim._heal(actor, actor, HAN)
			return true
		if step_num <= 7:
			Ledger.skill(sim, actor, HAN)
			Vital._vital_loss(sim, actor, HAN)
			return true
	if (sim._has_skill(actor, QU) and not sim._hero_turn.get("b68_tongqu_seen", false)
			and not _canal_peers(sim, actor, false).is_empty()):
		sim._hero_turn.b68_tongqu_seen = true
		_new(sim, actor, QU, "canal_peer")
		return true
	return false


static func mark_draw(sim, actor: int, amount: int) -> int:
	if not _canal(sim, actor):
		return amount
	sim._hero_turn.b68_canal_pay = true
	return amount + 1


static func skips_draw(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if not p.get("b68_yizheng_skip", false):
		return false
	p.erase("b68_yizheng_skip")
	return true


static func finish_draw(sim, actor: int) -> bool:
	if not sim._hero_turn.get("b68_canal_pay", false):
		return false
	sim._hero_turn.erase("b68_canal_pay")
	if not _canal(sim, actor) or not sim._present(actor) or Ledger.he(sim, actor).is_empty():
		return false
	_new(sim, actor, QU, "canal_card")
	return true


static func on_dying(sim, victim: int) -> void:
	_set_canal(sim, victim, false)


static func _lve_peers(sim, owner: int) -> Array[int]:
	var count := Ward._equips(sim, owner).size()
	return Ledger.seats(sim, owner, false).filter(func(seat: int) -> bool: return Ward._equips(sim, seat).size() < count)


static func _yi_peers(sim, owner: int) -> Array[int]:
	return Ledger.seats(sim, owner, false).filter(func(seat: int) -> bool:
		return int(sim._players[seat].hp) <= int(sim._players[owner].hp) and Compare._eligible(sim, owner, seat))


static func _eligible(sim, owner: int, key: String) -> Array[int]:
	if key == LVE:
		return _lve_peers(sim, owner)
	if key == YI:
		return _yi_peers(sim, owner)
	return Ledger.seats(sim, owner).filter(func(seat: int) -> bool:
		return sim._equip_slots().any(func(slot: String) -> bool:
			return int(sim._players[seat][slot]) < 0 and not sim._native_area_closed(seat, slot)))


static func append_play(sim, owner: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[owner]
	for key: String in [LVE, TUN, YI]:
		if not sim._has_skill(owner, key) or int(sim._hero_turn.used.get(key, -1)) == _epoch(sim) or _eligible(sim, owner, key).is_empty():
			continue
		if key == TUN and (p.get("b68_tunjun_spent", false) or int(p.get("b68_lve_total", 0)) < 1):
			continue
		var row: Dictionary = sim._opt(PLAY, -1, -1, key, key)
		row.label = "掠命 · 令其报点后判定" if key == LVE else "屯军 · 随机使用不同栏位的装备" if key == TUN else "义争 · 与体力不高于你的角色拼点"
		opts.append(row)


static func begin_play(sim, owner: int, key: String) -> void:
	_new(sim, owner, key, "peer")


static func _weighted_zone(sim, source: int, target: int) -> Dictionary:
	var choices: Array[Dictionary] = sim._zone_choices(target, true, source)
	var expanded: Array[Dictionary] = []
	for option: Dictionary in choices:
		if option.action == "hidden":
			for i in range(sim._players[target].hand.size()):
				expanded.append(option)
		else:
			expanded.append(option)
	return {} if expanded.is_empty() else expanded[sim._rng.pick(expanded.size())]


static func judged(sim, f: Dictionary, actor: int, card: int, taken: bool) -> void:
	var target := int(f.target)
	sim._frames.pop_back()
	if card < 0:
		return
	var result := Wu.face(sim, actor, card, true)
	sim._emit("judge", {"actor": actor, "target": target, "effect": LVE, "shown": result})
	if not taken:
		sim._to_discard(card, String(result.suit), true)
	if not sim._present(target) or not sim._present(actor):
		return
	if int(result.rank) == int(f.rank):
		sim._new_frame("damage", {"source": actor, "target": target, "effect": LVE, "material": -1, "amount": 2})
	else:
		var op := _weighted_zone(sim, actor, target)
		if not op.is_empty():
			sim._snatch_card(actor, target, op, LVE)


static func compare_resolved(sim, f: Dictionary, winner: int) -> void:
	if f.effect != YI:
		return
	var actor := int(f.source)
	var target := int(f.target)
	if winner == actor and sim._present(target):
		sim._players[target].b68_yizheng_skip = true
	elif sim._present(actor):
		Vital._vital_loss(sim, actor, YI)


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	if not sim._present(actor) or not sim._has_skill(actor, RANG):
		return false
	var n := int(f.get("b68_rang_count", 0))
	if n >= int(f.get("amount", 1)):
		return false
	f.b68_rang_count = n + 1
	_new(sim, actor, RANG, "rang_menu")
	return true


static func prevent(sim, f: Dictionary, amount: int) -> bool:
	var target := int(f.target)
	var hp := int(sim._players[target].hp)
	var shield := int(sim._players[target].get("b4_shield", 0))
	if amount <= 0 or hp <= 0 or hp > maxi(0, amount - shield):
		return false
	var seen: Array = f.get("b68_wan_seen", [])
	for actor: int in Ledger.seats(sim, sim._active):
		if actor not in seen and sim._has_skill(actor, WAN) and not Ward._equips(sim, actor).is_empty():
			seen.append(actor)
			f.b68_wan_seen = seen
			_new(sim, actor, WAN, "wan_offer", {"target": target, "damage": f})
			return true
	return false


static func _tunjun_next(sim, f: Dictionary) -> void:
	var peer := int(f.target)
	if int(f.left) <= 0 or not sim._present(peer):
		sim._frames.pop_back()
		return
	var opts: Array[int] = []
	for id: int in sim._deck:
		var slot: String = C.definition(sim._cards[id].type).get("kind", "")
		if (slot in sim._equip_slots() and slot not in f.kinds and int(sim._players[peer][slot]) < 0
				and not sim._native_area_closed(peer, slot)):
			opts.append(id)
	if opts.is_empty():
		sim._frames.pop_back()
		return
	var id := opts[sim._rng.pick(opts.size())]
	var type: String = sim._cards[id].type
	f.left -= 1
	f.kinds.append(C.definition(type).kind)
	sim._deck.erase(id)
	sim._ordering.append(id)
	sim._play_card(peer, peer, id, type, "", -1, false, [], false, true)


static func _bucket(sim, card: int) -> String:
	var type := String(C.definition(sim._cards[card].type).get("kind", ""))
	return "trick" if type == "delayed" else "equipment" if type in sim._equip_slots() else type


static func _gain_by_type(sim, actor: int, kind: String) -> void:
	var cards: Array = sim._deck.filter(func(id: int) -> bool: return _bucket(sim, id) == kind)
	cards.append_array(sim._discard.filter(func(id: int) -> bool: return _bucket(sim, id) == kind))
	if cards.is_empty():
		return
	var id := int(cards[sim._rng.pick(cards.size())])
	if id in sim._deck:
		sim._deck.erase(id)
	else:
		sim._discard.erase(id)
	sim._gain_hand(actor, id, RANG)
	CV.after_gain(sim, actor, 1)


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, target := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, target)
	op.label = label
	return op


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if f.step == "canal_grant":
		sim._frames.pop_back()
		if sim._present(target):
			_set_canal(sim, target, true)
		return
	if f.step == "army":
		_tunjun_next(sim, f)
		return
	if not sim._present(actor) or (target >= 0 and not sim._present(target)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"peer", "canal_peer", "canal_give":
			var peers := _eligible(sim, actor, String(f.effect)) if f.step == "peer" else _canal_peers(sim, actor, f.step == "canal_give")
			for peer: int in peers:
				opts.append(_op(sim, f, "sp_field_peer", _name(sim, peer), -1, peer))
			if f.step == "canal_give":
				opts.append(_op(sim, f, "sp_field_discard", "弃置这张牌"))
			_ask(sim, f, actor, opts, f.step != "canal_give", "通渠：赠予另一名有渠的角色，或弃置" if f.step == "canal_give" else "选择技能目标")
		"rank":
			for rank in range(1, 14):
				var row := _op(sim, f, "sp_field_rank", "声明点数 " + C.RANKS[rank])
				row.rank = rank
				row.id += ":" + str(rank)
				opts.append(row)
			_ask(sim, f, target, opts, false, "掠命：选择点数")
		"canal_card":
			for id: int in Ledger.he(sim, actor):
				var row := _op(sim, f, "sp_field_canal_id", C.card_name(sim._cards[id].type), id)
				row.direct_material = true
				opts.append(row)
			_ask(sim, f, actor, opts, false, "通渠：选择一张要转交或弃置的牌")
		"rang_menu":
			if not Turn._field_moves(sim, RANG).is_empty():
				opts.append(_op(sim, f, "sp_field_move", "移动场上的一张牌，再摸一张"))
			for kind: String in CATEGORIES:
				var row := _op(sim, f, "sp_field_category", "获得" + CATEGORIES[kind] + "，再摸一张")
				row.category = kind
				row.id += ":" + kind
				opts.append(row)
			_ask(sim, f, actor, opts, true, "让节：选择移动或取得一类牌，然后摸一张")
		"rang_move":
			opts = Turn._field_moves(sim, RANG)
			_ask(sim, f, actor, opts, false, "让节：选择要移动的牌和落点")
		"wan_offer":
			opts.append(_op(sim, f, "sp_field_wan", "弃置你所有装备，防止此次伤害", -1, target))
			_ask(sim, f, actor, opts, true, "挽澜：是否保护将因伤害进入濒死的角色？")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var key := String(f.effect)
	var peer := int(op.target)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_field_peer":
			match String(f.step):
				"peer":
					sim._hero_turn.used[key] = _epoch(sim)
					Ledger.skill(sim, actor, key)
					if key == YI:
						sim._frames.pop_back()
						sim._native_sp_compare_start(actor, actor, peer, YI)
					elif key == LVE:
						f.target = peer
						f.step = "rank"
						var p: Dictionary = sim._players[actor]
						p.b68_lve_total = int(p.get("b68_lve_total", 0)) + 1
					else:
						sim._players[actor].b68_tunjun_spent = true
						f.left = int(sim._players[actor].b68_lve_total)
						f.kinds = []
						f.target = peer
						f.step = "army"
				"canal_peer":
					f.step = "canal_grant"
					f.target = peer
					Ledger.skill(sim, actor, QU)
					CV.lose_hp(sim, actor, 1, QU)
				"canal_give":
					sim._frames.pop_back()
					var id := int(f.card)
					Ledger.give(sim, actor, peer, id, QU)
					var type: String = sim._cards[id].type
					var slot: String = C.definition(type).get("kind", "")
					if (slot in sim._equip_slots() and not sim._native_area_closed(peer, slot) and id in sim._players[peer].hand
							and sim._native_material_allowed(peer, id) and sim._native_target_allowed(peer, peer, type)):
						sim._play_card(peer, peer, id, type, "")
		"sp_field_rank":
			f.rank = int(op.rank)
			f.step = "judging"
			sim._begin_variant_judge(actor, JUDGE)
		"sp_field_canal_id":
			Ledger.skill(sim, actor, QU)
			f.card = int(op.card)
			f.step = "canal_give"
		"sp_field_discard":
			sim._frames.pop_back()
			sim._discard_held(actor, int(f.card), QU)
		"sp_field_move":
			Ledger.skill(sim, actor, RANG)
			f.step = "rang_move"
		"wei_move_field":
			sim._frames.pop_back()
			Board._move_field(sim, actor, op)
			sim._draw(actor, 1)
		"sp_field_category":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, RANG)
			_gain_by_type(sim, actor, String(op.category))
			sim._draw(actor, 1)
		"sp_field_wan":
			sim._frames.pop_back()
			sim._frames.pop_back()
			Ledger.skill(sim, actor, WAN)
			sim._native_move_begin()
			for slot: String in sim._equip_slots():
				sim._discard_equipment(actor, slot, WAN)
			sim._native_move_end()
			sim._emit("damage_prevented", {"actor": f.damage.source, "target": f.damage.target, "amount": f.damage.get("amount", 1), "skill": WAN})
