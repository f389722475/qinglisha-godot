extends RefCounted
## MatchKernel owns zones and continuation frames. Prevented movements
## return before the caller transfers an ID to another zone.

const C := preload("res://content/identity_catalog.gd")
const A := C.Advanced
const DECISIONS := ["ae_boost", "ae_banner", "ae_abolish", "ae_foundry"]


static func begin_foundry(sim, actor: int, native := false) -> void:
	var smith: Dictionary = sim._players[actor]
	if (not native and not smith.get("ae_foundry", false)) or not sim._present(actor):
		return
	var costs: Array = [0, 5, 10, 10] if native else A.FORGE_COSTS
	var key := "sp_quchong" if native else "quchong"
	var holder := -1
	for p: Dictionary in sim._players:
		if p.alive and A.VEHICLES.has(mounted(sim, int(p.id))):
			holder = int(p.id)
			break
	var opts: Array[Dictionary] = []
	if holder >= 0:
		var id := int(sim._players[holder].weapon)
		for p: Dictionary in sim._players:
			var seat := int(p.id)
			if p.alive and seat != holder and allow_equip(sim, seat, "weapon") and (not native or not sim._native_area_closed(seat, "weapon")) and not A.VEHICLES.has(mounted(sim, seat)):
				opts.append(sim._opt("move_vehicle", id, seat, sim._cards[id].type, key))
	else:
		var made := int(smith.get("ae_built", 0))
		if made < costs.size() and int(smith.get("ae_forge_points", 0)) >= int(costs[made]):
			for p: Dictionary in sim._players:
				var seat := int(p.id)
				if not p.alive or not allow_equip(sim, seat, "weapon") or (native and sim._native_area_closed(seat, "weapon")):
					continue
				var faces: Dictionary = sim._setup.get("quchong_faces", {})
				for type: String in A.VEHICLES:
					var face: Array = faces.get(type, A.FORGE_DEFAULT_FACES[type])
					var opt: Dictionary = sim._opt("forge", -1, seat, type, key)
					opt.forge_suit = face[0]
					opt.forge_rank = face[1]
					opt.forge_cost = int(costs[made])
					opts.append(opt)
	if opts.is_empty():
		return
	opts.append(sim._opt("pass"))
	var ctx := {"source": actor, "target": holder, "effect": key, "native_smith": native}
	sim._new_frame("ae_foundry", ctx)
	sim._open("ae_foundry", actor, opts, ctx)


static func salvage(sim, native := false) -> void:
	var smith: Dictionary = {}
	for offset in range(sim._seat_count):
		var p: Dictionary = sim._players[sim._seat_offset(sim._active, offset) if native else offset]
		if p.alive and (sim._has_skill(int(p.id), "sp_quchong") if native else p.get("ae_foundry", false)):
			smith = p
			break
	if smith.is_empty():
		return
	var scrapped: Array[int] = []
	for id: int in sim._discard:
		if C.definition(sim._cards[id].type).kind in sim._equip_slots():
			scrapped.append(id)
	if scrapped.is_empty():
		return
	for id: int in scrapped:
		sim._discard.erase(id)
		sim._removed.append(id)
		sim._settle_shown_material(id, &"removed")
	smith.ae_forge_points = int(smith.get("ae_forge_points", 0)) + scrapped.size()
	sim._emit("ae_salvaged", {"actor": int(smith.id), "amount": scrapped.size(), "points": smith.ae_forge_points})


static func mounted(sim, actor: int) -> String:
	return sim._equipment(actor, "weapon")


static func _screened(sim, actor: int, id: int) -> bool:
	return id >= 0 and int(sim._players[actor].weapon) == id


static func payable(sim, actor: int, id: int) -> bool:
	if not _screened(sim, actor, id):
		return true
	var type: String = sim._cards[id].type
	return not (A.VEHICLES.has(type) or type in A.IMMOBILE)


static func can_target_equipment(sim, id: int) -> bool:
	return id >= 0 and sim._cards[id].type not in A.IMMOBILE


static func slot_disabled(sim, actor: int, slot: String) -> bool:
	return sim._players[actor].get("ae_abolished", []).has(slot)


static func allow_equip(sim, actor: int, slot: String) -> bool:
	return not slot_disabled(sim, actor, slot)


static func reject_equip(sim, actor: int, id: int, slot: String) -> bool:
	var weapon := mounted(sim, actor)
	var reason := ""
	if slot_disabled(sim, actor, slot):
		reason = "abolished_slot"
	elif A.VEHICLES.has(weapon):
		reason = "vehicle_exclusive"
	elif weapon in A.IMMOBILE and slot == "weapon":
		reason = "immovable_weapon"
	if reason.is_empty():
		return false
	sim._discard_ordered(id)
	sim._emit("equip_rejected", {"actor": actor, "reason": reason, "shown": sim._public_card(id), "card": sim._cards[id].type})
	return true


static func clear_for_vehicle(sim, actor: int, incoming: String) -> bool:
	if not A.VEHICLES.has(incoming):
		return false
	var recover := false
	for slot: String in sim._equip_slots():
		if sim._discard_equipment(actor, slot, incoming, true):
			recover = true
	return recover


static func on_equip(sim, actor: int, id: int) -> void:
	var card: Dictionary = sim._cards[id]
	if A.VEHICLES.has(card.type):
		card.ae_durability = int(card.get("ae_durability", A.VEHICLES[card.type]))
		sim._emit("ae_durability", {"actor": actor, "card": card.type, "remaining": card.ae_durability, "reason": "equip"})
	elif card.type == A.RING:
		sim._draw(actor, 2)


static func durability(sim, actor: int) -> int:
	var id := int(sim._players[actor].weapon)
	return int(sim._cards[id].get("ae_durability", 0)) if id >= 0 else 0


static func _destroy(sim, actor: int, id: int) -> void:
	sim._take(actor, id, true)
	sim._removed.append(id)
	sim._settle_shown_material(id, &"removed")
	sim._emit("card_destroyed", {"actor": actor, "card": sim._cards[id].type, "shown": sim._public_card(id)})


static func _wear(sim, actor: int, units: int, reason: String) -> void:
	var id := int(sim._players[actor].weapon)
	var card: Dictionary = sim._cards[id]
	card.ae_durability = maxi(0, int(card.ae_durability) - units)
	sim._emit("ae_durability", {"actor": actor, "card": card.type, "remaining": card.ae_durability, "reason": reason})
	if card.ae_durability == 0:
		_destroy(sim, actor, id)


static func prevent_leave(sim, actor: int, id: int, reason: String) -> bool:
	if not _screened(sim, actor, id):
		return false
	var type: String = sim._cards[id].type
	if not (A.VEHICLES.has(type) or type in A.IMMOBILE):
		return false
	# Game-generated weapons leave play on death, not into a live
	# equipment zone or another player's hand as an accidental reward.
	if reason == "death":
		_destroy(sim, actor, id)
	elif A.VEHICLES.has(type):
		sim._emit("ae_move_prevented", {"actor": actor, "card": type, "reason": reason})
		_wear(sim, actor, 1, reason)
	else:
		sim._emit("ae_move_prevented", {"actor": actor, "card": type, "reason": reason})
	return true


static func prepare(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has("ae_abolished"):
		p.erase("ae_abolished")
		sim._emit("ae_slots_restored", {"actor": actor})
	if sim._variant == A.MYTH:
		p.ae_draw_for_turn = int(p.get("ae_draw_pending", 0))
		p.erase("ae_draw_pending")


static func draw_amount(sim, actor: int, normal: int) -> int:
	return maxi(0, normal + int(sim._players[actor].get("ae_draw_for_turn", 0)))


static func on_loss(sim, seat: int) -> void:
	var active: int = sim._active
	if active < 0 or C.Variants.same_camp(active, seat) or not sim._present(seat) or not sim._present(active) or mounted(sim, active) != A.RIBBON:
		return
	var p: Dictionary = sim._players[seat]
	if int(p.get("ae_loss_turn", 0)) != sim._turn:
		p.ae_loss_turn = sim._turn
		p.ae_loss_count = 0
	p.ae_loss_count += 1
	if int(p.ae_loss_count) == 2:
		p.ae_loss_count = 0
		_adjust_next_draw(sim, seat, -1, A.RIBBON)


static func _adjust_next_draw(sim, seat: int, delta: int, skill: String) -> void:
	var p: Dictionary = sim._players[seat]
	p.ae_draw_pending = int(p.get("ae_draw_pending", 0)) + delta
	sim._emit("ae_next_draw", {"actor": seat, "amount": delta, "card": skill})


static func offer_boost(sim, f: Dictionary, actor: int) -> bool:
	if f.get("ae_boost_seen", false) or actor < 0 or not sim._present(actor) or mounted(sim, actor) != A.JINJI:
		return false
	f.ae_boost_seen = true
	var opt: Dictionary = sim._opt("invoke", -1, int(f.target), A.JINJI)
	opt.amount = mini(int(sim._round), 3)
	var opts: Array[Dictionary] = [opt, sim._opt("pass")]
	sim._open("ae_boost", actor, opts, f)
	return true


static func guard_damage(sim, f: Dictionary, target: int) -> bool:
	if f.get("ae_guard_seen", false):
		return false
	f.ae_guard_seen = true
	if mounted(sim, target) == A.SHOUYU:
		var amount := int(f.get("amount", 1))
		var used := mini(amount, durability(sim, target))
		_wear(sim, target, used, "risk_damage")
		f.amount = amount - used
		sim._emit("ae_guard", {"actor": target, "source": f.source, "card": A.SHOUYU, "amount": used})
		if int(f.amount) == 0:
			sim._emit("damage_prevented", {"actor": int(f.source), "target": target, "card": f.effect, "skill": A.SHOUYU})
			sim._frames.pop_back()
			return true
	if not f.get("ignore_armor", false) and sim._equipment(target, "armor") == A.BANNER and _costs(sim, target, -1).size() >= 2:
		banner_step(sim, f)
		return true
	return false


static func _costs(sim, actor: int, first: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in sim._players[actor].hand:
		if id != first:
			opts.append(sim._opt("discard", id, actor, A.BANNER))
	for slot: String in sim._equip_slots():
		var id := int(sim._players[actor].get(slot, -1))
		if id >= 0 and id != first and payable(sim, actor, id):
			opts.append(sim._opt("discard", id, actor, A.BANNER))
	return opts


static func banner_step(sim, f: Dictionary) -> void:
	var actor := int(f.target)
	var first := int(f.get("ae_banner_first", -1))
	var opts := _costs(sim, actor, first)
	opts.append(sim._opt("pass"))
	f.step = "ae_banner"
	sim._open("ae_banner", actor, opts, f)


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var target := int(f.target)
	if actor < 0 or target == actor or not sim._present(actor):
		return false
	var weapon := mounted(sim, actor)
	if weapon == A.RING and sim._variant == A.MYTH and not C.Variants.same_camp(actor, target) and int(f.get("amount", 1)) == 1:
		_adjust_next_draw(sim, actor, 1, A.RING)
	if weapon != A.TYRANT or not sim._present(target):
		return false
	var opts: Array[Dictionary] = []
	for slot: String in sim._equip_slots():
		if not slot_disabled(sim, target, slot):
			var op: Dictionary = sim._opt("abolish_" + slot, -1, target, A.TYRANT)
			op.slot = slot
			opts.append(op)
	if opts.is_empty():
		return false
	sim._open("ae_abolish", actor, opts, f)
	return true


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	match kind:
		"ae_foundry":
			sim._frames.pop_back()
			if op.action == "pass":
				return
			var id := int(op.card)
			var destination := int(op.target)
			if op.action == "forge":
				var smith: Dictionary = sim._players[actor]
				smith.ae_forge_points = int(smith.get("ae_forge_points", 0)) - int(op.forge_cost)
				smith.ae_built = int(smith.get("ae_built", 0)) + 1
				id = sim._new_physical_card([op.forge_suit, op.forge_rank, op.effective])
				if f.get("native_smith", false):
					sim._cards[id].b85_maker = actor
			else:
				# Only the validated Quchong request bypasses movement wear.
				sim._take(int(f.target), id, true)
			if f.get("native_smith", false):
				sim._gain_hand(destination, id, "sp_quchong")
				sim._emit("skill", {"actor": actor, "skill": "sp_quchong"})
			else:
				sim._ordering.append(id)
			sim._emit("ae_vehicle_delivered", {"actor": actor, "target": destination,
				"action": op.action, "card": op.effective, "shown": sim._public_card(id)})
			if f.get("native_smith", false):
				sim._play_card(destination, destination, id, String(op.effective), "")
			else:
				sim._equip_ordered(destination, id)
		"ae_boost":
			if op.action == "invoke":
				_wear(sim, actor, 1, "boost")
				f.amount = int(f.get("amount", 1)) + int(op.amount)
		"ae_banner":
			if op.action == "pass":
				f.step = "damage_apply"
			elif not f.has("ae_banner_first"):
				f.ae_banner_first = int(op.card)
			else:
				var recover: bool = sim._discard_held(actor, int(f.ae_banner_first), A.BANNER, true)
				if sim._discard_held(actor, int(op.card), A.BANNER, true):
					recover = true
				sim._emit("damage_prevented", {"actor": int(f.source), "target": actor, "card": f.effect, "skill": A.BANNER})
				if recover:
					sim._heal(actor, actor, "baiyin")
				sim._frames.pop_back()
		"ae_abolish":
			var target := int(op.target)
			var p: Dictionary = sim._players[target]
			var closed: Array = p.get("ae_abolished", [])
			closed.append(op.slot)
			p.ae_abolished = closed
			sim._discard_equipment(target, op.slot, A.TYRANT)
			sim._emit("ae_slot_abolished", {"actor": actor, "target": target, "card": A.TYRANT, "slot": op.slot})
			sim._complete_damage(f)


static func project(sim, actor: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if p.get("ae_foundry", false):
		state.forged_vehicles = int(p.get("ae_built", 0))
		state.forge_points = int(p.get("ae_forge_points", 0))
	if A.VEHICLES.has(mounted(sim, actor)):
		state.vehicle_durability = durability(sim, actor)
	if p.has("ae_abolished"):
		state.abolished_slots = p.ae_abolished.duplicate()
	if sim._variant == A.MYTH:
		state.next_draw_adjustment = int(p.get("ae_draw_pending", 0))


static func append_xuan(sim, actor: int, result: Array[Dictionary], respond: bool) -> void:
	if mounted(sim, actor) != A.XUAN:
		return
	var colors := {}
	for id: int in sim._players[actor].hand:
		var suit: String = sim._cards[id].suit
		if not colors.has(suit):
			colors[suit] = []
		colors[suit].append(id)
	for suit: String in C.SUITS:
		if not colors.has(suit):
			continue
		var ids: Array = colors[suit]
		if sim._native_batch03() and not ids.all(func(id: int) -> bool: return sim._native_material_allowed(actor, id, not respond)):
			continue
		if respond:
			result.append(_xuan_opt(sim, "respond", -1, ids))
		else:
			for target in range(sim._seat_count):
				if sim._sha_in_range(actor, target, A.XUAN):
					result.append(_xuan_opt(sim, "use", target, ids))


static func _xuan_opt(sim, action: String, target: int, ids: Array) -> Dictionary:
	var op: Dictionary = sim._opt(action, int(ids[0]), target, "sha", A.XUAN)
	op.materials = ids
	return op


static func respond_xuan(sim, actor: int, target: int, materials: Array) -> void:
	if sim._native_batch05():sim.Dong11.movement(sim,true)
	var shown: Array[Dictionary] = []
	for id: int in materials:
		sim._take(actor, id, true)
		if sim._native_batch03():
			sim._to_discard(id)
		else:
			sim._raw_discard(id)
		shown.append(sim._public_card(id))
	if sim._native_batch05():sim.Dong11.movement(sim,false)
	sim._emit("skill", {"actor": actor, "skill": A.XUAN})
	sim._emit("respond", {"actor": actor, "target": target, "card": "sha", "virtual": true, "materials": shown})
