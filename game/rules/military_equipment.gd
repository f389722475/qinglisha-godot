extends RefCounted
## Equipment requests for the standard/EX/military identity deck.
## Stateless: all pending choices and physical cards are owned by MatchKernel.

const C := preload("res://content/identity_catalog.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Sb := preload("res://rules/pc_shibei_rules.gd")
const Relics := preload("res://content/pc_guozhan_relics.gd")
const Practice := preload("res://rules/pc_country_practice_rules.gd")
const Shu := preload("res://rules/pc_country_shu_battle.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Zhong := preload("res://rules/pc_native_shi_zhonghui_rules.gd")
const Zhao := preload("res://rules/pc_native_shi_zhaoyun_rules.gd")
const MouCoop := preload("res://rules/pc_native_mougong_cooperation_rules.gd")
const MouMartial := preload("res://rules/pc_native_mougong_martial_rules.gd")
const Pindian := preload("res://rules/pc_native_pindian.gd")
const MOUNTS := ["offensive_mount", "defensive_mount"]
const OPTIONS := ["fan_change", "swords_offer", "swords_choice", "axe_pay", "blade_retry",
	"ice_offer", "ice_pick", "bow_mount", "spear_pay", "spear_target", "ox_transfer"]


static func play_sha_options(sim, result: Array[Dictionary], actor: int, id: int, skill: String, weapon: String, spend_mount: bool, quota := false, granted_hand := false) -> void:
	var seats: Array[int] = []
	var additional := Wu.tianyi(sim, actor) or Pindian.extra_sha(sim, actor) > 0
	var skip_range := Shu.no_range(sim, actor, id, skill) or Wu.tianyi(sim, actor)
	for delta in range(1, sim._seat_count):
		var target: int = (actor + delta) % sim._seat_count
		if quota and not sim._native_sha_over_quota(actor, target):
			continue
		var red_range: bool = sim._native_force_red_range(actor) and C.is_red(Wu.suit(sim, actor, id))
		if sim._native_batch05() and sim.Hand16.form(skill):red_range=sim._native_force_red_range(actor) and C.is_red(sim.Hand16.form_suit(sim,actor,id,skill))
		if sim._sha_in_range(actor, target, weapon, spend_mount, false, granted_hand or red_range or sim._native_sha_range_exempt(actor, id, skill),
				sim._native_sha_rank_range(actor, id),[id]) or (skip_range and sim._present(target)):
			seats.append(target)
			result.append(sim._sha_option("use", id, target, skill, actor))
	# The identity weapon needs the last hand card. The Guozhan
	# weapon instead filters the factions in the declared set.
	var country: bool = sim._pc_shibei and weapon == "gz_fangtian"
	var halberd: bool = country or (weapon == "fangtian" and sim._variant != C.Variants.TREASURES and sim._players[actor].hand == [id])
	var cap := 1 + int(additional) + (2 if halberd else 0)
	if cap == 1:
		return
	for mask in range(1, 1 << seats.size()):
		var targets: Array[int] = []
		for i in seats.size():
			if mask & (1 << i):
				targets.append(seats[i])
		if targets.size() < 2 or targets.size() > cap or (country and not Sb.valid_halberd(sim, targets)):
			continue
		var opt: Dictionary = sim._sha_option("use", id, targets[0], skill, actor)
		opt.targets = targets
		if Wu.tianyi(sim, actor):
			opt.wu_tianyi = true
		for seat in targets.slice(1):
			opt.id += ":%d" % seat
		result.append(opt)


static func project_physical_sha_distance(sim, actor: int, decision: Dictionary) -> void:
	# Sha.lua:608–611,853–863,916–917. Annotate only the actor's view
	# copy, never _choice (the stable command and replay fingerprint).
	var hand: Array = sim._players[actor].hand
	var weapon: String = sim._equipment(actor, "weapon")
	# This is the ordinary play window, not a skill's target-specific
	# extra Slash allowance. Skip rather than relabel a quota refusal.
	if sim._sha_used >= sim._standard_sha_limit(actor, weapon) and weapon != "zhuge":
		return
	var options_by_card: Dictionary = {}
	for op: Dictionary in decision.options:
		var id: int = op.card
		if (op.action == "use" and op.effective == "sha" and op.skill.is_empty()
				and not op.has("borrowed_from") and id in hand and sim._cards[id].type == "sha"):
			if not options_by_card.has(id):
				options_by_card[id] = []
			options_by_card[id].append(op)
	for id: int in options_by_card:
		var options: Array = options_by_card[id]
		var legal: Array = options.map(func(op: Dictionary) -> int: return int(op.target))
		var rejected: Array[int] = []
		var reach: int = sim._native_sha_rank_range(actor, id)
		for peer: Dictionary in sim._players:
			var target: int = peer.id
			if target == actor or target in legal or not sim._present(target):
				continue
			# Removing only the numeric cap must make the same target legal.
			# Untargetable/dead and other refusals never get this reason.
			if (not sim._sha_in_range(actor, target, weapon, false, false, false, reach, [id])
					and sim._sha_in_range(actor, target, weapon, false, false, false, 2147483647, [id])):
				rejected.append(target)
		if not rejected.is_empty():
			for op: Dictionary in options:
				op.pc_sha_distance_rejections = rejected


static func begin_sha(sim, actor: int, target: int, cards: Array, skill: String,
		count_sha: bool, targets: Array, already_ordered := false, extra_damage := 0, given_nature := "", provider := -1, native_fields := {}) -> void:
	if sim._native_batch05() and skill==sim.Battle17.HUN and cards.size()==2 and provider<0:
		native_fields=native_fields.duplicate()
		native_fields.merge({"sp4_virtual_sha":true,"b4_cast_nature":true,"j17_hun_source":actor,"j17_hun_play":actor==sim._active and sim._phase=="play"},true)
		given_nature=""
		sim.Ledger.skill(sim,actor,skill)
	if sim._native_batch05() and sim.Hand16.form(skill) and cards.size()==1 and provider<0:
		native_fields=native_fields.duplicate()
		native_fields.merge({"sp4_virtual_sha":true,"b4_cast_nature":true,"j16_effective_face":sim.Hand16.declared_face(sim,actor,int(cards[0]),skill)},true)
		given_nature=sim._natural_sha(int(cards[0]),"sha",skill)
		skill=sim.Hand16.JIAN
		sim._hero_turn.j16_jian_phase=sim.Hand16.F.epoch(sim)
		sim.Ledger.skill(sim,actor,skill)
	if sim._native_batch05() and sim.Transforms5.uses(skill) and provider < 0 and not native_fields.has("b5_declared_form"):
		sim.Transforms5.commit(sim, actor, skill, "sha")
		sim.Ledger.skill(sim, actor, skill)
		native_fields = native_fields.duplicate()
		native_fields.merge({"b5_declared_form": skill, "sp4_virtual_sha": true, "b4_cast_nature": true}, true)
	if sim._native_jsrg_ci_sha(actor,target,skill,targets,count_sha,native_fields):return
	if sim._native_yj4_ink_sha(actor,target,cards,skill,count_sha,targets,native_fields):return
	if sim._native_yj4_reverse_payment(actor,target,skill,count_sha,targets,extra_damage,native_fields):return
	if sim._native_batch03() and skill == "sp_weijing" and provider < 0:
		sim._native_sp_pay_weijing(actor)
		cards = []
	elif sim._native_batch02_tactics() and skill == Zhao.WU and provider < 0:
		Zhao.spend(sim, actor)
		cards = []
	elif provider < 0 and sim._native_spend_mou_rende(actor, skill):
		cards = []
	if (skill == "shen_longhun_fire" and cards.size() == 2) or sim._native_dragon_loan_used(provider, cards):
		extra_damage += 1
		given_nature = "fire"
	var longdan := provider < 0 and MouCoop.pay_longdan(sim, actor, skill)
	var liaoshi: bool = provider < 0 and sim._native_pay_liaoshi(actor, skill)
	var used := {"actor": actor, "target": target, "card": "sha", "virtual": not skill.is_empty()}
	var owner := actor if provider < 0 else provider
	var hand_use: bool = sim._native_v4() and owner == actor and not cards.is_empty() and cards.all(
		func(id: int) -> bool: return sim._native_is_real_use_hand(actor, id))
	if hand_use:
		used.native_hand = true
	var first_suit: bool = sim._native_first_suit_use(actor, cards, hand_use)
	var borrowed: Array[Dictionary] = []
	if provider >= 0:
		used.provider = provider
		used.skill_form = skill
	var nature := given_nature
	var colors := {}
	var shown: Array[Dictionary] = []
	var lost_lion := false
	var cv_fangtian: bool = (sim._variant == C.Variants.TREASURES and not already_ordered
		and cards.size() == 1 and sim._equipment(actor, "weapon") == "fangtian"
		and sim._players[actor].hand == cards)
	sim._native_move_begin()
	for id: int in cards:
		var card: Dictionary = Wu.face(sim, owner, id)
		if native_fields.has("j16_effective_face"):
			used.materials=[card];card=native_fields.j16_effective_face;used.j16_effective_face=card
		colors[C.is_red(card.suit)] = true
		shown.append(card)
		if not already_ordered:
			var lender: int = sim._native_use_origin(owner, id)
			if lender != owner:
				borrowed.append({"id": id, "owner": lender})
			if sim._native_take_for_use(owner, id):
				lost_lion = true
			sim._ordering.append(id)
	sim._native_move_end()
	if not borrowed.is_empty():
		used.borrowed = borrowed
		used.source_skill = "shi_haoshi"
		if cards.size() == 1 and provider < 0:
			used.provider = int(borrowed[0].owner)
	if lost_lion:
		sim._heal(owner, owner, "baiyin")
	if cards.size() == 1:
		used.shown = shown[0]
		if sim._is_fierce_peach(int(cards[0])):
			used.virtual = true
		if provider < 0:
			nature = sim._natural_sha(int(cards[0]), "sha", skill, String(shown[0].suit), actor)
	else:
		# Two spear materials or none for a granted use. No fabricated suit/rank.
		used.materials = shown
		if cards.is_empty() and skill in ["shensu", "rende", "dushi", "shuangren", "jie_rende", "jie_shensu", "yingjian", "shi_zhanlie", "shi_daozhuan", "shi_jianji", "mou_xianchou", "mou_yingwu", "shi_wuyi", "mou_rende", "mou_jijiang", MouCoop.XIE, "mou_shensu", "sp_qinguo", "sp_zhiyi", "sp_weijing"]:
			used.skill_form = skill
	var stage03_free: bool = cards.size() == 1 and sim._native_sp_material_sha_free(actor, int(cards[0]), skill)
	var counted: bool = count_sha and not sim._native_shi_free_count(actor) and not first_suit and not stage03_free and not sim._native_first_hunt_sha(actor,target,targets)
	if counted:
		sim._sha_used += 1
		if sim._pcgz:
			Practice.sha_used(sim, actor, sim._equipment(actor, "weapon"))
		elif sim._sha_used > 1 and sim._native_unlimited_sha(actor) and (not sim._native_batch02_tactics()
				or sim._has_skill(actor, "paoxiao") or sim._has_skill(actor, "jie_paoxiao")):
			sim._emit("skill", {"actor": actor, "skill": "jie_paoxiao" if sim._native_v5() and sim._has_skill(actor, "jie_paoxiao") else "paoxiao"})
	if sim._native_batch04() and skill in ["sp4_zujin","yj_jiaozhao"]:
		sim._native_yj4_commit_form(actor,"sha",skill);used.skill_form=skill
	if sim._native_batch05() and skill==sim.Van18.JIN:nature="";used.skill_form=skill
	if native_fields.get("sp4_virtual_sha",false):
		if native_fields.get("b4_cast_nature",false):nature=given_nature
		used.virtual=true
		used.skill_form=skill
	if native_fields.get("b89_tao", false) or native_fields.get("b89_miao", false):
		nature = given_nature
		used.virtual = true
		used.skill_form = skill
	if native_fields.get("b88_xiu", false):
		used.virtual = true
		used.skill_form = "sp_weizhuang_xiuge"
	if native_fields.has("b83_lian_owner"):
		used.skill_form = skill
		used.skill_owner = int(native_fields.b83_lian_owner)
	elif native_fields.has("b5_directed_owner"):
		used.skill_owner=int(native_fields.b5_directed_owner)
		used.skill_form=skill
	elif not skill.is_empty() and provider < 0 and skill != "mou_jijiang" and not native_fields.get("sp4_virtual_sha",false):
		sim._activate_practice_skill(actor, skill)
		var cue := {"actor": actor, "skill": MouCoop.LD if longdan else "mou_liaoshi" if liaoshi else "shen_longhun" if skill == "shen_longhun_fire" else skill}
		if skill == "shi_zhanlie" and sim._native_shi_zhanlie_forms():
			cue.native_sound_time = 2 # SGsRoleSpellUseRep.spellIndex=3
		if skill == Zhao.WU and cards.is_empty() and sim._native_079_skill_cast_rules():
			# The chosen subtype belongs to this committed declaration. The
			# later Zhuque decision may put the card on a different publish.
			cue.pc_wuyi_cast = {"effect": "sha", "nature": given_nature}
		sim._emit("skill", cue)
	nature = sim._native_sha_nature(actor, nature)
	var declared := targets.duplicate() if not targets.is_empty() else [target]
	var weapon: String = sim._equipment(actor, "weapon")
	if declared.size() > 1:
		used.targets = declared.duplicate()
		if skill == "shen_wumou":
			pass # This target set belongs to the original trick, not the weapon.
		elif Wu.tianyi(sim, actor) and declared.size() == 2:
			used.wu_tianyi = true
		elif Pindian.extra_sha(sim, actor) > 0:
			used.tianyi = true
			if declared.size() > 2:
				sim._emit("skill", {"actor": actor, "skill": "fangtian"})
		elif skill not in ["shi_zhanlie", "sp_jiezhu"] and not native_fields.get("sp4_virtual_sha",false):
			sim._emit("skill", {"actor": actor, "skill": "gz_fangtian" if weapon == "gz_fangtian" else "fangtian"})
	if declared.has(sim._lord):
		sim._players[actor].threat += 1
	var frame := {"source": actor, "target": target, "effect": "sha", "material": -1 if cards.is_empty() else int(cards[0]),
		"materials": cards.duplicate(), "sha_targets": declared, "index": 0, "step": "sha_announce",
		"ignore_armor": weapon == "qinggang", "black": colors.size() == 1 and colors.has(false), "used": used}
	frame.merge(native_fields)
	if sim._native_batch05():
		if frame.get("b11_guli",false):frame.ignore_armor=true
		if not sim._native_112_shidi_materials():
			sim.Frontier11.sha_declared(sim,actor,frame,shown)
	if sim._native_batch05() and skill==sim.Wen9.CHONG:frame.b9_chong=true;frame.ignore_armor=true
	if sim._native_batch04():
		if skill=="sp4_jibing":used.skill_form=skill
		extra_damage += sim._native_sp4_sha_declared(frame)
		if (skill.is_empty() or skill=="sp_aocai") and cards.size()==1 and not used.get("virtual",false):
			frame.sp4_literal=true
	if sim._native_batch03():
		frame.b81_counted = counted
		frame.b82_literal = skill.is_empty() or skill == "sp_aocai"
		extra_damage += sim._native_sp_sha_bonus(actor) + sim._native_sp_converted_sha_bonus(actor, cards, skill)
		sim._native_sp_mark_sha(frame, skill, cards, hand_use)
		if frame.get("b53_ignore_armor", false):
			frame.ignore_armor = true
	if sim._native_batch02_tactics() and sim._has_skill(actor, "shen_shenzhu"):
		frame.b40_actual_sha = skill.is_empty() and shown.size() == 1 and shown[0].type == "sha" and not used.virtual
	if longdan:
		frame.b27_ld_used = true
	if sim._native_batch02_tactics() and skill == MouCoop.XIE:
		frame.b27_xie = true
	if sim._native_batch02_tactics() and counted and MouMartial.xianzhen_target(sim, actor) >= 0:
		frame.b26_sha_counted = true
	if sim._native_batch02_routes() and used.get("native_hand", false):
		frame.b6_from_hand = true
	if sim._native_batch02_tactics() and Zhong.forbids_reply(sim, actor):
		frame.v4_no_response = true
		sim._form_cue(actor,1501,1)
	if skill == "shi_ganjue":
		frame.b4_ganjue_suit = shown[0].suit
	if sim._native_v5():
		frame.v5_heart_sha = shown.size() == 1 and shown[0].suit == "heart"
		if skill in ["wusheng", "jie_wusheng"]:
			frame.wusheng_spell_id = 33 if skill == "wusheng" else 685
		elif sim._native_batch02_tactics() and skill == MouMartial.WU:
			frame.wusheng_spell_id = 1217
	if sim._native_hero_rules:
		frame.hero_red_sha = colors.size() == 1 and colors.has(true)
		if frame.hero_red_sha and sim._native_force_red_range(actor):
			frame.v4_red_no_dodge = true
	if Shu.enabled(sim) and skill == "longdan":
		frame.shu_longdan_cast = true
	if cv_fangtian:
		frame.cv_fangtian = true
	if sim._pc_shibei:
		if weapon == "gz_qinglong":
			frame.sb_qinglong = declared.duplicate()
		elif weapon == "gz_fangtian" and declared.size() > 1:
			frame.sb_fangtian = true
	if native_fields.get("b88_xiu", false):
		frame.hero_played_skill = "sp_weizhuang_xiuge"
	if extra_damage != 0:
		frame.base_damage = 1 + extra_damage
	if not nature.is_empty():
		frame.nature = nature
	if (actor == sim._active or (sim._native_batch02_routes() and sim._players[actor].get("b6_qing_wine_turn", -1) == sim._turn)) and sim._players[actor].wine_ready:
		sim._players[actor].wine_ready = false
		frame.wine_boost = 1
		used.wine_boost = 1
		if sim._native_batch05():
			frame.j18_wines=int(sim._players[actor].get("j18_wines",1))
			frame.wine_boost=frame.j18_wines;used.wine_boost=frame.wine_boost
			sim._players[actor].erase("j18_wines")
		if sim._native_batch03():
			frame.wine_boost += int(sim._players[actor].get("b88_wine", 0))
			used.wine_boost = frame.wine_boost
			sim._players[actor].erase("b88_wine")
	if weapon == "zhuque" and nature.is_empty():
		frame.step = "sha_fan"
	if sim._native_batch05():sim.Pursuit8.stamp_sha(sim,actor,frame,used,cards,shown)
	if sim._native_112_shidi_materials():
		# Single material can acquire a new effective face (e.g. LiuBing).
		# A multi-material or material-free Sha has no such single face.
		sim.Frontier11.sha_declared(sim,actor,frame,[used.shown] if used.has("shown") else shown)
	if sim._native_batch05():sim.Van18.begin(sim,actor,frame)
	sim._native_sha_start(frame)
	sim._new_frame("card", frame)
	if cards.size() == 2 and skill in ["zhangba", "shen_longhun_fire"]:
		sim._pending_cast_faces[int(sim._frames.back().id)] = skill


static func sha_step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	match f.step:
		"sha_fan":
			# ZhuQueYuShan.lua:14–24,79–103: trigger on this declaration;
			# the original physical card itself never changes nature.
			sim._open("fan_change", actor, _invoke(sim, "zhuque"), f)
		"sha_announce":
			var used: Dictionary = f.used
			if f.has("nature"):
				used.nature = f.nature
			sim._emit("use", used)
			f.erase("used")
			if sim._pc_skills:
				f.declare_index = 0
				f.step = "sha_define"
			else:
				f.step = "sha_next"
			if f.get("cv_fangtian", false):
				f.erase("cv_fangtian")
				CV.offer_fangtian(sim, f)
		"sha_next":
			if f.has("b12_armor_base"):
				f.ignore_armor = bool(f.b12_armor_base)
				f.erase("b12_armor_base")
			if f.has("b26_xian_armor_base"):
				f.ignore_armor = bool(f.b26_xian_armor_base)
				f.erase("b26_xian_armor_base")
			while int(f.index) < f.sha_targets.size():
				var next := int(f.sha_targets[f.index])
				f.index += 1
				if sim._native_batch03() and int(f.index) - 1 in f.get("b87_lian_cancel", []):
					continue
				if not sim._present(next):
					continue
				f.target = next
				if next in f.get("b26_xian_ignore", []) or sim._native_yj4_armor_bypass(actor,next):
					f.b26_xian_armor_base = bool(f.ignore_armor)
					f.ignore_armor = true
				if sim._pcgz:
					f.erase("pcgz_answered")
				if sim._native_hero_rules:
					f.erase("hero_answered")
				if Shu.enabled(sim):
					f.erase("shu_longdan_guard")
				if sim._pc_yongjian:
					f.erase("yj_nvzhuang")
				f.step = "sha_guard"
				if not sim._pc_skills and sim._players[actor].alive and sim._equipment(actor, "weapon") == "cixiong" and (
						(sim._players[actor].hero == "huangyueying") != (sim._players[next].hero == "huangyueying")):
					sim._open("swords_offer", actor, _invoke(sim, "cixiong"), f)
				return
			f.step = "finish"
		"sha_guard":
			if sim._pc_yongjian and not sim._players[target].alive:
				f.step = "sha_next"
				return
			if CV.offer_armor(sim, f, f.sha_targets.size() == 1):
				return
			var armor := "" if f.ignore_armor else blocker(sim, f, target)
			if not armor.is_empty():
				ineffective(sim, f, target, armor)
				f.step = "sha_next"
			else:
				f.armor_used = false
				f.step = "dodge"
				if sim._pc_yongjian and not f.ignore_armor:
					sim._yongjian_sha_guard(f)
		"swords_choice":
			# CiXiongShuangGuJian.lua:15–49,55–68: the defender chooses.
			var options: Array[Dictionary] = []
			for id: int in sim._players[target].hand:
				options.append(sim._opt("discard", id, -1, "cixiong"))
			options.append(sim._opt("let_draw"))
			sim._open("swords_choice", target, options, f)
		"axe_pay":
			var options: Array[Dictionary] = []
			for id: int in _axe_cards(sim, actor):
				if id != int(f.get("paid_first", -1)):
					options.append(sim._opt("discard", id, -1, "guanshi"))
			options.append(sim._opt("pass"))
			sim._open("axe_pay", actor, options, f)
			if sim._native_115_equip_material_rules() and not f.has("paid_first"):
				var spec := MaterialEdit.make(MaterialEdit.cards(sim._choice, "discard"), 2, 2)
				if not spec.is_empty():
					spec.hint = "贯石斧：弃置两张其他牌，令此【杀】仍然生效"
					sim._choice.equipment_edit = spec


static func blocker(sim, f: Dictionary, target: int) -> String:
	var armor: String = sim._effect_armor(target)
	if sim._pc_shibei and Sb.fire_armor(sim, f, target):
		return armor
	if armor == "renwang" and f.effect == "sha" and f.get("black", false):
		return armor
	if armor == C.JX_RENWANG and f.effect == "sha" and (f.get("black", false) or f.get("v5_heart_sha", false)):
		return armor
	if armor in ["tengjia", "ys_tengjia", C.JX_RATTAN] and (f.effect == "sha" and not f.has("nature")
			or (armor in ["tengjia", C.JX_RATTAN] and f.effect in ["nanman", "wanjian"])):
		return armor
	return ""


static func ineffective(sim, f: Dictionary, target: int, armor: String) -> void:
	_skill(sim, target, armor, "guard" if armor == "tengjia" else "")
	sim._emit("card_ineffective", {"actor": int(f.source), "target": target, "card": f.effect, "skill": armor})


static func dodged(sim, f: Dictionary) -> void:
	if sim._native_batch05() and sim.Wen12.dodged(sim,f):return
	if sim._native_yj4_front_dodged(f):return
	if sim._native_batch05():sim.Vanguard7.after_dodge(sim,f)
	if f.get("sb_fangtian", false):
		for i in range(int(f.index), f.sha_targets.size()):
			var seat := int(f.sha_targets[i])
			if sim._present(seat):
				sim._emit("card_ineffective", {"actor": f.source, "target": seat,
					"card": "sha", "skill": "gz_fangtian"})
		f.step = "finish"
		return
	f.step = "sha_next"
	var actor := int(f.source)
	var target := int(f.target)
	if not sim._players[actor].alive or not sim._players[target].alive:
		return
	match sim._equipment(actor, "weapon"):
		"guanshi":
			# GuanShiFu.lua:28–39,71–110. Cannot pay with the axe.
			if _axe_cards(sim, actor).size() >= 2:
				f.step = "axe_pay"
		"qinglong":
			open_blade_retry(sim, f, actor, target)


static func open_blade_retry(sim, f: Dictionary, actor: int, target: int) -> void:
	var options: Array[Dictionary] = []
	for opt: Dictionary in sim._responses(actor, "sha", true, target):
		if int(opt.card) < 0 and opt.action == "pc_hero_guhuo_reply":
			if sim._native_target_allowed(actor, target, "sha"):
				opt.target = target
				options.append(opt)
		elif int(opt.card) != int(sim._players[actor].weapon) or (int(opt.card) < 0 and opt.skill == "mou_rende"):
			options.append(sim._response_sha_option("use_sha", actor, target, opt))
	if sim._native_hero_rules and not sim._native_blocks_sha(target):
		sim._append_native_lord_response(options, actor, target, "blade_retry", f)
		sim._append_native_dao(options, actor, "sha", target, "blade_retry")
	if not options.is_empty():
		options.append(sim._opt("pass"))
		sim._open("blade_retry", actor, options, f)


static func start_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var target := int(f.target)
	var n := int(f.get("amount", 1))
	f.step = "damage_apply"
	if f.get("direct_sha", false) and not f.has("chain_from") and sim._players[actor].alive:
		match sim._equipment(actor, "weapon"):
			"guding":
				if sim._players[target].hand.is_empty():
					n += 1
					_skill(sim, actor, "guding")
			"hanbing":
				if not sim._zone_choices(target, false, actor).is_empty():
					sim._open("ice_offer", actor, _invoke(sim, "hanbing"), f)
					return true
			"qilin":
				var options: Array[Dictionary] = []
				for slot: String in (MOUNTS + [Relics.MOUNT] if sim._pc_relics else MOUNTS):
					if int(sim._players[target][slot]) >= 0:
						options.append(sim._opt("remove_" + slot, -1, target, sim._equipment(target, slot)))
				if not options.is_empty():
					options.append(sim._opt("pass"))
					sim._open("bow_mount", actor, options, f)
					return true
	f.amount = n
	return false


static func adjusted_damage(sim, f: Dictionary, nominal: int) -> int:
	if f.get("ignore_armor", false):
		return nominal
	var target := int(f.target)
	var armor: String = sim._effect_armor(target)
	if armor in ["tengjia", "ys_tengjia", C.JX_RATTAN] and f.get("nature", "") == "fire":
		_skill(sim, target, armor, "fire" if armor == "tengjia" else "")
		return nominal + 1
	if armor == "baiyin" and nominal > 1:
		_skill(sim, target, armor)
		return 1
	return nominal


static func damage_step(sim, f: Dictionary) -> void:
	# HanBingJian.lua:27–56 is the trigger; the hand/equipment
	# picker resolves each of the replacement discards separately.
	var options: Array[Dictionary] = sim._zone_choices(int(f.target), false, int(f.source))
	if int(f.ice_left) <= 0 or options.is_empty():
		sim._frames.pop_back()
		return
	sim._open("ice_pick", int(f.source), options, f)


static func append_spear(sim, options: Array[Dictionary], actor: int, using_card := true) -> void:
	if sim._equipment(actor, "weapon") != "zhangba":
		return
	var ids := _spear_materials(sim, actor, using_card)
	if ids.size() < 2:
		return
	var palette: Array = sim._native_reply_colors(actor)
	if not palette.is_empty() and not ids.any(func(a: int) -> bool:
			return ids.any(func(b: int) -> bool: return a != b and sim._native_reply_materials(actor, [a, b], palette))):
		return
	options.append(sim._opt("spear", -1, -1, "sha", "zhangba"))


static func _spear_materials(sim, actor: int, using_card := true) -> Array[int]:
	var ids: Array[int] = sim._native_shared_cards(actor, sim._hand_materials(actor))
	return ids.filter(func(id: int) -> bool: return sim._native_material_allowed(actor, id, using_card))


static func _spear_suit(sim, actor: int, pair: Array) -> bool:
	var in_hand: bool = pair.all(func(id: int) -> bool: return sim._native_is_real_use_hand(actor, id))
	return sim._native_suit_exemption(actor, pair, in_hand)


static func suit_pair_available(sim, actor: int) -> bool:
	if sim._equipment(actor, "weapon") != "zhangba":
		return false
	var ids := _spear_materials(sim, actor)
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if _spear_suit(sim, actor, [ids[i], ids[j]]):
				return true
	return false


static func start_spear(sim, actor: int, original: String, chosen_target := -1) -> void:
	var parent: Dictionary = {} if sim._frames.is_empty() else sim._frames.back()
	var target := -1
	if original == "pc_native_luanwu_sha":
		target = chosen_target
	elif original == "pc_native_provoked_sha":
		target = int(parent.source)
	elif original == "collateral_sha":
		target = int(parent.collateral_victim)
	elif original == "blade_retry":
		target = int(parent.target)
	elif original == "duel":
		target = int(parent.other)
	elif original in ["aoe_sha", "sp_respond"]:
		target = int(parent.source)
	sim._new_frame("spear", {"source": actor, "target": target, "original": original,
		"effect": "zhangba", "materials": []})


static func _spear_targets(sim, f: Dictionary, materials: Array) -> Array[Dictionary]:
	var actor := int(f.source)
	var options: Array[Dictionary] = []
	var wide := Wu.tianyi(sim, actor)
	var native_pair: bool = f.original == "play" and Pindian.extra_sha(sim, actor) > 0
	var red_range: bool = sim._native_force_red_range(actor) and materials.all(func(id: int) -> bool: return C.is_red(Wu.suit(sim, actor, id)))
	var quota: bool = (sim._native_v5() and f.original == "play" and not sim._native_unlimited_sha(actor)
		and sim._sha_used >= sim._standard_sha_limit(actor, "zhangba") and not sim._native_shi_free_count(actor)
		and (not sim._native_may_have_suit_exemption(actor) or not _spear_suit(sim, actor, materials)))
	for seat in range(sim._seat_count):
		if quota and not sim._native_sha_over_quota(actor, seat):
			continue
		if (f.original != "pc_native_provoked_sha" or seat == int(f.target)) and (
				sim._sha_in_range(actor, seat, "zhangba", false, false, red_range or sim._native_sha_range_exempt(actor, -1, "zhangba")) or (wide and seat != actor and sim._present(seat))):
			options.append(sim._opt("aim", -1, seat, "sha", "zhangba"))
			if wide or native_pair:
				for second in range(seat + 1, sim._seat_count):
					if quota and not sim._native_sha_over_quota(actor, second):
						continue
					if (wide and second != actor and sim._present(second)) or (native_pair and sim._sha_in_range(actor, second, "zhangba")):
						var pair: Dictionary = sim._opt("aim", -1, seat, "sha", "zhangba")
						pair.targets = [seat, second]
						pair.id += ":%d" % second
						options.append(pair)
	return options


static func _spear_base_quota(sim, actor: int) -> bool:
	return (not sim._native_unlimited_sha(actor) and sim._sha_used >= sim._standard_sha_limit(actor, "zhangba")
		and not sim._native_shi_free_count(actor))


static func _spear_requires_suit(sim, actor: int, f: Dictionary) -> bool:
	return (f.original == "play" and sim._native_may_have_suit_exemption(actor) and _spear_base_quota(sim, actor)
		and not sim._native_sha_over_quota(actor, int(sim._hero_turn.get("v5_xiongluan", -1)))
		and not (sim._native_batch02_tactics() and MouMartial.extra_sha(sim, actor, int(sim._players[actor].get("b26_ws_target", -1)))))


static func _spear_can_pair(sim, actor: int, a: int, b: int, palette: Array, requires_suit: bool) -> bool:
	return (a != b and (not requires_suit or _spear_suit(sim, actor, [a, b]))
		and (palette.is_empty() or sim._native_reply_materials(actor, [a, b], palette)))


static func _single_spear_peers(sim, f: Dictionary, materials: Array) -> Array[int]:
	var peers: Array[int] = []
	for op in _spear_targets(sim, f, materials):
		if not op.has("targets"):
			peers.append(int(op.target))
	return peers


static func _spear_edit(sim, f: Dictionary, palette: Array, requires_suit: bool) -> Dictionary:
	var legal := MaterialEdit.cards(sim._choice, "select")
	var spec := MaterialEdit.make(legal, 2, 2)
	if spec.is_empty():
		return {}
	var actor := int(f.source)
	# ZhangBaSheMao:getOptTips and onClickOK use two cards, and attach the
	# selected target to the same active-use message. Existing extra-target
	# forms retain their separate multi-seat aim instead of dropping targets.
	var active: bool = f.original == "play" and not (Wu.tianyi(sim, actor) or Pindian.extra_sha(sim, actor) > 0)
	var pair_sensitive: bool = active and (sim._native_force_red_range(actor)
		or (_spear_base_quota(sim, actor) and sim._native_may_have_suit_exemption(actor)))
	if active:
		spec.targets_after_material = true
		if not pair_sensitive:
			spec.targets = _single_spear_peers(sim, f, [legal[0], legal[1]])
			if spec.targets.is_empty():
				return {}
	if pair_sensitive or requires_suit or not palette.is_empty():
		spec.seconds = {}
		if pair_sensitive:
			spec.pair_targets = {}
		for id in legal:
			spec.seconds[id] = []
		for i in legal.size():
			var a := legal[i]
			for j in range(i + 1, legal.size()):
				var b := legal[j]
				if not _spear_can_pair(sim, actor, a, b, palette, requires_suit):
					continue
				if pair_sensitive:
					var peers := _single_spear_peers(sim, f, [a, b])
					if peers.is_empty():
						continue
					spec.pair_targets[MaterialEdit.pair_key(a, b)] = peers
					for seat in peers:
						if seat not in spec.targets:
							spec.targets.append(seat)
				spec.seconds[a].append(b)
				spec.seconds[b].append(a)
		if spec.seconds.values().all(func(ids: Array) -> bool: return ids.is_empty()):
			return {}
	spec.hint = "选择2张手牌，将其当【杀】使用"
	return spec


static func spear_step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var count: int = f.materials.size()
	var options: Array[Dictionary] = []
	if count == 2:
		options = _spear_targets(sim, f, f.materials)
		options.append(sim._opt("pass"))
		sim._open("spear_target", actor, options, f)
	else:
		var using_card: bool = not f.original in ["aoe_sha", "duel", "sp_respond"]
		var ids := _spear_materials(sim, actor, using_card)
		var palette: Array = [] if using_card else sim._native_reply_colors(actor)
		var requires_suit := _spear_requires_suit(sim, actor, f)
		for id in ids:
			if f.materials.has(id):
				continue
			if requires_suit or not palette.is_empty():
				if count == 1 and not _spear_can_pair(sim, actor, int(f.materials[0]), id, palette, requires_suit):
					continue
				if count == 0 and not ids.any(func(b: int) -> bool: return _spear_can_pair(sim, actor, id, b, palette, requires_suit)):
					continue
			options.append(sim._opt("select", id, -1, "zhangba"))
		options.append(sim._opt("pass"))
		sim._open("spear_pay", actor, options, f)
		sim._choice.material_count = count
		if count == 0 and sim._native_115_equip_material_rules():
			sim._choice.equipment_edit = _spear_edit(sim, f, palette, requires_suit)


static func _commit_spear(sim, f: Dictionary, target: int, targets: Array = []) -> void:
	sim._frames.pop_back()
	var actor := int(f.source)
	var original: String = f.original
	if original == "pc_native_luanwu_sha":
		sim._native_luan_sha(actor, target, f.materials, "zhangba")
		return
	if original == "pc_native_provoked_sha":
		sim._native_finish_provocation(actor, f.materials, "zhangba")
		return
	if original in ["aoe_sha", "duel", "sp_respond"]:
		var parent: Dictionary = sim._frames.back()
		if original == "duel":
			sim._duel_response(parent, actor)
		elif original == "aoe_sha":
			parent.step = "next_target"
		var shown: Array[Dictionary] = []
		var in_hand: bool = sim._native_v4() and f.materials.all(func(card_id: int) -> bool: return sim._native_is_real_use_hand(actor, card_id))
		var ordered: bool = original == "duel" and sim._native_retain_duel_reply(parent, actor, f.materials)
		var borrowed: Array[Dictionary] = []
		sim._native_move_begin()
		for id: int in f.materials:
			var face: Dictionary = Wu.face(sim, actor, id) if sim._native_v3() else sim._public_card(id)
			var lender: int = sim._native_use_origin(actor, id)
			if lender != actor:
				borrowed.append({"id": id, "owner": lender})
			sim._native_take_for_use(actor, id)
			if ordered:
				sim._ordering.append(id)
			else:
				sim._to_discard(id, String(face.suit))
			shown.append(face)
		sim._native_move_end()
		_skill(sim, actor, "zhangba")
		var response := {"actor": actor, "target": target, "card": "sha", "virtual": true, "materials": shown}
		if in_hand:
			response.native_hand = true
		if not borrowed.is_empty():
			response.borrowed = borrowed
			response.source_skill = "shi_haoshi"
		var no_draw: Array[int] = []
		sim._emit("respond", response, false, no_draw, "zhangba")
		if original == "sp_respond":
			sim._qizheng_response(parent)
		return
	if original == "collateral_sha":
		sim._frames.back().step = "finish"
	begin_sha(sim, actor, target, f.materials, "zhangba", original == "play", targets)


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	var accept: bool = op.action != "pass"
	var target := int(f.target)
	match kind:
		"fan_change":
			if accept:
				_skill(sim, actor, "zhuque")
				if sim._native_batch03():
					f.b82_changed_nature = true
				f.nature = "fire"
			f.step = "sha_announce"
		"swords_offer":
			if not accept and sim._pc_skills:
				f.step = "sha_specify"
			if accept:
				_skill(sim, actor, "cixiong")
				f.step = "swords_choice"
		"swords_choice":
			if op.action == "discard":
				sim._discard_held(actor, int(op.card), "cixiong")
			else:
				sim._draw(int(f.source), 1)
			f.step = "sha_specify" if sim._pc_skills else "sha_guard"
		"axe_pay":
			if not accept:
				if sim._native_115_equip_material_rules():
					f.erase("paid_first")
				f.step = "sha_next"
			elif op.action == MaterialEdit.COMMIT:
				_commit_axe(sim, f, actor, op.materials)
			elif not f.has("paid_first"):
				f.paid_first = int(op.card)
			else:
				_commit_axe(sim, f, actor, [int(f.paid_first), int(op.card)])
		"blade_retry":
			if accept:
				_skill(sim, actor, "qinglong")
				begin_sha(sim, actor, target, op.get("materials", [int(op.card)]), op.skill, false, [], false, 0, String(op.get("nature", "")))
		"ice_offer":
			if accept:
				_skill(sim, actor, "hanbing")
				sim._emit("damage_prevented", {"actor": actor, "target": target, "card": "sha", "skill": "hanbing"})
				f.ice_left = 2
				f.step = "ice_pick"
		"ice_pick":
			sim._remove_zone_card(target, op, "hanbing", actor)
			f.ice_left -= 1
		"bow_mount":
			if accept:
				_skill(sim, actor, "qilin")
				sim._remove_zone_card(target, op, "qilin", actor)
		"spear_pay":
			if not accept:
				sim._frames.pop_back()
				if f.original == "pc_native_provoked_sha":
					sim._frames.back().step = "strip"
				elif f.original == "pc_native_luanwu_sha":
					sim._native_luan_fail(sim._frames.back())
			elif op.action == MaterialEdit.COMMIT:
				f.materials.assign(op.materials)
				if f.original != "play" or int(op.target) >= 0:
					_commit_spear(sim, f, int(op.target) if f.original == "play" else target)
			else:
				f.materials.append(int(op.card))
				if f.materials.size() == 2 and f.original != "play":
					_commit_spear(sim, f, target)
		"spear_target":
			if accept:
				_commit_spear(sim, f, int(op.target), op.get("targets", []))
			else:
				sim._frames.pop_back()
		"ox_transfer":
			if accept:
				var mate := int(op.target)
				var id := int(sim._players[actor].treasure)
				sim._players[actor].treasure = -1
				sim._native_note_card_loss(actor)
				sim._players[mate].treasure = id
				sim._emit("ox_moved", {"actor": actor, "target": mate, "card": "muniu",
					"amount": sim._ox_cargo[id].size()})
			sim._frames.pop_back()


static func store(sim, actor: int, id: int) -> void:
	sim._ox_used = true
	sim._take(actor, id)
	var ox := int(sim._players[actor].treasure)
	if not sim._ox_cargo.has(ox):
		sim._ox_cargo[ox] = []
	sim._ox_cargo[ox].append(id)
	# Do not emit an ID, face, suit or rank for the stored card.
	sim._emit("ox_stored", {"actor": actor, "card": "muniu", "amount": sim._ox_cargo[ox].size()})
	var options: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		if p.alive and int(p.id) != actor and int(p.treasure) < 0:
			options.append(sim._opt("give_to", -1, int(p.id), "muniu"))
	if not options.is_empty():
		options.append(sim._opt("pass"))
		sim._new_frame("ox", {"step": "transfer", "source": actor, "target": -1, "effect": "muniu", "options": options})


static func _commit_axe(sim, f: Dictionary, actor: int, ids: Array) -> void:
	_skill(sim, actor, "guanshi")
	var first_lion: bool = sim._discard_held(actor, int(ids[0]), "guanshi", true)
	var second_lion: bool = sim._discard_held(actor, int(ids[1]), "guanshi", true)
	if first_lion or second_lion:
		sim._heal(actor, actor, "baiyin")
	f.erase("paid_first")
	sim._fail_card_target(f)


static func _axe_cards(sim, actor: int) -> Array[int]:
	var eligible: Array[int] = []
	eligible.assign(sim._players[actor].hand)
	for slot: String in sim._equip_slots():
		var id := int(sim._players[actor][slot])
		if slot != "weapon" and id >= 0:
			eligible.append(id)
	return sim._native_sp_discard_cards(actor, eligible)


static func _skill(sim, actor: int, key: String, equip_branch := "") -> void:
	var event := {"actor": actor, "skill": key}
	if not equip_branch.is_empty():
		event.native_equip_branch = equip_branch
	sim._emit("skill", event)


static func _invoke(sim, key: String) -> Array[Dictionary]:
	return [sim._opt("invoke", -1, -1, key, key), sim._opt("pass")]
