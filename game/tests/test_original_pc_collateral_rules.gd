extends SceneTree
## Exercise the new decision boundaries, not a second suite for ordinary Sha.

const Kernel := preload("res://rules/match_kernel.gd")
const Catalog := preload("res://content/identity_catalog.gd")
const Replay := preload("res://rules/replay_codec.gd")
var _errors := 0


func _initialize() -> void:
	for route in ["use_sha", "pass", "no_sha", "counter", "counter_counter", "converted_armor", "converted_weapon"]:
		_case(route)
	_check(Catalog.identity_deck(Catalog.PC_COLLATERAL_RULESET).size()
		== Catalog.identity_deck(Catalog.PC_SNATCH_RULESET).size() + 2, "only v10 gains two physical copies")
	print("ORIGINAL_PC_COLLATERAL_RULES %s: ordered targets, Wuxie, weapon transfer and nested Sha" % ["PASS" if _errors == 0 else "FAIL"])
	quit(int(_errors > 0))


func _case(route: String) -> void:
	var deck := []
	var weapon := "qinggang" if route in ["use_sha", "converted_armor", "converted_weapon"] else "zhuge"
	var converted := route.begins_with("converted_")
	for i in 40:
		var type := "shan"
		var suit := "club"
		if i == 0: type = weapon
		if i == 1 and route in ["use_sha", "pass"]: type = "sha"
		if i == 1 and route == "converted_armor":
			type = "bagua"
			suit = "heart"
		if i == 0 and route == "converted_weapon": suit = "heart"
		if i in [4, 5]:
			type = "wuxie" if i == 5 and route == "counter_counter" else "bagua"
		if i == 12: type = "jiedao"
		if i == 13 and route in ["counter", "counter_counter"]: type = "wuxie"
		if i in [29, 33]: type = "sha"
		deck.append([suit, (i % 13) + 1, type])
	var setup := {"deck": deck, "roles": ["fan","zhu","zhong","nei"],
		"heroes": ["ganning","guanyu","caocao","zhangfei"] if converted else ["guanyu","zhangfei","caocao","ganning"]}
	var sim := Kernel.new()
	if not _check(sim.start_match(4, setup.heroes[0], setup, "disabled", false, false, false, false, false, false, false, true), route + ": start"):
		return
	var old := Kernel.new()
	if route == "use_sha":
		_check(not old.start_match(4, setup.heroes[0], setup, "disabled", true, true, true, true, true, true, true),
			"v9 rejects v10 physical materials")
	if not _act(sim, "use", 0, 1):
		return
	if route == "converted_armor" and not _act(sim, "use", 1, 1):
		return
	if not _turn_end(sim, 1):
		return
	if route in ["use_sha", "converted_armor", "converted_weapon"] and not _act(sim, "use", 4, 2):
		return
	if not _turn_end(sim, 2) or not _turn_end(sim, 3):
		return
	var d: Dictionary = sim.view_for(0).decision
	var victims: Array = d.options.filter(func(op: Dictionary) -> bool: return op.effective == "jiedao").map(
		func(op: Dictionary) -> int: return int(op.collateral_victim) if int(op.target) == 1 else -2)
	_check(victims == ([0, 2, 3] if weapon == "qinggang" else [0, 2]), route + ": holder uses own range, self legal only as victim")
	if route == "pass":
		var state := sim.fingerprint()
		_check(not sim.submit(0, d.request_id, d.revision, "use:12:1:jiedao::3").ok
			and not sim.submit(0, d.request_id, d.revision, "use:12:1:jiedao:").ok
			and sim.fingerprint() == state, "out-of-range/missing victims cannot commit any part of the turn")
	var victim := 3 if route == "converted_weapon" else 2
	if not _act(sim, "use", 12, 1, victim):
		return
	if route in ["counter", "counter_counter"]:
		if not _check(sim.view_for(0).decision.get("kind") == "counter" and sim.view_for(0).decision.collateral_victim == 2
				and sim.view_for(1).decision.is_empty(), "counter is against the trick, before asking the holder"):
			return
		if not _act(sim, "respond", 13):
			return
		if route == "counter_counter":
			if not _act(sim, "respond", 5):
				return
	if route in ["use_sha", "converted_armor"]:
		var answer: Dictionary = sim.view_for(1).decision
		if not _check(answer.kind == "collateral_sha" and answer.source == 0 and answer.collateral_victim == 2
				and sim.view_for(2).decision.is_empty(), "only the holder can choose a private material"):
			return
		var pre := sim.fingerprint()
		_check(not sim.submit(1, answer.request_id, answer.revision, "use_sha:1:0:sha:").ok and sim.fingerprint() == pre,
			"cannot redirect the prompted Sha")
		if not _act(sim, "use_sha", 1, 2):
			return
		var current: Dictionary = sim.view_for(2).decision
		if not _check(current.kind == "dodge" and current.source == 1 and not current.options.any(
				func(o: Dictionary) -> bool: return o.action == "armor"), "Qinggang bypasses real Bagua in nested Sha"):
			return
		if not _act(sim, "pass") or not _act(sim, "invoke"):
			return
	elif route == "pass" and not _act(sim, "pass"):
		return
	var view := sim.view_for(0)
	var attacks := _events(view, "use").filter(func(event: Dictionary) -> bool: return event.card == "sha")
	var transfer := _events(view, "collateral_given")
	if route in ["use_sha", "converted_armor"]:
		_check(attacks.size() == 1 and attacks[0].actor == 1 and attacks[0].target == 2 and attacks[0].shown.id == 1
			and attacks[0].virtual == converted and transfer.is_empty() and view.players[1].weapon.id == 0
			and view.players[2].hp == 3 and sim.view_for(2).hand.back().id == 1 and sim._sha_used == 0
			and sim._discard.has(12) and not sim._discard.has(1),
			"real use, correct damage source and material; Jianxiong gets Sha, not Collateral; no turn quota cost")
	elif route == "counter":
		_check(attacks.is_empty() and transfer.is_empty() and view.players[1].weapon.id == 0
			and _events(view, "nullified").size() == 1, "one Wuxie prevents both the attack and the transfer")
	else:
		_check(attacks.is_empty() and transfer.size() == 1 and transfer[0].shown.id == 0
			and view.players[1].weapon.is_empty() and view.players[0].weapon.is_empty()
			and view.hand.back().id == 0 and not sim._discard.has(0) and not sim._ordering.has(0),
			route + ": exact weapon enters recipient's hand; recheck range if the weapon would pay for Sha")
	_check(sim.audit_zones().is_empty() and Replay.validate_replay(sim.replay_record()).ok, route + ": zones and replay")


func _act(sim: Kernel, action: String, material := -1, target := -1, victim := -1) -> bool:
	var seat := sim.waiting_seat()
	var v := sim.view_for(seat)
	for o: Dictionary in v.decision.options:
		if o.action == action and (material < 0 or o.card == material) and (target < 0 or o.target == target) \
				and (victim < 0 or o.get("collateral_victim") == victim):
			return _check(sim.submit(seat, v.decision.request_id, v.revision, o.id).ok, "submit " + o.id)
	return _check(false, "missing %s, %s, %s at seat %d (%s)" % [action, material, target, seat, v.decision])


func _turn_end(sim: Kernel, seat: int) -> bool:
	if not _check(sim.waiting_seat() == seat, "play seat %d" % seat) or not _act(sim, "end"):
		return false
	while sim.waiting_seat() == seat and sim.view_for(seat).decision.kind == "discard":
		if not _act(sim, "discard", sim.view_for(seat).decision.options.back().card):
			return false
	return true


func _events(view: Dictionary, kind: String) -> Array:
	return view.events.filter(func(event: Dictionary) -> bool: return event.kind == kind)


func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("COLLATERAL RULES " + message)
		_errors += 1
	return ok
