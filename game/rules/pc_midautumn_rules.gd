extends RefCounted
## Native Midautumn cards. Client configuration supplies the effect contracts,
## not the original server's AI scheduler or event-choice/target policy.

const M := preload("res://content/pc_midautumn_cards.gd")
const E := preload("res://rules/pc_event_rules.gd")
const POSSESS := "ma_possess"
const PICK := "ma_rabbit_pick"
const RAGE := "ma_jinu"
const GUARD := "ma_jianqu"
const HUNGER := "ma_hungry"


static func initialize(p: Dictionary) -> void:
	p.ma_npc = false
	p.ma_possessed = false
	p.ma_rage = false
	p.ma_rabbit_turn = 0
	p.ec_resources = {"mooncake": 3 if int(p.id) >= 6 else 2}


static func project(p: Dictionary, state: Dictionary, profile: Dictionary) -> void:
	state.npc = p.ma_npc
	state.possessed = p.ma_possessed
	state.rage = p.ma_rage
	if p.ma_npc:
		state.character_id = M.WUGANG_ID
		state.profile = M.WUGANG_PROFILE.duplicate(true)
	else:
		state.profile = profile.duplicate(true)
		state.profile.skill = ""
		state.profile.skill_name = ""
		state.profile.desc = ""
		state.profile.erase("secondary")
		state.profile.erase("secondary_name")


static func wugang(sim) -> int:
	var seat := int(sim._ma.wugang)
	return seat if seat >= 0 and sim._present(seat) else -1


static func after_departure(sim, target: int) -> void:
	var p: Dictionary = sim._players[target]
	p.ma_rage = false
	p.ma_possessed = false
	if not p.ma_npc and int(sim._ma.wugang) < 0 and int(sim._ma.pending_spawn) < 0:
		sim._ma.pending_spawn = target
	var humans: Array[Dictionary] = []
	for player: Dictionary in sim._players:
		if player.alive and not player.ma_npc:
			humans.append(player)
	if humans.size() <= 1:
		sim._finish("draw" if humans.is_empty() else String(humans[0].role))


static func spawn_pending(sim) -> void:
	var seat := int(sim._ma.pending_spawn)
	if seat < 0:
		return
	# Wait for the causal card/damage event to unwind. A saved seat reference
	# in that event must not become a reference to the replacement character.
	sim._ma.pending_spawn = -1
	sim._ma.wugang = seat
	var p: Dictionary = sim._players[seat]
	p.alive = true
	p.ma_npc = true
	p.hero = M.WUGANG
	p.role = M.WUGANG
	if p.has("ma_skills"):
		p.ma_skills.clear()
	p.hp = int(M.WUGANG_PROFILE.hp)
	p.max_hp = p.hp
	p.ec_resources = {}
	p.threat = 0
	sim._emit("ma_kun", {"target": seat})
	sim._emit("ma_npc_enter", {"actor": seat, "character_id": M.WUGANG_ID})
	for print_row: Array in M.RABBITS:
		var id: int = sim._new_physical_card(print_row[1])
		sim._cards[id].native_card_id = int(print_row[0])
		sim._deck.append(id)
	sim._rng.shuffle(sim._deck)
	sim._emit("ma_rabbits_added", {"actor": seat, "amount": M.RABBITS.size(), "card": M.RABBIT})
	if seat == int(sim._active) and sim._phase != "end":
		sim._advance_phase("end")


static func next_human(sim, seat: int) -> int:
	for i in range(1, sim._seat_count + 1):
		var next := (seat + i) % int(sim._seat_count)
		if sim._present(next) and not sim._players[next].ma_npc:
			return next
	return -1


static func npc_option(choice: Dictionary) -> Dictionary:
	# The replacement is not controlled by the original seat owner. Only a
	# mandatory settlement uses the first legal option in this local harness.
	for option: Dictionary in choice.options:
		if option.action == "pass":
			return option
	return choice.options[0]


static func rabbit_ids(sim, actor: int) -> Array[int]:
	var ids: Array[int] = []
	for id: int in sim._players[actor].hand:
		if sim._cards[id].type == M.RABBIT:
			ids.append(id)
	return ids


static func append_rabbit(sim, out: Array[Dictionary], actor: int, id: int) -> void:
	var npc := wugang(sim)
	if npc < 0 or sim._players[actor].ma_rabbit_turn == sim._turn or not sim._players[actor].hand.has(id):
		return
	for p: Dictionary in sim._players:
		if p.alive and not p.ma_npc:
			out.append(sim._opt(M.RABBIT, id, int(p.id), M.RABBIT))


static func append_possession(sim, out: Array[Dictionary], actor: int) -> void:
	var npc := wugang(sim)
	if npc >= 0 and rabbit_ids(sim, actor).size() >= 3:
		out.append(sim._opt(POSSESS, -1, npc, M.RABBIT, POSSESS))


static func gift_rabbits(sim, actor: int, npc: int, ids: Array, victim: int) -> void:
	var faces: Array[Dictionary] = []
	for id: int in ids:
		sim._take(actor, id)
		sim._players[npc].hand.append(id)
		faces.append(sim._public_card(id))
	sim._emit("ma_rabbit_gift", {"actor": actor, "target": npc, "victim": victim,
		"card": M.RABBIT, "materials": faces, "amount": ids.size()})


static func strike(sim, actor: int, op: Dictionary) -> void:
	var npc := wugang(sim)
	var victim := int(op.target)
	sim._players[actor].ma_rabbit_turn = sim._turn
	gift_rabbits(sim, actor, npc, [int(op.card)], victim)
	sim._new_frame("damage", {"source": npc, "target": victim, "effect": M.RABBIT, "material": -1, "amount": 1})


static func pick_step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var options: Array[Dictionary] = []
	for id: int in rabbit_ids(sim, actor):
		if not f.picked.has(id):
			options.append(sim._opt("pick", id, int(f.target), M.RABBIT, POSSESS))
	options.append(sim._opt("pass"))
	sim._open(PICK, actor, options, f)
	sim._choice.picked = f.picked.duplicate()


static func apply_pick(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	f.picked.append(int(op.card))
	if f.picked.size() != 3:
		return
	sim._frames.pop_back()
	var npc := int(f.target)
	gift_rabbits(sim, actor, npc, f.picked, -1)
	sim._kill(actor, npc, "possession")
	sim._players[actor].ma_possessed = true
	sim._players[actor].ma_rage = true
	sim._emit("ma_possessed", {"actor": actor, "source": npc, "skill": POSSESS})


static func prepare(sim, actor: int) -> void:
	if sim._players[actor].ma_possessed:
		sim._players[actor].ma_possessed = false
		sim._players[actor].ma_rage = false
		sim._emit("ma_possession_end", {"actor": actor})


static func guarded(p: Dictionary) -> bool:
	return p.ma_npc or p.ma_possessed


static func reduce_damage(sim, target: int, amount: int) -> int:
	if guarded(sim._players[target]):
		sim._emit("ma_guard", {"actor": target, "amount": mini(1, amount), "skill": GUARD})
		return maxi(0, amount - 1)
	return amount


static func damaged(sim, target: int) -> void:
	var p: Dictionary = sim._players[target]
	if guarded(p) and not p.ma_rage:
		p.ma_rage = true
		sim._emit("ma_rage_ready", {"actor": target, "skill": RAGE})


static func recover_dying(sim, target: int) -> bool:
	var p: Dictionary = sim._players[target]
	if not guarded(p):
		return false
	var delta := 1 - int(p.hp)
	p.hp = 1
	sim._emit("heal", {"actor": target, "target": target, "amount": delta, "card": GUARD})
	return true


static func mooncake(sim, actor: int, delta: int, effect: String) -> void:
	if sim._players[actor].ma_npc:
		return
	var current := int(sim._players[actor].ec_resources.mooncake)
	var change := maxi(delta, -current)
	if change != 0:
		E.add_resource(sim, actor, "mooncake", change, effect)


static func begin_end(sim, after_discard: bool) -> void:
	if after_discard and sim._present(sim._active):
		var amount := rabbit_ids(sim, sim._active).size()
		if amount > 0:
			mooncake(sim, sim._active, -amount, HUNGER)
	# Only one Wu Gang/possessor can have the mark. Freeze the targets of
	# this end-phase burst without including the owner or replaced seats.
	for p: Dictionary in sim._players:
		if not p.alive or not p.ma_rage:
			continue
		var actor := int(p.id)
		p.ma_rage = false
		var targets: Array[int] = []
		for offset in range(1, sim._seat_count):
			var seat := (actor + offset) % int(sim._seat_count)
			if sim._present(seat):
				targets.append(seat)
		sim._emit("ma_rage", {"actor": actor, "targets": targets.duplicate(), "skill": RAGE})
		sim._new_frame(RAGE, {"source": actor, "targets": targets, "cursor": 0})
		return


static func rage_step(sim, f: Dictionary) -> void:
	if int(f.cursor) >= f.targets.size():
		if f.step == "start":
			f.step = "cost"
			f.cursor = 0
		else:
			sim._frames.pop_back()
		return
	var target := int(f.targets[f.cursor])
	f.cursor += 1
	if not sim._present(target):
		return
	if f.step == "start":
		sim._new_frame("damage", {"source": int(f.source), "target": target, "effect": RAGE,
			"material": -1, "amount": 1})
		return
	# Treat each mooncake and each held hand/equipment card as one unit
	# for the local seeded draw without replacement. Judge/cargo are not
	# selectable. Hunger may cause an additional independent mooncake loss.
	for _i in range(4):
		var p: Dictionary = sim._players[target]
		var cards: Array = p.hand.duplicate()
		for slot: String in sim._equip_slots():
			if int(p[slot]) >= 0:
				cards.append(int(p[slot]))
		var cakes := int(p.ec_resources.get("mooncake", 0))
		if cakes + cards.size() == 0:
			break
		var index: int = sim._rng.pick(cakes + cards.size())
		if index < cakes:
			mooncake(sim, target, -1, RAGE)
		else:
			sim._discard_held(target, cards[index - cakes], RAGE)
