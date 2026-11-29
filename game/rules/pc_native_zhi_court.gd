extends RefCounted
## Original client: Jiang6.QinQing/HuiSheng (773/774), Zhi.QiAi/ZhiShanXi (12041/12042).
## A privately offered hand is not a public reveal. Mark owners and damage sources are distinct seats.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const HP := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b5_court_choices"
const ASK := "pc_native_zhi5_court_choice"
const PLAY := "pc_native_zhi5_court_play"
const QI := "zhi_qiai"
const XI := "zhi_shanxi"
const QIN := "yj5_qinqing"
const HUI := "yj5_huisheng"


static func _live(sim, seat: int) -> bool:
	return seat >= 0 and sim._present(seat)


static func _tribute(sim, a: int) -> Array:
	return G.transferable(sim, a).filter(func(id: int) -> bool: return F.Cat.category(String(sim._cards[id].type)) > 0)


static func append_play(sim, a: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(a, QI) and sim._hero_turn.get("b5_qiai", -1) != F.epoch(sim) and not _tribute(sim, a).is_empty() and not L.seats(sim, a, false).is_empty():
		opts.append(F.root(sim, PLAY, QI, "七哀：交给其他角色一张非基本牌"))


static func play_open(sim, a: int) -> bool:
	if not sim._has_skill(a, XI) or sim._hero_turn.get("b5_shanxi", -1) == F.epoch(sim):return false
	sim._hero_turn.b5_shanxi = F.epoch(sim)
	if L.seats(sim, a, false).is_empty():return false
	F.start(sim, FRAME, a, XI, "mark")
	return true


static func healed(sim, event: Dictionary) -> void:
	var t := int(event.target)
	if int(event.amount) <= 0 or not _live(sim, t) or int(sim._players[t].hp) <= 0:return
	var q: Array = sim._v5_state.get("b5_shanxi_debts", [])
	for owner: int in L.seats(sim, sim._active):
		if sim._has_skill(owner, XI) and int(sim._players[owner].get("b5_xi_peer", -1)) == t:
			q.append([owner, t])
	if not q.is_empty():sim._v5_state.b5_shanxi_debts = q


static func flush(sim) -> bool:
	var q: Array = sim._v5_state.get("b5_shanxi_debts", [])
	while not q.is_empty():
		var job: Array = q.pop_front()
		if _live(sim, int(job[0])) and _live(sim, int(job[1])):
			F.start(sim, FRAME, int(job[0]), XI, "collect", {"peer":int(job[1]),"selected":[]})
			return true
	return false


static func _lord(sim) -> int:
	for s: int in L.seats(sim, sim._active):
		if sim._players[s].role == "zhu":return s
	return -1


static func _reach_lord(sim, who: int, lord: int) -> bool:
	if lord < 0 or who == lord or not _live(sim, who):return false
	return sim._native_attack_contains(who, lord, sim._distance(who, lord) <= sim._attack_reach(who, sim._equipment(who, "weapon")))


static func end_phase(sim, a: int) -> bool:
	if not sim._has_skill(a, QIN) or sim._hero_turn.get("b5_qin_phase", -1) == F.epoch(sim):return false
	sim._hero_turn.b5_qin_phase = F.epoch(sim)
	var lord := _lord(sim)
	if not L.seats(sim, a).any(func(t: int) -> bool: return _reach_lord(sim, t, lord)):return false
	F.start(sim, FRAME, a, QIN, "court_seats", {"lord":lord, "seats":[]})
	return true


static func incoming(sim, f: Dictionary) -> bool:
	var who := int(f.target)
	var src := int(f.source)
	if f.get("b5_hui_asked", false) or int(f.get("amount", 1)) <= 0 or who == src or not _live(sim, src) or not _live(sim, who):return false
	if not sim._has_skill(who, HUI) or src in sim._players[who].get("b5_hui_barred", []) or G.transferable(sim, who).is_empty():return false
	f.b5_hui_asked = true
	f.step = "damage_apply"
	F.start(sim, FRAME, who, HUI, "bribe", {"peer":src,"damage_ref":int(f.id),"selected":[]})
	return true


static func _seller_cards(sim, a: int, f: Dictionary) -> Array:
	return f.selected.filter(func(id: int) -> bool: return id in G.transferable(sim, a))


static func _toggle(sim, f: Dictionary, opts: Array[Dictionary], ids: Array, act: String, max_count := 10000) -> void:
	for id: int in ids:
		if id not in f.selected and f.selected.size() >= max_count:continue
		var op := F.card_option(sim, f, act, id)
		op.selected = id in f.selected
		opts.append(op)


static func _zone_opts(sim, a: int, t: int, f: Dictionary) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	if a == t:
		for id: int in F.payables(sim, a):opts.append(F.card_option(sim, f, "b5_court_self_discard", id))
	else:
		for z: Dictionary in sim._zone_choices(t, false, a):
			var op := F.choice(sim, f, "b5_court_discard", "一张暗手牌" if z.action == "hidden" else F.C.card_name(z.effective), int(z.card), t)
			op.zone = z.action
			opts.append(op)
	return opts


static func step(sim, f: Dictionary) -> void:
	var a := int(f.source)
	var peer := int(f.get("peer", -1))
	if not _live(sim, a) or (peer >= 0 and not _live(sim, peer)):
		F.close(sim)
		return
	var owner := a
	var opts: Array[Dictionary] = []
	var optional := true
	var hint := ""
	match String(f.step):
		"gift":
			for id: int in _tribute(sim, a):opts.append(F.card_option(sim, f, "b5_qi_card", id))
			hint = "选择要送出的非基本牌"
		"gift_peer", "mark":
			for t: int in L.seats(sim, a, false):
				opts.append(F.peer_option(sim, f, "b5_qi_peer" if f.step == "gift_peer" else "b5_xi_mark", t))
			hint = "选择其他角色"
		"benefit":
			owner = peer
			optional = false
			if sim._can_recover(a):opts.append(F.choice(sim, f, "b5_qi_heal", "令其回复1点体力"))
			opts.append(F.choice(sim, f, "b5_qi_draw", "令其摸两张牌"))
			hint = "七哀：由收牌者选择"
		"collect":
			owner = peer
			optional = false
			var ids := G.transferable(sim, owner)
			if ids.size() >= 2:
				_toggle(sim, f, opts, ids, "b5_court_select", 2)
				if f.selected.size() == 2:opts.append(F.choice(sim, f, "b5_xi_pay", "交给标记的发动者两张牌"))
			opts.append(F.choice(sim, f, "b5_xi_lose", "改为失去1点体力"))
			hint = "善檄：交两张牌或失去体力"
		"court_seats":
			for t: int in L.seats(sim, a):
				if not _reach_lord(sim, t, f.lord):continue
				var op := F.peer_option(sim, f, "b5_court_seat", t)
				op.selected = t in f.seats
				opts.append(op)
			if not f.seats.is_empty():opts.append(F.choice(sim, f, "b5_court_begin", "确认发动寝情"))
			hint = "选择攻击范围内包含主公的角色，不能选主公"
		"court_discard":
			if int(f.i) >= f.seats.size():
				f.step = "court_draw"
				f.i = 0
				return
			var t := int(f.seats[f.i])
			optional = false
			if _live(sim, t):opts = _zone_opts(sim, a, t, f)
			if opts.is_empty():
				f.i += 1
				return
			hint = "寝情：弃置该角色的一张牌"
		"court_draw":
			# A draw can start another hero's gain/loss window. Settle it before
			# the next draw, and settle the last one before comparing with the lord.
			if int(f.i) < f.seats.size():
				var recipient := int(f.seats[f.i])
				f.i += 1
				if _live(sim, recipient):sim._draw(recipient, 1, [], QIN)
				return
			var n := 0
			if _live(sim, f.lord):
				for t: int in f.seats:
					if _live(sim, t) and sim._players[t].hand.size() > sim._players[f.lord].hand.size():n += 1
			F.close(sim)
			if n > 0 and _live(sim, a):sim._draw(a, n, [], QIN)
			return
		"bribe":
			_toggle(sim, f, opts, G.transferable(sim, a), "b5_court_select")
			if not f.selected.is_empty():opts.append(F.choice(sim, f, "b5_hui_show", "仅向伤害来源展示这些牌"))
			hint = "贿生：选出至少一张牌，可在交付前取消"
		"consider":
			owner = peer
			optional = false
			var offered := _seller_cards(sim, a, f)
			for id: int in offered:opts.append(F.card_option(sim, f, "b5_hui_accept", id))
			if not offered.is_empty() and F.payables(sim, peer).size() >= offered.size():
				opts.append(F.choice(sim, f, "b5_hui_pay_instead", "弃置等量的牌，继续本次伤害"))
			hint = "选择获得其中一张并防止伤害，或弃置等量的牌"
		"payment":
			owner = peer
			optional = false
			for id: int in F.payables(sim, peer):
				if id in f.payment or f.payment.size() < int(f.n):
					var op := F.card_option(sim, f, "b5_hui_price", id)
					op.selected = id in f.payment
					opts.append(op)
			if f.payment.size() == int(f.n):opts.append(F.choice(sim, f, "b5_hui_discard", "弃置所选牌"))
			hint = "贿生：支付等量真实牌"
	F.ask(sim, f, owner, opts, optional, ASK, hint)


static func _flip_value(values: Array, id: int) -> void:
	if id in values:values.erase(id)
	else:values.append(id)


static func apply(sim, owner: int, op: Dictionary, f: Dictionary) -> void:
	var a := int(f.source)
	var t := int(op.target)
	var id := int(op.card)
	match String(op.action):
		"pass":F.close(sim)
		"b5_qi_card":
			f.price = id
			f.step = "gift_peer"
		"b5_qi_peer":
			f.peer = t
			f.step = "benefit"
			sim._hero_turn.b5_qiai = F.epoch(sim)
			L.skill(sim, a, QI)
			G.send(sim, a, t, [int(f.price)], QI)
		"b5_qi_heal", "b5_qi_draw":
			F.close(sim)
			if op.action == "b5_qi_heal":sim._heal(a, a, QI)
			else:sim._draw(a, 2, [], QI)
		"b5_xi_mark":
			sim._players[a].b5_xi_peer = t
			F.close(sim)
			sim._emit("skill", {"actor":a,"target":t,"skill":XI})
		"b5_court_select":_flip_value(f.selected, id)
		"b5_xi_pay", "b5_xi_lose":
			F.close(sim)
			if op.action == "b5_xi_pay":G.send(sim, owner, a, f.selected, XI)
			else:HP.lose_hp(sim, owner, 1, XI)
		"b5_court_seat":_flip_value(f.seats, t)
		"b5_court_begin":
			var chosen: Array = f.seats
			f.seats = L.seats(sim, a).filter(func(seat: int) -> bool: return seat in chosen)
			f.i = 0
			f.step = "court_discard"
			L.skill(sim, a, QIN)
		"b5_court_self_discard", "b5_court_discard":
			f.i += 1
			if op.action == "b5_court_self_discard":sim._discard_held(a, id, QIN)
			else:sim._remove_zone_card(t, {"action":op.zone,"card":id}, QIN, a)
		"b5_hui_show":
			f.step = "consider"
			L.skill(sim, a, HUI)
		"b5_hui_pay_instead":
			f.n = _seller_cards(sim, a, f).size()
			f.payment = []
			f.step = "payment"
		"b5_hui_price":_flip_value(f.payment, id)
		"b5_hui_discard":
			F.close(sim)
			sim._native_move_begin(owner)
			for pay: int in f.payment:sim._discard_held(owner, pay, HUI)
			sim._native_move_end()
		"b5_hui_accept":
			F.close(sim)
			if sim._frames.is_empty():return
			var damage: Dictionary = sim._frames.back()
			if damage.kind != "damage" or int(damage.id) != int(f.damage_ref):return
			var barred: Array = sim._players[a].get("b5_hui_barred", [])
			barred.append(owner)
			sim._players[a].b5_hui_barred = barred
			damage.step = "b5_hui_prevented"
			G.send(sim, a, owner, [id], HUI)


static func project(sim, seat: int, out: Dictionary) -> void:
	var marks: Array[int] = []
	for owner: int in L.seats(sim, sim._active):
		if int(sim._players[owner].get("b5_xi_peer", -1)) == seat and sim._has_skill(owner, XI):marks.append(owner)
	if not marks.is_empty():out.shanxi_from = marks
	if sim._players[seat].has("b5_hui_barred"):out.huisheng_used_against = sim._players[seat].b5_hui_barred.duplicate()
