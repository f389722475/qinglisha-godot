extends RefCounted
## PC SP phase choices. Three independent horizons are kept: play-phase
## WenJi names, whole-turn GuanWei suits, and hidden simultaneous FuHai votes.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")

const FRAME := "pc_native_sp_tempo"
const ASK := "pc_native_sp_tempo_choice"
const PLAY := "pc_native_sp_tempo_play"
const WEN := "sp_wenji"
const TUN := "sp_tunjiang"
const WEI := "sp_guanwei"
const GONG := "sp_gongqing"
const MENG := "sp_jimeng"
const SHUAI := "sp_shuaiyan"
const FU := "sp_fuhai"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _start(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage, "picked": []}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, target := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, target)
	op.label = label
	return op


static func _card(sim, f: Dictionary, action: String, id: int, selected := false) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var op := _op(sim, f, action, ("移除 " if selected else "选 ") + "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))], id)
	op.selected = selected
	op.direct_material = true
	return op


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func _gift_peers(sim, actor: int, whole_zone := false) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return not sim._zone_choices(peer, true).is_empty() if whole_zone else not Ledger.he(sim, peer).is_empty())


static func play_open(sim, actor: int) -> bool:
	sim._hero_turn.b57_play_entered = true
	for key: String in [WEN, MENG]:
		var flag := "b57_offer_" + key
		if sim._has_skill(actor, key) and int(sim._hero_turn.get(flag, -1)) != _epoch(sim):
			sim._hero_turn[flag] = _epoch(sim)
			if not _gift_peers(sim, actor, key == MENG).is_empty():
				_start(sim, actor, key, "meng_peer" if key == MENG else "wen_peer")
				return true
	return false


static func discard_open(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, SHUAI) or sim._players[actor].hand.size() <= 1
			or int(sim._hero_turn.get("b57_shuai", -1)) == _epoch(sim)):
		return false
	sim._hero_turn.b57_shuai = _epoch(sim)
	if _gift_peers(sim, actor).is_empty():
		return false
	_start(sim, actor, SHUAI, "shuai_peer")
	return true


static func decorate_card(sim, f: Dictionary) -> void:
	if f.get("delay_resolution", false) or int(f.source) != sim._active or sim._phase not in ["play", "play_end"]:
		return
	if int(sim._hero_turn.get("b57_wen_epoch", -1)) == _epoch(sim) and f.effect == sim._hero_turn.get("b57_wen_name", ""):
		f.b57_wen_silence = true


static func on_card(sim, f: Dictionary) -> void:
	if int(f.source) == sim._active and sim._phase in ["play", "play_end"] and not f.get("delay_resolution", false):
		var source := int(f.source)
		for target: int in sim._native_declared_targets(f):
			if target >= 0 and target != source:
				sim._hero_turn.b57_targeted_other = true
				return


static func no_reply(f: Dictionary, seat: int) -> bool:
	return f.get("b57_wen_silence", false) and seat != int(f.source)


static func observe_use(sim, kind: String, event: Dictionary) -> void:
	if int(event.get("actor", -1)) != sim._active:
		return
	if kind == "respond":
		var id := String(event.get("card", ""))
		if id == "shan":
			if sim._frames.is_empty() or sim._frames.back().get("effect") != "sha":
				return
		elif id not in ["tao", "jiu", "wuxie"]:
			return
	elif kind != "use":
		return
	var shown: Variant = event.get("shown")
	var suit := String(shown.get("suit", "")) if shown is Dictionary else ""
	var materials: Variant = event.get("materials")
	if suit.is_empty() and materials is Array and not materials.is_empty() and materials[0] is Dictionary:
		var first := String(materials[0].get("suit", ""))
		if materials.all(func(face: Variant) -> bool: return face is Dictionary and face.get("suit", "") == first):
			suit = first
	var record: Dictionary = sim._hero_turn.get("b57_used_suits", {"suit": suit, "count": 0, "same": true})
	record.count = int(record.count) + 1
	record.same = bool(record.same) and suit in ["spade", "heart", "club", "diamond"] and suit == String(record.suit)
	sim._hero_turn.b57_used_suits = record


static func _guan_possible(sim) -> bool:
	var record: Dictionary = sim._hero_turn.get("b57_used_suits", {})
	return int(record.get("count", 0)) >= 2 and bool(record.get("same", false))


static func wants_play_end(sim, actor: int) -> bool:
	if not sim._present(actor) or not _guan_possible(sim):
		return false
	for seat: int in Ledger.seats(sim, actor):
		if sim._has_skill(seat, WEI) and int(sim._players[seat].get("b57_wei_used_turn", -1)) != sim._turn and not Ledger.he(sim, seat).is_empty():
			return true
	return false


static func play_end(sim, actor: int) -> bool:
	if not wants_play_end(sim, actor):
		return false
	var ref: Dictionary = sim._hero_turn.get("b57_wei_offer", {"epoch": -1, "next": 0})
	var cursor := int(ref.next) if int(ref.epoch) == _epoch(sim) else 0
	while cursor < sim._seat_count:
		var seat: int = sim._seat_offset(actor, cursor)
		cursor += 1
		sim._hero_turn.b57_wei_offer = {"epoch": _epoch(sim), "next": cursor}
		if sim._present(seat) and sim._has_skill(seat, WEI) and int(sim._players[seat].get("b57_wei_used_turn", -1)) != sim._turn and not Ledger.he(sim, seat).is_empty():
			_start(sim, seat, WEI, "guanwei_cost", {"target": actor})
			return true
	return false


static func extra_play(sim, actor: int) -> bool:
	var extra := int(sim._hero_turn.get("b57_extra_play", 0))
	if extra <= 0 or not sim._present(actor):
		return false
	sim._hero_turn.b57_extra_play = extra - 1
	sim._sha_used = 0
	sim._wine_used = false
	sim._ox_used = false
	sim._advance_phase("play")
	return true


static func adjust_damage(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if actor < 0 or not sim._present(actor) or not sim._has_skill(target, GONG) or f.get("b57_gongqing", false):
		return
	f.b57_gongqing = true
	var r: int = sim._attack_reach(actor, sim._equipment(actor, "weapon"))
	var n := int(f.get("amount", 1))
	if (n > 1 and r < 3) or (n > 0 and r > 3):
		Ledger.skill(sim, target, GONG)
		f.amount = 1 if r < 3 else n + 1


static func offer_end(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, TUN) or sim._hero_turn.get("b57_tunjiang", false)
			or not sim._hero_turn.get("b57_play_entered", false) or sim._hero_turn.get("b57_targeted_other", false)):
		return false
	sim._hero_turn.b57_tunjiang = true
	var factions := {}
	for seat: int in Ledger.seats(sim, actor):
		factions[sim._effective_faction(seat)] = true
	_start(sim, actor, TUN, "tunjiang", {"count": factions.size()})
	return true


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, FU) and int(sim._hero_turn.used.get(FU, -1)) != _epoch(sim) and not Ledger.seats(sim, actor, false).is_empty():
		var op: Dictionary = sim._opt(PLAY, -1, -1, FU, FU)
		op.label = "浮海 · 各自暗选潮起或潮落"
		opts.append(op)


static func begin_play(sim, actor: int) -> void:
	sim._hero_turn.used[FU] = _epoch(sim)
	Ledger.skill(sim, actor, FU)
	_start(sim, actor, FU, "fu_vote", {"seats": Ledger.seats(sim, actor, false), "votes": []})


static func _give(sim, source: int, target: int, ids: Array, key: String) -> void:
	var recover := false
	sim._native_move_begin()
	for id: int in ids:
		if sim._take(source, id, not sim._players[source].hand.has(id)):
			recover = true
	sim._gain_hand_many(target, ids, key)
	sim._native_move_end()
	sim._emit("skill_given", {"actor": source, "target": target, "skill": key, "amount": ids.size()})
	if recover:
		sim._heal(source, source, "baiyin")


static func _finish_vote(sim, f: Dictionary, actor: int) -> void:
	var votes: Array = f.votes
	var count := 0
	for vote: String in votes:
		if vote != votes[0]:
			break
		count += 1
	# No vote appears publicly until all participants have locked in.
	sim._frames.pop_back()
	sim._emit("show_choices", {"actor": actor, "skill": FU, "players": f.seats.duplicate(), "choices": votes.duplicate(), "amount": count})
	sim._draw(actor, count)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if not sim._present(actor) or (target >= 0 and not sim._present(target)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"wen_peer", "meng_peer", "shuai_peer":
			for peer: int in _gift_peers(sim, actor, f.step == "meng_peer"):
				opts.append(_op(sim, f, "sp_t_peer", _name(sim, peer), -1, peer))
			_ask(sim, f, actor, opts, true, {"wen_peer":"问计：选一名其他角色交给你一张牌", "meng_peer":"急盟：选一名其他角色取其一张牌", "shuai_peer":"率言：展示手牌并选一名给牌角色"}[f.step])
		"gift":
			for id: int in Ledger.he(sim, target):
				opts.append(_card(sim, f, "sp_t_give", id))
			_ask(sim, f, target, opts, false, "请选择一张牌交给" + _name(sim, actor))
		"meng_take":
			for zone: Dictionary in sim._zone_choices(target, true):
				zone.label = "获得一张暗置手牌" if zone.action == "hidden" else "获得该区域牌"
				opts.append(zone)
			_ask(sim, f, actor, opts, false, "急盟：获得该角色区域内的一张牌")
		"meng_pay":
			var count := mini(maxi(0, int(sim._players[actor].hp)), Ledger.he(sim, actor).size())
			if count <= 0:
				sim._frames.pop_back()
				return
			for id: int in Ledger.he(sim, actor):
				if f.picked.size() < count or id in f.picked:
					opts.append(_card(sim, f, "sp_t_pick", id, id in f.picked))
			if f.picked.size() == count:
				opts.append(_op(sim, f, "sp_t_pay", "交给其 %d 张牌" % count))
			_ask(sim, f, actor, opts, false, "急盟：按当前体力交给对方 %d 张牌" % count)
		"guanwei_cost":
			for id: int in Ledger.he(sim, actor):
				opts.append(_card(sim, f, "sp_t_guanwei", id))
			_ask(sim, f, actor, opts, true, "观微：弃一张牌，令其摸两张并额外出牌")
		"tunjiang":
			opts.append(_op(sim, f, "sp_t_tun", "摸 %d 张牌" % int(f.count)))
			_ask(sim, f, actor, opts, true, "屯江：本回合出牌阶段未曾指定其他角色")
		"fu_vote":
			if f.votes.size() >= f.seats.size():
				_finish_vote(sim, f, actor)
				return
			opts.append(_op(sim, f, "sp_t_tide_up", "潮起"))
			opts.append(_op(sim, f, "sp_t_tide_down", "潮落"))
			_ask(sim, f, int(f.seats[f.votes.size()]), opts, false, "浮海：暗选潮起或潮落")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if f.step == "meng_take":
		if sim._snatch_card(actor, int(f.target), op, MENG) >= 0:
			f.step = "meng_pay"
		else:
			sim._frames.pop_back()
		return
	var id := int(op.card)
	var peer := int(op.target)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_t_peer":
			f.target = peer
			Ledger.skill(sim, actor, f.effect)
			if f.effect == SHUAI:
				var faces: Array[Dictionary] = []
				for card: int in sim._players[actor].hand:
					faces.append(sim._public_card(card))
				sim._emit("show_cards", {"actor": actor, "skill": SHUAI, "cards": faces})
			f.step = "meng_take" if f.effect == MENG else "gift"
		"sp_t_give":
			sim._frames.pop_back()
			Ledger.give(sim, actor, int(f.source), id, f.effect)
			if f.effect == WEN:
				sim._hero_turn.b57_wen_epoch = _epoch(sim)
				sim._hero_turn.b57_wen_name = String(sim._cards[id].type)
		"sp_t_pick":
			if id in f.picked:
				f.picked.erase(id)
			else:
				f.picked.append(id)
		"sp_t_pay":
			sim._frames.pop_back()
			_give(sim, actor, int(f.target), f.picked, MENG)
		"sp_t_guanwei":
			sim._frames.pop_back()
			sim._players[actor].b57_wei_used_turn = sim._turn
			Ledger.skill(sim, actor, WEI)
			sim._discard_held(actor, id, WEI)
			sim._draw(int(f.target), 2)
			sim._hero_turn.b57_extra_play = int(sim._hero_turn.get("b57_extra_play", 0)) + 1
		"sp_t_tun":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, TUN)
			sim._draw(actor, int(f.count))
		"sp_t_tide_up", "sp_t_tide_down":
			f.votes.append("潮起" if op.action == "sp_t_tide_up" else "潮落")
