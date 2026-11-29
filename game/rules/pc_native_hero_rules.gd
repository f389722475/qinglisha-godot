extends RefCounted
## Non-Guozhan retail skills. The match kernel owns prompts, card zones and RNG.
## Spell IDs and accepted effects are pinned by pc_hero_batch01.gd.

const C := preload("res://content/identity_catalog.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const Variants := preload("res://rules/pc_card_variant_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_hero_frame"
const CHOICE := "pc_hero_skill"
const ACTIVE := "pc_use_hero_skill"
const FANJIAN_PAIR := "jie_fanjian_give"
const TIANDU := "pc_hero_tiandu"


static func _new(sim, seat: int, skill: String, extra: Dictionary = {}) -> void:
	var fields := {"source": seat, "effect": skill}
	fields.merge(extra, true)
	sim._new_frame(FRAME, fields)


static func _trigger(sim, seat: int, skill: String) -> void:
	sim._emit("skill", {"actor": seat, "skill": skill})


static func _has_draw(sim) -> bool:
	return not sim._deck.is_empty() or not sim._discard.is_empty()


static func start_turn(sim, seat: int) -> bool:
	sim._hero_turn = {"turn": sim._turn, "sha_played": false, "asked": {}, "used": {},
		"draw_delta": 0, "luoyi": false, "luoshen_cards": [], "guanxing_bottom": false}
	sim._native_begin_charge_turn(seat)
	if not sim._present(seat):
		return false
	var current: Dictionary = sim._players[seat]
	current.erase("hero_jie_luoyi")
	if current.get("hero_face_down", false):
		current.hero_face_down = false
		sim._hero_turn.turned_skip = true
		sim._emit("turn_over", {"actor": seat, "face_down": false, "reason": "turn"})
		sim._emit("turn_skipped", {"actor": seat})
		sim._advance_phase("end")
		return true
	for delta in range(1, sim._seat_count):
		var owner: int = sim._seat_offset(seat, delta)
		if sim._present(owner) and current.hp > sim._players[owner].hp and sim._has_skill(owner, "wangzun"):
			var lord_bonus := int(current.role == "zhu")
			_trigger(sim, owner, "wangzun")
			sim._draw(owner, 1 + lord_bonus)
			if lord_bonus > 0:
				sim._hero_turn.wangzun_limit = int(sim._hero_turn.get("wangzun_limit", 0)) + lord_bonus
	if sim._native_sp_hidden_phases(seat):
		return false
	if sim._native_sp_early_play(seat) or sim._native_liuli_extra_play(seat):
		return true
	return prepare_after_start(sim, seat)


static func prepare_after_start(sim, seat: int) -> bool:
	if not sim._present(seat) or sim._native_sp_hidden_phases(seat):
		return false
	if sim._native_awaken(seat):
		return true
	if not _has_draw(sim):
		return false
	for skill: String in ["luoshen", "jie_luoshen", "guanxing", "jie_guanxing"]:
		if sim._has_skill(seat, skill):
			_new(sim, seat, skill)
			return true
	var p: Dictionary = sim._players[seat]
	if sim._has_skill(seat, "yinghun") and int(p.hp) < int(p.max_hp):
		_new(sim, seat, "yinghun", {"lost_hp": int(p.max_hp) - int(p.hp)})
		return true
	return false


static func record_card(sim, kind: String, event: Dictionary) -> void:
	if kind in ["use", "respond"] and sim._phase == "play" and int(event.get("actor", -1)) == sim._active and event.get("card") == "sha":
		sim._hero_turn.sha_played = true


static func draw_amount(sim, seat: int, ordinary: int) -> int:
	if not sim._hero_turn.asked.has("draw"):
		sim._hero_turn.asked.draw = true
		if sim._has_skill(seat, "tuxi") and not _tuxi_targets(sim, seat, []).is_empty():
			_new(sim, seat, "tuxi", {"picked": []})
			return -1
		if ordinary > 0 and sim._has_skill(seat, "jie_tuxi") and not _tuxi_targets(sim, seat, [], "jie_tuxi").is_empty():
			_new(sim, seat, "jie_tuxi", {"picked": [], "capacity": ordinary})
			return -1
		if ordinary > 0 and sim._has_skill(seat, "jie_luoyi") and _has_draw(sim):
			var cards: Array[int] = []
			for _i in 3:
				var card_id: int = sim._pop_draw()
				if card_id >= 0:
					cards.append(card_id)
			_new(sim, seat, "jie_luoyi", {"hero_private": cards, "replaced_draw": ordinary})
			sim._emit("cards_revealed", {"actor": seat, "skill": "jie_luoyi",
				"cards": cards.map(func(id: int) -> Dictionary: return sim._public_card(id))})
			return -1
		if sim._has_skill(seat, "jie_yingzi"):
			sim._hero_turn.draw_delta = 1
			_trigger(sim, seat, "jie_yingzi")
		else:
			for skill: String in ["luoyi", "yingzi"]:
				if sim._has_skill(seat, skill):
					_new(sim, seat, skill)
					return -1
		if sim._native_batch02() and sim._has_skill(seat, "dujin"):
			_new(sim, seat, "dujin")
			return -1
	return maxi(0, ordinary + int(sim._hero_turn.draw_delta))


static func offer_discard(sim, seat: int) -> bool:
	if sim._hero_turn.asked.has("keji") or sim._hero_turn.sha_played or not sim._has_skill(seat, "keji"):
		return false
	sim._hero_turn.asked.keji = true
	_new(sim, seat, "keji")
	return true


static func offer_end(sim, seat: int) -> bool:
	if sim._hero_turn.get("turned_skip", false) or sim._hero_turn.asked.has("end") or not _has_draw(sim):
		return false
	sim._hero_turn.asked.end = true
	if sim._hero_turn.guanxing_bottom and sim._has_skill(seat, "jie_guanxing"):
		sim._hero_turn.guanxing_bottom = false
		_new(sim, seat, "jie_guanxing", {"end_phase": true})
		return true
	for skill: String in ["biyue", "jie_biyue", "jushou"]:
		if sim._has_skill(seat, skill):
			_new(sim, seat, skill)
			return true
	return false


static func hand_limit(sim, seat: int, ordinary: int) -> int:
	var max_hp_limit: bool = sim._has_skill(seat, "jie_yingzi") or (sim._native_batch02() and seat == sim._active and sim._hero_turn.get("b2_fangquan_limit", false))
	var base := int(sim._players[seat].max_hp) if max_hp_limit else ordinary
	if sim._native_v3() and (seat != sim._active or sim._hero_turn.is_empty()):
		return maxi(0, base)
	return maxi(0, base - int(sim._hero_turn.get("wangzun_limit", 0))) + sim._hero_turn.get("luoshen_cards", []).size()


static func blocks_target(sim, target: int, effect: String) -> bool:
	if effect in ["shunshou", "lebu"]:
		return sim._has_skill(target, "qianxun")
	return effect in ["sha", "juedou"] and sim._players[target].hand.is_empty() and sim._has_skill(target, "kongcheng")


static func supply_reaches(sim, source: int, target: int) -> bool:
	if sim._has_skill(source, "duanliang"):
		return sim._distance(source, target) <= 2
	return sim._has_skill(source, "jie_duanliang") and sim._players[target].hand.size() >= sim._players[source].hand.size()


static func after_draw_skipped(sim, seat: int) -> void:
	for offset in range(1, sim._seat_count):
		var listener: int = sim._seat_offset(seat, offset)
		if sim._present(listener) and sim._has_skill(listener, "jiezhi"):
			_trigger(sim, listener, "jiezhi")
			sim._draw(listener, 1)


static func empowers_peach(sim, source: int, target: int) -> bool:
	if (source != target and sim._native_lord_eligible(target, "jiuyuan")
			and sim._effective_faction(source) == "吴"):
		_trigger(sim, target, "jiuyuan")
		return true
	return false


static func note_hand_loss(sim, seat: int, id: int, trigger: bool) -> void:
	if seat == sim._active and sim._hero_turn.has("luoshen_cards"):
		sim._hero_turn.luoshen_cards.erase(id)
	if trigger and sim._players[seat].hand.is_empty() and sim._present(seat) and sim._has_skill(seat, "lianying"):
		# Defer a loss trigger until the atomic move establishes the card's destination.
		sim._hero_pending.append([seat, "lianying"])


static func note_equip_loss(sim, seat: int) -> void:
	if sim._present(seat) and sim._has_skill(seat, "xiaoji"):
		sim._hero_pending.append([seat, "xiaoji"])


static func drain_losses(sim) -> void:
	while not sim._hero_pending.is_empty():
		var entry: Array = sim._hero_pending.pop_front()
		if String(entry[1]) in ["tuntian", "yajiao", "jiyuan", "jie_lianying"]:
			if sim._native_phase_queue(entry):
				return
			continue
		if String(entry[1]) in ["buqu_trim", "leiji", "jie_leiji"]:
			if sim._native_reaction_queued(int(entry[0]), String(entry[1])):
				return
			continue
		if sim._present(int(entry[0])) and _has_draw(sim) and (not sim._native_v3() or sim._has_skill(int(entry[0]), String(entry[1]))):
			_new(sim, int(entry[0]), String(entry[1]))
			return


static func append_play(sim, seat: int, options: Array[Dictionary]) -> void:
	if sim._has_skill(seat, "kurou"):
		options.append(sim._opt(ACTIVE, -1, seat, "kurou", "kurou"))
	if sim._has_skill(seat, "jie_niepan") and not sim._players[seat].get("hero_niepan_used", false):
		options.append(sim._opt(ACTIVE, -1, seat, "jie_niepan", "jie_niepan"))
	var used: Dictionary = sim._hero_turn.used
	if sim._has_skill(seat, "jie_guose") and not used.has("jie_guose") and not _guose_costs(sim, seat).is_empty():
		var clears := _guose_targets(sim)
		if not clears.is_empty():
			var clear: Dictionary = sim._opt(ACTIVE, -1, -1, "jie_guose", "jie_guose")
			clear.reachable = clears.map(func(o: Dictionary) -> int: return int(o.target))
			options.append(clear)
	for skill: String in ["zhiheng", "jie_zhiheng", "jieyin", "fanjian", "jie_fanjian", "qiangxi", "jie_qiangxi"]:
		if not sim._has_skill(seat, skill) or used.get(skill, false) == true:
			continue
		if skill == "jie_fanjian" and sim._native_jie_fanjian_pair():
			# One declaration, with both selections carried by a single legal option.
			for target in sim._players.size():
				if target == seat or not sim._present(target) or not sim._native_target_allowed(seat, target, skill):
					continue
				for id: int in sim._players[seat].hand:
					options.append(sim._opt(FANJIAN_PAIR, id, target, skill, skill))
			continue
		var available := false
		var targets: Array[Dictionary] = []
		match skill:
			"zhiheng", "jie_zhiheng": available = not _discardables(sim, seat).is_empty()
			"jieyin": available = sim._players[seat].hand.size() >= 2 and not _jieyin_targets(sim, seat).is_empty()
			"fanjian", "jie_fanjian": available = not sim._players[seat].hand.is_empty()
			_:
				targets = _qiangxi_targets(sim, seat, -1, skill)
				available = not targets.is_empty()
		if available:
			var option: Dictionary = sim._opt(ACTIVE, -1, -1, skill, skill)
			if not targets.is_empty():
				option.reachable = targets.map(func(item: Dictionary) -> int: return int(item.target))
			options.append(option)
	for skill: String in ["qingnang", "jie_qingnang"]:
		if not used.has(skill) and sim._has_skill(seat, skill):
			var hand: Array = sim._players[seat].hand
			if not hand.is_empty() and sim._players.any(func(p: Dictionary) -> bool:
					return sim._can_recover(int(p.id)) and (skill == "qingnang" or not used.get("qingnang_targets", []).has(p.id))):
				options.append(sim._opt(ACTIVE, -1, -1, skill, skill))
	if (not used.has("lijian") and sim._has_skill(seat, "lijian")
			and not _discardables(sim, seat).is_empty() and not _men(sim, seat, -1).is_empty()):
		options.append(sim._opt(ACTIVE, -1, -1, "lijian", "lijian"))


static func play(sim, seat: int, skill: String) -> void:
	if skill == "jie_niepan":
		_niepan(sim, seat, skill)
		return
	_new(sim, seat, skill, {"picked": []})
	if skill == "kurou":
		_trigger(sim, seat, skill)
		Variants.lose_hp(sim, seat, 1, skill)


static func _discardables(sim, seat: int) -> Array[int]:
	var p: Dictionary = sim._players[seat]
	var ids: Array[int] = p.hand.duplicate()
	for slot: String in sim._equip_slots():
		var id := int(p.get(slot, -1))
		if id >= 0:
			ids.append(id)
	return sim._native_sp_discard_cards(seat, ids)


static func _candidates(sim, ids: Array, skill: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in ids:
		opts.append(sim._opt("select", id, -1, skill, skill))
	return opts


static func _men(sim, seat: int, except: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		var target := int(p.id)
		if (target != seat and target != except and p.alive and sim._visible_sex(target) == 0
				and (except < 0 or not blocks_target(sim, target, "juedou"))):
			opts.append(sim._opt("select_target", -1, target, "lijian", "lijian"))
	# The first seat needs at least one legal second seat (which may be Kongcheng's owner when it isn't empty).
	if except < 0:
		if opts.size() < 2:
			return []
		var legal: Array[Dictionary] = opts.filter(func(op: Dictionary) -> bool: return not blocks_target(sim, op.target, "juedou"))
		if legal.is_empty():
			return []
		if legal.size() == 1:
			opts.erase(legal[0])
	return opts


static func _tuxi_targets(sim, seat: int, picked: Array, skill := "tuxi") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		var target := int(p.id)
		if target != seat and p.alive and not p.hand.is_empty() and not picked.has(target):
			result.append(sim._opt("select_target", -1, target, skill, skill))
	return result


static func _jieyin_targets(sim, seat: int) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		var target := int(p.id)
		if target != seat and sim._can_recover(target) and sim._visible_sex(target) == 0:
			options.append(sim._opt("select_target", -1, target, "jieyin", "jieyin"))
	return options


static func _qiangxi_targets(sim, seat: int, cost: int, skill: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	var p: Dictionary = sim._players[seat]
	var weapon: String = "" if int(p.weapon) == cost else sim._equipment(seat, "weapon")
	var reach: int = sim._attack_reach(seat, weapon)
	for other: Dictionary in sim._players:
		var target := int(other.id)
		if target != seat and other.alive and not sim._hero_turn.used.get("qiangxi_targets", []).has(target) and sim._native_attack_contains(seat,target,sim._distance(seat, target) <= reach):
			opts.append(sim._opt("select_target", cost, target, skill, skill))
	return opts


static func _ask(sim, seat: int, f: Dictionary, opts: Array[Dictionary], can_pass: bool) -> void:
	if can_pass:
		opts.append(sim._opt("pass"))
	sim._open(CHOICE, seat, opts, f)
	if f.effect == "jie_shensu":
		sim._choice.skip_phase = f.skip_phase


static func step(sim, f: Dictionary) -> void:
	var seat := int(f.source)
	var enemy := int(f.get("target", -1))
	var skill := String(f.effect)
	var opts: Array[Dictionary] = []
	var owner: Dictionary = sim._players[seat]
	if skill == "polu":
		_polu_step(sim, f)
		return
	if skill in ["qiangxi", "jie_qiangxi"] and f.step == "after_cost":
		sim._frames.pop_back()
		if sim._present(enemy):
			sim._new_frame("damage", {"source": seat, "target": enemy, "effect": skill, "material": -1})
		return
	if not owner.alive:
		sim._frames.pop_back()
		return
	match skill:
		"kurou":
			sim._frames.pop_back()
			sim._draw(seat, 2)
		"keji", "luoyi", "yingzi", "biyue", "jie_biyue", "lianying", "xiaoji", "liegong", "tieji", "niepan", "jie_niepan", "jushou", "jie_jiuyuan", "dujin":
			opts.append(sim._opt("invoke", -1, seat, skill, skill))
			_ask(sim, seat, f, opts, true)
		"jie_luoyi":
			opts.append(sim._opt("invoke", -1, seat, skill, skill))
			_ask(sim, seat, f, opts, true)
			sim._choice.materials = f.hero_private.map(func(id: int) -> Dictionary: return sim._public_card(id))
		"shensu", "jie_shensu":
			_shensu_step(sim, seat, f)
		"jianchu":
			_ask(sim, seat, f, sim._zone_choices(enemy, false, seat), true)
		"jie_guose":
			if not f.has("cost"):
				_ask(sim, seat, f, _candidates(sim, _guose_costs(sim, seat), skill), true)
			else:
				_ask(sim, seat, f, _guose_targets(sim), true)
		"guanxing", "jie_guanxing":
			_stargaze_step(sim, seat, f)
		"yiji", "jie_yiji":
			_yiji_step(sim, seat, f)
		"yinghun":
			_yinghun_step(sim, seat, f)
		"mengjin":
			_ask(sim, seat, f, sim._zone_choices(enemy, false, seat), true)
		"luoshen", "jie_luoshen":
			if _has_draw(sim):
				opts.append(sim._opt("invoke", -1, seat, skill, skill))
				_ask(sim, seat, f, opts, true)
			else:
				sim._frames.pop_back()
		"tuxi", "jie_tuxi":
			opts = _tuxi_targets(sim, seat, f.picked, skill)
			if f.picked.size() >= int(f.get("capacity", 2)) or opts.is_empty():
				sim._frames.pop_back()
			else:
				_ask(sim, seat, f, opts, true)
		"qingnang", "jie_qingnang":
			if not f.has("cost"):
				opts = _candidates(sim, owner.hand, skill)
			else:
				for p: Dictionary in sim._players:
					if sim._can_recover(int(p.id)) and (skill == "qingnang" or not sim._hero_turn.used.get("qingnang_targets", []).has(p.id)):
						opts.append(sim._opt("select_target", int(f.cost), int(p.id), skill, skill))
			_ask(sim, seat, f, opts, true)
		"lijian":
			opts = _men(sim, seat, int(f.get("first", -1))) if f.has("cost") else _candidates(sim, _discardables(sim, seat), skill)
			_ask(sim, seat, f, opts, true)
		"zhiheng", "jie_zhiheng", "jieyin":
			_discard_skill_step(sim, seat, f)
		"fanjian", "jie_fanjian":
			_suit_guess_step(sim, seat, f)
		"qiangxi", "jie_qiangxi":
			if f.has("cost"):
				_ask(sim, seat, f, _qiangxi_targets(sim, seat, int(f.cost), skill), true)
			else:
				for id: int in _discardables(sim, seat):
					if C.definition(sim._cards[id].type).kind != "weapon":
						continue
					var reachable := _qiangxi_targets(sim, seat, id, skill)
					if not reachable.is_empty():
						var option: Dictionary = sim._opt("select", id, -1, skill, skill)
						option.reachable = reachable.map(func(item: Dictionary) -> int: return int(item.target))
						opts.append(option)
				var hp: Dictionary = sim._opt("hp_cost", -1, -1, skill, skill)
				hp.reachable = _qiangxi_targets(sim, seat, -1, skill).map(func(item: Dictionary) -> int: return int(item.target))
				opts.append(hp)
				_ask(sim, seat, f, opts, true)
		"ganglie":
			match String(f.step):
				"start":
					opts.append(sim._opt("invoke", -1, enemy, skill, skill))
					_ask(sim, seat, f, opts, true)
				"reply":
					var hand: Array = sim._players[enemy].hand
					if hand.size() >= 2:
						opts = _candidates(sim, hand, skill)
					opts.append(sim._opt("take_damage", -1, enemy, skill, skill))
					_ask(sim, enemy, f, opts, false)
				"reply_second":
					for id: int in sim._players[enemy].hand:
						if id != int(f.first):
							opts.append(sim._opt("select", id, -1, skill, skill))
					_ask(sim, enemy, f, opts, false)
				_:
					sim._frames.pop_back()
		"yaowu", "jie_yaowu":
			opts.append(sim._opt("draw", -1, enemy, skill, skill))
			if sim._can_recover(enemy):
				opts.append(sim._opt("recover", -1, enemy, skill, skill))
			_ask(sim, enemy, f, opts, false)


static func apply(sim, seat: int, op: Dictionary, f: Dictionary) -> void:
	var action := String(op.action)
	var skill := String(f.effect)
	var owner := int(f.source)
	var enemy := int(f.get("target", -1))
	match skill:
		"jie_luoyi":
			_jie_luoyi_apply(sim, owner, action == "invoke", f)
			return
		"jie_jiuyuan":
			sim._frames.pop_back()
			if action == "invoke":
				_trigger(sim, enemy, skill)
				sim._heal(owner, enemy, skill)
				sim._draw(owner, 1)
			else:
				sim._heal(owner, owner)
			return
		"polu":
			_polu_apply(sim, op, f)
			return
	if action == "pass":
		sim._frames.pop_back()
		return
	match skill:
		"keji", "luoyi", "yingzi", "biyue", "jie_biyue", "lianying", "xiaoji":
			sim._frames.pop_back()
			_trigger(sim, owner, skill)
			if skill == "keji":
				sim._emit("phase_skipped", {"actor": owner, "phase": "discard", "skill": skill})
				sim._advance_phase("end")
			elif skill == "luoyi":
				sim._hero_turn.draw_delta = -1
				sim._hero_turn.luoyi = true
			elif skill == "yingzi":
				sim._hero_turn.draw_delta = 1
			else:
				var amount: int = 2 if skill == "xiaoji" or (skill == "jie_biyue" and sim._players[owner].hand.is_empty()) else 1
				sim._draw(owner, amount)
		"jushou":
			sim._frames.pop_back()
			_trigger(sim, owner, skill)
			sim._draw(owner, 3)
			sim._players[owner].hero_face_down = not sim._players[owner].get("hero_face_down", false)
			sim._emit("turn_over", {"actor": owner, "face_down": sim._players[owner].hero_face_down, "reason": skill})
		"shensu", "jie_shensu":
			_shensu_apply(sim, owner, op, f)
		"dujin":
			sim._frames.pop_back()
			_trigger(sim, owner, skill)
			var equipment := 0
			for slot: String in sim._equip_slots():
				if int(sim._players[owner][slot]) >= 0:
					equipment += 1
			sim._hero_turn.draw_delta += 1 + floori(equipment / 2.0)
		"jianchu":
			_jianchu_apply(sim, owner, enemy, op, f)
		"jie_guose":
			if action == "select":
				f.cost = int(op.card)
			else:
				sim._frames.pop_back()
				sim._hero_turn.used.jie_guose = true
				_trigger(sim, owner, skill)
				sim._discard_held(owner, int(f.cost), skill)
				sim._remove_judgment(int(op.target), int(op.card), skill)
				sim._draw(owner, 1)
		"guanxing", "jie_guanxing":
			_stargaze_apply(sim, owner, op, f)
		"yiji", "jie_yiji":
			_yiji_apply(sim, owner, op, f)
		"yinghun":
			_yinghun_apply(sim, seat, op, f)
		"mengjin":
			sim._frames.pop_back()
			_trigger(sim, owner, skill)
			sim._remove_zone_card(enemy, op, skill, owner)
		"niepan", "jie_niepan":
			sim._frames.pop_back()
			_niepan(sim, owner, skill)
		"luoshen", "jie_luoshen":
			_trigger(sim, owner, skill)
			Judge.begin_judge(sim, owner, "pc_hero_luoshen")
		"tieji":
			_trigger(sim, owner, skill)
			Judge.begin_judge(sim, owner, "pc_hero_tieji")
		"liegong":
			_trigger(sim, owner, skill)
			sim._frames.pop_back()
			sim._frames.back().hero_no_shan_target = enemy
		"tuxi", "jie_tuxi":
			if f.picked.is_empty():
				_trigger(sim, owner, skill)
				if skill == "tuxi":
					sim._hero_turn.draw_delta = -2
			if skill == "jie_tuxi":
				sim._hero_turn.draw_delta -= 1
			f.picked.append(int(op.target))
			sim._snatch_card(owner, int(op.target), {"action": "hidden", "card": -1}, skill)
		"qingnang", "jie_qingnang", "lijian":
			if action == "select":
				f.cost = int(op.card)
			elif skill == "lijian" and not f.has("first"):
				f.first = int(op.target)
			else:
				sim._frames.pop_back()
				var target := int(op.target)
				if skill == "jie_qingnang":
					var seen: Array = sim._hero_turn.used.get("qingnang_targets", [])
					seen.append(target)
					sim._hero_turn.used.qingnang_targets = seen
					if not C.is_red(sim._cards[int(f.cost)].suit):
						sim._hero_turn.used[skill] = true
				else:
					sim._hero_turn.used[skill] = true
				_trigger(sim, owner, skill)
				sim._discard_held(owner, int(f.cost), skill)
				if skill != "lijian":
					sim._heal(owner, target, skill)
				else:
					sim._new_frame("card", {"source": int(f.first), "target": target,
						"effect": "juedou", "material": -1, "pcgz_virtual": true})
					sim._emit("use", {"actor": int(f.first), "target": target, "card": "juedou",
						"virtual": true, "skill_form": "lijian", "materials": []})
		"zhiheng", "jie_zhiheng", "jieyin":
			_discard_skill_apply(sim, owner, op, f)
		"fanjian", "jie_fanjian":
			_suit_guess_apply(sim, seat, op, f)
		"qiangxi", "jie_qiangxi":
			if action in ["select", "hp_cost"]:
				f.cost = int(op.card)
			else:
				f.target = int(op.target)
				f.step = "after_cost"
				_trigger(sim, owner, skill)
				if skill == "qiangxi":
					sim._hero_turn.used[skill] = true
				else:
					if not sim._hero_turn.used.has("qiangxi_targets"):
						sim._hero_turn.used.qiangxi_targets = []
					sim._hero_turn.used.qiangxi_targets.append(f.target)
				if int(f.cost) >= 0:
					sim._discard_held(owner, int(f.cost), skill)
				else:
					Variants.lose_hp(sim, owner, 1, skill)
		"ganglie":
			if action == "invoke":
				_trigger(sim, owner, skill)
				Judge.begin_judge(sim, owner, "pc_hero_ganglie")
			elif action == "take_damage":
				sim._frames.pop_back()
				sim._new_frame("damage", {"source": owner, "target": enemy, "effect": skill, "material": -1})
			elif not f.has("first"):
				f.first = int(op.card)
				f.step = "reply_second"
			else:
				sim._frames.pop_back()
				sim._discard_held(enemy, int(f.first), skill, false, false, owner)
				sim._discard_held(enemy, int(op.card), skill, false, false, owner)
		"yaowu", "jie_yaowu":
			sim._frames.pop_back()
			if action == "recover":
				sim._heal(seat, seat, skill)
			else:
				sim._draw(seat, 1)


static func _guose_costs(sim, seat: int) -> Array[int]:
	return _discardables(sim, seat).filter(func(id: int) -> bool: return sim._cards[id].suit == "diamond")


static func _guose_targets(sim) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		if not p.alive:
			continue
		for entry: Dictionary in p.judgment:
			if sim._pending_effect(entry) == "lebu":
				result.append(sim._opt("select_target", int(entry.id), int(p.id), "lebu", "jie_guose"))
	return result


static func offer_shensu(sim, seat: int, phase: String) -> bool:
	var key := "jie_shensu" if sim._native_batch02() and sim._has_skill(seat, "jie_shensu") else "shensu"
	if not sim._has_skill(seat, key) or (phase == "discard" and key == "shensu") or sim._hero_turn.asked.has("shensu_" + phase):
		return false
	sim._hero_turn.asked["shensu_" + phase] = true
	if phase == "play" and _shensu_costs(sim, seat).is_empty():
		return false
	if _shensu_targets(sim, seat, key).is_empty():
		return false
	_new(sim, seat, key, {"skip_phase": phase})
	return true


static func _shensu_costs(sim, seat: int) -> Array[int]:
	return _discardables(sim, seat).filter(func(id: int) -> bool:
		return C.definition(sim._cards[id].type).kind in sim._equip_slots())


static func _shensu_targets(sim, seat: int, key: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		var target := int(p.id)
		var legal: bool = (target != seat and sim._present(target) and not blocks_target(sim, target, "sha")) if key == "shensu" else sim._sha_in_range(seat, target, "", false, false, true)
		if legal:
			result.append(sim._opt("select_target", -1, target, "sha", key))
	return result


static func _shensu_step(sim, seat: int, f: Dictionary) -> void:
	if f.skip_phase == "play" and not f.has("cost"):
		_ask(sim, seat, f, _candidates(sim, _shensu_costs(sim, seat), f.effect), true)
	else:
		_ask(sim, seat, f, _shensu_targets(sim, seat, f.effect), true)


static func _shensu_apply(sim, seat: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "select":
		f.cost = int(op.card)
		return
	sim._frames.pop_back()
	sim._hero_turn["shensu_skip_" + String(f.skip_phase)] = true
	if f.effect == "jie_shensu":
		sim._hero_turn.shensu_name = f.effect
	if f.has("cost"):
		sim._discard_held(seat, int(f.cost), f.effect)
	if f.skip_phase == "discard":
		sim._players[seat].hero_face_down = not sim._players[seat].get("hero_face_down", false)
		sim._emit("turn_over", {"actor": seat, "face_down": sim._players[seat].hero_face_down, "reason": f.effect})
	Gear.begin_sha(sim, seat, int(op.target), [], f.effect, false, [])


static func _jie_luoyi_apply(sim, seat: int, take: bool, f: Dictionary) -> void:
	sim._frames.pop_back()
	if take:
		_trigger(sim, seat, "jie_luoyi")
		sim._hero_turn.draw_delta = -int(f.replaced_draw)
		sim._players[seat].hero_jie_luoyi = true
	for id: int in f.hero_private:
		var type: String = sim._cards[id].type
		if take and (type == "juedou" or C.definition(type).kind in ["basic", "weapon"]):
			sim._gain_hand(seat, id)
		else:
			sim._to_discard(id)


static func offer_jie_jiuyuan(sim, actor: int, target: int) -> bool:
	if actor != target or sim._effective_faction(actor) != "吴":
		return false
	for lord: int in sim._native_lord_seats("jie_jiuyuan"):
		if actor != lord and sim._can_recover(lord) and sim._players[actor].hp > sim._players[lord].hp:
			_new(sim, actor, "jie_jiuyuan", {"target": lord})
			return true
	return false


static func _jianchu_apply(sim, seat: int, target: int, op: Dictionary, f: Dictionary) -> void:
	sim._frames.pop_back()
	var attack: Dictionary = sim._frames.back()
	_trigger(sim, seat, "jianchu")
	var removed: int = sim._remove_zone_card(target, op, "jianchu", seat)
	if removed < 0:
		return
	if C.definition(sim._cards[removed].type).kind in sim._equip_slots():
		var blocked: Array = attack.get("hero_jianchu_no_dodge", [])
		blocked.append(int(f.hit_index))
		attack.hero_jianchu_no_dodge = blocked
	else:
		var gained: Array[Dictionary] = []
		for id: int in attack.materials:
			if sim._ordering.has(id):
				sim._ordering.erase(id)
				sim._gain_hand(target, id)
				sim._settle_shown_material(id, &"take", target)
				gained.append(sim._public_card(id))
		if not gained.is_empty():
			sim._emit("jianchu_gained", {"actor": seat, "target": target, "skill": "jianchu", "cards": gained})


static func offer_polu(sim, source: int, target: int, reason: String) -> bool:
	var owners: Array[int] = []
	if source >= 0 and source != target and sim._present(source) and sim._has_skill(source, "polu"):
		owners.append(source)
	if sim._has_skill(target, "polu"):
		owners.append(target)
	if owners.is_empty():
		return false
	_new(sim, int(owners[0]), "polu", {"killer": source, "dead": target, "reason": reason,
		"owners": owners, "selected": []})
	return true


static func _polu_step(sim, f: Dictionary) -> void:
	if f.owners.is_empty():
		sim._frames.pop_back()
		sim._finish_death(int(f.killer), int(f.dead), String(f.reason))
		return
	var actor := int(f.owners[0])
	f.source = actor
	var opts: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		var target := int(p.id)
		if sim._present(target) and not f.selected.has(target):
			opts.append(sim._opt("select_target", -1, target, "polu", "polu"))
	if not f.selected.is_empty():
		opts.append(sim._opt("commit", -1, actor, "polu", "polu"))
	_ask(sim, actor, f, opts, true)


static func _polu_apply(sim, op: Dictionary, f: Dictionary) -> void:
	if op.action == "select_target":
		f.selected.append(int(op.target))
		return
	var owner := int(f.owners.pop_front())
	if op.action == "commit":
		var p: Dictionary = sim._players[owner]
		p.hero_polu = int(p.get("hero_polu", 0)) + 1
		_trigger(sim, owner, "polu")
		for seat: int in f.selected:
			sim._draw(seat, int(p.hero_polu))
	f.selected.clear()


static func offer_tiandu(sim, f: Dictionary, result: int) -> bool:
	var seat := int(f.target)
	if result < 0 or f.get("hero_tiandu_asked", false) or not sim._has_skill(seat, "tiandu"):
		return false
	f.hero_tiandu_asked = true
	var opts: Array[Dictionary] = [sim._opt("invoke", -1, seat, "tiandu", "tiandu"), sim._opt("pass")]
	sim._open(TIANDU, seat, opts, f)
	sim._choice.shown = sim._public_card(result)
	return true


static func apply_tiandu(sim, seat: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "invoke":
		_trigger(sim, seat, "tiandu")
		var id := int(f.judged)
		f.hero_tiandu_taken = true
		sim._ordering.erase(id)
		sim._gain_hand(seat, id)


static func judged(sim, parent: Dictionary, result: int, effect: String, taken: bool) -> void:
	var seat := int(parent.source)
	if result < 0:
		sim._frames.pop_back()
		return
	var red := C.is_red(sim._cards[result].suit)
	var skill := String(parent.effect)
	var success := red if effect == "pc_hero_tieji" else (
		not red if effect == "pc_hero_luoshen" else String(sim._cards[result].suit) != "heart")
	sim._emit("judge", {"actor": seat, "shown": sim._public_card(result), "effect": skill,
		"red": red, "effective": success})
	if effect == "pc_hero_luoshen" and success:
		if not taken:
			sim._gain_hand(seat, result)
		if skill == "jie_luoshen":
			sim._hero_turn.luoshen_cards.append(result)
			sim._note_turn_hand_red_tag(seat, result, 692)
		sim._emit("gain", {"actor": seat, "amount": 1, "skill": skill})
	else:
		if not taken:
			sim._to_discard(result)
		if skill == "ganglie" and success and sim._present(int(parent.target)):
			parent.step = "reply"
		else:
			sim._frames.pop_back()
			if skill == "tieji" and success:
				sim._frames.back().hero_no_shan_target = int(parent.target)


static func offer_niepan(sim, f: Dictionary) -> bool:
	var seat := int(f.target)
	var p: Dictionary = sim._players[seat]
	if f.get("hero_niepan_asked", false) or p.get("hero_niepan_used", false):
		return false
	for skill: String in ["niepan", "jie_niepan"]:
		if sim._has_skill(seat, skill):
			f.hero_niepan_asked = true
			_new(sim, seat, skill)
			return true
	return false


static func _niepan(sim, seat: int, skill: String) -> void:
	var p: Dictionary = sim._players[seat]
	p.hero_niepan_used = true
	_trigger(sim, seat, skill)
	for id: int in _discardables(sim, seat):
		sim._discard_held(seat, id, skill)
	for delayed: Dictionary in p.judgment.duplicate():
		sim._remove_judgment(seat, int(delayed.id), skill, seat)
	sim._set_linked(seat, false, skill)
	if p.get("hero_face_down", false):
		p.hero_face_down = false
		sim._emit("turn_over", {"actor": seat, "face_down": false, "reason": skill})
	sim._draw(seat, 3)
	if int(p.hp) < 3:
		sim._heal(seat, seat, skill, 3 - int(p.hp))


static func offer_mengjin(sim, f: Dictionary) -> bool:
	var seat := int(f.source)
	var target := int(f.target)
	if (f.effect != "sha" or not sim._present(seat) or not sim._present(target)
			or not sim._has_skill(seat, "mengjin") or sim._zone_choices(target, false, seat).is_empty()):
		return false
	f.step = "hero_dodge_done"
	_new(sim, seat, "mengjin", {"target": target})
	return true


static func _yiji_step(sim, seat: int, f: Dictionary) -> void:
	var opts: Array[Dictionary] = []
	var skill := String(f.effect)
	if f.step == "start":
		opts.append(sim._opt("invoke", -1, seat, skill, skill))
		_ask(sim, seat, f, opts, true)
		return
	var upgraded := skill == "jie_yiji"
	for id: int in sim._players[seat].hand if upgraded else f.hero_private:
		for p: Dictionary in sim._players:
			if p.alive and (not upgraded or int(p.id) != seat):
				opts.append(sim._opt("give", id, int(p.id), skill, skill))
	_ask(sim, seat, f, opts, upgraded)
	if not upgraded:
		sim._choice.materials = f.hero_private.map(func(id: int) -> Dictionary: return sim._public_card(id))


static func yiji_edit(f: Dictionary, choice: Dictionary) -> Dictionary:
	# YiJi.lua:222–244 sends a selected subset to one seat in one move.
	# These are reserve cards, not the owner's physical hand or equipment.
	if f.kind != FRAME or f.effect != "yiji" or f.step != "give" or choice.kind != CHOICE:
		return {}
	var ids: Array[int] = []
	ids.assign(f.hero_private)
	var peers: Array[int] = []
	for op: Dictionary in choice.options:
		if op.action == "give" and not int(op.target) in peers:
			peers.append(int(op.target))
	if peers.is_empty():
		return {}
	var spec := MaterialEdit.make(ids, 1, ids.size(), peers)
	if not spec.is_empty():
		spec.can_cancel = false
		spec.targets_after_material = true
		spec.hint = "选择你遗计得到的牌，然后选择1名角色，点击确定将牌交给该角色"
	return spec


static func _yiji_apply(sim, seat: int, op: Dictionary, f: Dictionary) -> void:
	if f.effect == "jie_yiji":
		if op.action == "invoke":
			_trigger(sim, seat, "jie_yiji")
			sim._draw(seat, 2)
			f.step = "give"
			f.given = 0
		else:
			var id := int(op.card)
			var target := int(op.target)
			sim._take(seat, id)
			sim._gain_hand(target, id)
			sim._emit("skill_given", {"actor": seat, "target": target, "skill": "jie_yiji", "amount": 1})
			f.given += 1
			if f.given >= 2:
				sim._frames.pop_back()
		return
	if op.action == "invoke":
		_trigger(sim, seat, "yiji")
		f.hero_private = []
		for _i in 2:
			var drawn: int = sim._pop_draw()
			if drawn >= 0:
				f.hero_private.append(drawn)
		f.step = "give"
	else:
		var selected: Array = op.get("materials", [op.card])
		var delivered: Array[int] = []
		var target := int(op.target)
		# Keep the reserve's order, independent of the order of mouse clicks.
		for id: int in f.hero_private:
			if id in selected:
				delivered.append(id)
		for id: int in delivered:
			f.hero_private.erase(id)
		if delivered.size() == 1:
			sim._gain_hand(target, delivered[0])
		else:
			sim._gain_hand_many(target, delivered)
		var no_draw: Array[int] = []
		sim._emit("skill_given", {"actor": seat, "target": target, "skill": "yiji", "amount": delivered.size()},
			false, no_draw, "", delivered)
	if f.hero_private.is_empty():
		sim._frames.pop_back()


static func _yinghun_step(sim, seat: int, f: Dictionary) -> void:
	var opts: Array[Dictionary] = []
	if f.step == "start":
		for p: Dictionary in sim._players:
			if p.alive and int(p.id) != seat:
				opts.append(sim._opt("replenish", -1, int(p.id), "yinghun", "yinghun"))
				if int(f.lost_hp) > 1:
					opts.append(sim._opt("tax", -1, int(p.id), "yinghun", "yinghun"))
		_ask(sim, seat, f, opts, true)
	else:
		var target := int(f.target)
		for id: int in _discardables(sim, target):
			opts.append(sim._opt("discard", id, -1, "yinghun", "yinghun"))
		if opts.is_empty() or int(f.left) <= 0:
			sim._frames.pop_back()
		else:
			_ask(sim, target, f, opts, false)


static func _yinghun_apply(sim, seat: int, op: Dictionary, f: Dictionary) -> void:
	if f.step == "start":
		_trigger(sim, seat, "yinghun")
		f.target = int(op.target)
		var replenish: bool = op.action == "replenish"
		f.left = 1 if replenish else int(f.lost_hp)
		f.step = "discard"
		sim._draw(int(f.target), int(f.lost_hp) if replenish else 1)
	else:
		f.left -= 1
		sim._discard_held(seat, int(op.card), "yinghun")


static func _stargaze_step(sim, actor: int, f: Dictionary) -> void:
	var skill := String(f.effect)
	var options: Array[Dictionary] = []
	if f.step == "start":
		options.append(sim._opt("invoke", -1, actor, skill, skill))
		_ask(sim, actor, f, options, true)
		return
	for id: int in f.unplaced:
		options.append(sim._opt("deck_top", id, -1, skill, skill))
		options.append(sim._opt("deck_bottom", id, -1, skill, skill))
	_ask(sim, actor, f, options, false)
	# Only the acting seat receives this request. Do not add these to public ordering.
	sim._choice.materials = f.unplaced.map(func(id: int) -> Dictionary: return sim._public_card(id))


static func _stargaze_apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var skill := String(f.effect)
	if op.action == "invoke":
		_trigger(sim, actor, skill)
		var living: int = sim._players.filter(func(p: Dictionary) -> bool: return p.alive).size()
		var amount := (3 if living < 4 else 5) if skill == "jie_guanxing" else mini(5, living)
		f.hero_private = []
		for _n in amount:
			var id: int = sim._pop_draw()
			if id < 0:
				break
			f.hero_private.append(id)
		if f.hero_private.is_empty():
			sim._frames.pop_back()
			return
		f.top = []
		f.bottom = []
		f.unplaced = f.hero_private.duplicate()
		f.step = "arrange"
		return
	if op.action == "pc_deck_order":
		f.top.assign(op.top)
		f.bottom.assign(op.bottom)
		f.unplaced.clear()
	else:
		var chosen := int(op.card)
		f.unplaced.erase(chosen)
		if op.action == "deck_top":
			f.top.append(chosen)
		else:
			f.bottom.append(chosen)
	if not f.unplaced.is_empty():
		return
	for i in range(f.top.size() - 1, -1, -1):
		sim._deck.push_front(int(f.top[i]))
	sim._deck.append_array(f.bottom)
	if skill == "jie_guanxing" and not f.get("end_phase", false):
		sim._hero_turn.guanxing_bottom = f.top.is_empty()
	sim._frames.pop_back()
	sim._emit("skill_arranged", {"actor": actor, "skill": skill, "top_count": f.top.size(), "bottom_count": f.bottom.size()})


static func _discard_skill_step(sim, actor: int, f: Dictionary) -> void:
	var skill := String(f.effect)
	var opts: Array[Dictionary] = []
	if skill == "jieyin" and f.picked.size() == 2:
		opts = _jieyin_targets(sim, actor)
	else:
		var pool: Array = _discardables(sim, actor) if skill != "jieyin" else sim._players[actor].hand.duplicate()
		opts = _candidates(sim, pool.filter(func(id: int) -> bool: return not f.picked.has(id)), skill)
		if skill != "jieyin" and not f.picked.is_empty():
			opts.append(sim._opt("commit", -1, actor, skill, skill))
	_ask(sim, actor, f, opts, true)


static func _discard_skill_apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "select":
		f.picked.append(int(op.card))
		return
	sim._frames.pop_back()
	var skill := String(f.effect)
	sim._hero_turn.used[skill] = true
	_trigger(sim, actor, skill)
	var hand: Array = sim._players[actor].hand.duplicate()
	var bonus := skill == "jie_zhiheng" and not hand.is_empty() and hand.all(func(id: int) -> bool: return f.picked.has(id))
	for id: int in f.picked:
		sim._discard_held(actor, id, skill)
	if skill != "jieyin":
		sim._draw(actor, f.picked.size() + int(bonus))
	else:
		sim._heal(actor, actor, skill)
		sim._heal(actor, int(op.target), skill)


static func _suit_guess_step(sim, actor: int, f: Dictionary) -> void:
	var skill := String(f.effect)
	var upgraded := skill == "jie_fanjian"
	var opts: Array[Dictionary] = []
	if upgraded and f.step == "start":
		_ask(sim, actor, f, _candidates(sim, sim._players[actor].hand, skill), true)
	elif f.step in ["start", "pick_target"]:
		for p: Dictionary in sim._players:
			if p.alive and int(p.id) != actor:
				opts.append(sim._opt("select_target", -1, int(p.id), skill, skill))
		_ask(sim, actor, f, opts, true)
	elif not upgraded:
		for suit: String in C.SUITS:
			var op: Dictionary = sim._opt("guess", -1, int(f.target), skill, skill)
			op.suit = suit
			op.id += ":" + suit
			opts.append(op)
		_ask(sim, int(f.target), f, opts, false)
	else:
		opts.append(sim._opt("reveal", -1, int(f.target), skill, skill))
		opts.append(sim._opt("lose_hp", -1, int(f.target), skill, skill))
		_ask(sim, int(f.target), f, opts, false)
		sim._choice.shown = sim._public_card(int(f.cost))
		if sim._native_jie_fanjian_pair():
			sim._choice.native_selected_act = true


static func play_fanjian_pair(sim, actor: int, op: Dictionary) -> void:
	const SKILL := "jie_fanjian"
	var card := int(op.card)
	var target := int(op.target)
	_new(sim, actor, SKILL, {"cost": card, "target": target, "step": "reply"})
	sim._hero_turn.used[SKILL] = true
	_trigger(sim, actor, SKILL)
	_transfer_shown(sim, actor, target, card, SKILL)


static func _transfer_shown(sim, source: int, target: int, card: int, skill: String) -> void:
	sim._take(source, card, true)
	sim._gain_hand(target, card)
	sim._emit("skill_given", {"actor": source, "target": target, "skill": skill, "amount": 1, "shown": sim._public_card(card)})


static func _suit_guess_apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var skill := String(f.effect)
	if op.action == "select":
		f.cost = int(op.card)
		f.step = "pick_target"
		return
	if op.action == "select_target":
		sim._hero_turn.used[skill] = true
		f.target = int(op.target)
		f.step = "reply"
		_trigger(sim, actor, skill)
		if skill == "jie_fanjian":
			_transfer_shown(sim, actor, int(f.target), int(f.cost), skill)
		return
	sim._frames.pop_back()
	var source := int(f.source)
	if skill == "fanjian":
		var hand: Array = sim._players[source].hand
		var card := int(hand[sim._rng.pick(hand.size())])
		var same: bool = sim._cards[card].suit == op.suit
		_transfer_shown(sim, source, actor, card, skill)
		sim._emit("suit_guess", {"actor": actor, "skill": skill, "suit": op.suit, "correct": same})
		if not same:
			sim._new_frame("damage", {"source": source, "target": actor, "effect": skill, "material": -1})
	elif op.action == "lose_hp":
		Variants.lose_hp(sim, actor, 1, skill)
	else:
		var suit: String = sim._cards[int(f.cost)].suit
		var faces: Array = sim._players[actor].hand.map(func(id: int) -> Dictionary: return sim._public_card(id))
		sim._emit("hand_reveal", {"actor": actor, "skill": skill, "faces": faces})
		for id: int in _discardables(sim, actor):
			if sim._cards[id].suit == suit:
				sim._discard_held(actor, id, skill)


static func offer_attack(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var target := int(f.target)
	if int(f.get("hero_attack_checked", -1)) == int(f.index) or not sim._present(actor) or not sim._present(target):
		return false
	f.hero_attack_checked = int(f.index)
	if sim._has_skill(actor, "jianchu") and not sim._zone_choices(target, false, actor).is_empty():
		_new(sim, actor, "jianchu", {"target": target, "hit_index": int(f.index) - 1})
		return true
	if sim._has_skill(actor, "tieji"):
		_new(sim, actor, "tieji", {"target": target})
		return true
	if sim._has_skill(actor, "liegong") and sim._active == actor and sim._phase == "play":
		var hand: int = sim._players[target].hand.size()
		var reach: int = sim._attack_reach(actor, sim._equipment(actor, "weapon"))
		if hand >= int(sim._players[actor].hp) or hand <= reach:
			_new(sim, actor, "liegong", {"target": target})
			return true
	return false


static func boost_damage(sim, f: Dictionary) -> void:
	var source := int(f.source)
	if source < 0 or not sim._present(source) or f.has("chain_from"):
		return
	var standard: bool = source == sim._active and sim._hero_turn.get("luoyi", false)
	var upgraded: bool = sim._players[source].get("hero_jie_luoyi", false)
	var duel: bool = f.effect == "juedou" and (upgraded or int(f.get("hero_duel_source", -1)) == source)
	if (standard or upgraded) and (f.get("direct_sha", false) or duel):
		f.amount = int(f.get("amount", 1)) + 1
		f.hero_luoyi = true


static func before_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var target := int(f.target)
	if f.effect != "sha" or not sim._present(target):
		return false
	var upgraded: bool = sim._has_skill(target, "jie_yaowu")
	if not upgraded and not sim._has_skill(target, "yaowu"):
		return false
	var skill := "jie_yaowu" if upgraded else "yaowu"
	if f.get("hero_red_sha", false):
		if source >= 0 and sim._present(source):
			_trigger(sim, target, skill)
			f.step = "hero_damage_commit"
			_new(sim, target, skill, {"target": source})
			return true
	elif upgraded:
		_trigger(sim, target, skill)
		sim._draw(target, 1)
	return false


static func after_damaged(sim, f: Dictionary) -> bool:
	var seat := int(f.target)
	var enemy := int(f.source)
	if sim._present(seat):
		for skill: String in ["yiji", "jie_yiji"]:
			if not sim._has_skill(seat, skill) or (skill == "yiji" and not _has_draw(sim)):
				continue
			var left := int(f.get("hero_yiji_left", f.get("amount", 1)))
			if left > 0:
				f.hero_yiji_left = left - 1
				_new(sim, seat, skill)
				return true
	if (f.get("hero_ganglie_done", false) or enemy < 0 or not sim._present(enemy)
			or not sim._present(seat) or not sim._has_skill(seat, "ganglie")):
		return false
	f.hero_ganglie_done = true
	_new(sim, seat, "ganglie", {"target": enemy})
	return true


static func after_damage(sim, f: Dictionary) -> void:
	var source := int(f.source)
	if not f.get("hero_kuanggu", false) or f.get("hero_kuanggu_done", false) or not sim._present(source):
		return
	f.hero_kuanggu_done = true
	_trigger(sim, source, "kuanggu")
	for _n in int(f.get("amount", 1)):
		sim._heal(source, source, "kuanggu")


static func requires_two(sim, f: Dictionary, seat: int) -> bool:
	var owner := seat
	var skill := "mou_wushuang" if sim._native_batch02_tactics() and sim._has_skill(seat, "mou_wushuang") else "wushuang"
	if not sim._has_skill(seat, skill):
		if not sim._native_v3() or f.effect != "sha":
			return false
		var peer := int(f.target)
		if sim._has_skill(seat, "roulin") and sim._visible_sex(peer) == 1:
			owner = seat
		elif sim._visible_sex(seat) == 1 and sim._has_skill(peer, "roulin"):
			owner = peer
		else:
			return false
		skill = "roulin"
	if not f.has("hero_double_seats"):
		f.hero_double_seats = []
	if not f.hero_double_seats.has(owner):
		f.hero_double_seats.append(owner)
		_trigger(sim, owner, skill)
	return true


static func needs_second(sim, f: Dictionary, seat: int) -> bool:
	if not requires_two(sim, f, seat):
		return false
	var answered := int(f.get("hero_answered", 0)) + 1
	if answered == 1:
		f.hero_answered = answered
		return true
	f.erase("hero_answered")
	return false
