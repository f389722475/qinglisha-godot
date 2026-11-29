extends RefCounted
## PC 4.6.1.0: SiFeng 1642. Face-down ordered queues are retained
## as real general-pile cards. Only the owner of the skill may see them.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const Distribution := preload("res://content/pc_sifeng_distribution.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const FRAME := "pc_native_shi_caozhen"
const ASK := "pc_native_shi_caozhen_choice"
const SI := "shi_sifeng"
const PREFIX := "b8_sifeng:"
const SI_TARGET := "si_target"
const SI_RECOVER := "si_recover"
const RECOVER_COUNT := 3 # Full stock pile only; a smaller authoritative request is not yet pinned.
const SOURCE_TIP := "你可发动伺锋，将牌堆顶3张牌扣置于至多3名其他角色武将牌上"
const DISTRIBUTE_TIP := "请确认伺锋牌的放置顺序"


static func _key(owner: int) -> String:
	return "%s%d" % [PREFIX, owner]


static func _queue(sim, seat: int, owner: int) -> Array:
	return Ledger.pile(sim, seat, _key(owner))


static func _discard_queue(sim, seat: int, owner: int) -> void:
	var ids := _queue(sim, seat, owner)
	if ids.is_empty():
		return
	for id: int in ids:
		sim._to_discard(id)
	ids.clear()
	Ledger.pile_changed(sim, true)


static func cleanup(sim, seat: int) -> void:
	for p: Dictionary in sim._players:
		var host := int(p.id)
		if host != seat:
			_discard_queue(sim, host, seat)
		else:
			for key: String in p.get("v5_piles", {}):
				if key.begins_with(PREFIX):
					_discard_queue(sim, host, int(key.trim_prefix(PREFIX)))


static func _start(sim, actor: int, stage: String, target := -1, extra := {}) -> void:
	var f := {"source": actor, "target": target, "effect": SI, "step": stage}
	f.merge(extra,true)
	sim._new_frame(FRAME, f)


static func _used_color(row: Dictionary) -> String:
	var faces: Array = [row.shown] if row.has("shown") else row.get("materials", [])
	if faces.is_empty():
		return ""
	var red := C.is_red(String(faces[0].get("suit", "")))
	if not faces.all(func(face: Dictionary) -> bool: return C.is_red(String(face.get("suit", ""))) == red):
		return ""
	return "red" if red else "black"


static func observe(sim, kind: String, row: Dictionary) -> void:
	var seat := int(row.get("actor", -1))
	if seat != sim._active or (kind != "use" and not (kind == "respond" and row.get("card") in ["shan", "tao", "jiu", "wuxie"])):
		return
	if not sim._players[seat].get("v5_piles", {}).keys().any(func(key: String) -> bool: return key.begins_with(PREFIX)):
		return
	var color := _used_color(row)
	var pending: Array = sim._v5_state.get("b8_si_discard", [])
	for owner: int in Ledger.seats(sim, seat, false):
		if not sim._has_skill(owner, SI):
			continue
		var ids := _queue(sim, seat, owner)
		if ids.is_empty():
			continue
		var id := int(ids.pop_front())
		var face: Dictionary = sim._public_card(id)
		sim._to_discard(id)
		Ledger.pile_changed(sim, true)
		sim._emit("general_remove", {"actor": owner, "target": seat, "pile": _key(owner), "shown": face, "skill": SI})
		var opposed := color != ("red" if C.is_red(String(face.suit)) else "black")
		if opposed and not sim._players[seat].hand.is_empty():
			pending.append({"owner": owner, "peer": seat})
	sim._v5_state.b8_si_discard = pending


static func flush(sim) -> bool:
	var pending: Array = sim._v5_state.get("b8_si_discard", [])
	while not pending.is_empty():
		var item: Dictionary = pending.pop_front()
		var peer := int(item.peer)
		if sim._present(peer) and not sim._players[peer].hand.is_empty():
			_start(sim, int(item.owner), "si_discard", peer)
			return true
	return false


static func at_end(sim, active: int) -> bool:
	if not sim._present(active) or sim._hero_turn.get("turned_skip", false):
		return false
	for owner: int in Ledger.seats(sim, active, false):
		if not _queue(sim, active, owner).is_empty() and sim._has_skill(owner, SI):
			_start(sim, owner, "si_finish", active)
			return true
	if (not sim._has_skill(active, SI) or sim._hero_turn.asked.has(SI) or Ledger.seats(sim, active, false).is_empty()
			or sim._deck.size() + sim._discard.size() < 3):
		return false
	sim._hero_turn.asked[SI] = true
	_start(sim, active, "si_offer")
	return true


static func target_draft(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("step") != "si_offer" or int(f.get("source",-1)) != int(d.get("actor",-2)): return {}
	return Draft.from_options(d,SI_TARGET,Distribution.MAX_TARGETS,SOURCE_TIP)


static func _distribution_spec(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("step") != "si_assign" or d.get("kind") != ASK or int(f.get("source",-1)) != int(d.get("actor",-2)):
		return {}
	return Distribution.make(f.get("si_seats",[]),f.get("pool",[]))


static func project_distribution(f: Dictionary, d: Dictionary) -> void:
	var spec := _distribution_spec(f,d)
	if spec.is_empty(): return
	spec.faces = d.materials
	# Only the standalone draft owns these physical deck faces. The shared
	# hand row interprets generic materials as selectable equipped cards.
	d.erase("materials")
	d.pc_sifeng_distribution = spec
	d.pc_reply_clock = true
	d.hint = DISTRIBUTE_TIP


static func input_distribution(sim, f: Dictionary, d: Dictionary, wire: String) -> Dictionary:
	var spec := _distribution_spec(f,d)
	var choice := Distribution.checked_choice(spec,wire)
	if choice.is_empty(): return {}
	for seat: int in spec.seats:
		if seat == int(f.source) or not sim._present(seat): return {}
	for id: int in spec.pool:
		if id not in sim._ordering: return {}
	return choice


static func _recovery_pool(sim, f: Dictionary) -> Array:
	var owner := int(f.get("source", -1))
	var host := int(f.get("target", -1))
	if f.get("kind") != FRAME or f.get("effect") != SI or f.get("step") != SI_RECOVER \
			or owner == host or not sim._present(owner) or not sim._present(host):
		return []
	var locked: Array = f.get("recover_pool", [])
	return locked if locked.size() == RECOVER_COUNT and _queue(sim, host, owner) == locked else []


static func _recovery_wire(pool: Array) -> String:
	var tokens := PackedStringArray()
	for id: int in pool:
		tokens.append("c%d" % id)
	return SkillZone.group_id(tokens)


static func _recovery_request(f: Dictionary, d: Dictionary) -> bool:
	return d.get("kind") == ASK and d.get("effect") == SI and d.get("stage") == SI_RECOVER \
			and int(d.get("actor", -2)) == int(f.get("source", -1)) \
			and int(d.get("target", -2)) == int(f.get("target", -1))


static func project_recovery(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if not _recovery_request(f,d): return {}
	var pool := _recovery_pool(sim,f)
	if pool.is_empty(): return {}
	var hand: Array[Dictionary] = []
	for id: int in pool:
		hand.append({"face": sim._public_card(id), "id": "c%d" % id, "card_tip": "伺锋"})
	return {"spell": 1642, "target": int(f.target), "flags": SkillZone.HAND, "hand": hand,
		"equip": {}, "judge": [], "pass": "", "group": {"min": RECOVER_COUNT, "max": RECOVER_COUNT},
		# hideOptTime hides the table/seat clock. The controller delegates
		# remaining time to the separate UISelCardDlg clock (L4752–4754).
		"clock": true, "title_asset": "original_pc/sifeng_dialog/game_skill_tittle_1642.png",
		"tip": "请选择获得%d张牌" % RECOVER_COUNT, "sifeng_recover": true}


static func input_recovery(sim, f: Dictionary, d: Dictionary, wire: String) -> Dictionary:
	if not _recovery_request(f,d): return {}
	var pool := _recovery_pool(sim,f)
	# UISelCardDlg:1806–1810 filters the displayed cards on confirmation;
	# toggling the same three tiles in different orders still sends one receipt.
	if pool.is_empty() or wire != _recovery_wire(pool): return {}
	var op := Ledger.op(sim,f,"pc_zone_group",-1,int(f.target))
	op.id = wire
	return op


static func _apply_distribution(sim, f: Dictionary, rows: Array[Dictionary]) -> void:
	var owner := int(f.source)
	for row: Dictionary in rows:
		var cards: Array = row.cards
		if cards.is_empty(): continue
		var peer := int(row.seat)
		var queue := _queue(sim,peer,owner)
		for id: int in cards:
			sim._ordering.erase(id)
			queue.append(id)
		Ledger._assign(sim,peer,_key(owner),queue)
		sim._emit("general_store",{"actor":peer,"source":owner,"pile":_key(owner),"amount":cards.size(),"skill":SI})
	sim._frames.pop_back()
	Ledger.pile_changed(sim,false)


static func _gain_pile(sim, actor: int, peer: int) -> void:
	var stored := _queue(sim, peer, actor).duplicate()
	_queue(sim, peer, actor).clear()
	sim._gain_hand_many(actor, stored)
	Ledger.pile_changed(sim, true)
	sim._emit("general_take", {"actor": actor, "source": peer, "pile": _key(actor), "amount": stored.size(), "skill": SI})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"si_offer":
			if sim._native_082_skill_cast_rules():
				opts = Ledger._peers(sim,f,Ledger.seats(sim,actor,false),SI_TARGET)
			else:
				opts.append(Ledger.op(sim, f, "invoke"))
		"si_assign":
			if sim._native_082_skill_cast_rules():
				var spec := Distribution.make(f.si_seats,f.pool)
				var fallback := Ledger.op(sim,f,Distribution.COMMIT)
				fallback.id = Distribution.fallback(spec)
				opts.append(fallback)
			else:
				for id: int in f.pool:
					for peer: int in Ledger.seats(sim, actor, false):
						opts.append(Ledger.op(sim, f, "assign_card", id, peer))
		"si_discard":
			actor = int(f.target)
			for id: int in sim._players[actor].hand:
				opts.append(Ledger.op(sim, f, "discard", id, actor))
		"si_finish":
			opts.append(Ledger.op(sim, f, "take_pile", -1, int(f.target)))
			opts.append(Ledger.op(sim, f, "burn_pile", -1, int(f.target)))
		SI_RECOVER:
			var pool := _recovery_pool(sim,f)
			if not pool.is_empty():
				# Only the fixed complete batch is a legal fallback for the room/AI.
				var fallback := Ledger.op(sim,f,"pc_zone_group",-1,int(f.target))
				fallback.id = _recovery_wire(pool)
				opts.append(fallback)
	Ledger.ask(sim, f, actor, opts, f.step == "si_offer", ASK)
	if not sim._choice.is_empty() and f.step == "si_assign":
		sim._choice.materials = f.pool.map(sim._public_card)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary, recovery_enabled := false) -> void:
	if op.action == "pass" or (f.step == "si_offer" and op.action == Draft.CANCEL):
		sim._frames.pop_back()
		return
	var peer := int(f.target)
	match String(f.step):
		"si_offer":
			if sim._native_082_skill_cast_rules():
				f.si_seats = op.targets.duplicate() if op.action == Draft.COMMIT else [int(op.target)]
			Ledger.skill(sim, actor, SI)
			f.pool = []
			for _k in range(3):
				var id: int = sim._pop_draw()
				f.pool.append(id)
				sim._ordering.append(id)
			f.step = "si_assign"
		"si_assign":
			if sim._native_082_skill_cast_rules():
				_apply_distribution(sim,f,op.rows)
				return
			var id := int(op.card)
			peer = int(op.target)
			f.pool.erase(id)
			sim._ordering.erase(id)
			var ids := _queue(sim, peer, actor)
			ids.append(id)
			Ledger._assign(sim, peer, _key(actor), ids)
			sim._emit("general_store", {"actor": peer, "source": actor, "pile": _key(actor), "amount": 1, "skill": SI})
			if f.pool.is_empty():
				sim._frames.pop_back()
				Ledger.pile_changed(sim, false)
		"si_discard":
			sim._frames.pop_back()
			sim._discard_held(actor, int(op.card), SI)
		"si_finish":
			if recovery_enabled and op.action == "take_pile" and _queue(sim, peer, actor).size() == RECOVER_COUNT:
				f.recover_pool = _queue(sim, peer, actor).duplicate()
				f.step = SI_RECOVER
				return
			sim._frames.pop_back()
			if op.action == "take_pile":
				_gain_pile(sim, actor, peer)
			else:
				_discard_queue(sim, peer, actor)
				if sim._present(peer):
					sim._new_frame("damage", {"source": actor, "target": peer, "effect": SI, "material": -1})
		SI_RECOVER:
			var pool := _recovery_pool(sim,f)
			if op.action != "pc_zone_group" or pool.is_empty() or op.id != _recovery_wire(pool):
				return
			sim._frames.pop_back()
			_gain_pile(sim, actor, peer)
