extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Two real face-up-for-owner hand rows, then settle exactly four different suits.
const Raiders := preload("res://rules/pc_native_divine_raiders_rules.gd")
const AI := preload("res://rules/identity_ai.gd")
const FORM43 := "native-military-forms-43"
const FORM44 := "native-military-forms-44"
const PREFIX := "pc_poxi_batch:"
const SUITS := ["heart", "club", "spade", "diamond"]
const PEER := 1
var evidence := ""


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--proof-dir="):
			evidence = arg.trim_prefix("--proof-dir=")
	var okay := check(evidence.is_absolute_path() and "--isolated-prefs" in args, "isolated profile and absolute replay directory")
	var legacy := "--write-legacy" in args
	if okay:
		okay = write_legacy() if legacy else validate_history() and valid_branches() and effective_suit() and compatibility_and_cancel()
	print("PC_POXI_109_%s_%s" % ["BASELINE" if legacy else "RULES", "PASS" if okay and failures == 0 else "FAIL"])
	quit(int(not okay or failures > 0))


func natural(form: String, hongyan := false) -> bool:
	var heroes := [469,30 if hongyan else 3,5,9,10,14,19,25].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append([SUITS[id % 4], id % 13 + 1, "qinggang" if id == 32 else "shan"])
	k = K.new()
	k._military_form_revision = form
	return check(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {
		"roles":M.roles(M.EIGHT), "heroes":heroes, "deck":deck,
	}, H.REVISION_B5_V1), "real Military-8 deal: " + form) and reach(0, "play") and play("use", 32, 0) and reach(0, "play")


func open_poxi() -> bool:
	return play(Raiders.PLAY, -1, PEER) and check(decision().get("stage") == "poxi_pick" and int(decision().target) == PEER,
		"public initial cast separately opens both actual hand rows for the skill owner")


func strict(tape: Variant, form: String) -> bool:
	return check(tape is Dictionary and tape.get("form_rules") == form and REPLAY.validate_replay(tape, true).ok,
		"strict deterministic replay: " + form)


func roundtrip() -> Variant:
	return JSON.parse_string(JSON.stringify(k.replay_record()))


func write_legacy() -> bool:
	if not natural(FORM43) or not open_poxi():
		return false
	var old: Array = k._players[0].hand.duplicate()
	for id: int in [0,5,2,7]:
		if not play("select", id) or not check(k._players[0].hand == old, "legacy draft does not move cards before the fifth authority command"):
			return false
	if not play("commit"):
		return false
	var tape: Variant = roundtrip()
	if not strict(tape, FORM43):
		return false
	var output := FileAccess.open(evidence.path_join("legacy-forms43.json"), FileAccess.WRITE)
	if not check(output != null, "archive one actual older peer/4 selections/confirm play"):
		return false
	output.store_string(JSON.stringify(tape))
	output.close()
	return true


func validate_history() -> bool:
	return strict(JSON.parse_string(FileAccess.get_file_as_string(evidence.path_join("legacy-forms43.json"))), FORM43)


func _wire(picked: Array[int]) -> String:
	return PREFIX + ",".join(picked)


func valid_branches() -> bool:
	for paid: int in 5:
		if not natural(FORM44) or not open_poxi():
			return false
		var d := decision()
		var spec: Dictionary = d.get("pc_poxi_edit", {})
		var own: Array = k._players[0].hand.duplicate()
		var other: Array = k._players[PEER].hand.duplicate()
		var n: int = k.replay_record().commands.size()
		var discarded := k._discard.duplicate()
		var before_hp := int(k._players[0].hp)
		var before_max := int(k._players[0].max_hp)
		var before_cap := Raiders.hand_limit(k, 0, before_hp)
		if not check(spec.get("target") == PEER and spec.get("min") == 4 and spec.get("max") == 4
				and spec.get("selected") == [] and spec.get("can_cancel", false)
				and k.view_for(PEER).decision.is_empty() and k.view_for(2).decision.is_empty(),
				"only invoking seat sees two authorized hand rows and the cancel option"):
			return false
		var row: Array = spec.get("cards", [])
		if not check(row.size() == own.size() + other.size() and row.all(func(card: Dictionary) -> bool:
			var id := int(card.id)
			var seat := int(card.seat)
			return card.suit == SUITS[id % 4] and ((seat == 0 and id in own) or (seat == PEER and id in other))),
			"every projection row has the authoritative owner/suit; no gear or third-party cards"):
			return false
		if paid == 2:
			for illegal: String in ["", "0,5,2", "0,5,2,7,33", "0,0,2,7", "0,4,2,7", "32,5,2,7",
					"8,5,2,7", "0,5,2,7:1", "-1,5,2,7", "00,5,2,7"]:
				if not check(not submit(PREFIX + illegal).ok and k.replay_record().commands.size() == n
						and decision().request_id == d.request_id and k._discard == discarded,
						"illegal group leaves both hands and request unchanged: " + illegal):
					return false
		var picked: Array[int] = []
		for suit: int in 4:
			picked.append(suit if suit < paid else suit + 4)
		var receipt := _wire(picked)
		if not check(not k.submit(PEER,d.request_id,d.revision,receipt).ok
				and not k.submit(0,d.request_id,int(d.revision)-1,receipt).ok,
				"cannot forge an authorized seat or stale request"):
			return false
		host = Session.new()
		root.add_child(host)
		host._begin_live(k, M.EIGHT)
		var valid := host.local_choice(d.request_id, d.revision, receipt)
		var duplicate := host.local_choice(d.request_id, d.revision, receipt)
		host.free()
		host = null
		var retained: Array = k._players[PEER].hand
		if not check(valid and not duplicate and k.replay_record().commands.size() == n + 1
				and k.replay_record().commands.back().option == receipt and retained.size() == paid
				and picked.all(func(id: int) -> bool: return id in k._discard)
				and not decision().has("pc_poxi_edit") and k.audit_zones().is_empty(),
				"one legal MatchSession receipt moves exactly four cards: %d were one's own" % paid):
			return false
		match paid:
			0:
				if not check(int(k._players[0].max_hp) == before_max - 1 and int(k._players[0].hp) == before_hp,
						"0 own reduces only max HP"): return false
			1:
				if not check(k._phase != "play" and bool(k._hero_turn.get("b43_poxi_limit", false))
						and Raiders.hand_limit(k,0,before_hp) == before_cap - 1, "1 own ends play phase and lowers this turn's hand limit"): return false
			2:
				if not check(int(k._players[0].hp) == before_hp and int(k._players[0].max_hp) == before_max
						and k._players[0].hand.size() == own.size() - 2, "2 own has no extra effect"): return false
			3:
				if not check(int(k._players[0].hp) == before_hp + 1 and k._players[0].hand.size() == own.size() - 3, "3 own heals 1"): return false
			4:
				if not check(int(k._players[0].hp) == before_hp and k._players[0].hand.size() == own.size(), "4 own draws four after discarding"): return false
		if not strict(roundtrip(), FORM44):
			return false
	return true


func effective_suit() -> bool:
	if not natural(FORM44, true) or not open_poxi():
		return false
	var spec: Dictionary = decision().get("pc_poxi_edit", {})
	var by_id := {}
	for row: Dictionary in spec.get("cards", []):
		by_id[int(row.id)] = String(row.suit)
	if not check(by_id.get(6) == "heart" and by_id.get(2) == "spade"
			and not submit(PREFIX + "0,1,6,7").ok,
			"红颜 changes the viewed owner's effective spade; two effective hearts cannot both pay"):
		return false
	return check(submit(PREFIX + "2,5,6,7").ok and [2,5,6,7].all(func(id: int) -> bool: return id in k._discard)
		and k.audit_zones().is_empty(), "printed spades from distinct owners may pay when their effective suits differ") \
		and strict(roundtrip(), FORM44)


func compatibility_and_cancel() -> bool:
	if not natural(FORM44) or not open_poxi():
		return false
	var own: Array = k._players[0].hand.duplicate()
	var other: Array = k._players[PEER].hand.duplicate()
	var discarded := k._discard.duplicate()
	if not play("select", 0):
		return false
	var spec: Dictionary = decision().get("pc_poxi_edit", {})
	if not check(spec.get("selected") == [0] and spec.get("min") == 3 and not submit(PREFIX + "4,5,6").ok
			and k._players[0].hand == own and k._players[PEER].hand == other and k._discard == discarded,
			"existing window can select one, joint draft shrinks, neither hand changes"):
		return false
	if not check(play("pass") and k._players[0].hand == own and k._players[PEER].hand == other and offer(Raiders.PLAY).is_empty(),
			"cancelling a viewed hand conserves all cards but does not reopen the once-per-play skill"):
		return false
	if not strict(roundtrip(), FORM44) or not natural(FORM44) or not open_poxi() or not play("select", 0):
		return false
	return check(submit(PREFIX + "5,6,7").ok and [0,5,6,7].all(func(id: int) -> bool: return id in k._discard)
		and k.audit_zones().is_empty(), "a partial compatible draft may finish with one exact grouped reply") \
		and strict(roundtrip(), FORM44)
