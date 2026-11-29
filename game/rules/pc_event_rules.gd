extends RefCounted
## Native activity rules plug into the existing card, counter, judgment,
## damage and rescue stack. All choices remain normal kernel commands.

const E := preload("res://content/pc_event_cards.gd")
const XIANTIAN := "ec_xiantian_bagua"
const PILICHE := "ec_piliche"
const RATTAN := "ys_tengjia"


static func append_choices(sim, opts: Array[Dictionary], actor: int, id: int, effect: String) -> bool:
	if effect in E.PICK_TRICKS:
		var seats := targets(sim, actor, effect, [])
		for mask in range(1, 1 << seats.size()):
			var picked: Array[int] = []
			for i in seats.size():
				if mask & (1 << i):
					picked.append(seats[i])
			if picked.size() > 3:
				continue
			var opt: Dictionary = sim._opt("use", id, picked[0], effect)
			opt.targets = picked
			for s in picked.slice(1):
				opt.id += ":%d" % s
			opts.append(opt)
		return true
	if effect in E.GROUP_TRICKS:
		if not targets(sim, actor, effect, []).is_empty():
			opts.append(sim._opt("use", id, actor, effect))
		return true
	if effect == "ec_baozhu":
		for seat in range(sim._seat_count):
			if seat != actor and sim._present(seat):
				opts.append(sim._opt("use", id, seat, effect))
		return true
	if effect in E.FOOD or effect in E.SELF_TRICKS:
		if effect != "ec_lianji" or int(sim._players[actor].get("ec_lianji_turn", 0)) != sim._turn:
			opts.append(sim._opt("use", id, actor, effect))
		if effect == "ec_lianji":
			opts.append(sim._opt("recast", id, -1, effect))
		return true
	return false


static func targets(sim, actor: int, effect: String, declared: Array) -> Array[int]:
	var result: Array[int] = []
	if E.is_yuanshou(sim._variant):
		for allied: bool in [false, true]:
			for seat in range(sim._seat_count): # Both vanguards precede their commander.
				if not sim._present(seat) or E.allied(actor, seat) != allied:
					continue
				if (effect in E.ALLY_TRICKS and allied) or (effect in E.ENEMY_TRICKS and not allied):
					result.append(seat)
				elif effect in E.PICK_TRICKS and seat != actor and (declared.is_empty() or declared.has(seat)):
					result.append(seat)
				elif effect not in E.GROUP_TRICKS and declared.has(seat):
					result.append(seat)
	else:
		for offset in range(sim._seat_count):
			var seat: int = (actor + offset) % sim._seat_count
			if sim._present(seat):
				result.append(seat)
	return result


static func resolve(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var effect: String = f.effect
	f.step = sim._after_card_target(f)
	if effect == "ys_liangcao":
		sim._draw(target, 1)
	elif effect == "ys_shengyan":
		sim._heal(actor, target, effect)
	elif effect in E.SHA_TRICKS:
		f.step = "aoe_sha"
	elif effect in E.DODGE_TRICKS:
		f.step = "dodge"
		f.armor_used = false
	elif effect == "ec_snow":
		sim._draw(target, 1)
		add_resource(sim, target, "snowflake", 1, effect)
	elif effect == "ec_baozhu":
		var value := add_resource(sim, target, "bao", 1, effect)
		if value == 3:
			add_resource(sim, target, "bao", -3, effect)
			# A mark detonation, not direct damage from the physical card.
			sim._new_frame("damage", {"source": -1, "target": target, "material": -1,
				"amount": 3, "effect": effect, "nature": "fire"})
	elif effect in E.FOOD:
		food(sim, actor, effect, false)
	elif effect == "ec_lianji":
		f.ec_extra_play = true
	elif effect == "ec_wuku":
		draw_wuku(sim, actor)


static func add_resource(sim, actor: int, key: String, amount: int, card: String) -> int:
	var p: Dictionary = sim._players[actor]
	var resources: Dictionary = p.get("ec_resources", {})
	var total := int(resources.get(key, 0)) + amount
	resources[key] = total
	p.ec_resources = resources
	sim._emit("ec_resource", {"actor": actor, "resource": key, "card": card, "amount": amount, "total": total})
	return total


static func food(sim, actor: int, effect: String, rescue: bool) -> void:
	if rescue:
		sim._heal(actor, actor, effect)
		add_resource(sim, actor, E.FOOD[effect], 1, effect)
	elif sim._can_recover(actor):
		sim._heal(actor, actor, effect)
	else:
		add_resource(sim, actor, E.FOOD[effect], 2, effect)


static func hand_initial_wuku(sim, actor: int) -> void:
	for id: int in sim._deck:
		if sim._cards[id].type == "ec_wuku":
			sim._deck.erase(id)
			sim._players[actor].hand.append(id)
			sim._emit("ec_initial", {"actor": actor, "card": "ec_wuku", "amount": 1})
			return


static func draw_wuku(sim, actor: int) -> void:
	# Pick a configured type among types actually present, then a physical
	# copy of that type. The discard and absent weapons are not a source.
	var available := {}
	for id: int in sim._deck:
		var type: String = sim._cards[id].type
		if E.WUKU_WEIGHTS.has(type):
			if not available.has(type):
				available[type] = []
			available[type].append(id)
	if available.is_empty():
		return
	var total := 0
	for type: String in E.WUKU_WEIGHTS:
		if available.has(type):
			total += int(E.WUKU_WEIGHTS[type])
	var roll: int = sim._rng.pick(total)
	for type: String in E.WUKU_WEIGHTS:
		if available.has(type):
			var weight: int = E.WUKU_WEIGHTS[type]
			if roll < weight:
				var candidates: Array = available[type]
				var id := int(candidates[sim._rng.pick(candidates.size())])
				sim._deck.erase(id)
				sim._players[actor].hand.append(id)
				sim._emit("ec_gain", {"actor": actor, "card": "ec_wuku", "amount": 1})
				return
			roll -= weight


static func continue_play(sim, actor: int) -> void:
	if not sim._present(actor):
		return
	# A new play phase, not a new turn: resolve normal per-phase quotas
	# but preserve the per-turn combo flag and outstanding wine effect.
	sim._sha_used = 0
	sim._wine_used = false
	sim._ox_used = false
	sim._emit("ec_extra_play", {"actor": actor, "card": "ec_lianji"})
	sim._advance_phase("play")


static func offer_piliche(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var target := int(f.target)
	if actor < 0 or actor == target or not sim._present(actor) or not sim._present(target):
		return false
	if sim._equipment(actor, "weapon") != PILICHE:
		return false
	for slot: String in sim._equip_slots():
		if int(sim._players[target].get(slot, -1)) >= 0:
			f.ec_piliche_asked = true
			var opts: Array[Dictionary] = [sim._opt("strip", -1, target, PILICHE), sim._opt("pass")]
			sim._open("ec_piliche", actor, opts, f)
			return true
	return false


static func apply_piliche(sim, f: Dictionary, actor: int, strip: bool) -> void:
	if strip:
		sim._emit("skill", {"actor": actor, "skill": PILICHE})
		var target := int(f.target)
		var lion := false
		for slot: String in sim._equip_slots():
			if sim._discard_equipment(target, slot, PILICHE, true):
				lion = true
		if lion:
			sim._heal(target, target, "baiyin")
	sim._complete_damage(f)


static func resolve_xiantian(sim, f: Dictionary, actor: int, face: int) -> void:
	if face < 0:
		return
	sim._discard.append(face)
	var judged: Dictionary = sim._public_card(face)
	var good: bool = judged.suit != "spade"
	sim._emit("judge", {"actor": actor, "effect": XIANTIAN, "shown": judged, "success": good})
	if good:
		sim._emit("respond", {"actor": actor, "target": f.source, "card": "shan", "virtual": true})
		sim._dodge_succeeded(f)
