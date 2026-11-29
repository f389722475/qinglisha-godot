extends RefCounted
## PC 4.6.1.0 孙鲁育 / 关银屏: MuMuNew, MeiBuNew, XueHen, HuXiao1587,
## WuJi1588. Separately scope turn restrictions and actual play-phase effects.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const FRAME := "pc_native_sp_phase"
const ASK := "pc_native_sp_phase_choice"
const PLAY := "pc_native_sp_phase_play"
const MU := "sp_mumu"
const MEI := "sp_meibu"
const ZHI := "sp_zhixi"
const XUE := "sp_xuehen"
const HU := "sp_huxiao"
const WUJI := "sp_wuji"
const USE_REPLIES := ["shan", "tao", "jiu", "wuxie"]


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _name(sim, actor: int) -> String:
	return String(sim._hero_profile(sim._players[actor].hero).name)


static func _start(sim, actor: int, skill: String, step_name: String, fields := {}) -> void:
	var row := {"source": actor, "target": -1, "effect": skill, "step": step_name}
	row.merge(fields, true)
	sim._new_frame(FRAME, row)


static func _op(sim, f: Dictionary, action: String, title: String, card := -1, peer := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, card, peer)
	row.label = title
	row.direct_material = card >= 0
	return row


static func _ask(sim, f: Dictionary, actor: int, rows: Array[Dictionary], hint: String, optional := false) -> void:
	if rows.is_empty():
		sim._frames.pop_back()
		return
	Ledger.ask(sim, f, actor, rows, optional, ASK)
	sim._choice.hint = hint


static func _gears(sim, actor: int) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for peer in Ledger.seats(sim, actor):
		for row: Dictionary in sim._zone_choices(peer, false, actor):
			if row.action != "hidden" and String(row.action).begins_with("remove_") and int(row.card) >= 0:
				var kind := String(C.definition(sim._cards[int(row.card)].type).kind)
				if kind in sim._equip_slots():
					var choice := row.duplicate()
					choice.target = peer
					choice.slot = String(row.action).trim_prefix("remove_")
					candidates.append(choice)
	return candidates


static func play_open(sim, actor: int) -> bool:
	var epoch := _epoch(sim)
	if int(sim._hero_turn.get("b76_open", -1)) != epoch:
		sim._hero_turn.b76_open = epoch
		sim._hero_turn.b76_mei_seen = []
		sim._hero_turn.b76_cards = 0
		sim._hero_turn.b76_end = false
		if sim._has_skill(actor, MU) and not _gears(sim, actor).is_empty():
			_start(sim, actor, MU, "mumu")
			return true
	for owner in Ledger.seats(sim, actor, false):
		if owner in sim._hero_turn.b76_mei_seen or not sim._has_skill(owner, MEI):
			continue
		sim._hero_turn.b76_mei_seen.append(owner)
		# 魅步 requires actual attack range, not legal SHA targets:
		# empty-hand Kongcheng or a prior Sha quota must not hide the trigger.
		if (sim._native_attack_contains(actor,owner,sim._distance(actor, owner) <= sim._attack_reach(actor, sim._equipment(actor, "weapon")))
				and not sim._native_sp_discard_cards(owner, Recon.he(sim, owner)).is_empty()):
			_start(sim, owner, MEI, "meibu", {"target": actor})
			return true
	return false


static func gained(sim, actor: int, skill: String, ownership_only: bool) -> bool:
	return skill == ZHI and not ownership_only and int(sim._players[actor].get("b76_zhixi", -1)) == sim._turn


static func sha_forbidden(sim, actor: int) -> bool:
	return actor >= 0 and int(sim._players[actor].get("b76_mumu", -1)) == sim._turn


static func distance_one(sim, actor: int, peer: int) -> bool:
	return actor == sim._active and peer in sim._hero_turn.get("b76_near_mei", [])


static func range_free(sim, actor: int) -> bool:
	return int(sim._players[actor].get("b76_hu_distance", -1)) == sim._turn


static func can_use(sim, actor: int) -> bool:
	if actor != sim._active or sim._phase != "play" or not sim._has_skill(actor, ZHI):
		return true
	return not sim._hero_turn.get("b76_end", false) and int(sim._hero_turn.get("b76_cards", 0)) < int(sim._players[actor].hp)


static func wants_end(sim, actor: int) -> bool:
	return bool(sim._hero_turn.get("b76_end", false)) and sim._has_skill(actor, ZHI)


static func observe_use(sim, kind: String, event: Dictionary) -> void:
	if kind != "use" and (kind != "respond" or event.get("card", "") not in USE_REPLIES):
		return
	if sim._phase != "play" or int(event.get("actor", -1)) != sim._active:
		return
	if sim._has_skill(sim._active, ZHI):
		sim._hero_turn.b76_cards = int(sim._hero_turn.get("b76_cards", 0)) + 1
		if Recon.category(String(event.get("card", ""))) == 1:
			sim._hero_turn.b76_end = true


static func _marks(sim, actor: int) -> Array:
	return sim._players[actor].get("b76_xue", [])


static func xue_marked(sim, actor: int, id: int) -> bool:
	return id in _marks(sim, actor) and id in sim._players[actor].hand


static func sha_free(sim, actor: int, id: int, form: String) -> bool:
	# Gear evaluates this after moving the material from hand to ordering.
	return form == XUE and id in _marks(sim, actor)


static func opt_allowed(sim, actor: int, op: Dictionary) -> bool:
	var materials: Array = op.get("materials", [int(op.card)] if int(op.card) >= 0 else [])
	for id: int in materials:
		if xue_marked(sim, actor, id) and (op.get("effective") != "sha" or op.get("skill") != XUE):
			return false
	return true


static func _upgrade_live(sim, actor: int) -> bool:
	return (actor == sim._active and sim._phase == "play"
		and int(sim._players[actor].get("b76_wu_epoch", -1)) == _epoch(sim))


static func mark_sha(sim, f: Dictionary, skill: String, cards: Array) -> void:
	var actor := int(f.source)
	if cards.size() == 1 and sha_free(sim, actor, int(cards[0]), skill):
		f.b76_xue_sha = true
		f.b76_wu_live = _upgrade_live(sim, actor)
		f.b76_xue_draw = f.b76_wu_live or bool(sim._players[actor].get("b76_xue_permanent", false))


static func mark_damage(sim, f: Dictionary, card: Dictionary) -> void:
	if (card.get("b76_xue_sha", false) and card.source == f.source and f.get("effect") == "sha"
			and f.get("material", -1) == card.get("material", -1)):
		f.b76_xue_hit = true


static func finish_card(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if f.get("b76_xue_draw", false) and sim._present(actor):
		var receipt: Array[int] = []
		sim._draw(actor, 1, receipt, XUE)
		if f.get("b76_wu_live", false):
			var p: Dictionary = sim._players[actor]
			p.b76_wu_gained = int(p.get("b76_wu_gained", 0)) + receipt.size()
			if int(p.b76_wu_gained) >= 2 and not p.get("b76_xue_permanent", false):
				p.b76_xue_permanent = true
				sim._emit("skill_upgrade", {"actor": actor, "skill": XUE, "level": 2, "source_skill": WUJI})


static func after_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	if f.get("b76_xue_hit", false) and not f.get("b76_xue_cleared", false) and source >= 0:
		f.b76_xue_cleared = true
		_marks(sim, source).clear()
	var actors: Array = [source, int(f.target)]
	for actor: int in actors:
		if actor < 0 or not sim._present(actor) or not sim._has_skill(actor, XUE):
			continue
		var p: Dictionary = sim._players[actor]
		if int(p.get("b76_xue_turn", -1)) == sim._turn:
			continue
		# The first actual damage event counts even at full health or if declined.
		p.b76_xue_turn = sim._turn
		var n := maxi(0, int(p.max_hp) - int(p.hp))
		if n > 0 and not p.hand.is_empty():
			_start(sim, actor, XUE, "xue_select", {"n": n, "sel": []})
			return true
	return false


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, HU) and int(p.get("b76_hu_epoch", -1)) != _epoch(sim):
		options.append(sim._opt(PLAY, -1, -1, HU, HU))
	if sim._has_skill(actor, WUJI) and not p.get("b76_wu_used", false):
		options.append(sim._opt(PLAY, -1, -1, WUJI, WUJI))


static func begin_play(sim, actor: int, skill: String) -> void:
	if skill == WUJI:
		var p: Dictionary = sim._players[actor]
		p.b76_wu_used = true
		p.b76_wu_epoch = _epoch(sim)
		p.b76_wu_gained = 0
		Ledger.skill(sim, actor, WUJI)
	else:
		_start(sim, actor, HU, "hu_menu")


static func project(sim, actor: int, state: Dictionary) -> void:
	if sha_forbidden(sim, actor):
		state.mu_no_sha = true
	if gained(sim, actor, ZHI, false):
		state.zhixi = true
	var faces: Array[Dictionary] = []
	for id: int in _marks(sim, actor):
		if id in sim._players[actor].hand:
			faces.append(sim._public_card(id))
	if not faces.is_empty():
		state.xuehen_faces = faces
	if sim._players[actor].get("b76_xue_permanent", false) or _upgrade_live(sim, actor):
		state.xuehen_level = 2


static func _face_label(sim, id: int) -> String:
	var card: Dictionary = sim._cards[id]
	return "%s · %s %d" % [C.definition(card.type).name, card.suit, card.rank]


static func _hu_targets(sim, actor: int) -> Array[int]:
	var n := int(sim._players[actor].hp)
	return Ledger.seats(sim, actor).filter(func(peer: int) -> bool: return int(sim._players[peer].hp) >= n)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var rows: Array[Dictionary] = []
	match String(f.step):
		"mumu":
			for choice in _gears(sim, actor):
				var id := int(choice.card)
				var peer := int(choice.target)
				var note := "%s的【%s】" % [_name(sim, peer), C.definition(sim._cards[id].type).name]
				var row := _op(sim, f, "sp_phase_mu_discard", "弃置" + note, id, peer)
				row.slot = choice.slot
				rows.append(row)
				if choice.slot == "armor":
					rows.append(_op(sim, f, "sp_phase_mu_take", "获得" + note, id, peer))
			_ask(sim, f, actor, rows, "穆穆", true)
		"meibu":
			for id: int in sim._native_sp_discard_cards(actor, Recon.he(sim, actor)):
				rows.append(_op(sim, f, "sp_phase_mei_cost", _face_label(sim, id), id))
			_ask(sim, f, actor, rows, "魅步：弃置一张牌，令%s获得止息" % _name(sim, int(f.target)), true)
		"xue_select":
			for id: int in sim._players[actor].hand:
				var selected: bool = id in f.sel
				if selected or f.sel.size() < int(f.n):
					var row := _op(sim, f, "sp_phase_xue_pick", ("✓ " if selected else "") + _face_label(sim, id), id)
					row.selected = selected
					rows.append(row)
			if not f.sel.is_empty():
				rows.append(_op(sim, f, "sp_phase_xue_show", "展示%d张手牌" % f.sel.size()))
			_ask(sim, f, actor, rows, "雪恨：至多展示%d张牌" % int(f.n), true)
		"hu_menu":
			rows.append(_op(sim, f, "sp_phase_hu_distance", "本回合使用牌无距离限制"))
			for peer in _hu_targets(sim, actor):
				rows.append(_op(sim, f, "sp_phase_hu_damage", "对%s造成1点火焰伤害" % _name(sim, peer), -1, peer))
			if not _hu_targets(sim, actor).is_empty():
				for id: int in sim._native_sp_discard_cards(actor, Recon.he(sim, actor)):
					if C.is_red(Wu.suit(sim, actor, id)):
						rows.append(_op(sim, f, "sp_phase_hu_cost", "背水：" + _face_label(sim, id), id))
			_ask(sim, f, actor, rows, "虎啸", true)
		"hu_both":
			for peer in _hu_targets(sim, actor):
				rows.append(_op(sim, f, "sp_phase_hu_both", _name(sim, peer), -1, peer))
			_ask(sim, f, actor, rows, "虎啸·背水：选择火焰伤害目标", true)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var peer := int(op.target)
	var p: Dictionary = sim._players[actor]
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_phase_mu_discard":
			Ledger.skill(sim, actor, MU)
			sim._discard_equipment(peer, String(op.slot), MU, false, actor)
			sim._frames.pop_back()
		"sp_phase_mu_take":
			Ledger.skill(sim, actor, MU)
			var taken: int = sim._snatch_card(actor, peer, {"card": id, "action": "remove_armor"}, MU)
			if taken >= 0:
				p.b76_mumu = sim._turn
			sim._frames.pop_back()
		"sp_phase_mei_cost":
			var face: Dictionary = sim._cards[id]
			var slow: bool = face.type != "sha" and not (Recon.category(face.type) == 1 and not C.is_red(Wu.suit(sim, actor, id)))
			Ledger.skill(sim, actor, MEI)
			sim._discard_held(actor, id, MEI)
			sim._players[int(f.target)].b76_zhixi = sim._turn
			if slow:
				var targets: Array = sim._hero_turn.get("b76_near_mei", [])
				if actor not in targets:
					targets.append(actor)
				sim._hero_turn.b76_near_mei = targets
			sim._frames.pop_back()
		"sp_phase_xue_pick":
			if id in f.sel:
				f.sel.erase(id)
			else:
				f.sel.append(id)
		"sp_phase_xue_show":
			Ledger.skill(sim, actor, XUE)
			var marks := _marks(sim, actor)
			for card: int in f.sel:
				if card not in marks:
					marks.append(card)
			p.b76_xue = marks
			sim._emit("hand_revealed", {"actor": actor, "skill": XUE,
				"materials": f.sel.map(func(card: int) -> Dictionary: return sim._public_card(card)), "amount": f.sel.size()})
			sim._frames.pop_back()
		"sp_phase_hu_cost":
			f.cost = id
			f.step = "hu_both"
		"sp_phase_hu_distance", "sp_phase_hu_damage", "sp_phase_hu_both":
			Ledger.skill(sim, actor, HU)
			p.b76_hu_epoch = _epoch(sim)
			if op.action == "sp_phase_hu_both":
				sim._discard_held(actor, int(f.cost), HU)
			if op.action != "sp_phase_hu_damage":
				p.b76_hu_distance = sim._turn
			sim._frames.pop_back()
			if peer >= 0:
				sim._new_frame("damage", {"source": actor, "target": peer, "material": -1, "effect": HU,
					"amount": 1, "nature": "fire"})
