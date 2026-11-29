extends SceneTree

const Kernel := preload("res://rules/match_kernel.gd")
const Duel := preload("res://rules/dianjiang_rules.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Codec := preload("res://rules/replay_codec.gd")


func _initialize() -> void:
	var fixture := ""
	var identity := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="):
			fixture = arg.trim_prefix("--fixture=")
		if arg.begins_with("--identity-replay="):
			identity = arg.trim_prefix("--identity-replay=")
	quit(_run(fixture, identity))


func _run(fixture: String, identity: String) -> int:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixture))
	if not data is Dictionary or data.get("version") != "1.11.7" or data.cases.size() != 2:
		return _fail("missing source fixture from modern 1.11.7")
	if not identity.is_empty():
		var v1: Variant = JSON.parse_string(FileAccess.get_file_as_string(identity))
		if not v1 is Dictionary or not Codec.validate_replay(v1, false).ok:
			return _fail("the pre-change v1 identity replay no longer verifies")
	var bad := Kernel.new()
	if bad.start_dianjiang(1, "guanyu", "guanyu", true) or bad.start_dianjiang(0, "guanyu", "caocao", true):
		return _fail("accepted duplicate heroes or invalid seed")
	if not bad.start_match(1, "guanyu"):
		return _fail("rejected duel must not mutate identity setup")
	var total := 0
	for f: Dictionary in data.cases:
		var game := Kernel.new()
		if not game.start_dianjiang(1, f.heroes[0], f.heroes[1], f.goesFirst):
			return _fail("invalid start")
		var view := game.view_for(0)
		var deal: Array = view.events.filter(func(e: Dictionary) -> bool: return e.kind == "draw")
		if view.mode_id != Duel.ID or view.players.size() != f.seatCount or view.active != f.active or view.waiting_for != f.active:
			return _fail("initial seat count or actor differs")
		if deal[0].actor != f.order[0] or deal[0].amount != f.initialHands[0] or deal[1].amount != f.initialHands[1]:
			return _fail("opening deal differs")
		for i in range(view.players.size()):
			if view.players[i].role != f.revealed[i] or view.players[i].hero != f.heroes[i] or view.players[i].has("hand"):
				return _fail("bad role visibility or private hand leaked")
		if game.submit(1 - game.waiting_seat(), 1, 0, "bad").get("reason") != "wrong_actor":
			return _fail("bad actor not rejected")
		var count := 0
		while not game.finished() and count < 2000:
			var seat := game.waiting_seat()
			var current := game.view_for(seat)
			var o := Ai.pick(current)
			if o.is_empty() or not game.submit(seat, current.decision.request_id, current.decision.revision, o.id).ok:
				return _fail("AI command failed")
			if not game.audit_zones().is_empty():
				return _fail("card conservation failure")
			count += 1
		total += count
		view = game.view_for(0)
		if view.winner in ["", "draw"]:
			return _fail("duel did not finish by elimination")
		var won: bool = (view.winner == "lord" and view.players[0].role == "zhu") or (view.winner == "fan" and view.players[0].role == "fan")
		if won != (f.onEnemyDeath if not view.players[1].alive else f.onLocalDeath):
			return _fail("winner differs from the actual source predicate")
		if view.events.any(func(e: Dictionary) -> bool: return e.kind in ["reward", "penalty"]):
			return _fail("identity kill reward leaked into duel")
		var replay := game.replay_record()
		if not Codec.validate_replay(replay, false).ok or Codec.mode_id(replay) != Duel.ID:
			return _fail("duel replay does not verify")
		replay.setup.goes_first = not replay.setup.goes_first
		if Codec.validate_replay(replay, false).ok:
			return _fail("tampered turn order accepted")
		print("DIANJIANG_CASE goes_first=%s commands=%s winner=%s" % [f.goesFirst, count, view.winner])
	print("DIANJIANG_RULES_RESULT compared_source_cases=2 commands=%s legacy_v1_checked=%s" % [total, not identity.is_empty()])
	return 0


func _fail(why: String) -> int:
	push_error("DIANJIANG_RULES: " + why)
	return 1
