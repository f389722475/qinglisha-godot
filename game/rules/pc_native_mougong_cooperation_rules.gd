extends RefCounted
## Retail 1026/1036, 1534/1557, 1086/1087.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
const FRAME := "pc_native_mougong_cooperation"
const ASK := "pc_native_mougong_cooperation_choice"
const PLAY := "pc_native_mougong_yanyu"
const PAO := "mou_paoxiao"
const XIE := "mou_xieji"
const LD := "mou_longdan"
const JI := "mou_jizhu"
const YAN := "mou_yanyu"
const QIAO := "mou_qiaoshi"
const LD_FIRE := "mou_longdan_fire"
const LD_THUNDER := "mou_longdan_thunder"
const MODES := {
	"damage": ["同仇：合计造成4点伤害", 4],
	"draw": ["并进：合计摸8张牌", 8],
	"discard": ["疏财：弃置4种花色", 4],
	"use": ["戮力：使用或打出4种花色", 4],
}


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _coop(sim) -> Array:
	return sim._v5_state.get("b27_cooperation", [])


static func _eligible(sim, actor: int, key: String) -> bool:
	return sim._present(actor) and sim._has_skill(actor, key)


static func _frame(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var row := {"source": actor, "target": -1, "effect": key, "step": stage}
	row.merge(extra, true)
	sim._new_frame(FRAME, row)


static func prepare(sim, actor: int) -> bool:
	for key: String in [XIE, JI]:
		if not _eligible(sim, actor, key) or sim._hero_turn.used.has("b27_prepare:" + key):
			continue
		sim._hero_turn.used["b27_prepare:" + key] = true
		if not Ledger.seats(sim, actor, false).is_empty():
			_frame(sim, actor, key, "coop_peer")
			return true
	return false


static func _faces(event: Dictionary) -> Array:
	return [event.shown] if event.has("shown") else event.get("materials", [])


static func _observed_suit(event: Dictionary) -> String:
	var faces := _faces(event)
	if faces.is_empty() or event.get("concealed", false):
		return ""
	var suit := String(faces[0].get("suit", ""))
	if suit not in ["spade", "heart", "club", "diamond"]:
		return ""
	return suit if faces.all(func(face: Dictionary) -> bool: return face.get("suit", "") == suit) else ""


static func observe(sim, kind: String, event: Dictionary) -> void:
	var list := _coop(sim)
	if list.is_empty() or kind not in ["damage", "draw", "discard", "use", "respond", "death"]:
		return
	var owner := int(event.get("actor", -1))
	if kind == "death":
		for row: Dictionary in list.duplicate():
			if owner == int(row.source) or owner == int(row.target):
				list.erase(row)
		if list.is_empty():
			sim._v5_state.erase("b27_cooperation")
		return
	for row: Dictionary in list:
		if owner not in [int(row.source), int(row.target)]:
			continue
		if kind in ["damage", "draw"] and row.mode == kind:
			row.count += int(event.get("amount", 0))
		if ((row.mode == "discard" and kind == "discard" and event.get("reason") != "death")
				or (row.mode == "use" and kind in ["use", "respond"])):
			var suit := _observed_suit(event)
			if not suit.is_empty() and not row.suits.has(suit):
				row.suits.append(suit)
				row.count = row.suits.size()


static func project(sim, actor: int, state: Dictionary) -> void:
	for row: Dictionary in _coop(sim):
		if actor == int(row.source) or actor == int(row.target):
			if not state.has("cooperation"):
				state.cooperation = []
			state.cooperation.append(row.duplicate(true))
	if upgraded(sim, actor):
		state.longdan_upgraded = true


static func at_end(sim, active: int) -> bool:
	var list := _coop(sim)
	for row: Dictionary in list.duplicate():
		if int(row.target) != active:
			continue
		list.erase(row)
		if list.is_empty():
			sim._v5_state.erase("b27_cooperation")
		var actor := int(row.source)
		var key := String(row.skill)
		var met: bool = int(row.count) >= int(MODES[row.mode][1])
		sim._emit("cooperation_finished", {"actor": actor, "target": active, "skill": key, "success": met, "mode": row.mode})
		if not met or not _eligible(sim, actor, key):
			continue
		if key == JI and sim._has_skill(actor, LD, true):
			sim._players[actor].b27_ld_upgrade = true
			sim._emit("skill", {"actor": actor, "target": active, "skill": JI, "upgraded": LD})
		elif key == XIE and not _xie_targets(sim, actor).is_empty():
			_frame(sim, actor, XIE, "xie_draft" if sim._native_108_skill_cast_rules() else "xie_targets",
				{"selected": [], "partner": active})
			return true
	return false


static func turn_tail(sim, active: int) -> void:
	for seat: int in Ledger.seats(sim, active):
		if sim._has_skill(seat, LD) and sim._players[seat].has("charge_cap"):
			var p: Dictionary = sim._players[seat]
			if int(p.charge) < int(p.charge_cap):
				sim._native_mou_charge(seat, 1, LD)
	var p: Dictionary = sim._players[active]
	if p.get("b27_ld_upgrade", false):
		p.erase("b27_ld_upgrade")
		sim._emit("skill_mark", {"actor": active, "skill": JI, "mark": "积著", "amount": 0})


static func upgraded(sim, actor: int) -> bool:
	return bool(sim._players[actor].get("b27_ld_upgrade", false))


static func longdan_form(skill: String) -> bool:
	return skill in [LD, LD_FIRE, LD_THUNDER]


static func nature(skill: String) -> String:
	return "fire" if skill == LD_FIRE else ("thunder" if skill == LD_THUNDER else "")


static func allows_form(sim, actor: int, id: int, effect: String) -> bool:
	if (id < 0 or effect not in ["sha", "shan", "tao", "jiu"] or not sim._has_skill(actor, LD)
			or int(sim._players[actor].get("charge", 0)) <= 0 or not sim._native_is_real_use_hand(actor, id)):
		return false
	var printed := String(sim._cards[id].type)
	if upgraded(sim, actor):
		return C.definition(printed).get("kind", "") == "basic"
	return (effect == "sha" and printed == "shan") or (effect == "shan" and printed == "sha")


static func pay_longdan(sim, actor: int, skill: String) -> bool:
	if not sim._native_batch02_tactics() or not longdan_form(skill):
		return false
	sim._native_mou_charge(actor, -1, LD)
	return true


static func unlimited(sim, actor: int) -> bool:
	return sim._has_skill(actor, PAO)


static func wide_sha(sim, actor: int, weapon: String) -> bool:
	return not weapon.is_empty() and unlimited(sim, actor)


static func sha_start(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if actor != sim._active or sim._phase != "play" or not unlimited(sim, actor):
		return
	var p: Dictionary = sim._players[actor]
	if int(p.get("b27_pao_phase", -1)) != _phase(sim):
		p.b27_pao_phase = _phase(sim)
		return
	f.b27_pao = true
	f.base_damage = int(f.get("base_damage", 1)) + 1
	f.v4_no_response = true
	Ledger.skill(sim, actor, PAO)


static func sha_target(sim, f: Dictionary, target: int) -> void:
	if not f.get("b27_pao", false) or not sim._present(target):
		return
	var touched: Array = f.get("b27_pao_touched", [])
	if touched.has(target):
		return
	touched.append(target)
	f.b27_pao_touched = touched
	sim._players[target].v5_nonlocked_off = sim._turn
	sim._emit("nonlocked_disabled", {"actor": f.source, "target": target, "skill": PAO})


static func _xie_targets(sim, actor: int) -> Array[int]:
	if sim._native_no_more_uses(actor) or sim._native_sha_forbidden(actor):
		return []
	var weapon: String = sim._equipment(actor, "weapon")
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return sim._sha_in_range(actor, peer, weapon))


static func xieji_draft(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("step") != "xie_draft" or d.get("kind") != ASK or d.get("effect") != XIE or int(d.get("actor",-1)) != int(f.source):
		return {}
	var seats := _xie_targets(sim, int(f.source))
	if seats.is_empty(): return {}
	return {"seats":seats, "min":1, "max":mini(3,seats.size()), "can_cancel":true,
		"hint":"协击：选择一至三名合法角色，确认后依次对其使用普通【杀】"}


static func _xie_group(sim, f: Dictionary, opts: Array[Dictionary], targets: Array[int]) -> void:
	var option := Ledger.op(sim, f, "b27_xie_group", -1, targets[0])
	option.id = TargetDraft.option_id(targets)
	option.targets = targets
	opts.append(option)


static func _xie_settle(sim, f: Dictionary, actor: int, selected: Array) -> void:
	f.selected = Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return selected.has(seat))
	f.cursor = 0
	f.step = "xie_next"


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var target := int(f.target)
	if actor < 0 or not sim._present(actor):
		return false
	if not f.get("b27_qiao_asked", false) and actor != target and _eligible(sim, target, QIAO):
		if int(sim._players[target].get("b27_qiao_turn", -1)) != sim._turn:
			f.b27_qiao_asked = true
			_frame(sim, target, QIAO, "qiao_help", {"target": actor, "amount": int(f.get("amount", 1))})
			return true
	if f.get("b27_xie", false) and not f.get("b27_xie_drawn", false):
		f.b27_xie_drawn = true
		sim._draw(actor, int(f.get("amount", 1)))
	if f.get("b27_pao", false) and not f.get("b27_pao_recoiled", false) and sim._present(target):
		f.b27_pao_recoiled = true
		Ledger.skill(sim, actor, PAO)
		_frame(sim, actor, PAO, "pao_discard")
		CV.lose_hp(sim, actor, 1, PAO)
		return true
	return false


static func _yanyu_cards(sim, actor: int) -> Array[int]:
	var cards: Array[int] = sim._players[actor].hand
	return cards.filter(func(id: int) -> bool: return sim._cards[id].type == "sha")


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var counts: Dictionary = sim._hero_turn.get("b27_yanyu", {})
	if _eligible(sim, actor, YAN) and int(counts.get(_phase(sim), 0)) < 2 and not _yanyu_cards(sim, actor).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, YAN, YAN))


static func start_yanyu(sim, actor: int) -> void:
	_frame(sim, actor, YAN, "yanyu_pay")


static func wants_play_end(sim, actor: int) -> bool:
	return _eligible(sim, actor, YAN) and not sim._hero_turn.get("b27_yanyu", {}).is_empty()


static func at_play_end(sim, actor: int) -> bool:
	if not wants_play_end(sim, actor) or int(sim._hero_turn.get("b27_yanyu_end", -1)) == _phase(sim):
		return false
	sim._hero_turn.b27_yanyu_end = _phase(sim)
	var count := 0
	for casts: int in sim._hero_turn.b27_yanyu.values():
		count += casts
	if count > 0 and not Ledger.seats(sim, actor, false).is_empty():
		_frame(sim, actor, YAN, "yanyu_gift", {"amount": count * 3})
		return true
	return false


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"coop_peer", "yanyu_gift":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, actor, false))
		"coop_mode":
			for mode: String in MODES:
				var op: Dictionary = sim._opt("coop_mode", -1, target, mode, f.effect)
				op.label = MODES[mode][0]
				opts.append(op)
		"xie_targets":
			if f.selected.size() < 3:
				for peer: int in _xie_targets(sim, actor):
					if not f.selected.has(peer):
						opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			if not f.selected.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"xie_draft":
			# MouXieJi.lua:52–67,95–104,147–148: one declaration for one to
			# three legal ordinary-Sha targets. Enumerate only canonical sets
			# for AI; the private draft also accepts other tap orders.
			var seats := _xie_targets(sim, actor)
			for i in seats.size():
				_xie_group(sim, f, opts, [seats[i]])
				for j in range(i + 1, seats.size()):
					_xie_group(sim, f, opts, [seats[i],seats[j]])
					for k in range(j + 1, seats.size()):
						_xie_group(sim, f, opts, [seats[i],seats[j],seats[k]])
			if opts.is_empty():
				sim._frames.pop_back()
				return
		"xie_next":
			while int(f.cursor) < f.selected.size():
				var peer := int(f.selected[f.cursor])
				f.cursor += 1
				if peer in _xie_targets(sim, actor):
					sim._native_mou_virtual_sha(actor, peer, XIE, false, "")
					return
			sim._frames.pop_back()
			return
		"yanyu_pay":
			opts = Ledger._select(sim, f, _yanyu_cards(sim, actor))
		"qiao_help":
			if not sim._present(target):
				sim._frames.pop_back()
				return
			var help: Dictionary = Ledger.op(sim, f, "qiao_heal", -1, actor)
			help.label = "令其回复体力，自己摸两张"
			opts.append(help)
		"pao_discard":
			var cards: Array = sim._players[actor].hand
			sim._frames.pop_back()
			if not cards.is_empty():
				sim._discard_held(actor, int(cards[sim._rng.pick(cards.size())]), PAO)
			return
	var chooser := target if f.step == "qiao_help" else actor
	Ledger.ask(sim, f, chooser, opts, true, ASK)
	if f.step == "xie_targets":
		sim._choice.selected_count = f.selected.size()
	if f.has("amount"):
		sim._choice.amount = f.amount


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"coop_peer":
			f.target = int(op.target)
			f.step = "coop_mode"
		"coop_mode":
			var list := _coop(sim)
			list.append({"source": actor, "target": int(f.target), "mode": String(op.effective),
				"skill": String(f.effect), "count": 0, "suits": []})
			sim._v5_state.b27_cooperation = list
			sim._frames.pop_back()
			sim._emit("skill", {"actor": actor, "target": f.target, "skill": f.effect, "mode": op.effective})
		"xie_targets":
			if op.action == "choose_peer":
				f.selected.append(int(op.target))
			else:
				_xie_settle(sim, f, actor, f.selected)
		"xie_draft":
			if op.action == TargetDraft.CANCEL:
				sim._frames.pop_back()
			elif op.action == TargetDraft.COMMIT:
				_xie_settle(sim, f, actor, op.targets)
		"yanyu_pay":
			var counts: Dictionary = sim._hero_turn.get("b27_yanyu", {})
			var phase := _phase(sim)
			counts[phase] = int(counts.get(phase, 0)) + 1
			sim._hero_turn.b27_yanyu = counts
			sim._frames.pop_back()
			Ledger.skill(sim, actor, YAN)
			sim._discard_held(actor, int(op.card), YAN)
			sim._draw(actor, 1)
		"yanyu_gift":
			sim._frames.pop_back()
			sim._emit("skill", {"actor": actor, "target": op.target, "skill": YAN})
			sim._draw(int(op.target), int(f.amount))
		"qiao_help":
			sim._frames.pop_back()
			var owner := int(f.source)
			sim._players[owner].b27_qiao_turn = sim._turn
			sim._emit("skill", {"actor": owner, "target": actor, "skill": QIAO})
			sim._heal(actor, owner, QIAO, int(f.amount))
			sim._draw(actor, 2)
