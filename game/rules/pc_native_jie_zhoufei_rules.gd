extends RefCounted
## Zhou Fei 1596/1597. Card ownership stays in the ledger; a scheduled
## usable card is moved to ordering, never lent through her hand.
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_jie_zhoufei"
const ASK := "pc_native_jie_zhoufei_choice"
const PILE := "jie_kongsheng"


static func _start(sim, actor: int, key: String, fields: Dictionary) -> void:
	var f := {"source": actor, "target": -1, "effect": key}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _enqueue(sim, row: Dictionary) -> void:
	var queue: Array = sim._v5_state.get("b3_zhoufei_queue", [])
	queue.append(row)
	sim._v5_state.b3_zhoufei_queue = queue


static func _opt(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func pile_changed(sim, gaining: bool) -> void:
	for owner: int in Ledger.seats(sim, sim._active):
		if sim._has_skill(owner, "jie_liangyin"):
			_enqueue(sim, {"owner": owner, "key": "jie_liangyin", "step": "strip_peer" if gaining else "draw_peer"})


static func on_vitals(sim, kind: String, row: Dictionary) -> void:
	if kind not in ["damage", "hp_loss", "heal"] or int(row.get("hp_loss", row.amount)) <= 0 or sim._phase in ["setup", "hero_setup", "opening_hand", "finished"]:
		return
	var owner := int(row.target)
	if sim._present(owner) and sim._has_skill(owner, "jie_kongsheng") and sim._present(sim._active):
		_enqueue(sim, {"owner": owner, "key": "jie_kongsheng", "target": sim._active, "step": "hold"})


static func _begin_hold(sim, owner: int, target: int) -> bool:
	if not sim._present(target) or Ledger.he(sim, target).is_empty():
		return false
	_start(sim, owner, "jie_kongsheng", {"target": target, "step": "hold", "equip_or_own": [], "hidden_count": 0})
	return true


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b3_zhoufei_queue", [])
	if queue.is_empty() or (not sim._frames.is_empty() and sim._frames.back().kind == FRAME):
		return false
	for i in queue.size():
		var row: Dictionary = queue[i]
		var owner := int(row.owner)
		if not sim._present(owner) or not sim._has_skill(owner, row.key):
			queue.remove_at(i)
			return true
		# A HP-loss event is booked when recorded; only a surviving
		# character may use the consequent skill after their rescue.
		if sim._frames.any(func(frame: Dictionary) -> bool: return frame.kind == "rescue" and int(frame.target) == owner):
			continue
		queue.remove_at(i)
		if row.key == "jie_kongsheng":
			_begin_hold(sim, owner, int(row.target))
		else:
			_start(sim, owner, row.key, {"step": row.step})
		return true
	return false


static func prepare(sim, owner: int) -> bool:
	if not sim._has_skill(owner, "jie_kongsheng") or sim._hero_turn.asked.has("jie_kongsheng"):
		return false
	sim._hero_turn.asked.jie_kongsheng = true
	return _begin_hold(sim, owner, owner)


static func _slot(owner: int) -> String:
	return "%s:%d" % [PILE, owner]


static func can_see_pile(key: String, viewer: int) -> bool:
	return key.begins_with(PILE + ":") and key == _slot(viewer)


static func end_phase(sim, holder: int) -> bool:
	if not sim._present(holder):
		return false
	# These piles are scoped to the current active seat; different
	# controllers (e.g. an explicit avatar fixture) do not share cards.
	for key: String in sim._players[holder].get("v5_piles", {}):
		if not key.begins_with(PILE + ":") or Ledger.pile(sim, holder, key).is_empty():
			continue
		var owner := int(key.trim_prefix(PILE + ":"))
		var can_use: bool = sim._present(owner) and sim._has_skill(owner, PILE) and not sim._hero_turn.get("turned_skip", false)
		_start(sim, owner, PILE, {"target": holder, "step": "use" if can_use else "return", "pile": key})
		return true
	return false


static func _mark_target(sim, owner: int, target: int) -> void:
	var p: Dictionary = sim._players[owner]
	var seen: Array = p.get("b3_liangyin_targets", [])
	if not seen.has(target):
		seen.append(target)
	p.b3_liangyin_targets = seen


static func round_end(sim) -> bool:
	var visited: Array = sim._hero_turn.get("b3_liangyin_boundary", [])
	for owner: int in Ledger.seats(sim, sim._active):
		var marked: Array = sim._players[owner].get("b3_liangyin_targets", [])
		if not sim._has_skill(owner, "jie_liangyin") or marked.is_empty() or visited.has(owner):
			continue
		visited.append(owner)
		sim._hero_turn.b3_liangyin_boundary = visited
		var missed := Ledger.seats(sim, owner).filter(func(seat: int) -> bool: return not marked.has(seat))
		var heal := int(marked[0]) if marked.size() == 1 and sim._can_recover(int(marked[0])) else -1
		var lose := int(missed[0]) if missed.size() == 1 else -1
		if heal >= 0 or lose >= 0:
			_start(sim, owner, "jie_liangyin", {"step": "round", "heal": heal, "lose": lose})
			return true
	return false


static func next_round(sim) -> void:
	for p: Dictionary in sim._players:
		p.erase("b3_liangyin_targets")


static func _hold_options(sim, f: Dictionary) -> Array[Dictionary]:
	var owner := int(f.source)
	var target := int(f.target)
	var own := owner == target
	var hand: Array = sim._players[target].hand
	var opts: Array[Dictionary] = []
	if not own and int(f.hidden_count) < hand.size():
		opts.append(_opt(sim, f, "select_hidden", -1, target))
	for id: int in Ledger.he(sim, target):
		if not f.equip_or_own.has(id) and (own or not hand.has(id)):
			opts.append(_opt(sim, f, "select", id, target))
	if int(f.hidden_count) > 0 or not f.equip_or_own.is_empty():
		opts.append(_opt(sim, f, "commit", -1, target))
	return opts


static func _release(sim, f: Dictionary) -> void:
	sim._frames.pop_back()
	var target := int(f.target)
	var cards := Ledger.pile(sim, target, f.pile).duplicate()
	if not cards.is_empty() and sim._present(target):
		Ledger._redeem(sim, target, f.pile, cards, target)


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	var ask := owner
	var optional := true
	match String(f.step):
		"hold":
			opts = _hold_options(sim, f)
		"use":
			for id: int in Ledger.pile(sim, target, f.pile):
				opts.append_array(sim._play_options(owner, -1, "", id))
			if opts.is_empty():
				_release(sim, f)
				return
		"return":
			_release(sim, f)
			return
		"draw_peer", "strip_peer":
			for peer: int in Ledger.seats(sim, owner):
				if f.step == "draw_peer" or not Ledger.he(sim, peer).is_empty():
					opts.append(_opt(sim, f, "choose_peer", -1, peer))
		"strip":
			ask = target
			optional = false
			for id: int in Ledger.he(sim, target):
				opts.append(_opt(sim, f, "discard", id, target))
		"round":
			if int(f.heal) >= 0:
				opts.append(_opt(sim, f, "recover", -1, int(f.heal)))
			if int(f.lose) >= 0:
				opts.append(_opt(sim, f, "lose_hp", -1, int(f.lose)))
	if opts.is_empty():
		sim._frames.pop_back()
		return
	if optional:
		opts.append(sim._opt("pass"))
	sim._open(ASK, ask, opts, f)
	sim._choice.stage = f.step
	if f.step == "hold":
		sim._choice.picked_count = f.equip_or_own.size() + int(f.hidden_count)
	elif f.step == "use":
		sim._choice.materials = Ledger.pile(sim, target, f.pile).map(func(id: int) -> Dictionary: return sim._public_card(id))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var target := int(f.target)
	var action := String(op.action)
	if action == "pass":
		if f.step == "use":
			_release(sim, f)
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"hold":
			if action == "select":
				f.equip_or_own.append(int(op.card))
			elif action == "select_hidden":
				f.hidden_count += 1
			else:
				var cards: Array = f.equip_or_own.duplicate()
				var hidden: Array = sim._players[target].hand.duplicate()
				for _i in int(f.hidden_count):
					var index: int = sim._rng.pick(hidden.size())
					cards.append(int(hidden.pop_at(index)))
				sim._frames.pop_back()
				Ledger.skill(sim, actor, PILE)
				Ledger._park(sim, target, _slot(actor), cards, target, PILE)
		"use":
			var id := int(op.card)
			Ledger.pile(sim, target, f.pile).erase(id)
			sim._ordering.append(id)
			f.step = "return"
			Ledger.skill(sim, actor, PILE)
			if op.effective == "jiu" and actor != sim._active:
				var seats: Array = sim._hero_turn.get("b3_offturn_wine", [])
				if not seats.has(actor):
					seats.append(actor)
				sim._hero_turn.b3_offturn_wine = seats
			sim._play_card(actor, int(op.target), id, op.effective, "", int(op.get("collateral_victim", -1)),
				false, op.get("targets", []), false, true)
		"draw_peer", "strip_peer":
			var peer := int(op.target)
			Ledger.skill(sim, actor, "jie_liangyin")
			_mark_target(sim, actor, peer)
			if f.step == "draw_peer":
				sim._frames.pop_back()
				sim._draw(peer, 1)
			else:
				f.target = peer
				f.step = "strip"
		"strip":
			sim._frames.pop_back()
			sim._discard_held(actor, int(op.card), "jie_liangyin")
		"round":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, "jie_liangyin")
			if action == "recover":
				sim._heal(actor, int(op.target), "jie_liangyin")
			else:
				CV.lose_hp(sim, int(op.target), 1, "jie_liangyin")
