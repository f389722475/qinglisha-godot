extends SceneTree
## Authoritative v5 coverage; choices are submitted through the same contract as live play.

const Kernel := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const HEROES := ["zhangfei","caocao","zhaoyun","ganning"]
const ROLES := ["zhu","zhong","nei","fan"]
var _checks := 0
var _failed := 0


func _initialize() -> void:
	_all_full()
	_partial_counter(false)
	_partial_counter(true)
	_wrap_after_death()
	_jizhi()
	_random_games()
	print("ORIGINAL_PC_TAOYUAN_RULES %s: %d assertions" % ["PASS" if _failed == 0 else "FAIL",_checks])
	quit(0 if _failed == 0 else 1)


func _fixture(cards: Dictionary, hp: Array, heroes := HEROES, roles := ROLES) -> Dictionary:
	var deck := []
	for i in 56:
		deck.append(["heart" if i == 0 else "club", 1 if i == 0 else i % 13 + 1, cards.get(i,"shan")])
	return {"roles":roles,"heroes":heroes,"hp":hp,"deck":deck}


func _all_full() -> void:
	var sample := _fixture({0:"taoyuan",4:"wuxie"},[4,4,4,4])
	_ok(not Kernel.new().start_match(1,"zhangfei",sample)
		and not Kernel.new().start_match(1,"zhangfei",sample,"once")
		and not Kernel.new().start_match(1,"zhangfei",sample,"disabled",true)
		and not Kernel.new().start_match(1,"zhangfei",sample,"disabled",true,true),
		"older rule IDs do not accept a v5-only card, including fixed decks")
	var sim := Kernel.new()
	if not _ok(sim.start_match(1,"zhangfei",sample,"disabled",false,false,true),"v5 starts without callers toggling older layers"):
		return
	var before := sim.view_for(0)
	_ok(before.pc_group_tricks and before.pc_identity_ruleset == C.PC_TAOYUAN_RULESET
		and Ai.pick(before).effective != "taoyuan", "all full: legal for human but AI doesn't waste it")
	if not _act(sim,0,"use",0):
		return
	var view := sim.view_for(0)
	_ok(view.decision.kind == "play" and view.waiting_for == 0
		and view.decision.request_id == before.decision.request_id+1,
		"whole-table full is legal; returns immediately with no pointless Wuxie request")
	var uses := _events(view,"use")
	_ok(uses.size() == 1 and uses[0].card == "taoyuan" and uses[0].target == -1 and uses[0].targets == [0,1,2,3],
		"declaration includes the caster and all alive seats even though they won't heal")
	_ok(_events(view,"heal").is_empty() and _events(view,"nullified").is_empty()
		and view.discard_count == 1 and int(sim.view_for(1).hand[0].id) == 4,
		"full HP has no heal event or consumed Wuxie; only Peach Garden enters discard")
	_validate(sim,true)


func _partial_counter(even: bool) -> void:
	var cards := {0:"taoyuan",4:"wuxie"}
	if even:
		cards[8] = "wuxie"
	var sim := Kernel.new()
	if (not _ok(sim.start_match(7,"zhangfei",_fixture(cards,[2,4,1,3]),"disabled",true,true,true),"partial HP fixture")
			or not _act(sim,0,"use",0)):
		return
	var other := sim.view_for(1)
	var token: int = other.decision.card_use
	var current: Dictionary = other.decision
	_ok(current.kind == "counter" and current.target == 0 and current.source == 0 and current.effect == "taoyuan",
		"the caster's wounded seat resolves first; scope token identifies only this use")
	_ok(sim.view_for(0).decision.is_empty() and not sim.view_for(3).players[1].has("hand")
		and other.public_ordering_ids == [0], "only the eligible responder sees the offer")
	var remembered: String = current.options[0].id
	if not _act(sim,1,"respond",4):
		return
	_ok(sim.submit(1,current.request_id,current.revision,remembered).reason == "stale_request",
		"one counter command cannot be reused on any target")
	if even:
		var restore: Dictionary = sim.view_for(2).decision
		_ok(restore.negated and restore.target == 0 and restore.card_use == token,
			"counter-counter still belongs to the caster's penalty")
		if not _act(sim,2,"respond",8):
			return
	var view := sim.view_for(0)
	var hp: Array = view.players.map(func(x: Dictionary): return x.hp)
	var heals := _events(view,"heal")
	var nulls := _events(view,"nullified")
	_ok(hp == [3 if even else 2, 4, 2, 4] and view.decision.kind == "play" and not view.has("card_use"),
		"wounded seats after a full seat still heal +1, while full seats do not change")
	_ok(heals.map(func(x: Dictionary): return x.target) == ([0,2,3] if even else [2,3])
		and heals.all(func(x: Dictionary): return x.card == "taoyuan" and x.actor == 0 and x.amount == 1),
		"only actual recoveries in order with correct source and cause")
	_ok(nulls.map(func(x: Dictionary): return x.target) == ([] if even else [0])
		and view.discard_count == (3 if even else 2) and view.public_ordering_ids.is_empty(),
		"odd counters block exactly one seat; all used physical cards leave the stack once")
	_validate(sim,true)


func _wrap_after_death() -> void:
	var sample := _fixture({0:"sha",1:"taoyuan",12:"guohe",13:"guohe",14:"guohe",15:"guohe"},
		[3,1,1,2],HEROES,["nei","fan","zhu","zhong"])
	var sim := Kernel.new()
	if (not _ok(sim.start_match(7,"zhangfei",sample,"disabled",true,true,true),"nonzero caster fixture")
			or not _act(sim,2,"use",0,1) or not _act(sim,2,"use",1)):
		return
	var view := sim.view_for(0)
	var heals := _events(view,"heal")
	_ok(_events(view,"use").back().targets == [2,3,0] and heals.map(func(x: Dictionary): return x.target) == [2,3,0]
		and not view.players[1].alive and view.players[1].hp == 0,
		"start at actual nonzero caster, wrap around, and never revive a dead player")
	_validate(sim,true)


func _jizhi() -> void:
	var sim := Kernel.new()
	var sample := _fixture({0:"taoyuan",4:"wuxie"}, [1,3,4,4], ["huangyueying","caocao","zhaoyun","ganning"])
	if (not _ok(sim.start_match(1,"huangyueying",sample,"disabled",true,true,true),"Jizhi fixture")
			or not _act(sim,0,"use",0)):
		return
	if not _ok(sim.view_for(0).decision.kind == "jizhi" and _events(sim.view_for(0),"heal").is_empty(),
			"the trick opens Jizhi before healing or its first counter"):
		return
	if not _act(sim,0,"invoke") or not _act(sim,1,"pass"):
		return
	_ok(sim.view_for(0).players[0].hp == 2 and sim.view_for(1).decision.target == 1
		and sim.view_for(1).decision.kind == "counter", "pass is scoped; Jizhi does not swallow the next seat")
	if not _act(sim,1,"pass"):
		return
	_validate(sim,true)


func _random_games() -> void:
	var uses := 0
	var heals := 0
	for seed in range(1,25):
		var sim := Kernel.new()
		var policy := "once" if seed%2 == 0 else "disabled"
		if not _ok(sim.start_match(seed,"zhangfei",{},policy,true,true,true),"natural v5 deck"):
			return
		for step in 1600:
			if sim.finished():
				break
			var seat := sim.waiting_seat()
			var v := sim.view_for(seat)
			var move := Ai.pick(v)
			if not _ok(not move.is_empty() and sim.submit(seat,v.decision.request_id,v.revision,move.id).ok
					and sim.audit_zones().is_empty(),"natural match %d at step %d" % [seed,step]):
				return
			if move.action == "use" and move.effective == "taoyuan":
				uses += 1
			for e: Dictionary in sim.view_for(seat).events:
				if e.kind == "heal" and e.get("card") == "taoyuan" and int(e.seq) > int(v.events.back().seq):
					heals += 1
		_ok(sim.finished(), "full v5 game reached settlement")
		_validate(sim,false)
	_ok(uses > 0 and heals > 0,"AI actually uses the card and heals somebody on the ordinary deck")
	print("ORIGINAL_PC_TAOYUAN_DECK 24 complete games, %d uses and %d actual HP gains" % [uses,heals])


func _validate(sim: Kernel, fixture: bool) -> void:
	var record := sim.replay_record()
	_ok(record.ruleset == C.PC_TAOYUAN_RULESET and Replay.validate_replay(record,fixture).ok, "v5 deterministic replay")
	if fixture:
		_ok(not Replay.validate_replay(record,false).ok, "fixture cannot stand in for a normal save")
	var downgraded := record.duplicate(true)
	downgraded.ruleset = C.PC_HARVEST_RULESET
	_ok(not Replay.validate_replay(downgraded,fixture).ok, "changing the rules label cannot accept a different physical deck")


func _act(sim: Kernel, seat: int, action: String, id := -1, target := -1) -> bool:
	var d: Dictionary = sim.view_for(seat).decision
	for op: Dictionary in d.get("options", []):
		if op.action == action and (id < 0 or op.card == id) and (target < 0 or op.target == target):
			return _ok(sim.submit(seat,d.request_id,d.revision,op.id).ok and sim.audit_zones().is_empty(),
				"seat %d submitted %s with valid card locations" % [seat,action])
	return _ok(false,"missing action %s for seat %d: %s" % [action,seat,d])


func _events(view: Dictionary, kind: String) -> Array:
	return view.events.filter(func(e: Dictionary): return e.kind == kind)


func _ok(value: bool, where: String) -> bool:
	_checks += 1
	if not value:
		_failed += 1
		push_error(where)
	return value
