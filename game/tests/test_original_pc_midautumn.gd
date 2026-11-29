extends SceneTree

const K := preload("res://rules/match_kernel.gd")
const R := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const C := preload("res://content/identity_catalog.gd")
const M := C.Midautumn
const H := preload("res://rules/pc_midautumn_rules.gd")
const HEROES := ["zhangfei", "guanyu", "caocao", "zhaoyun", "ganning", "huangyueying", "simayi", "daqiao"]
const SHA := ["club", 6, "sha"]
const FIRE := ["diamond", 4, "sha", "fire"]
const WINE := ["club", 3, M.LAUREL_WINE]
const XBOW := ["diamond", 1, M.CROSSBOW]
const WUZHONG := ["heart", 7, "wuzhong"]
const FILL := ["club", 6, "lebu"]
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAILED: ", message)


func _events(sim: K, kind: String, effect := "") -> Array:
	return sim.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == kind and (effect.is_empty() or e.get("card") == effect))


func _choice(sim: K) -> Dictionary:
	return sim.view_for(sim.waiting_seat()).get("decision", {})


func _points(sim: K, seat: int) -> int:
	return int(sim.view_for(0).players[seat].event_resources.get("mooncake", 0))


func _opt(sim: K, action: String, effect := "", target := -2) -> Dictionary:
	for option: Dictionary in _choice(sim).get("options", []):
		if option.action == action and (effect == "" or option.effective == effect) and (target == -2 or int(option.target) == target):
			return option
	return {}


func _apply_option(sim: K, op: Dictionary) -> bool:
	var d := _choice(sim)
	var ok := not op.is_empty() and bool(sim.submit(int(d.actor), int(d.request_id), int(d.revision), op.id).ok)
	_check(ok and sim.audit_zones().is_empty(), "accepted and conserved zones: %s / %s" % [d.get("kind"), op.get("id")])
	return ok


func _send(sim: K, action: String, effect := "", target := -2) -> bool:
	var op := _opt(sim, action, effect, target)
	if op.is_empty():
		_check(false, "missing offered action %s/%s/%d in %s" % [action, effect, target, _choice(sim).get("kind")])
		return false
	return _apply_option(sim, op)


func _setup(opening: Array, first_draw: Array, second_live: Array = [], rest: Array = [], hp0 := 4) -> Dictionary:
	var deck := opening.duplicate(true)
	for i in range(4, 35):
		deck.append(second_live[i - 8] if i >= 8 and i < 8 + second_live.size() else FILL)
	deck.append_array(first_draw)
	deck.append_array(rest)
	return {"heroes": HEROES, "hp": [hp0, 1, 4, 4, 4, 3, 3, 3], "deck": deck}


func _fixture(config: Dictionary, seed := 3119) -> K:
	var sim := K.new()
	_check(sim.start_card_lab(seed, HEROES[0], M.RULESET, config), "eight-seat fixture accepted")
	return sim


func _replay(sim: K, allow_fixture := true) -> void:
	var record: Dictionary = JSON.parse_string(JSON.stringify(sim.replay_record()))
	var result := R.validate_replay(record, allow_fixture)
	_check(record.mode == M.MODE and record.deck_sha256 == M.DECK_SHA and result.ok,
		"mode-bound JSON replay including shuffle, NPC and mooncakes: " + str(result.get("reason", "")))
	record.deck_sha256 = "0".repeat(64)
	_check(R.mode_id(record).is_empty(), "wrong group-202 deck recipe pin rejected")


func _initial_and_spawn(sim: K) -> bool:
	var before := sim.view_for(0)
	_check(before.players.size() == 8 and before.lord == -1
		and before.players.map(func(p: Dictionary) -> int: return p.hand_count) == [6, 4, 4, 4, 4, 5, 5, 5]
		and before.players.map(func(p: Dictionary) -> int: return p.event_resources.mooncake) == [2, 2, 2, 2, 2, 2, 3, 3],
		"eight seats, no lord, initial extra cards and mooncakes")
	_check(sim._cards.all(func(c: Dictionary) -> bool: return c.type != M.RABBIT), "no rabbits before Wu Gang")
	if not _send(sim, "use", "sha", 1):
		return false
	var seat: Dictionary = sim.view_for(0).players[1]
	var order := _events(sim, "ma_kun")
	var spawned := _events(sim, "ma_npc_enter")
	_check(order.size() == 1 and spawned.size() == 1 and seat.npc and seat.alive and seat.hp == 2
		and seat.character_id == 4017 and seat.hand_count == 0 and C.player_name(seat) == "吴刚",
		"first human death causes one Kun and installs actual native Wu Gang")
	var rabbits: Array = sim._cards.filter(func(c: Dictionary) -> bool: return c.type == M.RABBIT)
	_check(rabbits.map(func(c: Dictionary) -> int: return c.native_card_id) == range(5101, 5113)
		and rabbits.all(func(c: Dictionary) -> bool: return sim._deck.has(c.id)),
		"应祷 inserts twelve exact native physical IDs into the current draw pile")
	return seat.npc and rabbits.size() == 12


func _pass_turn(sim: K) -> bool:
	var initial := sim._turn
	for _i in range(24):
		var d := _choice(sim)
		if sim._turn != initial or not sim._winner.is_empty():
			return true
		if d.is_empty():
			break
		var action := "end" if d.kind == "play" else ("discard" if d.kind == "discard" else "pass")
		if not _send(sim, action):
			return false
	_check(false, "pass turn did not advance")
	return false


func _gift_possess_hunger(possess: bool) -> void:
	var sim := _fixture(_setup([SHA, WINE, WUZHONG, WUZHONG], [XBOW, WUZHONG]))
	if not _initial_and_spawn(sim) or not _send(sim, "use", M.CROSSBOW) or not _send(sim, "use", M.LAUREL_WINE):
		return
	for _i in range(3):
		if not _send(sim, "use", "wuzhong"):
			return
	_check(H.rabbit_ids(sim, 0).size() == 6 and _points(sim, 0) == 3 and sim.view_for(0).players[0].wine_ready,
		"native Rabbits drawn normally; offensive Laurel Wine adds exactly one mooncake")
	_check(_opt(sim, M.RABBIT, M.RABBIT, 1).is_empty(), "cannot direct Wu Gang to hit himself")
	var strike := _opt(sim, M.RABBIT, M.RABBIT, 2)
	if not _apply_option(sim, strike):
		return
	var hit := _events(sim, "damage", M.RABBIT)
	_check(hit.size() == 1 and hit[0].actor == 1 and hit[0].target == 2 and hit[0].amount == 1,
		"the physical NPC is the damage source, not the donor or source-less damage")
	_check(sim._players[1].hand.has(strike.card) and sim.view_for(1).hand.is_empty() and _points(sim, 0) == 3
		and _opt(sim, M.RABBIT).is_empty(), "gift is not discard; NPC owns the material; single card is once per turn")
	if not possess:
		if not _send(sim, "end") or not _send(sim, "discard"):
			return
		var tax := _events(sim, "ec_resource", H.HUNGER)
		_check(tax.size() == 2 and tax[0].amount == -1 and tax[1].amount == -2 and _points(sim, 0) == 0,
			"one actual hand discard and end-of-discard charge are independent, capped at available cakes")
		_check(sim._active == 2 and sim.view_for(0).players[1].npc and sim.view_for(0).players[1].alive,
			"NPC remains on the table, but its former player receives no normal turn")
		_replay(sim)
		return
	if not _send(sim, H.POSSESS) or not _send(sim, "pick"):
		return
	var d := _choice(sim)
	_check(d.kind == H.PICK and d.picked.size() == 1 and d.options.all(func(o: Dictionary) -> bool: return not d.picked.has(o.card))
		and not sim.submit(1, d.request_id, d.revision, d.options[0].id).ok,
		"no repeated material or authority from former NPC seat")
	if not _send(sim, "pass"):
		return
	_check(H.rabbit_ids(sim, 0).size() == 5 and sim.view_for(0).players[1].alive,
		"cancel before third selection moves nothing")
	if not _send(sim, H.POSSESS) or not _send(sim, "pick") or not _send(sim, "pick") or not _send(sim, "pick"):
		return
	var view := sim.view_for(0)
	var gifts := _events(sim, "ma_rabbit_gift")
	_check(gifts.size() == 2 and gifts[-1].materials.size() == 3 and gifts[-1].target == 1
		and not view.players[1].alive and view.players[0].possessed and view.players[0].rage and _points(sim, 0) == 3,
		"three physical cards transfer atomically, Wu Gang retires and the buff enters immediately")
	if not _pass_turn(sim):
		return
	var burst := _events(sim, "damage", H.RAGE)
	var cake := _events(sim, "ec_resource", H.RAGE)
	_check(burst.map(func(ev: Dictionary) -> int: return ev.target) == [2, 3, 4, 5, 6, 7]
		and burst.all(func(ev: Dictionary) -> bool: return ev.actor == 0 and ev.amount == 1),
		"possession attacks every other present seat from the possessor at turn end")
	for seat in range(2, 8):
		var loss: Array = sim.view_for(0).events.filter(func(ev: Dictionary) -> bool:
			return ev.kind == "discard" and ev.get("reason") == H.RAGE and ev.actor == seat)
		var paid := cake.filter(func(ev: Dictionary) -> bool: return ev.actor == seat)
		_check(loss.size() + paid.size() == 4 and _points(sim, seat) >= 0, "four total random losses at seat %d" % seat)
	_check(_points(sim, 0) == 1 and sim.view_for(0).players[0].possessed and not sim.view_for(0).players[0].rage,
		"hunger charges retained Rabbits and the used rage clears without ending possession")
	while sim._active != 0 and sim._turn <= 8:
		if not _pass_turn(sim):
			return
	_check(sim._active == 0 and not sim.view_for(0).players[0].possessed
		and _events(sim, "ma_possession_end").size() == 1 and _opt(sim, M.RABBIT).is_empty(),
		"expires at next own turn; Rabbits cannot be played after NPC retires")
	_replay(sim)


func _guard_and_rage() -> void:
	var tail: Array = []
	for i in range(20):
		tail.append(WINE if i % 2 == 0 else SHA)
	var sim := _fixture(_setup([XBOW, SHA, SHA, WINE], [FIRE, WINE], [WINE, WINE, SHA, SHA], tail), 913)
	if not _initial_and_spawn(sim) or not _send(sim, "use", M.CROSSBOW):
		return
	_check(not _opt(sim, "use", "sha", 3).is_empty(), "the second Sha is offered at the crossbow's range")
	if not _send(sim, "use", "sha", 1):
		return
	_check(_events(sim, "damage_prevented", "sha").size() == 1 and not sim._players[1].ma_rage and sim._players[1].hp == 2,
		"ordinary one damage is reduced to zero and doesn't latch rage")
	if not _send(sim, "use", M.LAUREL_WINE):
		return
	_check(_opt(sim, "use", M.LAUREL_WINE).is_empty(), "only one normal wine per active turn")
	if not _send(sim, "use", "sha", 1):
		return
	_check(sim._players[1].ma_rage and sim._players[1].hp == 1,
		"boosted elemental Sha does one actual damage after guard and latches rage")
	if not _pass_turn(sim):
		return
	var burst := _events(sim, "damage", H.RAGE)
	_check(burst.size() == 7 and burst.all(func(ev: Dictionary) -> bool: return ev.actor == 1),
		"NPC responds in the current turn's end phase with itself as the source")
	if not _send(sim, "use", M.LAUREL_WINE) or not _send(sim, "use", "sha", 1):
		return
	_check(sim._players[1].alive and sim._players[1].hp == 1 and _events(sim, "heal", H.GUARD).size() == 1
		and _events(sim, "ma_npc_enter").size() == 1,
		"lethal hit enters dying, Jianqu restores exactly 1; no new spawn or rabbit generation")
	_replay(sim)


func _wine_rescue() -> void:
	var sim := _fixture(_setup([WINE, ["heart", 2, "huogong"], FILL, ["spade", 3, M.LAUREL_WINE]],
		[FILL, FILL], [], [], 1))
	if (not _send(sim, "use", M.LAUREL_WINE) or not _send(sim, "use", "huogong", 0)
			or not _send(sim, "reveal") or not _send(sim, "discard")):
		return
	_check(_choice(sim).kind == "rescue" and not _opt(sim, "respond", M.LAUREL_WINE).is_empty(),
		"dying owner may use Laurel Wine despite already using wine in the active phase")
	if not _send(sim, "respond", M.LAUREL_WINE):
		return
	_check(sim.view_for(0).players[0].hp == 1 and _points(sim, 0) == 4 and _events(sim, "heal", M.LAUREL_WINE).size() == 1,
		"successfully used self-rescue Wine heals and gives one cake")
	_replay(sim)


func _shuffled(seed: int) -> void:
	var sim := K.new()
	_check(sim.start_card_lab(seed, HEROES[0], M.RULESET), "native recipe starts without fixture")
	_check(sim._cards.size() == M.PRINTS.size()
		and sim._cards.map(func(c: Dictionary) -> Array:
			var face: Array = [c.suit, c.rank, c.type]
			if c.has("nature"):
				face.append(c.nature)
			return [c.native_card_id, face]) == M.PRINTS, "every opening face retains the native card ID")
	var decisions := 0
	while sim._winner.is_empty() and decisions < 1800:
		var view := sim.view_for(sim.waiting_seat())
		var op := AI.pick(view)
		for option: Dictionary in view.get("decision", {}).get("options", []):
			if option.action == H.POSSESS or (option.action == "pick" and option.skill == H.POSSESS):
				op = option
				break
			if option.action == M.RABBIT and option.target != view.viewer:
				op = option
		if not _apply_option(sim, op):
			break
		decisions += 1
	_check(not sim._winner.is_empty() and sim._ma.wugang >= 0 and sim._cards.size() == M.PRINTS.size() + 12,
		"default deck runs to a result, with exactly one set of twelve inserted Rabbits")
	_replay(sim, false)
	print("PC_MIDAUTUMN_SHUFFLED: seed=%d decisions=%d victor=%s hash=%s" % [seed, decisions, sim._winner, sim.fingerprint()])


func _run() -> void:
	var fake := _setup([["heart", 10, M.RABBIT], WINE, WUZHONG, SHA], [XBOW, WUZHONG])
	_check(not K.new().start_card_lab(3119, HEROES[0], M.RULESET, fake), "cannot inject original hidden Rabbits into an authored opening")
	_gift_possess_hunger(false)
	_gift_possess_hunger(true)
	_guard_and_rage()
	_wine_rescue()
	_shuffled(7133)
	_shuffled(7119)
	if failures == 0:
		print("PC_MIDAUTUMN PASS: Wu Gang lifecycle, Rabbit, Laurel Wine, 2 shuffled matches; %d assertions" % checks)
	else:
		printerr("PC_MIDAUTUMN FAIL: %d of %d assertions" % [failures, checks])
	quit(0 if failures == 0 else 1)
