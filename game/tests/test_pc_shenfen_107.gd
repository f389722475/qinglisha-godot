extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Real Military-8 Rage gain, then 神愤; choose four as the damaged local seat.
const Rage := preload("res://rules/pc_native_divine_rage_rules.gd")
const AI := preload("res://rules/identity_ai.gd")
const FORMS41 := "native-military-forms-41"
const FORMS42 := "native-military-forms-42"
const USER := 0
const DIVINE := 1
const GROUP := "fen_hands"
var evidence := ""


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--proof-dir="):
			evidence = arg.trim_prefix("--proof-dir=")
	var okay := check(evidence.is_absolute_path() and "--isolated-prefs" in args, "isolated profile and absolute replay directory")
	var legacy := "--write-legacy" in args
	if okay:
		okay = write_legacy() if legacy else validate_history() and grouped_discard() and compatibility_then_group() and ai_group()
	print("PC_SHENFEN_107_%s_%s" % ["BASELINE" if legacy else "RULES", "PASS" if okay and failures == 0 else "FAIL"])
	quit(int(not okay or failures > 0))


func natural(form: String, stage: String) -> bool:
	var heroes := [3,206,5,9,10,14,19,25].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	var stock := {0:"qinggang", 4:"nanman"}
	for id: int in 120:
		deck.append(["heart" if id % 2 == 0 else "spade", id % 13 + 1, stock.get(id, "tao")])
	k = K.new()
	k._military_form_revision = form
	if not check(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {
		"roles":M.roles(M.EIGHT), "heroes":heroes, "deck":deck,
	}, H.REVISION_B5_V1), "real Military-8 deal: " + form) or not reach(USER, "play"):
		return false
	if not (play("use", 0, USER) and reach(USER, "play") and play("end") and reach(DIVINE, "play")):
		return false
	var spread: Dictionary = {}
	for op: Dictionary in decision().options:
		if op.get("skill") == Rage.MOU and op.get("wumou_original") == "nanman" and op.get("targets", []).size() == 7:
			spread = op
			break
	if not check(not spread.is_empty() and int(k._players[DIVINE].b37_rage) == 2 and k._players[USER].hand.size() == 5,
			"real starting rage; local lord retained five hand cards after equipping"):
		return false
	if not (submit(spread.id).ok and reach(DIVINE, "play")):
		return false
	var charged := int(k._players[DIVINE].b37_rage)
	var cast: Dictionary = {}
	for op: Dictionary in decision().options:
		if op.get("skill") == Rage.FEN and op.get("action") == Rage.PLAY:
			cast = op
			break
	if not check(charged >= 6 and not cast.is_empty() and submit(cast.id).ok,
			"combat damage generated %d rage and directly funded the actual 神愤 offer" % charged):
		return false
	if not reach(USER, Rage.ASK, stage):
		var current := decision()
		print("hand reply not reached; waiting %d %s/%s, hands %s" % [k.waiting_seat(), current.get("kind"),
			current.get("stage"), k._players.map(func(p: Dictionary) -> int: return p.hand.size())])
		return false
	var spent := k._events.any(func(e: Dictionary) -> bool:
		return e.kind == "skill_mark" and e.get("skill") == Rage.FEN and e.get("amount") == charged - 6)
	return check(spent and int(k._players[USER].weapon) == -1 and 0 in k._discard and k._players[USER].hand.size() == 5,
		"神愤 actually costs six rage; damage and equipment discard precede the local hand reply")


func strict(tape: Variant, form: String) -> bool:
	return check(tape is Dictionary and tape.get("form_rules") == form and REPLAY.validate_replay(tape, true).ok,
		"strict deterministic replay: " + form)


func roundtrip() -> Variant:
	return JSON.parse_string(JSON.stringify(k.replay_record()))


func write_legacy() -> bool:
	if not natural(FORMS41, "fen_hands"):
		return false
	var own: Array = k._players[USER].hand.duplicate()
	var first := decision()
	for i: int in 4:
		if not play("select", int(own[i])):
			return false
		if i < 3 and not check(decision().get("selected_count") == i + 1 and decision().request_id != first.request_id
				and k._players[USER].hand == own,
				"legacy requests each card separately without moving it early"):
			return false
	if not check(k._players[USER].hand == [own[4]] and k.audit_zones().is_empty(), "all four legacy payments move in the final step"):
		return false
	var tape: Variant = roundtrip()
	if not strict(tape, FORMS41):
		return false
	var output := FileAccess.open(evidence.path_join("legacy-forms41.json"), FileAccess.WRITE)
	if not check(output != null, "archive the natural legacy four-request tape"):
		return false
	output.store_string(JSON.stringify(tape))
	output.close()
	return true


func validate_history() -> bool:
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(evidence.path_join("legacy-forms41.json")))
	return strict(tape, FORMS41)


func grouped_discard() -> bool:
	if not natural(FORMS42, GROUP):
		return false
	var d := decision()
	var spec: Dictionary = d.get("pc_material_edit", {})
	var own: Array = k._players[USER].hand.duplicate()
	var rival := int(k._players[DIVINE].hand[0])
	var n: int = k.replay_record().commands.size()
	var discarded := k._discard.duplicate()
	if not check(spec.get("cards") == own and spec.get("min") == 4 and spec.get("max") == 4
			and spec.get("targets") == [] and not spec.get("can_cancel", true)
			and not offer("select").is_empty() and offer("pass").is_empty() and k.view_for(DIVINE).decision.is_empty(),
			"only the actual victim sees a mandatory exactly-four own-hand draft"):
		return false
	var picked: Array[int] = [int(own[4]), int(own[0]), int(own[2]), int(own[1])]
	for invalid: String in ["select:0:-1:shen_shenfen:shen_shenfen", "pass:-1:-1::",
			EDIT.option_id([], -1), EDIT.option_id([own[0],own[1],own[2]], -1),
			EDIT.option_id([own[0],own[1],own[2],own[3],own[4]], -1),
			EDIT.option_id([own[0],own[0],own[2],own[4]], -1), EDIT.option_id([0,own[1],own[2],own[4]], -1),
			EDIT.option_id([rival,own[1],own[2],own[4]], -1), EDIT.option_id(picked, USER), EDIT.option_id(picked, DIVINE)]:
		if not check(not submit(invalid).ok and k.replay_record().commands.size() == n and decision().request_id == d.request_id
				and k._players[USER].hand == own and k._discard == discarded, "invalid receipt changes nothing: " + invalid):
			return false
	var receipt := EDIT.option_id(picked, -1)
	if not check(not k.submit(DIVINE, d.request_id, d.revision, receipt).ok
			and not k.submit(USER, d.request_id, int(d.revision) - 1, receipt).ok,
			"attacker and expired request cannot select the victim's hand"):
		return false
	var random_other: Array = k._players[2].hand.duplicate()
	host = Session.new()
	root.add_child(host)
	host._begin_live(k, M.EIGHT)
	var valid := host.local_choice(d.request_id, d.revision, receipt)
	var duplicate := host.local_choice(d.request_id, d.revision, receipt)
	host.free()
	host = null
	return check(valid and not duplicate and k.replay_record().commands.size() == n + 1
		and k.replay_record().commands.back().option == receipt and k._players[USER].hand == [own[3]]
		and picked.all(func(id: int) -> bool: return id in k._discard)
		and k._players[2].hand.is_empty() and random_other.all(func(id: int) -> bool: return id in k._discard)
		and k._players[DIVINE].get("hero_face_down", false) and k.audit_zones().is_empty(),
		"one MatchSession confirmation discards exactly selected four; <=4 automatically discarded and initiator flips once") \
		and strict(roundtrip(), FORMS42)


func compatibility_then_group() -> bool:
	if not natural(FORMS42, GROUP):
		return false
	var own: Array = k._players[USER].hand.duplicate()
	var old := offer("select", int(own[0]))
	var n: int = k.replay_record().commands.size()
	var discarded := k._discard.duplicate()
	if not check(not old.is_empty() and submit(old.id).ok, "existing table can still draft an arbitrary single held card"):
		return false
	var d := decision()
	var spec: Dictionary = d.get("pc_material_edit", {})
	var rest: Array[int] = [int(own[1]), int(own[2]), int(own[4])]
	if not check(d.stage == GROUP and d.get("selected_count") == 1 and spec.get("min") == 3 and spec.get("max") == 3
			and int(own[0]) not in spec.cards and not submit(old.id).ok
			and not submit(EDIT.option_id([int(own[0]), int(own[1]), int(own[2])], -1)).ok
			and k.replay_record().commands.size() == n + 1 and k._discard == discarded and k._players[USER].hand == own,
			"compatibility draft changes only selected-count, excludes repeats, and still moves no card"):
		return false
	return check(submit(EDIT.option_id(rest, -1)).ok and k.replay_record().commands.size() == n + 2
		and k._players[USER].hand == [own[3]] and own[0] in k._discard and k.audit_zones().is_empty(),
		"the exact remainder settles once with the earlier choice") and strict(roundtrip(), FORMS42)


func ai_group() -> bool:
	if not natural(FORMS42, GROUP):
		return false
	var choice := AI.pick(k.view_for(USER))
	return check(choice.get("id", "").begins_with(EDIT.PREFIX) and submit(choice.id).ok
		and k._players[USER].hand.size() == 1 and k.audit_zones().is_empty(),
		"AI uses a legal full group without falling back to legacy single discards") and strict(roundtrip(), FORMS42)
