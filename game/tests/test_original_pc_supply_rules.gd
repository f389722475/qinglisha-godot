extends SceneTree
## Critical branches for two distinct delayed tricks sharing one judgment zone.

const Match := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Replay := preload("res://rules/replay_codec.gd")
var _checks := 0
var _fails := 0


func _initialize() -> void:
	_distance()
	_order_and_skip(false)
	_order_and_skip(true)
	_safe_club()
	_remove_one()
	print("ORIGINAL_PC_SUPPLY_RULES %s: %d assertions" % ["PASS" if _fails == 0 else "FAIL", _checks])
	quit(int(_fails > 0))


func _distance() -> void:
	for hero in ["zhangfei", "huangyueying"]:
		var sim := Match.new()
		var setup := _fixture({0:"bingliang",1:"qinggang"}, hero, "diamond", "club")
		if not _ok(sim.start_match(11,hero,setup,"disabled",false,false,false,false,true), "v7 opens legal fixture"):
			return
		if not _ok(not Match.new().start_match(11,hero,setup,"disabled",true,true,true,true), "v6 rejects the new card"):
			return
		if not _act(sim,0,"use",1,0):
			return
		var ops: Array = sim.view_for(0).decision.options
		var seats: Array = ops.filter(func(op: Dictionary) -> bool: return op.effective == "bingliang").map(
			func(op: Dictionary) -> int: return int(op.target))
		_ok(seats == ([1,2,3] if hero == "huangyueying" else [1,3]),
			"Qicai bypasses distance, Qinggang's attack range does not; self is excluded")


func _order_and_skip(counter_supply: bool) -> void:
	var sim := Match.new()
	if not _ok(sim.start_match(11,"zhangfei",_fixture({0:"lebu",1:"bingliang",2:"wuxie",3:"bingliang"}),
			"disabled",false,false,false,false,true),"two-trick fixture"):
		return
	if not _act(sim,0,"use",0,1) or not _act(sim,0,"use",1,1):
		return
	var placed := sim.view_for(0)
	_ok(_types(placed.players[1].judgment) == ["lebu","bingliang"] and placed.decision.kind == "play"
		and _find(placed,"use",3,1).is_empty(), "both can coexist, same name cannot be duplicated")
	if not _act(sim,0,"end"):
		return
	var first := sim.view_for(0)
	if not _ok(first.decision.get("effect") == "bingliang" and first.phase == "judge" and _events(first,"judge").is_empty(),
			"latest placement resolves first; no judgment face revealed before Wuxie"):
		return
	if not _act(sim,0,"respond" if counter_supply else "pass",2 if counter_supply else -1):
		return
	if not counter_supply:
		var second := sim.view_for(0)
		if not _ok(second.decision.get("effect") == "lebu" and second.decision.judgment_frame != first.decision.judgment_frame
				and _types(second.players[1].judgment) == ["lebu"] and second.delayed_judgment.card.id == 0
				and sim.view_for(1).decision.is_empty(), "separate Wuxie frames, previous material retired"):
			return
		if not _act(sim,0,"pass"):
			return
	var view := sim.view_for(0)
	var judged := _events(view,"judge")
	var skipped: Array = _events(view,"phase_skipped").map(func(e: Dictionary) -> String: return e.phase)
	if counter_supply:
		_ok(judged.size() == 1 and judged[0].effect == "lebu" and judged[0].shown.id == 18
			and skipped == ["play"] and view.players[1].hand_count == 6,
			"countering supply leaves the top card for Indulgence; victim still draws two")
	else:
		_ok(judged.size() == 2 and judged[0].effect == "bingliang" and judged[1].effect == "lebu"
			and judged[0].shown.id == 18 and judged[1].shown.id == 19 and skipped == ["draw","play"]
			and view.players[1].hand_count == 4 and view.active == 2 and sim.view_for(2).decision.kind == "play",
			"non-club and non-heart skip both phases for one seat only; the next seat acts")
	_ok(view.players[1].judgment.is_empty() and sim.audit_zones().is_empty() and Replay.validate_replay(sim.replay_record(),true).ok,
		"both materials leave exactly once, v7 deterministically replays the decisions")


func _safe_club() -> void:
	var sim := Match.new()
	if _ok(sim.start_match(11,"zhangfei",_fixture({0:"bingliang",1:"sha"}, "zhangfei","club"),
			"disabled",false,false,false,false,true), "club fixture") and _act(sim,0,"use",0,1):
		var discard := int(sim.view_for(0).hand.back().id)
		if not _act(sim,0,"end") or not _act(sim,0,"discard",discard):
			return
		var view := sim.view_for(1)
		var judged := _events(view,"judge")
		_ok(judged.size() == 1 and not judged[0].effective and judged[0].shown.suit == "club"
			and view.decision.kind == "play" and view.players[1].hand_count == 6
			and _events(view,"phase_skipped").is_empty() and sim.audit_zones().is_empty(), "club preserves normal draw and play")


func _remove_one() -> void:
	var sim := Match.new()
	if not _ok(sim.start_match(11,"zhangfei",_fixture({0:"lebu",1:"bingliang",2:"guohe"}),
			"disabled",false,false,false,false,true),"targeted removal fixture"):
		return
	if not _act(sim,0,"use",0,1) or not _act(sim,0,"use",1,1) or not _act(sim,0,"use",2,1):
		return
	var ops: Array = sim.view_for(0).decision.options.filter(func(op: Dictionary) -> bool: return op.action == "remove_judgment")
	if not _ok(ops.size() == 2 and ops[0].card == 0 and ops[1].card == 1, "two public materials are individually selectable"):
		return
	if _act(sim,0,"remove_judgment",1,1):
		_ok(_types(sim.view_for(0).players[1].judgment) == ["lebu"] and sim.audit_zones().is_empty(),
			"removing Supply must not remove Indulgence")


func _fixture(overrides: Dictionary, hero := "zhangfei", first := "diamond", second := "club") -> Dictionary:
	var deck := []
	for i in 29:
		deck.append([first if i == 18 else (second if i == 19 else "spade"), (i%13)+1, overrides.get(i,"sha")])
	return {"deck":deck, "roles":["zhu","zhong","fan","nei"], "heroes":[hero,"guanyu","ganning","zhaoyun"]}


func _types(entries: Array) -> Array:
	return entries.map(func(entry: Dictionary) -> String: return entry.card.type)


func _find(view: Dictionary, action: String, card: int, target: int) -> Dictionary:
	for op: Dictionary in view.decision.get("options",[]):
		if op.action == action and (card < 0 or op.card == card) and (target < 0 or op.target == target):
			return op
	return {}


func _act(sim: Match, seat: int, action: String, card := -1, target := -1) -> bool:
	var v := sim.view_for(seat)
	var op := _find(v,action,card,target)
	return _ok(not op.is_empty() and sim.submit(seat,v.decision.request_id,v.revision,op.id).ok,
		"accepted %d/%s/%d/%d" % [seat,action,card,target])


func _events(v: Dictionary, kind: String) -> Array:
	return v.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _ok(ok: bool, message: String) -> bool:
	_checks += 1
	if not ok:
		_fails += 1
		push_error("SUPPLY RULES: " + message)
	return ok
