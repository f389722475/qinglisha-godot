extends RefCounted

const C := preload("res://content/identity_catalog.gd")
const J := C.Junwei
const A := preload("res://rules/pc_advanced_equipment_rules.gd")
const Cn := preload("res://rules/pc_guozhan_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Rel := preload("res://rules/pc_guozhan_relic_rules.gd")
const DEATH_FRAME := "jw_death"
const YAZI_DISCARD := "jw_zhenchao_discard"


static func is_lord(p: Dictionary) -> bool:
	return J.SPECIALS.has(p.gz_pair[0])


static func equipped_anywhere(sim, native_id: int) -> bool:
	for p: Dictionary in sim._players:
		for slot: String in sim._equip_slots():
			var id := int(p[slot])
			if id >= 0 and int(sim._cards[id].get("native_card_id", -1)) == native_id:
				return true
	return false


static func append_play(sim, options: Array[Dictionary], actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if not is_lord(p) or not (int(p.gz_revealed) & 1):
		return
	var data: Array = J.SPECIALS[p.gz_pair[0]]
	var type := String(data[2][2])
	var slot := String(C.definition(type).kind)
	if equipped_anywhere(sim, int(data[1])) or not A.allow_equip(sim, actor, slot) or Rel.mount_blocked(sim, actor, slot):
		return
	# JunWei L81 accepts actual hand or equipped cards, not linked cargo.
	for id: int in p.hand:
		options.append(sim._opt(J.CALL, id, actor, type, J.CALL))
	for k: String in sim._equip_slots():
		if int(p[k]) >= 0:
			options.append(sim._opt(J.CALL, int(p[k]), actor, type, J.CALL))


static func invoke(sim, actor: int, cost: int) -> void:
	var data: Array = J.SPECIALS[sim._players[actor].gz_pair[0]]
	sim._emit("skill", {"actor": actor, "skill": J.CALL})
	sim._discard_held(actor, cost, J.CALL)
	var id: int = sim._new_physical_card(data[2])
	sim._cards[id].native_card_id = int(data[1])
	sim._cards[id].jw_generated = true
	sim._ordering.append(id)
	sim._emit("use", {"actor": actor, "target": actor, "card": data[2][2],
		"shown": sim._public_card(id), "virtual": false, "from_outside": true})
	sim._equip_ordered(actor, id)


# ChuShiBiao L28 has a separate no-eligible-card result. Interpret
# "remaining" in this rehearsal as the live draw pile, without a reshuffle.
static func prepare_book(sim, actor: int) -> void:
	if not sim._present(actor) or sim._equipment(actor, "treasure") != J.BOOK:
		return
	var eligible: Array[int] = []
	for i in range(sim._deck.size()):
		var id := int(sim._deck[i])
		if C.definition(sim._cards[id].type).kind == "trick":
			eligible.append(i)
	sim._emit("skill", {"actor": actor, "skill": J.BOOK})
	if eligible.is_empty():
		sim._emit("jw_book_empty", {"actor": actor, "card": J.BOOK})
		return
	var deck_index := eligible[sim._rng.pick(eligible.size())]
	var id := int(sim._deck[deck_index])
	sim._deck.remove_at(deck_index)
	sim._players[actor].hand.append(id)
	# The card identity remains private. This is not the ordinary draw action.
	sim._emit("jw_book_gain", {"actor": actor, "card": J.BOOK, "amount": 1})
	CV.after_gain(sim, actor, 1)


# The native discard prompt is server-selected. The offline rehearsal
# compares the general-state axes represented by this kernel, not factions,
# HP, card count, or other player metadata. Flip/stack state is not yet
# playable in this mode; do not claim this is the opaque server comparator.
static func different_general_state(source: Dictionary, target: Dictionary) -> bool:
	return int(source.gz_revealed) != int(target.gz_revealed) or bool(source.linked) != bool(target.linked)


static func zhenchao_offer(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var target := int(f.target)
	if int(f.get("jw_checked_sha_index", 0)) == int(f.index):
		return false
	f.jw_checked_sha_index = int(f.index)
	if (not sim._present(actor) or not sim._present(target)
			or sim._equipment(target, "treasure") != J.YAZI
			or not different_general_state(sim._players[actor], sim._players[target])):
		return false
	# Native ZhenChaoYaZi consumes the Sha user's own hand/equipment at
	# STAGE_DISCARD_CARD. The pinned alternative "give" branch is disabled.
	var p: Dictionary = sim._players[actor]
	var options: Array[Dictionary] = []
	for id: int in p.hand:
		options.append(sim._opt("discard", id, target, J.YAZI, J.YAZI))
	for slot: String in sim._equip_slots():
		var id := int(p[slot])
		if id >= 0:
			options.append(sim._opt("discard", id, target, J.YAZI, J.YAZI))
	sim._emit("skill", {"actor": target, "target": actor, "skill": J.YAZI})
	if options.is_empty():
		return false
	sim._open(YAZI_DISCARD, actor, options, f)
	return true


static func destroy_on_leave(sim, owner: int, id: int) -> bool:
	if not sim._cards[id].get("jw_generated", false):
		return false
	sim._removed.append(id)
	sim._settle_shown_material(id, &"removed")
	sim._emit("card_destroyed", {"actor": owner, "card": sim._cards[id].type,
		"shown": sim._public_card(id), "reason": J.CALL})
	return true


static func after_discard(sim, owner: int, reason: String, discarder: int) -> void:
	if reason in ["replace", "death", J.TYRANT]:
		return
	var seat := owner if discarder == -2 else discarder
	if seat < 0 or not sim._present(seat):
		return
	var p: Dictionary = sim._players[seat]
	if int(p.get("jw_discard_turn", 0)) == sim._turn:
		return
	# Count actual discards during the whole turn, including the cost
	# before the pearl was summoned; equipment moves are not discards.
	p.jw_discard_turn = sim._turn
	if sim._equipment(seat, "treasure") == J.PEARL:
		sim._jw_pearl_pending.append(seat)


static func pearl_draw(sim) -> void:
	var seat := int(sim._jw_pearl_pending.pop_front())
	if sim._present(seat):
		sim._emit("skill", {"actor": seat, "skill": J.PEARL})
		sim._draw(seat, 1)


static func responded_sha(f: Dictionary) -> void:
	if f.has("sha_targets") and int(f.index) == f.sha_targets.size():
		f.jw_last_dodged = true


static func after_sha(sim, f: Dictionary) -> bool:
	if not f.get("jw_last_dodged", false) or f.get("jw_panlong_done", false):
		return false
	var source := int(f.source)
	var first := int(f.sha_targets[0])
	if not sim._present(source) or not sim._present(first) or sim._equipment(source, "weapon") != J.PANLONG:
		return false
	f.jw_panlong_done = true
	sim._emit("skill", {"actor": source, "target": first, "skill": J.PANLONG})
	sim._new_frame("damage", {"source": source, "target": first, "effect": J.PANLONG,
		"material": -1, "amount": 1})
	return true


static func dying_camp(sim, seat: int) -> bool:
	var lord: Dictionary = sim._players[seat]
	if not is_lord(lord):
		return false
	var camp: String = lord.role
	var targets: Array[int] = []
	for offset in range(sim._seat_count):
		var other := (int(sim._active) + offset) % int(sim._seat_count)
		if sim._present(other) and Cn.same_camp(camp, sim._players[other].role):
			targets.append(other)
	if targets.is_empty():
		return false
	sim._emit("skill", {"actor": seat, "skill": J.CALL, "targets": targets.duplicate()})
	sim._new_frame(DEATH_FRAME, {"source": seat, "targets": targets, "index": 0})
	return true


static func awaiting_death(sim) -> bool:
	return sim._frames.any(func(f: Dictionary) -> bool: return f.kind == DEATH_FRAME)


static func death_step(sim, f: Dictionary) -> void:
	if int(f.index) >= f.targets.size():
		sim._frames.pop_back()
		if not awaiting_death(sim):
			Cn.check_end(sim)
		return
	var target := int(f.targets[f.index])
	f.index += 1
	if sim._present(target):
		CV.lose_hp(sim, target, 1, J.CALL)
