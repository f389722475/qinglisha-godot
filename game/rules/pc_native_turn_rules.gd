
extends RefCounted
## Phase changes and owned zones for the native identity roster. All cards
## retain their physical IDs, even when moving through a general's pile.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Lords := preload("res://rules/pc_native_lord_rules.gd")
const Board := preload("res://rules/pc_country_wei_completion_rules.gd")
const Battle := preload("res://rules/pc_native_battle_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_turn"
const ASK := "pc_native_turn_choice"
const PLAY := "pc_native_turn_skill"
const PROVOKE := "pc_native_provoked_sha"
const JUDGE := "pc_native_field_judge"
const QIAO_NEXT := {"judge": "draw", "play": "discard", "discard": "end"}
const GONGXIN_MOVE := "pc_gongxin_move"
const GONGXIN_MOVE_PREFIX := GONGXIN_MOVE + ":"
const GONGXIN_DIRECTIONS := ["discard", "top"]


static func play_once_used(sim, key: String, since_107 := false) -> bool:
	# Only migrated clients use the play-window serial; legacy tapes recorded
	# these skills with a whole-turn Boolean and must retain those offers.
	if not sim._native_106_skill_cast_rules() or (since_107 and not sim._native_107_skill_cast_rules()):
		return sim._hero_turn.used.has(key)
	return sim._hero_turn.used.get(key, -1) == sim._v5_state.get("b9_phase", 0)


static func mark_play_once(sim, key: String, since_107 := false) -> void:
	var phase_based: bool = sim._native_106_skill_cast_rules() and (not since_107 or sim._native_107_skill_cast_rules())
	sim._hero_turn.used[key] = int(sim._v5_state.get("b9_phase", 0)) if phase_based else true


static func _start(sim, user: int, key: String, options: Dictionary = {}) -> void:
	var f := {"source": user, "target": -1, "effect": key}
	f.merge(options, true)
	sim._new_frame(FRAME, f)


static func _skill(sim, seat: int, key: String) -> void:
	Battle.skill_event(sim, seat, key)


static func _pick(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _ask(sim, f: Dictionary, opts: Array[Dictionary], actor: int, optional := false) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open(ASK, actor, opts, f)
	sim._choice.stage = f.step
	if f.has("phase"):
		sim._choice.skip_phase = f.phase


static func _gongxin_candidates(sim, target: int) -> Array[int]:
	var cards: Array[int] = []
	# UIGongXinDlg:380–390 explicitly enables black spades from either
	# Hongyan variant even when the inspection face still shows print color.
	for id: int in sim._players[target].hand:
		if Wu.suit(sim, target, id) == "heart":
			cards.append(id)
	return cards


static func gongxin_edit(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	var owner := int(f.get("source", -1))
	var target := int(f.get("target", -1))
	var stage := String(f.get("step", ""))
	if not sim._native_110_skill_cast_rules() or f.get("kind") != FRAME or f.get("effect") != "gongxin" \
			or stage not in ["start", "resolve"] or d.get("kind") != ASK or d.get("effect") != "gongxin" \
			or d.get("stage") != stage or int(d.get("actor", -1)) != owner or int(d.get("target", -1)) != target \
			or target == owner or not sim._present(owner) or not sim._present(target):
		return {}
	var cards := _gongxin_candidates(sim, target)
	if stage == "resolve":
		cards = cards.filter(func(id: int) -> bool: return id == int(f.revealed))
	return {"target": target, "cards": cards, "directions": GONGXIN_DIRECTIONS.duplicate(), "can_cancel": true}


static func gongxin_id(direction: String, id: int) -> String:
	return "%s%s:%d" % [GONGXIN_MOVE_PREFIX, direction, id]


static func gongxin_receipt(sim, f: Dictionary, d: Dictionary, wire: String) -> Dictionary:
	if not wire.begins_with(GONGXIN_MOVE_PREFIX) or wire.length() > 40:
		return {}
	var spec := gongxin_edit(sim, f, d)
	var pair := wire.trim_prefix(GONGXIN_MOVE_PREFIX).split(":")
	if spec.is_empty() or pair.size() != 2 or pair[0] not in GONGXIN_DIRECTIONS or not pair[1].is_valid_int():
		return {}
	var id := int(pair[1])
	var direction := String(pair[0])
	if id not in spec.cards or wire != gongxin_id(direction, id):
		return {}
	var option: Dictionary = _pick(sim, f, GONGXIN_MOVE, id, int(spec.target))
	option.id = wire
	option.direction = direction
	return option


static func _gongxin_finish(sim, actor: int, f: Dictionary, id: int, destination: String) -> void:
	var target := int(f.target)
	var key := String(f.effect)
	if sim._native_110_skill_cast_rules():
		# No spectator receives an intermediate private selection. Reveal
		# precisely the card whose final destination was just confirmed.
		sim._emit("cards_revealed", {"actor": actor, "target": target, "skill": key, "cards": [Wu.revealed_face(sim, target, id)]})
	if destination == "discard":
		sim._discard_held(target, id, key, false, false, actor)
	else:
		sim._take(target, id, true)
		sim._deck.push_front(id)
	sim._frames.pop_back()


static func _seen(sim, key: String) -> bool:
	if sim._hero_turn.asked.has(key):
		return true
	sim._hero_turn.asked[key] = true
	return false


static func _peers(sim, actor: int, exclude := true) -> Array[int]:
	var seats: Array[int] = []
	for offset in sim._seat_count:
		var seat: int = sim._seat_offset(int(sim._active), offset)
		if sim._present(seat) and (not exclude or seat != actor):
			seats.append(seat)
	return seats


static func _targets(sim, f: Dictionary, seats: Array, action := "turn_peer") -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for seat: int in seats:
		opts.append(_pick(sim, f, action, -1, seat))
	return opts


static func _cards(sim, f: Dictionary, ids: Array, action := "select") -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in ids:
		opts.append(_pick(sim, f, action, id))
	return opts


static func add_skill(sim, actor: int, key: String, reason: String) -> void:
	var p: Dictionary = sim._players[actor]
	if not p.has("hero_gained"):
		p.hero_gained = []
	if not p.hero_gained.has(key):
		p.hero_gained.append(key)
		sim._emit("skill_gained", {"actor": actor, "skills": [key], "reason": reason})


static func _awakening(sim, actor: int, key: String, gain: String) -> void:
	sim._players[actor]["awoke_" + key] = true
	_skill(sim, actor, key)
	if key == "ruoyu":
		sim._players[actor].max_hp += 1
		sim._emit("max_hp", {"actor": actor, "target": actor, "amount": 1, "card": key})
		sim._heal(actor, actor, key)
	else:
		Reaction._vital_loss(sim, actor, key)
	if sim._present(actor):
		add_skill(sim, actor, gain, key)


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, "zaoxian") and not p.get("awoke_zaoxian", false) and p.get("hero_fields", []).size() >= 3:
		_awakening(sim, actor, "zaoxian", "jixi")
		return true
	if (sim._has_skill(actor, "qinxue") and not p.get("awoke_qinxue", false)
			and sim._native_awaken_condition(actor, "qinxue", int(p.hand.size()) - int(p.hp) >= (2 if sim._seat_count >= 7 else 3))):
		_awakening(sim, actor, "qinxue", "gongxin")
		return true
	if (sim._native_lord_eligible(actor, "ruoyu") and not p.get("awoke_ruoyu", false)
			and not sim._players.any(func(other: Dictionary) -> bool: return other.alive and other.hp < p.hp)):
		_awakening(sim, actor, "ruoyu", "jijiang")
		return true
	var key := "jie_zhiji" if sim._has_skill(actor, "jie_zhiji") else "zhiji"
	if sim._has_skill(actor, key) and not p.get("awoke_" + key, false) and sim._native_awaken_condition(actor, key, p.hand.is_empty()):
		p["awoke_" + key] = true
		_start(sim, actor, key)
		return true
	return false


static func initial_marks(sim) -> void:
	for p: Dictionary in sim._players:
		if sim._has_skill(int(p.id), "huaiju"):
			p.hero_orange = 3
			_skill(sim, int(p.id), "huaiju")
			sim._emit("mark", {"actor": p.id, "kind_id": "orange", "amount": 3})


static func _has_huaiju(sim) -> bool:
	return sim._players.any(func(p: Dictionary) -> bool: return p.alive and sim._has_skill(int(p.id), "huaiju"))


static func _orange(sim, target: int, amount: int) -> void:
	var p: Dictionary = sim._players[target]
	p.hero_orange = int(p.get("hero_orange", 0)) + amount
	sim._emit("mark", {"actor": target, "kind_id": "orange", "amount": amount})


static func prevents_damage(sim, f: Dictionary) -> bool:
	var target := int(f.target)
	if int(sim._players[target].get("hero_orange", 0)) <= 0 or not _has_huaiju(sim):
		return false
	_orange(sim, target, -1)
	sim._emit("damage_prevented", {"actor": f.source, "target": target, "card": f.effect, "reason": "huaiju"})
	sim._frames.pop_back()
	return true


static func offer_phase(sim, actor: int, phase: String) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	if (sim._has_skill(actor, "qiaobian") and not p.hand.is_empty() and not _seen(sim, "qiaobian_" + phase)):
		_start(sim, actor, "qiaobian", {"phase": phase})
		return true
	match phase:
		"draw":
			if (sim._has_skill(actor, "zhenglun") and sim._has_skill(actor, "huaiju")
					and int(p.get("hero_orange", 0)) == 0 and not _seen(sim, "zhenglun")):
				_start(sim, actor, "zhenglun")
				return true
			if sim._has_skill(actor, "haoshi") and not _seen(sim, "haoshi"):
				_start(sim, actor, "haoshi")
				return true
		"play":
			var fangquan := "jie_fangquan" if sim._native_batch02() and sim._has_skill(actor, "jie_fangquan") else "fangquan"
			if sim._has_skill(actor, fangquan) and not _seen(sim, fangquan):
				_start(sim, actor, fangquan)
				return true
			if sim._has_skill(actor, "yili") and sim._has_skill(actor, "huaiju") and not _seen(sim, "yili"):
				_start(sim, actor, "yili")
				return true
	return false


static func draw_count(sim, actor: int, count: int) -> int:
	if count < 0:
		return count
	return count + (2 if sim._hero_turn.get("hero_haoshi", false) else 0) + int(
		int(sim._players[actor].get("hero_orange", 0)) > 0 and _has_huaiju(sim))


static func _lowest_peers(sim, actor: int) -> Array[int]:
	var peers := _peers(sim, actor)
	var least := 999
	for seat: int in peers:
		least = mini(least, sim._players[seat].hand.size())
	return peers.filter(func(seat: int) -> bool: return sim._players[seat].hand.size() == least)


static func after_draw(sim, actor: int) -> bool:
	var count: int = sim._players[actor].hand.size()
	if not sim._hero_turn.get("hero_haoshi", false) or count <= 5 or _lowest_peers(sim, actor).is_empty():
		return false
	_start(sim, actor, "haoshi", {"step": "beneficiary", "count": count / 2, "picked": []})
	return true


static func note_discard(sim, actor: int, id: int, from_hand: bool) -> void:
	if sim._phase != "discard" or actor != sim._active or sim._hero_turn.get("v4_limit_complete", false):
		return
	if not sim._hero_turn.has("v4_discarded"):
		sim._hero_turn.v4_discarded = []
		sim._hero_turn.v4_discarded_hand = []
	sim._hero_turn.v4_discarded.append(id)
	if from_hand:
		sim._hero_turn.v4_discarded_hand.append(id)


static func after_discard(sim, active: int) -> bool:
	var cards: Array = sim._hero_turn.get("v4_discarded", []).filter(func(id: int) -> bool: return sim._discard.has(id))
	var returnable: Array = cards.filter(func(id: int) -> bool: return sim._hero_turn.v4_discarded_hand.has(id))
	if returnable.is_empty():
		return false
	var cursor := int(sim._hero_turn.get("v4_guzheng_cursor", 1))
	while cursor < sim._seat_count:
		var listener: int = sim._seat_offset(active, cursor)
		cursor += 1
		sim._hero_turn.v4_guzheng_cursor = cursor
		if sim._present(listener) and sim._has_skill(listener, "guzheng"):
			_start(sim, listener, "guzheng", {"target": active, "cards": cards, "returnable": returnable})
			return true
	return false


static func offer_end(sim, actor: int) -> bool:
	if not sim._present(actor) or sim._hero_turn.get("turned_skip", false):
		return false
	if (sim._hero_turn.get("v4_fangquan", false) and sim._has_skill(actor, "fangquan")
			and not sim._players[actor].hand.is_empty() and not _seen(sim, "fangquan_gift")):
		_start(sim, actor, "fangquan", {"step": "cost"})
		return true
	if sim._has_skill(actor, "zhengu") and not _seen(sim, "zhengu"):
		_start(sim, actor, "zhengu")
		return true
	return false


static func offer_jie_fangquan(sim, actor: int) -> bool:
	if (sim._present(actor) and sim._hero_turn.get("b2_fangquan_limit", false)
			and sim._has_skill(actor, "jie_fangquan") and not sim._players[actor].hand.is_empty()
			and not _peers(sim, actor).is_empty() and not _seen(sim, "jie_fangquan_gift")):
		_start(sim, actor, "jie_fangquan", {"step": "cost"})
		return true
	return false


static func after_turn(sim, actor: int) -> bool:
	var cursor := int(sim._hero_turn.get("v4_zhengu_cursor", 0))
	while cursor < sim._seat_count:
		var who: int = sim._seat_offset(actor, cursor)
		cursor += 1
		sim._hero_turn.v4_zhengu_cursor = cursor
		var p: Dictionary = sim._players[who]
		if not p.has("v4_zhengu") or not sim._present(who) or not sim._has_skill(who, "zhengu"):
			continue
		var target := int(p.v4_zhengu)
		if actor == who and not p.get("v4_zhengu_initial", false):
			continue
		if actor != who and actor != target:
			continue
		p.v4_zhengu_initial = false
		if actor == target:
			p.erase("v4_zhengu")
		if not sim._present(target):
			continue
		var limit: int = p.hand.size()
		var held: int = sim._players[target].hand.size()
		if held < limit:
			sim._draw(target, maxi(0, mini(5, limit) - held))
		elif held > limit:
			_start(sim, who, "zhengu", {"target": target, "step": "trim", "count": held - limit})
			return true
	return false


static func take_turn(sim, actor: int, normal: int) -> Dictionary:
	var chosen := int(sim._hero_turn.get("v4_extra_to", -1))
	if chosen >= 0 and sim._present(chosen):
		if sim._hero_extra_origin < 0:
			sim._hero_extra_origin = actor
		return {"next": chosen, "extra": true}
	if sim._hero_extra_origin >= 0:
		normal = sim._next_normal_turn(sim._hero_extra_origin)
		sim._hero_extra_origin = -1
	return {"next": normal, "extra": false}


static func _field_moves(sim, skill := "qiaobian") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seats := _peers(sim, -1)
	for i in seats.size():
		for j in range(i + 1, seats.size()):
			for op: Dictionary in Board._moves(sim, seats[i], seats[j], skill):
				op.id += ":%d" % int(op.from)
				result.append(op)
	return result


static func _gift(sim, actor: int, target: int, ids: Array, skill: String) -> void:
	var lion := false
	for id: int in ids:
		lion = sim._take(actor, id) or lion
		sim._gain_hand(target, id)
	sim._emit("skill_give", {"actor": actor, "target": target, "skill": skill, "amount": ids.size()})
	if lion:
		sim._heal(actor, actor, "baiyin")


static func _can_provoke(sim, actor: int, target: int, key: String) -> bool:
	if key == "jie_tiaoxin":
		return true
	return sim._native_attack_contains(target,actor,sim._distance(target, actor) <= sim._attack_reach(target, sim._equipment(target, "weapon")))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	var others := _peers(sim, actor)
	var used: Dictionary = sim._hero_turn.used
	var zhijian := "jie_zhijian" if sim._native_batch02() and sim._has_skill(actor, "jie_zhijian") else "zhijian"
	if sim._has_skill(actor, zhijian):
		for id: int in p.hand:
			var slot: String = C.definition(sim._cards[id].type).kind
			if slot not in sim._equip_slots():
				continue
			for target: int in others:
				if int(sim._players[target][slot]) < 0 and not sim._native_area_closed(target, slot):
					opts.append(sim._opt(PLAY, id, target, zhijian, zhijian))
	if sim._has_skill(actor, "dimeng") and not used.has("dimeng"):
		var count: int = sim._owned_cards(actor).size()
		for first in others.size():
			for second in range(first + 1, others.size()):
				var a := others[first]
				var b := others[second]
				var diff := absi(int(sim._players[a].hand.size()) - int(sim._players[b].hand.size()))
				if diff <= count:
					var opt: Dictionary = sim._opt(PLAY, -1, a, "dimeng", "dimeng")
					opt.second = b
					opt.count = diff
					opt.id += ":%d" % b
					opts.append(opt)
	var gongxin_ready: bool = (int(used.get("gongxin", -1)) != int(sim._v5_state.get("b9_phase", 0))
		if sim._native_batch02_tactics() else not used.has("gongxin"))
	if sim._has_skill(actor, "gongxin") and gongxin_ready:
		for target: int in others:
			if not sim._players[target].hand.is_empty():
				opts.append(sim._opt(PLAY, -1, target, "gongxin", "gongxin"))
	if sim._has_skill(actor, "jie_kurou") and not used.has("jie_kurou"):
		for id: int in sim._owned_cards(actor):
			opts.append(sim._opt(PLAY, id, actor, "jie_kurou", "jie_kurou"))
	for key: String in ["tiaoxin", "jie_tiaoxin"]:
		if not sim._has_skill(actor, key) or used.has(key):
			continue
		for target: int in others:
			if _can_provoke(sim, actor, target, key):
				opts.append(sim._opt(PLAY, -1, target, key, key))
	if sim._has_skill(actor, "jixi"):
		for field: int in p.get("hero_fields", []):
			for target: int in others:
				if (not sim._zone_choices(target, true).is_empty() and not sim._native_blocked_target(target, "shunshou")
						and sim._distance(actor, target, false, true) <= 1):
					opts.append(sim._opt("use", field, target, "shunshou", "jixi"))


static func start_play(sim, actor: int, op: Dictionary) -> void:
	var key := String(op.skill)
	match key:
		"zhijian", "jie_zhijian":
			_skill(sim, actor, key)
			var id := int(op.card)
			sim._take(actor, id, true)
			sim._ordering.append(id)
			sim._equip_ordered(int(op.target), id)
			sim._draw(actor, 1)
		"dimeng":
			sim._hero_turn.used.dimeng = true
			_start(sim, actor, key, {"target": op.target, "second": op.second, "count": op.count, "picked": []})
		"gongxin":
			sim._hero_turn.used.gongxin = int(sim._v5_state.get("b9_phase", 0)) if sim._native_batch02_tactics() else true
			_skill(sim, actor, key)
			_start(sim, actor, key, {"target": op.target})
		"jie_kurou":
			sim._hero_turn.used.jie_kurou = true
			_skill(sim, actor, key)
			sim._discard_held(actor, int(op.card), key)
			CV.lose_hp(sim, actor, 1, key)
		"tiaoxin", "jie_tiaoxin":
			sim._hero_turn.used[key] = true
			_skill(sim, actor, key)
			_start(sim, actor, key, {"target": op.target, "step": "forced"})


static func offer_xiangle(sim, f: Dictionary, target: int) -> bool:
	var index := int(f.declare_index)
	if int(f.get("v4_xiangle", -1)) == index or not sim._present(target) or not sim._has_skill(target, "xiangle"):
		return false
	f.v4_xiangle = index
	_skill(sim, target, "xiangle")
	_start(sim, int(f.source), "xiangle", {"target": target, "idx": index})
	return true


static func _record_field(sim, seat: int, id: int) -> void:
	var p: Dictionary = sim._players[seat]
	if not p.has("hero_fields"):
		p.hero_fields = []
	p.hero_fields.append(id)
	sim._native_pile_changed(false)
	sim._emit("hero_pile_added", {"actor": seat, "pile": "field", "shown": sim._public_card(id)})


static func distance_bonus(sim, actor: int, spend_field: bool) -> int:
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, "tuntian") or sim._has_skill(actor, "jie_tuntian"):
		return maxi(0, int(p.get("hero_fields", []).size()) - int(spend_field))
	return 0


static func _field_loss(sim, actor: int) -> void:
	if (sim._present(actor) and actor != sim._active and (sim._has_skill(actor, "tuntian") or sim._has_skill(actor, "jie_tuntian"))
			and not sim._hero_pending.has([actor, "tuntian"])):
		sim._hero_pending.append([actor, "tuntian"])


static func drain_field(sim, actor: int) -> bool:
	if not sim._present(actor) or (sim._deck.is_empty() and sim._discard.is_empty()):
		return false
	var key := "jie_tuntian" if sim._has_skill(actor, "jie_tuntian") else "tuntian"
	if not sim._has_skill(actor, key):
		return false
	_start(sim, actor, key)
	return true


static func judged(sim, f: Dictionary, actor: int, id: int, taken: bool) -> void:
	sim._frames.pop_back()
	if id < 0:
		return
	var heart := Wu.suit(sim, actor, id, false, true) == "heart"
	sim._emit("judge", {"actor": actor, "effect": f.effect, "shown": Wu.face(sim, actor, id, true),
		"red": C.is_red(Wu.suit(sim, actor, id, false, true)), "effective": not heart})
	if taken:
		return
	if not heart:
		_record_field(sim, actor, id)
	elif f.effect == "jie_tuntian":
		sim._gain_hand(actor, id)
		sim._emit("gain", {"actor": actor, "skill": f.effect, "amount": 1, "shown": sim._public_card(id)})
	else:
		sim._to_discard(id)


static func cleanup(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	for id: int in p.get("hero_fields", []):
		sim._to_discard(id)
	p.erase("hero_fields")


static func after_hp_loss(sim, actor: int, amount: int) -> void:
	if sim._has_skill(actor, "zhajiang") and amount > 0:
		_start(sim, actor, "zhajiang", {"count": amount})


static func red_sha(sim, actor: int) -> bool:
	return (sim._native_v4() and actor == sim._active
		and sim._hero_turn.get("v4_zhajiang", 0) > 0 and sim._has_skill(actor, "zhajiang"))


static func _qiao_skip(sim, owner: int, f: Dictionary, id: int) -> void:
	_skill(sim, owner, "qiaobian")
	sim._discard_held(owner, id, "qiaobian")
	sim._emit("phase_skipped", {"actor": owner, "phase": f.phase, "card": "qiaobian"})
	match String(f.phase):
		"draw":
			sim._native_skip_draw(owner)
			f.step = "qiao_steal"
			f.picked = []
		"play":
			sim._advance_phase("discard")
			f.step = "qiao_move"
		_:
			sim._advance_phase(QIAO_NEXT[f.phase])
			sim._frames.pop_back()


static func _pay_provoked_sha(sim, f: Dictionary) -> void:
	if not sim._native_v5() and not sim._sha_in_range(int(f.target), int(f.source), sim._equipment(int(f.target), "weapon")):
		f.step = "strip"
		return
	var seat := int(f.target)
	var victim := int(f.source)
	var opts: Array[Dictionary] = sim._responses(seat, "sha", true, victim).filter(func(op: Dictionary) -> bool:
		var id := int(op.card)
		if op.action == "pc_hero_guhuo_reply":
			return false
		var weapon: String = "" if int(sim._players[seat].weapon) == id else sim._equipment(seat, "weapon")
		return sim._sha_in_range(seat, victim, weapon, int(sim._players[seat].offensive_mount) == id, false,
			sim._native_sha_range_exempt(seat, id, op.skill), sim._native_sha_rank_range(seat, id)))
	if not sim._native_v5() or sim._sha_in_range(seat, victim, sim._equipment(seat, "weapon")):
		Gear.append_spear(sim, opts, seat)
		Lords.append_response(sim, opts, seat, victim, PROVOKE, f)
		if sim._native_v5():
			sim._native_bluff_target(opts, seat, victim)
	sim._append_native_dao(opts, seat, "sha", victim, PROVOKE)
	if opts.is_empty():
		f.step = "strip"
	else:
		opts.append(sim._opt("pass"))
		sim._open(PROVOKE, seat, opts, f)


static func provoke_reply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		f.step = "strip"
	else:
		provoked_sha(sim, actor, op.get("materials", [int(op.card)]), String(op.skill), -1, String(op.get("nature", "")))


static func provoked_sha(sim, actor: int, cards: Array, skill: String, provider := -1, nature := "") -> void:
	var f: Dictionary = sim._frames.pop_back()
	Gear.begin_sha(sim, actor, int(f.source), cards, skill, false, [], false, 0, nature, provider)


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	var state: Dictionary = sim._players[owner]
	var opts: Array[Dictionary] = []
	match String(f.effect):
		"qiaobian":
			match String(f.step):
				"qiao_move":
					opts = _field_moves(sim)
				"qiao_steal":
					for seat: int in _peers(sim, owner):
						if not sim._players[seat].hand.is_empty() and not f.picked.has(seat) and f.picked.size() < 2:
							opts.append(_pick(sim, f, "turn_peer", -1, seat))
					if not f.picked.is_empty():
						opts.append(_pick(sim, f, "commit"))
				_:
					opts = _cards(sim, f, state.hand, "discard")
			_ask(sim, f, opts, owner, true)
		"tuntian", "jie_tuntian", "zhenglun":
			_ask(sim, f, [_pick(sim, f, "invoke")], owner, true)
		"zhiji", "jie_zhiji":
			opts.append(_pick(sim, f, "draw_two"))
			if sim._can_recover(owner):
				opts.append(_pick(sim, f, "recover"))
			_ask(sim, f, opts, owner)
		"haoshi":
			if f.step == "beneficiary":
				_ask(sim, f, _targets(sim, f, _lowest_peers(sim, owner)), owner)
			elif f.step == "pay":
				_ask(sim, f, _cards(sim, f, state.hand.filter(func(id: int) -> bool: return not f.picked.has(id))), owner)
			else:
				_ask(sim, f, [_pick(sim, f, "invoke")], owner, true)
		"dimeng":
			if int(f.count) == 0:
				_swap(sim, f)
			else:
				_ask(sim, f, _cards(sim, f, sim._owned_cards(owner).filter(func(id: int) -> bool: return not f.picked.has(id))), owner, true)
		"guzheng":
			if f.step == "claim":
				_ask(sim, f, [_pick(sim, f, "claim_rest")], owner, true)
			else:
				_ask(sim, f, _cards(sim, f, f.returnable, "return_card"), owner, true)
				sim._choice.materials = f.cards.map(func(id: int) -> Dictionary: return sim._public_card(id))
		"fangquan", "jie_fangquan":
			match String(f.step):
				"cost":
					_ask(sim, f, _cards(sim, f, state.hand), owner, true)
				"gift":
					_ask(sim, f, _targets(sim, f, _peers(sim, owner)), owner, true)
				_:
					_ask(sim, f, [_pick(sim, f, "invoke")], owner, true)
		"xiangle":
			var basic: Array = state.hand.filter(func(id: int) -> bool: return C.definition(sim._cards[id].type).kind == "basic")
			if basic.is_empty():
				_skip_sha(sim, f)
			else:
				_ask(sim, f, _cards(sim, f, basic, "discard"), owner, true)
		"yili":
			if f.step == "gift":
				_ask(sim, f, _targets(sim, f, _peers(sim, owner)), owner, true)
			else:
				opts.append(_pick(sim, f, "lose_hp"))
				if int(state.get("hero_orange", 0)) > 0:
					opts.append(_pick(sim, f, "use_orange"))
				_ask(sim, f, opts, owner, true)
		"gongxin":
			if f.step == "resolve":
				_ask(sim, f, [_pick(sim, f, "discard_revealed"), _pick(sim, f, "top_revealed")], owner,
					sim._native_110_skill_cast_rules())
			else:
				var kept: Array = sim._players[target].hand
				if sim._native_110_skill_cast_rules():
					for id: int in _gongxin_candidates(sim, target):
						opts.append(_pick(sim, f, "reveal_card", id))
				else:
					for id: int in kept:
						if Wu.revealed_face(sim,target,id).suit == "heart":
							opts.append(_pick(sim, f, "reveal_card", id))
				_ask(sim, f, opts, owner, true)
				sim._choice.materials = kept.map(func(id: int) -> Dictionary: return Wu.revealed_face(sim,target,id))
		"zhengu":
			if f.step == "trim":
				_ask(sim, f, _cards(sim, f, sim._players[target].hand, "discard"), target)
			else:
				_ask(sim, f, _targets(sim, f, _peers(sim, owner)), owner, true)
		"zhajiang":
			sim._frames.pop_back()
			if sim._present(owner) and sim._has_skill(owner, "zhajiang"):
				_skill(sim, owner, "zhajiang")
				sim._draw(owner, int(f.count) * 3)
				if sim._active == owner and sim._phase == "play":
					sim._hero_turn.v4_zhajiang = int(sim._hero_turn.get("v4_zhajiang", 0)) + int(f.count)
		"tiaoxin", "jie_tiaoxin":
			if f.step == "forced":
				_pay_provoked_sha(sim, f)
			else:
				opts = sim._zone_choices(target, true, owner)
				if opts.is_empty():
					sim._frames.pop_back()
				else:
					_ask(sim, f, opts, owner)


static func _swap(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var first := int(f.target)
	var second := int(f.second)
	_skill(sim, owner, "dimeng")
	for id: int in f.picked:
		sim._discard_held(owner, id, "dimeng")
	var a: Array = sim._players[first].hand.duplicate()
	var b: Array = sim._players[second].hand.duplicate()
	for id: int in a:
		sim._take(first, id, false, false)
	for id: int in b:
		sim._take(second, id, false, false)
	sim._players[first].hand.assign(b)
	sim._players[second].hand.assign(a)
	sim._native_finish_hand_loss(first, a.size())
	sim._native_finish_hand_loss(second, b.size())
	sim._emit("skill_exchange", {"actor": owner, "target": first, "second": second,
		"counts": [a.size(), b.size()], "skill": "dimeng"})
	sim._frames.pop_back()


static func _skip_sha(sim, f: Dictionary) -> void:
	sim._frames.pop_back()
	var pending: Dictionary = sim._frames.back()
	if not pending.has("v4_sha_ignored"):
		pending.v4_sha_ignored = []
	pending.v4_sha_ignored.append(int(f.idx))
	sim._emit("card_ineffective", {"actor": f.source, "target": f.target, "card": "sha", "skill": "xiangle"})


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var key := String(f.effect)
	var action := String(op.action)
	var id := int(op.card)
	var target := int(op.target)
	if action == "pass":
		if key == "xiangle":
			_skip_sha(sim, f)
		else:
			sim._frames.pop_back()
		return
	match key:
		"qiaobian":
			if f.step == "qiao_move":
				Board._move_field(sim, actor, op)
				sim._frames.pop_back()
			elif f.step == "qiao_steal":
				if action == "commit":
					for other: int in f.picked:
						sim._snatch_card(actor, other, {"action": "hidden", "card": -1}, key)
					sim._frames.pop_back()
				else:
					f.picked.append(target)
			else:
				_qiao_skip(sim, actor, f, id)
		"haoshi":
			match String(f.step):
				"beneficiary":
					f.target = target
					f.step = "pay"
				"pay":
					f.picked.append(id)
					if f.picked.size() == int(f.count):
						_gift(sim, actor, int(f.target), f.picked, key)
						sim._frames.pop_back()
				_:
					_skill(sim, actor, key)
					sim._hero_turn.hero_haoshi = true
					sim._frames.pop_back()
		"dimeng":
			f.picked.append(id)
			if f.picked.size() == int(f.count):
				_swap(sim, f)
		"guzheng":
			if f.step == "claim":
				var gained := 0
				for rest: int in f.cards:
					if sim._discard.has(rest):
						sim._discard.erase(rest)
						sim._gain_hand(actor, rest)
						gained += 1
				if gained > 0:
					sim._emit("gain", {"actor": actor, "amount": gained, "skill": key})
				sim._frames.pop_back()
			else:
				_skill(sim, actor, key)
				sim._discard.erase(id)
				sim._gain_hand(int(f.target), id)
				sim._emit("guzheng_return", {"actor": actor, "target": f.target, "shown": sim._public_card(id)})
				f.cards.erase(id)
				if f.cards.is_empty():
					sim._frames.pop_back()
				else:
					f.step = "claim"
		"fangquan", "jie_fangquan":
			match String(f.step):
				"cost":
					f.cost = id
					f.step = "gift"
				"gift":
					sim._discard_held(actor, int(f.cost), key)
					sim._hero_turn.v4_extra_to = target
					sim._emit("extra_turn", {"actor": actor, "target": target, "skill": key})
					sim._frames.pop_back()
				_:
					_skill(sim, actor, key)
					if key == "jie_fangquan":
						sim._hero_turn.b2_fangquan_limit = true
					else:
						sim._hero_turn.v4_fangquan = true
					sim._emit("phase_skipped", {"actor": actor, "phase": "play", "skill": key})
					sim._frames.pop_back()
					sim._advance_phase("discard")
		"xiangle":
			sim._discard_held(actor, id, key)
			sim._frames.pop_back()
		"yili":
			if f.step != "gift":
				f.cost = action
				f.step = "gift"
			else:
				_skill(sim, actor, key)
				sim._frames.pop_back()
				if f.cost == "use_orange":
					_orange(sim, actor, -1)
				else:
					CV.lose_hp(sim, actor, 1, key)
				_orange(sim, target, 1)
		"zhenglun":
			_skill(sim, actor, key)
			_orange(sim, actor, 1)
			sim._emit("phase_skipped", {"actor": actor, "phase": "draw", "skill": key})
			sim._frames.pop_back()
			sim._native_skip_draw(actor)
		"tuntian", "jie_tuntian":
			_skill(sim, actor, key)
			Judge.begin_judge(sim, actor, JUDGE)
		"zhiji", "jie_zhiji":
			sim._frames.pop_back()
			if action == "recover":
				sim._heal(actor, actor, key)
			else:
				sim._draw(actor, 2)
			_awakening(sim, actor, key, "jie_guanxing" if key == "jie_zhiji" else "guanxing")
		"gongxin":
			if action == GONGXIN_MOVE:
				_gongxin_finish(sim, actor, f, id, String(op.direction))
			elif f.step == "resolve":
				_gongxin_finish(sim, actor, f, int(f.revealed), "discard" if action == "discard_revealed" else "top")
			else:
				f.revealed = id
				f.step = "resolve"
				if not sim._native_110_skill_cast_rules():
					sim._emit("cards_revealed", {"actor": actor, "target": f.target, "skill": key, "cards": [Wu.revealed_face(sim,int(f.target),id)]})
		"zhengu":
			if f.step == "trim":
				sim._discard_held(actor, id, key)
				f.count -= 1
				if int(f.count) == 0:
					sim._frames.pop_back()
			else:
				_skill(sim, actor, key)
				sim._players[actor].v4_zhengu = target
				sim._players[actor].v4_zhengu_initial = true
				sim._frames.pop_back()
		"tiaoxin", "jie_tiaoxin":
			sim._remove_zone_card(int(f.target), op, key, actor)
			sim._frames.pop_back()
