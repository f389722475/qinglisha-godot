extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Deliberate Military-8 play: real Sha -> dodge/pass -> mandatory 冯河.
const Court := preload("res://rules/pc_native_divine_court_rules.gd")
const AI := preload("res://rules/identity_ai.gd")
const FORMS39 := "native-military-forms-39"
const FORMS40 := "native-military-forms-40"
const ATTACKER := 1
const RECIPIENT := 2
var evidence := ""
var hp_before := 0
var limit_before := 0
var event_before := 0


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--proof-dir="):
			evidence = arg.trim_prefix("--proof-dir=")
	var okay := check(evidence.is_absolute_path() and "--isolated-prefs" in args, "isolated profile and absolute replay directory")
	var legacy := "--write-legacy" in args
	if okay:
		okay = write_legacy() if legacy else validate_history() and grouped_gift() and ai_gift() and empty_hand()
	print("PC_PINGHE_105_%s_%s" % ["BASELINE" if legacy else "RULES", "PASS" if okay and failures == 0 else "FAIL"])
	quit(int(not okay or failures > 0))


func natural(form: String, no_hand := false) -> bool:
	var heroes := [223,3,9,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var stock := {0:"qinggang", 4:"sha"}
	if no_hand:
		for id: int in [1,2,3,32,33]:
			stock[id] = "qinggang"
	var deck: Array = []
	for id in 120:
		deck.append(["heart" if id % 2 == 0 else "spade", id % 13 + 1, stock.get(id, "shan")])
	k = K.new()
	k._military_form_revision = form
	if not check(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {
		"roles":M.roles(M.EIGHT), "heroes":heroes, "deck":deck,
	}, H.REVISION_B5_V1), "real Military-8 deal: " + form) or not reach(0, "play"):
		return false
	var equipments: Array = k._players[0].hand.duplicate() if no_hand else [0]
	for id: int in equipments:
		if not (play("use", id, 0) and reach(0, "play")):
			return false
	if not check(k._players[0].hand.is_empty() == no_hand, "hand exhaustion comes solely from equipped cards"):
		return false
	if not (play("end") and reach(ATTACKER, "play")):
		return false
	hp_before = int(k._players[0].hp)
	limit_before = int(k._players[0].max_hp)
	event_before = k._events.size()
	if not play("use", 4, 0):
		return false
	if not no_hand:
		return reach(0, "dodge") and play("pass")
	return true


func strict(tape: Variant, form: String) -> bool:
	return check(tape is Dictionary and tape.get("form_rules") == form and REPLAY.validate_replay(tape, true).ok,
		"strict deterministic replay: " + form)


func roundtrip() -> Variant:
	return JSON.parse_string(JSON.stringify(k.replay_record()))


func write_legacy() -> bool:
	if not natural(FORMS39) or not check(decision().get("stage") == "pinghe_card", "legacy opens independent hand request"):
		return false
	if not play("select", 1) or not check(decision().get("stage") == "pinghe_peer", "legacy opens a second independent seat request"):
		return false
	if not play("choose_peer", -1, RECIPIENT):
		return false
	var tape: Variant = roundtrip()
	if not strict(tape, FORMS39):
		return false
	var output := FileAccess.open(evidence.path_join("legacy-forms39.json"), FileAccess.WRITE)
	if not check(output != null, "archive the natural legacy play-and-transfer tape"):
		return false
	output.store_string(JSON.stringify(tape))
	output.close()
	return true


func validate_history() -> bool:
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(evidence.path_join("legacy-forms39.json")))
	return strict(tape, FORMS39)


func _matches_event(kind: String, skill: String, target := -1) -> int:
	return k._events.slice(event_before).filter(func(event: Dictionary) -> bool:
		return event.kind == kind and event.get("skill", event.get("card", "")) == skill \
			and (target < 0 or event.get("target") == target)).size()


func grouped_gift() -> bool:
	if not natural(FORMS40) or not check(Court.is_pinghe_pay(decision()), "damage opens just the joint hand/seat choice"):
		return false
	var d := decision()
	var spec: Dictionary = d.get("pc_material_edit", {})
	var own: Array = k._players[0].hand.duplicate()
	var rival := int(k._players[ATTACKER].hand[0])
	var moved := int(own.back())
	var n: int = k.replay_record().commands.size()
	if not check(spec.get("cards") == own and spec.get("min") == 1 and spec.get("max") == 1
			and spec.get("targets") == [1,2,3,4,5,6,7] and not spec.get("can_cancel", true)
			and offer("select").is_empty() and offer("choose_peer").is_empty() and offer("pass").is_empty()
			and k.view_for(ATTACKER).decision.is_empty() and k.view_for(RECIPIENT).decision.is_empty(),
			"only the victim sees exact one own hand card and one other live seat; there is no cancel or partial command"):
		return false
	if not check(int(k._players[0].hp) == hp_before and int(k._players[0].max_hp) == limit_before - 1
			and _matches_event("damage_prevented", Court.PING, 0) == 1 and _matches_event("max_hp", Court.PING, 0) == 1
			and _matches_event("skill_given", Court.PING) == 0 and _matches_event("skill_mark", Court.YING) == 0,
			"actual damage is prevented, max HP falls once, and no gift or mark exists before confirmation"):
		return false
	for invalid: String in ["select:%d:-1:shen_pinghe:shen_pinghe" % moved,
			"choose_peer:-1:2:shen_pinghe:shen_pinghe", "pass:-1:-1::", EDIT.option_id([], RECIPIENT),
			EDIT.option_id([moved, moved], RECIPIENT), EDIT.option_id([0], RECIPIENT),
			EDIT.option_id([rival], RECIPIENT), EDIT.option_id([moved], 0),
			EDIT.option_id([moved], -1), EDIT.option_id([moved], 8), EDIT.option_id([moved], RECIPIENT) + ":1"]:
		if not check(not submit(invalid).ok and k.replay_record().commands.size() == n and decision().request_id == d.request_id
				and k._players[0].hand == own and int(k._players[0].weapon) == 0,
				"forged receipt changes no card or request: " + invalid):
			return false
	var receipt := EDIT.option_id([moved], RECIPIENT)
	if not check(not k.submit(ATTACKER, d.request_id, d.revision, receipt).ok
			and not k.submit(0, d.request_id, int(d.revision) - 1, receipt).ok, "wrong actor or revision cannot give a card"):
		return false
	host = Session.new()
	root.add_child(host)
	host._begin_live(k, M.EIGHT)
	var accepted_once := host.local_choice(d.request_id, d.revision, receipt)
	var duplicate := host.local_choice(d.request_id, d.revision, receipt)
	host.free()
	host = null
	return check(accepted_once and not duplicate and k.replay_record().commands.size() == n + 1
			and k.replay_record().commands.back().option == receipt and moved not in k._players[0].hand
			and moved in k._players[RECIPIENT].hand and _matches_event("skill_given", Court.PING, RECIPIENT) == 1
			and _matches_event("skill_mark", Court.YING, ATTACKER) == 1 and _matches_event("skill_mark", Court.YING, RECIPIENT) == 0
			and int(k._players[0].max_hp) == limit_before - 1 and k.audit_zones().is_empty(),
			"real MatchSession.local_choice commits once: card to selected recipient, 平定 only on damage source") \
		and strict(roundtrip(), FORMS40)


func ai_gift() -> bool:
	if not natural(FORMS40) or not check(Court.is_pinghe_pay(decision()), "fresh mandatory AI scenario"):
		return false
	var receipt := AI.pick(k.view_for(0))
	return check(receipt.get("id", "").begins_with(EDIT.PREFIX) and submit(receipt.id).ok
		and _matches_event("skill_given", Court.PING) == 1 and _matches_event("skill_mark", Court.YING, ATTACKER) == 1
		and k.audit_zones().is_empty(), "AI completes 冯河 through the same legal atomic request") and strict(roundtrip(), FORMS40)


func empty_hand() -> bool:
	return natural(FORMS40, true) and check(not Court.is_pinghe_pay(decision())
		and _matches_event("damage_prevented", Court.PING) == 0 and int(k._players[0].max_hp) == limit_before
		and k._events.slice(event_before).any(func(event: Dictionary) -> bool:
			return event.kind == "damage" and int(event.get("target", -1)) == 0),
		"with no hand cards, equipped weapon cannot feed 冯河; actual damage lands normally") and strict(roundtrip(), FORMS40)
