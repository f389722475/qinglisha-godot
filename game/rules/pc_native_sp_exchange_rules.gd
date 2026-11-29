extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
## PC SP card moves: the same physical card travels through hand/ordering/equipment.
## No choice payload can invent a target card ID or a value for a hidden card.
const C := preload("res://content/identity_catalog.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_sp_exchange"
const ASK := "pc_native_sp_exchange_choice"
const PLAY := "pc_native_sp_exchange_play"

const JUE := "sp_juesi"
const BAO := "sp_baobian"
const KANG := "sp_kangkai"
const ZI := "sp_ziyuan"
const JU := "sp_jujia"
const FU := "sp_fuman"
const DUAN := "sp_duanfa"
const YOU := "sp_youdi"
const DAO := "sp_daoji"
const FUMAN := "b51_fuman_cards"
const FUMAN_PAID := "b51_fuman_paid"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _start(sim, actor: int, skill: String, step_name: String, extra: Dictionary = {}) -> void:
	var frame := {"source": actor, "target": -1, "effect": skill, "step": step_name, "picked": []}
	frame.merge(extra, true)
	sim._new_frame(FRAME, frame)


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _rank(sim, id: int) -> int:
	return int(sim._cards[id].rank)


static func _card_fmt(sim, id: int) -> String:
	var face: Dictionary = sim._public_card(id)
	return "%s%s【%s】" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]


static func _card(sim, f: Dictionary, action: String, id: int, text: String, target := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, target)
	op.label = text + _card_fmt(sim, id)
	op.direct_material = true
	return op


static func _seat(sim, f: Dictionary, action: String, seat: int, label := "") -> Dictionary:
	var op := Ledger.op(sim, f, action, -1, seat)
	op.label = label + _name(sim, seat)
	return op


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], hint: String, optional := false) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func _sha_in_hand(sim, seat: int) -> Array[int]:
	var out: Array[int] = []
	for id: int in sim._players[seat].hand:
		if sim._cards[id].type == "sha":
			out.append(id)
	return out


static func _black_he(sim, actor: int) -> Array[int]:
	return Ledger.he(sim, actor).filter(func(id: int) -> bool: return not C.is_red(Wu.suit(sim, actor, id)))


static func _nonbasic(sim, actor: int) -> Array[int]:
	return Ledger.he(sim, actor).filter(func(id: int) -> bool: return C.definition(sim._cards[id].type).kind != "basic")


static func _rank_sum(sim, ids: Array) -> int:
	var total := 0
	for id: int in ids:
		total += _rank(sim, id)
	return total


static func _can_total(sim, ids: Array, needed: int) -> bool:
	if needed < 0 or needed > 13:
		return false
	var mask := 1
	for id: int in ids:
		mask |= mask << _rank(sim, id)
		if mask & (1 << needed):
			return true
		mask &= 16383
	return (mask & (1 << needed)) != 0


static func _once(sim, skill: String) -> bool:
	return int(sim._hero_turn.used.get(skill, -1)) == _epoch(sim)


static func _remaining(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	var used := int(p.get("b51_duan_paid", 0)) if int(p.get("b51_duan_phase", -1)) == _epoch(sim) else 0
	return maxi(0, int(p.max_hp) - used)


static func _equipment_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool:
		return sim._zone_choices(seat, false).any(func(op: Dictionary) -> bool: return op.action != "hidden"))


static func _duel_peers(sim, actor: int) -> Array[int]:
	var weapon: String = sim._equipment(actor, "weapon")
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool:
		# JueSi.lua:94–102 checks a real attack distance and nonempty HE.
		return sim._native_attack_contains(actor,seat,sim._distance(actor, seat) <= sim._attack_reach(actor, weapon)) and not Ledger.he(sim, seat).is_empty())


static func _fu_peers(sim, actor: int) -> Array[int]:
	var p: Dictionary = sim._players[actor]
	var seen: Array = p.get(FUMAN_PAID, []) if int(p.get("b51_fuman_phase", -1)) == _epoch(sim) else []
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return not seen.has(seat))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var hand: Array = sim._players[actor].hand
	var has_sha := not _sha_in_hand(sim, actor).is_empty() if sim._has_skill(actor, JUE) or sim._has_skill(actor, FU) else false
	var enabled := {
		JUE: sim._has_skill(actor, JUE) and has_sha and not _duel_peers(sim, actor).is_empty(),
		FU: sim._has_skill(actor, FU) and has_sha and not _fu_peers(sim, actor).is_empty(),
		ZI: sim._has_skill(actor, ZI) and not _once(sim, ZI) and _can_total(sim, hand, 13) and not Ledger.seats(sim, actor, false).is_empty(),
		DAO: sim._has_skill(actor, DAO) and not _once(sim, DAO) and not _nonbasic(sim, actor).is_empty() and not _equipment_peers(sim, actor).is_empty(),
		DUAN: sim._has_skill(actor, DUAN) and _remaining(sim, actor) > 0 and not _black_he(sim, actor).is_empty(),
	}
	var names := {
		JUE: "决死 · 弃【杀】，令一人弃牌",
		FU: "抚蛮 · 交给一人一张【杀】",
		ZI: "资援 · 交给一人点数和为13的手牌",
		DAO: "盗戟 · 弃一张非基本牌，取用一人装备",
		DUAN: "断发 · 弃黑色牌并摸等量牌",
	}
	for skill: String in enabled:
		if enabled[skill]:
			var op: Dictionary = sim._opt(PLAY, -1, -1, skill, skill)
			op.label = names[skill]
			opts.append(op)


static func begin_play(sim, actor: int, op: Dictionary) -> void:
	match String(op.skill):
		JUE, FU, DAO: _start(sim, actor, op.skill, "pay_single")
		ZI, DUAN: _start(sim, actor, op.skill, "pay_group")


static func material_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if f.effect in [JUE, FU] and d.stage == "pay_single":
		var peers := _duel_peers(sim, actor) if f.effect == JUE else _fu_peers(sim, actor)
		return MaterialEdit.make(MaterialEdit.cards(d, "sp_ex_one"), 1, 1, peers) if not peers.is_empty() else {}
	if d.stage != "pay_group" or not f.picked.is_empty():
		return {}
	var legal := MaterialEdit.cards(d, "sp_ex_multi")
	if f.effect == DUAN:
		return MaterialEdit.make(legal, 1, _remaining(sim, actor))
	if f.effect == ZI:
		var peers := Ledger.seats(sim, actor, false)
		if peers.is_empty():
			return {}
		var spec := MaterialEdit.make(legal, 1, mini(13, legal.size()), peers)
		if spec.is_empty():
			return {}
		var ranks := {}
		for id in legal:
			ranks[id] = _rank(sim, id)
		spec.ranks = ranks
		return spec
	return {}


static func temporary_skill(sim, actor: int, skill: String, ownership_only: bool) -> bool:
	if not skill in ["tiaoxin", "paoxiao", "shensu"] or not sim._has_skill(actor, BAO, ownership_only):
		return false
	var hp := int(sim._players[actor].hp)
	return hp <= 3 if skill == "tiaoxin" else hp <= 2 if skill == "paoxiao" else hp == 1


static func project(sim, actor: int, state: Dictionary) -> void:
	for skill: String in ["tiaoxin", "paoxiao", "shensu"]:
		if temporary_skill(sim, actor, skill, true):
			var displayed: Array = state.get("gained_skills", [])
			if skill not in displayed:
				displayed.append(skill)
				state.gained_skills = displayed


static func added_hand(sim, actor: int) -> int:
	return int(sim._players[actor].max_hp) if sim._has_skill(actor, JU) else 0


static func offer_target(sim, f: Dictionary, target: int) -> bool:
	if not sim._present(target):
		return false
	var by_occurrence: Dictionary = f.get("b51_kangkai", {})
	var idx := int(f.declare_index)
	var cursor := int(by_occurrence.get(idx, 0))
	while cursor < sim._seat_count:
		var owner: int = sim._seat_offset(sim._active, cursor)
		cursor += 1
		by_occurrence[idx] = cursor
		f.b51_kangkai = by_occurrence
		if (sim._present(owner) and sim._has_skill(owner, KANG) and sim._distance(owner, target) <= 1
				and (not Ledger.he(sim, owner).is_empty() or not sim._deck.is_empty() or not sim._discard.is_empty())):
			_start(sim, owner, KANG, "kang_offer", {"target": target})
			return true
	return false


static func fuman_marked(sim, actor: int, id: int) -> bool:
	var tags: Dictionary = sim._v5_state.get(FUMAN, {})
	return int(tags.get(id, {}).get("holder", -1)) == actor


static func observe_use(sim, kind: String, event: Dictionary) -> void:
	var tags: Dictionary = sim._v5_state.get(FUMAN, {})
	if kind != "use" or tags.is_empty():
		return
	var actor := int(event.get("actor", -1))
	var faces: Array = event.get("materials", [])
	if event.has("shown"):
		faces = [event.shown]
	for face: Dictionary in faces:
		var id := int(face.get("id", -1))
		var entry: Dictionary = tags.get(id, {})
		if entry.is_empty() or int(entry.holder) != actor:
			continue
		tags.erase(id)
		var owner := int(entry.giver)
		if sim._present(owner):
			var pending: Array = sim._v5_state.get("b51_fuman_draw", [])
			pending.append(owner)
			sim._v5_state.b51_fuman_draw = pending


static func flush(sim) -> void:
	var pending: Array = sim._v5_state.get("b51_fuman_draw", [])
	while not pending.is_empty():
		var owner := int(pending.pop_front())
		if sim._present(owner):
			Ledger.skill(sim, owner, FU)
			sim._draw(owner, 1)
	if sim._v5_state.has("b51_fuman_draw"):
		sim._v5_state.erase("b51_fuman_draw")
	var tags: Dictionary = sim._v5_state.get(FUMAN, {})
	for id: int in tags.keys():
		# Gear announces Sha from the ordering zone on the next pump step.
		if not sim._players[int(tags[id].holder)].hand.has(id) and not sim._ordering.has(id):
			tags.erase(id)
	if tags.is_empty():
		sim._v5_state.erase(FUMAN)


static func offer_end(sim, owner: int) -> bool:
	if (not sim._present(owner) or sim._hero_turn.get("b51_youdi_seen", false) or not sim._has_skill(owner, YOU)
			or sim._players[owner].hand.is_empty() or Ledger.seats(sim, owner, false).is_empty()):
		return false
	sim._hero_turn.b51_youdi_seen = true
	_start(sim, owner, YOU, "you_peer")
	return true


static func _zones(sim, f: Dictionary, target: int, equip_only: bool) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for zone: Dictionary in sim._zone_choices(target, not equip_only):
		if equip_only and zone.action == "hidden":
			continue
		var op := Ledger.op(sim, f, "sp_ex_zone_" + String(zone.action), int(zone.card), target)
		op.zone_move = zone.action
		if zone.action == "hidden":
			op.label = "选择一张手牌（暗置）"
		else:
			var id := int(zone.card) if zone.action == "remove_judgment" else int(sim._players[target][String(zone.action).trim_prefix("remove_")])
			op.label = "选择 " + _card_fmt(sim, id)
		options.append(op)
	return options


static func _usable_gear(sim, actor: int, id: int) -> bool:
	var name: String = sim._cards[id].type
	var slot := String(C.definition(name).kind)
	return (slot in sim._equip_slots() and not sim._native_area_closed(actor, slot)
		and not sim._native_no_more_uses(actor) and sim._native_material_allowed(actor, id) and sim._native_target_allowed(actor, actor, name))


static func _transfer(sim, actor: int, peer: int, ids: Array, skill: String) -> void:
	if actor == peer:
		return
	var lion := false
	sim._native_move_begin()
	for id: int in ids:
		if sim._take(actor, id, id not in sim._players[actor].hand):
			lion = true
	sim._gain_hand_many(peer, ids, skill)
	sim._native_move_end()
	sim._emit("skill_given", {"actor": actor, "target": peer, "amount": ids.size(), "skill": skill})
	if lion:
		sim._heal(actor, actor, "baiyin")


static func _equip_to_hand(sim, from: int, to: int, id: int, skill: String) -> void:
	var lion: bool = sim._take(from, id, true)
	sim._gain_hand(to, id, skill)
	if lion:
		sim._heal(from, from, "baiyin")


static func _take_zone(sim, actor: int, target: int, op: Dictionary) -> void:
	match String(op.zone_move):
		"hidden":
			var held: Array = sim._players[target].hand
			Ledger.give(sim, target, actor, int(held[sim._rng.pick(held.size())]), YOU)
		"remove_judgment":
			var id := int(op.card)
			if not sim._detach_judgment(target, id).is_empty():
				sim._gain_hand(actor, id, YOU)
		_:
			var id := int(sim._players[target][String(op.zone_move).trim_prefix("remove_")])
			_equip_to_hand(sim, target, actor, id, YOU)


static func _choose_cards(sim, f: Dictionary, actor: int) -> void:
	var opts: Array[Dictionary] = []
	var is_zi: bool = f.effect == ZI
	var all: Array = sim._players[actor].hand if is_zi else _black_he(sim, actor)
	var picked: Array = f.picked
	var need := 13 - _rank_sum(sim, picked) if is_zi else _remaining(sim, actor) - picked.size()
	for id: int in all:
		var chosen := id in picked
		if not chosen:
			if is_zi:
				var candidates := all.filter(func(other: int) -> bool: return other != id and other not in picked)
				if not _can_total(sim, candidates, need - _rank(sim, id)):
					continue
			elif need <= 0:
				continue
		var op := _card(sim, f, "sp_ex_multi", id, "已选 " if chosen else "选择 ")
		op.selected = chosen
		opts.append(op)
	if not picked.is_empty() and (not is_zi or need == 0):
		var done := Ledger.op(sim, f, "sp_ex_many_done")
		done.label = "确定 · %d 张牌" % picked.size()
		opts.append(done)
	_ask(sim, f, actor, opts, "资援：凑到13点，还差 %d 点" % need if is_zi else "断发：还可选择 %d 张黑色牌" % need, true)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	if not sim._present(actor) or (peer >= 0 and not sim._present(peer)):
		sim._frames.pop_back()
		return
	var out: Array[Dictionary] = []
	match String(f.step):
		"pay_single":
			var cards := _nonbasic(sim, actor) if f.effect == DAO else _sha_in_hand(sim, actor)
			for id: int in cards:
				out.append(_card(sim, f, "sp_ex_one", id, "交给 " if f.effect == FU else "弃 "))
			_ask(sim, f, actor, out, {"sp_juesi":"决死：选择一张【杀】", "sp_fuman":"抚蛮：选择要交出的【杀】",
				"sp_daoji":"盗戟：选择一张非基本牌"}[f.effect], true)
		"pick_peer":
			var seats := _duel_peers(sim, actor) if f.effect == JUE else _fu_peers(sim, actor) if f.effect == FU \
				else _equipment_peers(sim, actor) if f.effect == DAO else Ledger.seats(sim, actor, false)
			for seat: int in seats:
				out.append(_seat(sim, f, "sp_ex_peer", seat))
			_ask(sim, f, actor, out, "选择一名其他角色", true)
		"pay_group":
			_choose_cards(sim, f, actor)
		"jue_reply":
			for id: int in Ledger.he(sim, peer):
				out.append(_card(sim, f, "sp_ex_jue_pay", id, "弃 ", actor))
			_ask(sim, f, peer, out, "决死：你须弃置一张牌；不弃【杀】且其体力不大于你时，将与你决斗")
		"dao_equip":
			_ask(sim, f, actor, _zones(sim, f, peer, true), "盗戟：获得%s的一张装备牌并使用之" % _name(sim, peer))
		"dao_finish":
			sim._frames.pop_back()
			if int(sim._players[actor].weapon) == int(f.item) and f.weapon:
				sim._new_frame("damage", {"source": actor, "target": peer, "effect": DAO, "material": -1, "amount": 1})
		"kang_offer":
			var op := Ledger.op(sim, f, "sp_ex_kang_draw", -1, peer)
			op.label = "摸一张牌，然后交给对方一张牌"
			_ask(sim, f, actor, [op], "慷忾：%s成为【杀】的目标，是否发动？" % _name(sim, peer), true)
		"kang_give":
			for id: int in Ledger.he(sim, actor):
				out.append(_card(sim, f, "sp_ex_kang_give", id, "展示 " if peer == actor else "交给 ", peer))
			_ask(sim, f, actor, out, "慷忾：选择交给%s并展示的牌" % _name(sim, peer))
		"kang_wear":
			if int(f.item) in sim._players[peer].hand and _usable_gear(sim, peer, int(f.item)):
				out.append(_card(sim, f, "sp_ex_kang_wear", int(f.item), "使用 ", peer))
				_ask(sim, f, peer, out, "慷忾：是否使用此装备牌？", true)
			else:
				sim._frames.pop_back()
		"you_peer":
			for seat: int in Ledger.seats(sim, actor, false):
				out.append(_seat(sim, f, "sp_ex_you_peer", seat))
			_ask(sim, f, actor, out, "诱敌：选择一名其他角色弃置自己一张手牌", true)
		"you_discard":
			if sim._players[actor].hand.is_empty():
				sim._frames.pop_back()
				return
			var op := Ledger.op(sim, f, "sp_ex_you_drop", -1, actor)
			op.label = "弃置其一张手牌（暗置）"
			_ask(sim, f, peer, [op], "诱敌：弃置%s一张手牌" % _name(sim, actor))
		"you_get":
			_ask(sim, f, actor, _zones(sim, f, peer, false), "诱敌：获得%s的一张牌" % _name(sim, peer))


static func _pay_zi(sim, f: Dictionary, actor: int, peer: int) -> void:
	sim._frames.pop_back()
	sim._hero_turn.used[ZI] = _epoch(sim)
	Ledger.skill(sim, actor, ZI)
	_transfer(sim, actor, peer, f.picked, ZI)
	sim._heal(actor, peer, ZI)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == MaterialEdit.COMMIT:
		var result := op.duplicate()
		if f.effect in [JUE, FU]:
			f.item = int(op.materials[0])
			result.action = "sp_ex_peer"
		else:
			f.picked = op.materials
			result.action = "sp_ex_peer" if f.effect == ZI else "sp_ex_many_done"
		apply(sim, actor, result, f)
		return
	var id := int(op.card)
	var peer := int(f.target)
	var key := String(f.effect)
	var action := String(op.action)
	if action.begins_with("sp_ex_zone_"):
		if key == DAO:
			var slot := String(op.zone_move).trim_prefix("remove_")
			var item := int(sim._players[peer][slot])
			f.step = "dao_finish"
			f.item = item
			f.weapon = slot == "weapon"
			_equip_to_hand(sim, peer, actor, item, DAO)
			if _usable_gear(sim, actor, item):
				sim._play_card(actor, actor, item, sim._cards[item].type, "")
		else:
			sim._frames.pop_back()
			_take_zone(sim, actor, peer, op)
		return
	match action:
		"pass":
			sim._frames.pop_back()
		"sp_ex_one":
			f.item = id
			f.step = "pick_peer"
		"sp_ex_multi":
			if id in f.picked:
				f.picked.erase(id)
			else:
				f.picked.append(id)
		"sp_ex_many_done":
			if key == ZI:
				f.step = "pick_peer"
				return
			sim._frames.pop_back()
			Ledger.skill(sim, actor, DUAN)
			var p: Dictionary = sim._players[actor]
			if int(p.get("b51_duan_phase", -1)) != _epoch(sim):
				p.b51_duan_phase = _epoch(sim)
				p.b51_duan_paid = 0
			p.b51_duan_paid += f.picked.size()
			sim._native_move_begin()
			for paid: int in f.picked:
				sim._discard_held(actor, paid, DUAN)
			sim._native_move_end()
			sim._draw(actor, f.picked.size())
		"sp_ex_peer":
			f.target = int(op.target)
			peer = int(f.target)
			match key:
				ZI:
					_pay_zi(sim, f, actor, peer)
				FU:
					sim._frames.pop_back()
					var p: Dictionary = sim._players[actor]
					if int(p.get("b51_fuman_phase", -1)) != _epoch(sim):
						p.b51_fuman_phase = _epoch(sim)
						p[FUMAN_PAID] = []
					p[FUMAN_PAID].append(peer)
					Ledger.skill(sim, actor, FU)
					Ledger.give(sim, actor, peer, int(f.item), FU)
					var tags: Dictionary = sim._v5_state.get(FUMAN, {})
					tags[int(f.item)] = {"giver": actor, "holder": peer}
					sim._v5_state[FUMAN] = tags
				DAO, JUE:
					if key == DAO:
						sim._hero_turn.used[DAO] = _epoch(sim)
					Ledger.skill(sim, actor, key)
					f.step = "dao_equip" if key == DAO else "jue_reply"
					sim._discard_held(actor, int(f.item), key)
		"sp_ex_jue_pay":
			sim._frames.pop_back()
			var owner := int(f.source)
			var sha: bool = sim._cards[id].type == "sha"
			sim._discard_held(actor, id, JUE)
			if (not sha and sim._present(owner) and sim._present(actor) and int(sim._players[owner].hp) <= int(sim._players[actor].hp)
					and sim._native_target_allowed(owner, actor, "juedou") and not sim._native_blocked_target(actor, "juedou")):
				sim._native_virtual_trick(owner, "juedou", [actor], [], JUE, -1, 0, owner)
		"sp_ex_kang_draw":
			Ledger.skill(sim, actor, KANG)
			f.step = "kang_give"
			sim._draw(actor, 1)
		"sp_ex_kang_give":
			f.item = id
			f.step = "kang_wear"
			_transfer(sim, actor, peer, [id], KANG)
			sim._emit("reveal", {"actor": actor, "target": peer, "skill": KANG, "shown": sim._public_card(id)})
		"sp_ex_kang_wear":
			sim._frames.pop_back()
			sim._play_card(actor, actor, id, sim._cards[id].type, "")
		"sp_ex_you_peer":
			f.target = int(op.target)
			f.step = "you_discard"
			Ledger.skill(sim, actor, YOU)
		"sp_ex_you_drop":
			var owner := int(f.source)
			var held: Array = sim._players[owner].hand
			var gone := int(held[sim._rng.pick(held.size())])
			var red := C.is_red(Wu.suit(sim, owner, gone))
			sim._discard_held(owner, gone, YOU, false, false, actor)
			if red:
				sim._draw(owner, 1)
			if sim._cards[gone].type != "sha":
				f.step = "you_get"
			else:
				sim._frames.pop_back()
