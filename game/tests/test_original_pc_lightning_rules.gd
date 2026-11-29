extends SceneTree
## Real decisions in small fixed decks: odd Wuxie → move → hit → death or rescue;
## two living occupied seats → one judgment per turn, then ordinary Guohe removal.

const Kernel := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Replay := preload("res://rules/replay_codec.gd")
var _checks := 0
var _fails := 0


func _initialize() -> void:
	_counter_hit(false)
	_counter_hit(true)
	_retention()
	print("ORIGINAL_PC_LIGHTNING_RULES %s: %d assertions" % ["PASS" if _fails == 0 else "FAIL", _checks])
	quit(int(_fails > 0))


func _counter_hit(save: bool) -> void:
	var sim := Kernel.new()
	var setup := _fixture({0:["spade",1,"shandian"], 1:["club",12,"wuxie"], 2:["heart",4,"tao"],
		26:["spade",2 if save else 9,"sha"]}, ["zhangfei","caocao","ganning","guanyu"], [4,3,4,4])
	if not _ok(sim.start_match(14,"zhangfei",setup,"disabled",false,false,false,false,false,true), "v8 fixture"):
		return
	_ok(not Kernel.new().start_match(14,"zhangfei",setup,"disabled",false,false,false,false,true),
		"v7 rejects Lightning in a custom deck")
	var v := sim.view_for(0)
	var legal: Array = v.decision.options.filter(func(o: Dictionary) -> bool: return o.effective == "shandian")
	if not _ok(legal.size() == 1 and legal[0].target == 0 and legal[0].card == 0 and v.lord == 0, "Lightning has exactly one legal target: self"):
		return
	if not _act(sim,"use",0,0):
		return
	v = sim.view_for(0)
	if not _ok(v.players[0].judgment[0].card.id == 0 and v.decision.kind == "play"
			and _events(v,"judge_begin").is_empty(), "placement does not flip or ask Wuxie"):
		return
	for seat in 4:
		if not _end(sim,seat):
			return
	var pending := sim.view_for(0)
	if not _ok(pending.decision.kind == "counter" and pending.delayed_judgment.target == 0
			and _events(pending,"judge").is_empty(), "first active judgment waits before revealing any face"):
		return
	if not _act(sim,"respond",1):
		return
	v = sim.view_for(0)
	var transfer := _events(v,"judgment_transfer")
	if not _ok(v.active == 0 and v.deck_count == pending.deck_count - 2 and _events(v,"judge").is_empty()
			and transfer.size() == 1 and transfer[0].actor == 0 and transfer[0].target == 1 and transfer[0].shown.id == 0
			and v.players[0].judgment.is_empty() and v.players[1].judgment[0].card.id == 0
			and sim.audit_zones().is_empty(), "odd Wuxie moves the same card without taking a judgment draw"):
		return
	if not _end(sim, 0):
		return
	v = sim.view_for(0)
	var damage := _events(v,"damage")
	var judged := _events(v,"judge")
	if not _ok(v.decision.kind == "rescue" and v.decision.target == 1 and v.decision.source == -1
			and v.players[1].hp == 0 and v.players[1].alive and not v.has("delayed_judgment")
			and judged.size() == 1 and judged[0].effect == "shandian" and judged[0].shown.id == 26
			and damage.size() == 1 and damage[0].actor == -1 and damage[0].target == 1
			and damage[0].amount == 3 and damage[0].nature == "thunder"
			and 0 in v.public_ordering_ids and sim._discard.has(26) and not sim._discard.has(0)
			and v.players[1].judgment.is_empty() and sim.audit_zones().is_empty(),
			"♠2 or ♠9 yields one source-less 3-point hit; judgment card is discarded but Lightning remains live during rescue"):
		return
	if not _act(sim,"respond" if save else "pass",2 if save else -1):
		return
	if save:
		var hero := sim.view_for(1)
		if not _ok(hero.decision.kind == "jianxiong" and hero.players[1].hp == 1, "Cao Cao resumes at one HP, then may use Jianxiong"):
			return
		if not _act(sim,"invoke"):
			return
		_ok(sim.view_for(1).hand.any(func(c: Dictionary) -> bool: return c.id == 0)
			and not sim._discard.has(0) and sim._discard.has(26), "Jianxiong takes the damage card, never the judgment card")
	else:
		var death := sim.view_for(0)
		_ok(not death.players[1].alive and death.active == 2 and _events(death,"death")[0].source == -1
			and _events(death,"reward").is_empty() and _events(death,"penalty").is_empty()
			and sim._discard.count(0) == 1 and sim._discard.count(26) == 1, "unrescued rebel: next seat, no kill reward and no duplicate material")
	_ok(sim.audit_zones().is_empty() and Replay.validate_replay(sim.replay_record(),true).ok,
		"card zones and ruleset replay match after judgment and damage")


func _retention() -> void:
	var sim := Kernel.new()
	var setup := _fixture({0:["spade",1,"shandian"], 1:["club",5,"sha"], 2:["spade",6,"qinggang"],
		3:["diamond",7,"sha"], 4:["heart",12,"shandian"], 20:["spade",10,"sha"], 21:["spade",9,"guohe"]},
		["zhangfei","guanyu","ganning","caocao"],[4,4,1,1])
	if not _ok(sim.start_match(14,"zhangfei",setup,"disabled",false,false,false,false,false,true), "retention fixture"):
		return
	for pair in [[0,0],[2,0],[1,2]]:
		if not _act(sim,"use",pair[0],pair[1]):
			return
	if not _end(sim,0) or not _act(sim,"use",4,1) or not _act(sim,"use",5,3) or not _end(sim,1):
		return
	var v := sim.view_for(0)
	var judged := _events(v,"judge")
	if not _ok(v.decision.kind == "play" and v.active == 0 and not v.players[2].alive and not v.players[3].alive
			and judged.size() == 1 and judged[0].shown.id == 20 and not judged[0].effective
			and judged[0].next_seat == 0 and v.players[0].judgment[0].card.id == 0
			and v.players[1].judgment[0].card.id == 4 and v.players[0].hp == 4,
			"♠10 misses, dead and occupied seats are skipped; retained Lightning waits a whole new turn"):
		return
	if not _act(sim,"use",21,1) or not _act(sim,"remove_judgment",4,1):
		return
	_ok(sim.view_for(0).players[1].judgment.is_empty() and sim._discard.count(4) == 1
		and sim.view_for(0).players[0].judgment[0].card.id == 0 and sim.audit_zones().is_empty(),
		"Guohe discards the selected Lightning; it does not run the judgment transfer")


func _fixture(swaps: Dictionary, heroes: Array, hp: Array) -> Dictionary:
	var deck := []
	for i in 48:
		deck.append(swaps.get(i,["diamond", (i%13)+1, "sha"]))
	return {"deck":deck, "roles":["zhu","fan","zhong","nei"], "heroes":heroes, "hp":hp}


func _end(sim: Kernel, seat: int) -> bool:
	if not _ok(sim.waiting_seat() == seat, "expected turn at seat %d" % seat) or not _act(sim,"end"):
		return false
	while sim.waiting_seat() == seat and sim.view_for(seat).decision.kind == "discard":
		var op: Dictionary = sim.view_for(seat).decision.options.back()
		if not _act(sim,"discard",op.card):
			return false
	return true


func _act(sim: Kernel, action: String, card := -1, target := -1) -> bool:
	var seat := sim.waiting_seat()
	var d: Dictionary = sim.view_for(seat).decision
	for op: Dictionary in d.get("options",[]):
		if op.action == action and (card < 0 or card == op.card) and (target < 0 or target == op.target):
			return _ok(sim.submit(seat,d.request_id,d.revision,op.id).ok, "accept %d/%s/%d/%d" % [seat,action,card,target])
	return _ok(false, "not offered %d/%s/%d/%d at %s" % [seat,action,card,target,d.get("kind", "")])


func _events(view: Dictionary, kind: String) -> Array:
	return view.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _ok(value: bool, what: String) -> bool:
	_checks += 1
	if not value:
		_fails += 1
		push_error("LIGHTNING RULES " + what)
	return value
