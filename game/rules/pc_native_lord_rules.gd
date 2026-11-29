extends RefCounted
## Per-request assistance and physical-card attribution for the retail identity lord skills.
const MouCoop := preload("res://rules/pc_native_mougong_cooperation_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Zhao := preload("res://rules/pc_native_shi_zhaoyun_rules.gd")
const LOAN := "pc_lord_loan"
const REQUEST := "pc_lord_request"
const REPLY := "pc_lord_reply"
const BAGUA := "pc_lord_bagua"
const GIFT := "pc_rende_gift"
const RENDE := "pc_rende"
const FORM := "pc_rende_basic"


static func _helpers(sim, caller: int, skill: String) -> Array[int]:
	var eligible: Array[int] = []
	if not sim._present(caller) or not sim._native_lord_eligible(caller, skill):
		return eligible
	var faction := "蜀" if skill=="jijiang" or (sim._native_batch04() and skill=="yj_qinwang") else "魏"
	for offset in range(1, sim._seat_count):
		var seat: int = sim._seat_offset(caller, offset)
		if sim._present(seat) and sim._effective_faction(seat) == faction:
			eligible.append(seat)
	return eligible


static func append_response(sim, options: Array[Dictionary], caller: int, target: int, kind: String, parent: Dictionary) -> void:
	if not sim._native_hero_rules or parent.get("hero_loan_failed", []) == [kind, caller]:
		return
	sim._native_yj4_qin_reply(options,caller,target,kind,parent)
	var skill := "hujia" if kind == "dodge" else "jijiang"
	if not _helpers(sim, caller, skill).is_empty():
		options.append(sim._opt(REQUEST, -1, target, "shan" if skill == "hujia" else "sha", skill))


static func _can_play_sha(sim, actor: int, weapon: String) -> bool:
	return sim._sha_used < sim._standard_sha_limit(actor, weapon) or sim._native_unlimited_sha(actor) or weapon == "zhuge"


static func _rende_targets(sim, seat: int, skill: String) -> Array[int]:
	var targets: Array[int] = []
	var seen: Array = sim._hero_turn.used.get("rende_recipients", [])
	for p: Dictionary in sim._players:
		var recipient := int(p.id)
		if p.alive and recipient != seat and (skill != "jie_rende" or not seen.has(recipient)):
			targets.append(recipient)
	return targets


static func append_play(sim, options: Array[Dictionary], seat: int) -> void:
	var weapon: String = sim._equipment(seat, "weapon")
	if _can_play_sha(sim, seat, weapon) and not sim._hero_turn.used.get("jijiang_failed", false) and not _helpers(sim, seat, "jijiang").is_empty():
		for p: Dictionary in sim._players:
			if sim._sha_in_range(seat, int(p.id), weapon):
				options.append(sim._opt(REQUEST, -1, int(p.id), "sha", "jijiang"))
	for skill: String in ["rende", "jie_rende"]:
		if sim._has_skill(seat, skill) and not sim._players[seat].hand.is_empty():
			var targets := _rende_targets(sim, seat, skill)
			if not targets.is_empty():
				var opt: Dictionary = sim._opt(GIFT, -1, -1, skill, skill)
				opt.reachable = targets
				opt.rende_count = int(sim._hero_turn.used.get("rende_count", 0))
				options.append(opt)


static func start_loan(sim, caller: int, op: Dictionary, original: String) -> void:
	var skill := String(op.skill)
	sim._new_frame(LOAN, {"source": caller, "target": int(op.target), "effect": skill, "original": original,
		"provider_seats": _helpers(sim, caller, skill), "index": 0, "materials": []})
	if sim._native_batch04() and skill=="yj_qinwang":sim._discard_held(caller,int(op.card),skill)
	sim._emit("skill", {"actor": caller, "skill": skill})


static func start_rende(sim, seat: int, skill: String) -> void:
	sim._new_frame(RENDE, {"source": seat, "effect": skill, "materials": []})


static func loan_step(sim, f: Dictionary) -> void:
	while int(f.index) < f.provider_seats.size() and not sim._present(int(f.provider_seats[int(f.index)])):
		f.index += 1
	if int(f.index) >= f.provider_seats.size():
		_fail_loan(sim, f)
		return
	var actor := int(f.provider_seats[int(f.index)])
	var skill := String(f.effect)
	var opts: Array[Dictionary] = []
	var using_card: bool = not f.original in ["duel", "aoe_sha", "sp_respond"] and not (sim._native_batch04() and skill=="yj_qinwang")
	if f.step == "spear":
		for id: int in sim._hand_materials(actor):
			if not f.materials.has(id) and sim._native_material_allowed(actor, id, using_card):
				opts.append(sim._opt("select", id, -1, "sha", "zhangba"))
	else:
		opts = sim._responses(actor, "shan" if skill == "hujia" else "sha", using_card)
		if (skill=="jijiang" or (sim._native_batch04() and skill=="yj_qinwang")) and sim._equipment(actor, "weapon") == "zhangba" and sim._hand_materials(actor).filter(func(id: int) -> bool: return sim._native_material_allowed(actor, id, using_card)).size() >= 2:
			opts.append(sim._opt("offer_spear", -1, -1, "sha", "zhangba"))
		if skill == "hujia" and int(f.get("armor_seen", -1)) != actor:
			var armor: String = sim._effect_armor(actor)
			if armor == "bagua" or (armor.is_empty() and sim._has_skill(actor, "bazhen")):
				opts.append(sim._opt("offer_armor", -1, -1, "shan", "bagua" if armor == "bagua" else "bazhen"))
	opts.append(sim._opt("pass"))
	# Eligibility is based only on public faction and living seats. Ask even if the helper lacks a response.
	sim._open(REPLY, actor, opts, f)


static func apply_loan(sim, helper: int, op: Dictionary, f: Dictionary) -> void:
	match String(op.action):
		"pass":
			f.step = "ask"
			f.index += 1
			f.materials.clear()
		"offer_spear":
			f.step = "spear"
		"offer_armor":
			f.armor_seen = helper
			sim._emit("skill", {"actor": helper, "skill": op.skill})
			Judge.begin_judge(sim, helper, BAGUA)
		"select":
			f.materials.append(int(op.card))
			if f.materials.size() == 2:
				_commit_loan(sim, f, helper, f.materials, "zhangba", "")
		"respond":
			var id := int(op.card)
			if id < 0 and sim._native_batch03() and op.skill == "sp_weijing":
				sim._native_sp_pay_weijing(helper)
				_commit_loan(sim, f, helper, [], String(op.skill), "")
				return
			if id < 0 and sim._native_batch02_tactics() and op.skill == Zhao.WU:
				Zhao.spend(sim, helper)
				_commit_loan(sim, f, helper, [], Zhao.WU, "")
				return
			if id < 0 and sim._native_spend_mou_rende(helper, String(op.skill)):
				_commit_loan(sim, f, helper, [], String(op.skill), String(op.get("nature", "")))
				return
			var natural_suit := Wu.suit(sim, helper, id) if id >= 0 and op.skill == "mou_zhangwu" else ""
			var nature: String = sim._natural_sha(id, String(op.effective), String(op.skill), natural_suit)
			_commit_loan(sim, f, helper, op.get("materials", [id]), String(op.skill), nature)


static func judged(sim, f: Dictionary, helper: int, card_id: int, taken: bool) -> void:
	if card_id < 0:
		return
	var face: Dictionary = Wu.face(sim, helper, card_id, true)
	if not taken:
		sim._to_discard(card_id, String(face.suit))
	var red := C.is_red(face.suit)
	sim._emit("judge", {"actor": helper, "shown": face, "red": red, "effect": "bagua"})
	if red:
		_commit_loan(sim, f, helper, [], "", "")


static func _fail_loan(sim, f: Dictionary) -> void:
	sim._frames.pop_back()
	var caller := int(f.source)
	var original := String(f.original)
	sim._emit("lord_request_failed", {"actor": caller, "skill": f.effect, "response": original})
	if original == "play":
		sim._hero_turn.used.jijiang_failed = true
	else:
		var parent: Dictionary = sim._frames.back()
		parent.hero_loan_failed = [original, caller]
		if original == "blade_retry":
			Gear.open_blade_retry(sim, parent, caller, int(f.target))


static func _commit_loan(sim, f: Dictionary, helper: int, ids: Array, conversion: String, nature: String) -> void:
	sim._frames.pop_back()
	var caller := int(f.source)
	var target := int(f.target)
	var original := String(f.original)
	var skill := String(f.effect)
	if sim._native_batch04() and skill=="yj_qinwang":sim._native_yj4_qin_success(caller,helper,conversion)
	if not conversion.is_empty():
		var longdan := MouCoop.pay_longdan(sim, helper, conversion)
		var liaoshi: bool = sim._native_pay_liaoshi(helper, conversion)
		sim._emit("skill", {"actor": helper, "skill": MouCoop.LD if longdan else "mou_liaoshi" if liaoshi else conversion})
	if conversion == "shen_longhun_fire" and ids.size() == 2 and original not in ["dodge", "duel", "aoe_sha"]:
		sim._native_dragon_loan_note(helper, ids)
	if original == "pc_native_luanwu_sha":
		sim._native_luan_sha(caller, target, ids, skill, helper, nature)
		return
	if original == "pc_native_provoked_sha":
		sim._native_finish_provocation(caller, ids, skill, helper, nature)
		return
	if original == "pc_native_mougong_jiangwei_choice":
		sim._native_mou_tiaoxin_sha(caller, target, ids, skill, helper, nature)
		return
	if original in ["play", "collateral_sha", "blade_retry"]:
		if original == "collateral_sha":
			sim._frames.back().step = "finish"
		elif original == "blade_retry":
			sim._emit("skill", {"actor": caller, "skill": "qinglong"})
		Gear.begin_sha(sim, caller, target, ids, skill, original == "play", [], false, 0, nature, helper)
		return
	var materials: Array[Dictionary] = []
	var parent: Dictionary = sim._frames.back()
	var ordered: bool = original == "duel" and sim._native_retain_duel_reply(parent, caller, ids)
	sim._native_move_begin()
	for id: int in ids:
		var face := Wu.face(sim, helper, id)
		materials.append(face)
		var lost_lion: bool = sim._native_take_for_use(helper, id)
		if ordered:
			sim._ordering.append(id)
		else:
			sim._to_discard(id, String(face.suit), original == "dodge")
		if lost_lion:
			sim._heal(helper, helper, "baiyin")
	sim._native_move_end()
	var response := {"actor": caller, "target": target, "provider": helper,
		"card": "shan" if skill == "hujia" else "sha", "virtual": true, "skill_form": skill}
	if materials.size() == 1:
		response.shown = materials[0]
	else:
		response.materials = materials
	if not nature.is_empty():
		response.nature = nature
	sim._emit("respond", response)
	if conversion == "shen_longhun" and ids.size() == 2 and original == "dodge":
		sim._native_dragon_strip(helper)
	match original:
		"dodge": sim._finish_dodge_use(parent, caller)
		"aoe_sha": parent.step = "next_target"
		"duel": sim._duel_response(parent, caller)


static func _basic_options(sim, actor: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var weapon: String = sim._equipment(actor, "weapon")
	if _can_play_sha(sim, actor, weapon):
		for p: Dictionary in sim._players:
			if sim._sha_in_range(actor, int(p.id), weapon):
				for nature: String in ["", "fire", "thunder"]:
					var option: Dictionary = sim._opt(FORM, -1, int(p.id), "sha", "jie_rende")
					if not nature.is_empty():
						option.id += ":" + nature
						option.nature = nature
					result.append(option)
	if sim._native_peach_usable(actor) and sim._can_recover(actor):
		result.append(sim._opt(FORM, -1, actor, "tao", "jie_rende"))
	if not sim._wine_used or sim._native_zha_ready(actor):
		result.append(sim._opt(FORM, -1, actor, "jiu", "jie_rende"))
	return result


static func rende_step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var skill := String(f.effect)
	var opts: Array[Dictionary] = []
	if f.step == "basic":
		opts = _basic_options(sim, actor)
	else:
		for id: int in sim._players[actor].hand:
			if not f.materials.has(id):
				opts.append(sim._opt("select", id, -1, skill, skill))
		if not f.materials.is_empty():
			for target: int in _rende_targets(sim, actor, skill):
				opts.append(sim._opt("give", -1, target, skill, skill))
	opts.append(sim._opt("pass"))
	sim._open(RENDE, actor, opts, f)
	sim._choice.material_count = f.materials.size()


static func apply_rende(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var skill := String(f.effect)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"select":
			f.materials.append(int(op.card))
		"give":
			var target := int(op.target)
			if skill == "jie_rende":
				var seen: Array = sim._hero_turn.used.get("rende_recipients", [])
				seen.append(target)
				sim._hero_turn.used.rende_recipients = seen
			sim._emit("skill", {"actor": actor, "skill": skill})
			var count: int = f.materials.size()
			for id: int in f.materials:
				sim._take(actor, id)
				sim._gain_hand(target, id)
			sim._emit("skill_given", {"actor": actor, "target": target, "skill": skill, "amount": count})
			var previous := int(sim._hero_turn.used.get("rende_count", 0))
			sim._hero_turn.used.rende_count = previous + count
			if previous < 2 and previous + count >= 2:
				if skill == "rende":
					sim._heal(actor, actor, skill)
				elif not _basic_options(sim, actor).is_empty():
					f.step = "basic"
					return
			sim._frames.pop_back()
		FORM:
			sim._frames.pop_back()
			var effect := String(op.effective)
			if effect == "sha":
				Gear.begin_sha(sim, actor, int(op.target), [], "jie_rende", true, [], false, 0, String(op.get("nature", "")))
			else:
				sim._new_frame("card", {"source": actor, "target": actor, "effect": effect, "material": -1})
				sim._emit("use", {"actor": actor, "target": actor, "card": effect,
					"virtual": true, "materials": [], "skill_form": skill})


static func tongji_options(sim, target: int, source: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		var lord := int(p.id)
		if lord == source or lord == target or not p.alive or not sim._has_skill(lord, "tongji") or not sim._native_target_allowed(source, lord, "sha"):
			continue
		var owner: Dictionary = sim._players[target]
		var costs: Array = owner.hand.duplicate()
		for slot: String in sim._equip_slots():
			if int(owner.get(slot, -1)) >= 0:
				costs.append(int(owner[slot]))
		for id: int in costs:
			var weapon: String = "" if id == int(owner.weapon) else sim._equipment(target, "weapon")
			if sim._native_attack_contains(target,lord,sim._distance(target, lord, id == int(owner.offensive_mount)) <= sim._attack_reach(target, weapon)):
				opts.append(sim._opt("redirect", id, lord, "sha", "tongji"))
	return opts
