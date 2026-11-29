extends RefCounted
## Retail identity 1153–1155, 1173–1174.
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const FRAME := "pc_native_mougong_sunce_zhurong"
const ASK := "pc_native_mougong_sunce_zhurong_choice"
const PLAY := "pc_native_mougong_jiang"
const JIANG := "mou_jiang"
const HUN := "mou_hunzi"
const BA := "mou_zhiba"
const LIE := "mou_lieren"
const JU := "mou_juxiang"
const OUTSIDE := [["spade", 7, "nanman"], ["club", 7, "nanman"]]


static func _frame(sim, actor: int, skill: String, stage: String, extra := {}) -> void:
	var row := {"source": actor, "target": -1, "effect": skill, "step": stage}
	row.merge(extra, true)
	sim._new_frame(FRAME, row)


static func _wu(sim, anchor: int, exclude := -1) -> Array[int]:
	return Ledger.seats(sim, anchor).filter(func(seat: int) -> bool:
		return seat != exclude and sim._effective_faction(seat) == "吴")


static func _duel_peers(sim, actor: int, already: Array = []) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return not already.has(peer) and sim._native_target_allowed(actor, peer, "juedou", false))


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _uses(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	return int(p.get("b28_jiang_uses", 0)) if int(p.get("b28_jiang_phase", -1)) == _phase(sim) else 0


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, JIANG) or sim._native_no_more_uses(actor):
		return
	var p: Dictionary = sim._players[actor]
	var limit := _wu(sim, actor).size() if p.get("b28_zhiba_used", false) else 1
	if (_uses(sim, actor) >= limit or p.hand.is_empty() or not p.hand.all(func(id: int) -> bool: return sim._native_material_allowed(actor, id))):
		return
	for peer: int in _duel_peers(sim, actor):
		opts.append(sim._opt(PLAY, -1, peer, JIANG, JIANG))


static func start_play(sim, actor: int, target: int) -> void:
	var p: Dictionary = sim._players[actor]
	p.b28_jiang_uses = _uses(sim, actor) + 1
	p.b28_jiang_phase = _phase(sim)
	var hand: Array = p.hand.duplicate()
	sim._native_virtual_trick(actor, "juedou", [target], hand, JIANG)


static func before_duel(sim, f: Dictionary) -> bool:
	if f.effect != "juedou" or f.step != "start":
		return false
	var actor := int(f.source)
	if f.get("b28_duel_extra", false) and not sim._present(actor):
		f.step = "finish"
		return true
	if f.get("b28_jiang_asked", false) or not sim._present(actor) or not sim._has_skill(actor, JIANG):
		return false
	var peers := _duel_peers(sim, actor, sim._native_declared_targets(f))
	if peers.is_empty():
		return false
	f.b28_jiang_asked = true
	_frame(sim, actor, JIANG, "jiang_extra", {"card_use": f, "peers": peers})
	return true


static func _jiang_draw(sim, owner: int, target: int) -> void:
	if sim._present(owner) and sim._has_skill(owner, JIANG):
		sim._emit("skill", {"actor": owner, "target": target, "skill": JIANG})
		sim._draw(owner, 1)


static func duel_declared(sim, f: Dictionary, declared: Array) -> void:
	if f.effect != "juedou" or f.step != "start" or f.get("b28_jiang_dealt", false):
		return
	var actor := int(f.source)
	if not sim._has_skill(actor, JIANG) and not declared.any(func(peer: int) -> bool: return sim._has_skill(peer, JIANG)):
		return
	f.b28_jiang_dealt = true
	for peer: int in declared:
		if sim._present(peer):
			_jiang_pair(sim, actor, peer)


static func _jiang_pair(sim, actor: int, peer: int) -> void:
	if sim._seat_delta(sim._active, actor) <= sim._seat_delta(sim._active, peer):
		_jiang_draw(sim, actor, peer)
		_jiang_draw(sim, peer, actor)
	else:
		_jiang_draw(sim, peer, actor)
		_jiang_draw(sim, actor, peer)


static func sha_declared(sim, f: Dictionary, peer: int) -> void:
	if not f.get("hero_red_sha", false) or not sim._present(peer):
		return
	var actor := int(f.source)
	var index := int(f.declare_index)
	if int(f.get("b28_jiang_sha", -1)) != index and (sim._has_skill(actor, JIANG) or sim._has_skill(peer, JIANG)):
		f.b28_jiang_sha = index
		_jiang_pair(sim, actor, peer)


static func offer_zhiba(sim, rescue: Dictionary) -> bool:
	var actor := int(rescue.target)
	var p: Dictionary = sim._players[actor]
	if rescue.get("b28_zhiba_asked", false) or p.get("b28_zhiba_used", false) or not sim._native_lord_eligible(actor, BA):
		return false
	rescue.b28_zhiba_asked = true
	_frame(sim, actor, BA, "zhiba_offer", {"peers": _wu(sim, sim._active, actor)})
	return true


static func awoke(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if not sim._present(actor) or p.get("b28_hunzi", false) or not sim._has_skill(actor, HUN):
		return
	p.b28_hunzi = true
	Ledger.skill(sim, actor, HUN)
	Reaction._vital_loss(sim, actor, HUN)
	if not sim._present(actor) or sim.finished():
		return
	Shi._shield(sim, actor, 1, HUN)
	sim._draw(actor, 3)
	var gained: Array = p.get("hero_gained", [])
	for key: String in ["mou_yingzi", "yinghun"]:
		if not gained.has(key):
			gained.append(key)
	p.hero_gained = gained
	sim._emit("awaken", {"actor": actor, "skill": HUN, "gained": ["mou_yingzi", "yinghun"]})


static func death_reward(sim, source: int, target: int) -> void:
	if source >= 0 or sim._frames.is_empty():
		return
	var f: Dictionary = sim._frames.back()
	if f.kind != "damage" or int(f.target) != target or not f.has("b28_zhiba_owner"):
		return
	var owner := int(f.b28_zhiba_owner)
	f.erase("b28_zhiba_owner")
	if sim._present(owner):
		sim._emit("skill", {"actor": owner, "target": target, "skill": BA})
		sim._draw(owner, 3)


static func after_sha(sim, card: Dictionary) -> void:
	if not card.has("b28_lieren_hit"):
		return
	var owner := int(card.source)
	var forbidden := int(card.b28_lieren_hit)
	if sim._present(owner) and Ledger.seats(sim, owner, false).any(func(peer: int) -> bool: return peer != forbidden):
		_frame(sim, owner, LIE, "lieren_victim", {"target": forbidden})


static func _outside(sim) -> Array:
	return sim._v5_state.get("b28_juxiang_outside", OUTSIDE)


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind != "use" or event.get("card") != "nanman":
		return
	var actor := int(event.actor)
	if sim._has_skill(actor, JU, true):
		sim._players[actor].b28_juxiang_used = sim._turn


static func nanman_guard(sim, f: Dictionary, target: int) -> bool:
	if f.effect != "nanman" or not sim._has_skill(target, JU):
		return false
	Ledger.skill(sim, target, JU)
	sim._emit("card_ineffective", {"actor": f.source, "target": target, "card": "nanman", "skill": JU})
	return true


static func take_finished_nanman(sim, f: Dictionary) -> void:
	if f.effect != "nanman":
		return
	var actor := int(f.source)
	var materials: Array = f.get("materials", [int(f.material)])
	var still_ordered := materials.filter(func(id: int) -> bool: return sim._ordering.has(id))
	if still_ordered.is_empty():
		return
	for peer: int in Ledger.seats(sim, sim._active):
		if peer == actor:
			continue
		if sim._has_skill(peer, JU):
			Ledger.skill(sim, peer, JU)
			for id: int in still_ordered:
				sim._ordering.erase(id)
				sim._gain_hand(peer, id, JU)
				sim._settle_shown_material(id, &"gain", peer)
				sim._emit("skill_taken", {"actor": peer, "target": actor, "shown": sim._public_card(id), "skill": JU, "amount": 1})
			CV.after_gain(sim, peer, still_ordered.size())
			return
		if sim._has_skill(peer, "juxiang") and int(f.material) in still_ordered and sim._cards[int(f.material)].type == "nanman":
			return # The existing standard 巨象 owns priority.


static func at_end(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, JU) or _outside(sim).is_empty():
		return false
	var p: Dictionary = sim._players[actor]
	if int(p.get("b28_juxiang_used", -1)) == sim._turn or int(p.get("b28_juxiang_asked", -1)) == sim._turn:
		return false
	p.b28_juxiang_asked = sim._turn
	_frame(sim, actor, JU, "juxiang_peer")
	return true


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"jiang_extra":
			opts = Ledger._peers(sim, f, f.peers)
		"zhiba_offer":
			var invoke: Dictionary = Ledger.op(sim, f, "invoke")
			invoke.label = "制霸：回复%d点体力并升级激昂" % f.peers.size()
			opts.append(invoke)
		"zhiba_damage":
			while int(f.cursor) < f.peers.size():
				var peer := int(f.peers[f.cursor])
				f.cursor += 1
				if sim._present(peer):
					sim._new_frame("damage", {"source": -1, "target": peer, "material": -1, "effect": BA,
						"amount": 1, "b28_zhiba_owner": actor})
					return
			sim._frames.pop_back()
			return
		"lieren_victim":
			var excluded := int(f.target)
			opts = Ledger._peers(sim, f, Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return peer != excluded))
		"juxiang_peer":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, actor))
	Ledger.ask(sim, f, actor, opts, f.step != "juxiang_peer", ASK)
	if f.step == "juxiang_peer":
		sim._choice.amount = _outside(sim).size()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"jiang_extra":
			var card: Dictionary = f.card_use
			var original: Array = sim._native_declared_targets(card)
			var peer := int(op.target)
			var peers := Ledger.seats(sim, sim._active).filter(func(seat: int) -> bool: return seat in original or seat == peer)
			card.targets = peers
			card.target = -1
			card.target_index = 0
			card.b28_duel_extra = true
			sim._frames.pop_back()
			sim._emit("skill", {"actor": actor, "target": peer, "targets": peers.duplicate(), "skill": JIANG})
			CV.lose_hp(sim, actor, 1, JIANG)
		"zhiba_offer":
			sim._players[actor].b28_zhiba_used = true
			f.cursor = 0
			f.step = "zhiba_damage"
			sim._emit("skill", {"actor": actor, "targets": f.peers.duplicate(), "skill": BA})
			if not f.peers.is_empty():
				sim._heal(actor, actor, BA, f.peers.size())
		"lieren_victim":
			sim._frames.pop_back()
			sim._emit("skill", {"actor": actor, "target": op.target, "skill": LIE})
			sim._new_frame("damage", {"source": actor, "target": int(op.target), "material": -1, "effect": LIE, "amount": 1})
		"juxiang_peer":
			var pool := _outside(sim).duplicate()
			var print_data: Array = pool.pop_at(sim._rng.pick(pool.size()))
			sim._v5_state.b28_juxiang_outside = pool
			var recipient := int(op.target)
			var id: int = sim._new_physical_card(print_data)
			sim._gain_hand(recipient, id, JU)
			sim._frames.pop_back()
			sim._emit("skill", {"actor": actor, "target": recipient, "skill": JU})
			sim._emit("skill_given", {"actor": actor, "target": recipient, "shown": sim._public_card(id),
				"skill": JU, "from_outside": true, "amount": 1})
			CV.after_gain(sim, recipient, 1)
