extends SceneTree
## One use/recast fixture and the two real elemental damage sources.

const K := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Replay := preload("res://rules/replay_codec.gd")
var _errors := 0


func _initialize() -> void:
	_use_or_recast()
	_fire()
	_thunder(false)
	_thunder(true)
	print("ORIGINAL_PC_CHAIN_RULES %s: per-target Wuxie, recast, linked fire/thunder and terminal cutoff" % (
		"PASS" if _errors == 0 else "FAIL"))
	quit(int(_errors > 0))


func _use_or_recast() -> void:
	var sim := _start("huangyueying", ["huangyueying", "zhangfei", "ganning", "zhaoyun"], [3, 4, 4, 4],
		{0: "tiesuo", 1: "tiesuo", 2: "tiesuo", 4: "wuxie"})
	if sim == null:
		return
	var d: Dictionary = sim.view_for(0).decision
	var before := sim.fingerprint()
	_ok(not sim.submit(0, d.request_id, d.revision, "use:1:0:tiesuo::2:3").ok
		and sim.fingerprint() == before, "three (or forged) targets cannot advance the request")
	if not _act(sim, 0, "recast", 0):
		return
	var recast := _events(sim, "discard")
	_ok(recast.size() == 1 and recast[0].reason == "recast" and recast[0].shown.id == 0
		and sim.view_for(0).hand.size() == 6 and _events(sim, "use").is_empty()
		and sim.view_for(0).decision.kind == "play", "recast puts the face in discard and draws once, no Jizhi/Wuxie")
	if not _act(sim, 0, "use", 1, [0, 2]):
		return
	if not _ok(sim.view_for(0).decision.kind == "jizhi", "a targeted use still offers Jizhi exactly once"):
		return
	if not _act(sim, 0, "pass"):
		return
	d = sim.view_for(1).decision
	if not _ok(d.kind == "counter" and d.target == 0, "first counter window names the self target"):
		return
	if not _act(sim, 1, "pass"):
		return
	var next: Dictionary = sim.view_for(1).decision
	if not _ok(next.kind == "counter" and next.target == 2 and next.card_use == d.card_use,
			"next target gets a separate counter window on the same use"):
		return
	if not _act(sim, 1, "respond", 4):
		return
	var v := sim.view_for(0)
	_ok(v.players[0].linked and not v.players[2].linked and _events(sim, "nullified").size() == 1,
		"Wuxie changes only the chosen target's result")
	if not _act(sim, 0, "use", 2, [0]) or not _act(sim, 0, "pass"):
		return
	_ok(not sim.view_for(0).players[0].linked, "a second use releases the existing chain")
	_audit(sim)


func _fire() -> void:
	var sim := _start("zhangfei", ["zhangfei", "caocao", "guanyu", "ganning"], [4, 4, 4, 4],
		{0: "tiesuo", 1: "tiesuo", 2: "huogong", 3: "sha"})
	if sim == null:
		return
	if not _act(sim, 0, "use", 0, [0, 1]) or not _act(sim, 0, "use", 1, [3]) or not _act(sim, 0, "use", 3, [3]):
		return
	if not _act(sim, 3, "pass"):
		return
	_ok(_events(sim, "damage").size() == 1 and sim.view_for(0).players[3].linked,
		"ordinary Sha leaves the connection intact")
	if not _act(sim, 0, "use", 2, [1]) or not _act(sim, 1, "reveal", 4) or not _act(sim, 0, "discard", 16):
		return
	if not _ok(sim.view_for(1).decision.kind == "jianxiong" and _events(sim, "damage").size() == 2
			and sim.view_for(0).players[1].linked, "primary damage pauses propagation until Jianxiong resolves"):
		return
	if not _act(sim, 1, "invoke"):
		return
	var damage := _events(sim, "damage").slice(1)
	var carried := damage.all(func(e: Dictionary) -> bool:
		return e.actor == 0 and e.nature == "fire" and e.amount == 1 and e.card == "huogong")
	_ok(damage.map(func(e: Dictionary) -> int: return e.target) == [1, 0, 3]
		and carried
		and not damage[0].has("chain_from") and damage[1].chain_from == 1 and damage[2].chain_from == 1,
		"damage resumes in active-turn order, keeps original source/material/nature, never branches")
	var p: Array = sim.view_for(0).players
	_ok(p[0].hp == 3 and p[1].hp == 3 and p[2].hp == 4 and p[3].hp == 2
		and p.all(func(s: Dictionary) -> bool: return not s.linked)
		and sim._players[1].hand.has(2) and not sim._discard.has(2), "unlinked seat untouched and card stays with Cao Cao")
	_audit(sim)


func _thunder(terminal: bool) -> void:
	var origin := 0 if terminal else 1
	var sim := _start("zhangfei", ["zhangfei", "guanyu", "zhaoyun", "ganning"], [3, 3, 4, 4],
		{0: "tiesuo", (0 if terminal else 4) + 1: "shandian"})
	if sim == null:
		return
	if not _act(sim, 0, "use", 0, [origin, 2]):
		return
	if not terminal and not _close_turn(sim, 0):
		return
	if not _act(sim, origin, "use", origin * 4 + 1, [origin]):
		return
	for offset in range(4):
		if not _close_turn(sim, (origin + offset) % 4):
			return
	var damage := _events(sim, "damage")
	var death := _events(sim, "death")
	var v := sim.view_for(0)
	_ok(damage.map(func(e: Dictionary) -> int: return e.target) == ([0] if terminal else [1, 2])
		and damage.all(func(e: Dictionary) -> bool: return e.actor == -1 and e.nature == "thunder" and e.amount == 3)
		and death.size() == 1 and not v.players[origin].linked
		and (sim.finished() and v.players[2].linked and v.players[2].hp == 4 if terminal else (
			not sim.finished() and damage[1].chain_from == 1 and death[0].seq < damage[1].seq
			and not v.players[2].linked and v.players[2].hp == 1)),
		"source-less Lightning continues after the first lethal hit only if the game itself continues")
	_audit(sim)


func _start(hero: String, heroes: Array, hp: Array, chosen: Dictionary) -> K:
	var cards := []
	for i in 40:
		cards.append(["spade", (i % 7) + 2, chosen.get(i, "shan")])
	var fixture := {"deck": cards, "roles": ["zhu", "zhong", "nei", "fan"], "heroes": heroes, "hp": hp}
	var sim := K.new()
	if not _ok(sim.start_match(6, hero, fixture, "disabled", false,false,false,false,false,false,false,false,false,true),
		"v12 fixture starts"):
		return null
	_ok(not K.new().start_match(6, hero, fixture, "disabled", false,false,false,false,false,false,false,false,true),
		"v11 cannot load the new physical card")
	return sim


func _close_turn(sim: K, at: int) -> bool:
	if not _act(sim, at, "end"):
		return false
	for i in 12:
		var d: Dictionary = sim.view_for(at).decision
		if d.get("kind") != "discard":
			return true
		if not _act(sim, at, "discard", int(d.options.back().card)):
			return false
	return _ok(false, "discard must close the turn")


func _act(sim: K, at: int, action: String, id := -1, targets: Array = []) -> bool:
	var d: Dictionary = sim.view_for(at).decision
	for op: Dictionary in d.get("options", []):
		if op.action == action and (id < 0 or op.card == id) and (targets.is_empty() or op.get("targets", [op.target]) == targets):
			return _ok(sim.submit(at, d.request_id, d.revision, op.id).ok, "submit " + op.id)
	return _ok(false, "missing %s:%d:%s at %d (%s)" % [action, id, targets, at, d.get("kind")])


func _events(sim: K, kind: String) -> Array:
	return sim.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _audit(sim: K) -> void:
	_ok(sim.audit_zones().is_empty() and Replay.validate_replay(sim.replay_record()).ok,
		"conservation and exact deterministic replay")


func _ok(value: bool, reason: String) -> bool:
	if not value:
		_errors += 1
		push_error("CHAIN RULES: " + reason)
	return value
