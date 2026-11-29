extends RefCounted
## Retail 1382/1383 and 1536/1537. Phase plans are consumed at the real phase
## boundary; no duplicate end-of-turn event is manufactured for the extra play.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Board := preload("res://rules/pc_country_wei_completion_rules.gd")
const FRAME := "pc_native_mougong_phase"
const ASK := "pc_native_mougong_phase_choice"
const SHEN := "mou_shensu"
const ZI := "mou_zhengzi"
const QIAO := "mou_qiaobian"
const LIAO := "mou_liaoshi"
const LIAO_FIRE := "mou_liaoshi_fire"
const LIAO_THUNDER := "mou_liaoshi_thunder"
const PHASE_CHOICES := ["draw", "play", "discard"]
const NativeHero := preload("res://rules/pc_native_hero_rules.gd")
const SHEN_PAIRS := {"jd": ["judge", "draw"], "dp": ["draw", "play"], "pd": ["play", "discard"]}


static func _frame(sim, actor: int, skill: String, stage: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "step": stage, "effect": skill}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _skips(sim) -> Dictionary:
	return sim._hero_turn.get("b33_skips", {})


static func planned(sim, phase: String) -> bool:
	return not sim._hero_turn.get("b33_extra_live", false) and _skips(sim).has(phase)


static func _add_skips(sim, phases: Array, skill: String) -> void:
	var skips := _skips(sim)
	for phase: String in phases:
		skips[phase] = skill
	sim._hero_turn.b33_skips = skips


static func _qiaobian_costs(sim, actor: int) -> Dictionary:
	var p: Dictionary = sim._players[actor]
	var rows := {}
	for id: int in p.hand:
		rows[id] = "hand"
	for slot: String in sim._equip_slots():
		var id := int(p.get(slot, -1))
		if id >= 0:
			rows[id] = "equip"
	for card: Dictionary in p.judgment:
		rows[int(card.id)] = "judge"
	return rows


static func _shensu_peers(sim, actor: int, last := -1) -> Array[int]:
	if sim._native_no_more_uses(actor) or sim._native_sha_forbidden(actor):
		return []
	var weapon: String = sim._equipment(actor, "weapon")
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return peer != last and sim._sha_in_range(actor, peer, weapon, false, false, true))


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	if sim._has_skill(actor, SHEN) and not sim._hero_turn.used.get(SHEN, false):
		sim._hero_turn.used[SHEN] = true
		if not _shensu_peers(sim, actor).is_empty():
			_frame(sim, actor, SHEN, "shen_pairs", {"pairs": []})
			return true
	if sim._has_skill(actor, QIAO) and not sim._hero_turn.used.get(QIAO, false):
		sim._hero_turn.used[QIAO] = true
		if not _qiaobian_costs(sim, actor).is_empty():
			_frame(sim, actor, QIAO, "qb_cost", {"picked": [], "areas": [], "leave": []})
			return true
	return false


static func _tag(sim, actor: int, ids: Array) -> void:
	if ids.is_empty():
		return
	var marks: Dictionary = sim._v5_state.get("b33_liaoshi", {})
	for id: int in ids:
		marks[id] = actor
	sim._v5_state.b33_liaoshi = marks


static func leave_card(sim, actor: int, id: int) -> void:
	var marks: Dictionary = sim._v5_state.get("b33_liaoshi", {})
	if int(marks.get(id, -1)) == actor:
		marks.erase(id)
		if marks.is_empty():
			sim._v5_state.erase("b33_liaoshi")


static func liaoshi_form(sim, actor: int, id: int, effect: String) -> bool:
	return (effect in ["sha", "shan"] and sim._has_skill(actor, LIAO)
		and not sim._hero_turn.get("used", {}).get(LIAO, false) and int(sim._v5_state.get("b33_liaoshi", {}).get(id, -1)) == actor)


static func is_liaoshi(skill: String) -> bool:
	return skill in [LIAO, LIAO_FIRE, LIAO_THUNDER]


static func nature(skill: String) -> String:
	return "fire" if skill == LIAO_FIRE else "thunder" if skill == LIAO_THUNDER else ""


static func pay_liaoshi(sim, actor: int, skill: String) -> bool:
	if not sim._native_batch02_tactics() or not is_liaoshi(skill):
		return false
	sim._hero_turn.get_or_add("used", {})[LIAO] = true
	return true


static func skip_phase(sim, phase: String) -> bool:
	if not planned(sim, phase):
		return false
	var skill := String(_skips(sim)[phase])
	var actor := int(sim._active)
	var handled: Dictionary = sim._hero_turn.get("b33_skip_handled", {})
	if not handled.has(phase):
		handled[phase] = true
		sim._hero_turn.b33_skip_handled = handled
		sim._emit("phase_skipped", {"actor": actor, "phase": phase, "skill": skill})
		if phase == "draw":
			NativeHero.after_draw_skipped(sim, actor)
		if skill == QIAO:
			match phase:
				"draw":
					_frame(sim, actor, QIAO, "qb_steal", {"peers": []})
					return true
				"play":
					var opts := Turn._field_moves(sim, QIAO)
					if not opts.is_empty():
						_frame(sim, actor, QIAO, "qb_move")
						return true
				"discard":
					var ids: Array[int] = []
					sim._draw(actor, 1, ids)
					_tag(sim, actor, ids)
					sim._hero_turn.b33_extra_armed = true
	match phase:
		"judge": sim._advance_phase("draw")
		"draw": sim._enter_play_or_discard()
		"play":
			if not sim._finish_extra_liuli_play():
				sim._advance_phase("discard")
		"discard": sim._advance_phase("end")
	return true


static func after_damage(sim, event: Dictionary) -> void:
	var actor := int(event.get("actor", -1))
	if actor < 0 or actor != sim._active or not sim._has_skill(actor, ZI, true):
		return
	sim._hero_turn.b33_zi_dealt = int(sim._hero_turn.get("b33_zi_dealt", 0)) + int(event.amount)


static func at_end(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, ZI) or sim._hero_turn.used.get(ZI, false):
		return false
	var p: Dictionary = sim._players[actor]
	if int(sim._hero_turn.get("b33_zi_dealt", 0)) < int(p.hp):
		return false
	if not sim._can_recover(actor) and not p.get("hero_face_down", false) and not p.linked:
		return false
	sim._hero_turn.used[ZI] = true
	_frame(sim, actor, ZI, "zi_offer")
	return true


static func outside_play(sim, actor: int) -> bool:
	if not sim._hero_turn.get("b33_extra_armed", false) or sim._hero_turn.get("b33_extra_done", false):
		return false
	sim._hero_turn.erase("b33_extra_armed")
	if not sim._present(actor) or not sim._has_skill(actor, QIAO) or sim._players[actor].hand.size() < Ledger.seats(sim, actor).size():
		return false
	sim._hero_turn.b33_extra_live = true
	sim._sha_used = 0
	sim._wine_used = false
	sim._ox_used = false
	Ledger.skill(sim, actor, QIAO)
	sim._advance_phase("play")
	return true


static func finish_extra(sim) -> bool:
	if not sim._hero_turn.get("b33_extra_live", false):
		return false
	sim._hero_turn.erase("b33_extra_live")
	sim._hero_turn.b33_extra_done = true
	sim._phase = "end"
	return true


static func _get_two(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var ids: Array[int] = []
	sim._frames.pop_back()
	for peer: int in Ledger.seats(sim, actor, false):
		var cards: Array = sim._players[peer].hand
		if not f.peers.has(peer) or cards.is_empty():
			continue
		var id := int(cards[sim._rng.pick(cards.size())])
		sim._take(peer, id)
		ids.append(id)
		sim._emit("skill_taken", {"actor": actor, "target": peer, "skill": QIAO, "amount": 1})
	if not ids.is_empty():
		sim._gain_hand_many(actor, ids, QIAO)
		_tag(sim, actor, ids)
		CV.after_gain(sim, actor, ids.size())


static func field_options(sim, skill: String, origin := -1) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for raw: Dictionary in Turn._field_moves(sim, skill):
		if origin >= 0 and int(raw.from) != origin:
			continue
		var op := raw.duplicate()
		op.field_card = int(raw.card)
		op.card = -1
		op.action = "mou_move_field"
		op.label = "%s：%s → %s" % [C.card_name(op.effective), sim._hero_profile(sim._players[int(op.from)].hero).name,
			sim._hero_profile(sim._players[int(op.target)].hero).name]
		opts.append(op)
	return opts


static func commit_field(sim, actor: int, op: Dictionary) -> void:
	var action := op.duplicate()
	action.card = int(op.field_card)
	Board._move_field(sim, actor, action)
	sim._native_observe_prediction(int(op.target), [int(op.field_card)])


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"shen_pairs":
			for key: String in SHEN_PAIRS:
				if not f.pairs.has(key):
					var op: Dictionary = sim._opt("shen_pair", -1, -1, key, SHEN)
					op.label = "跳过%s／%s" % [C.PHASE_LABEL[SHEN_PAIRS[key][0]], C.PHASE_LABEL[SHEN_PAIRS[key][1]]]
					opts.append(op)
			if not f.pairs.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"shen_strikes":
			if int(f.cursor) < f.pairs.size():
				var current := String(f.pairs[f.cursor])
				for peer: int in _shensu_peers(sim, actor, int(f.last)):
					for n: String in (["", "fire", "thunder"] if sim._pc_elemental_sha else [""]):
						var op: Dictionary = sim._opt("shen_sha", -1, peer, n, SHEN)
						op.label = "%s → %s%s" % [C.card_name("sha", n), sim._hero_profile(sim._players[peer].hero).name, "（不可响应）" if "play" in SHEN_PAIRS[current] else ""]
						opts.append(op)
				optional = false
			if opts.is_empty():
				sim._frames.pop_back()
				if f.overlap:
					Reaction._flip(sim, actor, SHEN)
				return
		"zi_offer":
			opts.append(Ledger.op(sim, f, "invoke"))
		"qb_cost":
			var costs := _qiaobian_costs(sim, actor)
			for id: int in costs:
				if not f.areas.has(costs[id]):
					opts.append(Ledger.op(sim, f, "select", id))
			if not f.picked.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"qb_phases":
			for phase: String in PHASE_CHOICES:
				if not f.leave.has(phase):
					var op: Dictionary = sim._opt("qb_skip", -1, -1, phase, QIAO)
					op.label = "跳过" + C.PHASE_LABEL[phase] + "阶段"
					opts.append(op)
			optional = false
		"qb_steal":
			if f.peers.size() < 2:
				for peer: int in Ledger.seats(sim, actor, false):
					if not f.peers.has(peer) and not sim._players[peer].hand.is_empty():
						opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			if not f.peers.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"qb_move":
			opts = field_options(sim, QIAO)
		"qb_benefit":
			opts.append(Ledger.op(sim, f, "invoke", -1, int(f.target)))
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if f.step == "qb_cost" and not sim._choice.is_empty():
		var cards: Array[Dictionary] = []
		for row: Dictionary in sim._players[actor].judgment:
			cards.append(sim._judgment_face(int(row.id), sim._pending_effect(row)))
		sim._choice.materials = cards


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"shen_pairs":
			if op.action == "shen_pair":
				f.pairs.append(String(op.effective))
			else:
				var phases: Array[String] = []
				for key: String in f.pairs:
					for phase: String in SHEN_PAIRS[key]:
						if not phases.has(phase):
							phases.append(phase)
				f.overlap = phases.size() != 2 * f.pairs.size()
				f.cursor = 0
				f.last = -1
				f.step = "shen_strikes"
				_add_skips(sim, phases, SHEN)
				Ledger.skill(sim, actor, SHEN)
		"shen_strikes":
			var blocked: bool = "play" in SHEN_PAIRS[f.pairs[int(f.cursor)]]
			f.last = int(op.target)
			f.cursor += 1
			sim._native_mougong_speed_sha(actor, int(op.target), String(op.effective), blocked)
		"zi_offer":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, ZI)
			sim._heal(actor, actor, ZI)
			sim._set_linked(actor, false, ZI)
			if sim._players[actor].get("hero_face_down", false):
				Reaction._flip(sim, actor, ZI)
		"qb_cost":
			if op.action == "select":
				var id := int(op.card)
				f.picked.append(id)
				f.areas.append(_qiaobian_costs(sim, actor)[id])
			else:
				f.step = "qb_phases"
		"qb_phases":
			f.leave.append(String(op.effective))
			if f.leave.size() == f.picked.size():
				sim._frames.pop_back()
				_add_skips(sim, f.leave, QIAO)
				Ledger.skill(sim, actor, QIAO)
				sim._native_move_begin()
				for i in f.picked.size():
					if f.areas[i] == "judge":
						sim._remove_judgment(actor, int(f.picked[i]), QIAO, actor)
					else:
						sim._discard_held(actor, int(f.picked[i]), QIAO)
				sim._native_move_end()
		"qb_steal":
			if op.action == "choose_peer":
				f.peers.append(int(op.target))
			else:
				_get_two(sim, f)
		"qb_move":
			var count: int = sim._owned_cards(actor).size()
			var recipient := int(op.target)
			commit_field(sim, actor, op)
			if recipient == actor:
				_tag(sim, actor, [int(op.field_card)])
			f.target = recipient
			if sim._present(recipient) and sim._owned_cards(actor).size() <= count:
				f.step = "qb_benefit"
			else:
				sim._frames.pop_back()
		"qb_benefit":
			sim._frames.pop_back()
			var ids: Array[int] = []
			sim._draw(int(f.target), 2, ids)
			if int(f.target) == actor:
				_tag(sim, actor, ids)
