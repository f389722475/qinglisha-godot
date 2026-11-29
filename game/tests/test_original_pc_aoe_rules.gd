extends SceneTree
## Deterministic multi-target adjudication and replay schema regression.

const C := preload("res://content/identity_catalog.gd")
const Kernel := preload("res://rules/match_kernel.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_barrage("heart", true)
	_barrage("spade", false)
	_full_matches()
	print("ORIGINAL_PC_AOE_RULES %s: %d assertions" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(0 if _failures == 0 else 1)


func _barrage(suit: String, red: bool) -> void:
	var specs := ["bagua", "guohe", "guohe", "guohe", "qinggang", "wanjian", "wuzhong", "wuzhong",
		"shan", "guohe", "guohe", "guohe", "guohe", "guohe", "guohe", "guohe",
		"guohe", "guohe", "guohe", "guohe", "juedou", "sha"]
	var deck := []
	for i in specs.size():
		deck.append([suit if i == 20 else "club", i % 13 + 1, specs[i]])
	var setup := {"roles":["zhong","zhu","fan","nei"], "heroes":["caocao","zhaoyun","zhangfei","ganning"], "deck":deck}
	var sim := Kernel.new()
	var refused := Kernel.new()
	_expect(not refused.start_match(711, "caocao", setup), "legacy v1 does not accept expanded fixture")
	_expect(not refused.start_match(711, "caocao", setup, "once"), "legacy v2 does not accept expanded fixture")
	if not _expect(sim.start_match(711, "caocao", setup, "disabled", true), "start expanded fixed fixture"):
		return
	if not _act(sim, 1, "use", 0) or not _act(sim, 1, "end"):
		return
	while sim.view_for(1).decision.get("kind") == "discard":
		if not _act(sim, 1, "discard"):
			return
	if not _act(sim, 2, "use", 4) or not _act(sim, 2, "use", 5):
		return
	var public: Dictionary = sim.view_for(0)
	var use: int = public.card_use
	_expect(public.decision.is_empty() and public.waiting_for == 3
		and not public.players[3].has("hand") and use > 0, "AOE root is public but seat 3's response is private")
	if not _act(sim, 3, "respond", 8):
		return
	var claim: Dictionary = sim.view_for(0)
	_expect(claim.card_use == use and claim.decision.kind == "jianxiong"
		and claim.players[0].hp == 3, "seat 0 takes damage after first seat dodges")
	if not _act(sim, 0, "invoke"):
		return
	var before: Dictionary = sim.view_for(1)
	_expect(before.get("card_use") == use and before.decision.kind == "dodge" and before.decision.effect == "wanjian",
		"Jianxiong takes material but does not end this card")
	_expect(before.players[2].weapon.type == "qinggang" and before.players[1].armor.type == "bagua",
		"Qinggang and Bagua are simultaneously equipped")
	if not _act(sim, 1, "armor"):
		return
	var after: Dictionary = sim.view_for(1)
	var judge := _events(after, "judge")
	var gone := _events(after, "damage")
	var dodges := _events(after, "respond")
	_expect(judge.size() == 1 and judge[0].shown.id == 20 and bool(judge[0].red) == red,
		"Qinggang does not disable Bagua against a trick")
	_expect(after.waiting_for == 2 and not after.has("card_use") and sim.view_for(2).decision.kind == "play",
		"root is cleared after last target")
	_expect(after.players[1].hp == (4 if red else 3) and gone.size() == (1 if red else 2)
		and dodges.size() == (2 if red else 1), "red and black judgments finish only their own target")
	_expect(sim.view_for(0).hand.any(func(card: Dictionary) -> bool: return card.id == 5)
		and not after.public_ordering_ids.has(5) and sim.audit_zones().is_empty(), "obtained material is not discarded twice")
	var record := sim.replay_record()
	_expect(Replay.validate_replay(record, true).ok and not Replay.validate_replay(record, false).ok,
		"fixture replays deterministically but cannot be an ordinary saved match")


func _full_matches() -> void:
	var use_counts := {"nanman": 0, "wanjian": 0}
	for seed in range(1, 19):
		var sim := Kernel.new()
		var opening := "once" if seed % 2 == 0 else "disabled"
		if not _expect(sim.start_match(seed, "zhangfei", {}, opening, true), "start native normal seed %d" % seed):
			return
		for i in 1600:
			if sim.finished():
				break
			var seat := sim.waiting_seat()
			var view := sim.view_for(seat)
			var d: Dictionary = view.decision
			var op := Ai.pick(view)
			if d.kind == "play":
				for offered: Dictionary in d.options:
					if use_counts.has(offered.effective):
						op = offered
						break
			if use_counts.has(op.effective) and op.action == "use":
				use_counts[op.effective] += 1
			if not _expect(sim.submit(seat, d.request_id, d.revision, op.id).ok and sim.audit_zones().is_empty(),
					"normal seed %d, step %d: accepted and conserved" % [seed, i]):
				return
		var record := sim.replay_record()
		_expect(sim.finished() and record.ruleset == C.PC_AOE_RULESET and record.setup.opening_redraw == opening
			and Replay.validate_replay(record, false).ok, "settled and replayable v3 without a fixture")
		var bad := record.duplicate(true)
		bad.setup.erase("opening_redraw")
		_expect(Replay.start_record(bad, false) == null, "v3 rejects a missing opening policy")
	_expect(use_counts.nanman > 0 and use_counts.wanjian > 0, "both cards available in real random multi-seat games")
	print("ORIGINAL_PC_AOE_DECK used=%s" % use_counts)


func _act(sim: Kernel, seat: int, verb: String, material := -1) -> bool:
	var d: Dictionary = sim.view_for(seat).decision
	for o: Dictionary in d.get("options", []):
		if o.action == verb and (material < 0 or o.card == material):
			return _expect(sim.submit(seat, d.request_id, d.revision, o.id).ok and sim.audit_zones().is_empty(),
				"legal %s %d for seat %d conserves physical cards" % [verb, material, seat])
	return _expect(false, "missing %s %d for seat %d: %s" % [verb, material, seat, d])


func _events(view: Dictionary, kind: String) -> Array:
	return view.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _expect(ok: bool, description: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("ORIGINAL_PC_AOE_RULES [%d] %s" % [_checks, description])
	return ok
