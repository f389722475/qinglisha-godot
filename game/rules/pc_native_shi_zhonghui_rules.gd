extends RefCounted
## PC 4.6.1.0: SPSiZi 1498 / SPXieZhi 1499 / SPYuNan 1500 / SPKeChang 1501.
## HP changes, healing, Sha use, Sha response and lose-HP settlement are separate.

const Charge := preload("res://rules/pc_native_charge_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "pc_native_shi_zhonghui"
const ASK := "pc_native_shi_zhonghui_choice"
const PLAY := "pc_native_shi_sizi"
const SI := "shi_sizi"
const XIE := "shi_xiezhi"
const YUN := "shi_yunan"
const KE := "shi_kechang"


static func initialize(sim) -> void:
	for p: Dictionary in sim._players:
		var seat := int(p.id)
		if sim._has_skill(seat, YUN):
			# Country2 is the awakening destination, not an opening choice.
			p.initial_faction = "魏"
			p.b8_ke_level = int(p.role == "zhu")
		if sim._has_skill(seat, XIE):
			p.b8_xie_hp = int(p.hp)


static func ke_present(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	return int(p.get("b8_ke_level", 0)) > 0 or p.get("hero_gained", []).has(KE)


static func unrestricted(sim, actor: int) -> bool:
	if sim._effective_faction(actor)!="群":return false
	if sim._native_form_rules():
		# SPKeChang.lua:68–79 uses the living skill owner, not their
		# identity card. A non-lord can really acquire level 1 through 迂难.
		for p:Dictionary in sim._players:
			if sim._present(int(p.id)) and sim._has_skill(int(p.id),KE):return true
		return false
	return not sim._native_lord_seats(KE).is_empty()


static func forbids_reply(sim, actor: int) -> bool:
	if int(sim._players[actor].get("b8_ke_level",0))!=2:return false
	return sim._has_skill(actor,KE) if sim._native_form_rules() else sim._native_lord_eligible(actor,KE)


static func turn_begin(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has("b8_si_left"):
		p.erase("b8_si_left")
		p.erase("b8_si_empty")
		sim._emit("skill_expired", {"actor": actor, "skill": SI})


static func _gain_from_hp(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if not p.has("b8_xie_hp"):
		return
	var before := int(p.b8_xie_hp)
	p.b8_xie_hp = int(p.hp)
	var delta := absi(int(p.hp) - before)
	if delta == 0 or not sim._has_skill(actor, XIE):
		return
	var overflow := delta > (int(p.charge_cap) - int(p.charge))
	Ledger.skill(sim, actor, XIE)
	Charge.change(sim, actor, delta, XIE)
	if overflow:
		p.b8_xie_bonus = int(p.get("b8_xie_bonus", 0)) + 1
		sim._emit("skill_progress", {"actor": actor, "skill": XIE, "amount": 1, "total": p.b8_xie_bonus})


static func _awaken(sim, actor: int, target: int) -> void:
	if (actor < 0 or actor == target or not sim._present(actor) or not sim._has_skill(actor, YUN)
			or not sim._native_awaken_condition(actor, YUN, sim._v5_state.get("b8_death_round", -1) == sim._round)):
		return
	var p: Dictionary = sim._players[actor]
	if p.get("b8_yun_awoke", false):
		return
	p.b8_yun_awoke = true
	Ledger.skill(sim, actor, YUN)
	p.b8_faction = "群"
	sim._emit("faction_changed", {"actor": actor, "faction": "群", "skill": YUN})
	var level := 2 if ke_present(sim, actor) else 1
	p.b8_ke_level = level
	if level == 1:
		Turn.add_skill(sim, actor, KE, YUN)
	else:
		sim._emit("skill_upgraded", {"actor": actor, "skill": KE, "level": level})


static func observe(sim, kind: String, row: Dictionary) -> void:
	match kind:
		"damage", "heal", "hp_loss", "max_hp":
			var actor := int(row.get("target", -1))
			if actor >= 0:
				_gain_from_hp(sim, actor)
		"death":
			sim._v5_state.b8_death_round = sim._round
		"dying":
			_awaken(sim, int(row.get("source", -1)), int(row.actor))
		"use":
			if row.card == "sha":
				var used: Array = sim._hero_turn.get("b8_sizi_sha", [])
				if not used.has(int(row.actor)):
					used.append(int(row.actor))
				sim._hero_turn.b8_sizi_sha = used


static func bonus(sim, actor: int) -> int:
	return int(sim._players[actor].get("b8_xie_bonus", 0)) if sim._has_skill(actor, XIE) else 0


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, SI) and int(sim._players[actor].get("charge", 0)) > 0 and not Turn.play_once_used(sim, SI)):
		opts.append(sim._opt(PLAY, -1, -1, SI, SI))


static func start_play(sim, actor: int) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": SI, "step": "si_amount"})


static func boost_sha(sim, f: Dictionary) -> void:
	if f.effect != "sha" or f.has("chain_from"):
		return
	var amount := 0
	for peer: int in Ledger.seats(sim, sim._active):
		if int(sim._players[peer].get("b8_si_left", 0)) > 0 and sim._has_skill(peer, SI):
			amount += 1
	if amount > 0:
		f.amount = int(f.get("amount", 1)) + amount
		f.b8_sizi = amount


static func at_turn_end(sim, active: int) -> bool:
	if sim._hero_turn.get("turned_skip", false):
		return false
	for actor: int in Ledger.seats(sim, active):
		var p: Dictionary = sim._players[actor]
		var key := "%s:%d" % [SI, actor]
		if int(p.get("b8_si_left", 0)) <= 0 or sim._hero_turn.asked.has(key) or not sim._has_skill(actor, SI):
			continue
		sim._hero_turn.asked[key] = true
		var used: Array = sim._hero_turn.get("b8_sizi_sha", [])
		var pay := Ledger.seats(sim, active).filter(func(seat: int) -> bool: return used.has(seat))
		if used.is_empty() and p.get("b8_si_empty", false) and sim._present(active):
			pay.append(active)
		sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": SI, "step": "si_draw", "pay": pay})
		return true
	return false


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	match String(f.step):
		"si_amount":
			var opts: Array[Dictionary] = []
			for amount: int in range(1, int(sim._players[actor].charge) + 1):
				var op := Ledger.op(sim, f, "charge_amount")
				op.amount = amount
				op.id += ":%d" % amount
				opts.append(op)
			Ledger.ask(sim, f, actor, opts, true, ASK)
		"si_draw":
			Ledger.skill(sim, actor, SI)
			sim._draw(actor, 2)
			f.step = "si_loss"
		"si_loss":
			if not f.pay.is_empty():
				var peer := int(f.pay.pop_front())
				if sim._present(peer):
					CV.lose_hp(sim, peer, 1, SI)
				return
			sim._frames.pop_back()
			var p: Dictionary = sim._players[actor]
			p.b8_si_left -= 1
			if int(p.b8_si_left) <= 0:
				turn_begin(sim, actor)


static func apply(sim, actor: int, op: Dictionary, _f: Dictionary) -> void:
	sim._frames.pop_back()
	if op.action == "pass":
		return
	var p: Dictionary = sim._players[actor]
	var amount := int(op.amount)
	Turn.mark_play_once(sim, SI)
	Ledger.skill(sim, actor, SI)
	Charge.change(sim, actor, -amount, SI)
	p.b8_si_left = amount
	p.b8_si_empty = amount > int(p.hp)
	sim._emit("skill_progress", {"actor": actor, "skill": SI, "turns": amount, "extra": p.b8_si_empty})
