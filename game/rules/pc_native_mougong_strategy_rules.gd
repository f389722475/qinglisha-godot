extends RefCounted
## Native PC 4.6.1.0: MouDuanLiangNew2, ShiPo, MouTieQi, MouMingCe.
## The locked choices of 谋弈 are only disclosed after both actors submit.
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_native_mougong_strategy"
const ASK := "pc_native_mougong_strategy_choice"
const PLAY := "pc_native_mougong_strategy_play"
const DUAN := "mou_duanliang_1059"
const PO := "shi_shipo"
const TIE := "mou_tieji"
const MING := "mou_mingce"
const ZHI := "mou_zhichi"


static func _new(sim, actor: int, skill: String, phase: String, peer := -1) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": peer, "effect": skill, "step": phase})


static func _hit(sim, actor: int, target: int, skill: String, amount: int) -> void:
	sim._new_frame("damage", {"source": actor, "target": target, "material": -1,
		"effect": skill, "amount": amount})


static func _use_once(sim, actor: int, skill: String) -> void:
	sim._hero_turn.used[skill] = int(sim._v5_state.get("b9_phase", 0))
	Ledger.skill(sim, actor, skill)


static func _ming_cards(sim, actor: int) -> Array[int]:
	return Ledger.he(sim, actor).filter(func(id: int) -> bool: return AE.payable(sim, actor, id))


static func mingce_edit(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	var actor := int(d.get("actor", -1))
	if d.get("kind") != ASK or d.get("effect") != MING or d.get("stage") != "ming_gift" \
			or f.get("kind") != FRAME or f.get("step") != "ming_gift" or int(f.source) != actor \
			or actor < 0 or actor != sim._active or sim._phase != "play" or not sim._present(actor) \
			or not sim._has_skill(actor, MING) or int(sim._hero_turn.used.get(MING, -1)) == int(sim._v5_state.get("b9_phase", 0)):
		return {}
	var peers := Ledger.seats(sim, actor, false)
	if peers.is_empty():
		return {}
	# MouMingCe.lua:39,129,192–194 confirms a single hand/equipped card and one other seat together.
	var spec := MaterialEdit.make(_ming_cards(sim, actor), 1, 1, peers)
	if not spec.is_empty():
		spec.hint = "明策：选择一张手牌或装备牌及一名其他角色，确定后交给其"
	return spec


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if Ledger.seats(sim, actor, false).is_empty():
		return
	for skill: String in [DUAN, MING]:
		if sim._has_skill(actor, skill) and int(sim._hero_turn.used.get(skill, -1)) != int(sim._v5_state.get("b9_phase", 0)):
			if skill == DUAN or not (_ming_cards(sim, actor) if sim._native_111_skill_cast_rules() else Ledger.he(sim, actor)).is_empty():
				opts.append(sim._opt(PLAY, -1, -1, skill, skill))


static func start_play(sim, actor: int, skill: String) -> void:
	_new(sim, actor, skill, "duan_peer" if skill == DUAN else "ming_gift")


static func play_open(sim, actor: int) -> bool:
	var phase := int(sim._v5_state.get("b9_phase", 0))
	if int(sim._hero_turn.get("b10_ce_open", -1)) == phase:
		return false
	# The check is consumed even with zero 策. A new mark this play
	# phase cannot trigger a phase-start effect until another phase.
	sim._hero_turn.b10_ce_open = phase
	if (not sim._has_skill(actor, MING) or int(sim._players[actor].get("b10_ce", 0)) == 0
			or Ledger.seats(sim, actor, false).is_empty()):
		return false
	_new(sim, actor, MING, "ce_peer")
	return true


static func at_end(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, PO) or sim._hero_turn.get("b10_po_asked", false):
		return false
	sim._hero_turn.b10_po_asked = true
	var others := Ledger.seats(sim, actor, false)
	var low := others.filter(func(peer: int) -> bool: return int(sim._players[peer].hp) < int(sim._players[actor].hp))
	var supply := others.filter(func(peer: int) -> bool: return sim._has_judgment(sim._players[peer], "bingliang"))
	if low.is_empty() and supply.is_empty():
		return false
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": PO, "step": "po_group",
		"low": low, "supply": supply, "gained": [], "cursor": 0})
	return true


static func offer_tieqi(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var peer := int(f.target)
	if (f.step != "sha_guard" or actor == peer or not sim._present(actor) or not sim._present(peer)
			or not sim._has_skill(actor, TIE) or peer in f.get("b10_tie_asked", [])):
		return false
	var offered: Array = f.get("b10_tie_asked", [])
	offered.append(peer)
	f.b10_tie_asked = offered
	sim._new_frame(FRAME, {"source": actor, "target": peer, "effect": TIE,
		"step": "strategy_attack", "sha": f})
	return true


static func damage_landed(sim, target: int) -> void:
	if sim._has_skill(target, ZHI) and not prevents(sim, target):
		sim._players[target].b10_zhichi_turn = sim._turn
		Ledger.skill(sim, target, ZHI)


static func prevents(sim, target: int) -> bool:
	return (sim._has_skill(target, ZHI) and int(sim._players[target].get("b10_zhichi_turn", -1)) == int(sim._turn))


static func project(sim, p: Dictionary, state: Dictionary) -> void:
	var count := int(p.get("b10_ce", 0))
	if count > 0:
		state.ce = count
	if prevents(sim, int(p.id)):
		state.zhichi = true


static func _plans(sim, f: Dictionary, attack: bool) -> Array[Dictionary]:
	var names := (["围城断粮", "擂鼓进军"] if attack else ["突出重围", "固守城池"]) if f.effect == DUAN else (
		["直取敌营", "扰阵疲敌"] if attack else ["拱卫中军", "出阵迎战"])
	var choices: Array[Dictionary] = []
	for index in names.size():
		var op := Ledger.op(sim, f, "plan", -1, int(f.target if attack else f.source))
		op.id += ":%d" % index
		op.plan_index = index
		op.label = names[index]
		choices.append(op)
	return choices


static func _resolve_plan(sim, f: Dictionary, defense: int) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var assault := int(f.assault)
	var success := assault != defense
	sim._emit("skill_duel", {"actor": actor, "target": peer, "skill": f.effect,
		"attack_plan": assault, "defense_plan": defense, "success": success})
	if not success:
		sim._frames.pop_back()
		return
	if f.effect == TIE and assault == 1:
		sim._frames.pop_back()
		sim._draw(actor, 2)
		return
	if (f.effect == TIE or (assault == 0 and sim._has_judgment(sim._players[peer], "bingliang"))):
		f.step = "strategy_take"
		return
	sim._frames.pop_back()
	if assault == 1:
		if not sim._native_no_more_uses(actor) and not sim._native_blocked_target(peer, "juedou") and sim._native_target_allowed(actor, peer, "juedou"):
			sim._native_virtual_trick(actor, "juedou", [peer], [], DUAN)
	elif not sim._native_no_more_uses(actor) and sim._can_place_judgment(actor, sim._players[peer], "bingliang", true):
		var card: int = sim._pop_draw()
		if card >= 0:
			if sim._native_target_allowed(actor, peer, "bingliang", not _red(sim, actor, card)):
				sim._ordering.append(card)
				sim._play_card(actor, peer, card, "bingliang", DUAN, -1, false, [], false, true)
			else:
				sim._deck.push_front(card)


static func _red(sim, actor: int, card: int) -> bool:
	return Wu.suit(sim, actor, card) in ["heart", "diamond"]


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var chooser := owner
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	var optional := false
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	match String(f.step):
		"duan_peer", "ming_peer", "ce_peer", "po_give_peer":
			for peer: int in Ledger.seats(sim, owner, false):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			optional = f.step != "ming_peer"
		"ming_gift":
			if not sim._native_111_skill_cast_rules():
				for id: int in Ledger.he(sim, owner):
					opts.append(Ledger.op(sim, f, "select", id))
			optional = true
		"ming_reply":
			if not sim._present(target):
				sim._frames.pop_back()
				return
			chooser = target
			opts.append(Ledger.op(sim, f, "lose_hp", -1, target))
			opts.append(Ledger.op(sim, f, "draw", -1, target))
		"ming_reward":
			sim._frames.pop_back()
			sim._draw(owner, 2)
			var p: Dictionary = sim._players[owner]
			p.b10_ce = int(p.get("b10_ce", 0)) + 1
			sim._emit("skill_mark", {"actor": owner, "skill": MING, "mark": "ce", "amount": 1})
			return
		"strategy_attack":
			opts = _plans(sim, f, true)
			optional = f.effect == TIE
		"strategy_defend":
			chooser = target
			opts = _plans(sim, f, false)
		"strategy_take":
			opts = sim._zone_choices(target, false, owner)
		"po_group":
			for peer: int in f.low:
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			if not f.supply.is_empty():
				var op := Ledger.op(sim, f, "choose_group")
				op.targets = f.supply.duplicate()
				op.label = "判定区有兵粮寸断的所有其他角色"
				opts.append(op)
			optional = true
		"po_reply":
			while int(f.cursor) < f.targets.size() and not sim._present(int(f.targets[f.cursor])):
				f.cursor += 1
			if int(f.cursor) == f.targets.size():
				f.target = -1
				f.gained = f.gained.filter(func(id: int) -> bool: return sim._players[owner].hand.has(id))
				f.step = "po_give_peer"
				if f.gained.is_empty():
					sim._frames.pop_back()
				return
			chooser = int(f.targets[f.cursor])
			f.target = chooser
			for id: int in sim._players[chooser].hand:
				opts.append(Ledger.op(sim, f, "give", id, owner))
			opts.append(Ledger.op(sim, f, "take_hit", -1, chooser))
		"po_give_cards":
			for id: int in f.gained:
				if sim._players[owner].hand.has(id) and not f.selected.has(id):
					opts.append(Ledger.op(sim, f, "select", id, target))
			if not f.selected.is_empty():
				opts.append(Ledger.op(sim, f, "commit", -1, target))
			optional = true
	Ledger.ask(sim, f, chooser, opts, optional, ASK)
	if not sim._choice.is_empty() and f.has("selected"):
		sim._choice.selected_cards = f.selected.duplicate()


static func _give_ming(sim, f: Dictionary, actor: int, peer: int, id: int) -> void:
	f.target = peer
	f.step = "ming_reply"
	_use_once(sim, actor, MING)
	Ledger.give(sim, actor, peer, id, MING)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	var target := int(f.target)
	var owner := int(f.source)
	match String(f.step):
		"duan_peer":
			f.target = int(op.target)
			f.step = "strategy_attack"
			_use_once(sim, actor, DUAN)
		"strategy_attack":
			if f.effect == TIE:
				Ledger.skill(sim, actor, TIE)
				sim._players[target].v5_nonlocked_off = sim._turn
				var peers: Array = f.sha.get("b10_no_dodge", [])
				peers.append(target)
				f.sha.b10_no_dodge = peers
			f.assault = int(op.plan_index)
			f.step = "strategy_defend"
		"strategy_defend":
			_resolve_plan(sim, f, int(op.plan_index))
		"strategy_take":
			sim._frames.pop_back()
			sim._snatch_card(actor, target, op, String(f.effect))
		"ming_gift":
			if sim._native_111_skill_cast_rules():
				if op.action == MaterialEdit.COMMIT:
					_give_ming(sim, f, actor, int(op.target), int(op.materials[0]))
			else:
				f.cost = int(op.card)
				f.step = "ming_peer"
		"ming_peer":
			_give_ming(sim, f, actor, int(op.target), int(f.cost))
		"ming_reply":
			if op.action == "lose_hp":
				f.step = "ming_reward"
				CV.lose_hp(sim, actor, 1, MING)
			else:
				sim._frames.pop_back()
				sim._draw(actor, 1)
		"ce_peer":
			var count := int(sim._players[actor].get("b10_ce", 0))
			sim._frames.pop_back()
			sim._players[actor].erase("b10_ce")
			Ledger.skill(sim, actor, MING)
			sim._emit("skill_mark", {"actor": actor, "skill": MING, "mark": "ce", "amount": -count})
			_hit(sim, actor, int(op.target), MING, count)
		"po_group":
			f.targets = op.get("targets", [int(op.target)]).duplicate()
			f.step = "po_reply"
			Ledger.skill(sim, actor, PO)
		"po_reply":
			f.cursor += 1
			if op.action == "give":
				f.gained.append(int(op.card))
				Ledger.give(sim, actor, owner, int(op.card), PO)
			else:
				_hit(sim, owner, actor, PO, 1)
		"po_give_peer":
			f.target = int(op.target)
			f.selected = []
			f.step = "po_give_cards"
		"po_give_cards":
			if op.action == "select":
				f.selected.append(int(op.card))
			else:
				sim._frames.pop_back()
				for id: int in f.selected:
					Ledger.give(sim, actor, target, id, PO)
