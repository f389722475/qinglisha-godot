extends RefCounted
## Retail 208 / 220. 忍 and awakenings are distinct from damage and phase counts.

const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Deck := preload("res://rules/pc_native_mougong_deck_rules.gd")
const FRAME := "pc_native_divine_awakening"
const ASK := "pc_native_divine_awakening_choice"
const PLAY := "pc_native_divine_awakening_play"
const REN := "shen_renjie"
const BAI := "shen_baiyin"
const JI := "shen_jilve"
const LIAN := "shen_lianpo"
const HUI := "shen_huishi_11266"
const TIAN := "shen_tianyi_11267"
const ENDOW := "shen_huishi_11268"
const ZUO := "shen_zuoxing"
const JI_FACTIONS := {"魏": "fangzhu", "蜀": "jizhi", "吴": "zhiheng", "群": "wansha"}
const JI_LABELS := {"guicai": "鬼才", "fangzhu": "放逐", "jizhi": "集智", "zhiheng": "制衡", "wansha": "完杀"}
# The timing is still owned by the native skill entry. This table exposes only
# conditions that the currently registered battle pool knows how to consult.
const AWAKE := {"qinxue": "勤学", "jie_zhiji": "志继", "poshi": "破势", "jixi_awakening": "继嗣",
	"hongju": "鸿举", "jie_hunzi": "魂姿", "shi_yunan": "御难", "mou_dujiang": "渡江",
	"mou_zhiji": "志继", "mou_hunzi": "魂姿", BAI: "拜印", TIAN: "天翊", "mobile_shanli": "擅立",
	"sp_fengliang": "逢亮", "sp_fanxiang": "返乡", "sp_juyi": "举义", "sp_qianxin": "潜心"}


static func _frame(sim, owner: int, key: String, stage: String, fields := {}) -> void:
	var out := {"source": owner, "target": -1, "effect": key, "step": stage}
	out.merge(fields, true)
	sim._new_frame(FRAME, out)


static func condition(sim, actor: int, key: String, natural: bool) -> bool:
	return natural or (sim._native_batch02_tactics() and sim._players[actor].get("b39_awake_force", []).has(key))


static func mark_awake(sim, actor: int, key: String) -> void:
	if not AWAKE.has(key):
		return
	var p: Dictionary = sim._players[actor]
	var used: Array = p.get("b39_awake_used", [])
	if key not in used:
		used.append(key)
	p.b39_awake_used = used
	p.get("b39_awake_force", []).erase(key)


static func _unawakened(sim, seat: int) -> Array[String]:
	var keys: Array[String] = []
	var p: Dictionary = sim._players[seat]
	for key: String in AWAKE:
		if sim._has_skill(seat, key, true) and key not in p.get("b39_awake_used", []) and key not in p.get("b39_awake_force", []):
			keys.append(key)
	return keys


static func _ren(sim, actor: int, delta: int) -> void:
	var p: Dictionary = sim._players[actor]
	p.b39_ren = int(p.get("b39_ren", 0)) + delta
	sim._emit("skill_mark", {"actor": actor, "skill": REN, "mark": "忍", "amount": int(p.b39_ren)}, delta > 0)


static func missed(sim, frame: Dictionary, seat: int) -> void:
	if (seat < 0 or int(frame.get("source", -1)) < 0 or seat == int(frame.source)
			or not sim._present(seat) or not sim._has_skill(seat, REN) or frame.get("v4_no_response", false)):
		return
	var p: Dictionary = sim._players[seat]
	if int(p.get("b39_ren_round", -1)) != sim._round:
		p.b39_ren_round = sim._round
		p.b39_ren_count = 0
	if int(p.b39_ren_count) >= 4:
		return
	p.b39_ren_count = int(p.b39_ren_count) + 1
	_ren(sim, seat, 1)


static func hurt(sim, actor: int) -> void:
	sim._players[actor].b39_has_been_hurt = true


static func max_hp(sim, seat: int, delta: int, skill: String, owner := -1) -> void:
	var p: Dictionary = sim._players[seat]
	var updated := maxi(0, int(p.max_hp) + delta)
	var applied := updated - int(p.max_hp)
	p.max_hp = updated
	p.hp = mini(int(p.hp), updated)
	sim._emit("max_hp", {"actor": seat if owner < 0 else owner, "target": seat, "amount": applied, "card": skill})
	if updated == 0 and sim._present(seat):
		sim._kill(-1, seat, "max_hp_zero")


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	var used: Array = p.get("b39_awake_used", [])
	if (sim._has_skill(actor, BAI) and BAI not in used and condition(sim, actor, BAI, int(p.get("b39_ren", 0)) >= 4)):
		Ledger.skill(sim, actor, BAI)
		max_hp(sim, actor, -1, BAI)
		if sim._present(actor):
			Turn.add_skill(sim, actor, JI, BAI)
			Turn.add_skill(sim, actor, "guicai", JI)
			var faction: String = sim._effective_faction(actor)
			if JI_FACTIONS.has(faction):
				Turn.add_skill(sim, actor, JI_FACTIONS[faction], JI)
		return true
	if (sim._has_skill(actor, TIAN) and TIAN not in used and condition(sim, actor, TIAN,
			Ledger.seats(sim, actor).all(func(seat: int) -> bool: return sim._players[seat].get("b39_has_been_hurt", false)))):
		Ledger.skill(sim, actor, TIAN)
		max_hp(sim, actor, 2, TIAN)
		sim._heal(actor, actor, TIAN)
		_frame(sim, actor, TIAN, "tianyi_peer")
		return true
	return false


static func _missing(sim, actor: int) -> Array[String]:
	var result: Array[String] = []
	for key: String in JI_FACTIONS.values():
		if not sim._has_skill(actor, key, true):
			result.append(key)
	return result


static func _ji_cost(sim, actor: int) -> int:
	return maxi(2, int(sim._players[actor].get("b39_ji_purchases", 0)) + 2)


static func play_begin(sim, actor: int) -> bool:
	if not sim._has_skill(actor, JI) or int(sim._hero_turn.used.get(JI, -1)) == _phase(sim):
		return false
	sim._hero_turn.used[JI] = _phase(sim)
	if int(sim._players[actor].get("b39_ren", 0)) <= 0:
		return false
	_frame(sim, actor, JI, "jilve_choose")
	return true


static func on_death(sim, actor: int, dead: int, reason: String) -> bool:
	if (actor < 0 or actor == dead or not sim._present(actor) or not sim._has_skill(actor, LIAN)
			or reason == "possession" or sim._players[dead].get("b39_lian_seen", false)):
		return false
	var extra: bool = not sim._hero_turn.get("b39_lian_used", []).has(actor)
	var can_gain: bool = sim._has_skill(actor, JI) and not _missing(sim, actor).is_empty()
	if not extra and not can_gain:
		return false
	sim._players[dead].b39_lian_seen = true
	_frame(sim, actor, LIAN, "lianpo_choose", {"target": dead, "extra": extra, "gain": can_gain, "reason": reason})
	return true


static func _lian_resume(sim, f: Dictionary) -> void:
	sim._frames.pop_back()
	sim._after_death_skills(int(f.source), int(f.target), String(f.reason))


static func take_extra(sim, origin: int) -> Dictionary:
	var chosen := int(sim._hero_turn.get("v4_extra_to", -1))
	if chosen >= 0 and sim._present(chosen):
		return {}
	var queue: Array = sim._v5_state.get("b39_lian_queue", [])
	while not queue.is_empty():
		var seat := int(queue.pop_front())
		if not sim._present(seat):
			continue
		if sim._hero_extra_origin < 0:
			sim._hero_extra_origin = origin
		sim._emit("extra_turn_selected", {"actor": seat, "skill": LIAN})
		return {"next": seat, "extra": true}
	return {}


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _grantor(sim, actor: int) -> int:
	var from := int(sim._players[actor].get("b39_zuo_from", -1))
	return from if from >= 0 and sim._present(from) and int(sim._players[from].max_hp) > 1 else -1


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	if (sim._has_skill(actor, HUI) and int(p.max_hp) < 10
			and int(sim._hero_turn.used.get(HUI, -1)) != _phase(sim)
			and not (sim._deck.is_empty() and sim._discard.is_empty())):
		opts.append(sim._opt(PLAY, -1, -1, HUI, HUI))
	if sim._has_skill(actor, ENDOW) and not p.get("b39_endow_used", false):
		for seat: int in Ledger.seats(sim, actor):
			opts.append(sim._opt(PLAY, -1, seat, ENDOW, ENDOW))
	if (sim._has_skill(actor, ZUO) and _grantor(sim, actor) >= 0 and int(sim._hero_turn.used.get(ZUO, -1)) != _phase(sim)
			and not Deck._trick_names(sim, {"effect": ZUO}, actor).is_empty()):
		opts.append(sim._opt(PLAY, -1, -1, ZUO, ZUO))


static func _judge(sim, f: Dictionary, actor: int) -> void:
	f.step = "huishi_judge"
	Judge.begin_judge(sim, actor, HUI)


static func _huishi_reward(sim, f: Dictionary) -> void:
	f.step = "huishi_reward" if sim._native_107_skill_cast_rules() else "huishi_gift"


static func project_huishi_reward(d: Dictionary) -> void:
	if d.get("effect") != HUI:
		return
	if d.get("stage") == "huishi_reward":
		d.pc_labeled_options = true
		d.hint = "你可将这些牌交给任意一名角色"
	elif d.get("stage") == "huishi_gift":
		d.pc_portrait_action = "huishi_target"
		d.pc_portrait_self = true
		d.hint = "你可将这些牌交给任意一名角色"


static func judged(sim, f: Dictionary, actor: int, id: int, taken: bool) -> void:
	var good := false
	if id >= 0:
		var face: Dictionary = Wu.face(sim, actor, id, true)
		good = face.suit not in f.suits and int(sim._players[actor].max_hp) < 10
		f.suits.append(face.suit)
		if not taken:
			f.hero_private.append(id)
		sim._emit("judge", {"actor": actor, "shown": face, "effect": HUI, "effective": good})
		if good:
			max_hp(sim, actor, 1, HUI)
	if good and not (sim._deck.is_empty() and sim._discard.is_empty()):
		f.step = "huishi_again"
	else:
		_huishi_reward(sim, f)


static func _huishi_finish(sim, f: Dictionary, receiver: int) -> void:
	var actor := int(f.source)
	var ids: Array = f.hero_private
	sim._frames.pop_back()
	if receiver < 0:
		for id: int in ids:
			sim._to_discard(id, "", true)
		return
	sim._gain_hand_many(receiver, ids, HUI)
	CV.after_gain(sim, receiver, ids.size())
	sim._emit("skill_given", {"actor": actor, "target": receiver, "skill": HUI, "amount": ids.size()})
	var amount: int = sim._players[receiver].hand.size()
	if Ledger.seats(sim, actor).all(func(seat: int) -> bool: return sim._players[seat].hand.size() <= amount):
		max_hp(sim, actor, -1, HUI)


static func _endow_finish(sim, f: Dictionary, skill: String) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	sim._frames.pop_back()
	sim._players[actor].b39_endow_used = true
	Ledger.skill(sim, actor, ENDOW)
	if skill.is_empty():
		sim._draw(target, 4)
	else:
		var p: Dictionary = sim._players[target]
		var forced: Array = p.get("b39_awake_force", [])
		forced.append(skill)
		p.b39_awake_force = forced
		sim._emit("skill_mark", {"actor": actor, "target": target, "skill": ENDOW, "mark": skill, "amount": 1})
	max_hp(sim, actor, -2, ENDOW)


static func use(sim, actor: int, peer: int, key: String) -> void:
	match key:
		HUI:
			sim._hero_turn.used[HUI] = _phase(sim)
			Ledger.skill(sim, actor, HUI)
			_frame(sim, actor, HUI, "huishi_judge", {"hero_private": [], "suits": []})
			_judge(sim, sim._frames.back(), actor)
		ENDOW:
			_frame(sim, actor, ENDOW, "endow_awake", {"target": peer})
		ZUO:
			_frame(sim, actor, ZUO, "zuoxing_name")


static func _gain_choices(sim, f: Dictionary, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for key: String in _missing(sim, actor):
		var o: Dictionary = sim._opt("jilve_gain", -1, actor, key, String(f.effect))
		o.label = "获得" + JI_LABELS[key]
		opts.append(o)
	return opts


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"jilve_choose":
			var n := int(sim._players[owner].get("b39_ren", 0))
			for amount in range(1, mini(2, n) + 1):
				var o: Dictionary = sim._opt("jilve_draw", -1, owner, str(amount), JI)
				o.amount = amount
				o.label = "移去%d忍，摸%d张" % [amount, amount]
				opts.append(o)
			if n >= _ji_cost(sim, owner):
				opts.append_array(_gain_choices(sim, f, owner))
		"lianpo_choose":
			if f.extra:
				var o: Dictionary = Ledger.op(sim, f, "lianpo_turn")
				o.label = "此回合结束后获得额外回合"
				opts.append(o)
			if f.gain:
				opts.append_array(_gain_choices(sim, f, owner))
		"tianyi_peer":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, owner))
			optional = false
		"huishi_again":
			var o: Dictionary = Ledger.op(sim, f, "huishi_more")
			o.label = "继续判定"
			opts.append(o)
		"huishi_reward":
			if f.hero_private.is_empty():
				_huishi_finish(sim, f, -1)
				return
			# HuiShi01:54–63,113–134. Keep is an explicit receipt; entering
			# recipient selection must not give cards or settle max HP.
			var give := Ledger.op(sim, f, "huishi_choose_gift")
			var keep := Ledger.op(sim, f, "huishi_keep", -1, owner)
			give.label = "交出手牌"
			keep.label = "留给自己"
			opts.append_array([give, keep])
			optional = false
		"huishi_gift":
			if f.hero_private.is_empty():
				_huishi_finish(sim, f, -1)
				return
			if sim._native_107_skill_cast_rules():
				for seat: int in Ledger.seats(sim, owner):
					opts.append(Ledger.op(sim, f, "huishi_target", -1, seat))
			else:
				opts = Ledger._peers(sim, f, Ledger.seats(sim, owner))
		"endow_awake":
			var keys := _unawakened(sim, target)
			if keys.is_empty() or int(sim._players[owner].max_hp) < Ledger.seats(sim, owner).size():
				_endow_finish(sim, f, "")
				return
			for key: String in keys:
				var o: Dictionary = sim._opt("endow_force", -1, target, key, ENDOW)
				o.label = "令「%s」视为满足觉醒条件" % AWAKE[key]
				opts.append(o)
		"zuoxing_name":
			opts = Deck._trick_names(sim, f, owner)
		"zuoxing_target":
			opts = Deck._trick_options(sim, f, owner, String(f.trick))
	Ledger.ask(sim, f, owner, opts, optional, ASK)
	if not sim._choice.is_empty() and f.step in ["huishi_gift", "huishi_reward"]:
		sim._choice.materials = f.hero_private.map(func(id: int) -> Dictionary: return sim._public_card(id))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var action := String(op.action)
	var target := int(f.target)
	if action == "pass":
		if f.step == "lianpo_choose":
			_lian_resume(sim, f)
		elif f.step == "huishi_again":
			_huishi_reward(sim, f)
		elif f.step == "huishi_gift":
			if sim._native_107_skill_cast_rules():
				_huishi_reward(sim, f) # HuiShi01:139–146 returns to the prior choice.
			else:
				_huishi_finish(sim, f, -1)
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"jilve_choose":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, JI)
			if action == "jilve_draw":
				_ren(sim, actor, -int(op.amount))
				sim._draw(actor, int(op.amount))
			else:
				_ren(sim, actor, -_ji_cost(sim, actor))
				var p: Dictionary = sim._players[actor]
				p.b39_ji_purchases = int(p.get("b39_ji_purchases", 0)) + 1
				Turn.add_skill(sim, actor, String(op.effective), JI)
		"lianpo_choose":
			Ledger.skill(sim, actor, LIAN)
			if action == "lianpo_turn":
				var used: Array = sim._hero_turn.get("b39_lian_used", [])
				var queue: Array = sim._v5_state.get("b39_lian_queue", [])
				used.append(actor)
				queue.append(actor)
				sim._hero_turn.b39_lian_used = used
				sim._v5_state.b39_lian_queue = queue
				sim._emit("extra_turn", {"actor": actor, "target": actor, "skill": LIAN})
			else:
				Turn.add_skill(sim, actor, String(op.effective), LIAN)
			_lian_resume(sim, f)
		"tianyi_peer":
			sim._frames.pop_back()
			var peer := int(op.target)
			sim._players[peer].b39_zuo_from = actor
			Turn.add_skill(sim, peer, ZUO, TIAN)
		"huishi_again":
			_judge(sim, f, actor)
		"huishi_reward":
			if action == "huishi_keep":
				_huishi_finish(sim, f, actor)
			else:
				f.step = "huishi_gift"
		"huishi_gift":
			_huishi_finish(sim, f, int(op.target))
		"endow_awake":
			_endow_finish(sim, f, String(op.effective))
		"zuoxing_name":
			f.trick = String(op.effective)
			f.step = "zuoxing_target"
		"zuoxing_target":
			sim._frames.pop_back()
			var grantor := _grantor(sim, actor)
			if grantor >= 0:
				sim._hero_turn.used[ZUO] = _phase(sim)
				Ledger.skill(sim, actor, ZUO)
				max_hp(sim, grantor, -1, ZUO, actor)
				sim._native_virtual_trick(actor, String(f.trick), op.targets, [], ZUO, int(op.collateral_victim), 0, actor)
