extends SceneTree
## Decision-boundary cases for legality, counter, and the three source zones.

const Kernel := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Replay := preload("res://rules/replay_codec.gd")
var _errors := 0


func _initialize() -> void:
	_distance()
	_privacy_and_counter()
	_public_pick()
	_check(C.identity_deck(C.PC_SNATCH_RULESET).size() == C.identity_deck(C.PC_LIGHTNING_RULESET).size() + 5,
		"only the v9 deck gains five physical Snatches")
	print("ORIGINAL_PC_SNATCH_RULES %s: distance/Qicai, counter, privacy, equipment and judgment" % ["PASS" if _errors == 0 else "FAIL"])
	quit(int(_errors > 0))


func _distance() -> void:
	for hero in ["zhangfei", "huangyueying"]:
		var setup := _fixture({0:"shunshou", 1:"qinggang"}, hero)
		var old := Kernel.new()
		_check(not old.start_match(4,hero,setup,"disabled",false,false,false,false,false,true),
			"v8 cannot load a v9 custom deck")
		var sim := _start(setup,hero)
		if sim == null or not _act(sim,"use",1,0):
			continue
		var seats: Array = sim.view_for(0).decision.options.filter(func(o: Dictionary) -> bool:
			return o.effective == "shunshou").map(func(o: Dictionary) -> int: return o.target)
		_check(seats == ([1,2,3] if hero == "huangyueying" else [1,3]),
			"self excluded, seat distance rather than Qinggang range; Qicai bypasses distance")


func _privacy_and_counter() -> void:
	for canceled in [true,false]:
		var sim := _start(_fixture({0:"shunshou", 4:"wuxie", 5:"tao", 6:"sha", 7:"shan"}))
		if sim == null or not _act(sim,"use",0,1):
			continue
		var v := sim.view_for(1)
		_check(v.decision.kind == "counter" and sim.view_for(0).decision.is_empty(),
			"target/counter precede any region choice")
		if not _act(sim,"respond" if canceled else "pass",4 if canceled else -1):
			continue
		if canceled:
			var after := sim.view_for(0)
			_check(after.decision.kind == "play" and _events(after,"snatch_taken").is_empty()
				and after.players[1].hand_count == 3 and sim._discard.has(0),
				"odd Wuxie spends Snatch and no target material is taken")
			continue
		var source := sim.view_for(0)
		var pick: Dictionary = source.decision
		var before := sim.fingerprint()
		var visible_to_bystander := sim.view_for(2)
		_check(pick.kind == "dismantle" and pick.options.size() == 1 and pick.options[0].action == "hidden"
			and pick.options[0].card == -1 and visible_to_bystander.decision.is_empty()
			and not sim.submit(0,pick.request_id,pick.revision,"hidden:5:1::").ok and sim.fingerprint() == before,
			"viewer-only selection; cannot specify or probe a hidden card ID")
		var original: Array = sim.view_for(1).hand
		if not _act(sim,"hidden"):
			continue
		var latest := sim.view_for(0)
		var result: Dictionary = _events(latest,"snatch_taken").back()
		var material: Dictionary = latest.hand.back()
		_check(result.zone == "hand" and result.amount == 1 and not result.has("shown")
			and not result.has("id") and original.has(material) and not sim.view_for(1).hand.has(material)
			and not sim._discard.has(material.id) and not sim._ordering.has(material.id)
			and sim.view_for(2).events.has(result) and not sim.view_for(2).hand.has(material),
			"only the resulting hand reveals the drawn identity, not public events or shared routes")
		_check(sim.audit_zones().is_empty() and Replay.validate_replay(sim.replay_record()).ok,
			"deterministic private random movement and replay")


func _public_pick() -> void:
	var setup := _fixture({0:"qinggang", 1:"bagua", 12:"shunshou", 13:"shunshou", 14:"lebu", 15:"bingliang"}, "zhangfei", true)
	var sim := _start(setup)
	if sim == null or not _act(sim,"use",0,1) or not _act(sim,"use",1,1) or not _end_turn(sim,1):
		return
	if not _end_turn(sim,2) or not _end_turn(sim,3):
		return
	if not _act(sim,"use",14,1) or not _act(sim,"use",15,1) or not _act(sim,"use",12,1):
		return
	var d: Dictionary = sim.view_for(0).decision
	_check(d.options.size() == 5 and d.options.filter(func(op: Dictionary) -> bool:
		return op.action == "remove_judgment").size() == 2, "public weapon, armor and two separate judgment IDs offered alongside a hand back")
	if not _act(sim,"remove_judgment",15,1) or not _act(sim,"use",13,1) or not _act(sim,"remove_armor",-1,1):
		return
	var v := sim.view_for(0)
	var got := _events(v,"snatch_taken")
	_check(v.players[1].judgment.size() == 1 and v.players[1].judgment[0].card.id == 14
		and v.players[1].armor.is_empty() and v.players[1].weapon.id == 0 and v.players[0].armor.is_empty()
		and v.hand[-2].id == 15 and v.hand[-1].id == 1 and got[0].shown.id == 15 and got[1].shown.id == 1
		and not sim._discard.has(15) and not sim._discard.has(1) and sim.audit_zones().is_empty(),
		"known entities enter hand once, not discard or equipped; adjacent cards untouched")


func _fixture(types: Dictionary, hero := "zhangfei", remote_lord := false) -> Dictionary:
	var deck := []
	for i in 40:
		deck.append(["spade" if i % 2 == 0 else "heart", (i%13)+1, types.get(i,"shan")])
	return {"deck":deck, "roles":["fan","zhu","zhong","nei"] if remote_lord else ["zhu","fan","zhong","nei"],
		"heroes":[hero,"guanyu","caocao","ganning"]}


func _start(fixture: Dictionary, hero := "zhangfei") -> Kernel:
	var sim := Kernel.new()
	if not _check(sim.start_match(4,hero,fixture,"disabled",false,false,false,false,false,false,true),"v9 starts"):
		return null
	return sim


func _act(sim: Kernel, action: String, card := -1, target := -1) -> bool:
	var seat := sim.waiting_seat()
	var v := sim.view_for(seat)
	for o: Dictionary in v.decision.options:
		if o.action == action and (card < 0 or o.card == card) and (target < 0 or o.target == target):
			return _check(sim.submit(seat,v.decision.request_id,v.revision,o.id).ok, "legal option " + o.id)
	return _check(false, "missing %s at seat %d (%d,%d)" % [action,seat,card,target])


func _end_turn(sim: Kernel, seat: int) -> bool:
	if not _check(sim.waiting_seat() == seat,"seat %d starts/continues turn" % seat) or not _act(sim,"end"):
		return false
	while sim.waiting_seat() == seat and sim.view_for(seat).decision.kind == "discard":
		if not _act(sim,"discard",sim.view_for(seat).decision.options.back().card):
			return false
	return true


func _events(v: Dictionary, kind: String) -> Array:
	return v.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _check(ok: bool, label: String) -> bool:
	if not ok:
		_errors += 1
		push_error("SNATCH RULES " + label)
	return ok
