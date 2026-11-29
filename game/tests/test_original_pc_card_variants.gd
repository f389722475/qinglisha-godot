extends SceneTree
## Rule tests request cards through MatchKernel.submit; no direct mutation of players or zones.

const Kernel := preload("res://rules/match_kernel.gd")
const Codec := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const Catalog := preload("res://content/identity_catalog.gd")
const V := Catalog.Variants
const LEAD := "zhangfei"
const HEROES := [LEAD, "ganning", "zhaoyun", "guanyu"]
const ROLES := ["zhu", "zhong", "fan", "nei"]
const FILL := ["club", 6, "lebu"]
var checks := 0
var failures: Array[String] = []
var seen: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAILED: ", message)


func _start(ruleset: String, hands: Dictionary, draws: Array, hp := [4, 4, 4, 4]) -> Kernel:
	var deck := []
	for seat in 4:
		var hand: Array = hands.get(seat, [])
		deck.append_array(hand)
		for _i in range(hand.size(), 4):
			deck.append(FILL)
	deck.append_array(draws)
	for _i in 95:
		deck.append(FILL)
	var fixture := {"heroes": HEROES, "hp": hp, "deck": deck}
	if ruleset != V.HULAO:
		fixture.roles = ROLES
	var sim := Kernel.new()
	_check(sim.start_card_lab(91147, LEAD, ruleset, fixture), "start %s" % ruleset)
	return sim


func _decision(sim: Kernel) -> Dictionary:
	var seat := sim.waiting_seat()
	return {} if seat < 0 else sim.view_for(seat).decision


func _choose(sim: Kernel, kind: String, action: String, effect := "", target := -2, targets := -1) -> bool:
	var d := _decision(sim)
	if d.get("kind") == kind:
		for op: Dictionary in d.options:
			if (op.action == action and (effect.is_empty() or op.effective == effect)
					and (target == -2 or int(op.target) == target)
					and (targets < 0 or op.get("targets", []).size() == targets)):
				return _submit(sim, d, op)
	_check(false, "missing %s/%s/%s [%d], found %s" % [kind, action, effect, target, d])
	return false


func _submit(sim: Kernel, d: Dictionary, op: Dictionary) -> bool:
	var result := sim.submit(int(d.actor), int(d.request_id), int(d.revision), op.id)
	var audit := sim.audit_zones()
	_check(audit.is_empty(), "conservation after %s: %s" % [op.id, audit])
	if result.ok:
		if op.action in ["use", "strike", "add", "invoke", "draw"] and not op.effective.is_empty():
			seen[op.effective] = true
		return true
	_check(false, "legitimate option rejected: %s" % result)
	return false


func _events(sim: Kernel, kind: String, card := "", actor := -2) -> Array:
	return sim.view_for(0).events.filter(func(row: Dictionary) -> bool:
		return (row.kind == kind and (card.is_empty() or row.get("card") == card)
			and (actor == -2 or row.get("actor") == actor)))


func _pass_turn(sim: Kernel, seat: int) -> bool:
	var d := _decision(sim)
	if int(d.get("actor", -1)) != seat:
		_check(false, "expected seat %d before ending its turn, found %s" % [seat, d])
		return false
	if not _choose(sim, "play", "end"):
		return false
	while _decision(sim).get("kind") == "discard" and sim.waiting_seat() == seat:
		d = _decision(sim)
		var neutral: Array = sim.view_for(seat).hand.filter(func(c: Dictionary) -> bool: return c.type == "lebu")
		if neutral.is_empty():
			if not _choose(sim, "discard", "discard"):
				return false
		else:
			var op: Dictionary = d.options.filter(func(x: Dictionary) -> bool: return x.card == neutral[0].id)[0]
			if not _submit(sim, d, op):
				return false
	return true


func _replay(sim: Kernel, name: String) -> void:
	var record := sim.replay_record()
	_check(Codec.validate_replay(JSON.parse_string(JSON.stringify(record))).ok, "%s reproduces through JSON codec" % name)
	var swapped := record.duplicate()
	swapped.mode = "identity" if record.mode != "identity" else V.HULAO_MODE
	_check(Codec.mode_id(swapped).is_empty(), "%s rejects cross-mode replay" % name)


func _fangtian() -> void:
	var sim := _start(V.TREASURES, {
		0: [["diamond", 12, "fangtian"], ["club", 7, "sha"], ["club", 1, "zhuge"], ["spade", 2, "bagua"]]},
		[["spade", 5, "jueying"], ["heart", 5, "chitu"]])
	for k in ["bagua", "jueying", "chitu", "zhuge", "fangtian"]:
		if not _choose(sim, "play", "use", k, 0):
			return
	var initial: Dictionary = sim.view_for(0).decision
	var sha: Dictionary = initial.options.filter(func(x: Dictionary) -> bool: return x.effective == "sha")[0]
	_check(not sim.submit(0, int(initial.request_id), int(initial.revision), sha.id + ":2:3").ok, "reject forged pre-use supplementary targets")
	_check(sim.view_for(0).hand.size() == 1, "one real Sha is the last hand material")
	if not _choose(sim, "play", "use", "sha", 1):
		return
	_check(sim.view_for(0).hand.is_empty() and _events(sim, "use", "sha").size() == 1, "Sha is used and consumed before the extra-target prompt")
	_check(_decision(sim).get("kind") == "cv_fangtian", "post-use option opens")
	_check(sim.view_for(2).decision.is_empty(), "other seats cannot answer the extra targets")
	if not _choose(sim, "cv_fangtian", "add", "sha", 2, 2):
		return
	_check(_events(sim, "targets_added", "sha").size() == 1, "two distinct added targets")
	_check(_events(sim, "damage", "sha").size() == 3 and _events(sim, "use", "sha").size() == 1, "one Sha resolves via the three real target windows")
	_replay(sim, "post-use halberd")

	var res := _start(V.TREASURES, {0: [["diamond", 12, "fangtian"], ["club", 7, "sha"]]}, [])
	if _choose(res, "play", "use", "fangtian") and _choose(res, "play", "use", "sha", 1):
		_check(_decision(res).kind != "cv_fangtian" and _events(res, "damage", "sha").size() == 1, "extra targets require final hand card")


func _treasures() -> void:
	var sim := _start(V.TREASURES, {
		0: [["spade", 13, "pc_chuanguoyuxi"], ["heart", 9, "pc_qingnangshu"], ["club", 1, "zhuge"]],
		1: [["diamond", 3, "shunshou"]]}, [])
	if not _choose(sim, "play", "use", "pc_chuanguoyuxi") or not _pass_turn(sim, 0):
		return
	var p0: Dictionary = sim.view_for(0).players[0]
	_check(p0.hp == 4 and p0.seal_hand_bonus == 2 and p0.hand_limit == 6, "lord seal draws and keeps HP, permanent +2")
	for seat in [1, 2, 3]:
		if not _pass_turn(sim, seat):
			return
	if not _choose(sim, "play", "use", "pc_qingnangshu"):
		return
	_check(sim.view_for(0).players[0].seal_hand_bonus == 2 and sim.view_for(0).players[0].book_durability == 3,
		"seal survives equipment replacement, book begins at native durability")
	for seat in [0, 1, 2, 3]:
		if not _pass_turn(sim, seat):
			return
	p0 = sim.view_for(0).players[0]
	_check(p0.hp == 5 and p0.max_hp == 5 and p0.book_durability == 2 and p0.hand_limit == 7,
		"book resolves once in the actual preparation window")
	if not _pass_turn(sim, 0) or not _choose(sim, "play", "use", "shunshou", 0):
		return
	if not _choose(sim, "dismantle", "remove_treasure") or not _choose(sim, "play", "use", "pc_qingnangshu"):
		return
	_check(sim.view_for(1).players[1].book_durability == 2, "durability transfers with same physical book")
	for seat in [1, 2, 3, 0, 1, 2, 3, 0]:
		if not _pass_turn(sim, seat):
			return
	var p1: Dictionary = sim.view_for(1).players[1]
	_check(p1.max_hp == 6 and p1.hp == 6 and p1.treasure.is_empty() and sim.view_for(1).removed_count == 1,
		"last durability destroys book outside all shuffle/discard zones")
	_check(_events(sim, "card_destroyed", "pc_qingnangshu", 1).size() == 1, "destruction announced once")
	_check(sim.audit_zones().is_empty(), "destroyed card remains accounted for")
	_replay(sim, "seal persistence and book transfer")

	var dying := _start(V.TREASURES, {0: [["heart", 5, "tao"]], 1: [["spade", 13, "pc_chuanguoyuxi"]]},
		[], [4, 1, 4, 4])
	if not _pass_turn(dying, 0) or not _choose(dying, "play", "use", "pc_chuanguoyuxi") or not _choose(dying, "play", "end"):
		return
	_check(_decision(dying).get("kind") == "rescue" and dying.view_for(0).players[1].hp == 0,
		"nonlord loses HP after the draw and gets the normal rescue request")
	_check(_events(dying, "hp_loss", "pc_chuanguoyuxi", 1).size() == 1 and _events(dying, "damage").is_empty(),
		"seal penalty is HP loss, not damage")
	if _choose(dying, "rescue", "respond", "tao"):
		_check(dying.view_for(0).players[1].hp == 1 and dying.view_for(0).players[1].hand_limit == 3,
			"no duplicate seal trigger on return from rescue")
		_replay(dying, "seal rescue")


func _miaohui() -> void:
	var sim := _start(V.MIAOHUI, {
		0: [["heart", 1, "pc_jinshangtianhua"], ["club", 13, "pc_jinshangtianhua"],
			["diamond", 3, "shunshou"], ["spade", 2, "pc_luojingxiashi"]],
		1: [["club", 2, "shan"], ["club", 13, "zhuge"]]},
		[["spade", 10, "pc_luojingxiashi"], ["club", 7, "sha"], ["spade", 1, "juedou"]])
	if not _choose(sim, "play", "use", "pc_jinshangtianhua", 0) or not _choose(sim, "play", "use", "pc_jinshangtianhua", 0):
		return
	_check(sim.view_for(0).players[0].miaohui.bonus_draw == 2, "bonus draw is stackable")
	var before: int = sim.view_for(0).hand.size()
	if not _choose(sim, "play", "use", "shunshou", 3) or not _choose(sim, "dismantle", "hidden"):
		return
	_check(sim.view_for(0).players[0].miaohui.bonus_draw == 0 and sim.view_for(0).hand.size() == before + 2,
		"gain from another hand consumes two stacks once and draws two additional cards")
	for _i in 2:
		if not _choose(sim, "play", "use", "pc_luojingxiashi", 1):
			return
	if not _choose(sim, "play", "use", "sha", 1) or not _choose(sim, "dodge", "respond", "shan"):
		return
	_check(sim.view_for(0).players[1].miaohui.hp_loss == 2 and _events(sim, "hp_loss").is_empty(),
		"dodged attack does not consume later-damage marks")
	# The first bonus draw takes Duel from the authored top. No Sha in seat 1.
	if not _choose(sim, "play", "use", "juedou", 1):
		return
	var hits := _events(sim, "damage", "juedou")
	var losses := _events(sim, "hp_loss", "pc_luojingxiashi")
	_check(hits.size() == 1 and losses.size() == 1 and losses[0].amount == 2
		and int(hits[0].seq) < int(losses[0].seq), "actual damage triggers one separate HP loss with two stacks")
	_check(sim.view_for(0).players[1].miaohui.hp_loss == 0 and sim.view_for(0).players[1].hp == 1,
		"after-damage frame resumes with mark cleared")
	_replay(sim, "both festival tricks")


func _clash() -> void:
	var sim := _start(V.HULAO, {
		0: [["diamond", 1, "pc_zhenqianjiaofeng"], ["spade", 7, "sha"]],
		1: [["club", 6, "sha"]], 2: [["club", 7, "sha", "thunder"]],
		3: [["club", 8, "sha"]]}, [])
	_check(sim.view_for(0).mode_id == V.HULAO_MODE and sim.view_for(0).players[3].role == "hulao_boss",
		"independent teams, public membership")
	var only: Array = _decision(sim).options.filter(func(x: Dictionary) -> bool: return x.effective == "pc_zhenqianjiaofeng")
	_check(only.size() == 1 and only[0].target == 3, "Clash targets only an opposing seat")
	if not _choose(sim, "play", "use", "pc_zhenqianjiaofeng", 3):
		return
	for req in [[3, 1], [1, 3], [2, 2], [0, 1]]:
		var d := _decision(sim)
		_check(d.get("kind") == "cv_clash" and d.get("remaining_sha") == req[1] and d.get("actor") == req[0],
			"remaining count at %s" % [req])
		if not _choose(sim, "cv_clash", "respond", "sha"):
			return
	var hits := _events(sim, "damage", "pc_zhenqianjiaofeng")
	_check(hits.map(func(h: Dictionary) -> int: return int(h.actor)) == [1, 2, 0]
		and hits.all(func(h: Dictionary) -> bool: return h.target == 3 and h.amount == 1)
		and sim.view_for(0).players[3].hp == 1, "contributors deal separate points to the failed principal")
	_replay(sim, "clash three contributors")

	var stopped := _start(V.HULAO, {0: [["diamond", 1, "pc_zhenqianjiaofeng"]], 3: [["club", 7, "sha"]]}, [])
	if _choose(stopped, "play", "use", "pc_zhenqianjiaofeng") and _choose(stopped, "cv_clash", "pass"):
		_check(_events(stopped, "damage", "pc_zhenqianjiaofeng").is_empty(), "no contribution means no sources to deal damage")


func _hulao_gear() -> void:
	var sim := _start(V.HULAO, {
		0: [["spade", 7, "sha"]], 1: [["spade", 5, "jueying"]], 3: V.HULAO_KIT},
		[FILL, FILL, FILL, FILL, FILL, FILL, ["spade", 8, "sha"], ["diamond", 3, "shunshou"],
		FILL, FILL, ["heart", 3, "lebu"]])
	for seat in [0, 1, 2]:
		if seat == 1 and not _choose(sim, "play", "use", "jueying"):
			return
		if not _pass_turn(sim, seat):
			return
	for row in V.HULAO_KIT:
		if not _choose(sim, "play", "use", row[2]):
			return
	var options: Array = _decision(sim).options.filter(func(x: Dictionary) -> bool: return x.effective == "shunshou")
	_check(options.any(func(x: Dictionary) -> bool: return x.target == 1), "horse reduces outbound distance by two even against a defensive mount")
	if not _choose(sim, "play", "use", "sha", 1) or not _choose(sim, "cv_halberd_hit", "remove_defensive_mount"):
		return
	_check(sim.view_for(0).players[1].hp == 3 and sim.view_for(0).players[1].defensive_mount.is_empty(), "halberd damage grants a real zone action")
	if not _pass_turn(sim, 3) or not _choose(sim, "play", "use", "sha", 3) or not _choose(sim, "cv_armor", "invoke"):
		return
	var results := _events(sim, "judge_result", "pc_linglongshimandai", 3)
	_check(results.size() == 1 and results[0].success and sim.view_for(0).players[3].hp == 4,
		"red-heart armor judgment makes sole-target Sha ineffective")
	for seat in [0, 1, 2]:
		if not _pass_turn(sim, seat):
			return
	_check(sim.view_for(0).phase == "prepare", "crown opens in preparation")
	if _choose(sim, "cv_crown", "strike", "pc_shufazijinguan", 0):
		_check(_events(sim, "damage", "pc_shufazijinguan", 3).size() == 1 and _decision(sim).get("kind") == "play",
			"crown prepares exactly once and resumes normal phases")
	_replay(sim, "Hulao equipment")


func _random() -> int:
	var completed := 0
	for rule: String in V.RULESETS:
		for i in 8:
			var sim := Kernel.new()
			var seed_value := 62573 + i * 279
			_check(sim.start_card_lab(seed_value, LEAD, rule), "shuffled %s / %d" % [rule, seed_value])
			var steps := 0
			while not sim.finished() and steps < 2400 and sim.waiting_seat() >= 0:
				var v := sim.view_for(sim.waiting_seat())
				var d: Dictionary = v.decision
				var op := AI.pick(v)
				if op.is_empty() or not _submit(sim, d, op):
					break
				steps += 1
			_check(sim.finished() and sim.view_for(0).winner != "draw", "shuffled game reaches regular settlement for %s / %d" % [rule, seed_value])
			if sim.finished():
				completed += 1
			_replay(sim, "shuffled game")
	return completed


func _run() -> void:
	_fangtian()
	_treasures()
	_miaohui()
	_clash()
	_hulao_gear()
	var finished := _random()
	_check(finished == 24, "all random games finished")
	for card: String in V.CARDS:
		_check(seen.has(card), "all native lab additions actually used: %s" % card)
	if failures.is_empty():
		print("PC_CARD_VARIANTS PASS: 10 variants/effects, 24 shuffled matches, %d assertions" % checks)
		quit(0)
	else:
		printerr("PC_CARD_VARIANTS FAILED: ", failures.size(), "/", checks)
		quit(1)
