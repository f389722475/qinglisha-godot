extends SceneTree

const K := preload("res://rules/match_kernel.gd")
const R := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const B := preload("res://content/pc_buchen.gd")
const HERO := "lvbu"
const FILL := ["club", 6, "lebu"]
var checks := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAILED: ", message)


func _decision(sim: K) -> Dictionary:
	return sim.view_for(sim.waiting_seat()).decision if sim.waiting_seat() >= 0 else {}


func _commit(sim: K, d: Dictionary, op: Dictionary) -> bool:
	var ok := bool(sim.submit(int(d.actor), int(d.request_id), int(d.revision), op.id).ok)
	_check(ok and sim.audit_zones().is_empty(), "accepted decision and no duplicate card: " + String(op.id))
	return ok


func _send(sim: K, action: String, effect := "", target := -2, card := -2) -> bool:
	var d := _decision(sim)
	for op: Dictionary in d.get("options", []):
		if (op.action == action and (effect.is_empty() or op.effective == effect)
				and (target == -2 or target == op.target) and (card == -2 or card == op.card)):
			return _commit(sim, d, op)
	_check(false, "missing %s/%s target=%d card=%d; choice %s" % [action, effect, target, card, d])
	return false


func _cut_counter(sim: K, against: int = -1) -> bool:
	while _decision(sim).get("kind") == "counter":
		var d := _decision(sim)
		var op: Dictionary = d.options.back()
		if int(d.target) == against:
			for test: Dictionary in d.options:
				if test.effective == "wuxie":
					op = test
					break
		if not _commit(sim, d, op):
			return false
	return true


func _directed(reveal: bool) -> void:
	var sim := K.new()
	var deck := [["club", 12, B.WENHE], ["spade", 3, "guohe"], ["spade", 4, "guohe"], ["heart", 12, "guohe"],
		FILL, FILL, FILL, FILL,
		["spade", 2, "bagua"], ["spade", 6, "qinggang"], ["heart", 3, "tao"], FILL,
		["spade", 11, "wuxie"], FILL, FILL, FILL]
	for i in 55:
		deck.append(FILL)
	_check(sim.start_buchen(17327, HERO, {"heroes": [HERO, "caocao", "guanyu", "ganning"], "deck": deck, "first": 0}),
		"authored group-12 fixture")
	if not _send(sim, "gz_main" if reveal else "pass"):
		return
	for i in 3:
		if not _send(sim, "use", "guohe", 1) or not _cut_counter(sim) or not _send(sim, "hidden", "", 1):
			return
	var card_id: int = sim.view_for(1).hand[0].id
	_check(not sim.view_for(0).events.any(func(e: Dictionary) -> bool: return e.kind == "wh_reveal"),
		"no pre-use revelation")
	if not _send(sim, "use", B.WENHE) or not _cut_counter(sim) or not _send(sim, "wh_let_discard", B.WENHE, 0):
		return
	_check(_decision(sim).kind == "wh_self_discard", "caster is also a valid target")
	if not _send(sim, "discard", B.WENHE, 0) or not _cut_counter(sim):
		return
	var reveal_events: Array = sim.view_for(3).events.filter(func(e: Dictionary) -> bool: return e.kind == "wh_reveal")
	_check(reveal_events.size() == 2 and reveal_events[1].actor == 1 and reveal_events[1].materials[0].id == card_id
		and not sim.view_for(3).has("private_hand"), "full revealed hand is public; next hand is not revealed early")
	_check(bool(_decision(sim).wh_qun) == reveal, "Qun uses public caster alignment, not target or hidden origin")
	if not _send(sim, "wh_choose_one", B.WENHE, 1) or not _send(sim, "discard", B.WENHE, 1, card_id):
		return
	_check(sim.view_for(0).players[1].hand_count == (3 if reveal else 0), "only revealed Qun caster refills a non-Qun target to HP")
	if not _cut_counter(sim) or not _send(sim, "wh_let_discard", B.WENHE, 2):
		return
	var equips: Array = sim.view_for(2).hand.filter(func(card: Dictionary) -> bool: return card.type in ["qinggang", "bagua"])
	if not _send(sim, "discard", B.WENHE, 2, int(equips[0].id)):
		return
	var d := _decision(sim)
	_check(sim.view_for(2).hand.size() == 4 and d.options.size() == 2 and d.options.all(func(op: Dictionary) -> bool:
		return not [equips[0].id, equips[1].id].has(op.card)), "both equipment slots are one category, first choice not yet paid")
	if not _send(sim, "discard", B.WENHE, 2) or not _cut_counter(sim, 3):
		return
	reveal_events = sim.view_for(1).events.filter(func(e: Dictionary) -> bool: return e.kind == "wh_reveal")
	_check(reveal_events.size() == 3 and reveal_events[2].actor == 2
		and sim.view_for(2).hand.size() == 2 and sim.view_for(3).hand.size() == 3,
		"same category not paid; direct Wuxie prevents even the fourth seat's reveal")
	var replay: Dictionary = JSON.parse_string(JSON.stringify(sim.replay_record()))
	_check(replay.deck_sha256 == B.DECK_SHA and R.validate_replay(replay).ok, "replays with its own exact recipe")
	replay.deck_sha256 = "0".repeat(64)
	_check(not R.validate_replay(replay).ok, "reject a recipe fingerprint substitution")


func _run() -> void:
	var send_count := 0
	for spec: Array in B.DECK:
		if spec.size() == 5 and spec[4]:
			send_count += 1
	_check(B.DECK.size() == 160 and JSON.stringify(B.DECK).sha256_text() == B.DECK_SHA
		and send_count == 9, "physical recipe with nine printed marks")
	var old := K.new()
	_check(not old.start_guozhan_factions(17327, "caocao", {"deck": B.DECK}), "old variant rejects the new card")
	_directed(true)
	_directed(false)
	var used := 0
	for seed_value in [370, 383, 741, 1703]:
		var sim := K.new()
		_check(sim.start_buchen(seed_value, HERO), "native printed group start")
		for i in 1100:
			var d := _decision(sim)
			if d.is_empty():
				break
			var op := AI.pick(sim.view_for(int(d.actor)))
			if op.is_empty() or not _commit(sim, d, op):
				break
		var view := sim.view_for(0)
		_check(sim.finished() and view.winner != "draw", "ordinary play under group 12 reaches a non-draw result")
		if view.events.any(func(e: Dictionary) -> bool: return e.kind == "use" and e.get("card") == B.WENHE):
			used += 1
		_check(R.validate_replay(JSON.parse_string(JSON.stringify(sim.replay_record()))).ok, "replay shuffled group")
	_check(used > 0, "natural shuffled match actually uses Wenhe")
	if failed == 0:
		print("PC_BUCHEN PASS: 160 native cards, Wenhe, 4 shuffled matches, %d assertions" % checks)
		quit()
	else:
		printerr("PC_BUCHEN FAIL: ", failed, "/", checks)
		quit(1)
