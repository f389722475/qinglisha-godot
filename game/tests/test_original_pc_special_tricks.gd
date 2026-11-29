extends SceneTree
## Actual core decisions, including private choices; no direct mutation of match state.

const K := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const S := preload("res://content/pc_special_cards.gd")
const R := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Art := preload("res://presentation/original_pc/hand/hand_art.gd")
var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	_catalog()
	_siege()
	_laughter_and_blessing()
	_beauty()
	_qizheng()
	_cross_sea()
	_balance()
	_natural()
	for desc in _failures:
		print("FAIL ", desc)
	print("SPECIAL_TRICKS %s: 7/7 faces, %d assertions" % ["PASS" if _failures.is_empty() else "FAIL", _checks])
	quit(int(not _failures.is_empty()))


func _catalog() -> void:
	var tile := Tile.new()
	for i in S.PRACTICE_ADDITIONS.size():
		var row: Array = S.PRACTICE_ADDITIONS[i]
		tile.setup({"id": i, "type": row[2], "suit": row[0], "rank": row[1]}, true, false)
		_check(tile._layers.size() >= 4, "printed face " + String(row[2]))
		for f: Dictionary in tile._layers:
			_check(Art.frame_texture(f.frame).region.has_area(), "native region " + String(f.frame))
	tile.free()
	_check(C.identity_deck(S.RULESET).size() == 168 and C.identity_deck(S.RULESET).slice(0, 161) == C.identity_deck(C.PC_CARD_RULES),
		"independent practice recipe")
	var bad: Dictionary = {"deck": _rows({0: _row("du")})}
	_check(not K.new().start_card_lab(1, "zhangfei", S.RULESET, bad), "a different lab cannot inject Poison")


func _siege() -> void:
	var k := _ready_match({0: _row("binglinchengxiax"), 18: _row("tao"), 19: ["club", 7, "sha", "thunder"],
		20: _row("lebu"), 21: _row("sha")})
	if k == null or not _act(k, "use", 0, 2):
		return
	_check(_events(k, "sp_reveal").size() == 1 and _events(k, "sp_reveal")[0].materials.size() == 4,
		"Siege reveals four real cards")
	var uses := _events(k, "use").filter(func(row: Dictionary) -> bool: return row.card == "sha")
	_check(uses.size() == 2 and uses[0].shown.id == 19 and uses[0].nature == "thunder" and uses[1].shown.id == 21
		and k._deck.slice(0, 3) == [18, 20, 22] and k._sha_used == 0 and k.view_for(0).players[2].hp == 2,
		"two ordered Sha hit across distance; unplayed cards preserve the top order and no play quota is used")


func _laughter_and_blessing() -> void:
	var k := _ready_match({0: _row("xiaolicangdao"), 1: _row("putiantongqing")}, [2,3,3,4])
	if k == null or not _act(k, "use", 0, 1):
		return
	var drawn: Dictionary = _events(k, "draw")[-1]
	var hit: Dictionary = _events(k, "damage")[-1]
	_check(drawn.actor == 1 and drawn.amount == 1 and drawn.seq < hit.seq and hit.actor == 0 and hit.amount == 1,
		"Hidden Dagger awards lost-HP draw before hitting")
	if not _act(k, "use", 1, 0) or not _act(k, "sp_heal") or not _act(k, "sp_draw") or not _act(k, "sp_heal"):
		return
	_check(k.view_for(0).players[0].hp == 3 and k.view_for(0).players[1].hp == 2
		and k.view_for(0).players[2].hp == 4 and _events(k, "draw")[-1].actor == 3,
		"Celebration resolves separate decisions in order and full health defaults to draw")


func _beauty() -> void:
	var k := _ready_match({0: _row("meirenji")})
	if k == null:
		return
	_check(not _decision(k).options.any(func(o: Dictionary) -> bool: return o.card == 0 and o.target == 3),
		"female heroine is not the card's target")
	if not _act(k, "use", 0, 1) or not _check(_decision(k).actor == 3
			and k.view_for(0).decision.is_empty(), "third-party selection stays private"):
		return
	if not _act(k, "select", 12):
		return
	var hit: Dictionary = _events(k, "damage")[-1]
	_check(hit.actor == 1 and hit.target == 0 and _events(k, "sp_give").size() == 2
		and not _events(k, "sp_give")[0].has("shown"), "Beauty transfers real hidden cards and the smaller hand sources final damage")


func _qizheng() -> void:
	for choose_right in [false, true]:
		var k := _ready_match({0: _row("qizhengxiangsheng"), 4: _row("sha"), 5: _row("shan")})
		if k == null or not _act(k, "use", 0, 1) or not _act(k, "sp_orthodox"):
			return
		var d := _decision(k)
		_check(d.kind == "sp_respond" and not d.has("sp_mark") and _events(k, "sp_mark").is_empty()
			and d.options.any(func(o: Dictionary) -> bool: return o.effective == "sha")
			and d.options.any(func(o: Dictionary) -> bool: return o.effective == "shan"),
			"Orthodox order is hidden until defender commits an independent answer")
		if not _act(k, "respond", 5 if choose_right else 4):
			return
		_check(_events(k, "sp_mark")[-1].require == "shan" and (_decision(k).kind == "play" if choose_right
			else _decision(k).kind == "sp_take"), "correct Dodge avoids confiscation; wrong Sha does not")
		if not choose_right and not _act(k, "hidden"):
			return
		var record := k.replay_record()
		_check(R.validate_replay(record).ok and not R.validate_replay(record, false).ok, "secret mark and response replay, fixture stays local")


func _cross_sea() -> void:
	var k := _ready_match({0: _row("mantianguohai")})
	if (k == null or not _act(k, "use", 0, -2, [1,2]) or not _act(k, "hidden") or not _act(k, "hidden")
			or not _act(k, "select", 2) or not _act(k, "select", 3)):
		return
	var v := k.view_for(0)
	_check(v.players[1].hand_count == 4 and v.players[2].hand_count == 4 and _events(k, "sp_give").size() == 2
		and _events(k, "sp_give")[0].target == 1 and _events(k, "sp_give")[1].target == 2,
		"Cross Sea actually takes from and returns a card to each target")


func _balance() -> void:
	var k := _ready_match({0: _row("tiaojiyanmei")})
	if (k == null or not _act(k, "use", 1, 0) or not _act(k, "use", 0, -2, [0,1])
			or not _act(k, "discard", 2) or not _act(k, "give_to", -1, 2)):
		return
	var v := k.view_for(0)
	_check(v.players[0].hand_count == 5 and v.players[1].hand_count == 5
		and k.view_for(2).hand.any(func(c: Dictionary) -> bool: return c.id == 2) and not k._discard.has(2),
		"Seasoning compares post-declaration counts, offers discarded card only when count converges")
	k = _ready_match({0: _row("tiaojiyanmei")})
	if k != null and _act(k, "recast", 0):
		_check(_events(k, "use").is_empty() and _events(k, "discard")[-1].reason == "recast"
			and k.view_for(0).hand.size() == 6, "zero-target recast does not use the trick")


func _natural() -> void:
	for seed in [1, 3, 7, 19, 83, 137, 311, 605]:
		var k := K.new()
		if not _check(k.start_card_lab(seed, "zhangfei", S.RULESET), "native seed opens"):
			return
		var commands := 0
		while not k.finished() and commands < 2400:
			var d := _decision(k)
			if d.is_empty():
				break
			var op := AI.pick(k.view_for(d.actor))
			if not _check(not op.is_empty() and k.submit(d.actor, d.request_id, d.revision, op.id).ok
					and k.audit_zones().is_empty(), "seed %d command %d preserves card zones" % [seed,commands]):
				break
			commands += 1
		if not _check(k.finished() and commands > 0, "shuffle reaches settlement"):
			return
		if seed in [1,83]:
			_check(R.validate_replay(JSON.parse_string(JSON.stringify(k.replay_record())), false).ok, "normal shuffled replay")


func _rows(replace: Dictionary) -> Array:
	var deck: Array = []
	for i in 48:
		deck.append(replace.get(i, _row("wuzhong")))
	return deck


func _ready_match(replace: Dictionary, hp := [4,4,4,3]) -> K:
	var k := K.new()
	var ok := k.start_card_lab(1, "zhangfei", S.RULESET, {"roles": ["zhu","zhong","fan","nei"],
		"heroes": ["zhangfei","guanyu","ganning","daqiao"], "hp": hp, "deck": _rows(replace)})
	return k if _check(ok, "fixture opens") else null


func _row(type: String) -> Array:
	return ["heart", 1, type]


func _events(k: K, kind: String) -> Array:
	return k.view_for(0).events.filter(func(row: Dictionary) -> bool: return row.kind == kind)


func _decision(k: K) -> Dictionary:
	return k.view_for(k.waiting_seat()).decision if k.waiting_seat() >= 0 else {}


func _act(k: K, action: String, card := -1, seat := -2, targets: Array = []) -> bool:
	var d := _decision(k)
	for op: Dictionary in d.get("options", []):
		if (op.action == action and op.skill.is_empty() and (card < 0 or op.card == card) and (seat < -1 or op.target == seat)
				and (targets.is_empty() or op.get("targets", []) == targets)):
			return _check(k.submit(d.actor, d.request_id, d.revision, op.id).ok and k.audit_zones().is_empty(),
				"submit " + op.id)
	return _check(false, "missing %s/%d/%d/%s in %s" % [action,card,seat,targets,d.get("kind","terminal")])


func _check(ok: bool, message: String) -> bool:
	_checks += 1
	if not ok:
		_failures.append(message)
	return ok
