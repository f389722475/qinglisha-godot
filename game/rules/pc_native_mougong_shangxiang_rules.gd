extends RefCounted
## Native 1668–1670. 1 pending / 2 failed / 3 armor success / 4 equipment success.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const NativeCard := preload("res://rules/pc_native_card_skill_rules.gd")
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_mougong_shangxiang"
const ASK := "pc_native_mougong_shangxiang_choice"
const YIN := "mou_jieyin"
const ZHU := "mou_liangzhu"
const JI := "mou_xiaoji"


static func _peer(sim, actor: int) -> int:
	return int(sim._players[actor].get("b24_mate", -1))


static func _level(sim, actor: int) -> int:
	return int(sim._players[actor].get("b24_level", 1))


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _start(sim, actor: int, skill: String, stage: String, target := -1, fields: Dictionary = {}) -> void:
	var frame := {"source": actor, "target": target, "effect": skill, "step": stage}
	frame.merge(fields, true)
	sim._new_frame(FRAME, frame)


static func setup(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[actor]
		if not p.get("b24_setup", false) and sim._has_skill(actor, YIN):
			p.b24_setup = true
			if not Ledger.seats(sim, actor, false).is_empty():
				_start(sim, actor, YIN, "jieyin_bind")
				return true
	return false


static func _mission(sim, actor: int, level: int, peer: int) -> void:
	sim._players[actor].b24_level = level
	sim._emit("skill_mission", {"actor": actor, "target": peer, "skill": YIN,
		"outcome": "failure" if level == 2 else "success", "level": level})


static func _success(sim, actor: int, peer: int) -> void:
	if _level(sim, actor) != 1 or not sim._has_skill(actor, YIN):
		return
	var p: Dictionary = sim._players[peer]
	if int(p.get("b4_shield", 0)) >= 5:
		_mission(sim, actor, 3, peer)
		return
	var equips := 0
	for slot: String in sim._equip_slots():
		equips += int(int(p.get(slot, -1)) >= 0)
	if equips >= 4:
		_mission(sim, actor, 4, peer)


static func _fail(sim, actor: int, mate_died: bool) -> void:
	if _level(sim, actor) != 1:
		return
	var p: Dictionary = sim._players[actor]
	var peer := _peer(sim, actor)
	p.erase("b24_mate")
	_mission(sim, actor, 2, peer)
	if mate_died:
		Reaction._vital_loss(sim, actor, YIN)
	if not sim._present(actor):
		return
	var hearts: Array[int] = p.hand.filter(func(id: int) -> bool: return Wu.suit(sim, actor, id) == "heart")
	for id: int in hearts:
		sim._discard_held(actor, id, "recast")
	if not hearts.is_empty():
		sim._emit("skill_recast", {"actor": actor, "skill": YIN, "amount": hearts.size()})
		sim._draw(actor, hearts.size())
	sim._draw(actor, 2)


static func observe(sim, kind: String, ev: Dictionary) -> void:
	if kind in ["equip", "shield_change"]:
		var peer := int(ev.actor)
		for actor: int in Ledger.seats(sim, sim._active):
			if _peer(sim, actor) == peer:
				_success(sim, actor, peer)
	elif kind == "heal" and int(ev.amount) > 0:
		var healed := int(ev.target)
		for actor: int in Ledger.seats(sim, sim._active):
			var peer := _peer(sim, actor)
			if ((healed != peer and healed != actor) or peer < 0 or not sim._present(peer)
					or sim._effective_faction(actor) != "蜀" or not sim._has_skill(actor, ZHU)):
				continue
			Ledger.skill(sim, actor, ZHU)
			sim._draw(peer if healed == actor else actor, 1)
	elif kind == "faction_changed" and ev.faction == "吴":
		var actor := int(ev.actor)
		if sim._has_skill(actor, YIN):
			_fail(sim, actor, false)


static func on_death(sim, seat: int) -> void:
	for actor: int in Ledger.seats(sim, sim._active):
		if _peer(sim, actor) != seat:
			continue
		if sim._has_skill(actor, YIN) and _level(sim, actor) == 1:
			Ledger.skill(sim, actor, YIN)
			_fail(sim, actor, true)
		else:
			sim._players[actor].erase("b24_mate")


static func play_open(sim, seat: int) -> bool:
	for actor: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[actor]
		if (_peer(sim, actor) == seat and _level(sim, actor) == 1
				and int(p.get("b24_yin_phase", -1)) != _phase(sim) and sim._has_skill(actor, YIN)):
			p.b24_yin_phase = _phase(sim)
			_start(sim, actor, YIN, "jieyin_branch", seat)
			return true
	return false


static func wants_play_end(sim, actor: int) -> bool:
	return sim._effective_faction(actor) == "蜀" and sim._has_skill(actor, ZHU)


static func _equip_choices(sim, actor: int) -> Array[int]:
	var pool := Shi._pool(sim, func(id: int) -> bool:
		var slot := String(C.definition(sim._cards[id].type).get("kind", ""))
		return slot in sim._equip_slots(), true)
	var choices: Array[int] = []
	for _i in mini(3, pool.size()):
		choices.append(int(pool.pop_at(sim._rng.pick(pool.size()))))
	return choices


static func at_play_end(sim, actor: int) -> bool:
	if (not sim._present(actor) or not wants_play_end(sim, actor)
			or int(sim._hero_turn.get("b24_ended_phase", -1)) == _phase(sim)):
		return false
	sim._hero_turn.b24_ended_phase = _phase(sim)
	if sim._can_recover(actor):
		Ledger.skill(sim, actor, ZHU)
		sim._heal(actor, actor, ZHU)
		return true
	var peer := _peer(sim, actor)
	if peer < 0 or not sim._present(peer):
		return false
	var offer := _equip_choices(sim, actor)
	if offer.is_empty():
		return false
	Ledger.skill(sim, actor, ZHU)
	_start(sim, actor, ZHU, "liangzhu_equip", peer, {"offer": offer})
	return true


static func equip_lost(sim, seat: int) -> void:
	var queue: Array = sim._v5_state.get("b24_xiao_queue", [])
	for actor: int in Ledger.seats(sim, sim._active):
		if (actor == seat or (_peer(sim, actor) == seat and _level(sim, actor) >= 3)) and sim._has_skill(actor, JI):
			queue.append({"actor": actor, "level": _level(sim, actor)})
	if not queue.is_empty():
		sim._v5_state.b24_xiao_queue = queue


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b24_xiao_queue", [])
	while not queue.is_empty():
		var item: Dictionary = queue.pop_front()
		var actor := int(item.actor)
		if not sim._present(actor) or not sim._has_skill(actor, JI):
			continue
		var p: Dictionary = sim._players[actor]
		var first: bool = int(p.get("b24_xiao_round", -1)) != sim._round
		p.b24_xiao_round = sim._round
		Ledger.skill(sim, actor, JI)
		sim._draw(actor, 2)
		match int(item.level):
			2:
				if not _field_peers(sim, actor).is_empty():
					_start(sim, actor, JI, "xiaoji_peer")
			3:
				if first:
					Shi._shield(sim, actor, 1, JI)
			4:
				p.b24_xiao_sha = sha_bonus(sim, actor) + 1
				p.b24_xiao_turn = sim._turn
		return true
	sim._v5_state.erase("b24_xiao_queue")
	return false


static func sha_bonus(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	return int(p.get("b24_xiao_sha", 0)) if int(p.get("b24_xiao_turn", -1)) == sim._turn else 0


static func project(sim, actor: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has("b24_setup"):
		state.xiaoji_level = _level(sim, actor)
		if _peer(sim, actor) >= 0:
			state.jieyin_peer = _peer(sim, actor)
		if p.has("b8_faction"):
			state.profile.faction = sim._effective_faction(actor)


static func _field(sim, actor: int, peer: int) -> Array[Dictionary]:
	var options: Array[Dictionary] = sim._zone_choices(peer, true, actor)
	return options.filter(func(op: Dictionary) -> bool: return op.action != "hidden")


static func _field_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor).filter(func(peer: int) -> bool: return not _field(sim, actor, peer).is_empty())


static func _loot(sim, f: Dictionary, actor: int, peer: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	if not sim._present(peer):
		return opts
	var p: Dictionary = sim._players[peer]
	if p.hand.any(func(id: int) -> bool: return not f.loot.has(id)):
		var op := Ledger.op(sim, f, "jieyin_blind")
		op.label = "选一张暗手牌"
		opts.append(op)
	for slot: String in sim._equip_slots():
		var id := int(p.get(slot, -1))
		if id < 0 or f.loot.has(id) or NativeCard.can_protect(sim, peer, actor, slot):
			continue
		var op: Dictionary = sim._opt("jieyin_take_equip", -1, peer, slot, YIN)
		op.field_id = id
		op.label = "选【%s】" % C.card_name(sim._cards[id].type)
		opts.append(op)
	return opts


static func _finish_loot(sim, f: Dictionary, actor: int, peer: int) -> void:
	f.step = "jieyin_go_wu"
	if not sim._present(peer) or f.loot.is_empty():
		return
	for id: int in f.loot:
		if Ledger.he(sim, peer).has(id):
			Ledger.give(sim, peer, actor, id, YIN)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var peer := int(f.target)
	var opts: Array[Dictionary] = []
	var optional := false
	match String(f.step):
		"jieyin_bind":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, actor, false))
		"jieyin_branch":
			if not sim._present(peer):
				sim._frames.pop_back()
				return
			for choice: Array in [["jieyin_armor", "令结姻角色获得1点护甲"], ["jieyin_take", "选取结姻角色的牌，然后变更为吴"]]:
				var op := Ledger.op(sim, f, choice[0])
				op.label = choice[1]
				opts.append(op)
		"jieyin_loot":
			if f.loot.size() < int(f.limit):
				opts = _loot(sim, f, actor, peer)
			if not f.loot.is_empty():
				var commit := Ledger.op(sim, f, "commit")
				commit.label = "获得所选%d张牌" % f.loot.size()
				opts.append(commit)
			if opts.is_empty():
				_finish_loot(sim, f, actor, peer)
				return
		"jieyin_go_wu":
			sim._frames.pop_back()
			sim._players[actor].b8_faction = "吴"
			sim._emit("faction_changed", {"actor": actor, "faction": "吴", "skill": YIN})
			return
		"liangzhu_equip":
			for id: int in f.offer:
				if not sim._deck.has(id) and not sim._discard.has(id):
					continue
				var op: Dictionary = sim._opt("liangzhu_pick", -1, peer, str(id), ZHU)
				var face: Dictionary = sim._cards[id]
				op.label = "交给【%s %s%s】" % [C.card_name(face.type), C.SUITS[face.suit], C.RANKS[int(face.rank)]]
				opts.append(op)
		"xiaoji_peer":
			opts = Ledger._peers(sim, f, _field_peers(sim, actor))
			optional = true
		"xiaoji_field":
			opts = _field(sim, actor, peer)
		_:
			sim._frames.pop_back()
			return
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty() and f.step == "jieyin_loot":
		sim._choice.pick_limit = int(f.limit)
		sim._choice.selected_count = f.loot.size()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	var peer := int(f.target)
	match String(f.step):
		"jieyin_bind":
			peer = int(op.target)
			sim._frames.pop_back()
			sim._players[actor].b24_mate = peer
			Ledger.skill(sim, actor, YIN)
			sim._emit("skill_mark", {"actor": peer, "source": actor, "skill": YIN, "mark": "结姻", "amount": 1})
			_success(sim, actor, peer)
		"jieyin_branch":
			Ledger.skill(sim, actor, YIN)
			if op.action == "jieyin_armor":
				sim._frames.pop_back()
				Shi._shield(sim, peer, 1, YIN)
			else:
				f.limit = mini(int(sim._round), 3)
				f.loot = []
				f.step = "jieyin_loot"
		"jieyin_loot":
			if op.action == "commit":
				_finish_loot(sim, f, actor, peer)
			elif op.action == "jieyin_take_equip":
				f.loot.append(int(op.field_id))
			else:
				var hand: Array = sim._players[peer].hand.filter(func(id: int) -> bool: return not f.loot.has(id))
				if not hand.is_empty():
					f.loot.append(int(hand[sim._rng.pick(hand.size())]))
		"liangzhu_equip":
			sim._frames.pop_back()
			var id := int(op.effective)
			if sim._present(peer):
				Shi._pull(sim, id)
				sim._gain_hand(peer, id, ZHU)
				sim._emit("skill_gain", {"actor": peer, "source": actor, "skill": ZHU, "amount": 1, "shown": sim._public_card(id)})
				CV.after_gain(sim, peer, 1)
				var slot := String(C.definition(sim._cards[id].type).kind)
				if int(sim._players[peer].get(slot, -1)) < 0 and not sim._native_area_closed(peer, slot) and sim._native_material_allowed(peer, id):
					sim._play_card(peer, peer, id, sim._cards[id].type, "", -1, false)
		"xiaoji_peer":
			f.target = int(op.target)
			f.step = "xiaoji_field"
		"xiaoji_field":
			sim._frames.pop_back()
			sim._remove_zone_card(peer, op, JI, actor)
