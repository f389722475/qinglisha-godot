extends SceneTree
## Three narrow integrations: normal/dodged/converted use, physical response, and Collateral.

const K := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Replay := preload("res://rules/replay_codec.gd")
const FX := preload("res://presentation/battle/battle_fx.gd")
var _errors := 0


func _initialize() -> void:
	_native_or_wusheng()
	_armor_and_longdan()
	_response_and_collateral()
	print("ORIGINAL_PC_ELEMENTAL_SHA_RULES %s: subtype, shared quota, response, conversion and borrowed Sha" % (
		"PASS" if _errors == 0 else "FAIL"))
	quit(int(_errors != 0))


func _native_or_wusheng() -> void:
	var rows := {0: ["heart", 4, "sha", "fire"], 1: ["spade", 5, "sha", "thunder"],
		2: ["club", 10, "tiesuo"]}
	for skill in ["", "wusheng"]:
		var s := _make(["guanyu", "ganning", "zhaoyun", "zhangfei"], rows)
		if s == null or not _act(s, 0, "use", 2, [0, 1]):
			return
		var own := s.view_for(0)
		var options: Array = own.decision.options
		var variants: Array = options.filter(func(o: Dictionary) -> bool: return o.card == 0 and o.target == 1)
		if not _ok(own.hand[0].nature == "fire" and own.hand[0].suit == "heart" and variants.size() == 2
			and variants[0].nature == "fire" and variants[1].skill == "wusheng" and not variants[1].has("nature"),
			"both declared forms, same physical suit, distinct options"):
			return
		_ok(not options.any(func(o: Dictionary) -> bool: return o.card == 0 and o.target == 2),
			"fire Sha uses ordinary attack distance")
		if not _act(s, 0, "use", 0, [1], skill):
			return
		var damage := _events(s, "damage")
		var v := s.view_for(0)
		var use := _events(s, "use").back() as Dictionary
		if skill.is_empty():
			_ok(damage.size() == 2 and damage[0].nature == "fire" and damage[1].chain_from == 1
				and not FX.is_plain_sha_damage(damage[0]) and not v.players[0].linked and not v.players[1].linked
				and use.nature == "fire" and not use.virtual, "natural fire propagates")
		else:
			_ok(damage.size() == 1 and FX.is_plain_sha_damage(damage[0]) and v.players[0].linked
				and v.players[1].linked and use.shown.nature == "fire" and not use.has("nature") and use.virtual,
				"Wusheng release is ordinary Sha; printed fire metadata remains")
		_ok(not v.decision.options.any(func(o: Dictionary) -> bool: return o.effective == "sha"),
			"fire and thunder share the one-Sha quota")
		_audit(s)


func _armor_and_longdan() -> void:
	var s := _make(["zhangfei", "zhaoyun", "guanyu", "ganning"], {0: ["club", 8, "sha", "thunder"],
		1: ["spade", 5, "sha", "thunder"], 2: ["club", 10, "tiesuo"],
		4: ["heart", 4, "sha", "fire"], 5: ["club", 6, "bagua"], 26: ["heart", 8, "tao"]})
	if s == null or not _act(s, 0, "use", 2, [0, 1]):
		return
	if not _act(s, 0, "end"):
		return
	while s.waiting_seat() == 0:
		if not _act(s, 0, "discard", 16 if _has(s, 0, 16) else 17):
			return
	if not _act(s, 1, "use", 5, [1]) or not _act(s, 1, "end"):
		return
	while s.waiting_seat() == 1:
		var d: Dictionary = s.view_for(1).decision
		if not _act(s, 1, "discard", int(d.options.back().card)):
			return
	for at in [2, 3]:
		if not _act(s, at, "end"):
			return
		while s.waiting_seat() == at:
			var d: Dictionary = s.view_for(at).decision
			if not _act(s, at, "discard", int(d.options.back().card)):
				return
	if not _act(s, 0, "use", 0, [1]):
		return
	var d: Dictionary = s.view_for(1).decision
	if not _ok(d.nature == "thunder" and d.effect == "sha"
			and d.options.any(func(o: Dictionary) -> bool: return o.action == "armor")
			and d.options.any(func(o: Dictionary) -> bool: return o.card == 4 and o.skill == "longdan"),
			"same dodge window offers both armor and Longdan from fire Sha"):
		return
	if not _act(s, 1, "respond", 4, [], "longdan"):
		return
	if not _act(s, 0, "use", 1, [1]):
		return
	if not _act(s, 1, "armor"):
		return
	var answers := _events(s, "respond")
	_ok(_events(s, "damage").is_empty() and s.view_for(0).players[1].linked and answers.size() == 2
		and answers[0].card == "shan" and answers[0].shown.nature == "fire" and not answers[0].has("nature")
		and answers[1].card == "shan" and answers[1].virtual and not answers[1].has("shown"),
		"converted Shan and a red Bagua judge stop both elemental hits")
	_audit(s)


func _response_and_collateral() -> void:
	var s := _make(["zhangfei", "guanyu", "ganning", "caocao"], {
		0: ["club", 12, "jiedao"], 1: ["club", 7, "nanman"], 2: ["club", 10, "tiesuo"],
		4: ["spade", 4, "sha", "thunder"], 5: ["club", 5, "sha", "thunder"], 18: ["spade", 6, "qinggang"]})
	if s == null or not _act(s, 0, "use", 2, [2, 3]) or not _act(s, 0, "use", 1):
		return
	if not _act(s, 1, "respond", 4):
		return
	var response := _events(s, "respond").back() as Dictionary
	_ok(response.nature == "thunder" and response.card == "sha" and s.view_for(0).players[1].hp == 4,
		"pure thunder-Sha response satisfies Nanman without dealing damage")
	if not _act(s, 3, "pass"):
		return
	# Gain a legitimate weapon on Guanyu's own next turn; cast Collateral
	# on the following lap so the nested use goes through real requests.
	if not _close_turn(s, 0) or not _act(s, 1, "use", 18, [1]):
		return
	if not _close_turn(s, 1) or not _close_turn(s, 2) or not _close_turn(s, 3):
		return
	var mark := int(s.view_for(0).events.back().seq)
	if not _act(s, 0, "use", 0, [1]):
		return
	var d: Dictionary = s.view_for(1).decision
	if not _ok(d.kind == "collateral_sha" and d.collateral_victim == 2, "specific legal borrowed-Sha target"):
		return
	if not _act(s, 1, "use_sha", 5, [2]) or not _act(s, 3, "invoke"):
		return
	var hits := _events(s, "damage").filter(func(e: Dictionary) -> bool: return e.seq > mark)
	_ok(hits.size() == 2 and hits[0].actor == 1 and hits[0].nature == "thunder" and hits[0].target == 2
		and hits[1].actor == 1 and hits[1].target == 3 and hits[1].chain_from == 2
		and s._sha_used == 0 and _has(s, 3, 5) and s.view_for(1).players[1].weapon.id == 18,
		"borrowed thunder hits/propagates with the holder as source; Cao Cao receives the physical Sha")
	_audit(s)


func _make(heroes: Array, rows: Dictionary) -> K:
	var deck := []
	for i in 48:
		deck.append(rows.get(i, ["spade", (i % 10) + 1, "bagua"]))
	var fixture := {"deck": deck, "heroes": heroes, "roles": ["zhu","zhong","nei","fan"]}
	var s := K.new()
	var hero: String = heroes[0]
	if not _ok(s.start_match(13, hero, fixture, "disabled", false,false,false,false,false,false,false,false,false,false,true),
			"v13 fixture starts"):
		return null
	_ok(not K.new().start_match(13, hero, fixture, "disabled", false,false,false,false,false,false,false,false,false,true),
		"old rules reject the fourth column")
	return s


func _close_turn(s: K, at: int) -> bool:
	if not _act(s, at, "end"):
		return false
	while s.waiting_seat() == at:
		var d: Dictionary = s.view_for(at).decision
		if not _ok(d.kind == "discard", "end turns only through discard"):
			return false
		if not _act(s, at, "discard", int(d.options.back().card)):
			return false
	return true


func _act(s: K, at: int, action: String, id := -1, targets: Array = [], skill := "") -> bool:
	var d: Dictionary = s.view_for(at).decision
	for o: Dictionary in d.get("options", []):
		if (o.action == action and (id < 0 or o.card == id) and o.skill == skill
				and (targets.is_empty() or o.get("targets", [o.target]) == targets)):
			if id == 0 and action == "use" and o.effective == "jiedao" and o.collateral_victim != 2:
				continue
			return _ok(s.submit(at, d.request_id, d.revision, o.id).ok, "submit " + o.id)
	return _ok(false, "missing %s:%d:%s/%s at %d (%s)" % [action, id, targets,skill,at,d.get("kind")])


func _events(s: K, kind: String) -> Array:
	return s.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _has(s: K, seat: int, id: int) -> bool:
	return s.view_for(seat).hand.any(func(c: Dictionary) -> bool: return c.id == id)


func _audit(s: K) -> void:
	_ok(s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok,
		"conservation and deterministic replay")


func _ok(value: bool, label: String) -> bool:
	if not value:
		_errors += 1
		push_error("ELEMENTAL SHA RULES: " + label)
	return value
