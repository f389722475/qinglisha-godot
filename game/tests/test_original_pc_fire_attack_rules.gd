extends SceneTree
## Verify the new card's privacy, legal material and damage source boundaries.

const Kernel := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const C := preload("res://content/identity_catalog.gd")
var _errors := 0


func _initialize() -> void:
	for route in ["pay", "no_match", "pass", "counter", "empty_self", "self_reveal"]:
		_case(route)
	_ok(C.identity_deck(C.PC_FIRE_ATTACK_RULESET).size() == C.identity_deck(C.PC_COLLATERAL_RULESET).size() + 3,
		"only v11 gains three Fire Attacks")
	print("ORIGINAL_PC_FIRE_ATTACK_RULES %s: target, private prompt, suit, Wuxie and fire damage" % ["PASS" if _errors == 0 else "FAIL"])
	quit(int(_errors > 0))


func _case(route: String) -> void:
	var deck := []
	for i in 40:
		var row: Array = ["spade", (i % 13) + 1, "shan"]
		match i:
			0: row = ["diamond", 12, "huogong"]
			1: row = ["club", 5, "bagua"]
			2, 3, 16, 17: row = ["diamond", 8, "shan"]
			4: row = ["spade", 5, "wuxie"] if route == "counter" else ["club", 5, "sha"]
			8: row = ["club", 7, "tao"]
			9: row = ["heart", 4, "sha"]
		if i == 2 and route in ["pay", "pass"]:
			row = ["club", 2, "sha"]
		deck.append(row)
	var fixture := {"deck": deck, "roles": ["zhu","fan","nei","zhong"], "heroes": ["zhangfei","zhaoyun","caocao","ganning"]}
	var sim := Kernel.new()
	var start := sim.start_match(6, "zhangfei", fixture, "disabled", false,false,false,false,false,false,false,false,true)
	if not _ok(start, route + " initial fixture"):
		return
	if route == "pay":
		var v10 := Kernel.new()
		_ok(not v10.start_match(6,"zhangfei",fixture,"disabled",true,true,true,true,true,true,true,true),
			"v10 refuses v11 physical materials")
	if not _act(sim, 0, "use", 1, 0):
		return
	if route == "empty_self":
		# This one boundary needs a shaped hand: make all but the
		# last trick public discards without changing total ownership.
		var rest: Array = sim._players[0].hand.duplicate()
		for id: int in rest:
			if id != 0:
				sim._discard_held(0, id, "fixture")
		var valid := sim._play_options(0)
		_ok(not valid.any(func(o: Dictionary) -> bool: return o.card == 0 and o.target == 0),
			"own last Fire Attack is not still a hand card when checking its target")
		return
	var target := 0 if route == "self_reveal" else 2
	if not _act(sim, 0, "use", 0, target):
		return
	if route == "counter":
		if not _act(sim, 1, "respond", 4):
			return
		_ok(_events(sim.view_for(0),"fire_show").is_empty() and _events(sim.view_for(0),"nullified").size() == 1
			and sim.waiting_seat() == 0 and sim.view_for(0).decision.kind == "play",
			"negated Fire Attack shows no card and presents no payment")
		return
	var show: Dictionary = sim.view_for(target).decision
	_ok(show.kind == "fire_show" and show.options.all(func(o: Dictionary) -> bool: return o.action == "reveal")
		and sim.view_for(1).decision.is_empty() and not sim.view_for(1).has("fire_reveal"),
		"mandatory reveal is private to the holder, with no pass or equipment selection")
	var public_id := 3 if target == 0 else 8
	if not _act(sim, target, "reveal", public_id):
		return
	var v := sim.view_for(0)
	var reveals := _events(v, "fire_show")
	_ok(reveals.size() == 1 and reveals[0].shown.id == public_id and sim._players[target].hand.has(public_id)
		and not sim._ordering.has(public_id) and not sim._discard.has(public_id)
		and sim.view_for(1).events.has(reveals[0]), "one public face; revealed material remains privately owned")
	if route == "no_match":
		_ok(v.decision.kind == "play" and not v.has("fire_reveal") and _events(v,"fire_no_hit")[0].reason == "no_match",
			"equipped club Bagua is not a hand cost; engine skips impossible payment")
	else:
		var d: Dictionary = v.decision
		var expected := [2, -1] if target == 2 else [2, 3, 16, 17, -1]
		_ok(d.kind == "fire_pay" and d.options.map(func(o: Dictionary) -> int: return o.card) == expected
			and v.fire_reveal.shown.id == public_id and sim.view_for(1).decision.is_empty(),
			"only the caster's same-suit hand materials, and optional pass")
		var before := sim.fingerprint()
		_ok(not sim.submit(0, d.request_id, d.revision, "discard:8:-1::").ok
			and not sim.submit(0, d.request_id, d.revision, "discard:1:-1::").ok and sim.fingerprint() == before,
			"wrong owner and equipment cannot be paid")
		if route == "pay":
			if not _act(sim,0,"discard",2):
				return
			var hit := _events(sim.view_for(2),"damage")
			_ok(hit.size() == 1 and hit[0].actor == 0 and hit[0].target == 2 and hit[0].nature == "fire"
				and sim._discard.has(2) and sim.waiting_seat() == 2 and sim.view_for(2).decision.kind == "jianxiong",
				"pay -> fire damage, no response dodge; correct nested damage frame")
			if not _act(sim,2,"invoke"):
				return
			_ok(sim._players[2].hand.has(0) and sim._players[2].hand.has(8) and not sim._players[2].hand.has(2)
				and sim.view_for(2).players[2].hp == 3, "Jianxiong recovers the damage trick, not the cost or shown card")
		elif route == "self_reveal":
			if not _act(sim,0,"discard",3):
				return
			_ok(sim._discard.has(3) and sim.view_for(0).players[0].hp == 3,
				"self-target may pay with the revealed card it still owns")
		elif not _act(sim,0,"pass"):
			return
		else:
			_ok(_events(sim.view_for(0),"damage").is_empty() and _events(sim.view_for(0),"fire_no_hit")[0].reason == "passed",
				"pass does not spend a cost")
	_ok(sim.audit_zones().is_empty() and Replay.validate_replay(sim.replay_record()).ok, route + " replay and zone conservation")


func _act(sim: Kernel, seat: int, action: String, card := -1, target := -1) -> bool:
	var view := sim.view_for(seat)
	for op: Dictionary in view.decision.get("options", []):
		if op.action == action and (card < 0 or op.card == card) and (target < 0 or op.target == target):
			return _ok(sim.submit(seat,view.decision.request_id,view.revision,op.id).ok, "submit " + op.id)
	return _ok(false, "missing %s %d on seat %d: %s" % [action,card,seat,view.decision])


func _events(view: Dictionary, kind: String) -> Array:
	return view.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _ok(value: bool, message: String) -> bool:
	if not value:
		push_error("FIRE ATTACK RULES " + message)
		_errors += 1
	return value
