extends RefCounted
## Standard Sima Yi and Da Qiao. Use the existing declared choices and frame stack;
## no UI callback owns a card, changes a target, or finishes a judgment.

const C := preload("res://content/identity_catalog.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const M := preload("res://content/identity_military_deck.gd")
const Wei := preload("res://rules/pc_country_wei_rules.gd")
const Shu := preload("res://rules/pc_country_shu_battle.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Qun := preload("res://rules/pc_country_qun_state.gd")
const QunBattle := preload("res://rules/pc_country_qun_battle.gd")
const SPStrike := preload("res://rules/pc_native_sp_strike_rules.gd")
const SPJudge := preload("res://rules/pc_native_sp_judgment_rules.gd")
const Att := preload("res://rules/pc_native_attendant_skills.gd")
const Hanhua := preload("res://rules/pc_native_sunhanhua_rules.gd")
const Foundry := preload("res://rules/pc_native_sp_foundry_rules.gd")
const SPTalisman := preload("res://rules/pc_native_sp_talisman_rules.gd")
const SPAccord := preload("res://rules/pc_native_sp_accord_rules.gd")
const SPLegacy := preload("res://rules/pc_native_sp_legacy_rules.gd")
const SPField := preload("res://rules/pc_native_sp_field_rules.gd")
const SPPolicy := preload("res://rules/pc_native_sp_policy_rules.gd")
const SPTargets := preload("res://rules/pc_native_sp_targets_rules.gd")
const SPRecon := preload("res://rules/pc_native_sp_recon_rules.gd")
const OPTIONS := ["guicai", "liuli", "fankui_offer", "fankui_pick"]


static func begin_judge(sim, seat: int, effect: String) -> void:
	var id: int = SPJudge.take_curse(sim, seat) if sim._native_batch03() else -1
	if id < 0:
		id = sim._pop_draw()
	if id >= 0:
		sim._ordering.append(id)
	sim._new_frame("judge", {"source": seat, "target": seat, "effect": effect, "judged": id, "cursor": 0})


static func judge_step(sim, f: Dictionary) -> void:
	if f.get("b5_tao_ended",false):
		_finish_judge(sim,f,int(f.target),-1,true,true)
		return
	if int(f.judged) >= 0:
		# GuiCai.lua:14–29,40–50,64–90. Standard PC accepts exactly one
		# card in hand (hasHandCardByCardId), not equipment or Ox storage.
		while int(f.cursor) < sim._seat_count:
			var seat: int = sim._seat_offset(sim._active, int(f.cursor))
			f.cursor += 1
			if sim._native_batch04() and sim._native_yj4_zhenlie(f,seat):
				f.cursor-=1
				return
			if sim._native_batch03() and SPJudge.judge_offer(sim, f, seat):
				f.cursor -= 1
				return
			if Qun.enabled(sim) and sim._has_skill(seat, "guidao"):
				var replacements := QunBattle.guidao_options(sim, seat, f)
				if not replacements.is_empty():
					replacements.append(sim._opt("pass"))
					sim._open("qun_guidao", seat, replacements, f)
					sim._choice.shown = Wu.face(sim, int(f.target), int(f.judged))
					return
			if sim._native_guidao(f, seat) or sim._native_offer_mou_huanshi(f, seat):
				return
			var upgraded: bool = sim._native_hero_rules and sim._has_skill(seat, "jie_guicai")
			if not sim._players[seat].alive or not (upgraded or sim._has_skill(seat, "guicai")):
				continue
			var opts: Array[Dictionary] = []
			for id: int in sim._owned_cards(seat) if sim._pcgz or upgraded else sim._players[seat].hand:
				opts.append(sim._opt("replace", id, int(f.target), f.effect, "jie_guicai" if upgraded else "guicai"))
			if not opts.is_empty():
				opts.append(sim._opt("pass"))
				sim._open("guicai", seat, opts, f)
				sim._choice.shown = Wu.face(sim, int(f.target), int(f.judged), true)
				return
	var face := int(f.judged)
	var target := int(f.target)
	if Wu.enabled(sim) and face >= 0 and Wu.offer_hongyan(sim, f, target, face):
		return
	if sim._native_hongyan_judge(f, target, face):
		return
	if sim._native_batch03() and SPTalisman.judge_result(sim, f, target, face):
		return
	if sim._native_batch05() and sim.Command6.final_judge(sim,f,target,face):return
	if Wei.offer_tiandu(sim, f, face) or (sim._native_hero_rules and sim._offer_native_tiandu(f, face)):
		return
	if sim._native_after_judge(f, target, face):
		return
	var taken := bool(f.get("wei_tiandu_taken", false) or f.get("hero_tiandu_taken", false))
	_finish_judge(sim,f,target,face,taken)

static func _finish_judge(sim,f:Dictionary,target:int,face:int,taken:bool,aborted:=false)->void:
	if face>=0:sim._ordering.erase(face)
	sim._frames.pop_back()
	var parent: Dictionary = sim._frames.back()
	if aborted:
		if parent.get("delay_resolution",false):
			parent.step="finish"
			if f.effect=="shandian" and sim._players[target].judgment.any(func(j:Dictionary)->bool:return int(j.id)==int(parent.material)):
				sim._transfer_lightning(target,int(parent.material),sim._next_lightning_seat(target))
			return
		match f.effect:
			"qun_leiji","qun_beige":
				parent.stage="leiji_done" if f.effect=="qun_leiji" else "beige_scan"
				return
			"bagua","pc_lord_bagua","ec_xiantian_bagua","nvzhuang","pc_linglongshimandai":return
	# For judge-based skills resume the enclosing skill's own no-result path (including its stored cards).
	var suit_override := "" if aborted else String(f.get("b59_result_suit", f.get("b2_result_suit", "")))
	if not suit_override.is_empty():
		sim._judgment_commit_id = face
		sim._judgment_commit_suit = suit_override
		sim._judgment_commit_rank = int(f.get("b59_result_rank", 0))
	match f.effect:
		"b8_chijie_judge": sim.Envoy8.judged(sim,parent,target,face,taken)
		"b8_zundi_judge": sim.Appraise8.judged(sim,parent,target,face,taken)
		Att.JUDGE: Att.judged(sim, parent, target, face, taken)
		SPJudge.QIANG_JUDGE: SPJudge.qiang_judged(sim, parent, target, face, taken)
		Hanhua.JUDGE: Hanhua.judged(sim, parent, target, face, taken)
		Foundry.JUDGE: Foundry.judged(sim, parent, target, face, taken)
		SPTalisman.HEART_JUDGE: SPTalisman.damage_judged(sim, parent, target, face, taken)
		SPLegacy.HONG_JUDGE: SPLegacy.hong_judged(sim, parent, target, face, taken)
		SPField.JUDGE: SPField.judged(sim, parent, target, face, taken)
		SPRecon.JUDGE: SPRecon.judged(sim, parent, target, face, taken)
		"qun_leiji", "qun_beige": QunBattle.finish_judge(sim, parent, target, face, String(f.effect), taken)
		Shu.JUDGE: Shu.finish_judge(sim, parent, face, taken)
		"wei_ganglie": Wei.ganglie_judged(sim, parent, face, taken)
		"pcgz_luoshen", "pcgz_shuangxiong": sim._practice_judged(parent, face, f.effect, taken)
		"pc_hero_luoshen", "pc_hero_ganglie", "pc_hero_tieji": sim._native_hero_judged(parent, face, f.effect, taken)
		"pc_lord_bagua": sim._native_lord_judged(parent, target, face, taken)
		"pc_native_battle_judge", "pc_native_reaction_judge", "mobile_yufeng_judge": sim._native_extra_judged(parent, target, face, f.effect, taken)
		"pc_native_jie_ganglie_judge": sim._native_jie_ganglie_judged(parent, target, face, taken)
		"pc_native_tieqi_judge": sim._native_judge_restriction(parent, target, face, taken)
		"pc_native_field_judge": sim._native_judge_field(parent, target, face, taken)
		"shen_wuhun": sim._native_divine_judged(parent, target, face, taken)
		"shen_huishi_11266": sim._native_huishi_judged(parent, target, face, taken)
		"shen_dulie": sim._native_dulie_judged(parent, target, face, taken)
		"mou_tiandu": sim._native_mou_tiandu_judged(parent, target, face, taken)
		"yj4_huituo_judge": sim._native_yj4_huituo_judged(parent,target,face,taken)
		"yj4_qianxi_judge","yj4_dingpin_judge": sim._native_yj4_strat_judged(parent,target,face,taken)
		"yj4_miji_judge": sim._native_yj4_miji_judged(parent,target,face,taken)
		"sp4_binghuo_judge": sim._native_sp4_bing_judged(parent,target,face,taken)
		"pc_native_sp_chouce_judge": sim._native_sp_chouce_judged(parent, target, face, taken)
		"mou_kongcheng_judge": sim._mou_kongcheng_judged(parent, target, face, taken)
		"bagua": sim._resolve_bagua(parent, target, face, taken)
		"ec_xiantian_bagua": sim._resolve_xiantian(parent, target, face)
		"nvzhuang": sim._resolve_yongjian_armor(parent, target, face)
		"pc_linglongshimandai": sim._resolve_variant_judge(parent, target, face)
		"shandian": sim._judge_lightning(target, int(parent.material), face, taken)
		_: sim._judge_delayed(target, int(parent.material), f.effect, face, taken)
	if sim._native_batch04() and not taken and face>=0:sim._native_yj4_petals(target,face,Wu.suit(sim,target,face,true,true))
	if not suit_override.is_empty():
		sim._judgment_commit_id = -1
		sim._judgment_commit_suit = ""
		sim._judgment_commit_rank = 0


static func _liuli_options(sim, actor: int, source: int, skill := "liuli") -> Array[Dictionary]:
	var p: Dictionary = sim._players[actor]
	var costs: Array[int] = p.hand.duplicate()
	for slot in M.SLOTS:
		if int(p[slot]) >= 0 and (not sim._advanced or AE.payable(sim, actor, int(p[slot]))):
			costs.append(int(p[slot]))
	var options: Array[Dictionary] = []
	for id in sim._native_sp_discard_cards(actor, costs):
		# LiuLi.lua:50–78 checks the new target for the original caster,
		# then Da Qiao's own range with the selected cost already excluded.
		var weapon: String = "" if int(p.weapon) == id else sim._equipment(actor, "weapon")
		for next in sim._seat_count:
			if next != source and sim._native_target_allowed(source, next, "sha") and sim._sha_in_range(actor, next, weapon, int(p.offensive_mount) == id, true):
				options.append(sim._opt("redirect", id, next, "sha", skill))
	return options


static func target_step(sim, f: Dictionary) -> void:
	var source := int(f.source)
	if f.step == "sha_define":
		if sim._native_batch03() and (SPStrike.offer_extra(sim, f) or SPTargets.before_targets(sim, f)):
			return
		if Wu.enabled(sim) and Wu.offer_duanbing(sim, f):
			return
		# Become target, then specify all final targets, then resolve the hits.
		while int(f.declare_index) < f.sha_targets.size():
			var target := int(f.sha_targets[f.declare_index])
			f.declare_index += 1
			if sim._players[target].alive:
				var opts: Array[Dictionary] = []
				if sim._has_skill(target, "liuli"):
					opts = _liuli_options(sim, target, source)
				if sim._native_batch02_tactics() and sim._has_skill(target, "mou_liuli"):
					opts.append_array(_liuli_options(sim, target, source, "mou_liuli"))
				if sim._native_hero_rules:
					opts.append_array(sim._native_tongji_options(target, source))
				if sim._native_batch03():
					opts.append_array(SPAccord.redirect_options(sim, target, f))
				if not opts.is_empty():
					f.target = target
					opts.append(sim._opt("pass"))
					sim._open("liuli", target, opts, f)
					return
		# Keep seat repetitions: redirecting can make an existing target
		# receive this same Sha a second time. They are not a set.
		var active: int = sim._active
		f.sha_targets.sort_custom(func(a: int, b: int) -> bool:
			return sim._seat_delta(active, a) < sim._seat_delta(active, b))
		f.declare_index = 0
		f.step = "sha_specify"
		return
	while int(f.declare_index) < f.sha_targets.size():
		var target := int(f.sha_targets[f.declare_index])
		if sim._native_batch05() and int(f.declare_index) in f.get("b7_yu_excluded",[]):
			f.declare_index+=1
			continue
		if sim._native_batch05() and (sim.Parley7.yuyan(sim,f,target,int(f.declare_index)) or sim.Vanguard7.specified(sim,f,target,int(f.declare_index)) or sim.Debate5.duel(sim,f,target,int(f.declare_index)) or sim.House5.specified(sim,f,target,int(f.declare_index))):return
		if sim._native_batch03() and SPPolicy.du_offer(sim, f, target, int(f.declare_index)):
			return
		if Qun.enabled(sim) and QunBattle.offer_jianchu(sim, f, int(f.declare_index), target):
			return
		if Shu.enabled(sim) and Shu.offer_strike(sim, f, int(f.declare_index), target):
			return
		if sim._native_sha_declared(f, target):
			return
		f.declare_index += 1
		if (sim._players[target].alive and sim._players[source].alive and sim._equipment(source, "weapon") == "cixiong"
				and sim._visible_sex(source) >= 0 and sim._visible_sex(target) >= 0
				and sim._visible_sex(source) != sim._visible_sex(target)):
			f.target = target
			var prompt: Array[Dictionary] = [sim._opt("invoke", -1, -1, "cixiong", "cixiong"), sim._opt("pass")]
			sim._open("swords_offer", source, prompt, f)
			return
	f.step = "sha_next"


static func _feedback_options(sim, actor: int, source: int) -> Array[Dictionary]:
	if source < 0 or not sim._players[source].alive:
		return []
	var opts: Array[Dictionary] = sim._zone_choices(source, false)
	# A card already in one's own hand cannot be acquired from that hand.
	return opts if actor != source else opts.filter(func(op: Dictionary) -> bool: return op.action != "hidden")


static func open_feedback(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	var source := int(f.source)
	var upgraded: bool = sim._native_hero_rules and sim._has_skill(actor, "jie_fankui")
	if (not sim._players[actor].alive or not (upgraded or sim._has_skill(actor, "fankui"))
			or _feedback_options(sim, actor, source).is_empty()):
		return false
	if upgraded:
		var left := int(f.get("hero_fankui_left", f.get("amount", 1)))
		if left < 1:
			return false
		f.hero_fankui_left = left - 1
		f.hero_fankui_skill = "jie_fankui"
	# Standard FanKui.lua:14–30,65–116 offers once per event; Jie uses each point.
	var skill := String(f.get("hero_fankui_skill", "fankui"))
	var ctx := {"source": source, "target": source, "effect": skill}
	var opts: Array[Dictionary] = [sim._opt("invoke", -1, source, skill, skill), sim._opt("pass")]
	sim._open("fankui_offer", actor, opts, ctx)
	return true


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	match kind:
		"guicai":
			if op.action == "replace":
				var before := int(f.judged)
				var after := int(op.card)
				var lost_lion: bool = sim._take(actor, after, true)
				sim._discard_ordered(before, false)
				if (sim._pcgz or sim._native_hero_rules) and lost_lion:
					sim._heal(actor, actor, "baiyin")
				sim._ordering.append(after)
				f.judged = after
				sim._activate_practice_skill(actor, "guicai")
				sim._emit("skill", {"actor": actor, "skill": op.skill})
				sim._emit("judge_replaced", {"actor": actor, "target": f.target, "effect": f.effect,
					"previous": sim._public_card(before), "shown": sim._public_card(after)})
		"liuli":
			if op.action == "redirect":
				var target := int(op.target)
				var skill := String(op.skill)
				var mou := skill == "mou_liuli"
				var heart := mou and Wu.suit(sim, actor, int(op.card)) == "heart"
				sim._discard_held(actor, int(op.card), skill)
				f.sha_targets[int(f.declare_index) - 1] = target
				if skill == "tongji":
					sim._emit("skill", {"actor": target, "skill": skill, "source": actor})
				elif mou or skill == SPAccord.GAO:
					sim._emit("skill", {"actor": actor, "skill": skill})
				else:
					sim._activate_practice_skill(actor, "liuli")
					sim._emit("skill", {"actor": actor, "skill": "liuli"})
				var moved := {"actor": actor, "source": f.source, "target": target, "card": "sha"}
				if f.has("nature"):
					moved.nature = f.nature
				sim._emit("target_redirect", moved)
				if mou or skill == SPAccord.GAO or (sim._native_batch02_tactics() and sim._has_skill(target, "mou_liuli")):
					# Re-declare the replacement at the same index. Every accepted
					# redirect pays a physical card, so chains have a finite cost.
					f.declare_index -= 1
				if mou:
					sim._native_liuli_heart(f, actor, heart)
		"fankui_offer":
			if op.action == "pass":
				sim._resume_after_personal_damage_skill(f)
			else:
				var source := int(f.source)
				var skill := String(f.get("hero_fankui_skill", "fankui"))
				sim._activate_practice_skill(actor, "fankui")
				sim._emit("skill", {"actor": actor, "skill": skill})
				sim._open("fankui_pick", actor, _feedback_options(sim, actor, source),
					{"source": source, "target": source, "effect": skill})
		"fankui_pick":
			sim._snatch_card(actor, int(f.source), op, String(f.get("hero_fankui_skill", "fankui")))
			sim._resume_after_personal_damage_skill(f)
