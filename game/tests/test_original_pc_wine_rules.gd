extends SceneTree
## Use legal commands throughout: quota and dodge, elemental chain with
## negative-HP rescue, and the difference between using and responding Sha.

const K := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Replay := preload("res://rules/replay_codec.gd")
var _errors := 0


func _initialize() -> void:
	_quota()
	_chain_rescue("fire")
	_chain_rescue("thunder")
	_response_then_rescue()
	print("ORIGINAL_PC_WINE_RULES %s: quota, dodge, expiry, both elements, self-rescue, and response" % (
		"PASS" if _errors == 0 else "FAIL"))
	quit(int(_errors != 0))


func _quota() -> void:
	var sim := _make({0: _wine(3), 1: _wine(9), 2: ["heart", 4, "sha", "fire"],
		3: ["club", 7, "sha"], 4: ["heart", 2, "shan"]})
	if sim == null or not _act(sim, 0, "use", 0):
		return
	_check(sim.view_for(1).players[0].wine_ready and not _offers(sim, 0, "jiu"), "public mask at full HP; second Wine forbidden")
	if not _act(sim, 0, "use", 2, 1):
		return
	_check(not sim.view_for(0).players[0].wine_ready and _events(sim, "use").back().wine_boost == 1,
		"consumed on declaration, before target response")
	if not _act(sim, 1, "respond", 4) or not _act(sim, 0, "use", 3, 1):
		return
	var damage := _events(sim, "damage")
	_check(damage.size() == 1 and damage[0].amount == 1 and not _offers(sim, 0, "jiu"),
		"boosted fire Sha dodged, next Paoxiao Sha unboosted, quota still spent")
	for seat in [0, 1, 2, 3]:
		if not _close(sim, seat):
			return
	if not _act(sim, 0, "use", 1):
		return
	_check(sim.view_for(0).players[0].wine_ready, "can drink on the next turn")
	if _close(sim, 0):
		_check(not sim.view_for(1).players[0].wine_ready, "unused Wine expires at the actual turn boundary")
		_audit(sim)


func _chain_rescue(nature: String) -> void:
	var sim := _make({0: _wine(3), 1: ["heart" if nature == "fire" else "spade", 4, "sha", nature],
		2: ["club", 10, "tiesuo"], 3: _wine(9), 4: _wine(6), 16: ["diamond", 9, "jiu"]}, [1,4,4,4])
	if sim == null or not _act(sim, 0, "use", 2, 0, [0, 1]) or not _act(sim, 0, "use", 0):
		return
	if not _act(sim, 0, "use", 1, 1):
		return
	var hits := _events(sim, "damage")
	_check(hits.size() == 2 and hits[0].target == 1 and hits[0].amount == 2
		and hits[0].nature == nature and hits[0].wine_boost == 1
		and hits[1].target == 0 and hits[1].chain_from == 1 and hits[1].amount == 2
		and hits[1].nature == nature and not hits[1].has("wine_boost"), "base 2 propagates, not a second Wine modifier")
	var own := sim.view_for(0)
	_check(own.players[0].hp == -1 and own.decision.kind == "rescue" and _offers(sim, 0, "jiu"),
		"self-rescue still offered after active Wine has already been used")
	if not _act(sim, 0, "respond", 3):
		return
	_check(sim.view_for(0).players[0].hp == 0 and sim.view_for(0).decision.kind == "rescue",
		"zero HP still needs rescue")
	if not _act(sim, 0, "respond", 16):
		return
	own = sim.view_for(0)
	var heal := _events(sim, "heal")
	var use := _events(sim, "use")
	_check(heal.size() == 2 and heal[0].card == "jiu" and heal[1].amount == 1
		and use[-1].wine_rescue and use[-2].wine_rescue and _events(sim, "respond").is_empty()
		and own.players[0].hp == 1 and not own.players[0].wine_ready and not own.players[0].linked
		and own.players[1].hp == 2 and not own.players[1].linked, "repeat Wine is a public use on self; resolves both chains")
	_audit(sim)


func _response_then_rescue() -> void:
	var sim := _make({0: _wine(3), 1: _wine(9), 2: ["club", 1, "juedou"],
		3: ["club", 5, "sha", "thunder"], 4: _wine(6), 5: ["spade", 7, "sha"],
		6: ["spade", 8, "sha"], 16: ["club", 7, "sha"]}, [1,4,4,4])
	if sim == null or not _act(sim, 0, "use", 0) or not _act(sim, 0, "use", 2, 1):
		return
	if not _act(sim, 1, "respond", 5) or not _act(sim, 0, "respond", 3) or not _act(sim, 1, "respond", 6):
		return
	_check(sim.view_for(0).players[0].wine_ready, "responding with elemental Sha in duel does not spend Wine")
	if not _act(sim, 0, "pass"):
		return
	if not _act(sim, 0, "respond", 1):
		return
	_check(sim.view_for(0).players[0].wine_ready, "self-rescue does not overwrite pending active Wine")
	if not _act(sim, 0, "use", 16, 1):
		return
	var hits := _events(sim, "damage")
	_check(hits.size() == 2 and hits[-1].card == "sha" and hits[-1].amount == 2 and not hits[-1].has("nature"),
		"ordinary Sha consumes pending Wine and hits for two")
	# A different seat holding Wine alone cannot get a rescue command.
	var denied := _make({0: ["club", 7, "sha"], 8: _wine(3)}, [4,1,4,4])
	if denied != null and _act(denied, 0, "use", 0, 1):
		_check(denied.waiting_seat() == 0 and not denied.view_for(2).players[1].alive,
			"third seat's Wine cannot help another dying player")
		_audit(denied)
	_audit(sim)


func _make(rows: Dictionary, hp := [4,4,4,4]) -> K:
	var deck := []
	for i in 48:
		deck.append(rows.get(i, ["spade", (i % 10) + 1, "bagua"]))
	var fixture := {"deck": deck, "hp": hp, "heroes": ["zhangfei","ganning","zhaoyun","guanyu"],
		"roles": ["zhu","fan","nei","zhong"]}
	var sim := K.new()
	if not _check(sim.start_match(14, "zhangfei", fixture, "disabled",
			false,false,false,false,false,false,false,false,false,false,false,true), "v14 fixture"):
		return null
	return sim


func _wine(rank: int) -> Array:
	return ["club", rank, "jiu"]


func _offers(s: K, seat: int, effective: String) -> bool:
	return s.view_for(seat).decision.get("options", []).any(func(o: Dictionary) -> bool: return o.effective == effective)


func _act(s: K, seat: int, action: String, id := -1, target := -1, pair := []) -> bool:
	var d: Dictionary = s.view_for(seat).decision
	for o: Dictionary in d.get("options", []):
		if (o.action == action and (id < 0 or o.card == id) and (target < 0 or o.target == target)
				and (pair.is_empty() or o.get("targets", []) == pair)):
			return _check(s.submit(seat, d.request_id, d.revision, o.id).ok, "submit " + o.id)
	return _check(false, "missing legal %s:%d:%d at seat %d in %s" % [action,id,target,seat,d.get("kind")])


func _close(s: K, seat: int) -> bool:
	if not _act(s, seat, "end"):
		return false
	while s.waiting_seat() == seat:
		var d: Dictionary = s.view_for(seat).decision
		var id := int(d.options.back().card)
		if d.kind != "discard" or not _act(s, seat, "discard", id):
			return _check(false, "only legal discards after end")
	return true


func _events(s: K, kind: String) -> Array:
	return s.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _audit(s: K) -> void:
	_check(s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok, "conservation and deterministic replay")


func _check(result: bool, label: String) -> bool:
	if not result:
		_errors += 1
		push_error("WINE RULES: " + label)
	return result
