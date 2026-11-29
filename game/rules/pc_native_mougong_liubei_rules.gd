extends RefCounted
## PC 4.6.1.0: 谋刘备 (1678/1679/1120). Do not reuse the older limited 章武.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_mougong_liubei"
const ASK := "pc_native_mougong_liubei_choice"
const GIVE := "pc_native_mougong_rende_gift"
const FORM := "pc_native_mougong_rende_form"
const DE := "mou_rende"
const ZHANG := "mou_zhangwu"
const JI := "mou_jijiang"
const NATURES := ["", "fire", "thunder"]


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _start(sim, actor: int, skill: String, stage: String, fields: Dictionary = {}) -> void:
	var f := {"source": actor, "target": -1, "effect": skill, "step": stage}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _ready(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	return (sim._present(actor) and sim._has_skill(actor, DE) and int(p.get("charge", 0)) >= 2
		and int(p.get("b18_rd_spent", -1)) != sim._turn)


static func spend(sim, actor: int) -> void:
	sim._players[actor].b18_rd_spent = sim._turn
	sim._native_mou_charge(actor, -2, DE)


static func bound(sim, actor: int, id: int) -> bool:
	var player: Dictionary = sim._players[actor]
	var colors: Array = player.get("b18_zhang_colors", [])
	if colors.is_empty() or not player.hand.has(id):
		return false
	return colors.has("red" if C.is_red(Wu.suit(sim, actor, id)) else "black")


# PC 4.6.1.0 (effective SwitchCfg 11=1): converted name on an owned physical
# hand card is a use/play preview, not a new face or a persistent mark.
static func hand_convert_nature(sim, actor: int, id: int) -> String:
	if id < 0 or actor < 0 or actor >= sim._players.size() or not sim._has_skill(actor, ZHANG):
		return ""
	if not bound(sim, actor, id) or not Ledger.hand_use_window(sim, actor):
		return ""
	return "fire" if C.is_red(Wu.suit(sim, actor, id)) else "thunder"

static func bonus(sim, actor: int) -> int:
	return int(sim._players[actor].get("b18_zhang_bonus", 0))


static func play_open(sim, actor: int) -> void:
	if not sim._has_skill(actor, DE) or not sim._players[actor].has("charge_cap"):
		return
	if int(sim._hero_turn.get("b18_rende_open", -1)) != _phase(sim):
		sim._hero_turn.b18_rende_open = _phase(sim)
		Ledger.skill(sim, actor, DE)
		sim._native_mou_charge(actor, 2, DE)


static func _gift_peers(sim, actor: int) -> Array[int]:
	var peers: Array = sim._hero_turn.get("b18_gift_peers", []) if int(sim._hero_turn.get("b18_gift_phase", -1)) == _phase(sim) else []
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return not peers.has(peer))


static func _slash_option(sim, action: String, target: int, nature: String) -> Dictionary:
	var op: Dictionary = sim._opt(action, -1, target, "sha", DE)
	if not nature.is_empty():
		op.id += ":" + nature
		op.nature = nature
	return op


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, DE) and not Ledger.he(sim, actor).is_empty() and not _gift_peers(sim, actor).is_empty():
		opts.append(sim._opt(GIVE, -1, -1, DE, DE))
	if not _ready(sim, actor) or sim._native_no_more_uses(actor):
		return
	if not sim._native_sha_forbidden(actor):
		var weapon: String = sim._equipment(actor, "weapon")
		for peer: int in Ledger.seats(sim, actor, false):
			if sim._native_free_sha(actor, peer, weapon) and sim._sha_in_range(actor, peer, weapon):
				for nature: String in NATURES:
					opts.append(_slash_option(sim, FORM, peer, nature))
	if sim._native_peach_usable(actor) and sim._can_recover(actor) and sim._native_target_allowed(actor, actor, "tao"):
		opts.append(sim._opt(FORM, -1, actor, "tao", DE))
	if (not sim._wine_used or sim._native_shi_free_count(actor)) and sim._native_target_allowed(actor, actor, "jiu"):
		opts.append(sim._opt(FORM, -1, actor, "jiu", DE))


static func append_reply(sim, actor: int, effect: String, opts: Array[Dictionary]) -> void:
	if not _ready(sim, actor):
		return
	if effect == "sha" and not sim._native_sha_forbidden(actor):
		for nature: String in NATURES:
			opts.append(_slash_option(sim, "respond", -1, nature))
	elif effect in ["shan", "tao", "jiu"]:
		opts.append(sim._opt("respond", -1, -1, effect, DE))


static func respond(sim, actor: int, target: int, effect: String, nature := "") -> void:
	spend(sim, actor)
	Ledger.skill(sim, actor, DE)
	var ev := {"actor": actor, "target": target, "card": effect, "virtual": true, "materials": [], "skill_form": DE}
	var actual: String = sim._native_sha_nature(actor, nature) if effect == "sha" else nature
	if not actual.is_empty():
		ev.nature = actual
	sim._emit("respond", ev)


static func use_basic(sim, actor: int, target: int, effect: String, rescue := false) -> void:
	spend(sim, actor)
	Ledger.skill(sim, actor, DE)
	sim._new_frame("card", {"source": actor, "target": target, "effect": effect, "material": -1, "wine_rescue": rescue})
	sim._emit("use", {"actor": actor, "target": target, "card": effect, "virtual": true,
		"materials": [], "skill_form": DE, "wine_rescue": rescue})


static func begin_give(sim, actor: int) -> void:
	_start(sim, actor, DE, "rd_cards", {"chosen": []})


static func _jg_targets(sim, helper: int) -> Array[int]:
	var weapon: String = sim._equipment(helper, "weapon")
	return Ledger.seats(sim, helper, false).filter(func(peer: int) -> bool:
		return sim._sha_in_range(helper, peer, weapon, false, true) and sim._native_target_allowed(helper, peer, "sha"))


static func _jg_peers(sim, actor: int) -> Array[int]:
	var hp := int(sim._players[actor].hp)
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return (sim._effective_faction(peer) == "蜀" and int(sim._players[peer].hp) >= hp
			and not _jg_targets(sim, peer).is_empty()))


static func at_play_end(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._native_lord_eligible(actor, JI):
		return false
	var phase := _phase(sim)
	if phase == int(sim._hero_turn.get("b18_jg_asked", -1)):
		return false
	sim._hero_turn.b18_jg_asked = phase
	if _jg_peers(sim, actor).is_empty():
		return false
	_start(sim, actor, JI, "jg_helper")
	return true


static func skip_due(sim, actor: int) -> bool:
	if not sim._players[actor].get("b18_jg_skip", false):
		return false
	sim._players[actor].erase("b18_jg_skip")
	sim._emit("phase_skipped", {"actor": actor, "phase": "play", "skill": JI})
	return true


static func on_death(sim, killer: int, victim: int) -> void:
	var pending: Array = sim._v5_state.get("b18_zhang_choose", [])
	for actor: int in Ledger.seats(sim, sim._active):
		if not sim._has_skill(actor, ZHANG):
			continue
		var p: Dictionary = sim._players[actor]
		var peers: Array = p.get("b18_ren_lifetime", [])
		if killer == actor or peers.has(killer):
			Ledger.skill(sim, actor, ZHANG)
			sim._draw(actor, 3)
		if not peers.has(victim):
			continue
		Ledger.skill(sim, actor, ZHANG)
		if p.has("charge_cap"):
			p.charge_cap = ceili(float(p.charge_cap) / 2.0)
			sim._native_mou_charge(actor, 0, ZHANG)
		p.b18_zhang_bonus = int(p.get("b18_zhang_bonus", 0)) + 1
		pending.append(actor)
	if not pending.is_empty():
		sim._v5_state.b18_zhang_choose = pending


static func flush(sim) -> bool:
	var pending: Array = sim._v5_state.get("b18_zhang_choose", [])
	while not pending.is_empty():
		var actor := int(pending.pop_front())
		if sim._present(actor):
			_start(sim, actor, ZHANG, "zw_color")
			return true
	sim._v5_state.erase("b18_zhang_choose")
	return false


static func project(p: Dictionary, state: Dictionary) -> void:
	if p.has("b18_zhang_bonus"):
		state.zhangwu_sha_bonus = int(p.b18_zhang_bonus)
		state.zhangwu_colors = p.get("b18_zhang_colors", []).duplicate()
	if p.get("b18_jg_skip", false):
		state.jijiang_skip_play = true


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	var actor := owner
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"rd_cards":
			for id: int in Ledger.he(sim, owner):
				if not f.chosen.has(id):
					opts.append(Ledger.op(sim, f, "select", id))
			if not f.chosen.is_empty():
				var op := Ledger.op(sim, f, "commit")
				op.label = "选定%d张牌" % f.chosen.size()
				opts.append(op)
		"rd_peer":
			opts = Ledger._peers(sim, f, _gift_peers(sim, owner))
		"jg_helper":
			opts = Ledger._peers(sim, f, _jg_peers(sim, owner))
		"jg_victim":
			opts = Ledger._peers(sim, f, _jg_targets(sim, int(f.helper)))
		"jg_answer":
			actor = int(f.helper)
			if not sim._present(actor):
				sim._frames.pop_back()
				return
			var peer := int(f.target)
			if (_jg_targets(sim, actor).has(peer) and not sim._native_sha_forbidden(actor)
					and not sim._native_no_more_uses(actor)):
				var attack := Ledger.op(sim, f, "jg_attack", -1, peer)
				attack.label = "视为使用一张普通【杀】"
				opts.append(attack)
			var skip := Ledger.op(sim, f, "jg_skip")
			skip.label = "跳过下一个出牌阶段"
			opts.append(skip)
			optional = false
		"zw_color":
			for color: String in ["black", "red"]:
				var op: Dictionary = sim._opt("choose_color", -1, -1, color, ZHANG)
				op.label = "黑色手牌当雷杀" if color == "black" else "红色手牌当火杀"
				opts.append(op)
			optional = false
		_:
			sim._frames.pop_back()
			return
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if f.step == "rd_cards" and not sim._choice.is_empty():
		sim._choice.selected_count = f.chosen.size()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"rd_cards":
			if op.action == "commit":
				f.step = "rd_peer"
			else:
				f.chosen.append(int(op.card))
		"rd_peer":
			sim._frames.pop_back()
			var peer := int(op.target)
			var peers := _gift_peers(sim, actor)
			if not peers.has(peer):
				return
			var recent: Array = sim._hero_turn.get("b18_gift_peers", []) if int(sim._hero_turn.get("b18_gift_phase", -1)) == _phase(sim) else []
			recent.append(peer)
			sim._hero_turn.b18_gift_peers = recent
			sim._hero_turn.b18_gift_phase = _phase(sim)
			var p: Dictionary = sim._players[actor]
			var lifetime: Array = p.get("b18_ren_lifetime", [])
			if not lifetime.has(peer):
				lifetime.append(peer)
			p.b18_ren_lifetime = lifetime
			Ledger.skill(sim, actor, DE)
			var lion := false
			for id: int in f.chosen:
				lion = sim._take(actor, id, not p.hand.has(id)) or lion
			sim._gain_hand_many(peer, f.chosen)
			sim._emit("skill_given", {"actor": actor, "target": peer, "skill": DE, "amount": f.chosen.size()})
			sim._native_mou_charge(actor, f.chosen.size(), DE)
			if lion:
				sim._heal(actor, actor, "baiyin")
			CV.after_gain(sim, peer, f.chosen.size())
		"jg_helper":
			f.helper = int(op.target)
			f.step = "jg_victim"
		"jg_victim":
			f.target = int(op.target)
			f.step = "jg_answer"
			Ledger.skill(sim, actor, JI)
		"jg_answer":
			sim._frames.pop_back()
			if op.action == "jg_attack":
				sim._native_mou_virtual_sha(actor, int(f.target), JI, false, "")
			else:
				sim._players[actor].b18_jg_skip = true
				sim._emit("skill_mark", {"actor": actor, "source": f.source, "skill": JI, "mark": "跳过出牌", "amount": 1})
		"zw_color":
			sim._frames.pop_back()
			var p: Dictionary = sim._players[actor]
			var colors: Array = p.get("b18_zhang_colors", [])
			if not colors.has(op.effective):
				colors.append(op.effective)
			p.b18_zhang_colors = colors
			sim._emit("skill_mark", {"actor": actor, "skill": ZHANG, "mark": "章武", "color": op.effective, "amount": colors.size()})
