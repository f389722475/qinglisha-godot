extends RefCounted
## Native PC 4.6.1.0 stock 神吕布: 312 / 1593 / 1594 / 315.
## Converted Sha retains the original trick's legal target set, not that trick's effect.

const C := preload("res://content/identity_catalog.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_native_divine_rage"
const ASK := "pc_native_divine_rage_choice"
const PLAY := "pc_native_divine_rage_play"
const RAGE := "shen_kuangbao"
const MOU := "shen_wumou"
const QIAN := "shen_wuqian"
const FEN := "shen_shenfen"
const FEN_HAND := "fen_hands"
const DAMAGE := ["sha", "juedou", "huogong", "nanman", "wanjian", "shandian"]


static func _change(sim, actor: int, delta: int, skill: String) -> void:
	var player: Dictionary = sim._players[actor]
	player.b37_rage = maxi(0, int(player.get("b37_rage", 0)) + delta)
	sim._emit("skill_mark", {"actor": actor, "skill": skill, "mark": "暴怒", "amount": int(player.b37_rage)}, delta > 0 and skill == RAGE)


static func setup(sim) -> void:
	if sim._v5_state.get("b37_initialized", false):
		return
	sim._v5_state.b37_initialized = true
	for actor: int in Ledger.seats(sim, sim._active):
		if sim._has_skill(actor, RAGE):
			_change(sim, actor, 2, RAGE)


static func _marks(sim, actor: int) -> Array:
	return sim._players[actor].get("b37_qian", [])


static func has_wushuang(sim, actor: int) -> bool:
	return not _marks(sim, actor).is_empty()


static func quota_bonus(sim, actor: int) -> int:
	return _marks(sim, actor).size()


static func armor_disabled(sim, target: int) -> bool:
	return sim._players.any(func(p: Dictionary) -> bool: return p.alive and target in p.get("b37_qian", []))


static func project(sim, actor: int, out: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has("b37_rage"):
		out.rage_marks = int(p.b37_rage)
	if has_wushuang(sim, actor):
		out.shen_wuqian = _marks(sim, actor).duplicate()
	if armor_disabled(sim, actor):
		out.armor_suppressed = true


static func converts(sim, actor: int, id: int) -> bool:
	return (id >= 0 and sim._has_skill(actor, MOU) and C.definition(sim._cards[id].type).get("kind") == "trick"
		and (id in sim._players[actor].hand or sim._native_use_origin(actor, id) != actor))


static func _original_targets(sim, actor: int, card: String, option: Dictionary, black: bool) -> Array[int]:
	var aims: Array[int] = []
	if option.has("targets"):
		aims.assign(option.targets)
	elif C.has_group_targets(card):
		aims = Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool:
			return sim._native_target_allowed(actor, seat, "sha", black))
	else:
		aims.append(int(option.target))
	return aims


static func forced_target(sim, actor: int, id: int, target: int) -> bool:
	if target < 0:
		return true # 打出杀没有要指定的目标。
	if target == actor or not sim._present(target):
		return false
	match String(sim._cards[id].type):
		"wuxie", "wuzhong": return false
		"jiedao": return not sim._equipment(target, "weapon").is_empty()
		"shunshou": return sim._distance(actor, target) <= 1 and not sim._zone_choices(target, true, actor).is_empty()
		"guohe", "mantianguohai": return not sim._zone_choices(target, true, actor).is_empty()
		"huogong": return not sim._players[target].hand.is_empty()
	return true


static func rewrite_uses(sim, actor: int, id: int, options: Array[Dictionary], start: int, ignore_quota: bool) -> void:
	var card := String(sim._cards[id].type)
	var black := not C.is_red(Wu.suit(sim, actor, id))
	var joined := {}
	var tail := options.slice(start)
	options.resize(start)
	# The 覆写借刀 route chooses the armed seat as the Sha target. There is
	# no second borrowed attack, so that attack's legal victim is not a cost.
	if card == "jiedao":
		tail.clear()
		for peer: int in Ledger.seats(sim, actor, false):
			if forced_target(sim, actor, id, peer):
				tail.append(sim._opt("use", id, peer, card))
	if sim._native_sha_forbidden(actor) or sim._native_no_more_uses(actor):
		return
	for original: Dictionary in tail:
		if original.action == "recast" and original.effective == card and String(original.skill).is_empty():
			options.append(original)
			continue
		if original.action != "use" or original.effective != card or not String(original.skill).is_empty():
			continue
		if not sim._native_play_allowed(actor, original):
			continue
		var aims := _original_targets(sim, actor, card, original, black)
		var allowed: bool = not aims.is_empty() and aims.all(func(seat: int) -> bool:
			return seat != actor and sim._present(seat) and sim._native_target_allowed(actor, seat, "sha", black))
		if not allowed or (not ignore_quota and not aims.any(func(seat: int) -> bool:
				return sim._native_free_sha(actor, seat, sim._equipment(actor, "weapon")))):
			continue
		var op: Dictionary = sim._sha_option("use", id, int(aims[0]), MOU, actor)
		if aims.size() > 1:
			op.targets = aims
			for index in range(1, aims.size()):
				op.id += ":%d" % int(aims[index])
		if joined.has(op.id):
			continue
		joined[op.id] = true
		op.wumou_original = card
		op.b37_auto_aim = C.has_group_targets(card) and not original.has("targets")
		options.append(op)


static func damage_committed(sim, f: Dictionary, source: int, target: int, amount: int) -> void:
	if amount <= 0:
		return
	if source >= 0 and sim._present(source) and sim._has_skill(source, RAGE):
		_change(sim, source, amount, RAGE)
	if target != source and sim._has_skill(target, RAGE):
		_change(sim, target, amount, RAGE)
	if source < 0 or f.effect not in DAMAGE:
		return
	for index in range(sim._frames.size() - 2, -1, -1):
		var frame: Dictionary = sim._frames[index]
		if frame.kind == "card":
			if f.effect == frame.effect and source == int(frame.source):
				frame.b37_dealt = true
			return


static func _clear(sim, actor: int) -> void:
	var marks := _marks(sim, actor)
	for peer: int in marks:
		sim._emit("skill_mark", {"actor": actor, "target": peer, "skill": QIAN, "mark": "无前", "amount": 0})
	marks.clear()


static func cleanup(sim, actor: int) -> void:
	_clear(sim, actor)
	for seat in sim._seat_count:
		_marks(sim, seat).erase(actor)


static func finish_card(sim, f: Dictionary) -> void:
	if f.get("b37_checked", false) or f.get("delay_resolution", false) or f.effect not in DAMAGE:
		return
	f.b37_checked = true
	var actor := int(f.source)
	if actor >= 0 and not f.get("b37_dealt", false) and not _marks(sim, actor).is_empty():
		_clear(sim, actor)


static func at_end(sim, actor: int) -> void:
	if (not sim._present(actor) or not sim._has_skill(actor, QIAN)
			or sim._hero_turn.get("b37_qian_end", false)):
		return
	sim._hero_turn.b37_qian_end = true
	if sim._players[actor].hand.any(func(id: int) -> bool: return sim._cards[id].type in DAMAGE):
		return
	var candidates: Array[int] = []
	for id: int in sim._deck:
		if sim._cards[id].type in DAMAGE:
			candidates.append(id)
	if candidates.is_empty():
		return
	var id := int(candidates[sim._rng.pick(candidates.size())])
	sim._deck.erase(id)
	Ledger.skill(sim, actor, QIAN)
	sim._gain_hand(actor, id, QIAN)
	sim._emit("skill_gain", {"actor": actor, "skill": QIAN, "amount": 1})
	CV.after_gain(sim, actor, 1)


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var n := int(sim._players[actor].get("b37_rage", 0))
	var peers := Ledger.seats(sim, actor, false)
	if n >= 2 and sim._has_skill(actor, QIAN):
		for peer: int in peers:
			if peer not in _marks(sim, actor):
				opts.append(sim._opt(PLAY, -1, peer, QIAN, QIAN))
	if (n >= 6 and sim._has_skill(actor, FEN) and not peers.is_empty()
			and int(sim._hero_turn.used.get(FEN, -1)) != _phase(sim)):
		opts.append(sim._opt(PLAY, -1, -1, FEN, FEN))


static func use(sim, actor: int, key: String, target: int) -> void:
	Ledger.skill(sim, actor, key)
	if key == QIAN:
		_change(sim, actor, -2, QIAN)
		var players := _marks(sim, actor)
		players.append(target)
		sim._players[actor].b37_qian = players
		sim._emit("skill_mark", {"actor": actor, "target": target, "skill": QIAN, "mark": "无前", "amount": 1})
		return
	_change(sim, actor, -6, FEN)
	sim._hero_turn.used[FEN] = _phase(sim)
	var seats := Ledger.seats(sim, actor, false)
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": FEN,
		"step": "fen_hits", "seats": seats, "index": 0, "picked": []})


static func _equipments(sim, target: int) -> void:
	var heal := false
	sim._native_move_begin()
	for slot: String in sim._equip_slots():
		heal = sim._discard_equipment(target, slot, FEN, true, target) or heal
	sim._native_move_end()
	if heal:
		sim._heal(target, target, "baiyin")


static func _discard_hand(sim, f: Dictionary, target: int, ids: Array) -> void:
	sim._native_move_begin()
	for id: int in ids:
		sim._discard_held(target, id, FEN)
	sim._native_move_end()
	f.index = int(f.index) + 1
	f.picked = []


static func is_fen_hand(d: Dictionary) -> bool:
	return d.get("kind") == ASK and d.get("effect") == FEN and d.get("stage") == FEN_HAND


static func fen_edit(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	var target := int(d.get("actor", -1))
	if not sim._native_107_skill_cast_rules() or not is_fen_hand(d) or f.get("kind") != FRAME \
			or f.get("effect") != FEN or f.get("step") != FEN_HAND or target != int(f.get("target", -1)) \
			or not sim._present(target):
		return {}
	var picked: Array = f.picked
	var hand: Array = sim._players[target].hand
	var remaining := 4 - picked.size()
	if remaining < 1 or hand.size() <= 4:
		return {}
	var legal: Array[int] = []
	for id: int in hand:
		if id not in picked:
			legal.append(id)
	var spec := MaterialEdit.make(legal, remaining, remaining)
	if not spec.is_empty():
		spec.can_cancel = false
	return spec


static func step(sim, f: Dictionary) -> void:
	var stage := String(f.step)
	var actor := int(f.source)
	if int(f.index) == f.seats.size():
		match stage:
			"fen_hits":
				f.step = "fen_equip"
			"fen_equip":
				f.step = FEN_HAND
			_:
				sim._frames.pop_back()
				if sim._present(actor):
					Reaction._flip(sim, actor, FEN)
				return
		f.index = 0
		return
	var target := int(f.seats[int(f.index)])
	if not sim._present(target):
		f.index = int(f.index) + 1
		return
	match stage:
		"fen_hits":
			f.index = int(f.index) + 1
			sim._new_frame("damage", {"source": actor, "target": target, "effect": FEN, "material": -1, "amount": 1})
		"fen_equip":
			f.index = int(f.index) + 1
			_equipments(sim, target)
		FEN_HAND:
			var ids: Array = sim._players[target].hand
			if ids.size() <= 4:
				_discard_hand(sim, f, target, ids.duplicate())
			else:
				f.target = target
				var opts: Array[Dictionary] = Ledger._select(sim, f, ids.filter(func(id: int) -> bool: return id not in f.picked))
				Ledger.ask(sim, f, target, opts, false, ASK)
				sim._choice.selected_count = f.picked.size()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == MaterialEdit.COMMIT and sim._native_107_skill_cast_rules():
		var combined: Array = f.picked.duplicate()
		combined.append_array(op.materials)
		_discard_hand(sim, f, actor, combined)
		return
	# The existing table still selects one held card at a time. Those
	# compatibility picks remain a draft; no card moves before all four.
	f.picked.append(int(op.card))
	if f.picked.size() == 4:
		_discard_hand(sim, f, actor, f.picked)
