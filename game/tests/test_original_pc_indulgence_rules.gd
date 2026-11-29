extends SceneTree
## Small decisive cases for the new delayed zone. Other tricks keep their own regression suites.

const Kernel := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Replay := preload("res://rules/replay_codec.gd")
const ResponseEvents := preload("res://presentation/original_pc/response/response_events.gd")
var _checks := 0
var _failed := 0


func _initialize() -> void:
	for branch in ["diamond", "heart", "cancel", "restore"]:
		_judgment(branch)
	_dismantle()
	_death()
	print("ORIGINAL_PC_INDULGENCE_RULES %s: %d assertions" % ["PASS" if _failed == 0 else "FAIL", _checks])
	quit(0 if _failed == 0 else 1)


func _judgment(branch: String) -> void:
	var deck := _fixture({0:"lebu", 1:"lebu", 2:"wuxie", 3:("wuxie" if branch == "restore" else "sha")},
		"heart" if branch == "heart" else "diamond")
	var sim := Kernel.new()
	if not _ok(sim.start_match(13,"zhangfei",deck,"disabled",false,false,false,true)
			and not Kernel.new().start_match(13,"zhangfei",deck,"disabled",true,true,true), "v6 only"):
		return
	if not _ok(_opt(sim,0,"use",0,0).is_empty() and not _opt(sim,0,"use",0,2).is_empty(),
			"exactly one other living target, with no distance limit"):
		return
	if not _act(sim,0,"use",0,1):
		return
	var view := sim.view_for(0)
	if not _ok(view.decision.kind == "play" and not view.has("delayed_judgment")
			and view.players[1].judgment[0].card.id == 0 and _opt(sim,0,"use",1,1).is_empty()
			and view.public_ordering_ids.is_empty() and _events(view,"judge").is_empty(),
			"place publicly, not a hand card, no duplicate or immediate Wuxie"):
		return
	if not _end_first(sim):
		return
	view = sim.view_for(0)
	var d: Dictionary = view.decision
	if not _ok(view.phase == "judge" and d.get("kind") == "counter" and d.target == 1
			and d.judgment_frame == view.delayed_judgment.frame and not d.has("card_use")
			and _events(view,"judge").is_empty() and sim.view_for(3).decision.is_empty()
			and ResponseEvents.latest_trick(view.events, [], d).shown.id == 0,
			"counter before flipping; public root without leaking the top or others' choices"):
		return
	var countered := branch in ["cancel","restore"]
	if not _act(sim,0,"respond" if countered else "pass",2 if countered else -1):
		return
	if branch == "restore" and not _act(sim,0,"respond",3):
		return
	view = sim.view_for(1)
	var result := _events(view,"judge")
	var skip := branch in ["diamond","restore"]
	if not _ok(view.players[1].judgment.is_empty() and view.players[1].hand_count == 6
			and view.decision.kind == ("discard" if skip else "play")
			and _events(view,"phase_skipped").size() == int(skip) and sim.audit_zones().is_empty(),
			"draw remains; skip only play; physical cards stay in unique zones: "+branch):
		return
	if branch == "cancel":
		_ok(result.is_empty() and _events(view,"nullified").size() == 1 and view.deck_count == 5,
			"odd counter cancels without drawing a judgment card")
	else:
		_ok(result.size() == 1 and result[0].shown.id == 18 and result[0].red and result[0].effective == skip,
			"both suits red, but only hearts cancel the trick")
	if branch == "restore":
		var cues := ResponseEvents.counters(view.events,0)
		_ok(cues.size() == 2 and cues[0].ordinal == 1 and cues[1].ordinal == 2 and cues[1].seat == 1,
			"even counters restore only this public judgment")
	var replay := Replay.validate_replay(sim.replay_record(),true)
	_ok(replay.ok and replay.hash == sim.fingerprint(), "v6 deterministic replay: " + branch)


func _dismantle() -> void:
	var sim := Kernel.new()
	if not _ok(sim.start_match(13,"zhangfei",_fixture({0:"lebu",1:"guohe"}),"disabled",true,true,true,true),"dismantle setup"):
		return
	if not _act(sim,0,"use",0,1) or not _act(sim,0,"use",1,1) or not _act(sim,0,"remove_judgment",0,1) or not _end_first(sim):
		return
	var view := sim.view_for(1)
	_ok(view.players[1].judgment.is_empty() and not view.has("delayed_judgment") and view.decision.kind == "play"
		and _events(view,"judge_begin").is_empty() and _events(view,"discard").any(func(e: Dictionary) -> bool:
			return e.reason == "guohe_judge" and e.shown.id == 0)
		and sim.audit_zones().is_empty(), "Guohe can remove the exact public material before judgment")


func _death() -> void:
	var sim := Kernel.new()
	var fixture := _fixture({0:"lebu",1:"sha"})
	fixture.hp = [4,1,4,3]
	if not _ok(sim.start_match(13,"zhangfei",fixture,"disabled",true,true,true,true),"death setup"):
		return
	if not _act(sim,0,"use",0,1) or not _act(sim,0,"use",1,1):
		return
	var view := sim.view_for(0)
	_ok(not view.players[1].alive and view.players[1].judgment.is_empty()
		and _events(view,"discard").any(func(e: Dictionary) -> bool: return e.reason == "death_judge" and e.shown.id == 0)
		and sim.audit_zones().is_empty(), "death removes the placed card once")


func _fixture(overrides: Dictionary, suit := "diamond") -> Dictionary:
	var deck := []
	for i in 25:
		deck.append([suit if i == 18 else "spade", (i % 13) + 1, overrides.get(i, "sha")])
	return {"deck":deck,"roles":["zhu","zhong","fan","nei"],
		"heroes":["zhangfei","guanyu","ganning","huangyueying"]}


func _end_first(sim: Kernel) -> bool:
	if not _act(sim,0,"end"):
		return false
	while sim.waiting_seat() == 0 and sim.view_for(0).decision.kind == "discard":
		var before := sim.view_for(0)
		var choice: Dictionary = before.decision.options.back()
		if not _act(sim,0,"discard",int(choice.card)):
			return false
	return true


func _opt(sim: Kernel, actor: int, action: String, card := -1, target := -1) -> Dictionary:
	var decision: Dictionary = sim.view_for(actor).decision
	for op: Dictionary in decision.get("options", []):
		if op.action == action and (card < 0 or op.card == card) and (target < 0 or op.target == target):
			return op
	return {}


func _act(sim: Kernel, actor: int, action: String, card := -1, target := -1) -> bool:
	var view := sim.view_for(actor)
	var op := _opt(sim,actor,action,card,target)
	return _ok(not op.is_empty() and sim.submit(actor,view.decision.request_id,view.revision,op.id).ok,
		"legal command %d / %s / %d / %d" % [actor,action,card,target])


func _events(view: Dictionary, key: String) -> Array:
	return view.events.filter(func(e: Dictionary) -> bool: return e.kind == key)


func _ok(value: bool, message: String) -> bool:
	_checks += 1
	if not value:
		_failed += 1
		push_error("INDULGENCE RULES: " + message)
	return value
