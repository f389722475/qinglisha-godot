extends SceneTree

const K := preload("res://rules/match_kernel.gd")
const R := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const C := preload("res://content/identity_catalog.gd")
const A := C.Advanced
const HEROES := ["zhangfei", "guanyu", "zhaoyun", "ganning"]
const LEAD := "zhangfei"
const FILL := ["club", 6, "lebu"]
const SHA := ["club", 7, "sha"]
var checks := 0
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAILED: ", note)


func _fixture(rule: String, hands: Dictionary, tail: Array = [], hp: Array = [], smith := -1, faces: Dictionary = {}) -> K:
	var deck: Array = []
	for seat in 4:
		var hand: Array = hands.get(seat, [])
		deck.append_array(hand)
		for i in range(hand.size(), 4):
			deck.append(FILL)
	deck.append_array(tail)
	for i in 70:
		deck.append(FILL)
	var setup := {"heroes": HEROES, "deck": deck}
	if rule != A.MYTH:
		setup.roles = ["zhu", "fan", "nei", "zhong"]
	if not hp.is_empty():
		setup.hp = hp
	if smith >= 0:
		setup.quchong = smith
	if not faces.is_empty():
		setup.quchong_faces = faces
	var sim := K.new()
	_check(sim.start_card_lab(51211, LEAD, rule, setup), "initial fixture " + rule)
	return sim


func _dec(sim: K) -> Dictionary:
	return sim.view_for(sim.waiting_seat()).decision if sim.waiting_seat() >= 0 else {}


func _events(sim: K, kind: String, effect := "") -> Array:
	return sim.view_for(0).events.filter(func(ev: Dictionary) -> bool:
		return ev.kind == kind and (effect.is_empty() or ev.get("card") == effect))


func _push(sim: K, d: Dictionary, op: Dictionary) -> bool:
	var ok := bool(sim.submit(int(d.actor), int(d.request_id), int(d.revision), op.id).ok)
	_check(ok and sim.audit_zones().is_empty(), "offered move preserves every entity: " + String(op.id))
	return ok


func _send(sim: K, kind: String, action: String, effect := "", target := -2, skill := "") -> bool:
	var d := _dec(sim)
	if d.get("kind") == kind:
		for op: Dictionary in d.options:
			if (op.action == action and (effect.is_empty() or op.effective == effect)
					and (target == -2 or int(op.target) == target) and (skill.is_empty() or op.skill == skill)):
				return _push(sim, d, op)
	_check(false, "expected %s %s %s target=%d skill=%s; got %s" % [kind, action, effect, target, skill, d])
	return false


func _skip(sim: K, seat: int) -> bool:
	if sim.waiting_seat() != seat:
		_check(false, "skip incorrect seat " + str(seat))
		return false
	if not _send(sim, "play", "end"):
		return false
	while _dec(sim).get("kind") == "discard" and sim.waiting_seat() == seat:
		var d := _dec(sim)
		var hand: Array = sim.view_for(seat).hand
		var fillers := hand.filter(func(card: Dictionary) -> bool: return card.type == FILL[2])
		var id := int((fillers[0] if not fillers.is_empty() else hand[0]).id)
		var op: Dictionary = d.options.filter(func(x: Dictionary) -> bool: return x.card == id)[0]
		if not _push(sim, d, op):
			return false
	return true


func _rotate(sim: K) -> bool:
	for seat in [0, 1, 2, 3]:
		if not _skip(sim, seat):
			return false
	return true


func _replay(sim: K) -> void:
	var record := sim.replay_record()
	_check(R.validate_replay(JSON.parse_string(JSON.stringify(record))).ok, "full JSON action log and replay fingerprint")


func _equipment_moves() -> void:
	var sim := _fixture(A.SIEGE, {
		0: [["heart", 1, A.JINJI], ["club", 1, "baiyin"], ["heart", 5, "chitu"], ["diamond", 5, "muniu"]],
		1: [["spade", 3, "guohe"], ["diamond", 3, "shunshou"]]}, [["spade", 2, "bagua"], FILL], [3, 4, 4, 4])
	for name: String in ["baiyin", "chitu", "muniu", A.JINJI]:
		if not _send(sim, "play", "use", name):
			return
	var own: Dictionary = sim.view_for(0).players[0]
	_check(own.armor.is_empty() and own.offensive_mount.is_empty() and own.treasure.is_empty() and own.hp == 4
		and own.vehicle_durability == 2, "vehicle strips all other equipped slots before completing Silver Lion recovery")
	if not _send(sim, "play", "use", "bagua"):
		return
	_check(_events(sim, "equip_rejected", "bagua").size() == 1 and sim.view_for(0).players[0].armor.is_empty(),
		"subsequent equipment goes to discard, not to a slot on the vehicle")
	if not _skip(sim, 0) or not _send(sim, "play", "use", "guohe", 0) or not _send(sim, "dismantle", "remove_weapon"):
		return
	_check(sim.view_for(0).players[0].vehicle_durability == 1, "dismantle prevents movement and wears one point")
	if not _send(sim, "play", "use", "shunshou", 0) or not _send(sim, "dismantle", "remove_weapon"):
		return
	_check(sim.view_for(0).players[0].weapon.is_empty() and sim.view_for(0).removed_count == 1
		and _events(sim, "card_destroyed", A.JINJI).size() == 1 and _events(sim, "snatch_taken").is_empty(),
		"last attempted theft destroys one entity without passing it to the thief")
	_replay(sim)


func _equipment_damage() -> void:
	var sim := _fixture(A.SIEGE, {0: [["heart", 1, A.JINJI], SHA, SHA], 1: [["heart", 1, A.SHOUYU]]})
	if not _send(sim, "play", "use", A.JINJI) or not _skip(sim, 0):
		return
	if not _send(sim, "play", "use", A.SHOUYU):
		return
	for seat in [1, 2, 3]:
		if not _skip(sim, seat):
			return
	if not _send(sim, "play", "use", "sha", 1) or not _send(sim, "ae_boost", "pass"):
		return
	var board := sim.view_for(0)
	_check(board.players[0].vehicle_durability == 2 and board.players[1].vehicle_durability == 2
		and board.players[1].hp == 4 and _events(sim, "damage").is_empty(),
		"optional boost is not paid on pass; guard consumes one point before damage")
	if not _send(sim, "play", "use", "sha", 1):
		return
	var boost: Dictionary = _dec(sim).options[0]
	_check(boost.amount == 2 and board.round == 2, "attack strength is computed from the active round")
	if not _send(sim, "ae_boost", "invoke", A.JINJI):
		return
	board = sim.view_for(0)
	var hits := _events(sim, "damage", "sha")
	_check(board.players[0].vehicle_durability == 1 and board.players[1].weapon.is_empty() and board.players[1].hp == 3
		and hits.size() == 1 and hits[0].amount == 1 and board.removed_count == 1,
		"3 incoming against 2 durability gives 1 HP damage and destroys the guard")
	_replay(sim)


func _foundry() -> void:
	for invalid: Dictionary in [
		{A.JINJI: ["clubs", 1]}, {A.JINJI: ["club", 0]}, {A.SHOUYU: ["heart", 12.5]}, {"sha": ["spade", 2]}
	]:
		var rejected := K.new()
		_check(not rejected.start_card_lab(51211, LEAD, A.SIEGE, {"quchong_faces": invalid}),
			"reject invalid forged-card blueprint without playing")
	var sim := _fixture(A.SIEGE, {
		0: [["spade", 2, "bagua"], ["club", 1, "zhuge"]],
		1: [["spade", 3, "guohe"], ["spade", 4, "guohe"]]}, [], [], 0, {A.JINJI: ["club", 11]})
	var first := _dec(sim)
	_check(first.kind == "ae_foundry" and first.options.any(func(op: Dictionary) -> bool:
		return (op.effective == A.JINJI and int(op.get("forge_cost", -1)) == 0
			and op.forge_suit == "club" and op.forge_rank == 11)),
		"first manufacture is free at preparation of play; vehicles are not deck draws")
	if (not _send(sim, "ae_foundry", "forge", A.JINJI, 0)
			or not _send(sim, "play", "recast", "bagua", -2, "quchong")
			or not _send(sim, "play", "recast", "zhuge", -2, "quchong")):
		return
	var before: Dictionary = sim.view_for(0).players[0]
	var id := int(before.weapon.id)
	_check(before.forge_points == 0 and before.forged_vehicles == 1 and before.vehicle_durability == 2
		and before.weapon.suit == "club" and before.weapon.rank == 11,
		"first equipment uses the saved printed face and recast is not immediate salvage")
	if not _skip(sim, 0):
		return
	_check(sim.view_for(0).players[0].forge_points == 2 and sim.view_for(0).removed_count == 2
		and _events(sim, "ae_salvaged").size() == 1, "end salvages both real discarded equipments at one point each")
	if not _send(sim, "play", "use", "guohe", 0) or not _send(sim, "dismantle", "remove_weapon"):
		return
	for seat in [1, 2, 3]:
		if not _skip(sim, seat):
			return

	var transfer := _dec(sim)
	_check(transfer.kind == "ae_foundry" and transfer.options.size() == 4
		and transfer.options.all(func(op: Dictionary) -> bool:
			return op.action == "pass" or (op.action == "move_vehicle" and op.card == id and op.target != 0)),
		"live car offers only an actual transfer to another player or cancel")
	if not _send(sim, "ae_foundry", "move_vehicle", A.JINJI, 2):
		return
	var after := sim.view_for(0)
	_check(after.players[0].weapon.is_empty() and after.players[2].weapon.id == id
		and after.players[2].vehicle_durability == 1 and after.players[0].forge_points == 2
		and after.players[2].weapon.suit == before.weapon.suit and after.players[2].weapon.rank == before.weapon.rank
		and after.removed_count == 2, "Quchong preserves the same physical object, remaining durability and balance")
	if (not _skip(sim, 0) or not _send(sim, "play", "use", "guohe", 2)
			or not _send(sim, "dismantle", "remove_weapon")):
		return
	_check(sim.view_for(0).players[2].weapon.is_empty() and sim.view_for(0).removed_count == 3,
		"after transfer, ordinary removal still wears and destroys the actual vehicle")
	for seat in [1, 2, 3]:
		if not _skip(sim, seat):
			return
	var second := _dec(sim)
	_check(second.kind == "ae_foundry" and second.options.any(func(op: Dictionary) -> bool:
		return op.effective == A.SHOUYU and int(op.get("forge_cost", -1)) == 2),
		"second manufacture costs two, not another free car")
	if not _send(sim, "ae_foundry", "forge", A.SHOUYU, 1):
		return
	after = sim.view_for(0)
	_check(after.players[1].weapon.id != id and after.players[1].vehicle_durability == 3
		and after.players[1].weapon.suit == "diamond" and after.players[1].weapon.rank == 1
		and after.players[0].forged_vehicles == 2 and after.players[0].forge_points == 0,
		"second manufacture consumes credit and uses the native default guard blueprint, not its hidden heart print")
	_replay(sim)


func _banner() -> void:
	var sim := _fixture(A.ARSENAL, {
		0: [["spade", 1, "juedou"], SHA],
		1: [["heart", 1, A.BANNER], ["spade", 2, "qinggang"], ["heart", 3, "tao"]]})
	if not _skip(sim, 0) or not _send(sim, "play", "use", A.BANNER) or not _send(sim, "play", "use", "qinggang"):
		return
	for seat in [1, 2, 3]:
		if not _skip(sim, seat):
			return
	if not _send(sim, "play", "use", "juedou", 1) or not _send(sim, "duel", "pass"):
		return
	var before: Dictionary = sim.view_for(1).players[1]
	if not _send(sim, "ae_banner", "discard") or not _send(sim, "ae_banner", "pass"):
		return
	var after: Dictionary = sim.view_for(1).players[1]
	_check(after.hp == 3 and after.hand_count == before.hand_count and after.armor.id == before.armor.id,
		"cancel after the first selected discard pays nothing and resumes normally")
	if not _send(sim, "play", "use", "sha", 1):
		return
	for slot: String in ["weapon", "armor"]:
		var d := _dec(sim)
		var id := int(after[slot].id)
		var candidates: Array = d.options.filter(func(op: Dictionary) -> bool: return op.card == id)
		if candidates.is_empty() or not _push(sim, d, candidates[0]):
			_check(false, "allowed equipment was not payable with the banner")
			return
	after = sim.view_for(1).players[1]
	_check(after.hp == 3 and after.weapon.is_empty() and after.armor.is_empty() and _events(sim, "damage_prevented", "sha").size() == 1,
		"two separately selected objects pay once and prevent all damage")
	_replay(sim)


func _tyrant() -> void:
	var sim := _fixture(A.ARSENAL, {0: [["diamond", 1, A.TYRANT], SHA, SHA], 1: [["spade", 2, "qinggang"], ["club", 1, "zhuge"]]})
	if not _skip(sim, 0) or not _send(sim, "play", "use", "qinggang"):
		return
	for seat in [1, 2, 3]:
		if not _skip(sim, seat):
			return
	if not _send(sim, "play", "use", A.TYRANT) or not _send(sim, "play", "use", "sha", 1):
		return
	if not _send(sim, "ae_abolish", "abolish_weapon", A.TYRANT, 1):
		return
	var foe: Dictionary = sim.view_for(0).players[1]
	_check(foe.weapon.is_empty() and foe.abolished_slots == ["weapon"], "abolish the occupied slot, not only its equipment portrait")
	if not _send(sim, "play", "use", "sha", 1):
		return
	_check(not _dec(sim).options.any(func(op: Dictionary) -> bool: return op.action == "abolish_weapon"),
		"already abolished slot is not offered again")
	if not _send(sim, "ae_abolish", "abolish_armor") or not _skip(sim, 0):
		return
	_check(not sim.view_for(1).players[1].has("abolished_slots") and _events(sim, "ae_slots_restored").size() == 1,
		"restore all temporary slots once at the affected seat's preparation")
	if _send(sim, "play", "use", "zhuge"):
		_replay(sim)


func _xuan() -> void:
	var sim := _fixture(A.ARSENAL, {
		0: [["spade", 9, A.XUAN], ["spade", 4, "sha", "fire"], ["spade", 3, "guohe"], ["heart", 2, "tao"]],
		1: [["spade", 1, "juedou"], ["club", 12, "jiedao"]]},
		[["heart", 12, "shan"], ["spade", 2, "bagua"]])
	if not _send(sim, "play", "use", A.XUAN):
		return
	var d := _dec(sim)
	var choices: Array = d.options.filter(func(op: Dictionary) -> bool: return op.skill == A.XUAN and op.target == 2)
	_check(choices.size() == 2 and choices.any(func(op: Dictionary) -> bool: return op.materials.size() == 3),
		"only one complete virtual use per suit, with attack range three")
	var spades: Dictionary = choices.filter(func(op: Dictionary) -> bool: return op.materials.size() == 3)[0]
	_check(not sim.submit(0, int(d.request_id), int(d.revision), spades.id + ":subset").ok, "cannot submit a partial-suit forged choice")
	if not _push(sim, d, spades):
		return
	var used: Dictionary = _events(sim, "use", "sha").back()
	_check(used.virtual and used.materials.size() == 3 and not used.has("nature") and sim.view_for(0).hand.size() == 2,
		"virtual plain Sha consumes all matching entities, leaving the other suit")
	if (not _skip(sim, 0) or not _send(sim, "play", "use", "juedou", 0)
			or not _send(sim, "duel", "respond", "sha", -2, A.XUAN)):
		return
	var answer: Dictionary = _events(sim, "respond", "sha").back()
	_check(answer.virtual and answer.materials.size() == 2 and sim.view_for(0).hand.is_empty(), "Duel response also uses the whole remaining suit")
	_replay(sim)


func _borrowed_xuan() -> void:
	var sim := _fixture(A.ARSENAL, {
		0: [["spade", 9, A.XUAN], ["heart", 3, "tao"], ["heart", 12, "shan"]],
		1: [["club", 12, "jiedao"]]})
	if not _send(sim, "play", "use", A.XUAN) or not _skip(sim, 0):
		return
	var d := _dec(sim)
	var options: Array = d.options.filter(func(op: Dictionary) -> bool:
		return op.effective == "jiedao" and op.target == 0 and int(op.get("collateral_victim", -1)) == 3)
	if options.is_empty():
		_check(false, "Borrowed Sword can point at a Xuanjian holder and a reachable victim")
		return
	if not _push(sim, d, options[0]):
		return
	d = _dec(sim)
	var heart_ids: Array = sim.view_for(0).hand.filter(func(card: Dictionary) -> bool:
		return card.suit == "heart").map(func(card: Dictionary) -> int: return int(card.id))
	options = d.options.filter(func(op: Dictionary) -> bool:
		return op.skill == A.XUAN and op.materials == heart_ids)
	if d.kind != "collateral_sha" or options.size() != 1:
		_check(false, "Borrowed Sword qualifies one whole-suit response including both red hearts")
		return
	if not _push(sim, d, options[0]):
		return
	var used: Dictionary = _events(sim, "use", "sha").back()
	_check(used.actor == 0 and used.target == 3 and used.virtual and used.materials.size() == 2
		and sim.view_for(0).players[0].weapon.type == A.XUAN and sim.view_for(0).players[3].hp == 3,
		"forced normal Sha consumes its actual materials, keeping Xuanjian with its wielder")
	_replay(sim)


func _mythic() -> void:
	var ribbon := _fixture(A.MYTH, {0: [["heart", 1, A.RIBBON], ["spade", 3, "guohe"], ["spade", 4, "guohe"], ["spade", 2, "qinggang"]]})
	if not _send(ribbon, "play", "use", A.RIBBON):
		return
	for i in 2:
		if not _send(ribbon, "play", "use", "guohe", 3) or not _send(ribbon, "dismantle", "hidden"):
			return
	if not _send(ribbon, "play", "use", "qinggang"):
		return
	_check(ribbon.view_for(0).players[3].next_draw_adjustment == -1 and ribbon.view_for(0).players[0].weapon.type == A.RIBBON,
		"enemy's second real loss marks next draw, and weapon cannot be replaced")
	for seat in [0, 1, 2]:
		if not _skip(ribbon, seat):
			return
	var draws: Array = _events(ribbon, "draw")
	_check(draws.back().actor == 3 and draws.back().amount == 1, "victim draws exactly one on the next turn")
	_replay(ribbon)

	var ring := _fixture(A.MYTH, {0: [["heart", 1, A.RING], SHA, SHA, ["heart", 3, "tao"]]})
	var before: int = ring.view_for(0).hand.size()
	if not _send(ring, "play", "use", A.RING):
		return
	_check(ring.view_for(0).hand.size() == before + 1, "equipping the ring spends one and immediately draws two")
	if not _send(ring, "play", "use", "sha", 3) or not _send(ring, "play", "use", "sha", 1):
		return
	_check(ring.view_for(0).players[0].next_draw_adjustment == 1, "only enemy damage gives the ring a next-turn draw")
	if _rotate(ring):
		draws = _events(ring, "draw")
		_check(draws.back().actor == 0 and draws.back().amount == 3, "ring's pending draw applies once at next preparation")
		_replay(ring)


func _random() -> int:
	var finished := 0
	for rule: String in A.RULESETS:
		for i in 4:
			var sim := K.new()
			var seed_value := 77291 + i * 361
			_check(sim.start_card_lab(seed_value, LEAD, rule), "shuffled " + rule)
			for n in 1800:
				var d := _dec(sim)
				if d.is_empty():
					break
				var pick := AI.pick(sim.view_for(sim.waiting_seat()))
				if pick.is_empty() or not _push(sim, d, pick):
					break
			_check(sim.finished() and sim.view_for(0).winner != "draw", "regular end for %s / %d" % [rule, seed_value])
			if sim.finished():
				finished += 1
			_replay(sim)
	return finished


func _run() -> void:
	_equipment_moves()
	_equipment_damage()
	_foundry()
	_banner()
	_tyrant()
	_xuan()
	_borrowed_xuan()
	_mythic()
	_check(_random() == 12, "all shuffled trial groups finish")
	if errors == 0:
		print("PC_ADVANCED_EQUIPMENT PASS: 7 module branches, 12 shuffled matches, %d assertions" % checks)
		quit()
	else:
		printerr("PC_ADVANCED_EQUIPMENT FAILED: ", errors, "/", checks)
		quit(1)
