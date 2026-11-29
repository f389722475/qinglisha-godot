
extends RefCounted
## Native identities that change legality rather than just the resulting HP.
## The caller uses the same legality predicates for offers and enforcement.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Lords := preload("res://rules/pc_native_lord_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Battle := preload("res://rules/pc_native_battle_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const MouJia := preload("res://rules/pc_native_mougong_jiaxu_rules.gd")
const FRAME := "pc_native_restriction"
const ASK := "pc_native_restriction_choice"
const PLAY := "pc_native_restriction_start"
const FORCED := "pc_native_luanwu_sha"
const JUDGE := "pc_native_tieqi_judge"
const EQUIP_GROUPS := {"weapon": ["weapon"], "armor": ["armor"], "mount": ["offensive_mount", "defensive_mount"]}


static func _start(sim, actor: int, skill: String, fields: Dictionary = {}) -> void:
	var f := {"source": actor, "target": -1, "effect": skill}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _skill(sim, actor: int, skill: String) -> void:
	Battle.skill_event(sim, actor, skill)


static func _op(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional := false) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open(ASK, actor, opts, f)
	sim._choice.stage = f.step


static func _neighbors(sim, actor: int) -> Array[int]:
	var others: Array[int] = []
	for offset in range(1, sim._seat_count):
		var peer: int = sim._seat_offset(actor, offset)
		if sim._present(peer):
			others.append(peer)
	return others


static func peach_allowed(sim, actor: int) -> bool:
	if actor == sim._active or not sim._present(sim._active) or not sim._has_skill(sim._active, "wansha"):
		return true
	return sim._frames.any(func(f: Dictionary) -> bool: return f.kind == "rescue" and int(f.target) == actor)


static func closed(sim, actor: int, area: String) -> bool:
	return (sim._native_v5() and (sim._players[actor].get("v5_closed", []).has(area)
		or (area == "judgment" and sim._has_skill(actor, "qianjie"))))


static func material_allowed(sim, actor: int, id: int) -> bool:
	return not (sim._native_v5() and sim._players[actor].get("v5_no_hand_turn", -1) == sim._turn
		and sim._players[actor].hand.has(id))


static func _normally_reaches(sim, actor: int, target: int) -> bool:
	return sim._native_attack_contains(actor,target,sim._distance(actor, target) <= sim._attack_reach(actor, sim._equipment(actor, "weapon")))


static func target_allowed(sim, actor: int, target: int, effect: String, black := false) -> bool:
	if not sim._native_v5() or target < 0 or actor < 0:
		return true
	if (actor != target or sim._native_batch02_advanced()) and sim._hero_turn.get("v5_target_locks", {}).get(actor, []).has(target):
		return false
	if actor != target and actor == sim._active and sim._phase == "play" and sim._has_skill(actor, "chezheng") and not _normally_reaches(sim, target, actor):
		return false
	var kind: String = C.definition(effect).get("kind", "")
	if (kind == "delayed" and closed(sim, target, "judgment")) or (kind in ["delayed", "trick"] and black and sim._has_skill(target, "weimu")):
		return false
	return true


static func _pair_lock(sim, actor: int, target: int, key := "juzhan") -> void:
	if not sim._hero_turn.has("v5_target_locks"):
		sim._hero_turn.v5_target_locks = {}
	var map: Dictionary = sim._hero_turn.v5_target_locks
	if not map.has(actor):
		map[actor] = []
	if not map[actor].has(target):
		map[actor].append(target)
	sim._emit("target_locked", {"actor": actor, "target": target, "skill": key})


static func _abolish(sim, actor: int, slots: Array, key: String) -> void:
	var p: Dictionary = sim._players[actor]
	if not p.has("v5_closed"):
		p.v5_closed = []
	for slot: String in slots:
		if p.v5_closed.has(slot):
			continue
		p.v5_closed.append(slot)
		sim._emit("area_abolished", {"actor": actor, "skill": key, "slot": slot})
		if slot == "judgment":
			for row: Dictionary in p.judgment.duplicate():
				sim._remove_judgment(actor, int(row.id), key)
		else:
			sim._discard_equipment(actor, slot, key)


static func extra_sha(sim, actor: int) -> int:
	return int(sim._hero_turn.get("v5_jueyan_sha", 0)) if actor == sim._active and sim._phase == "play" else 0


static func hand_limit(sim, actor: int, base: int) -> int:
	return base + (int(sim._hero_turn.get("v5_jueyan_limit", 0)) if actor == sim._active else 0)


static func no_range(sim, actor: int, target: int) -> bool:
	if not sim._native_v5() or sim._active != actor:
		return false
	if sim._hero_turn.get("v5_xiongluan", -1) == target and target >= 0:
		return true
	return sim._phase == "play" and (sim._hero_turn.get("v5_jueyan_range", false)
		or (sim._sha_used > 0 and sim._has_skill(actor, "jie_paoxiao")))


static func long_trick(sim, actor: int, target: int) -> bool:
	if not sim._native_v5() or actor != sim._active:
		return false
	return ((target >= 0 and int(sim._hero_turn.get("v5_xiongluan", -1)) == target)
		or (sim._phase == "play" and sim._hero_turn.get("v5_jueyan_range", false)))


static func over_quota_target(sim, actor: int, target: int) -> bool:
	return sim._native_v5() and actor == sim._active and int(sim._hero_turn.get("v5_xiongluan", -1)) == target and target >= 0


static func prepare(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if not sim._has_skill(actor, "poshi") or p.get("v5_poshi", false):
		return false
	# This module is used by the identity decks pinned to Modes 15/16.
	# Neither deck enables treasure; do not require closing an absent
	# slot to awaken. Treasure-enabled modes need their own Jueyan table.
	var required := EQUIP_GROUPS.weapon + EQUIP_GROUPS.armor + EQUIP_GROUPS.mount
	if not sim._native_awaken_condition(actor, "poshi", int(p.hp) == 1 or required.all(func(slot: String) -> bool: return closed(sim, actor, slot))):
		return false
	p.v5_poshi = true
	_skill(sim, actor, "poshi")
	Reaction._vital_loss(sim, actor, "poshi")
	if sim._present(actor):
		sim._draw(actor, maxi(0, int(p.max_hp) - p.hand.size()))
		Turn.add_skill(sim, actor, "huairou", "poshi")
	return true


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, "luanwu") and not p.get("v5_luanwu_used", false):
		opts.append(sim._opt(PLAY, -1, -1, "luanwu", "luanwu"))
	if sim._native_batch02_tactics() and sim._has_skill(actor, MouJia.LUAN) and not p.get("b31_luan_used", false):
		opts.append(sim._opt(PLAY, -1, -1, MouJia.LUAN, MouJia.LUAN))
	if sim._has_skill(actor, "jueyan") and not p.get("v5_poshi", false) and not sim._hero_turn.used.has("jueyan"):
		for group: String in EQUIP_GROUPS:
			if EQUIP_GROUPS[group].any(func(slot: String) -> bool: return not closed(sim, actor, slot)):
				var op: Dictionary = sim._opt(PLAY, -1, actor, group, "jueyan")
				op.slot_group = group
				opts.append(op)
	if sim._has_skill(actor, "xiongluan") and not p.get("v5_xiongluan_used", false):
		for peer: int in _neighbors(sim, actor):
			opts.append(sim._opt(PLAY, -1, peer, "xiongluan", "xiongluan"))
	if sim._has_skill(actor, "yijue") and not sim._hero_turn.used.has("yijue") and not sim._owned_cards(actor).is_empty():
		for target: int in _neighbors(sim, actor):
			if not sim._players[target].hand.is_empty():
				opts.append(sim._opt(PLAY, -1, target, "yijue", "yijue"))
	if sim._has_skill(actor, "huairou"):
		for id: int in sim._owned_cards(actor):
			if C.definition(sim._cards[id].type).kind in sim._equip_slots():
				opts.append(sim._opt("recast", id, actor, sim._cards[id].type, "huairou"))


static func start_play(sim, actor: int, op: Dictionary) -> void:
	var key := String(op.skill)
	if key == MouJia.LUAN and sim._native_reaction_hero_rules():
		sim._emit("skill", {"actor": actor, "skill": key, "native_sound_time": 1})
	elif key != "yijue":
		_skill(sim, actor, key)
	match key:
		"yijue":
			_start(sim, actor, key, {"target": int(op.target), "step": "cost"})
		"luanwu", MouJia.LUAN:
			sim._players[actor]["b31_luan_used" if key == MouJia.LUAN else "v5_luanwu_used"] = true
			_start(sim, actor, key, {"left": _neighbors(sim, actor), "step": "next"})
		"jueyan":
			var group := String(op.slot_group)
			sim._hero_turn.used.jueyan = true
			_abolish(sim, actor, EQUIP_GROUPS[group], key)
			match group:
				"weapon": sim._hero_turn.v5_jueyan_sha = 3
				"armor":
					sim._hero_turn.v5_jueyan_limit = 3
					sim._draw(actor, 3)
				"mount": sim._hero_turn.v5_jueyan_range = true
		"xiongluan":
			sim._players[actor].v5_xiongluan_used = true
			_abolish(sim, actor, sim._equip_slots() + ["judgment"], key)
			sim._hero_turn.v5_xiongluan = int(op.target)
			sim._players[int(op.target)].v5_no_hand_turn = sim._turn
			sim._emit("hand_use_locked", {"actor": actor, "target": op.target, "skill": key})


static func _disabled(sim, source: int, target: int, skill: String) -> void:
	sim._players[target].v5_nonlocked_off = sim._turn
	sim._emit("nonlocked_disabled", {"actor": source, "target": target, "skill": skill})


static func sha_start(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if actor == sim._active and sim._phase == "play" and sim._hero_turn.get("v5_liyong_pending", false) and sim._has_skill(actor, "liyong"):
		sim._hero_turn.v5_liyong_pending = false
		f.v5_liyong = true
		f.v4_no_response = true
		_skill(sim, actor, "liyong")


static func sha_dodged(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if f.effect == "sha" and actor == sim._active and sim._phase == "play" and sim._has_skill(actor, "liyong"):
		sim._hero_turn.v5_liyong_pending = true


static func sha_target(sim, f: Dictionary, target: int) -> bool:
	var actor := int(f.source)
	var index := int(f.declare_index)
	if f.get("v5_liyong", false) and int(f.get("v5_liyong_index", -1)) != index and sim._present(target):
		f.v5_liyong_index = index
		_disabled(sim, actor, target, "liyong")
	if int(f.get("v5_juzhan_index", -1)) != index:
		f.v5_juzhan_index = index
		if sim._present(target) and sim._present(actor) and sim._has_skill(target, "juzhan") and not sim._players[target].get("v5_juzhan_yin", false):
			_start(sim, target, "juzhan", {"target": actor, "step": "yang"})
			return true
	if int(f.get("v5_tieqi_index", -1)) != index:
		f.v5_tieqi_index = index
		if sim._present(target) and sim._present(actor) and sim._has_skill(actor, "jie_tieqi"):
			_start(sim, actor, "jie_tieqi", {"target": target, "index": index})
			return true
	return false


static func before_card(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if (f.step == "sha_next" and int(f.index) == 0 and not f.get("v5_juzhan_source_done", false)
			and sim._present(actor) and sim._has_skill(actor, "juzhan") and sim._players[actor].get("v5_juzhan_yin", false)):
		f.v5_juzhan_source_done = true
		var peers: Array = f.sha_targets.filter(func(seat: int) -> bool:
			return sim._present(seat) and not sim._zone_choices(seat, true).is_empty())
		if not peers.is_empty():
			_start(sim, actor, "juzhan", {"eligible": peers, "step": "yin"})
			return true
	if f.step != "start" or not f.has("targets") or f.targets.size() < 2 or C.definition(f.effect).get("kind") != "trick":
		return false
	var cursor := int(f.get("v5_congjian_cursor", 0))
	while cursor < f.targets.size():
		var owner := int(f.targets[cursor])
		cursor += 1
		f.v5_congjian_cursor = cursor
		if not sim._present(owner) or not sim._has_skill(owner, "congjian") or sim._owned_cards(owner).is_empty():
			continue
		var others: Array = f.targets.filter(func(p: int) -> bool: return p != owner and sim._present(p))
		if not others.is_empty():
			_start(sim, owner, "congjian", {"eligible": others})
			return true
	return false


static func boost_hit(sim, card: Dictionary, hit: Dictionary) -> void:
	if (card.effect == "sha" and card.get("v5_heart_sha", false)
			and sim._hero_turn.get("v5_yijue_pair", []) == [int(card.source), int(card.target)]):
		hit.amount = int(hit.get("amount", 1)) + 1
	if card.get("v5_liyong", false):
		hit.amount = int(hit.get("amount", 1)) + 1
		hit.v5_liyong_hit = true


static func after_damage(sim, damage: Dictionary) -> bool:
	var source := int(damage.source)
	var target := int(damage.target)
	if (damage.get("v5_liyong_hit", false) and not damage.get("v5_liyong_paid", false)
			and source >= 0 and sim._present(source) and sim._present(target)):
		damage.v5_liyong_paid = true
		CV.lose_hp(sim, source, 1, "liyong")
		return true
	return false


static func judges(sim, f: Dictionary, actor: int, id: int, taken: bool) -> void:
	var suit := "" if id < 0 else Wu.suit(sim, actor, id, false, true)
	if id >= 0:
		sim._emit("judge", {"actor": actor, "effect": "jie_tieqi", "shown": Wu.face(sim, actor, id, true), "red": C.is_red(suit), "effective": true})
		if not taken:
			sim._to_discard(id, suit)
	f.suit = suit
	f.step = "tieqi_pay"


static func _deny_dodge(sim, f: Dictionary) -> void:
	sim._frames.pop_back()
	var parent: Dictionary = sim._frames.back()
	if not parent.has("v5_no_dodge"):
		parent.v5_no_dodge = []
	parent.v5_no_dodge.append(int(f.index))


static func _chezheng_peers(sim, actor: int) -> Array[int]:
	return _neighbors(sim, actor).filter(func(peer: int) -> bool: return not _normally_reaches(sim, peer, actor))


static func finish_play(sim, actor: int) -> bool:
	if not sim._has_skill(actor, "chezheng") or sim._hero_turn.get("v5_chezheng_asked", false):
		return false
	sim._hero_turn.v5_chezheng_asked = true
	var restricted := _chezheng_peers(sim, actor)
	if restricted.size() <= int(sim._hero_turn.get("v4_play_cards", 0)):
		return false
	var can_strip := restricted.filter(func(peer: int) -> bool: return not sim._zone_choices(peer, true, actor).is_empty())
	if can_strip.is_empty():
		return false
	_skill(sim, actor, "chezheng")
	_start(sim, actor, "chezheng", {"eligible": can_strip})
	return true


static func after_discard(sim, owner: int) -> bool:
	var n: int = sim._hero_turn.get("v4_discarded", []).size()
	if n <= 0 or sim._hero_turn.get("v5_kuizhu_asked", false) or not sim._has_skill(owner, "kuizhu"):
		return false
	sim._hero_turn.v5_kuizhu_asked = true
	var seats := _neighbors(sim, owner)
	seats.push_front(owner)
	var exact: Array[Array] = []
	for mask in range(1, 1 << seats.size()):
		var picked: Array[int] = []
		var sum := 0
		for bit in seats.size():
			if mask & (1 << bit):
				var peer := seats[bit]
				sum += int(sim._players[peer].hp)
				picked.append(peer)
		if sum == n:
			exact.append(picked)
	_start(sim, owner, "kuizhu", {"cap": n, "seats": seats, "exact": exact, "picked": []})
	return true


static func finish_card(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if (f.effect != "sha" or actor != sim._active or sim._phase != "play"
			or not sim._present(actor) or sim._effective_faction(actor) != "吴"):
		return false
	var ids: Array = f.get("materials", [int(f.material)]).filter(func(id: int) -> bool: return sim._ordering.has(id))
	if ids.is_empty():
		return false
	var seen: Array = f.get("v5_lijun_seen", [])
	for lord: int in sim._native_lord_seats("lijun"):
		if lord == actor or seen.has(lord):
			continue
		seen.append(lord)
		f.v5_lijun_seen = seen
		_start(sim, actor, "lijun", {"target": lord, "cards": ids})
		return true
	return false


static func _luan_near(sim, actor: int) -> Array[int]:
	var contenders := _neighbors(sim, actor)
	var closest := 999
	for peer: int in contenders:
		closest = mini(closest, sim._distance(actor, peer))
	return contenders.filter(func(peer: int) -> bool: return sim._distance(actor, peer) == closest)


static func _luan_step(sim, f: Dictionary) -> void:
	if f.get("b31_upgrade_pending", false):
		f.erase("b31_upgrade_pending")
		if MouJia.upgrade(sim, int(f.source)):
			return
	while not f.left.is_empty() and not sim._present(int(f.left[0])):
		f.left.pop_front()
	if f.left.is_empty():
		sim._frames.pop_back()
		return
	var actor := int(f.left[0])
	var opts: Array[Dictionary] = []
	for target: int in _luan_near(sim, actor):
		var responses: Array[Dictionary] = sim._responses(actor, "sha", true, target)
		var weapon: String = sim._equipment(actor, "weapon")
		for response: Dictionary in responses:
			if response.action == "pc_hero_guhuo_reply":
				if sim._sha_in_range(actor, target, weapon):
					var declaration := response.duplicate()
					declaration.target = target
					declaration.id += ":%d" % target
					opts.append(declaration)
				continue
			var id := int(response.card)
			if sim._sha_in_range(actor, target, "" if id == int(sim._players[actor].weapon) else weapon,
					id == int(sim._players[actor].offensive_mount), false, sim._native_sha_range_exempt(actor, id, response.skill),
					sim._native_sha_rank_range(actor, id)):
				opts.append(sim._response_sha_option("respond", actor, target, response))
		if sim._sha_in_range(actor, target, weapon):
			var local_opts: Array[Dictionary] = []
			Gear.append_spear(sim, local_opts, actor)
			for op: Dictionary in local_opts:
				opts.append(sim._opt("spear", -1, target, "sha", "zhangba"))
			Lords.append_response(sim, opts, actor, target, FORCED, f)
		sim._append_native_dao(opts, actor, "sha", target, FORCED)
	if opts.is_empty():
		luan_fail(sim, f)
	else:
		opts.append(sim._opt("pass"))
		sim._open(FORCED, actor, opts, f)


static func luan_fail(sim, f: Dictionary) -> void:
	var actor := int(f.left.pop_front())
	if f.has("hero_loan_failed"):
		f.erase("hero_loan_failed")
	if f.effect == MouJia.LUAN:
		f.b31_upgrade_pending = true
	CV.lose_hp(sim, actor, 1, String(f.effect))


static func luan_answer(sim, actor: int, target: int, ids: Array, key: String, provider := -1, nature := "") -> void:
	var f: Dictionary = sim._frames.back()
	f.left.pop_front()
	f.erase("hero_loan_failed")
	Gear.begin_sha(sim, actor, target, ids, key, false, [], false, 0, nature, provider)


static func _peers(sim, f: Dictionary, pool: Array) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for peer: int in pool:
		opts.append(_op(sim, f, "choose_peer", -1, peer))
	return opts


static func _cards(sim, f: Dictionary, owner: int, action := "select") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: int in sim._owned_cards(owner):
		result.append(_op(sim, f, action, id))
	return result


static func _kuizhu_choices(sim, f: Dictionary) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for target: int in f.seats:
		if f.picked.has(target):
			continue
		if f.form == "reward":
			if f.picked.size() < int(f.cap):
				opts.append(_op(sim, f, "choose_peer", -1, target))
		elif f.exact.any(func(group: Array) -> bool:
				return group.has(target) and f.picked.all(func(peer: int) -> bool: return group.has(peer))):
			opts.append(_op(sim, f, "choose_peer", -1, target))
	var can_commit: bool = not f.picked.is_empty() if f.form == "reward" else f.exact.any(func(group: Array) -> bool:
		return group.size() == f.picked.size() and f.picked.all(func(peer: int) -> bool: return group.has(peer)))
	if can_commit:
		opts.append(_op(sim, f, "commit"))
	return opts


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	match String(f.effect):
		"yijue":
			match String(f.step):
				"cost":
					_ask(sim, f, owner, _cards(sim, f, owner, "discard"), true)
				"reveal":
					for id: int in sim._players[target].hand:
						opts.append(_op(sim, f, "reveal_hand", id))
					_ask(sim, f, target, opts)
				"heal":
					if sim._can_recover(target):
						_ask(sim, f, owner, [_op(sim, f, "grant_heal", -1, target)], true)
					else:
						sim._frames.pop_back()
		"luanwu", MouJia.LUAN:
			_luan_step(sim, f)
		"juzhan":
			match String(f.step):
				"yang": _ask(sim, f, owner, [_op(sim, f, "invoke", -1, target)], true)
				"yin": _ask(sim, f, owner, _peers(sim, f, f.eligible), true)
				"steal": _ask(sim, f, owner, sim._zone_choices(target, true))
		"jie_tieqi":
			if f.step == "tieqi_pay":
				for id: int in sim._owned_cards(target):
					if Wu.suit(sim, target, id) == String(f.suit):
						opts.append(_op(sim, f, "discard", id))
				if opts.is_empty():
					_deny_dodge(sim, f)
				else:
					_ask(sim, f, target, opts, true)
			else:
				_ask(sim, f, owner, [_op(sim, f, "invoke", -1, target)], true)
		"congjian":
			if f.step == "gift":
				_ask(sim, f, owner, _peers(sim, f, f.eligible), true)
			else:
				_ask(sim, f, owner, _cards(sim, f, owner), true)
		"chezheng":
			if f.step == "strip":
				_ask(sim, f, owner, sim._zone_choices(target, true, owner))
			else:
				_ask(sim, f, owner, _peers(sim, f, f.eligible))
		"lijun":
			if f.step == "lord":
				_ask(sim, f, target, [_op(sim, f, "grant_draw", -1, owner)], true)
			else:
				_ask(sim, f, owner, [_op(sim, f, "yield_sha", -1, target)], true)
		"kuizhu":
			match String(f.step):
				"select":
					_ask(sim, f, owner, _kuizhu_choices(sim, f), true)
				"resolve":
					if f.picked.is_empty():
						sim._frames.pop_back()
						if f.self_loss and sim._present(owner):
							CV.lose_hp(sim, owner, 1, "kuizhu")
					else:
						var peer := int(f.picked.pop_front())
						if sim._present(peer):
							if f.form == "reward":
								sim._draw(peer, 1)
							else:
								sim._new_frame("damage", {"source": owner, "target": peer, "effect": "kuizhu", "material": -1})
				_:
					opts.append(_op(sim, f, "reward"))
					if not f.exact.is_empty():
						opts.append(_op(sim, f, "strike"))
					_ask(sim, f, owner, opts, true)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var action := String(op.action)
	var key := String(f.effect)
	var owner := int(f.source)
	var subject := int(f.target)
	var target := int(op.target)
	var id := int(op.card)
	if action == "pass":
		if key == "jie_tieqi" and f.step == "tieqi_pay":
			_deny_dodge(sim, f)
		else:
			sim._frames.pop_back()
		return
	match key:
		"yijue":
			match String(f.step):
				"cost":
					_skill(sim, owner, key)
					sim._hero_turn.used.yijue = true
					sim._discard_held(actor, id, key)
					f.step = "reveal"
				"reveal":
					var face: Dictionary = Wu.face(sim, actor, id)
					sim._emit("skill_reveal", {"actor": actor, "target": owner, "skill": key, "shown": face})
					if C.is_red(face.suit):
						sim._take(actor, id, true)
						sim._gain_hand(owner, id)
						f.step = "heal"
					else:
						sim._players[actor].v5_no_hand_turn = sim._turn
						_disabled(sim, owner, actor, key)
						sim._hero_turn.v5_yijue_pair = [owner, actor]
						sim._emit("hand_use_locked", {"actor": owner, "target": actor, "skill": key})
						sim._frames.pop_back()
				"heal":
					sim._frames.pop_back()
					sim._heal(owner, subject, key)
		"juzhan":
			match action:
				"invoke":
					_skill(sim, actor, key)
					sim._players[actor].v5_juzhan_yin = true
					_pair_lock(sim, subject, actor)
					sim._draw(actor, 1)
					sim._draw(subject, 1)
					sim._frames.pop_back()
				"choose_peer":
					f.target = target
					f.step = "steal"
				_:
					_skill(sim, actor, key)
					sim._players[actor].v5_juzhan_yin = false
					sim._snatch_card(actor, subject, op, key)
					_pair_lock(sim, actor, subject)
					sim._frames.pop_back()
		"jie_tieqi":
			if action == "invoke":
				_skill(sim, actor, key)
				_disabled(sim, actor, subject, key)
				Judge.begin_judge(sim, actor, JUDGE)
			else:
				sim._discard_held(actor, id, key)
				sim._frames.pop_back()
		"chezheng":
			if f.step == "strip":
				sim._remove_zone_card(subject, op, key, actor)
				sim._frames.pop_back()
			else:
				f.target = target
				f.step = "strip"
		"congjian":
			if f.step == "gift":
				_skill(sim, actor, key)
				var card := int(f.card)
				var eq: bool = C.definition(sim._cards[card].type).kind in sim._equip_slots()
				Turn._gift(sim, actor, target, [card], key)
				sim._draw(actor, 2 if eq else 1)
				sim._frames.pop_back()
			else:
				f.card = id
				f.step = "gift"
		"lijun":
			if action == "yield_sha":
				_skill(sim, subject, key)
				for card: int in f.cards:
					sim._ordering.erase(card)
					sim._gain_hand(subject, card)
					sim._settle_shown_material(card, &"gain", subject)
				sim._emit("skill_give", {"actor": owner, "target": subject, "amount": f.cards.size(), "skill": key})
				f.step = "lord"
			else:
				sim._draw(owner, 1)
				sim._frames.pop_back()
		"kuizhu":
			match action:
				"commit":
					_skill(sim, owner, key)
					f.self_loss = f.form == "strike" and f.picked.size() >= 2
					f.picked.sort_custom(func(x: int, y: int) -> bool: return sim._seat_delta(owner, x) < sim._seat_delta(owner, y))
					f.step = "resolve"
				"choose_peer":
					f.picked.append(target)
				_:
					f.form = action
					f.step = "select"
