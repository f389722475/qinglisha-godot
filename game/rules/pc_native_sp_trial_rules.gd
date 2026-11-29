extends RefCounted
## PC 4.6.1.0 JieYuan1607/FenXin1608 + ShouYe/LieZhi.
## The hidden selections are private decisions; role changes happen before
## the ordinary death event. Weapon materials are reclaimed at discard time.

const C := preload("res://content/identity_catalog.gd")
const Hero := preload("res://content/pc_hero_batch01.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_sp_trial"
const ASK := "pc_native_sp_trial_choice"
const JIE := "sp_jieyuan"
const FEN := "sp_fenxin"
const SHOU := "sp_shouye"
const LIE := "sp_liezhi"
const ATTACK := ["全力攻城", "分兵围城"]
const DEFEND := ["开城诱敌", "奇袭粮道"]
# Source: pinned SpellData.Attribute, mask 0x011004c0. See wip006_trial.py.
const NO_COPY := [
	32, 43, 54, 80, 95, 103, 107, 112, 118, 124, 126, 129, 131, 132, 149, 164,
	170, 176, 207, 217, 233, 251, 254, 257, 284, 285, 296, 299, 306, 319, 366, 391,
	394, 427, 434, 439, 459, 494, 506, 507, 607, 690, 702, 706, 708, 709, 732, 737,
	744, 752, 758, 809, 816, 825, 842, 858, 863, 868, 873, 888, 937, 940, 963, 971,
	989, 998, 1002, 1009, 1014, 1027, 1034, 1057, 1081, 1088, 1108, 1119, 1120, 1125, 1128, 1137,
	1142, 1148, 1154, 1155, 1201, 1224, 1227, 1229, 1243, 1245, 1250, 1251, 1252, 1253, 1254, 1255,
	1269, 1274, 1283, 1298, 1306, 1307, 1327, 1335, 1352, 1360, 1369, 1386, 1398, 1414, 1431, 1437,
	1441, 1461, 1467, 1474, 1500, 1501, 1508, 1512, 1571, 1577, 1588, 1589, 1600, 1626, 1646, 1668,
	1734, 2105, 2125, 4055, 10008, 10009, 10010, 10011, 10012, 10013, 10016, 10017, 10020, 10047, 11031, 11070,
	11102, 11107, 11118, 11138, 11141, 11177, 11211, 11267, 11268, 12014, 12015, 12025, 12027, 12029, 12046, 12051,
	12060, 12109, 12110, 12119, 12126, 12156, 16028, 16042, 16081, 16082, 16100, 16103, 16126, 16133, 20123, 20130,
	22004, 22090, 29004,
]


static func _start(sim, actor: int, skill: String, phase: String, fields := {}) -> void:
	var data := {"source": actor, "target": -1, "effect": skill, "step": phase}
	data.merge(fields, true)
	sim._new_frame(FRAME, data)


static func _name(sim, peer: int) -> String:
	return String(sim._hero_profile(sim._players[peer].hero).name)


static func _op(sim, f: Dictionary, action: String, label: String, card := -1, peer := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, card, peer)
	row.label = label
	row.direct_material = card >= 0
	return row


static func _ask(sim, f: Dictionary, chooser: int, rows: Array[Dictionary], hint: String, optional := false) -> void:
	Ledger.ask(sim, f, chooser, rows, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func _jie_level(sim, actor: int) -> int:
	return int(sim._players[actor].get("b80_jie_level", 1))


static func _matching_deck(sim, red: bool) -> Array:
	return sim._deck.filter(func(id: int) -> bool: return C.is_red(String(sim._cards[id].suit)) == red)


static func _cost(sim, actor: int, red: bool) -> Array[int]:
	return sim._native_sp_discard_cards(actor, Ledger.he(sim, actor)).filter(func(id: int) -> bool:
		return C.is_red(Wu.suit(sim, actor, id)) == red)


static func before_damage(sim, f: Dictionary) -> bool:
	if not f.has("b80_jie_points"):
		f.b80_jie_points = int(f.amount)
	var n := int(f.b80_jie_points)
	if n <= 0:
		return false
	for side: String in ["out", "in"]:
		var actor := int(f.source if side == "out" else f.target)
		var key := "b80_jie_" + side
		if actor < 0 or f.get(key, false) or not sim._present(actor) or not sim._has_skill(actor, JIE):
			continue
		f[key] = true
		var red := side == "in"
		var level := _jie_level(sim, actor)
		if (level == 2 and red) or (level == 3 and not red):
			continue
		if _cost(sim, actor, red).is_empty() and _matching_deck(sim, red).is_empty():
			continue
		_start(sim, actor, JIE, "jie_damage", {"target": int(f.target if not red else f.source), "red": red,
			"amount": n, "level": level})
		return true
	return false


static func _gain_color(sim, actor: int, red: bool, count: int) -> void:
	var pool := _matching_deck(sim, red)
	var cards: Array[int] = []
	while not pool.is_empty() and cards.size() < count:
		var id: int = pool.pop_at(sim._rng.pick(pool.size()))
		sim._deck.erase(id)
		cards.append(id)
	if not cards.is_empty():
		sim._gain_hand_many(actor, cards, JIE)
		sim._emit("deck_gain", {"actor": actor, "skill": JIE, "amount": cards.size()})


static func _sides(role: String) -> String:
	return "lord_side" if role in ["zhu", "zhong"] else role


static func _extra_skills(sim, victim: int) -> Array[String]:
	var hero: Dictionary = sim._hero_profile(sim._players[victim].hero)
	var skills: Array[String] = []
	for id: int in hero.get("spell_ids", []):
		var row := Hero.skill_row(id)
		if not row.is_empty() and id not in NO_COPY and String(row[0]) not in Hero.LORD:
			skills.append(String(row[0]))
	return skills


static func _can_swap(sim, actor: int, victim: int) -> bool:
	return (sim._variant.is_empty() and sim._duel_setup.is_empty() and actor != sim._lord and victim != sim._lord
		and not sim._players[actor].get("b80_role_public", false) and not sim._players[victim].get("b80_role_public", false))


static func before_death(sim, source: int, victim: int, reason: String) -> bool:
	if (source < 0 or source == victim or reason != "death" or not sim._present(source)
			or not sim._present(victim) or not sim._has_skill(source, FEN)):
		return false
	_start(sim, source, FEN, "fen_reveal", {"target": victim, "reason": reason})
	return true


static func revealed(sim, victim: int) -> void:
	var inheriting: Dictionary = sim._v5_state.get("b80_inherit", {})
	var plan: Dictionary = inheriting.get(victim, {})
	inheriting.erase(victim)
	if plan.is_empty():
		return
	var actor := int(plan.actor)
	var p: Dictionary = sim._players[actor]
	if not sim._present(actor) or _sides(String(p.role)) == _sides(String(sim._players[victim].role)):
		return
	var granted: Array = p.get("hero_gained", [])
	for key: String in _extra_skills(sim, victim):
		if not sim._has_skill(actor, key, true) and key not in granted:
			granted.append(key)
			sim._emit("skill_granted", {"actor": actor, "target": victim, "skill": key, "source_skill": FEN})
	p.hero_gained = granted


static func _finish_death(sim, f: Dictionary, mode: String) -> void:
	var actor := int(f.source)
	var victim := int(f.target)
	sim._frames.pop_back()
	if mode == "inherit":
		var plans: Dictionary = sim._v5_state.get("b80_inherit", {})
		plans[victim] = {"actor": actor}
		sim._v5_state.b80_inherit = plans
	elif mode == "swap":
		var tmp: String = sim._players[actor].role
		sim._players[actor].role = sim._players[victim].role
		sim._players[victim].role = tmp
		sim._emit("identities_swapped", {"actor": actor, "target": victim, "skill": FEN})
	sim._kill(actor, victim, String(f.reason), false)


static func declared(sim, f: Dictionary) -> bool:
	if f.get("b80_shou_seen", false) or f.get("delay_resolution", false):
		return false
	var targets: Array = sim._native_declared_targets(f)
	if targets.size() != 1:
		return false
	var user := int(f.source)
	var owner := int(targets[0])
	if (owner == user or owner < 0 or user < 0 or not sim._present(owner)
		or not sim._present(user) or not sim._has_skill(owner, SHOU)
		or int(sim._players[owner].get("b80_shou", -1)) == sim._turn):
		return false
	f.b80_shou_seen = true
	_start(sim, owner, SHOU, "shou_start", {"target": user})
	return true


static func redeem(sim, f: Dictionary, id: int) -> bool:
	var receiver := int(f.get("b80_shou_gain", -1))
	if receiver < 0 or id not in sim._ordering or not sim._present(receiver):
		return false
	sim._ordering.erase(id)
	sim._settle_shown_material(id, &"take", receiver)
	sim._gain_hand(receiver, id, SHOU)
	sim._emit("skill_taken", {"actor": receiver, "target": f.source, "skill": SHOU, "shown": sim._public_card(id), "amount": 1})
	return true


static func after_damage(sim, f: Dictionary) -> void:
	var victim := int(f.target)
	if sim._present(victim) and sim._has_skill(victim, LIE):
		sim._players[victim].b80_lie_off = true


static func end_tail(sim, actor: int) -> void:
	sim._players[actor].erase("b80_lie_off")


static func _valid_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return not sim._zone_choices(peer, true, actor).is_empty())


static func prepare(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, LIE) or sim._players[actor].get("b80_lie_off", false)
			or sim._hero_turn.get("b80_lie_seen", false) or _valid_peers(sim, actor).is_empty()):
		return false
	sim._hero_turn.b80_lie_seen = true
	_start(sim, actor, LIE, "lie_select", {"peers": []})
	return true


static func project(sim, actor: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if p.get("b80_lie_off", false):
		state.liezhi_disabled = true
	if p.has("b80_jie_level"):
		state.jieyuan_level = int(p.b80_jie_level)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var rows: Array[Dictionary] = []
	match String(f.step):
		"jie_damage":
			var red := bool(f.red)
			var color := "红" if red else "黑"
			var n := 2 if int(f.level) != 1 else 1
			var has_deck := not _matching_deck(sim, red).is_empty()
			if has_deck:
				rows.append(_op(sim, f, "sp_trial_gain", "获得牌堆中的%d张%s色牌" % [n, color]))
			for id in _cost(sim, actor, red):
				var title := C.card_name(String(sim._cards[id].type))
				rows.append(_op(sim, f, "sp_trial_cost", "%s：伤害%s%d" % [title, "−" if red else "+", n], id))
				if int(f.level) == 1:
					rows.append(_op(sim, f, "sp_trial_backs", "背水 · 弃" + title + "并升级", id))
			_ask(sim, f, actor, rows, "竭缘：%d点%s伤害" % [int(f.amount), "受到" if red else "造成"], true)
		"fen_reveal":
			rows.append(_op(sim, f, "sp_trial_fen_take", "亮明身份后，若阵营不同，获得其符合条件的技能"))
			if _can_swap(sim, actor, peer):
				rows.append(_op(sim, f, "sp_trial_fen_swap", "交换双方未公开的身份牌"))
			_ask(sim, f, actor, rows, "焚心", true)
		"shou_start":
			_ask(sim, f, actor, [_op(sim, f, "sp_trial_shou_begin", "进行对策")], "守邺：你成为此牌的唯一目标", true)
		"shou_attack", "shou_defend":
			var chooser := peer if f.step == "shou_attack" else actor
			var names := ATTACK if f.step == "shou_attack" else DEFEND
			for i in 2:
				var row := _op(sim, f, "sp_trial_strategy", names[i])
				row.index = i
				row.id += ":%d" % i
				rows.append(row)
			_ask(sim, f, chooser, rows, "对策：选择仅自己可见的方案")
		"lie_select":
			for other in _valid_peers(sim, actor):
				var chosen: bool = other in f.peers
				if chosen or f.peers.size() < 2:
					var row := _op(sim, f, "sp_trial_lie_toggle", ("✓ " if chosen else "") + _name(sim, other), -1, other)
					row.selected = chosen
					rows.append(row)
			if not f.peers.is_empty():
				rows.append(_op(sim, f, "sp_trial_lie_start", "弃置所选角色区域内的牌"))
			_ask(sim, f, actor, rows, "烈直：至多选择两名其他角色", true)
		"lie_discard":
			while not f.peers.is_empty():
				peer = int(f.peers.pop_front())
				if not sim._present(peer):
					continue
				for zone: Dictionary in sim._zone_choices(peer, true, actor):
					var label := "弃置暗手牌" if zone.action == "hidden" else "弃置" + C.card_name(String(sim._cards[int(zone.card)].type))
					var row := _op(sim, f, "sp_trial_lie_discard", label, int(zone.card), peer)
					row.zone = zone
					rows.append(row)
				if not rows.is_empty():
					_ask(sim, f, actor, rows, "烈直：选择" + _name(sim, peer) + "区域的一张牌")
					return
			sim._frames.pop_back()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	match String(op.action):
		"pass":
			if f.effect == FEN:
				_finish_death(sim, f, "")
			else:
				sim._frames.pop_back()
		"sp_trial_gain", "sp_trial_cost", "sp_trial_backs":
			var red := bool(f.red)
			var n := 2 if int(f.level) != 1 else 1
			sim._frames.pop_back()
			var damage: Dictionary = sim._frames.back()
			Ledger.skill(sim, actor, JIE)
			if op.action != "sp_trial_gain":
				sim._discard_held(actor, id, JIE)
				damage.b80_jie_points = int(damage.b80_jie_points) + (-n if red else n)
			if op.action != "sp_trial_cost":
				_gain_color(sim, actor, red, n)
			if op.action == "sp_trial_backs":
				sim._players[actor].b80_jie_level = 3 if red else 2
				sim._emit("skill_upgrade", {"actor": actor, "skill": JIE, "level": sim._players[actor].b80_jie_level})
		"sp_trial_fen_take", "sp_trial_fen_swap":
			Ledger.skill(sim, actor, FEN)
			_finish_death(sim, f, "inherit" if op.action == "sp_trial_fen_take" else "swap")
		"sp_trial_shou_begin":
			Ledger.skill(sim, actor, SHOU)
			sim._players[actor].b80_shou = sim._turn
			f.step = "shou_attack"
		"sp_trial_strategy":
			if f.step == "shou_attack":
				f.attack = int(op.index)
				f.step = "shou_defend"
			else:
				# The official mobile guide confirms the split/supply-route
				# pairing. The older server library isn't shipped on PC.
				var won: bool = int(f.attack) == int(op.index)
				sim._frames.pop_back()
				var parent: Dictionary = sim._frames.back()
				if won:
					parent.b73_all_canceled = SHOU
					parent.b80_shou_gain = actor
				sim._emit("strategy_result", {"actor": actor, "target": f.target, "skill": SHOU, "attack": ATTACK[int(f.attack)],
					"defense": DEFEND[int(op.index)], "success": won})
		"sp_trial_lie_toggle":
			var peer := int(op.target)
			if peer in f.peers:
				f.peers.erase(peer)
			else:
				f.peers.append(peer)
		"sp_trial_lie_start":
			Ledger.skill(sim, actor, LIE)
			f.step = "lie_discard"
		"sp_trial_lie_discard":
			sim._remove_zone_card(int(op.target), op.zone, LIE, actor)
