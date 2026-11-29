extends RefCounted
## Native PC 1300/1301/1342, 1345/1346. Explicit movement receipts:
## a committed batch can open one window; selecting a card is not a move.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const FRAME := "pc_native_mougong_movement"
const ASK := "pc_native_mougong_movement_choice"
const HUAN := "mou_huanshi"
const HONG := "mou_hongyuan"
const MING := "mou_mingzhe"
const TU := "mou_tuxi"
const DENG := "mou_dengfeng"
const DENG_EQUIP := "deng_equip"
const DENG_EQUIP_LIMIT := 2


static func _frame(sim, actor: int, skill: String, stage: String, extra := {}) -> void:
	var fields := {"source": actor, "target": -1, "effect": skill, "step": stage}
	fields.merge(extra, true)
	sim._new_frame(FRAME, fields)


static func _enqueue(sim, actor: int, kind: String, data: Dictionary) -> void:
	var rows: Array = sim._v5_state.get("b32_moves_pending", [])
	rows.append({"actor": actor, "kind": kind, "data": data})
	sim._v5_state.b32_moves_pending = rows


static func begin_move(sim, deferred_limit := -1) -> void:
	sim._b32_move_stack.append({"losses": {}, "discard_owner": deferred_limit})


static func end_move(sim) -> void:
	if sim._b32_move_stack.is_empty():
		return
	var batch: Dictionary = sim._b32_move_stack.pop_back()
	for owner: int in batch.losses:
		var pieces: Array = batch.losses[owner]
		if owner == int(batch.discard_owner):
			var discards: Array = sim._hero_turn.get("b32_limit_cards", [])
			discards.append_array(pieces)
			sim._hero_turn.b32_limit_cards = discards
		else:
			_publish_loss(sim, owner, pieces)


static func finish_limit(sim, actor: int) -> bool:
	if not sim._hero_turn.has("b32_limit_cards"):
		return false
	var ids: Array = sim._hero_turn.b32_limit_cards
	sim._hero_turn.erase("b32_limit_cards")
	_publish_loss(sim, actor, ids)
	return sim._v5_state.has("b32_moves_pending")


static func note_loss(sim, owner: int, id: int, detached_judgment := false) -> void:
	if sim._active < 0 or not sim._present(owner):
		return
	var p: Dictionary = sim._players[owner]
	if not detached_judgment and not sim._is_hand_material(owner, id) and not sim._equip_slots().any(func(slot: String) -> bool: return int(p.get(slot, -1)) == id):
		return
	if not sim._b32_move_stack.is_empty():
		var batch: Dictionary = sim._b32_move_stack.back()
		var ids: Array = batch.losses.get(owner, [])
		ids.append(id)
		batch.losses[owner] = ids
	else:
		_publish_loss(sim, owner, [id])


static func _publish_loss(sim, owner: int, ids: Array) -> void:
	if ids.is_empty() or not sim._present(owner):
		return
	sim._native_sp_group_loss(owner, ids)
	if owner != sim._active and sim._has_skill(owner, MING):
		var nonbasic := ids.any(func(id: int) -> bool: return C.definition(sim._cards[id].type).get("kind", "") != "basic")
		_enqueue(sim, owner, "ming_peer", {"nonbasic": nonbasic})
	if ids.size() >= 2:
		for peer: int in Ledger.seats(sim, sim._active):
			if peer != owner and _ready(sim, peer, HONG):
				_enqueue(sim, peer, "hong_loss", {"target": owner})


static func note_gain(sim, actor: int, ids: Array, source_skill: String) -> void:
	if sim._active < 0 or sim._phase in ["setup", "opening_hand", "hero_setup", "finished"] or ids.is_empty() or not sim._present(actor):
		return
	sim._native_sp_group_gain(actor, ids, source_skill)
	if actor == sim._active and source_skill != TU and sim._has_skill(actor, TU) and _tu_uses(sim, actor) < 2:
		_enqueue(sim, actor, "tu_pay", {"cards": ids.duplicate(), "picked": []})
	if ids.size() >= 2 and _ready(sim, actor, HONG):
		_enqueue(sim, actor, "hong_gain", {"targets": []})


static func _tu_uses(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	return int(p.get("b32_tu_uses", 0)) if int(p.get("b32_tu_turn", -1)) == sim._turn else 0


static func _ready(sim, actor: int, skill: String) -> bool:
	return sim._present(actor) and sim._has_skill(actor, skill) and int(sim._players[actor].get("charge", 0)) > 0


static func flush(sim) -> bool:
	if not sim._frames.is_empty() and sim._frames.back().kind == FRAME:
		return false
	var queue: Array = sim._v5_state.get("b32_moves_pending", [])
	while not queue.is_empty():
		var row: Dictionary = queue.pop_front()
		if queue.is_empty():
			sim._v5_state.erase("b32_moves_pending")
		var owner := int(row.actor)
		if not sim._present(owner):
			continue
		var p: Dictionary = sim._players[owner]
		var ctx: Dictionary = row.data
		match String(row.kind):
			"tu_pay":
				if not sim._has_skill(owner, TU) or _tu_uses(sim, owner) >= 2 or sim._active != owner:
					continue
				ctx.cards = ctx.cards.filter(func(id: int) -> bool: return p.hand.has(id))
				if ctx.cards.is_empty():
					continue
				_frame(sim, owner, TU, row.kind, ctx)
			"hong_gain", "hong_loss":
				if not _ready(sim, owner, HONG) or (ctx.has("target") and not sim._present(int(ctx.target))):
					continue
				_frame(sim, owner, HONG, row.kind, ctx)
			"ming_peer":
				if not sim._has_skill(owner, MING):
					continue
				if int(p.get("b32_ming_round", -1)) != sim._round:
					p.b32_ming_round = sim._round
					p.b32_ming_uses = 0
				if int(p.b32_ming_uses) >= 2:
					continue
				p.b32_ming_uses += 1
				_frame(sim, owner, MING, row.kind, ctx)
		return true
	return false


static func offer_huanshi(sim, f: Dictionary, actor: int) -> bool:
	if not sim._native_batch02_tactics() or not sim._present(actor) or not sim._has_skill(actor, HUAN):
		return false
	if sim._deck.is_empty() and sim._discard.is_empty() and sim._players[actor].hand.is_empty():
		return false
	_frame(sim, actor, HUAN, "huan_offer", {"judge": f, "target": int(f.target)})
	return true


static func _equipment(sim, actor: int) -> Array[int]:
	var ids: Array[int] = []
	for slot: String in sim._equip_slots():
		var id := int(sim._players[actor].get(slot, -1))
		if id >= 0:
			ids.append(id)
	return ids


static func is_deng_equip(d: Dictionary) -> bool:
	return d.get("kind") == ASK and d.get("effect") == DENG and d.get("stage") == DENG_EQUIP


static func deng_equip_spec(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if (not is_deng_equip(d) or f.get("kind") != FRAME or f.get("effect") != DENG
			or f.get("step") != DENG_EQUIP or f.get("source") != d.actor or f.get("target") != d.target
			or d.actor == d.target or not sim._present(int(d.target)) or not f.get("picked", [-1]).is_empty()):
		return {}
	# Standard military cap is two. Retail reads it from the room's spell
	# data (MouDengFeng:67–76,186–198), not from the visible equipment count.
	var spec := SkillZone.exact_group(d, 0, 1346, SkillZone.EQUIP, 1)
	if not spec.is_empty():
		spec.max = DENG_EQUIP_LIMIT
	return spec


static func _deng_public_options(sim, f: Dictionary, peer: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not sim._present(peer):
		return out
	# Equip slots return to the same owner. Do not apply discard or theft
	# protection when building these public eligibility descriptors.
	for slot: String in sim._equip_slots():
		var id := int(sim._players[peer].get(slot, -1))
		if id >= 0:
			out.append(Ledger.op(sim, f, "remove_" + slot, id, peer))
	return out


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, DENG) or sim._hero_turn.used.has("b32_deng_asked"):
		return false
	sim._hero_turn.used.b32_deng_asked = true
	if Ledger.seats(sim, actor, false).is_empty():
		return false
	_frame(sim, actor, DENG, "deng_peer")
	return true


static func _sha_in_deck(sim) -> int:
	for id: int in sim._deck:
		if sim._cards[id].type == "sha":
			return id
	return -1


static func _deng_finish(sim, f: Dictionary, actor: int) -> void:
	sim._frames.pop_back()
	if f.mode in ["sha", "both"]:
		var id := _sha_in_deck(sim)
		if id >= 0:
			sim._deck.erase(id)
			sim._gain_hand(actor, id, DENG)
			sim._emit("skill_gain", {"actor": actor, "skill": DENG, "shown": sim._public_card(id), "amount": 1})
			CV.after_gain(sim, actor, 1)
	if f.mode == "both":
		CV.lose_hp(sim, actor, 1, DENG)


static func _deng_return(sim, f: Dictionary, actor: int) -> void:
	var peer := int(f.target)
	var lion := false
	var ids: Array = f.picked
	begin_move(sim)
	for id: int in ids:
		lion = sim._take(peer, id, true) or lion
	end_move(sim)
	sim._gain_hand_many(peer, ids, DENG)
	sim._emit("skill_gain", {"actor": peer, "source": actor, "skill": DENG, "amount": ids.size()})
	CV.after_gain(sim, peer, ids.size())
	if lion:
		sim._heal(peer, peer, "baiyin")
	_deng_finish(sim, f, actor)


static func _huan_replace(sim, f: Dictionary, actor: int, id: int) -> void:
	var parent: Dictionary = f.judge
	var peer := int(f.target)
	var before := int(parent.judged)
	var deck_pick := id == int(f.peek)
	var previous := Wu.face(sim, peer, before, true)
	sim._frames.pop_back()
	if deck_pick:
		sim._deck.erase(id)
		sim._discard_ordered(before, false)
	else:
		sim._take(actor, id, true)
		sim._ordering.erase(before)
		sim._gain_hand(actor, before, HUAN)
		CV.after_gain(sim, actor, 1)
	sim._ordering.append(id)
	parent.judged = id
	sim._emit("skill", {"actor": actor, "target": peer, "skill": HUAN})
	sim._emit("judge_replaced", {"actor": actor, "target": peer, "effect": parent.effect,
		"previous": previous, "shown": Wu.face(sim, peer, id, true)})


static func _targets(sim, f: Dictionary, actor: int, pool: Array, max_count: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	if f.targets.size() < max_count:
		for peer: int in pool:
			if not f.targets.has(peer):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
	if not f.targets.is_empty() or f.step == "tu_peer":
		opts.append(Ledger.op(sim, f, "commit"))
	return opts


static func _tuxi_take(sim, f: Dictionary, actor: int) -> void:
	sim._frames.pop_back()
	var obtained: Array[int] = []
	var seats := Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return f.targets.has(peer))
	for peer: int in seats:
		var cards: Array = sim._players[peer].hand
		if cards.is_empty():
			continue
		var id := int(cards[sim._rng.pick(cards.size())])
		sim._take(peer, id)
		obtained.append(id)
		sim._emit("skill_taken", {"actor": actor, "target": peer, "skill": TU, "amount": 1})
	if not obtained.is_empty():
		sim._gain_hand_many(actor, obtained, TU)
		CV.after_gain(sim, actor, obtained.size())


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"huan_offer":
			opts.append(Ledger.op(sim, f, "invoke"))
		"huan_replace":
			for id: int in sim._players[actor].hand:
				if sim._native_common_material_allowed(actor,id,false):
					opts.append(Ledger.op(sim, f, "select", id))
			if int(f.peek) >= 0:
				opts.append(Ledger.op(sim, f, "select", int(f.peek)))
		"hong_gain":
			opts = _targets(sim, f, actor, Ledger.seats(sim, actor), 2)
		"hong_loss":
			opts.append(Ledger.op(sim, f, "invoke", -1, peer))
		"ming_peer":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, actor))
			optional = false
		"tu_pay", DENG_EQUIP:
			if f.step == DENG_EQUIP and sim._native_104_skill_cast_rules():
				opts = _deng_public_options(sim, f, peer)
				if opts.is_empty():
					_deng_finish(sim, f, actor)
					return
			else:
				var pool: Array = f.cards if f.step == "tu_pay" else _equipment(sim, peer)
				if f.step == "tu_pay" or f.picked.size() < 2:
					opts = Ledger._select(sim, f, pool.filter(func(id: int) -> bool: return not f.picked.has(id)))
				if not f.picked.is_empty():
					opts.append(Ledger.op(sim, f, "commit"))
			optional = f.step == "tu_pay"
		"tu_peer":
			opts = _targets(sim, f, actor, Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return not sim._players[seat].hand.is_empty()), int(f.amount))
			optional = false
		"deng_peer":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, actor, false))
		"deng_mode":
			var modes: Array = ["sha", "both"] if _equipment(sim, peer).is_empty() else ["equip", "sha", "both"]
			for mode: String in modes:
				var op: Dictionary = sim._opt("deng_mode", -1, peer, mode, DENG)
				op.label = {"equip": "令其将至多两张装备收回手牌", "sha": "从牌堆中获得一张杀", "both": "背水：执行两项，然后失去1点体力"}[mode]
				opts.append(op)
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if sim._choice.is_empty():
		return
	if f.step in ["huan_offer", "huan_replace"]:
		sim._choice.shown = Wu.face(sim, peer, int(f.judge.judged), true)
		sim._choice.judgment_effect = f.judge.effect
		if f.has("peek") and int(f.peek) >= 0:
			sim._choice.materials = [sim._public_card(int(f.peek))]
	if f.step == DENG_EQUIP and not sim._native_104_skill_cast_rules():
		sim._choice.materials = _equipment(sim, peer).map(func(id: int) -> Dictionary: return sim._public_card(id))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"huan_offer":
			sim._replenish_deck()
			f.peek = -1 if sim._deck.is_empty() else int(sim._deck[0])
			f.step = "huan_replace"
		"huan_replace":
			_huan_replace(sim, f, actor, int(op.card))
		"hong_gain", "tu_peer":
			if op.action == "choose_peer":
				f.targets.append(int(op.target))
			elif f.step == "tu_peer":
				_tuxi_take(sim, f, actor)
			else:
				sim._frames.pop_back()
				Ledger.skill(sim, actor, HONG)
				sim._native_mou_charge(actor, -1, HONG)
				for peer: int in Ledger.seats(sim, sim._active):
					if peer in f.targets:
						sim._draw(peer, 1)
		"hong_loss":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, HONG)
			sim._native_mou_charge(actor, -1, HONG)
			sim._draw(int(f.target), 1)
		"ming_peer":
			var peer := int(op.target)
			sim._frames.pop_back()
			sim._emit("skill", {"actor": actor, "target": peer, "skill": MING})
			if sim._players[peer].has("charge_cap"):
				sim._native_mou_charge(peer, 1, MING)
			if f.nonbasic:
				sim._draw(peer, 1)
		"tu_pay", DENG_EQUIP:
			if f.step == DENG_EQUIP and sim._native_104_skill_cast_rules():
				if op.action != "pc_zone_group":
					return
				f.picked = op.zone_choices.map(func(offer: Dictionary) -> int: return int(offer.card))
				_deng_return(sim, f, actor)
			elif op.action == "select":
				f.picked.append(int(op.card))
			elif f.step == DENG_EQUIP:
				_deng_return(sim, f, actor)
			else:
				var p: Dictionary = sim._players[actor]
				p.b32_tu_uses = _tu_uses(sim, actor) + 1
				p.b32_tu_turn = sim._turn
				Ledger.skill(sim, actor, TU)
				begin_move(sim)
				for id: int in f.picked:
					sim._take(actor, id)
					sim._to_discard(id)
				end_move(sim)
				f.targets = []
				f.amount = f.picked.size()
				f.step = "tu_peer"
		"deng_peer":
			f.target = int(op.target)
			f.step = "deng_mode"
		"deng_mode":
			f.mode = String(op.effective)
			sim._emit("skill", {"actor": actor, "target": f.target, "skill": DENG})
			if f.mode in ["equip", "both"] and not _equipment(sim, int(f.target)).is_empty():
				f.picked = []
				f.step = DENG_EQUIP
			else:
				_deng_finish(sim, f, actor)
