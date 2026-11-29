extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## A real Military-8 inspection precedes one committed face + destination.
const TurnRules := preload("res://rules/pc_native_turn_rules.gd")
const FORM44 := "native-military-forms-44"
const FORM45 := "native-military-forms-45"
const GX := "gongxin"
const PREFIX := "pc_gongxin_move:"
const PEER := 1
const SUITS := ["heart", "club", "spade", "diamond"]
var evidence := ""


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--proof-dir="):
			evidence = arg.trim_prefix("--proof-dir=")
	var okay := check(evidence.is_absolute_path() and "--isolated-prefs" in args, "isolated profile and absolute replay directory")
	var legacy := "--write-legacy" in args
	if okay:
		okay = write_legacy() if legacy else validate_history() and direct_destinations() and no_heart_and_hongyan() and compatibility()
	print("PC_GONGXIN_110_%s_%s" % ["BASELINE" if legacy else "RULES", "PASS" if okay and failures == 0 else "FAIL"])
	quit(int(not okay or failures > 0))


func natural(form: String, inspected := 3, without_heart := false) -> bool:
	var heroes := [202,inspected,5,9,10,14,19,25].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		var suit: String = SUITS[id % 4]
		if without_heart and suit == "heart":
			suit = "diamond"
		deck.append([suit, id % 13 + 1, "qinggang" if id == 32 else "shan"])
	k = K.new()
	k._military_form_revision = form
	return check(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {
		"roles":M.roles(M.EIGHT), "heroes":heroes, "deck":deck,
	}, H.REVISION_B5_V1), "real Military-8 deal: " + form) and reach(0, "play") and play("use", 32, 0) and reach(0, "play")


func open_gongxin() -> bool:
	return play(TurnRules.PLAY, -1, PEER) and check(decision().get("kind") == TurnRules.ASK
		and decision().get("effect") == GX and int(decision().target) == PEER, "legal target 1: actual private hand inspection")


func reveal_events() -> Array[Dictionary]:
	var spectator := k.view_for(2)
	var seen: Array[Dictionary] = []
	for e: Dictionary in spectator.events:
		if e.kind == "cards_revealed" and e.get("skill") == GX:
			seen.append(e)
	return seen


func strict(tape: Variant, form: String) -> bool:
	return check(tape is Dictionary and tape.get("form_rules") == form and REPLAY.validate_replay(tape, true).ok,
		"strict deterministic replay: " + form)


func roundtrip() -> Variant:
	return JSON.parse_string(JSON.stringify(k.replay_record()))


func write_legacy() -> bool:
	for mode: String in ["discard", "top"]:
		if not natural(FORM44) or not open_gongxin() or not play("reveal_card", 4):
			return false
		if not check(reveal_events().size() == 1 and int(reveal_events()[0].cards[0].id) == 4
				and 4 in k._players[PEER].hand and decision().get("stage") == "resolve",
				"legacy reveals to spectators before the real destination is chosen"):
			return false
		if not play(mode + "_revealed"):
			return false
		var tape: Variant = roundtrip()
		if not strict(tape, FORM44):
			return false
		var file := evidence.path_join("legacy-%s-forms44.json" % mode)
		var output := FileAccess.open(file, FileAccess.WRITE)
		if not check(output != null, "archive actual older selected-hand then destination trace"):
			return false
		output.store_string(JSON.stringify(tape))
		output.close()
	return true


func validate_history() -> bool:
	for mode: String in ["discard", "top"]:
		if not strict(JSON.parse_string(FileAccess.get_file_as_string(evidence.path_join("legacy-%s-forms44.json" % mode))), FORM44):
			return false
	return true


func spec() -> Dictionary:
	return decision().get("pc_gongxin_edit", {})


func direct_destinations() -> bool:
	for mode: String in ["discard","top"]:
		if not natural(FORM45) or not open_gongxin():
			return false
		var d := decision()
		var private_cards: Array = d.get("materials", []).map(func(card: Dictionary) -> int: return int(card.id))
		var other: Array = k._players[PEER].hand.duplicate()
		var discarded := k._discard.duplicate()
		var deck := k._deck.duplicate()
		var n: int = k.replay_record().commands.size()
		if not check(private_cards == other and spec().get("cards") == [4] and spec().get("target") == PEER
				and spec().get("directions") == ["discard","top"] and spec().get("can_cancel", false)
				and k.view_for(PEER).decision.is_empty() and k.view_for(2).decision.is_empty() and reveal_events().is_empty(),
				"owner only sees the target hand; actual printed heart is offered, spectator sees nothing"):
			return false
		for illegal: String in ["discard:", "discard:5", "discard:6", "discard:0", "top:8", "top:32",
				"hold:4", "top:04", "discard:4:1", "top:-1"]:
			if not check(not submit(PREFIX + illegal).ok and k.replay_record().commands.size() == n
					and decision().request_id == d.request_id and k._players[PEER].hand == other
					and k._deck == deck and k._discard == discarded and reveal_events().is_empty(),
					"illegal destination, card or ownership reveals nothing: " + illegal):
				return false
		var wire := PREFIX + mode + ":4"
		if not check(not k.submit(PEER,d.request_id,d.revision,wire).ok and not k.submit(0,d.request_id,int(d.revision)-1,wire).ok,
				"wrong actor and stale revision cannot reveal a card"):
			return false
		host = Session.new()
		root.add_child(host)
		host._begin_live(k, M.EIGHT)
		var valid := host.local_choice(d.request_id, d.revision, wire)
		var duplicate := host.local_choice(d.request_id, d.revision, wire)
		host.free()
		host = null
		var events := reveal_events()
		if not check(valid and not duplicate and k.replay_record().commands.size() == n + 1 and not 4 in k._players[PEER].hand
				and k.replay_record().commands.back().option == wire
				and events.size() == 1 and events[0].cards.size() == 1 and int(events[0].cards[0].id) == 4
				and offer(TurnRules.PLAY).is_empty() and k.audit_zones().is_empty(),
				"one MatchSession confirmation reveals exactly the moved card and consumes this phase's offer"):
			return false
		if mode == "discard":
			if not check(4 in k._discard and k._deck == deck, "chosen card physically enters discard; deck stays unchanged"):
				return false
		else:
			if not check(int(k._deck[0]) == 4 and k._discard == discarded, "chosen card physically reaches top, not discard"):
				return false
			if not play("end") or not reach(PEER, "play") or not check(4 in k._players[PEER].hand,
					"the very next real draw consumes the top-placed physical card"):
				return false
		if not strict(roundtrip(), FORM45):
			return false
	return true


func no_heart_and_hongyan() -> bool:
	if not natural(FORM45, 3, true) or not open_gongxin():
		return false
	var original: Array = k._players[PEER].hand.duplicate()
	if not check(not spec().is_empty() and spec().get("cards") == [] and decision().materials.size() == original.size()
			and not submit(PREFIX + "discard:4").ok and offer("reveal_card").is_empty(),
			"no heart still permits a full private viewing with no movement buttons"):
		return false
	if not check(play("pass") and reveal_events().is_empty() and k._players[PEER].hand == original
			and offer(TurnRules.PLAY).is_empty(), "no-heart cancellation leaks nothing but does not refund use"):
		return false
	if not strict(roundtrip(), FORM45):
		return false
	for hero: int in [30, 30012]:
		if not natural(FORM45, hero, true) or not open_gongxin():
			return false
		if not check(spec().get("cards") == [6] and offer("reveal_card", 6).get("card") == 6
				and submit(PREFIX + "discard:6").ok and 6 in k._discard and reveal_events().size() == 1,
				"printed spade is legal only as this inspected 小乔's effective heart (%d)" % hero):
			return false
		if not strict(roundtrip(), FORM45):
			return false
	return true


func compatibility() -> bool:
	for cancel: bool in [true,false]:
		if not natural(FORM45) or not open_gongxin():
			return false
		var old: Array = k._players[PEER].hand.duplicate()
		if not play("reveal_card", 4) or not check(decision().get("stage") == "resolve"
				and reveal_events().is_empty() and k._players[PEER].hand == old,
				"existing reveal-named control is now only a private draft"):
			return false
		if cancel:
			if not check(play("pass") and reveal_events().is_empty() and k._players[PEER].hand == old,
					"closing an existing destination picker after draft still leaks and moves nothing"):
				return false
		else:
			if not check(play("discard_revealed") and reveal_events().size() == 1 and 4 in k._discard,
					"existing destination button confirms and reveals only once"):
				return false
		if not strict(roundtrip(), FORM45):
			return false
	return true
