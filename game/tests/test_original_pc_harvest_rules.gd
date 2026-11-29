extends SceneTree
## Public projection, counter parity, card conservation and v4 replay.

const C := preload("res://content/identity_catalog.gd")
const Kernel := preload("res://rules/match_kernel.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const ROLES := ["zhu", "zhong", "nei", "fan"]
const HEROES := ["zhangfei", "zhaoyun", "ganning", "caocao"]
var _checks := 0
var _failed := 0


func _initialize() -> void:
	_plain()
	_nullify(false)
	_nullify(true)
	_short_deck(false)
	_short_deck(true)
	_dead_seat()
	_wraparound()
	_natural_deck()
	print("ORIGINAL_PC_HARVEST_RULES %s: %d assertions" % ["PASS" if _failed == 0 else "FAIL", _checks])
	quit(0 if _failed == 0 else 1)


func _fixture(overrides: Dictionary = {}, count := 26, roles := ROLES, heroes := HEROES) -> Dictionary:
	var deck := []
	for i in count:
		deck.append(["heart" if i % 2 == 0 else "spade", i % 13 + 1, overrides.get(i, "shan")])
	return {"roles": roles, "heroes": heroes, "deck": deck}


func _plain() -> void:
	var setup := _fixture({0:"wugu", 18:"sha", 19:"tao", 20:"bagua", 21:"qinggang"})
	for mode in [false, true]:
		_ok(not Kernel.new().start_match(1, "zhangfei", setup, "disabled", mode), "old fixtures reject the new effect")
	var sim := Kernel.new()
	if (not _ok(sim.start_match(1, "zhangfei", setup, "disabled", true, true), "first fixture starts")
			or not _act(sim, 0, "use", 0)):
		return
	var view := sim.view_for(0)
	var pool: Dictionary = view.harvest
	var root_id: int = pool.card_use
	var decision: Dictionary = view.decision
	_ok(pool.source == 0 and pool.target == 0 and pool.stage == "harvest_pick" and view.public_ordering_ids == [0],
		"source has first pick; spell material and face-up pool use different zones")
	_ok(_ids(pool) == [18,19,20,21] and _ids({"slots": _slots_from(_events(view, "harvest_reveal")[0].cards)}) == [18,19,20,21],
		"the same four draws are revealed in source order, with no future card")
	for seat in range(1, 4):
		var other := sim.view_for(seat)
		_ok(other.harvest == pool and other.decision.is_empty() and not other.players[0].has("hand"), "viewer %s sees only the public pool" % seat)
	var before := sim.fingerprint()
	_ok(sim.submit(1, decision.request_id, decision.revision, decision.options[0].id).reason == "wrong_actor", "wrong seat rejected")
	_ok(sim.submit(0, decision.request_id, decision.revision, "pass:-1:-1::").reason == "not_offered", "cannot pass a public pick")
	_ok(sim.submit(0, decision.request_id, decision.revision, "harvest_take:22:0::").reason == "not_offered", "cannot take a future deck card")
	_ok(before == sim.fingerprint(), "invalid requests do not change rules state")
	var best := Ai.pick(view)
	_ok(best.action == "harvest_take" and best.card == 19, "AI uses only offered public faces to prefer Peach")
	if not _act(sim, 0, "harvest_take", 19):
		return
	view = sim.view_for(1)
	_ok(view.harvest.card_use == root_id and view.harvest.target == 1 and _ids(view.harvest) == [18,19,20,21]
		and view.harvest.slots[1].taken_by == 0, "taken card remains in the same read-only public slot")
	_ok(sim.submit(0, decision.request_id, decision.revision, best.id).reason == "stale_request", "old click cannot resubmit after advancement")
	decision = view.decision
	_ok(sim.submit(1, decision.request_id, decision.revision, "harvest_take:19:1::").reason == "not_offered", "already claimed material cannot be picked again")
	if not _act(sim, 1, "harvest_take", 21) or not _act(sim, 2, "harvest_take", 20):
		return
	view = sim.view_for(0)
	var picked := _events(view, "harvest_take")
	_ok(picked.map(func(x: Dictionary): return x.actor) == [0,1,2,3]
		and picked.map(func(x: Dictionary): return x.shown.id) == [19,21,20,18]
		and picked.map(func(x: Dictionary): return x.automatic) == [false,false,false,true], "single last card auto-taken with no wasted request")
	_ok(_events(view, "harvest_end")[0].leftovers.is_empty() and not view.has("harvest") and view.decision.kind == "play",
		"pool closed cleanly and play returns to its source")
	_replay(sim, true)


func _nullify(even: bool) -> void:
	var specs := {0:"wugu", 4:"wuxie", 18:"tao"}
	if even:
		specs[8] = "wuxie"
	var sim := Kernel.new()
	if (not _ok(sim.start_match(2, "zhangfei", _fixture(specs), "disabled", true, true), "counter fixture starts")
			or not _act(sim, 0, "use", 0) or not _act(sim, 1, "respond", 4)):
		return
	var view := sim.view_for(0)
	if even:
		_ok(view.harvest.stage == "counter" and view.harvest.target == 0
			and _ids(view.harvest) == [18,19,20,21] and view.public_ordering_ids == [0,4],
			"pool is public and untouched during a pending counter-counter")
	if even:
		if not _act(sim, 2, "respond", 8) or not _act(sim, 0, "harvest_take", 18):
			return
	else:
		_ok(sim.view_for(1).harvest.blocked == [0] and sim.view_for(1).harvest.target == 1
			and _events(sim.view_for(0), "nullified")[0].target == 0, "odd parity skips just this seat")
	if not _act(sim, 1, "harvest_take", 19) or not _act(sim, 2, "harvest_take", 20):
		return
	if not even and not _act(sim, 3, "harvest_take", 21):
		return
	var done := sim.view_for(0)
	var left: Array = _events(done, "harvest_end")[0].leftovers
	_ok(left == ([] if even else [18]) and done.discard_count == 3,
		"both cases discard the exact materials: two counters or one counter and a leftover, plus the used Wugu")
	_ok(done.hand.any(func(card: Dictionary): return card.id == 18) == even,
		"the counter-counter restores only this seat's benefit")
	_replay(sim, true)


func _short_deck(recycle: bool) -> void:
	# Deal all physical cards. Before Wugu, one acted equipment either
	# stays equipped or is replaced to make precisely one recyclable card.
	var specs := {0:"wugu"}
	if recycle:
		specs[1] = "zhuge"
		specs[2] = "qinggang"
	var sim := Kernel.new()
	if not _ok(sim.start_match(3, "zhangfei", _fixture(specs, 18), "disabled", false, true), "short fixture starts"):
		return
	if recycle and (not _act(sim, 0, "use", 1) or not _act(sim, 0, "use", 2)):
		return
	if not _act(sim, 0, "use", 0):
		return
	var view := sim.view_for(0)
	var reveal := _events(view, "harvest_reveal")
	var take := _events(view, "harvest_take")
	_ok(reveal.size() == 1 and reveal[0].cards.size() == int(recycle) and take.size() == int(recycle),
		"short reveal never reuses its own pool or the resolving Wugu")
	if recycle:
		_ok(_events(view, "shuffle").size() == 1 and take[0].shown.id == 1 and take[0].automatic and take[0].actor == 0,
			"only the genuinely recycled physical card is taken")
	_ok(not view.has("harvest") and view.decision.kind == "play", "no empty choice can stall the match")
	_replay(sim, true)


func _dead_seat() -> void:
	var setup := _fixture({0:"sha", 1:"wugu", 12:"guohe", 13:"guohe", 14:"guohe", 15:"guohe"})
	setup.hp = [4,4,4,1]
	var sim := Kernel.new()
	if (not _ok(sim.start_match(6, "zhangfei", setup, "disabled", true, true), "dead seat case starts")
			or not _act(sim, 0, "use", 0, 3) or not _act(sim, 0, "use", 1)):
		return
	var view := sim.view_for(0)
	_ok(not view.players[3].alive and view.harvest.slots.size() == 3 and _ids(view.harvest) == [21,22,23],
		"only living seats contribute reveal count, after real kill reward")
	if not _act(sim, 0, "harvest_take", 21) or not _act(sim, 1, "harvest_take", 22):
		return
	_ok(_events(sim.view_for(0), "harvest_take").map(func(x: Dictionary): return x.actor) == [0,1,2],
		"dead seat never receives pick and live final seat auto-takes")
	_replay(sim, true)


func _wraparound() -> void:
	var sim := Kernel.new()
	var roles := ["nei","fan","zhu","zhong"]
	var heroes := ["zhangfei", "zhaoyun", "huangyueying", "caocao"]
	if (not _ok(sim.start_match(5, "zhangfei", _fixture({0:"wugu"}, 26, roles, heroes), "disabled", true, true),
			"nonzero source starts") or not _act(sim, 2, "use", 0)):
		return
	_ok(sim.view_for(2).decision.kind == "jizhi" and not sim.view_for(0).has("harvest"), "existing Jizhi finishes before pool reveal")
	if (not _act(sim, 2, "invoke") or not _act(sim, 2, "harvest_take", 19)
			or not _act(sim, 3, "harvest_take", 20) or not _act(sim, 0, "harvest_take", 21)):
		return
	_ok(_events(sim.view_for(0), "harvest_take").map(func(x: Dictionary): return x.actor) == [2,3,0,1],
		"pick order begins at nonzero caster and wraps to seats 0, 1")
	_replay(sim, true)


func _natural_deck() -> void:
	var used := 0
	for seed in range(1, 25):
		var sim := Kernel.new()
		if not _ok(sim.start_match(seed, "zhangfei", {}, "once" if seed % 2 == 0 else "disabled", true, true), "normal PC seed %d" % seed):
			return
		for i in 1600:
			if sim.finished():
				break
			var seat := sim.waiting_seat()
			var view := sim.view_for(seat)
			var op := Ai.pick(view)
			if not _ok(not op.is_empty() and sim.submit(seat, view.decision.request_id, view.revision, op.id).ok
					and sim.audit_zones().is_empty(), "normal seed %d step %d is legal and conserved" % [seed,i]):
				return
			if op.effective == "wugu" and op.action == "use":
				used += 1
		_ok(sim.finished(), "random identity game ended")
		_replay(sim, false)
	_ok(used > 0, "AI actually uses Wugu in the unmodified v4 deck")
	print("ORIGINAL_PC_HARVEST_DECK 24 full matches; live Wugu uses=%d" % used)


func _replay(sim: Kernel, fixture: bool) -> void:
	var rec := sim.replay_record()
	_ok(rec.ruleset == C.PC_HARVEST_RULESET and Replay.validate_replay(rec, fixture).ok, "v4 replays faithfully")
	if fixture:
		_ok(not Replay.validate_replay(rec, false).ok, "an injected fixture is not a normal replay")
	var damaged := rec.duplicate(true)
	damaged.ruleset = C.PC_AOE_RULESET
	_ok(not Replay.validate_replay(damaged, fixture).ok, "cannot relabel v4 as v3")


func _act(sim: Kernel, seat: int, action: String, id := -1, target := -1) -> bool:
	var d: Dictionary = sim.view_for(seat).decision
	for op: Dictionary in d.get("options", []):
		if op.action == action and (id < 0 or int(op.card) == id) and (target < 0 or int(op.target) == target):
			return _ok(sim.submit(seat, d.request_id, d.revision, op.id).ok and sim.audit_zones().is_empty(),
				"seat %d: %s accepted and card locations conserved" % [seat, action])
	return _ok(false, "seat %d: %s not offered: %s" % [seat,action,d])


func _ok(condition: bool, msg: String) -> bool:
	_checks += 1
	if not condition:
		_failed += 1
		push_error(msg)
	return condition


func _events(view: Dictionary, kind: String) -> Array:
	return view.events.filter(func(e: Dictionary): return e.kind == kind)


func _slots_from(cards: Array) -> Array:
	return cards.map(func(card: Dictionary): return {"card":card})


func _ids(pool: Dictionary) -> Array:
	return pool.slots.map(func(row: Dictionary): return row.card.id)
