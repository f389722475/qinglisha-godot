extends RefCounted
## PC 4.6.1.0: GongMou 1473, ZhengShuo 1474, and the granted QiCe 423 / KanPo 98.
## Temporary sources never remove skills held independently.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_shi_huanjie"
const ASK := "pc_native_shi_huanjie_choice"
const PLAY := "pc_native_shi_huanjie_play"
const GONG := "shi_gongmou"
const ZHENG := "shi_zhengshuo"
const QICE := "qice"
const KANPO := "kanpo"
const GRANTS := {QICE: 423, KANPO: 98}
const COUNTER_EQUIVALENTS := ["kanpo", "jie_kanpo", "mou_kanpo"]


static func temporary(sim, actor: int, skill: String) -> bool:
	var row: Dictionary = sim._players[actor].get("b8_gong_skills", {})
	return row.get(skill, -1) == sim._turn


static func _grant(sim, actor: int, skill: String) -> void:
	if sim._has_skill(actor, skill):
		return
	var p: Dictionary = sim._players[actor]
	var row: Dictionary = p.get("b8_gong_skills", {})
	row[skill] = sim._turn
	p.b8_gong_skills = row
	sim._emit("skill_gained", {"actor": actor, "skills": [skill], "reason": GONG, "expires_turn": sim._turn})


static func expire(sim) -> void:
	for p: Dictionary in sim._players:
		if not p.has("b8_gong_skills"):
			continue
		var keys: Array = p.b8_gong_skills.keys()
		p.erase("b8_gong_skills")
		var removed: Array = keys.filter(func(key: String) -> bool: return not sim._has_skill(int(p.id), key))
		if not removed.is_empty():
			sim._emit("skill_lost", {"actor": int(p.id), "skills": removed, "reason": GONG})


static func _start(sim, actor: int, skill: String, stage: String) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": skill, "step": stage})


static func _swap_targets(sim, actor: int) -> Array[int]:
	var held: int = sim._players[actor].hand.size()
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return held + sim._players[peer].hand.size() > 0)


static func prepare(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, GONG) or sim._hero_turn.asked.has(GONG)
			or _swap_targets(sim, actor).is_empty()):
		return false
	sim._hero_turn.asked[GONG] = true
	_start(sim, actor, GONG, "gong_peer")
	return true


static func _qice_card(sim, actor: int, effect: String, target: int, targets: Array, victim := -1) -> Dictionary:
	var op: Dictionary = sim._opt("cast_trick", -1, target, effect, QICE)
	op.targets = targets.duplicate()
	for seat: int in targets:
		op.id += ":%d" % seat
	if victim >= 0:
		op.collateral_victim = victim
		op.id += ":victim:%d" % victim
	return op


static func _qice_plans(sim, actor: int) -> Array[Dictionary]:
	var p: Dictionary = sim._players[actor]
	var hand: Array = p.hand
	var plans: Array[Dictionary] = []
	if hand.is_empty() or not hand.all(func(id: int) -> bool: return sim._native_material_allowed(actor, id)):
		return plans
	var black := hand.all(func(id: int) -> bool: return Wu.suit(sim, actor, id) in ["club", "spade"])
	var legal := func(seat: int, name: String) -> bool: return sim._native_target_allowed(actor, seat, name, black)
	var seats := Ledger.seats(sim, actor)
	if legal.call(actor, "wuzhong"):
		plans.append(_qice_card(sim, actor, "wuzhong", actor, [actor]))
	for name: String in ["taoyuan", "nanman", "wanjian", "wugu"]:
		var targets := seats.filter(func(seat: int) -> bool:
			return (seat != actor or not C.PC_AOE_RESPONSES.has(name)) and legal.call(seat, name))
		if not targets.is_empty() and targets.size() <= hand.size() \
				and (name != "taoyuan" or targets.any(func(seat: int) -> bool: return sim._can_recover(seat))):
			plans.append(_qice_card(sim, actor, name, -1, targets))
	for peer: int in seats:
		for name: String in ["juedou", "guohe", "shunshou", "huogong"]:
			if not legal.call(peer, name):
				continue
			var has_cards: bool = sim._can_dismantle(sim._players[peer])
			match name:
				"huogong":
					# Paying all hand cards would leave a self target with nothing to reveal.
					if peer != actor and not sim._players[peer].hand.is_empty():
						plans.append(_qice_card(sim, actor, name, peer, [peer]))
				"juedou":
					if peer != actor:
						plans.append(_qice_card(sim, actor, name, peer, [peer]))
				"guohe":
					if peer != actor and has_cards:
						plans.append(_qice_card(sim, actor, name, peer, [peer]))
				"shunshou":
					if peer != actor and has_cards and (sim._distance(actor, peer) <= 1 or sim._has_qicai(actor)
							or sim._native_card_range_exempt(actor, int(hand[0]), QICE)):
						plans.append(_qice_card(sim, actor, name, peer, [peer]))
		if peer != actor and not sim._equipment(peer, "weapon").is_empty() and legal.call(peer, "jiedao"):
			for victim: int in seats:
				if sim._sha_in_range(peer, victim, sim._equipment(peer, "weapon")):
					plans.append(_qice_card(sim, actor, "jiedao", peer, [peer], victim))
	for choice: Dictionary in sim._chain_options(actor, int(hand[0]), QICE):
		if choice.action == "use" and choice.targets.size() <= hand.size() and choice.targets.all(func(seat: int) -> bool:
				return legal.call(seat, "tiesuo")):
			plans.append(_qice_card(sim, actor, "tiesuo", int(choice.target), choice.targets))
	return plans


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, ZHENG) and not sim._players[actor].get("b8_zheng_spent", false):
		opts.append(sim._opt(PLAY, -1, -1, ZHENG, ZHENG))
	if sim._has_skill(actor, QICE) and not Turn.play_once_used(sim, QICE, true) and not _qice_plans(sim, actor).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, QICE, QICE))


static func start_play(sim, actor: int, effect: String) -> void:
	_start(sim, actor, effect, "qice_cast" if effect == QICE else "zheng_confirm")


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var out: Array[Dictionary] = []
	match String(f.step):
		"gong_peer":
			for peer: int in _swap_targets(sim, actor):
				out.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"qice_cast":
			out = _qice_plans(sim, actor)
		"zheng_confirm":
			out.append(Ledger.op(sim, f, "invoke"))
		"zheng_discard":
			if f.pending.is_empty():
				f.step = "zheng_shuffle"
			else:
				var peer := int(f.pending.pop_front())
				for id: int in sim._players[peer].hand.duplicate():
					sim._discard_held(peer, id, ZHENG, false, false, actor)
			return
		"zheng_shuffle":
			# Combine the entire draw and discard zones, never equipment or judgment.
			sim._deck.append_array(sim._discard)
			sim._discard.clear()
			sim._rng.shuffle(sim._deck)
			sim._emit("shuffle", {"actor": actor, "skill": ZHENG})
			f.step = "zheng_draw"
			return
		"zheng_draw":
			sim._frames.pop_back()
			for peer: int in Ledger.seats(sim, actor):
				sim._draw(peer, 4)
			return
	Ledger.ask(sim, f, actor, out, true, ASK)


static func apply(sim, actor: int, choice: Dictionary, f: Dictionary) -> void:
	if choice.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"gong_peer":
			sim._frames.pop_back()
			var peer := int(choice.target)
			Ledger.skill(sim, actor, GONG)
			var counts: Array = sim._native_swap_hands(actor, peer)
			sim._emit("skill_exchange", {"actor": actor, "target": peer, "counts": counts, "skill": GONG})
			_grant(sim, actor, QICE)
			if not COUNTER_EQUIVALENTS.any(func(key: String) -> bool: return sim._has_skill(peer, key)):
				_grant(sim, peer, KANPO)
		"qice_cast":
			sim._frames.pop_back()
			Turn.mark_play_once(sim, QICE, true)
			sim._native_virtual_trick(actor, String(choice.effective), choice.targets, sim._players[actor].hand.duplicate(),
				QICE, int(choice.get("collateral_victim", -1)))
		"zheng_confirm":
			Ledger.skill(sim, actor, ZHENG)
			sim._players[actor].b8_zheng_spent = true
			f.pending = Ledger.seats(sim, actor)
			f.step = "zheng_discard"
