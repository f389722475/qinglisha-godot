extends RefCounted
## Native 4.6.1.0: ShiHanZhan, ShiZhanLie, ShiZhenFeng, GanJue and WangLie.
## All generated attacks enter the normal use / target / damage stack.

const C := preload("res://content/identity_catalog.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Pindian := preload("res://rules/pc_native_pindian.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "pc_native_shi_attack"
const ASK := "pc_native_shi_attack_choice"
const PLAY := "pc_native_shi_attack_play"
const MEASURES := ["current_hp", "lost_hp", "living"]
const ZHEN := "shi_zhenfeng"
const HAN := "shi_hanzhan"
const LIE := "shi_zhanlie"
const ZHANLIE_LIMIT := 6 # gs_specialSpell_spellConfigData:zhanlie1351(type=1)[2]
const ZHANLIE_DRAW := 2 # zhanlie1351(type=1)[3]
const ZHANLIE_CONFIRM := "zhanlie_effects"
const REWRITE := "rewrite_zhenfeng"
# skin.lua:81701/81702: raw spell data 1/2/3 maps to artwork #3/#2/#4.
const PORTRAITS := {"": 1, "current_hp": 3, "lost_hp": 2, "living": 4}
const ENHANCEMENTS := ["extra_target", "extra_damage", "response_discard", "draw_after"]


static func _start(sim, actor: int, key: String, stage: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _opt(sim, f: Dictionary, action: String, id := -1, seat := -1) -> Dictionary:
	return sim._opt(action, id, seat, f.effect, f.effect)


static func _ask(sim, f: Dictionary, actor: int, ops: Array[Dictionary]) -> void:
	sim._open(ASK, actor, ops, f)
	sim._choice.stage = f.step
	if f.step == "zhen_start" and sim._native_shi_taishici_forms():
		sim._choice.zhenfeng_form = true
	if f.effect == LIE and sim._native_shi_zhanlie_forms():
		sim._choice.zhanlie_form = {"max_count": int(f.get("slots", 0))}


static func project_portrait(p: Dictionary, view: Dictionary) -> void:
	if p.get("b4_zhenfeng_done", false):
		var han := String(p.get("b4_han_type", ""))
		view.zhenfeng = {"hanzhan": han, "zhanlie": String(p.get("b4_lie_type", "")), "form": PORTRAITS[han]}


static func _phase_owns(sim, actor: int) -> bool:
	return actor == sim._active and sim._phase in ["play", "play_end"]


static func marked(sim, actor: int, id: int) -> bool:
	return id >= 0 and _phase_owns(sim, actor) and sim._hero_turn.get("b4_wanglie_card", -1) == id


static func blocks_target(sim, actor: int, target: int) -> bool:
	return actor != target and _phase_owns(sim, actor) and sim._hero_turn.get("b4_wanglie_lock", false)


static func play_opening(sim, actor: int) -> bool:
	if sim._hero_turn.asked.has("shi_wanglie") or not sim._has_skill(actor, "shi_wanglie"):
		return false
	sim._hero_turn.asked.shi_wanglie = true
	if sim._players[actor].hand.is_empty():
		return false
	_start(sim, actor, "shi_wanglie", "mark")
	return true


static func _value(sim, subject: int, mode: String, default: int) -> int:
	var p: Dictionary = sim._players[subject]
	match mode:
		"current_hp": return maxi(0, int(p.hp))
		"lost_hp": return maxi(0, int(p.max_hp) - int(p.hp))
		"living": return Ledger.seats(sim, subject).size()
		_: return default


static func begin_turn(sim) -> void:
	for owner: int in Ledger.seats(sim, sim._active):
		if not sim._has_skill(owner, "shi_zhanlie"):
			continue
		var p: Dictionary = sim._players[owner]
		p.b4_lie_budget = _value(sim, owner, String(p.get("b4_lie_type", "")),
			sim._attack_reach(owner, sim._equipment(owner, "weapon")))


static func on_discard(sim, id: int) -> void:
	# Physical Sha, not the declared face: a Shan played as Sha is not a
	# Sha entering discard; a fire/thunder print is still a Sha.
	if sim._cards[id].type != "sha":
		return
	for owner: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[owner]
		var left := int(p.get("b4_lie_budget", 0))
		if left > 0 and sim._has_skill(owner, "shi_zhanlie"):
			p.b4_lie_budget = left - 1
			var prior := int(p.get("b4_lie", 0))
			p.b4_lie = mini(ZHANLIE_LIMIT, prior + 1)
			if p.b4_lie > prior and sim._native_shi_zhanlie_forms():
				sim._form_cue(owner, 1351, 1) # ShiZhanLie:getPlaySkillSoundIndex: 2 → 1 on accumulation.


static func _sha_peers(sim, actor: int) -> Array[int]:
	if Pindian.sha_blocked(sim, actor) or Wu.no_sha(sim, actor) or sim._native_no_more_uses(actor):
		return []
	var weapon: String = sim._equipment(actor, "weapon")
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool:
		return sim._native_target_allowed(actor, seat, "sha") and sim._sha_in_range(actor, seat, weapon))


static func at_play_end(sim, actor: int) -> bool:
	if not sim._has_skill(actor, "shi_zhanlie") or sim._hero_turn.asked.has("shi_zhanlie"):
		return false
	sim._hero_turn.asked.shi_zhanlie = true
	var lie := int(sim._players[actor].get("b4_lie", 0))
	var peers := _sha_peers(sim, actor)
	if lie <= 0 or peers.is_empty():
		return false
	_start(sim, actor, "shi_zhanlie", "zhan_first", {"peers": peers, "mods": [], "slots": floori(lie / 3.0)})
	return true


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, HAN) and not Turn.play_once_used(sim, HAN, true) and not sim._hero_turn.get("b4_wanglie_lock", false):
		for seat: int in Ledger.seats(sim, actor, false):
			opts.append(sim._opt(PLAY, -1, seat, HAN, HAN))
	if sim._has_skill(actor, "shi_zhenfeng") and not p.get("b4_zhenfeng_done", false) and (
			sim._can_recover(actor) or sim._has_skill(actor, "shi_hanzhan") or sim._has_skill(actor, "shi_zhanlie")):
		opts.append(sim._opt(PLAY, -1, -1, "shi_zhenfeng", "shi_zhenfeng"))


static func on_play(sim, actor: int, op: Dictionary) -> void:
	if op.skill == "shi_zhenfeng":
		_start(sim, actor, "shi_zhenfeng", "zhen_start")
		return
	var target := int(op.target)
	var p: Dictionary = sim._players[actor]
	Turn.mark_play_once(sim, HAN, true)
	if sim._native_shi_zhanlie_forms():
		sim._emit("skill", {"actor": actor, "skill": HAN, "native_sound_time": 0})
	else:
		Ledger.skill(sim, actor, HAN)
	for seat: int in [actor, target]:
		var hand: int = sim._players[seat].hand.size()
		var desired := _value(sim, seat, String(p.get("b4_han_type", "")), int(sim._players[seat].max_hp))
		sim._draw(seat, clampi(desired - hand, 0, 3))
	if not sim._native_no_more_uses(actor) and sim._native_target_allowed(actor, target, "juedou") and not sim._native_blocked_target(target, "juedou"):
		sim._new_frame("card", {"source": actor, "target": target, "effect": "juedou", "material": -1})
		sim._emit("use", {"actor": actor, "target": target, "card": "juedou", "virtual": true,
			"skill_form": "shi_hanzhan", "materials": []})


static func _choice(sim, f: Dictionary, action: String, value: String) -> Dictionary:
	var op: Dictionary = _opt(sim, f, action)
	op.choice = value
	op.id += ":" + value
	return op


static func _rewrite_options(sim, f: Dictionary, owner: int, opts: Array[Dictionary]) -> void:
	var has_han: bool = sim._has_skill(owner, HAN)
	var has_lie: bool = sim._has_skill(owner, LIE)
	if not (has_han or has_lie): return
	# UIZhenFengDlg has no selMinCnt for 1352. An untouched column sends
	# zero for that field, preserving it. A single pair is validated/committed.
	var han_choices := [""] + (MEASURES if has_han else [])
	var lie_choices := [""] + (MEASURES if has_lie else [])
	for han: String in han_choices:
		for lie: String in lie_choices:
			var op := _opt(sim, f, REWRITE)
			op.han = han
			op.lie = lie
			op.id += ":%d:%d" % [MEASURES.find(han) + 1, MEASURES.find(lie) + 1]
			opts.append(op)


static func _zhan_selection(sim, f: Dictionary, effects: Array[int]) -> Dictionary:
	var op := _opt(sim, f, ZHANLIE_CONFIRM)
	op.effects = effects
	for i in effects: op.id += ":%d" % i
	return op


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"mark":
			for id: int in sim._players[owner].hand:
				opts.append(_opt(sim, f, "select", id))
			opts.append(sim._opt("pass"))
		"zhen_start":
			if sim._can_recover(owner):
				opts.append(_opt(sim, f, "recover", -1, owner))
			if sim._native_shi_taishici_forms():
				_rewrite_options(sim, f, owner, opts)
			elif sim._has_skill(owner, HAN) or sim._has_skill(owner, LIE):
				opts.append(_opt(sim, f, "choose_measure"))
			opts.append(sim._opt("pass"))
		"han_measure", "lie_measure":
			for value: String in MEASURES:
				opts.append(_choice(sim, f, "set_measure", value))
			opts.append(sim._opt("pass"))
		"zhan_first", "zhan_second":
			for seat: int in f.peers:
				if f.step == "zhan_first" or seat != int(f.target):
					opts.append(_opt(sim, f, "choose_peer", -1, seat))
			opts.append(sim._opt("pass"))
		"zhan_enhance":
			if sim._native_shi_zhanlie_forms():
				# UIZhanLieDlg sends its ordered 1-based list in one reply.
				# It renders the enabled-list only. In local rules, don't offer
				# another target if nobody else can take this Sha.
				var enabled := range(1 if f.peers.size() > 1 else 2, ENHANCEMENTS.size() + 1)
				for first: int in enabled:
					opts.append(_zhan_selection(sim, f, [first]))
					if int(f.slots) >= 2:
						for second: int in enabled:
							if first != second: opts.append(_zhan_selection(sim, f, [first, second]))
				opts.append(sim._opt("pass"))
			else:
				if f.mods.size() < int(f.slots):
					for key: String in ENHANCEMENTS:
						if not f.mods.has(key) and (key != "extra_target" or f.peers.size() > 1):
							opts.append(_choice(sim, f, "enhance", key))
				opts.append(_opt(sim, f, "commit"))
		"zhan_pay":
			var defender := int(f.target)
			for id: int in Ledger.he(sim, defender):
				opts.append(_opt(sim, f, "discard", id, defender))
			opts.append(sim._opt("pass"))
			_ask(sim, f, defender, opts)
			return
	_ask(sim, f, owner, opts)


static func _finish_zhen(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var p: Dictionary = sim._players[owner]
	if f.has("han"):
		p.b4_han_type = f.han
	if f.has("lie"):
		p.b4_lie_type = f.lie
	p.b4_zhenfeng_done = true
	sim._frames.pop_back()
	_announce_zhen(sim, owner, 2)
	sim._emit("skill_reconfigured", {"actor": owner, "skill": f.effect, "hanzhan": f.get("han", ""), "zhanlie": f.get("lie", "")})


static func _announce_zhen(sim, actor: int, index: int) -> void:
	if not sim._native_shi_taishici_forms():
		Ledger.skill(sim, actor, ZHEN)
		return
	var han := String(sim._players[actor].get("b4_han_type", ""))
	sim._emit("skill", {"actor": actor, "skill": ZHEN, "native_sound_time": index,
		"native_clip": "817_zhenfeng", "action_id": MEASURES.find(han) + 1})


static func _cast_zhan(sim, f: Dictionary, additional := -1) -> void:
	var owner := int(f.source)
	if not sim._native_shi_zhanlie_forms():
		sim._players[owner].b4_lie = 0
	sim._frames.pop_back()
	var targets := [int(f.target)]
	if additional >= 0:
		targets.append(additional)
	Gear.begin_sha(sim, owner, targets[0], [], "shi_zhanlie", true, targets, false,
		int(f.mods.has("extra_damage")), "", -1, {"b4_zhan_cost": f.mods.has("response_discard"),
			"b4_zhan_draw": f.mods.has("draw_after")})


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if f.step == "zhan_pay":
		sim._frames.pop_back()
		var parent: Dictionary = sim._frames.back()
		parent.b4_zhan_pay = int(parent.index)
		if op.action == "pass":
			sim._fail_card_target(parent)
		else:
			sim._discard_held(actor, int(op.card), "shi_zhanlie")
		return
	if op.action == "pass":
		# Cancelling the initial choice does not spend the limited mark.
		if f.step in ["zhan_enhance", "zhan_second"] and sim._native_shi_zhanlie_forms():
			# The virtual Sha was already committed; these are optional effects.
			_cast_zhan(sim, f)
		elif f.step == "zhan_second":
			f.mods.erase("extra_target")
			f.step = "zhan_enhance"
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"mark":
			sim._hero_turn.b4_wanglie_card = int(op.card)
			sim._frames.pop_back()
			Ledger.skill(sim, actor, f.effect)
		"zhen_start":
			if op.action == "recover":
				sim._players[actor].b4_zhenfeng_done = true
				sim._frames.pop_back()
				_announce_zhen(sim, actor, 1)
				sim._heal(actor, actor, f.effect, 2)
			elif op.action == REWRITE:
				if not op.han.is_empty(): f.han = op.han
				if not op.lie.is_empty(): f.lie = op.lie
				_finish_zhen(sim, f)
			else:
				f.step = "han_measure" if sim._has_skill(actor, "shi_hanzhan") else "lie_measure"
		"han_measure":
			f.han = String(op.choice)
			if sim._has_skill(actor, "shi_zhanlie"):
				f.step = "lie_measure"
			else:
				_finish_zhen(sim, f)
		"lie_measure":
			f.lie = String(op.choice)
			_finish_zhen(sim, f)
		"zhan_first":
			f.target = int(op.target)
			if sim._native_shi_zhanlie_forms():
				sim._players[actor].b4_lie = 0
				if int(f.slots) == 0:
					_cast_zhan(sim, f)
					return
			f.step = "zhan_enhance"
		"zhan_enhance":
			if op.action == ZHANLIE_CONFIRM:
				f.mods = op.effects.map(func(i: int) -> String: return ENHANCEMENTS[i - 1])
				if f.mods.has("extra_target") and f.peers.size() > 1:
					f.step = "zhan_second"
				else:
					_cast_zhan(sim, f)
			elif op.action == "enhance":
				f.mods.append(String(op.choice))
			elif f.mods.has("extra_target"):
				f.step = "zhan_second"
			else:
				_cast_zhan(sim, f)
		"zhan_second":
			_cast_zhan(sim, f, int(op.target))


static func before_card(sim, f: Dictionary) -> void:
	if f.get("delay_resolution", false) or f.get("b4_mark_tested", false):
		return
	if marked(sim, int(f.source), int(f.material)) and f.get("materials", [f.material]).size() == 1:
		f.b4_wanglie = true
		f.v4_no_response = true
	f.b4_mark_tested = true


static func ganjue_after_targets(sim, f: Dictionary) -> void:
	if not f.has("b4_ganjue_suit") or f.get("b4_ganjue_done", false):
		return
	f.b4_ganjue_done = true
	f.b4_ganjue_no_dodge = []
	for seat: int in f.sha_targets:
		var has_suit: bool = sim._players[seat].hand.any(func(id: int) -> bool:
			return Wu.suit(sim, seat, id) == f.b4_ganjue_suit)
		if not has_suit:
			f.b4_ganjue_no_dodge.append(seat)


static func after_card(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if f.get("b4_wanglie", false) and _phase_owns(sim, owner):
		sim._hero_turn.b4_wanglie_lock = true
	if f.get("b4_zhan_draw", false) and sim._present(owner):
		sim._draw(owner, ZHANLIE_DRAW)


static func pay_to_dodge(sim, f: Dictionary) -> bool:
	if not f.get("b4_zhan_cost", false) or int(f.get("b4_zhan_pay", -1)) == int(f.index):
		return false
	var target := int(f.target)
	if Ledger.he(sim, target).is_empty():
		sim._fail_card_target(f)
		return true
	_start(sim, int(f.source), "shi_zhanlie", "zhan_pay", {"target": target})
	return true
