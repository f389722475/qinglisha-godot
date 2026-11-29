extends RefCounted
## The upgraded Cao Ren and Xiao Qiao. Existing movement and judgement
## resolvers still own physical card identity; this module only supplies choices.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Board := preload("res://rules/pc_country_wei_completion_rules.gd")
const FRAME := "pc_native_batch02_board"
const ASK := "pc_native_batch02_board_choice"
const JUDGE := "pc_native_jie_hongyan"


static func _start(sim, actor: int, key: String, extra: Dictionary = {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _skill(sim, actor: int, key: String) -> void:
	sim._emit("skill", {"actor": actor, "skill": key})


static func _opt(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func offer_jushou(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, "jie_jushou")
			or sim._hero_turn.get("turned_skip", false) or sim._hero_turn.asked.has("jie_jushou")):
		return false
	sim._hero_turn.asked.jie_jushou = true
	_start(sim, actor, "jie_jushou")
	return true


static func on_turn_over(sim, event: Dictionary) -> void:
	var seat := int(event.actor)
	# Emitted only after the actual flip, including regaining the front
	# at the turn that is skipped. Do not treat a face-down flip as an offer.
	if event.face_down or not sim._present(seat) or not sim._has_skill(seat, "jie_wei"):
		return
	if not sim._hero_turn.has("jie_wei_queue"):
		sim._hero_turn.jie_wei_queue = []
	sim._hero_turn.jie_wei_queue.append(seat)


static func flush(sim) -> bool:
	var queue: Array = sim._hero_turn.get("jie_wei_queue", [])
	if queue.is_empty():
		return false
	var actor := int(queue.pop_front())
	if (sim._present(actor) and sim._has_skill(actor, "jie_wei")
			and not sim._players[actor].hand.is_empty() and not Turn._field_moves(sim, "jie_wei").is_empty()):
		_start(sim, actor, "jie_wei", {"step": "pay"})
	return true


static func wuxie_form(sim, actor: int, id: int) -> bool:
	return sim._has_skill(actor, "jie_wei") and sim._equip_slots().any(
		func(slot: String) -> bool: return int(sim._players[actor][slot]) == id)


static func offer_tianxiang(sim, damage: Dictionary) -> bool:
	var actor := int(damage.target)
	if damage.get("b2_tianxiang_seen", false) or not sim._has_skill(actor, "jie_tianxiang"):
		return false
	damage.b2_tianxiang_seen = true
	var costs: Array = sim._players[actor].hand.filter(
		func(id: int) -> bool: return Wu.suit(sim, actor, id) == "heart")
	if costs.is_empty() or not sim._players.any(func(p: Dictionary) -> bool: return p.id != actor and p.alive):
		return false
	_start(sim, actor, "jie_tianxiang", {"step": "pay", "costs": costs, "original": int(damage.source)})
	return true


static func offer_hongyan(sim, f: Dictionary, target: int, id: int) -> bool:
	if id < 0 or Wu.suit(sim, target, id, false, true) != "heart":
		return false
	var cursor := int(f.get("b2_hongyan_cursor", 0))
	while cursor < sim._seat_count:
		var actor: int = sim._seat_offset(int(sim._active), cursor)
		cursor += 1
		if not sim._present(actor) or not sim._has_skill(actor, "jie_hongyan"):
			continue
		f.b2_hongyan_cursor = cursor
		var opts: Array[Dictionary] = []
		for suit: String in C.SUITS:
			var op: Dictionary = sim._opt("judge_suit", -1, target, suit, "jie_hongyan")
			op.suit = suit
			opts.append(op)
		sim._open(JUDGE, actor, opts, f)
		sim._choice.shown = Wu.face(sim, target, id, true)
		return true
	return false


static func change_suit(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	_skill(sim, actor, "jie_hongyan")
	f.b2_result_suit = op.suit
	sim._emit("judge_suit_changed", {"actor": actor, "target": f.target, "effect": f.effect,
		"skill": "jie_hongyan", "suit": op.suit, "shown": Wu.face(sim, int(f.target), int(f.judged), true)})


static func _finish_tianxiang(sim, f: Dictionary) -> void:
	sim._frames.pop_back()
	var peer := int(f.target)
	if not sim._present(peer):
		return
	if f.has("give"):
		var cost := int(f.give)
		if sim._discard.has(cost):
			sim._discard.erase(cost)
			sim._gain_hand(peer, cost)
			sim._emit("skill_taken", {"actor": peer, "target": f.source, "skill": f.effect,
				"shown": sim._public_card(cost), "amount": 1})
	else:
		var p: Dictionary = sim._players[peer]
		sim._draw(peer, mini(5, int(p.max_hp) - int(p.hp)))


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var options: Array[Dictionary] = []
	var optional := true
	match String(f.effect):
		"jie_jushou":
			if f.step == "pay":
				for id: int in sim._players[actor].hand:
					options.append(_opt(sim, f, "select", id))
				optional = false
			else:
				options.append(_opt(sim, f, "invoke"))
		"jie_wei":
			if f.step == "move":
				options = Turn._field_moves(sim, "jie_wei")
				optional = false
			else:
				for id: int in sim._players[actor].hand:
					options.append(_opt(sim, f, "select", id))
		"jie_tianxiang":
			match String(f.step):
				"pay":
					for id: int in f.costs:
						options.append(_opt(sim, f, "select", id))
				"target":
					for p: Dictionary in sim._players:
						var target := int(p.id)
						if target != actor and sim._present(target):
							options.append(_opt(sim, f, "select_target", -1, target))
				"effect":
					options.append(_opt(sim, f, "transfer_damage", -1, int(f.target)))
					options.append(_opt(sim, f, "lose_hp", -1, int(f.target)))
					optional = false
				"reward":
					_finish_tianxiang(sim, f)
					return
	if options.is_empty():
		sim._frames.pop_back()
		return
	if optional:
		options.append(sim._opt("pass"))
	sim._open(ASK, actor, options, f)
	sim._choice.stage = f.step


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	var key := String(f.effect)
	var id := int(op.card)
	var p: Dictionary = sim._players[actor]
	match key:
		"jie_jushou":
			if f.step != "pay":
				_skill(sim, actor, key)
				f.step = "pay"
				p.hero_face_down = not p.get("hero_face_down", false)
				sim._emit("turn_over", {"actor": actor, "face_down": p.hero_face_down, "reason": key})
				sim._draw(actor, 4)
			else:
				sim._frames.pop_back()
				var type: String = sim._cards[id].type
				var slot := String(C.definition(type).kind)
				if slot in sim._equip_slots() and not sim._native_area_closed(actor, slot):
					sim._play_card(actor, actor, id, type, "")
				else:
					sim._discard_held(actor, id, key)
		"jie_wei":
			if f.step == "move":
				sim._frames.pop_back()
				Board._move_field(sim, actor, op)
			else:
				_skill(sim, actor, key)
				f.step = "move"
				sim._discard_held(actor, id, key)
		"jie_tianxiang":
			match String(f.step):
				"pay":
					f.cost = id
					f.step = "target"
				"target":
					f.target = op.target
					f.step = "effect"
				"effect":
					sim._frames.pop_back()
					sim._frames.pop_back() # Original packet did not resolve.
					_skill(sim, actor, key)
					sim._discard_held(actor, int(f.cost), key)
					var peer := int(f.target)
					var losing: bool = op.action == "lose_hp"
					sim._emit("damage_prevented", {"actor": f.original, "target": actor,
						"reason": key, "redirected_to": peer, "lose_hp": losing})
					var reward := {"target": peer, "step": "reward"}
					if losing:
						reward.give = f.cost
					_start(sim, actor, key, reward)
					if losing:
						CV.lose_hp(sim, peer, 1, key)
					else:
						sim._new_frame("damage", {"source": f.original, "target": peer, "effect": key, "material": -1})
