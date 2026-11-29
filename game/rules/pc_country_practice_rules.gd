extends RefCounted
## Native Model 47 local rehearsal. Only actions derived from the seat's
## legal request may activate a skill; opening a private request never reveals.

const D := preload("res://content/pc_country_practice.gd")
const C := preload("res://content/identity_catalog.gd")
const Country := preload("res://rules/pc_guozhan_rules.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wei := preload("res://rules/pc_country_wei_rules.gd")
const Completion := preload("res://rules/pc_country_wei_completion_rules.gd")
const Qun := preload("res://rules/pc_country_qun_state.gd")
const FRAME := "pcgz_skill"
const JUDGES := ["pcgz_luoshen", "pcgz_shuangxiong"]
const PLAY := ["pcgz_prelight", "pcgz_zhiheng", "pcgz_kurou", "pcgz_lijian",
	"pcgz_vanguard_begin", "pcgz_fish_draw", "pcgz_bond_draw"]
const DECISIONS := ["pcgz_luoshen", "pcgz_shuangxiong", "pcgz_biyue", "pcgz_zhiheng_cards",
	"pcgz_lijian_pay", "pcgz_lijian_first", "pcgz_lijian_second", "pcgz_vanguard_target", "pcgz_inspect", "pcgz_read", "pcgz_kuanggu",
	"pcgz_wushuang", "pcgz_damage_order"]


static func setup_player(p: Dictionary, pair: Array) -> void:
	var points := D.half_points(pair)
	p.gz_pair = pair.duplicate()
	p.gz_revealed = 0
	p.gz_origin = D.hero_for(pair[0]).camp
	p.gz_half = points % 2 != 0
	p.pcgz_marks = {"gz_vanguard": 0, "gz_fish": 0, "gz_bond": 0}


static func skill_bit(p: Dictionary, skill: String) -> int:
	for i in range(2):
		if D.hero_for(p.gz_pair[i]).skills.has(skill):
			return 1 << i
	return 0


# v7 chooses an enabled duplicate (Pang De / Ma Teng) and prioritizes
# its visible copy. A severed slot never silently licenses the other one.
static func active_skill_bit(sim, p: Dictionary, skill: String) -> int:
	var hidden := 0
	for i: int in 2:
		var bit := 1 << i
		if not D.hero_for(p.gz_pair[i]).skills.has(skill) or Qun.disabled(p, bit, skill):
			continue
		if int(p.gz_revealed) & bit:
			return bit
		if not sim._reveal_locked(int(p.id)):
			hidden = bit
	return hidden


static func has(sim, seat: int, skill: String) -> bool:
	if seat < 0 or seat >= sim._seat_count or not sim._present(seat):
		return false
	var p: Dictionary = sim._players[seat]
	if Qun.enabled(sim):
		return active_skill_bit(sim, p, skill) != 0
	var bit := skill_bit(p, skill)
	return bit != 0 and not D.Shu.blocked(p, bit, skill)


static func known(sim, seat: int, skill: String) -> bool:
	var p: Dictionary = sim._players[seat]
	return (int(p.gz_revealed) & (active_skill_bit(sim, p, skill) if Qun.enabled(sim) else skill_bit(p, skill))) != 0


static func activate(sim, seat: int, skill: String) -> void:
	var bit := active_skill_bit(sim, sim._players[seat], skill) if Qun.enabled(sim) else skill_bit(sim._players[seat], skill)
	if bit != 0:
		Country.reveal(sim, seat, bit, false)


static func trigger(sim, seat: int, skill: String) -> void:
	activate(sim, seat, skill)
	sim._emit("skill", {"actor": seat, "skill": skill})


static func on_reveal(sim, seat: int, old: int, death: bool) -> void:
	if death:
		return
	var p: Dictionary = sim._players[seat]
	if not sim._gz_first_reveal:
		sim._gz_first_reveal = true
		award(sim, seat, "gz_vanguard")
	if int(p.gz_revealed) == 3 and not p.get("qun_full_rewarded", false):
		if Qun.enabled(sim):
			p.qun_full_rewarded = true
		if p.gz_half:
			award(sim, seat, "gz_fish")
		if D.bond(p.gz_pair[0], p.gz_pair[1], sim._practice_ruleset):
			award(sim, seat, "gz_bond")
	var fenwei := skill_bit(p, "fenwei")
	if fenwei != 0 and (not Qun.enabled(sim) or not Qun.disabled(p, fenwei, "fenwei")) and not p.get("qun_fenwei_used", false) and (old & fenwei) == 0 and (int(p.gz_revealed) & fenwei) != 0:
		if Qun.enabled(sim):
			p.qun_fenwei_used = true
		sim._emit("skill", {"actor": seat, "skill": "fenwei"})
		for other: Dictionary in sim._players:
			if sim._present(int(other.id)) and Country.same_camp(String(p.role), String(other.role)):
				award(sim, int(other.id), "gz_fish")


static func award(sim, seat: int, mark: String) -> void:
	sim._players[seat].pcgz_marks[mark] += 1
	sim._emit("gz_mark", {"actor": seat, "mark": mark, "amount": 1})


static func spend(sim, seat: int, mark: String) -> void:
	sim._players[seat].pcgz_marks[mark] -= 1
	sim._emit("gz_mark", {"actor": seat, "mark": mark, "amount": -1})


static func project_player(p: Dictionary, state: Dictionary, own: bool) -> void:
	if not String(state.hero).is_empty():
		var card: Dictionary = D.hero_for(state.hero)
		state.profile = {"name": card.name, "faction": card.camp, "female": card.female, "skill": "", "skill_name": ""}
	# Three counters already published by gain/spend events; a seat's row
	# must also be reconstructible after the bounded event log rolls over.
	state.gz_marks = p.pcgz_marks.duplicate()
	if own:
		state.gz_skills = []
		for i in range(2):
			for key: String in D.hero_for(p.gz_pair[i]).skills:
				var meta := {"key": key, "slot": i, "revealed": bool(int(p.gz_revealed) & (1 << i))}
				if D.Shu.blocked(p, 1 << i, key):
					meta.blocked = true
				if (int(p.get("qun_severed", 0)) & (1 << i)) != 0:
					meta.severed = true
				state.gz_skills.append(meta)


static func fierce_endgame(players: Array) -> bool:
	# Local six-seat rule: next turn after the field falls to at most three
	# survivors, with no *publicly* allied pair. Never consult gz_origin.
	var count := 0
	var known_camps := {}
	for p: Dictionary in players:
		if not p.alive:
			continue
		count += 1
		if count > 3:
			return false
		var camp: String = p.role
		if camp.is_empty():
			continue
		if known_camps.has(camp):
			return false
		known_camps[camp] = true
	return count >= 2


static func prepare(sim, seat: int) -> void:
	sim._practice = {"prepared": false, "ended": false, "extra_sha": 0, "fish_bonus": 0,
		"duanliang_locked": false, "zhiheng_used": false, "lijian_used": false, "kurou_used": false}


static func begin_judge_phase(sim, seat: int) -> bool:
	if sim._practice.prepared:
		return false
	sim._practice.prepared = true
	if has(sim, seat, "luoshen") and _has_draw(sim):
		_new(sim, seat, "luoshen", {"held": []})
		return true
	return false


static func begin_draw(sim, seat: int) -> bool:
	if has(sim, seat, "shuangxiong") and _has_draw(sim):
		_new(sim, seat, "shuangxiong")
		return true
	return false


static func end(sim, seat: int) -> bool:
	if sim._practice.ended:
		return false
	sim._practice.ended = true
	if has(sim, seat, "biyue") and _has_draw(sim):
		_new(sim, seat, "biyue")
		return true
	return false


static func _has_draw(sim) -> bool:
	return not sim._deck.is_empty() or not sim._discard.is_empty()


static func _new(sim, seat: int, ability: String, extra: Dictionary = {}) -> void:
	var fields := {"source": seat, "target": seat, "effect": ability, "material": -1}
	fields.merge(extra, true)
	sim._new_frame(FRAME, fields)


static func _ask(sim, name: String, seat: int, ability: String, context: Dictionary) -> void:
	var options: Array[Dictionary] = [sim._opt("invoke", -1, -1, ability, ability), sim._opt("pass")]
	sim._open(name, seat, options, context)


static func step(sim, f: Dictionary) -> void:
	var player := int(f.source)
	match String(f.effect):
		"luoshen":
			if _has_draw(sim):
				_ask(sim, "pcgz_luoshen", player, "luoshen", f)
			else:
				_close_luoshen(sim, f)
		"shuangxiong":
			_ask(sim, "pcgz_shuangxiong", player, "shuangxiong", f)
		"biyue":
			_ask(sim, "pcgz_biyue", player, "biyue", f)
		"kurou":
			sim._frames.pop_back()
			if sim._present(player):
				sim._draw(player, 3)
		"zhiheng":
			var options: Array[Dictionary] = []
			var cap := int(sim._players[player].max_hp)
			for id: int in costs(sim, player):
				if f.chosen.has(id) or f.chosen.size() < cap:
					options.append(sim._opt("select", id, -1, "zhiheng", "zhiheng"))
			if not f.chosen.is_empty():
				options.append(sim._opt("pcgz_balance_commit"))
			options.append(sim._opt("pass"))
			sim._open("pcgz_zhiheng_cards", player, options, f)
			sim._choice.selected_ids = f.chosen.duplicate()
			sim._choice.maximum = cap
		"lijian":
			var options: Array[Dictionary] = []
			var kind := "pcgz_lijian_pay"
			if int(f.material) < 0:
				for id: int in costs(sim, player):
					options.append(sim._opt("select", id, -1, "lijian", "lijian"))
			else:
				var first := int(f.get("first", -1))
				kind = "pcgz_lijian_first" if first < 0 else "pcgz_lijian_second"
				for target: int in _duel_males(sim, player):
					if target != first:
						options.append(sim._opt("pcgz_lijian_target", -1, target))
			options.append(sim._opt("pass"))
			sim._open(kind, player, options, f)
		"gz_vanguard":
			if int(f.target) < 0:
				var options := _vanguard_targets(sim, player)
				options.append(sim._opt("pass"))
				sim._open("pcgz_vanguard_target", player, options, f)
			elif f.has("pcgz_intel"):
				var options: Array[Dictionary] = [sim._opt("gz_ack")]
				sim._open("pcgz_read", player, options, f)
				sim._choice.intel = f.pcgz_intel.duplicate()
			else:
				var target := int(f.target)
				var mask := int(sim._players[target].gz_revealed)
				var options: Array[Dictionary] = []
				if not (mask & 1):
					options.append(sim._opt("gz_look_main", -1, target))
				if not (mask & 2):
					options.append(sim._opt("gz_look_vice", -1, target))
				if options.is_empty():
					sim._frames.pop_back()
				else:
					sim._open("pcgz_inspect", player, options, f)


static func apply(sim, kind: String, seat: int, op: Dictionary) -> void:
	var f: Dictionary = sim._frames.back()
	var use: bool = op.action != "pass"
	match kind:
		"pcgz_luoshen":
			if use:
				if not f.has("invoked"):
					f.invoked = true
					trigger(sim, seat, "luoshen")
				Judge.begin_judge(sim, seat, "pcgz_luoshen")
			else:
				_close_luoshen(sim, f)
		"pcgz_shuangxiong":
			if use:
				trigger(sim, seat, "shuangxiong")
				Judge.begin_judge(sim, seat, "pcgz_shuangxiong")
			else:
				sim._frames.pop_back()
				sim._draw(seat, 2)
				sim._enter_play_or_discard()
		"pcgz_biyue":
			sim._frames.pop_back()
			if use:
				trigger(sim, seat, "biyue")
				sim._draw(seat, 1)
		"pcgz_zhiheng_cards":
			if op.action == "select":
				var id := int(op.card)
				if f.chosen.has(id):
					f.chosen.erase(id)
				else:
					f.chosen.append(id)
			else:
				sim._frames.pop_back()
				if use:
					sim._practice.zhiheng_used = true
					trigger(sim, seat, "zhiheng")
					for id: int in f.chosen:
						sim._discard_held(seat, id, "zhiheng")
					sim._draw(seat, f.chosen.size())
		"pcgz_lijian_pay":
			if use:
				f.material = int(op.card)
			else:
				sim._frames.pop_back()
		"pcgz_lijian_first", "pcgz_lijian_second":
			if not use:
				sim._frames.pop_back()
			elif kind == "pcgz_lijian_first":
				f.first = int(op.target)
			else:
				sim._frames.pop_back()
				sim._practice.lijian_used = true
				trigger(sim, seat, "lijian")
				sim._discard_held(seat, int(f.material), "lijian")
				sim._new_frame("card", {"source": f.first, "target": int(op.target),
					"effect": "juedou", "material": -1, "pcgz_virtual": true})
				sim._emit("use", {"actor": f.first, "target": int(op.target), "card": "juedou", "virtual": true})
		"pcgz_vanguard_target":
			if not use:
				sim._frames.pop_back()
			else:
				f.target = int(op.target)
				spend(sim, seat, "gz_vanguard")
				sim._draw(seat, maxi(0, 4 - sim._players[seat].hand.size()))
		"pcgz_inspect":
			var target := int(f.target)
			f.pcgz_intel = {"target": target, "action": op.action,
				"hero": sim._players[target].gz_pair[0 if op.action == "gz_look_main" else 1]}
		"pcgz_read":
			sim._frames.pop_back()
		"pcgz_kuanggu":
			if use:
				trigger(sim, seat, "kuanggu")
				if op.action == "pcgz_kuanggu_heal":
					sim._heal(seat, seat, "kuanggu")
				else:
					sim._draw(seat, 1)
			sim._complete_damage(f)
		"pcgz_wushuang":
			if use:
				trigger(sim, seat, "wushuang")
				f.pcgz_double[seat] = true
		"pcgz_damage_order":
			if use:
				_open_damage_skill(sim, f, seat, String(op.skill))
			else:
				sim._complete_damage(f)


static func judge_done(sim, f: Dictionary, face: int, effect: String, taken := false) -> void:
	var seat := int(f.source)
	var red := face >= 0 and C.is_red(sim._cards[face].suit)
	if face >= 0:
		sim._emit("judge", {"actor": seat, "shown": sim._public_card(face), "red": red, "effect": String(f.effect)})
	if effect == "pcgz_luoshen":
		if face >= 0 and not red:
			if not taken:
				sim._ordering.append(face)
				f.held.append(face)
		else:
			if face >= 0 and not taken:
				sim._discard.append(face)
			_close_luoshen(sim, f)
	else:
		sim._frames.pop_back()
		if face >= 0:
			if not taken:
				sim._players[seat].hand.append(face)
			sim._practice.shuangxiong_color = "red" if red else "black"
		sim._enter_play_or_discard()


static func _close_luoshen(sim, f: Dictionary) -> void:
	var seat := int(f.source)
	for face: int in f.held:
		sim._ordering.erase(face)
		sim._players[seat].hand.append(face)
	if not f.held.is_empty():
		sim._emit("gain", {"actor": seat, "amount": f.held.size(), "skill": "luoshen"})
	sim._frames.pop_back()


static func costs(sim, seat: int) -> Array[int]:
	# Do not pay from Wood Ox cargo. This practice deck does not include one.
	var p: Dictionary = sim._players[seat]
	var result: Array[int] = []
	result.assign(p.hand)
	for slot: String in sim._equip_slots():
		if int(p[slot]) >= 0:
			result.append(int(p[slot]))
	return result


static func _duel_males(sim, seat: int) -> Array[int]:
	var result: Array[int] = []
	for other in range(sim._seat_count):
		if other != seat and sim._present(other) and sim._visible_sex(other) == 0:
			result.append(other)
	return result


static func append_play(sim, result: Array[Dictionary], actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	var available := costs(sim, actor)
	var prelights := ["paoxiao", "mashu", "wusheng"] if D.has_shu(sim._practice_ruleset) else ["paoxiao"]
	if D.has_wu(sim._practice_ruleset):
		prelights.append("hongyan")
	for skill: String in prelights:
		if has(sim, actor, skill) and not known(sim, actor, skill):
			result.append(sim._opt("pcgz_prelight", -1, -1, skill, skill))
	if has(sim, actor, "zhiheng") and not sim._practice.zhiheng_used and not available.is_empty():
		result.append(sim._opt("pcgz_zhiheng", -1, -1, "zhiheng", "zhiheng"))
	if has(sim, actor, "kurou") and not sim._practice.kurou_used:
		for id: int in available:
			result.append(sim._opt("pcgz_kurou", id, -1, "kurou", "kurou"))
	if has(sim, actor, "lijian") and not sim._practice.lijian_used and not available.is_empty() and _duel_males(sim, actor).size() > 1:
		result.append(sim._opt("pcgz_lijian", -1, -1, "lijian", "lijian"))
	if int(p.pcgz_marks.gz_vanguard) > 0 and not _vanguard_targets(sim, actor).is_empty():
		result.append(sim._opt("pcgz_vanguard_begin", -1, -1, "gz_vanguard", "gz_vanguard"))
	if int(p.pcgz_marks.gz_fish) > 0:
		result.append(sim._opt("pcgz_fish_draw", -1, -1, "gz_fish", "gz_fish"))
	if int(p.pcgz_marks.gz_bond) > 0:
		result.append(sim._opt("pcgz_bond_draw", -1, -1, "gz_bond", "gz_bond"))
		if sim._can_recover(actor):
			result.append(sim._opt("pcgz_bond_peach", -1, actor, "tao", "gz_bond"))


static func _vanguard_targets(sim, actor: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for other: Dictionary in sim._players:
		if int(other.id) != actor and sim._present(int(other.id)) and int(other.gz_revealed) != 3:
			result.append(sim._opt("pcgz_mark_target", -1, int(other.id), "gz_vanguard", "gz_vanguard"))
	return result


static func play(sim, actor: int, op: Dictionary) -> void:
	match String(op.action):
		"pcgz_prelight":
			trigger(sim, actor, String(op.skill))
		"pcgz_zhiheng":
			_new(sim, actor, "zhiheng", {"chosen": []})
		"pcgz_kurou":
			sim._practice.kurou_used = true
			sim._practice.extra_sha = 1
			trigger(sim, actor, "kurou")
			sim._discard_held(actor, int(op.card), "kurou")
			_new(sim, actor, "kurou")
			CV.lose_hp(sim, actor, 1, "kurou")
		"pcgz_lijian":
			_new(sim, actor, "lijian")
		"pcgz_vanguard_begin":
			_new(sim, actor, "gz_vanguard", {"target": -1})
		"pcgz_fish_draw":
			spend(sim, actor, "gz_fish")
			sim._draw(actor, 1)
		"pcgz_bond_draw":
			spend(sim, actor, "gz_bond")
			sim._draw(actor, 2)
		"pcgz_bond_peach":
			bond_peach(sim, actor, actor)


static func bond_peach(sim, actor: int, target: int) -> void:
	spend(sim, actor, "gz_bond")
	sim._emit("use", {"actor": actor, "target": target, "card": "tao", "virtual": true})
	sim._heal(actor, target)


static func offer_damaged_skills(sim, f: Dictionary, seat: int) -> bool:
	if not f.has("pcgz_damaged_used"):
		f.pcgz_damaged_used = []
	var ready: Array[String] = []
	if not "jianxiong" in f.pcgz_damaged_used and has(sim, seat, "jianxiong") and not sim._pending_damage_materials(f).is_empty():
		ready.append("jianxiong")
	if not "fankui" in f.pcgz_damaged_used and has(sim, seat, "fankui") and not Judge._feedback_options(sim, seat, int(f.source)).is_empty():
		ready.append("fankui")
	for spell: String in Wei.DAMAGE_SKILLS:
		if spell not in f.pcgz_damaged_used and Wei.can_damage_skill(sim, f, seat, spell):
			ready.append(spell)
	if Completion.enabled(sim):
		for spell: String in Completion.DAMAGE_SKILLS:
			if spell not in f.pcgz_damaged_used and Completion.can_damage_skill(sim, seat, spell):
				ready.append(spell)
	if ready.is_empty():
		return false
	if ready.size() == 1:
		_open_damage_skill(sim, f, seat, ready[0])
	else:
		var options: Array[Dictionary] = []
		for spell in ready:
			options.append(sim._opt("pcgz_first_" + spell, -1, -1, spell, spell))
		options.append(sim._opt("pass"))
		sim._open("pcgz_damage_order", seat, options, f)
	return true


static func _open_damage_skill(sim, f: Dictionary, seat: int, spell: String) -> void:
	f.pcgz_damaged_used.append(spell)
	if spell == "jianxiong":
		_ask(sim, "jianxiong", seat, spell, f)
	elif spell == "fankui":
		Judge.open_feedback(sim, f)
	elif spell in Completion.DAMAGE_SKILLS:
		Completion.start_damage_skill(sim, seat, spell)
	else:
		Wei.open_damage_skill(sim, f, seat, spell)


static func offer_kuanggu(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	if not f.get("pcgz_near_damage", false) or f.get("pcgz_kuanggu_asked", false) or not has(sim, source, "kuanggu"):
		return false
	f.pcgz_kuanggu_asked = true
	f.step = "pcgz_damage_after"
	var options: Array[Dictionary] = [sim._opt("pcgz_kuanggu_draw", -1, source, "kuanggu", "kuanggu")]
	if sim._can_recover(source):
		options.append(sim._opt("pcgz_kuanggu_heal", -1, source, "kuanggu", "kuanggu"))
	options.append(sim._opt("pass"))
	sim._open("pcgz_kuanggu", source, options, f)
	return true


static func sha_limit(sim, actor: int, weapon: String) -> int:
	if not sim._pcgz:
		return 4 if weapon == "ys_jiguan" else 1
	var extra := int(sim._practice.extra_sha) if actor == sim._active else 0
	return 1 + extra


static func sha_used(sim, actor: int, weapon: String) -> void:
	if not has(sim, actor, "paoxiao"):
		return
	if not known(sim, actor, "paoxiao") and (sim._sha_used <= sha_limit(sim, actor, weapon) or weapon == "zhuge"):
		return
	if sim._sha_used == 2:
		trigger(sim, actor, "paoxiao")
		sim._draw(actor, 1)
	elif not known(sim, actor, "paoxiao"):
		trigger(sim, actor, "paoxiao")


static func offer_wushuang(sim, f: Dictionary, seat: int) -> bool:
	if not f.has("pcgz_double"):
		f.pcgz_double = {}
	if f.pcgz_double.has(seat):
		return false
	f.pcgz_double[seat] = false
	if not has(sim, seat, "wushuang"):
		return false
	if known(sim, seat, "wushuang"):
		f.pcgz_double[seat] = true
		sim._emit("skill", {"actor": seat, "skill": "wushuang"})
		return false
	_ask(sim, "pcgz_wushuang", seat, "wushuang", f)
	return true


static func needs_more(f: Dictionary, enemy: int) -> bool:
	if not f.get("pcgz_double", {}).get(enemy, false):
		return false
	f.pcgz_answered = int(f.get("pcgz_answered", 0)) + 1
	if int(f.pcgz_answered) == 1:
		return true
	f.erase("pcgz_answered")
	return false
