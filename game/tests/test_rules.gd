extends SceneTree
## No scenes, UI, assets or upstream browser runtime in these rules tests.

const KERNEL_PATH := "res://rules/match_kernel.gd"
const AI_PATH := "res://rules/identity_ai.gd"
const C := preload("res://content/identity_catalog.gd")
const ROLES := ["zhu", "fan", "zhong", "nei"]
const HEROES := ["guanyu", "zhangfei", "zhaoyun", "ganning"]

var kernel_script: Script
var ai_script: Script
var replay_script: Script
var errors := 0
var cases := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not ResourceLoader.exists(KERNEL_PATH):
		push_error("RED: no rules kernel yet")
		quit(1)
		return
	kernel_script = load(KERNEL_PATH)
	ai_script = load(AI_PATH)
	replay_script = load("res://rules/replay_codec.gd")
	if kernel_script == null or ai_script == null or not kernel_script.can_instantiate() or not ai_script.can_instantiate() or replay_script == null or not replay_script.can_instantiate():
		push_error("Rules scripts cannot be instantiated")
		quit(1)
		return
	for test in [
		_test_setup_privacy_and_rejection, _test_sha_dodge_and_limit, _test_dying_rescue,
		_test_death_and_identity, _test_bagua_and_qinggang, _test_duel_and_counterspell,
		_test_dismantle_private_zone, _test_skill_jianxiong, _test_virtual_and_repeat_sha,
		_test_jizhi_and_qixi, _test_replays_and_ai, _test_opening_redraw, _test_opening_redraw_limits_and_replay,
	]:
		var before := errors
		test.call()
		if errors == before:
			cases += 1
			print("PASS ", test.get_method())
	print("RULES_RESULT cases=", cases, " errors=", errors)
	quit(0 if errors == 0 else 1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		errors += 1
		push_error(message)


func _spec(card: String, suit: String = "spade", rank: int = 7) -> Array:
	return [suit, rank, card]


func _fixture(a: Array, b: Array, c: Array = [], d: Array = [], extra: Dictionary = {}, opening := "disabled") -> Object:
	var fixed: Array = []
	for raw_hand in [a, b, c, d]:
		var hand: Array = raw_hand.duplicate(true)
		while hand.size() < 4:
			hand.append(_spec("sha"))
		fixed.append_array(hand)
	var tail: Array = extra.get("tail", [_spec("sha"), _spec("sha"), _spec("tao", "heart")])
	fixed.append_array(tail)
	for i in range(24):
		fixed.append(_spec("sha"))
	var data: Dictionary = {"roles": ROLES.duplicate(), "heroes": HEROES.duplicate(), "deck": fixed}
	data.merge(extra, true)
	var game: Object = kernel_script.new()
	expect(game.start_match(99, String(data.heroes[0]), data, opening), "fixture starts")
	return game


func _active(g: Object) -> Dictionary:
	for seat in range(4):
		var d: Dictionary = g.view_for(seat).decision
		if not d.is_empty():
			return d
	return {}


func _action(
	g: Object, action: String, card_type: String = "", target: int = -2, skill: String = ""
) -> Dictionary:
	var d := _active(g)
	if d.is_empty():
		return {}
	for option: Dictionary in d.options:
		if option.action != action:
			continue
		if not card_type.is_empty() and option.effective != card_type:
			continue
		if target != -2 and option.target != target:
			continue
		if not skill.is_empty() and option.skill != skill:
			continue
		return option
	return {}


func _choose(
	g: Object, action: String, card_type: String = "", target: int = -2, skill: String = ""
) -> bool:
	var d := _active(g)
	var opt := _action(g, action, card_type, target, skill)
	if opt.is_empty():
		expect(false, "option missing: %s %s %s %s at %s" % [action, card_type, target, skill, d.get("kind", "-")])
		return false
	var result: Dictionary = g.submit(d.actor, d.request_id, d.revision, opt.id)
	expect(result.ok, "command should be accepted: " + opt.id)
	return result.ok


func _test_setup_privacy_and_rejection() -> void:
	var g := _fixture([_spec("sha")], [_spec("shan", "diamond")])
	var local: Dictionary = g.view_for(0)
	expect(local.active == 0 and local.turn == 1 and local.hand.size() == 6, "lord draws after initial deal")
	expect(local.players[0].role == "zhu" and local.players[1].role == "", "hide enemy identity")
	expect(local.players[1].hand_count == 4 and not local.players[1].has("hand"), "do not expose other hand")
	expect(g.view_for(1).decision.is_empty() and g.view_for(1).players[1].role == "fan", "private decision and role")
	expect(_action(g, "use", "sha", 2).is_empty(), "opposite seat outside base range")
	var d := _active(g)
	var hash_before: String = g.fingerprint()
	var legitimate := _action(g, "use", "sha", 1)
	expect(not g.submit(1, d.request_id, d.revision, legitimate.id).ok, "wrong actor rejected")
	expect(not g.submit(0, d.request_id, d.revision - 1, legitimate.id).ok, "stale revision rejected")
	expect(not g.submit(0, d.request_id, d.revision, "invented").ok, "unknown option rejected")
	expect(hash_before == g.fingerprint(), "invalid commands leave all rule state unchanged")
	expect(g.audit_zones().is_empty(), "initial zone conservation")


func _hand_ids(g: Object, seat: int) -> Array:
	return g.view_for(seat).hand.map(func(card: Dictionary) -> int: return card.id)


func _test_opening_redraw() -> void:
	var g := _fixture([_spec("sha"), _spec("shan", "heart")], [], [], [], {}, "twice")
	var initial: Dictionary = g.view_for(0)
	var d := _active(g)
	var redo := _action(g, "redraw")
	var opponent := _hand_ids(g, 1)
	expect(initial.phase == "opening_hand" and d.get("redraw_left") == 2 and _hand_ids(g, 0) == [0, 1, 2, 3], "decision precedes the first draw phase")
	expect(g.view_for(1).decision.is_empty() and not g.view_for(1).players[0].has("hand"), "opening choice and cards are private")
	expect(ai_script.pick(initial).get("action") == "pass", "autoplay preserves the original hand")
	if redo.is_empty():
		return
	var unchanged: String = g.fingerprint()
	expect(not g.submit(1, d.request_id, d.revision, redo.id).ok and not g.submit(0, d.request_id, d.revision, "invented").ok
		and g.fingerprint() == unchanged, "invalid redraw cannot consume cards or randomness")
	if not _choose(g, "redraw"):
		return
	var next: Dictionary = g.view_for(0)
	expect(_hand_ids(g, 0) == [16, 17, 18, 19] and _hand_ids(g, 1) == opponent and next.discard_count == 4
		and next.deck_count == initial.deck_count - 4 and next.decision.redraw_left == 1, "only the owner's whole hand is replaced")
	var cue: Dictionary = next.events[-2]
	expect(cue.kind == "opening_redraw" and cue.amount == 4 and not cue.has("shown") and not cue.has("cards"), "redraw event has no hidden card identities")
	unchanged = g.fingerprint()
	expect(not g.submit(0, d.request_id, d.revision, redo.id).ok and g.fingerprint() == unchanged, "double or stale click does not redraw")
	if not _choose(g, "pass"):
		return
	expect(g.view_for(0).phase == "play" and _hand_ids(g, 0) == [16, 17, 18, 19, 20, 21]
		and g.audit_zones().is_empty(), "keep enters the normal first turn with conserved cards")
	var record: Dictionary = g.replay_record()
	expect(replay_script.validate_replay(record).ok and not replay_script.validate_replay(record, false).ok, "fixture allowed only in test replay")


func _test_opening_redraw_limits_and_replay() -> void:
	var once := _fixture([], [], [], [], {}, "once")
	if not _choose(once, "redraw"):
		return
	expect(once.view_for(0).phase == "play", "once automatically advances after its only redraw")
	var tiny: Array = []
	for _i in range(18):
		tiny.append(_spec("sha"))
	var short := _fixture([], [], [], [], {"deck": tiny}, "twice")
	expect(short.view_for(0).phase == "play" and short.view_for(0).discard_count == 0 and short.audit_zones().is_empty(), "no partial replacement if the deck cannot supply a full hand")
	var game: Object = kernel_script.new()
	expect(not game.start_match(1, "guanyu", {}, "invalid"), "reject unknown policy")
	if not game.start_match(1, "guanyu", {}, "unlimited"):
		expect(false, "continuous mode starts after rejecting an invalid policy")
		return
	for _i in range(C.OPENING_REDRAW_LIMITS.unlimited):
		var before := _hand_ids(game, 0)
		if not _choose(game, "redraw"):
			return
		var after := _hand_ids(game, 0).slice(0, 4)
		expect(not after.any(func(id: int) -> bool: return id in before) and game.audit_zones().is_empty(),
			"reshuffle never returns a physical card being replaced")
	var record: Dictionary = game.replay_record()
	expect(game.view_for(0).phase != "opening_hand" and record.commands.size() == C.OPENING_REDRAW_LIMITS.unlimited,
		"continuous mode stops at the documented safety limit")
	expect(record.schema == 2 and record.ruleset == C.OPENING_RULESET and replay_script.validate_replay(record, false).ok,
		"non-fixture opening replay validates with its own ruleset")
	record.setup.opening_redraw = "once"
	expect(not replay_script.validate_replay(record, false).ok, "tampered opening policy cannot verify")


func _test_sha_dodge_and_limit() -> void:
	var g := _fixture([_spec("sha")], [_spec("shan", "diamond")])
	var attack := int(_action(g, "use", "sha", 1).get("card", -1))
	expect(g.view_for(2).public_ordering_ids.is_empty() and g.view_for(2).public_card_routes.is_empty(),
		"no draw or held card is in the public ordering or route projection")
	if not _choose(g, "use", "sha", 1):
		return
	expect(_active(g).get("kind") == "dodge", "sha opens a private dodge request")
	var attack_seq := -1
	for seat in range(4):
		var pending: Dictionary = g.view_for(seat)
		attack_seq = int(pending.events.back().seq)
		expect(pending.public_ordering_ids == [attack] and pending.events.back().shown.id == attack,
			"the visible attack is the only live material for every viewer, independent of their hand")
		expect(pending.public_card_routes == {attack_seq: {"to": &"stack", "seat": -1}},
			"all viewers see the same pending public face, with no hidden hand route")
	if not _choose(g, "respond", "shan"):
		return
	var v: Dictionary = g.view_for(0)
	expect(v.public_card_routes.size() == 2 and v.public_card_routes[attack_seq].to == &"discard"
		and v.public_card_routes.values().all(func(route: Dictionary) -> bool: return route.to == &"discard" and route.seat == -1),
		"actual stack exit and immediate dodge both report public discard without pile order")
	expect(v.players[1].hp == 4 and v.discard_count == 2, "dodge cancels damage; both physical cards reach discard")
	expect(v.public_ordering_ids.is_empty(), "the completed response leaves no live material or hidden discard ordering")
	expect(_action(g, "use", "sha", 1).is_empty(), "one normal sha per play phase")
	expect(g.audit_zones().is_empty(), "dodge leaves no stranded material")


func _test_dying_rescue() -> void:
	var g := _fixture([_spec("sha"), _spec("tao", "heart")], [], [], [], {"hp": [4, 1, 4, 4]})
	if not _choose(g, "use", "sha", 1):
		return
	expect(_active(g).get("kind") == "rescue" and _active(g).get("actor") == 0, "ask for peach after lethal damage")
	if not _choose(g, "respond", "tao"):
		return
	var v: Dictionary = g.view_for(0)
	expect(v.players[1].hp == 1 and v.players[1].alive, "peach recovers dying player to 1")
	expect(v.players[1].role == "", "rescued identity stays hidden")
	expect(g.audit_zones().is_empty(), "rescue zone conservation")


func _test_death_and_identity() -> void:
	var g := _fixture([_spec("sha")], [], [], [], {"hp": [4, 1, 4, 4]})
	if not _choose(g, "use", "sha", 1):
		return
	var v: Dictionary = g.view_for(0)
	expect(not v.players[1].alive and v.players[1].role == "fan", "death reveals identity")
	expect(v.hand.size() == 8 and v.discard_count == 5, "rebel killer draws three and dead hand is discarded")
	expect(v.winner == "" and g.audit_zones().is_empty(), "other roles still contest the match")


func _test_bagua_and_qinggang() -> void:
	var tail: Array = [
		_spec("sha"), _spec("sha"), # lord's draw
		_spec("sha"), _spec("sha"), # next turn's draw
		_spec("tao", "heart"), # armor judgment
	]
	var g := _fixture([_spec("bagua")], [_spec("sha")], [], [], {"tail": tail})
	if not _choose(g, "use", "bagua", 0) or not _choose(g, "end"):
		return
	while _active(g).get("kind") == "discard":
		if not _choose(g, "discard"):
			return
	if not _choose(g, "use", "sha", 0):
		return
	if not _choose(g, "armor"):
		return
	expect(g.view_for(0).players[0].hp == 4, "red judgment from bagua produces virtual shan")
	var armor_view: Dictionary = g.view_for(0)
	var virtual: Array = armor_view.events.filter(func(e: Dictionary) -> bool:
		return e.kind == "respond" and e.get("card") == "shan" and e.get("virtual", false))
	expect(virtual.size() == 1 and not virtual[0].has("shown") and armor_view.public_ordering_ids.is_empty(),
		"armor exposes its real judgment card, never fabricates a physical Shan")
	expect(g.audit_zones().is_empty(), "judgment card is conserved")

	var bypass := _fixture([_spec("bagua")], [_spec("qinggang"), _spec("sha")])
	if not _choose(bypass, "use", "bagua", 0) or not _choose(bypass, "end"):
		return
	while _active(bypass).get("kind") == "discard":
		if not _choose(bypass, "discard"):
			return
	if not _choose(bypass, "use", "qinggang", 1) or not _choose(bypass, "use", "sha", 0):
		return
	expect(bypass.view_for(0).players[0].hp == 3 and _action(bypass, "armor").is_empty(), "qinggang ignores armor")


func _test_duel_and_counterspell() -> void:
	var g := _fixture([_spec("juedou"), _spec("wuxie")], [_spec("wuxie")], [], [])
	if not _choose(g, "use", "juedou", 1) or not _choose(g, "pass"):
		return
	if not _choose(g, "respond", "wuxie") or not _choose(g, "respond", "wuxie"):
		return
	expect(_active(g).get("kind") == "duel", "second wuxie restores duel")
	if not _choose(g, "respond", "sha"):
		return
	if not _choose(g, "pass"):
		return
	expect(g.view_for(0).players[0].hp == 3, "duel damage follows alternating response")
	expect(g.audit_zones().is_empty(), "nested responses conserve cards")


func _test_dismantle_private_zone() -> void:
	var g := _fixture([_spec("guohe")], [_spec("tao", "heart")])
	if not _choose(g, "use", "guohe", 1):
		return
	var op := _action(g, "hidden")
	expect(not op.is_empty() and op.get("card") == -1, "only opaque hidden-hand option is exposed")
	if not _choose(g, "hidden"):
		return
	expect(g.view_for(0).players[1].hand_count == 3, "discard one hidden hand card")
	expect(g.audit_zones().is_empty(), "hidden selection conserves cards")


func _test_skill_jianxiong() -> void:
	var g := _fixture([_spec("sha")], [], [], [], {"heroes": ["guanyu", "caocao", "zhaoyun", "ganning"]})
	if not _choose(g, "use", "sha", 1):
		return
	expect(_active(g).get("kind") == "jianxiong", "jianxiong can take the original card in ordering")
	if not _choose(g, "invoke"):
		return
	expect(g.view_for(1).hand.size() == 5 and g.view_for(0).discard_count == 0, "card is acquired instead of discarded")
	var other: Dictionary = g.view_for(2)
	expect(other.public_card_routes.values() == [{"to": &"take", "seat": 1}]
		and other.public_ordering_ids.is_empty(), "public Jianxiong route follows actual acquisition")
	expect(g.audit_zones().is_empty(), "acquired damage material appears only once")


func _test_virtual_and_repeat_sha() -> void:
	var g := _fixture([_spec("tao", "heart"), _spec("zhuge")], [])
	if not _choose(g, "use", "zhuge", 0):
		return
	expect(g.view_for(2).public_card_routes.values() == [{"to": &"equip", "seat": 0}],
		"same-revision equipment routes to the public wearer, not to discard")
	if not _choose(g, "use", "sha", 1, "wusheng"):
		return
	expect(g.view_for(0).players[1].hp == 3, "wusheng red material makes a sha")
	expect(not _action(g, "use", "sha", 1).is_empty(), "crossbow allows another sha")

	var dragon := _fixture([_spec("sha")], [], [], [], {"heroes": ["guanyu", "zhaoyun", "zhangfei", "ganning"]})
	if not _choose(dragon, "use", "sha", 1) or not _choose(dragon, "respond", "shan", -2, "longdan"):
		return
	expect(dragon.view_for(0).players[1].hp == 4, "longdan changes sha to dodge")


func _test_jizhi_and_qixi() -> void:
	var g := _fixture([_spec("wuzhong", "heart")], [], [], [], {"heroes": ["huangyueying", "zhangfei", "zhaoyun", "ganning"]})
	if not _choose(g, "use", "wuzhong", 0):
		return
	expect(_active(g).get("kind") == "jizhi", "jizhi opens an optional prompt")
	if not _choose(g, "invoke"):
		return
	expect(g.view_for(0).hand.size() == 8, "jizhi draws one before wuzhong draws two")
	var qixi := _fixture([_spec("sha")], [], [], [], {"heroes": ["ganning", "zhangfei", "zhaoyun", "guanyu"]})
	if not _choose(qixi, "use", "guohe", 2, "qixi") or not _choose(qixi, "hidden"):
		return
	expect(qixi.view_for(0).players[2].hand_count == 3, "qixi black card dismantles even the opposite seat")


func _test_replays_and_ai() -> void:
	var finished := 0
	var outcomes := {}
	for seed in [1, 2, 3, 7, 25, 99, 1601, 982451653]:
		var g: Object = kernel_script.new()
		expect(g.start_match(seed, "guanyu"), "normal game starts")
		var max_decisions := 3000
		while g.view_for(0).winner == "" and max_decisions > 0:
			max_decisions -= 1
			var d := _active(g)
			if d.is_empty():
				break
			var opt: Dictionary = ai_script.pick(g.view_for(d.actor))
			if opt.is_empty() or not g.submit(d.actor, d.request_id, d.revision, opt.id).ok:
				expect(false, "AI must pick a legal public decision")
				break
		var winner: String = g.view_for(0).winner
		expect(not winner.is_empty(), "seed %s did not finish" % seed)
		if winner not in ["", "draw"]:
			finished += 1
		outcomes[winner] = int(outcomes.get(winner, 0)) + 1
		expect(g.audit_zones().is_empty(), "all physical cards survive zone checks")
		var trace: Dictionary = JSON.parse_string(JSON.stringify(g.replay_record()))
		var restored: Dictionary = replay_script.validate_replay(trace)
		expect(restored.ok and restored.get("hash") == g.fingerprint(), "serialized replay reproduces the same final state")
	expect(finished == 8, "all deterministic AI seeds settle by roles: " + str(outcomes))
	print("AI identity outcomes: ", outcomes)

