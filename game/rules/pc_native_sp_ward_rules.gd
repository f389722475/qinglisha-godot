extends RefCounted
## PC 4.6.1.0: XingWu/LuoYan, QiZhou/ShanXi and WeiLu/ZengDao.
## Granting an ability follows the pile or equipment colors, not the UI.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Judge := preload("res://rules/pc_native_sp_judgment_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_sp_ward"
const ASK := "pc_native_sp_ward_choice"
const XING := "sp_xingwu"
const LUO := "sp_luoyan"
const QI := "sp_qizhou"
const SHAN := "sp_shanxi"
const XUAN := "sp_xuanfeng"
const LU := "sp_weilu"
const ZENG := "sp_zengdao"
const TIAN := "tianxiang"
const DANCE := "舞"
const PIN := "闪袭"
const BLADE := "赠刀"
const GRANTS := {"yingzi": 1, "qixi": 2, XUAN: 3}


static func _equips(sim, seat: int) -> Array[int]:
	var list: Array[int] = []
	for slot: String in sim._equip_slots():
		var id := int(sim._players[seat][slot])
		if id >= 0:
			list.append(id)
	return list


static func _suits(sim, cards: Array) -> Dictionary:
	var suits := {}
	for id: int in cards:
		suits[String(sim._cards[id].suit)] = true
	return suits


static func provides(sim, actor: int, key: String, ownership_only: bool) -> bool:
	if ownership_only:
		return false
	if key in ["liuli", TIAN]:
		return sim._has_skill(actor, LUO) and not Ledger.pile(sim, actor, DANCE).is_empty()
	return GRANTS.has(key) and sim._has_skill(actor, QI) and _suits(sim, _equips(sim, actor)).size() >= int(GRANTS[key])


static func project(sim, actor: int, p: Dictionary) -> void:
	var current: Array = p.get("gained_skills", []).duplicate()
	for key: String in ["liuli", TIAN, "yingzi", "qixi", XUAN]:
		if provides(sim, actor, key, false) and key not in current:
			current.append(key)
	if not current.is_empty():
		p.gained_skills = current


static func _new(sim, actor: int, key: String, step_name: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": step_name, "picked": []}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func discard_open(sim, actor: int) -> bool:
	var epoch := int(sim._v5_state.get("b9_phase", 0))
	if (not sim._present(actor) or not sim._has_skill(actor, XING) or sim._players[actor].hand.is_empty()
			or int(sim._hero_turn.get("b66_xing_seen", -1)) == epoch):
		return false
	sim._hero_turn.b66_xing_seen = epoch
	_new(sim, actor, XING, "dance_store")
	return true


static func incoming(sim, f: Dictionary, amount: int) -> bool:
	var actor := int(f.target)
	if (amount <= 0 or not sim._has_skill(actor, TIAN) or f.get("b66_tianxiang_asked", false)
			or not sim._present(actor) or Ledger.seats(sim, actor, false).is_empty()):
		return false
	f.b66_tianxiang_asked = true
	var hearts: Array = sim._players[actor].hand.filter(func(id: int) -> bool: return sim._native_sp_discard_allowed(actor, id) and Wu.suit(sim, actor, id) == "heart")
	if hearts.is_empty():
		return false
	_new(sim, actor, TIAN, "tian_cost", {"damage": f, "amount": amount, "hearts": hearts})
	return true


static func _xuan_enqueue(sim, actor: int, grouped: bool) -> void:
	var key := "b66_whirl_group" if grouped else "b66_whirl_queue"
	var queue: Array = sim._v5_state.get(key, [])
	if not grouped or actor not in queue:
		queue.append(actor)
		sim._v5_state[key] = queue


static func equip_loss(sim, actor: int, had_before := false) -> void:
	if sim._native_batch05():sim.Fields18.equip_loss(sim,actor)
	# A replacement removes the old armor before installing the new one. Keep
	# an eligible loss during that internal gap; flush still checks the final grant.
	if sim._present(actor) and (had_before or sim._has_skill(actor, XUAN)):
		_xuan_enqueue(sim, actor, int(sim._v5_state.get("b58_loss_depth", 0)) > 0)


static func move_end(sim) -> void:
	if sim._native_batch05():sim.Fields18.equip_end(sim)
	if int(sim._v5_state.get("b58_loss_depth", 0)) != 0:
		return
	var group: Array = sim._v5_state.get("b66_whirl_group", [])
	if group.is_empty():
		return
	sim._v5_state.erase("b66_whirl_group")
	for actor: int in group:
		_xuan_enqueue(sim, actor, false)


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind == "discard" and sim._phase == "discard" and int(event.get("actor", -1)) == sim._active and Judge.true_discard(event):
		var epoch := int(sim._v5_state.get("b9_phase", 0))
		if int(sim._hero_turn.get("b66_whirl_discard_epoch", -1)) != epoch:
			sim._hero_turn.b66_whirl_discard_epoch = epoch
			sim._hero_turn.b66_discard_count = 0
			sim._hero_turn.b66_whirl_limit_seen = false
		sim._hero_turn.b66_discard_count += 1


static func discard_tail(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, XUAN) or sim._hero_turn.get("b66_whirl_limit_seen", false)
			or int(sim._hero_turn.get("b66_whirl_discard_epoch", -1)) != int(sim._v5_state.get("b9_phase", 0))
			or int(sim._hero_turn.get("b66_discard_count", 0)) < 2):
		return false
	sim._hero_turn.b66_whirl_limit_seen = true
	_xuan_enqueue(sim, actor, false)
	return true


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b66_whirl_queue", [])
	while not queue.is_empty():
		var actor := int(queue.pop_front())
		if sim._present(actor) and sim._has_skill(actor, XUAN):
			_new(sim, actor, XUAN, "whirl", {"count": 0})
			return true
	return false


static func after_damage(sim, f: Dictionary) -> void:
	var actor := int(f.target)
	var source := int(f.source)
	if (source < 0 or source == actor or f.get("b66_lu_tracked", false) or not sim._present(source)
			or not sim._present(actor) or not sim._has_skill(actor, LU)):
		return
	f.b66_lu_tracked = true
	var pending: Dictionary = sim._players[actor].get("b66_lu_pending", {})
	pending[source] = sim._turn
	sim._players[actor].b66_lu_pending = pending
	Ledger.skill(sim, actor, LU)


static func turn_open(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if int(p.get("b66_last_open", -1)) == sim._turn:
		return
	p.b66_last_open = sim._turn
	p.b66_lu_due = []
	var pending: Dictionary = p.get("b66_lu_pending", {})
	for seat: int in Ledger.seats(sim, actor, false):
		if int(pending.get(seat, sim._turn)) < sim._turn:
			p.b66_lu_due.append(seat)
			pending.erase(seat)


static func _shan_costs(sim, actor: int) -> Array:
	return sim._players[actor].hand.filter(func(id: int) -> bool:
		return sim._native_sp_discard_allowed(actor, id) and C.definition(sim._cards[id].type).get("kind", "") == "basic" and C.is_red(Wu.suit(sim, actor, id)))


static func play_open(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	var due: Array = p.get("b66_lu_due", [])
	while not due.is_empty():
		var seat := int(due.pop_front())
		if not sim._present(seat) or not sim._has_skill(actor, LU):
			continue
		var missing := int(sim._players[seat].hp) - 1
		if missing <= 0:
			continue
		var return_hp: Dictionary = sim._hero_turn.get("b66_lu_return", {})
		return_hp[seat] = missing
		sim._hero_turn.b66_lu_return = return_hp
		Ledger.skill(sim, actor, LU)
		CV.lose_hp(sim, seat, missing, LU)
		return true
	var epoch := int(sim._v5_state.get("b9_phase", 0))
	if (not sim._has_skill(actor, SHAN) or int(sim._hero_turn.get("b66_shan_seen", -1)) == epoch
			or _shan_costs(sim, actor).is_empty()
			or not Ledger.seats(sim, actor, false).any(func(seat: int) -> bool: return not sim._zone_choices(seat, true, actor).is_empty())):
		return false
	sim._hero_turn.b66_shan_seen = epoch
	_new(sim, actor, SHAN, "pin_cost")
	return true


static func offer_end(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, ZENG) or sim._players[actor].get("b66_zeng_spent", false)
			or sim._hero_turn.get("b66_zeng_seen", false) or sim._hero_turn.get("turned_skip", false)
			or _equips(sim, actor).is_empty() or Ledger.seats(sim, actor, false).is_empty()):
		return false
	sim._hero_turn.b66_zeng_seen = true
	_new(sim, actor, ZENG, "blade_give")
	return true


static func damage_open(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if (actor < 0 or not sim._present(actor) or Ledger.pile(sim, actor, BLADE).is_empty()
			or f.get("b66_blade_used", false) or f.get("b60_guarded", false) or f.get("hero_damage_transfer", false)):
		return false
	f.b66_blade_used = true
	_new(sim, actor, ZENG, "blade_spend", {"damage": f})
	return true


static func end_tail(sim) -> bool:
	for peer: int in Ledger.seats(sim, sim._active):
		var pile := Ledger.pile(sim, peer, PIN)
		if not pile.is_empty():
			Ledger._redeem(sim, peer, PIN, pile.duplicate(), peer)
			return true
	var recovery: Dictionary = sim._hero_turn.get("b66_lu_return", {})
	for peer: int in Ledger.seats(sim, sim._active):
		if recovery.has(peer):
			var amount := int(recovery[peer])
			recovery.erase(peer)
			sim._heal(sim._active, peer, LU, amount)
			return true
	return false


static func _name(sim, actor: int) -> String:
	return String(sim._hero_profile(sim._players[actor].hero).name)


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, target := -1) -> Dictionary:
	var o := Ledger.op(sim, f, action, id, target)
	o.label = label
	return o


static func _card(sim, f: Dictionary, action: String, id: int, direct := true) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var selected: bool = id in f.picked
	var row := _op(sim, f, action, "%s%s%s %s" % ["移除 " if selected else "选 ", C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))], id)
	row.direct_material = direct
	row.selected = selected
	return row


static func _open(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func _zones(sim, f: Dictionary, actor: int, peer: int, action: String, judgment: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for op: Dictionary in sim._zone_choices(peer, judgment, actor):
		var n := "一张暗手牌" if op.action == "hidden" else C.card_name(op.effective)
		var row := _op(sim, f, action, _name(sim, peer) + " · " + n, int(op.card), peer)
		row.id += ":" + String(op.id)
		row.zone_op = op
		result.append(row)
	return result


static func _pin(sim, target: int, op: Dictionary) -> void:
	var owner_target: Dictionary = sim._players[target]
	if op.action == "remove_judgment":
		var id := int(op.card)
		var entry: Dictionary = sim._detach_judgment(target, id)
		if not entry.is_empty():
			var list := Ledger.pile(sim, target, PIN)
			list.append(id)
			Ledger._assign(sim, target, PIN, list)
			Ledger.pile_changed(sim, false)
			sim._emit("general_store", {"actor": target, "pile": PIN, "amount": 1, "skill": SHAN})
		return
	var id := int(owner_target.hand[sim._rng.pick(owner_target.hand.size())]) if op.action == "hidden" else int(owner_target[String(op.action).trim_prefix("remove_")])
	Ledger._park(sim, target, PIN, [id], target, SHAN)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if f.step == "tian_reward":
		sim._frames.pop_back()
		if sim._present(target):
			sim._draw(target, maxi(0, int(sim._players[target].max_hp) - int(sim._players[target].hp)))
		return
	if not sim._present(actor) or (target >= 0 and not sim._present(target)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"dance_store", "pin_cost", "tian_cost":
			var cards: Array = sim._players[actor].hand if f.step == "dance_store" else _shan_costs(sim, actor) if f.step == "pin_cost" else f.hearts
			for id: int in cards:
				opts.append(_card(sim, f, "sp_ward_open", id))
			_open(sim, f, actor, opts, true, "选择要置为「舞」的手牌" if f.step == "dance_store" else "选择技能所需的手牌")
		"dance_pay":
			var pile := Ledger.pile(sim, actor, DANCE)
			var picked_suits := _suits(sim, f.picked)
			for id: int in pile:
				var suit: String = sim._cards[id].suit
				if id in f.picked or (not picked_suits.has(suit) and f.picked.size() < 3):
					opts.append(_card(sim, f, "sp_ward_toggle", id, false))
			if f.picked.size() == 3:
				opts.append(_op(sim, f, "sp_ward_dance_next", "移去所选的三张舞"))
			_open(sim, f, actor, opts, false, "星舞：选择三张花色各异的舞")
		"dance_target", "pin_target", "tian_target", "blade_target":
			for peer: int in Ledger.seats(sim, actor, false):
				if f.step != "pin_target" or not sim._zone_choices(peer, true, actor).is_empty():
					opts.append(_op(sim, f, "sp_ward_target", _name(sim, peer), -1, peer))
			_open(sim, f, actor, opts, f.step != "dance_target", "选择技能目标")
		"pin_choose":
			opts = _zones(sim, f, actor, target, "sp_ward_pin", true)
			if int(f.count) >= int(sim._players[actor].hp) or opts.is_empty():
				sim._frames.pop_back()
				return
			if int(f.count) > 0:
				opts.append(_op(sim, f, "sp_ward_done", "结束闪袭"))
			_open(sim, f, actor, opts, false, "闪袭：选择仍在对方区域内的牌")
		"whirl":
			for peer: int in Ledger.seats(sim, actor, false):
				opts.append_array(_zones(sim, f, actor, peer, "sp_ward_whirl", false))
			_open(sim, f, actor, opts, int(f.count) == 0, "旋风：至多两名角色合计弃置两张牌")
		"blade_give":
			for id: int in _equips(sim, actor):
				opts.append(_card(sim, f, "sp_ward_toggle", id))
			if not f.picked.is_empty():
				opts.append(_op(sim, f, "sp_ward_blade_next", "确认所选装备"))
			_open(sim, f, actor, opts, true, "赠刀：选择要置于目标武将牌旁的装备牌")
		"blade_spend":
			for id: int in Ledger.pile(sim, actor, BLADE):
				opts.append(_card(sim, f, "sp_ward_blade_spend", id, false))
			_open(sim, f, actor, opts, false, "赠刀：移去一张牌，此伤害+1")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var key := String(f.effect)
	var target := int(f.target)
	var id := int(op.card)
	match String(op.action):
		"pass", "sp_ward_done":
			sim._frames.pop_back()
		"sp_ward_open":
			if key == XING:
				# #822 is not #219: the original's explicit spellIndex=>PlayTime
				# switch names only #219. The base #822 reaches the generic take pool.
				if sim._native_condition_hero_rules() and sim._players[actor].hero=="pc_hero_117":
					sim._emit("skill",{"actor":actor,"skill":key,"native_sound_default_pool":true})
				else:Ledger.skill(sim, actor, key)
				Ledger._park(sim, actor, DANCE, [id], actor, key)
				if _suits(sim, Ledger.pile(sim, actor, DANCE)).size() >= 3 and not Ledger.seats(sim, actor, false).is_empty():
					f.step = "dance_pay"
				else:
					sim._frames.pop_back()
			else:
				f.card = id
				f.step = "pin_target" if key == SHAN else "tian_target"
		"sp_ward_toggle":
			if id in f.picked:
				f.picked.erase(id)
			else:
				f.picked.append(id)
		"sp_ward_dance_next":
			f.step = "dance_target"
		"sp_ward_blade_next":
			f.step = "blade_target"
		"sp_ward_target":
			target = int(op.target)
			match key:
				SHAN:
					f.target = target
					f.step = "pin_choose"
					f.count = 0
					Ledger.skill(sim, actor, SHAN)
					sim._discard_held(actor, int(f.card), SHAN)
				ZENG:
					sim._frames.pop_back()
					sim._players[actor].b66_zeng_spent = true
					Ledger.skill(sim, actor, ZENG)
					Ledger._park(sim, target, BLADE, f.picked, actor, ZENG)
				XING:
					sim._frames.pop_back()
					for card: int in f.picked:
						Ledger.pile(sim, actor, DANCE).erase(card)
						sim._to_discard(card)
					Ledger.pile_changed(sim, true)
					sim._native_move_begin()
					for slot: String in sim._equip_slots():
						sim._discard_equipment(target, slot, XING, false, actor)
					sim._native_move_end()
					var amount: int = 1 if sim._trait_sex(target)==1 else 2
					sim._new_frame("damage", {"source": actor, "target": target, "effect": XING, "material": -1, "amount": amount})
				TIAN:
					var damage: Dictionary = f.damage
					sim._frames.pop_back()
					sim._frames.pop_back()
					Ledger.skill(sim, actor, TIAN)
					sim._discard_held(actor, int(f.card), TIAN)
					sim._emit("damage_prevented", {"actor": damage.source, "target": actor, "redirected_to": target, "skill": TIAN})
					_new(sim, actor, TIAN, "tian_reward", {"target": target})
					var moved := {"source": damage.source, "target": target, "material": damage.material,
						"effect": damage.effect, "nature": damage.get("nature", ""), "amount": int(f.amount), "hero_damage_transfer": true, "b60_guarded": true}
					if damage.has("materials"):
						moved.materials = damage.materials.duplicate()
					if damage.has("chain_from"):
						moved.chain_from = damage.chain_from
					sim._new_frame("damage", moved)
		"sp_ward_pin":
			_pin(sim, target, op.zone_op)
			f.count += 1
		"sp_ward_whirl":
			if int(f.count) == 0:
				Ledger.skill(sim, actor, XUAN)
			f.count += 1
			if int(f.count) == 2:
				sim._frames.pop_back()
			sim._remove_zone_card(int(op.target), op.zone_op, XUAN, actor)
		"sp_ward_blade_spend":
			sim._frames.pop_back()
			Ledger.pile(sim, actor, BLADE).erase(id)
			Ledger.pile_changed(sim, true)
			sim._to_discard(id)
			Ledger.skill(sim, actor, ZENG)
			f.damage.amount = int(f.damage.get("amount", 1)) + 1
