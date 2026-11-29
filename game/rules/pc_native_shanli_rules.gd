extends RefCounted
## Original PC: BaiYi / JingLue / ShanLi. Seat order is a permutation of IDs;
## seats referenced by commands, owned cards and pending effects never move.
const C := preload("res://content/identity_catalog.gd")
const Hero := preload("res://content/pc_hero_batch01.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Divine := preload("res://rules/pc_native_divine_awakening_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_shanli"
const ASK := "pc_native_shanli_choice"
const PLAY := "pc_native_shanli_play"
const BAI := "mobile_baiyi"
const JING := "mobile_jinglue"
const SHAN := "mobile_shanli"
const MARK := "b45_sishi"


static func _frame(sim, actor: int, skill: String, stage: String) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": skill, "step": stage})


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _mark(sim) -> Dictionary:
	return sim._v5_state.get(MARK, {})


static func _can_mark(sim, actor: int) -> bool:
	return (sim._has_skill(actor, JING) and _mark(sim).is_empty()
		and sim._players[actor].get("b45_jing_phase", -1) != _phase(sim)
		and Ledger.seats(sim, actor).any(func(seat: int) -> bool: return not sim._players[seat].hand.is_empty()))


static func append_play(sim, actor: int, choices: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	if (sim._has_skill(actor, BAI) and not p.get("b45_bai_spent", false)
			and int(p.hp) < int(p.max_hp) and Ledger.seats(sim, actor, false).size() >= 2):
		choices.append(sim._opt(PLAY, -1, -1, BAI, BAI))
	if _can_mark(sim, actor):
		choices.append(sim._opt(PLAY, -1, -1, JING, JING))


static func play(sim, actor: int, skill: String) -> void:
	_frame(sim, actor, skill, "bai_first" if skill == BAI else "jing_target")


static func _exchange(sim, first: int, second: int) -> void:
	var order: Array = sim._v5_state.get("b45_seating", [])
	if order.is_empty():
		order = range(sim._seat_count)
		sim._v5_state.b45_seating = order
	var a := order.find(first)
	var b := order.find(second)
	order[a] = second
	order[b] = first


static func _targets(sim, f: Dictionary, seats: Array) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for seat: int in seats:
		opts.append(sim._opt("choose_peer", -1, seat, f.effect, f.effect))
	return opts


static func _ask(sim, f: Dictionary, opts: Array[Dictionary], hint: String) -> void:
	sim._open(ASK, int(f.source), opts, f)
	sim._choice.stage = f.step
	sim._choice.hint = hint


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, SHAN):
		return false
	var p: Dictionary = sim._players[actor]
	var met: bool = p.get("b45_bai_spent", false) and p.get("b45_jing_peers", []).size() >= 2
	if SHAN in p.get("b39_awake_used", []) or not Divine.condition(sim, actor, SHAN, met):
		return false
	if sim._native_succession_hero_rules():
		Ledger.skill(sim, actor, SHAN)
	sim._emit("awaken", {"actor": actor, "skill": SHAN})
	Divine.max_hp(sim, actor, -1, SHAN)
	if sim._present(actor):
		_frame(sim, actor, SHAN, "shan_target")
	return true


static func _lord_options(sim, target: int) -> Array[String]:
	# The retail server picks three lord skills. Offer implemented ones only;
	# a seeded sample is retained in the decision frame for exact replay.
	var keys: Array[String] = []
	for key: String in Hero.LORD:
		if not sim._has_skill(target, key, true):
			keys.append(key)
	sim._rng.shuffle(keys)
	keys.resize(mini(3, keys.size()))
	return keys


static func cancel_use(sim, actor: int, ids: Array, effect: String) -> bool:
	var mark := _mark(sim)
	if mark.is_empty() or int(mark.target) != actor or int(mark.card) not in ids:
		return false
	var owner := int(mark.source)
	if not sim._present(owner) or not sim._has_skill(owner, JING):
		return false
	sim._v5_state.erase(MARK)
	Ledger.skill(sim, owner, JING)
	sim._emit("card_canceled", {"actor": owner, "target": actor, "skill": JING, "card": effect,
		"shown": sim._public_card(int(mark.card))})
	return true


static func cancel_card(sim, f: Dictionary) -> bool:
	if f.get("delay_resolution", false) or String(f.step) not in ["start", "sha_define", "sha_next"]:
		return false
	var actor := int(f.source)
	return actor >= 0 and cancel_use(sim, actor, f.get("materials", [int(f.get("material", -1))]), String(f.effect))


static func _reclaim(sim, row: Dictionary) -> void:
	var id := int(row.card)
	var owner := int(row.source)
	sim._v5_state.erase(MARK)
	Ledger.skill(sim, owner, JING)
	sim._emit("cards_revealed", {"actor": owner, "target": int(row.target), "skill": JING,
		"cards": [sim._public_card(id)]})
	sim._gain_hand(owner, id, JING)
	CV.after_gain(sim, owner, 1)


static func discard(sim, id: int) -> void:
	var row := _mark(sim)
	if row.is_empty() or int(row.card) != id or not sim._discard.has(id):
		return
	var owner := int(row.source)
	if not sim._present(owner) or not sim._has_skill(owner, JING):
		return
	sim._discard.erase(id)
	_reclaim(sim, row)


static func turn_end(sim, actor: int) -> void:
	var row := _mark(sim)
	if row.is_empty() or int(row.target) != actor or not sim._present(actor):
		return
	var owner := int(row.source)
	if not sim._present(owner) or not sim._has_skill(owner, JING):
		return
	var id := int(row.card)
	var p: Dictionary = sim._players[actor]
	var in_he := id in Ledger.he(sim, actor)
	if actor == owner and p.hand.has(id):
		sim._v5_state.erase(MARK)
		Ledger.skill(sim, owner, JING)
		sim._emit("cards_revealed", {"actor": owner, "target": actor, "skill": JING, "cards": [sim._public_card(id)]})
		return
	var is_lion := false
	if in_he:
		is_lion = sim._take(actor, id, not p.hand.has(id))
	elif sim._detach_judgment(actor, id).is_empty():
		return
	_reclaim(sim, row)
	if is_lion:
		sim._heal(actor, actor, "baiyin")


static func death(sim, seat: int) -> void:
	if int(_mark(sim).get("source", -1)) == seat:
		sim._v5_state.erase(MARK)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	match f.step:
		"bai_first", "bai_second":
			var choices := Ledger.seats(sim, actor, false)
			choices.erase(int(f.target))
			var opts := _targets(sim, f, choices)
			opts.append(sim._opt("pass"))
			_ask(sim, f, opts, "败移 · 选择要交换座次的第%s名其他角色" % ("一" if f.step == "bai_first" else "二"))
		"jing_target":
			var choices := Ledger.seats(sim, actor).filter(func(seat: int) -> bool: return not sim._players[seat].hand.is_empty())
			var opts := _targets(sim, f, choices)
			opts.append(sim._opt("pass"))
			_ask(sim, f, opts, "景略 · 选择要观看手牌的角色")
		"jing_card":
			var opts: Array[Dictionary] = []
			for id: int in sim._players[int(f.target)].hand:
				var face: Dictionary = sim._public_card(id)
				var op: Dictionary = sim._opt("jing_mark", id, int(f.target), JING, JING)
				op.label = "标记【%s】 %s%s" % [C.card_name(face.type, face.get("nature", "")),
					{"spade": "♠", "club": "♣", "heart": "♥", "diamond": "♦"}.get(face.suit, ""), face.rank]
				op.shown = face
				op.direct_material = true
				opts.append(op)
			_ask(sim, f, opts, "景略 · 选择一张牌标记为“死士”")
		"shan_target":
			_ask(sim, f, _targets(sim, f, Ledger.seats(sim, actor)), "擅立 · 选择一名角色获得主公技")
		"shan_skill":
			var opts: Array[Dictionary] = []
			for key: String in f.lord_options:
				var op: Dictionary = sim._opt("shan_grant", -1, int(f.target), SHAN, key)
				op.label = C.hero_skill_name(key)
				opts.append(op)
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_ask(sim, f, opts, "擅立 · 从三项主公技中选择一项")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	var p: Dictionary = sim._players[actor]
	match f.step:
		"bai_first":
			f.target = int(op.target)
			f.step = "bai_second"
		"bai_second":
			var first := int(f.target)
			var second := int(op.target)
			p.b45_bai_spent = true
			_exchange(sim, first, second)
			Ledger.skill(sim, actor, BAI)
			sim._emit("seat_exchange", {"actor": actor, "skill": BAI, "targets": [first, second]})
			sim._frames.pop_back()
		"jing_target":
			f.target = int(op.target)
			f.step = "jing_card"
		"jing_card":
			var target := int(f.target)
			var peers: Array = p.get("b45_jing_peers", [])
			if target not in peers:
				peers.append(target)
			p.b45_jing_peers = peers
			p.b45_jing_phase = _phase(sim)
			sim._v5_state[MARK] = {"source": actor, "target": target, "card": int(op.card)}
			Ledger.skill(sim, actor, JING)
			sim._emit("skill_mark", {"actor": actor, "target": target, "skill": JING, "mark": "死士", "amount": 1})
			sim._frames.pop_back()
		"shan_target":
			f.target = int(op.target)
			f.lord_options = _lord_options(sim, int(op.target))
			f.step = "shan_skill"
		"shan_skill":
			var target := int(f.target)
			var skill := String(op.skill)
			var chosen: Dictionary = sim._players[target]
			var lords: Array = chosen.get("b45_lord_grants", [])
			if skill not in lords:
				lords.append(skill)
			chosen.b45_lord_grants = lords
			chosen.b45_emote = "shanli"
			Turn.add_skill(sim, target, skill, SHAN)
			sim._emit("interaction_unlock", {"actor": actor, "target": target, "skill": SHAN, "set": "shanli"})
			sim._frames.pop_back()
