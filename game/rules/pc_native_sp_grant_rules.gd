extends RefCounted
## Native TuNan / BiJing, AoCai / DuWu (1314/1315, 221/222).
## Temporary deck picks stay in ordering, not an invented gain to hand.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Loss := preload("res://rules/pc_card_variant_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_native_sp_grant"
const ASK := "pc_native_sp_grant_choice"
const PLAY := "pc_native_sp_grant_play"
const AO_ACTION := "sp_grant_read"
const TU := "sp_tunan"
const BI := "sp_bijing"
const AO := "sp_aocai"
const DU := "sp_duwu"


static func _name(sim, actor: int) -> String:
	return String(sim._hero_profile(sim._players[actor].hero).name)


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _new(sim, actor: int, skill: String, phase: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": skill, "step": phase}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, target := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, target)
	op.label = label
	op.direct_material = id >= 0
	return op


static func _faces(sim, ids: Array) -> Array[Dictionary]:
	var faces: Array[Dictionary] = []
	for id: int in ids:
		faces.append(sim._public_card(id))
	return faces


static func _ask(sim, f: Dictionary, seat: int, rows: Array[Dictionary], hint: String, optional := false) -> void:
	Ledger.ask(sim, f, seat, rows, optional, ASK)
	sim._choice.hint = hint


static func _take_top(sim, n: int) -> Array[int]:
	var result: Array[int] = []
	for i in n:
		var id: int = sim._pop_draw()
		if id < 0:
			break
		sim._ordering.append(id)
		result.append(id)
	return result


static func _end(sim, f: Dictionary, used_id := -1) -> void:
	var top: Array = f.get("top", [])
	for i in range(top.size() - 1, -1, -1):
		var id := int(top[i])
		if id != used_id and id in sim._ordering:
			sim._ordering.erase(id)
			sim._deck.push_front(id)
	sim._frames.pop_back()


static func _attack_reach(sim, actor: int, peer: int) -> bool:
	return sim._native_attack_contains(actor,peer,sim._distance(actor, peer) <= sim._attack_reach(actor, sim._equipment(actor, "weapon")))


static func _du_targets(sim, actor: int) -> Array[int]:
	var n: int = sim._native_sp_discard_cards(actor, Ledger.he(sim, actor)).size()
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return maxi(1, int(sim._players[peer].hp)) <= n and _attack_reach(sim, actor, peer))


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	if (sim._has_skill(actor, TU) and int(p.get("b78_tu", -1)) != _epoch(sim)
			and sim._deck.size() + sim._discard.size() > 0 and not Ledger.seats(sim, actor, false).is_empty()):
		options.append(sim._opt(PLAY, -1, -1, TU, TU))
	if sim._has_skill(actor, DU) and int(p.get("b78_du_stop", -1)) != sim._turn and not _du_targets(sim, actor).is_empty():
		options.append(sim._opt(PLAY, -1, -1, DU, DU))


static func begin_play(sim, actor: int, key: String) -> void:
	_new(sim, actor, key, "tu_peer" if key == TU else "du_peer")


static func note_dying(sim, f: Dictionary, actor: int, victim: int) -> void:
	if actor >= 0 and int(f.get("b78_victim", -1)) == victim:
		f.b78_du_penalty = true
		sim._players[actor].b78_du_stop = sim._turn


static func after_damage(sim, f: Dictionary) -> bool:
	if not f.get("b78_du_penalty", false):
		return false
	f.b78_du_penalty = false
	var actor := int(f.source)
	if sim._present(actor):
		f.step = "native_v3_after"
		Loss.lose_hp(sim, actor, 1, DU)
		return true
	return false


static func _bi_marks(sim, actor: int) -> Array:
	return sim._players[actor].get("b78_bi", [])


static func bijing_marked(sim, actor: int, id: int) -> bool:
	return id in _bi_marks(sim, actor)


static func note_loss(sim, actor: int, ids: Array) -> void:
	var marks := _bi_marks(sim, actor)
	if marks.is_empty():
		return
	var n := 0
	for id: int in ids:
		if id in marks:
			marks.erase(id)
			n += 1
	if (n > 0 and sim._active != actor and sim._phase not in ["discard", "end", "finished"]
			and sim._present(sim._active) and sim._has_skill(actor, BI)):
		sim._hero_turn.b78_bi_due = int(sim._hero_turn.get("b78_bi_due", 0)) + n


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or sim._hero_turn.get("b78_bi_prepared", false):
		return false
	sim._hero_turn.b78_bi_prepared = true
	if not sim._has_skill(actor, BI):
		return false
	var held: Array = _bi_marks(sim, actor).filter(func(id: int) -> bool: return id in sim._players[actor].hand)
	if held.is_empty():
		return false
	sim._native_move_begin()
	for id: int in held:
		sim._discard_held(actor, id, BI)
	sim._native_move_end()
	return true


static func end_tail(sim, actor: int) -> bool:
	if not sim._present(actor) or sim._hero_turn.get("b78_bi_ended", false) or not sim._has_skill(actor, BI):
		return false
	sim._hero_turn.b78_bi_ended = true
	var hand: Array = sim._players[actor].hand.filter(func(id: int) -> bool: return id not in _bi_marks(sim, actor))
	if hand.is_empty():
		return false
	_new(sim, actor, BI, "bi_mark", {"hand": hand})
	return true


static func discard_open(sim, actor: int) -> bool:
	var n := int(sim._hero_turn.get("b78_bi_due", 0))
	if n <= 0 or not sim._present(actor):
		return false
	sim._hero_turn.b78_bi_due = 0
	_new(sim, actor, BI, "bi_pay", {"n": n * 2})
	return true


static func project(sim, actor: int, viewer: int, state: Dictionary) -> void:
	if int(sim._players[actor].get("b78_du_stop", -1)) == sim._turn:
		state.duwu_disabled = true
	if not _bi_marks(sim, actor).is_empty():
		state.bijing_count = _bi_marks(sim, actor).size()
		if viewer == actor:
			state.bijing_faces = _faces(sim, _bi_marks(sim, actor))


static func append_ao(sim, options: Array[Dictionary], actor: int, effect: String, using_card: bool, colors: Array,
		peer := -1, reply_action := "respond") -> void:
	if (actor == sim._active or not sim._has_skill(actor, AO) or not sim._present(actor)
			or effect not in ["sha", "shan", "tao", "jiu"] or sim._deck.size() + sim._discard.size() == 0):
		return
	if using_card and sim._native_no_more_uses(actor):
		return
	if effect == "sha" and reply_action == "use_sha" and sim._native_sha_forbidden(actor):
		return
	var op: Dictionary = sim._opt(AO_ACTION, -1, peer, effect, AO)
	op.colors = colors
	op.reply_action = reply_action
	op.label = "傲才 · 观看牌堆顶两张牌"
	options.append(op)


static func begin_ao(sim, actor: int, op: Dictionary, previous: Dictionary) -> void:
	_new(sim, actor, AO, "ao_read", {"top": _take_top(sim, 2), "reply": op.duplicate(), "previous": previous})


static func _resume_ao(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var previous: Dictionary = f.previous
	var rows: Array[Dictionary] = []
	for op: Dictionary in previous.options:
		if op.action != AO_ACTION:
			rows.append(op)
	_end(sim, f)
	Ledger.skill(sim, actor, AO)
	sim._open(String(previous.kind), actor, rows, sim._frames.back())
	for key in ["source", "target", "effect", "negated", "remaining", "nature"]:
		if previous.has(key):
			sim._choice[key] = previous[key]


static func _card_choices(sim, f: Dictionary, ids: Array, action: String) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	for id: int in ids:
		var card: Dictionary = sim._cards[id]
		choices.append(_op(sim, f, action, "%s · %s %d" % [C.definition(card.type).name, card.suit, card.rank], id))
	return choices


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		_end(sim, f)
		return
	var rows: Array[Dictionary] = []
	match String(f.step):
		"tu_peer", "du_peer":
			var peers := _du_targets(sim, actor) if f.effect == DU else Ledger.seats(sim, actor, false)
			for peer in peers:
				var label := _name(sim, peer)
				if f.effect == DU:
					label += "（弃%d张）" % maxi(1, int(sim._players[peer].hp))
				rows.append(_op(sim, f, "sp_grant_peer", label, -1, peer))
			_ask(sim, f, actor, rows, "图南：让一名其他角色观看顶牌" if f.effect == TU else "黩武：选择攻击范围内的其他角色", true)
		"tu_use":
			var peer := int(f.target)
			if not sim._present(peer) or f.top.is_empty():
				_end(sim, f)
				return
			var id := int(f.top[0])
			for op: Dictionary in sim._play_options(peer, -1, "", id, true):
				op.action = "sp_grant_printed"
				op.direct_material = true
				op.label = "使用【%s】" % C.definition(op.effective).name
				var names: Array[String] = []
				for target: int in op.get("targets", [int(op.target)]):
					if target >= 0 and target != peer:
						names.append(_name(sim, target))
				if op.has("collateral_victim"):
					names.append(_name(sim, int(op.collateral_victim)))
				if not names.is_empty():
					op.label += " → " + "、".join(names)
				rows.append(op)
			if not sim._native_sha_forbidden(peer) and not sim._native_no_more_uses(peer):
				for target in Ledger.seats(sim, peer, false):
					if sim._sha_in_range(peer, target, sim._equipment(peer, "weapon")):
						rows.append(_op(sim, f, "sp_grant_as_sha", "当普通【杀】 → " + _name(sim, target), id, target))
			if rows.is_empty():
				rows.append(_op(sim, f, "sp_grant_done", "没有合法的用牌目标"))
			_ask(sim, f, peer, rows, "图南：所示牌仅你可见")
			sim._choice.materials = _faces(sim, f.top)
		"du_cost":
			var all: Array[int] = sim._native_sp_discard_cards(actor, Ledger.he(sim, actor))
			for op: Dictionary in _card_choices(sim, f, all, "sp_grant_du_pick"):
				var chosen: bool = int(op.card) in f.paid
				if chosen or f.paid.size() < int(f.n):
					op.selected = chosen
					if chosen:
						op.label = "✓ " + String(op.label)
					rows.append(op)
			if f.paid.size() == int(f.n):
				rows.append(_op(sim, f, "sp_grant_du_hit", "弃置所选牌并造成伤害", -1, int(f.target)))
			_ask(sim, f, actor, rows, "黩武：弃置%d张牌" % int(f.n), true)
		"bi_mark":
			_ask(sim, f, actor, _card_choices(sim, f, f.hand, "sp_grant_bi_mark"), "选1张手牌标记为“闭境”", true)
		"bi_pay":
			var ids: Array[int] = sim._native_sp_discard_cards(actor, Ledger.he(sim, actor))
			if ids.is_empty() or int(f.n) <= 0:
				_end(sim, f)
				return
			_ask(sim, f, actor, _card_choices(sim, f, ids, "sp_grant_bi_throw"), "闭境：仍须弃置%d张牌" % int(f.n))
		"ao_read":
			var usable: Array[int] = []
			for id: int in f.top:
				if String(sim._cards[id].type) == String(f.reply.effective) and sim._native_reply_materials(actor, [id], f.reply.colors):
					usable.append(id)
			rows = _card_choices(sim, f, usable, "sp_grant_ao_use")
			rows.append(_op(sim, f, "sp_grant_ao_return", "放回并返回响应" if not usable.is_empty() else "没有可响应的牌"))
			_ask(sim, f, actor, rows, "傲才：牌堆顶仅向你显示")
			sim._choice.materials = _faces(sim, f.top)


# BiJing:45–46, 70–83, 90–104: only own hand, exactly one card;
# a draft click does not dispatch this spell. Keep the existing choices for AI/replay.
static func bijing_edit(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.effect != BI or f.step != "bi_mark" or d.get("stage") != "bi_mark":
		return {}
	return MaterialEdit.make(MaterialEdit.cards(d, "sp_grant_bi_mark"), 1, 1)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var peer := int(op.target)
	match String(op.action):
		"pass", "sp_grant_done":
			_end(sim, f)
		"sp_grant_peer":
			f.target = peer
			if f.effect == TU:
				sim._players[actor].b78_tu = _epoch(sim)
				Ledger.skill(sim, actor, TU)
				f.top = _take_top(sim, 1)
				f.step = "tu_use"
			else:
				f.paid = []
				f.n = maxi(1, int(sim._players[peer].hp))
				f.step = "du_cost"
		"sp_grant_printed":
			_end(sim, f, id)
			sim._play_card(actor, peer, id, String(op.effective), String(op.skill),
				int(op.get("collateral_victim", -1)), false, op.get("targets", []), false, true, true)
		"sp_grant_as_sha":
			_end(sim, f, id)
			Gear.begin_sha(sim, actor, peer, [id], TU, false, [], true)
		"sp_grant_du_pick":
			if id in f.paid:
				f.paid.erase(id)
			else:
				f.paid.append(id)
		"sp_grant_du_hit":
			Ledger.skill(sim, actor, DU)
			sim._native_move_begin()
			for card: int in f.paid:
				sim._discard_held(actor, card, DU)
			sim._native_move_end()
			_end(sim, f)
			if sim._present(peer):
				sim._new_frame("damage", {"source": actor, "target": peer, "effect": DU, "material": -1, "amount": 1, "b78_victim": peer})
		"sp_grant_bi_mark", MaterialEdit.COMMIT:
			if op.action == MaterialEdit.COMMIT:
				id = int(op.materials[0])
			var marks := _bi_marks(sim, actor)
			marks.append(id)
			sim._players[actor].b78_bi = marks
			Ledger.skill(sim, actor, BI)
			sim._emit("skill_mark", {"actor": actor, "skill": BI, "amount": marks.size()})
			_end(sim, f)
		"sp_grant_bi_throw":
			f.n -= 1
			sim._discard_held(actor, id, BI)
		"sp_grant_ao_return":
			_resume_ao(sim, f)
		"sp_grant_ao_use":
			var prior: Dictionary = f.previous
			var reply: Dictionary = sim._opt(String(f.reply.reply_action), id, int(f.reply.target), String(f.reply.effective), AO)
			_end(sim, f, id)
			sim._apply(String(prior.kind), actor, reply)
