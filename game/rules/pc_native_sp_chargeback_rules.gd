extends RefCounted
## PC 4.6.1.0 QuCheng/QiangYong, JieZhu/HuanShi_1571/JianLv.
## Count uses separately from consumed Sha quota, and qualify discards
## using the movement batch rather than each material entering discard.

const C := preload("res://content/identity_catalog.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const Phase := preload("res://rules/pc_native_sp_phase_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const Meter := preload("res://rules/pc_native_batch04_choices.gd")
const FRAME := "pc_native_sp_chargeback"
const ASK := "pc_native_sp_chargeback_choice"
const PLAY := "pc_native_sp_chargeback_play"
const QU := "sp_qucheng"
const QIANG := "sp_qiangyong"
const JIE := "sp_jiezhu"
const HUAN := "sp_huanshi_1571"
const JIAN := "sp_jianlv"
const HUAN_EDIT := "pc_huanshi_wine_edit"
const HUAN_RECAST := "pc_huanshi_wine_recast"


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _start(sim, actor: int, key: String, stage: String, extras := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage}
	f.merge(extras, true)
	sim._new_frame(FRAME, f)


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, peer := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, id, peer)
	row.label = label
	row.direct_material = id >= 0
	return row


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], hint: String, optional := false) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func near(sim, seat: int) -> Array[int]:
	var out: Array[int] = []
	for direction: int in [-1, 1]:
		for n in range(1, sim._seat_count):
			var peer: int = sim._seat_offset(seat, posmod(n * direction, sim._seat_count))
			if sim._present(peer):
				if peer not in out:
					out.append(peer)
				break
	return out


static func allows(sim, actor: int, peer: int, effect: String) -> bool:
	if actor < 0 or effect != "sha" or not sim._has_skill(actor, QU):
		return true
	var route: Array = sim._v5_state.get("b81_qu_check", [])
	return (route == [actor, peer]) or peer in near(sim, actor)


static func unlimited_range(sim, actor: int) -> bool:
	return sim._has_skill(actor, QU)


static func wine_allowed(sim, actor: int) -> bool:
	return (not sim._has_skill(actor, HUAN) or int(sim._players[actor].hp) <= 0
		or (sim._native_090_skill_cast_rules() and sim._players[actor].get("b81_mission", false)))


static func _qu_next(sim, actor: int, at: int) -> Array[int]:
	var out: Array[int] = []
	for peer in near(sim, at):
		if peer == actor:
			continue
		sim._v5_state.b81_qu_check = [actor, peer]
		var eligible: bool = sim._sha_in_range(actor, peer, sim._equipment(actor, "weapon"), false, false, true)
		sim._v5_state.erase("b81_qu_check")
		if eligible:
			out.append(peer)
	return out


static func observe(sim, kind: String, event: Dictionary) -> void:
	var actor := int(event.get("actor", -1))
	if (sim._native_090_skill_cast_rules() and actor >= 0 and actor < sim._players.size()
			and (kind == "death" or (kind == "skill" and event.get("skill", "") in [JIE, HUAN, JIAN]))):
		var caller: Dictionary = sim._players[actor]
		if caller.hero == "pc_hero_890":
			# Event-time, not the final seat form after all events are dispatched.
			event.native_voice_form = int(caller.get("b81_mission", false))
	if kind == "death" and not sim._frames.is_empty():
		var frame: Dictionary = sim._frames.back()
		if (frame.kind == "damage" and frame.get("b81_jian_primary", false)
			and int(frame.target) == int(event.actor) and int(frame.source) == int(event.source)):
			frame.b81_jian_kill = true
	if kind != "use" or event.get("card", "") != "sha":
		return
	if actor < 0 or not sim._present(actor):
		return
	var p: Dictionary = sim._players[actor]
	if int(p.get("b81_sha_turn", -1)) != sim._turn:
		p.b81_sha_turn = sim._turn
		p.b81_sha_count = 0
	p.b81_sha_count += 1
	if p.b81_sha_count != 1 or not sim._has_skill(actor, HUAN) or sim._frames.is_empty():
		return
	if sim._native_090_skill_cast_rules() and p.get("b81_mission", false):
		# CharacterData[890].SpellUsage specifies first-Sha bonus BEFORE
		# mission completion. Leave replay behavior of old rooms intact.
		return
	var f: Dictionary = sim._frames.back()
	if f.kind == "card" and f.source == actor and f.effect == "sha":
		f.b81_huan_bonus = true


static func decorate_damage(f: Dictionary, card: Dictionary) -> void:
	if (f.source != card.source or f.effect != card.effect or not card.has("sha_targets")
			or int(f.get("material", -1)) != int(card.get("material", -1))):
		return
	f.b81_origin_card = int(card.id)
	if card.get("b81_huan_bonus", false):
		f.amount = int(f.get("amount", 1)) + 1


static func committed(sim, f: Dictionary) -> void:
	if not f.has("b81_origin_card"):
		return
	for row: Dictionary in sim._frames:
		if int(row.id) == int(f.b81_origin_card):
			var marks: Array = row.get("b81_hits", [])
			if int(f.target) not in marks:
				marks.append(int(f.target))
			row.b81_hits = marks
			return


static func before_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var peer := int(f.target)
	if (not f.has("b81_origin_card") or f.has("chain_from") or f.get("b81_qiang_seen", false) or actor < 0
			or int(f.get("b80_jie_points", 0)) <= 0 or not sim._present(actor)
			or not sim._present(peer) or not sim._has_skill(actor, QIANG)):
		return false
	f.b81_qiang_seen = true
	var source: Dictionary = sim._players[actor]
	var n := int(source.get("b81_sha_count", 0)) if int(source.get("b81_sha_turn", -1)) == sim._turn else 0
	if n <= 0:
		return false
	_start(sim, actor, QIANG, "qiang_strip", {"target": peer, "n": n})
	Ledger.skill(sim, actor, QIANG)
	return true


static func _occupied_sizes(sim, actor: int) -> Array[int]:
	var counts: Array[int] = []
	for peer in Ledger.seats(sim, actor, false):
		var size: int = sim._players[peer].hand.size()
		if size not in counts:
			counts.append(size)
	return counts


static func _down(sim, actor: int) -> int:
	var held: int = sim._players[actor].hand.size()
	var counts := _occupied_sizes(sim, actor)
	for n in range(held - 1, -1, -1):
		if n not in counts:
			return held - n
	return -1


static func _up(sim, actor: int) -> int:
	var held: int = sim._players[actor].hand.size()
	var counts := _occupied_sizes(sim, actor)
	var chosen := held + 1
	while chosen in counts:
		chosen += 1
	return chosen - held


static func _valid_sha_targets(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return sim._sha_in_range(actor, peer, sim._equipment(actor, "weapon"), false, false, true))


static func _jiezhu_legal(sim, actor: int, n: int) -> bool:
	if n <= 0 or sim._native_sha_forbidden(actor) or sim._native_no_more_uses(actor):
		return false
	if sim._native_sp_discard_cards(actor, sim._players[actor].hand).size() < n:
		return false
	var weapon: String = sim._equipment(actor, "weapon")
	return _valid_sha_targets(sim, actor).any(func(peer: int) -> bool: return sim._native_free_sha(actor, peer, weapon))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, JIE) and int(p.get("b81_jie_turn", -1)) != sim._turn and _jiezhu_legal(sim, actor, _down(sim, actor)):
		opts.append(sim._opt(PLAY, -1, -1, JIE, JIE))
	if sim._native_090_skill_cast_rules():
		var wines := _wine_materials(sim, actor)
		if not wines.is_empty():
			# This is a rail affordance, never an authority receipt by itself.
			opts.append(sim._opt(HUAN_EDIT, -1, -1, HUAN, HUAN))
	elif not wine_allowed(sim, actor):
		for id: int in p.hand:
			if sim._cards[id].type == "jiu":
				opts.append(sim._opt("recast", id, -1, "jiu", HUAN))


static func _wine_materials(sim, actor: int) -> Array[int]:
	var ids: Array[int] = []
	if sim._phase != "play" or actor != sim._active or not sim._has_skill(actor, HUAN):
		return ids
	if int(sim._players[actor].get("b81_huan_recast_epoch", -1)) == Meter.epoch(sim):
		return ids
	for id: int in sim._players[actor].hand:
		if sim._cards[id].type == "jiu":
			ids.append(id)
	return ids


static func huan_recast_edit(sim, actor: int, d: Dictionary) -> Dictionary:
	if (d.get("kind") != "play" or int(d.get("actor", -1)) != actor
		or not d.options.any(func(op: Dictionary) -> bool:
			return op.action == HUAN_EDIT and op.skill == HUAN)):
		return {}
	var cards := _wine_materials(sim, actor)
	var choice := MaterialEdit.make(cards, 1, cards.size())
	if not choice.is_empty():
		choice.hint = "你可以发动还施，重铸酒"
	return choice


static func huan_recast(sim, actor: int, cards: Array) -> void:
	sim._players[actor].b81_huan_recast_epoch = Meter.epoch(sim)
	Ledger.skill(sim, actor, HUAN)
	sim._native_move_begin()
	for card: int in cards:
		sim._discard_held(actor, card, "recast")
	sim._native_move_end()
	sim._draw(actor, cards.size())


static func begin_play(sim, actor: int) -> void:
	_start(sim, actor, JIE, "jie_cost", {"n": _down(sim, actor), "cards": [], "targets": []})


static func after_damage(sim, f: Dictionary) -> bool:
	if not f.get("b81_huan_seen", false):
		f.b81_huan_seen = true
		var peers := [int(f.source)]
		if int(f.target) not in peers:
			peers.append(int(f.target))
		for actor: int in peers:
			if (actor < 0 or not sim._present(actor) or not sim._has_skill(actor, HUAN) or sim._players[actor].get("b81_mission", false)
					or int(f.get("amount", 1)) != int(sim._players[actor].hp)):
				continue
			var p: Dictionary = sim._players[actor]
			p.b81_mission = true
			var skills: Array = p.get("hero_gained", [])
			if JIAN not in skills:
				skills.append(JIAN)
				p.hero_gained = skills
			sim._emit("mission", {"actor": actor, "skill": HUAN, "complete": true, "gained": JIAN})
	if f.get("b81_jian_kill", false):
		f.b81_jian_kill = false
		var actor := int(f.source)
		if sim._present(actor):
			_start(sim, actor, JIAN, "jian_reward")
			return true
	return false


static func after_card(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if (f.effect != "sha" or not sim._present(actor) or not f.has("sha_targets")
			or f.get("b81_post_seen", false)):
		return false
	f.b81_post_seen = true
	var targets: Array = f.sha_targets
	var hits: Array = f.get("b81_hits", [])
	# No hit means no actual committed Sha damage; a dodge or prevention
	# cannot accidentally satisfy JieZhu's all-target check.
	if int(f.get("b81_jiezhu", -1)) == targets.size() and targets.all(func(peer: int) -> bool: return peer in hits):
		f.b81_jie_reward = true
	if (targets.size() != 1 or not hits.is_empty() or f.get("b81_qu_chain", false)
			or not sim._has_skill(actor, QU)):
		return false
	var neighbors := near(sim, int(targets[0]))
	if not neighbors.any(func(peer: int) -> bool: return peer != actor):
		return false
	if f.get("b81_counted", false) and actor == sim._active:
		sim._sha_used = maxi(0, sim._sha_used - 1)
		f.b81_counted = false
	if not Phase.can_use(sim, actor) or sim._native_no_more_uses(actor) or sim._native_sha_forbidden(actor):
		return false
	var legal := _qu_next(sim, actor, int(targets[0]))
	if legal.is_empty():
		return false
	f.b81_qu_follow = true
	_start(sim, actor, QU, "qu_target", {"peers": legal, "target": targets[0]})
	return true


static func after_cleanup(sim, f: Dictionary) -> void:
	if f.get("b81_jie_reward", false) and sim._present(int(f.source)):
		Recon.draw(sim, int(f.source), _up(sim, int(f.source)), JIE)


static func move_begin(sim) -> void:
	var stack: Array = sim._v5_state.get("b81_discard_stack", [])
	stack.append({})
	sim._v5_state.b81_discard_stack = stack


static func _queue_jian(sim, actor: int, n: int) -> void:
	if n < int(sim._players[actor].get("b81_jian_count", 0)) + 1:
		return
	var q: Array = sim._v5_state.get("b81_jian_queue", [])
	q.append({"owner": actor, "amount": n})
	sim._v5_state.b81_jian_queue = q


static func move_end(sim) -> void:
	var stack: Array = sim._v5_state.get("b81_discard_stack", [])
	if stack.is_empty():
		return
	var count: Dictionary = stack.pop_back()
	for actor: int in count:
		_queue_jian(sim, actor, int(count[actor]))


static func discarded(sim, owner: int, reason: String, discarder: int) -> void:
	var actor := owner if discarder < 0 else discarder
	if (not sim._present(actor) or not sim._has_skill(actor, JIAN) or reason in ["death", "recast", "possession", "replace"]):
		return
	if actor == sim._active and owner == actor and reason == "limit" and sim._phase == "discard":
		sim._hero_turn.b81_limit_jian = int(sim._hero_turn.get("b81_limit_jian", 0)) + 1
		return
	var stack: Array = sim._v5_state.get("b81_discard_stack", [])
	if stack.is_empty():
		_queue_jian(sim, actor, 1)
	else:
		var top: Dictionary = stack.back()
		top[actor] = int(top.get(actor, 0)) + 1


static func finish_limit(sim, actor: int) -> bool:
	var n := int(sim._hero_turn.get("b81_limit_jian", 0))
	if n <= 0:
		return false
	sim._hero_turn.erase("b81_limit_jian")
	_queue_jian(sim, actor, n)
	return flush(sim)


static func flush(sim) -> bool:
	var q: Array = sim._v5_state.get("b81_jian_queue", [])
	if not sim._frames.is_empty() and sim._frames.back().kind == FRAME:
		return false
	while not q.is_empty():
		var f: Dictionary = q.pop_front()
		var actor := int(f.owner)
		if (sim._present(actor) and sim._has_skill(actor, JIAN) and not Ledger.seats(sim, actor, false).is_empty()
				and int(f.amount) >= int(sim._players[actor].get("b81_jian_count", 0)) + 1):
			_start(sim, actor, JIAN, "jian_target")
			return true
	return false


static func project(sim, actor: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if sim._native_090_skill_cast_rules() and sim._has_skill(actor, HUAN):
		# Native [1] mission status and [6] face/name switching are separate
		# inputs. Only our stock evidence ties them at the same success point.
		state.pc_huanshi_mission = 1 if p.get("b81_mission", false) else 0
	if p.get("b81_mission", false):
		state.huanshi_success = true
		state.jianlv_required = int(p.get("b81_jian_count", 0)) + 1
		if sim._native_090_skill_cast_rules() and p.hero == "pc_hero_890" and sim._has_skill(actor, HUAN):
			# Stock local success gives the runtime presentation of the native
			# 1571 change slot. Hero identity and selected skin remain unchanged.
			state.pc_huanshi_form = 1
			state.pc_huanshi_name = "施绩"


static func _card(sim, f: Dictionary, action: String, id: int) -> Dictionary:
	var face: Dictionary = sim._cards[id]
	return _op(sim, f, action, "%s · %s %d" % [C.card_name(String(face.type)), face.suit, face.rank], id)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var rows: Array[Dictionary] = []
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	match String(f.step):
		"qiang_strip":
			var source: Dictionary = sim._frames[-2]
			if int(f.n) > 0 and sim._present(peer):
				for zone: Dictionary in sim._zone_choices(peer, false, actor):
					var label := "暗手牌" if zone.action == "hidden" else C.card_name(String(sim._cards[int(zone.card)].type))
					var row := _op(sim, f, "sp_charge_qi_discard", label, int(zone.card), peer)
					row.zone = zone
					rows.append(row)
			if rows.is_empty():
				if sim._present(peer) and sim._players[peer].hand.is_empty():
					source.b80_jie_points = int(source.b80_jie_points) + 1
				sim._frames.pop_back()
			else:
				_ask(sim, f, actor, rows, "羌勇：还须弃置目标%d张牌" % int(f.n))
		"qu_target":
			for target: int in f.peers:
				rows.append(_op(sim, f, "sp_charge_qu_hit", _name(sim, target), -1, target))
			_ask(sim, f, actor, rows, "驱乘：向原目标相邻的角色补一张普通杀")
		"jie_cost":
			for id: int in sim._native_sp_discard_cards(actor, sim._players[actor].hand):
				var selected: bool = id in f.cards
				if selected or f.cards.size() < int(f.n):
					var row := _card(sim, f, "sp_charge_jie_card", id)
					row.selected = selected
					if selected:
						row.label = "✓ " + String(row.label)
					rows.append(row)
			if f.cards.size() == int(f.n):
				rows.append(_op(sim, f, "sp_charge_jie_aim", "选择目标"))
			_ask(sim, f, actor, rows, "竭逐：弃%d张牌至最近的唯一手牌数" % int(f.n), true)
		"jie_aim":
			var weapon: String = sim._equipment(actor, "weapon")
			for target in _valid_sha_targets(sim, actor):
				if not sim._native_free_sha(actor, target, weapon):
					continue
				var selected: bool = target in f.targets
				if selected or f.targets.size() < int(f.n):
					var row := _op(sim, f, "sp_charge_jie_pick", ("✓ " if selected else "") + _name(sim, target), -1, target)
					row.selected = selected
					rows.append(row)
			if not f.targets.is_empty():
				rows.append(_op(sim, f, "sp_charge_jie_use", "弃牌并对所选目标使用杀"))
			_ask(sim, f, actor, rows, "竭逐：选择至多%d个目标" % int(f.n), true)
		"jian_target", "jian_second":
			for target in Ledger.seats(sim, actor, false):
				rows.append(_op(sim, f, "sp_charge_jian_hit", _name(sim, target), -1, target))
			_ask(sim, f, actor, rows, "兼虑：对一名其他角色造成1点伤害", f.step == "jian_target")
		"jian_reward":
			rows.append(_op(sim, f, "sp_charge_jian_reset", "重置本局已触发次数"))
			if not Ledger.seats(sim, actor, false).is_empty():
				rows.append(_op(sim, f, "sp_charge_jian_more", "再对另一名角色造成伤害"))
			_ask(sim, f, actor, rows, "兼虑：目标因此死亡")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var peer := int(op.target)
	var p: Dictionary = sim._players[actor]
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_charge_qi_discard":
			f.n -= 1
			sim._remove_zone_card(peer, op.zone, QIANG, actor)
		"sp_charge_qu_hit":
			sim._frames.pop_back()
			Gear.begin_sha(sim, actor, peer, [], QU, false, [], false, 0, "", -1, {"b81_qu_chain": true})
		"sp_charge_jie_card":
			if id in f.cards: f.cards.erase(id)
			else: f.cards.append(id)
		"sp_charge_jie_aim":
			f.step = "jie_aim"
		"sp_charge_jie_pick":
			if peer in f.targets: f.targets.erase(peer)
			else: f.targets.append(peer)
		"sp_charge_jie_use":
			p.b81_jie_turn = sim._turn
			sim._frames.pop_back()
			sim._native_move_begin()
			for card: int in f.cards:
				sim._discard_held(actor, card, JIE)
			sim._native_move_end()
			var targets: Array = f.targets.filter(func(seat: int) -> bool: return sim._present(seat))
			if not targets.is_empty():
				Gear.begin_sha(sim, actor, int(targets[0]), [], JIE, true, targets, false, 0, "", -1, {"b81_jiezhu": f.n})
		"sp_charge_jian_hit":
			var first: bool = f.step == "jian_target"
			if first:
				p.b81_jian_count = int(p.get("b81_jian_count", 0)) + 1
				Ledger.skill(sim, actor, JIAN)
			sim._frames.pop_back()
			sim._new_frame("damage", {"source": actor, "target": peer, "material": -1, "effect": JIAN, "b81_jian_primary": first})
		"sp_charge_jian_reset":
			p.b81_jian_count = 0
			sim._frames.pop_back()
		"sp_charge_jian_more":
			f.step = "jian_second"
