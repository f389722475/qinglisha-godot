extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Natural military-8 prepare triggers; never inject a skill, frame or hidden face.
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Draft := preload("res://content/pc_target_draft.gd")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var path := ""
	for arg: String in args:
		if arg.begins_with("--legacy="): path = arg.trim_prefix("--legacy=")
	if not path.is_absolute_path() or "--isolated-prefs" not in args:
		quit(2)
		return
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var ok := check(row is Dictionary and row.get("form_rules") == K.NATIVE_095_CAST_RULES
		and REPLAY.validate_replay(row, true).ok, "forms33 independently verifies its original sequential TanFeng commands")
	ok = ok and both() and equipment_and_own() and optional_and_fire()
	print("PC_TANFENG_097_RULES_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func verified() -> bool:
	return check(k._native_097_skill_cast_rules() and k.audit_zones().is_empty()
		and REPLAY.validate_replay(JSON.parse_string(JSON.stringify(k.replay_record())), true).ok,
		"current TanFeng replay independently validates every accepted command and card zone")


func events(name: String) -> Array:
	return k._events.filter(func(ev: Dictionary) -> bool:
		return ev.kind == name and Shi.TAN in [ev.get("skill", ""), ev.get("reason", ""), ev.get("effect", ""), ev.get("card", "")])


func visible_row(seat: int) -> Dictionary:
	for row: Dictionary in decision().get("pc_tanfeng_strip", {}).get("targets", []):
		if int(row.seat) == seat: return row
	return {}


func branches(mask: int) -> bool:
	return check(submit(Shi.TAN_BRANCH_PREFIX + str(mask)).ok, "one branch mask confirmed: %d" % mask)


func both() -> bool:
	if not (start(836) and reach(0, Shi.ASK, "tan_main")): return false
	var initial := decision()
	if not check(initial.pc_tanfeng_branches.options.size() == 2 and k.view_for(2).decision.is_empty()
		and submit("pc_tanfeng_branches:2,1").get("reason") == "not_offered"
		and submit("pc_tanfeng_branches:0").get("reason") == "not_offered"
		and decision().request_id == initial.request_id and events("skill").is_empty(), "no forged bitmask, no non-actor choices and no precommit activation"):
		return false
	if not branches(3): return false
	var d := decision()
	var prior_hand: Array = k._players[2].hand.duplicate()
	var before := k._discard.size()
	var cmd_count: int = k.replay_record().commands.size()
	var got := visible_row(2)
	if not check(d.stage == "tan_strip_target" and got.hand_count == prior_hand.size() and got.cards.is_empty()
		and k.view_for(2).decision.is_empty() and not d.options.any(func(op: Dictionary) -> bool: return int(op.card) >= 0)
		and k.submit(2, int(d.request_id), int(d.revision), Shi.tan_strip_id(2, 2, [])).get("reason") == "wrong_actor",
		"only the actor sees anonymous rival counts, never their identity"):
		return false
	var forged: Array[int] = [int(prior_hand[0])]
	for wire: String in [String(offer("choose_peer", -1, 2).id), Draft.option_id([2]), "pass:-1:-1::",
			Shi.tan_strip_id(2, 0, forged), Shi.tan_strip_id(2, 3, []), Shi.tan_strip_id(2, 0, []),
			Shi.tan_strip_id(99, 1, []), "pc_tanfeng_strip:02:1:", "pc_tanfeng_strip::1:"]:
		if not check(submit(wire).get("reason") == "not_offered" and decision().request_id == d.request_id
			and k._players[2].hand == prior_hand and k._discard.size() == before,
			"rejected intermediate or unauthorized selection: " + wire): return false
	if not check(submit(Shi.tan_strip_id(2, 2, [])).ok and k._discard.size() == before + 2
		and k._discard.slice(before).all(func(id: int) -> bool: return id in prior_hand)
		and k._discard[-1] != k._discard[-2] and k.replay_record().commands.size() == cmd_count + 1,
		"two anonymous disjoint draws, one committed receipt and physical discard group"): return false
	d = decision()
	if not check(d.stage == "tan_fire_peer" and not d.pc_target_draft.can_cancel and not d.has("pc_tanfeng_strip")
		and submit(Draft.CANCEL).get("reason") == "not_offered" and int(k._players[3].hp) == 4
		and submit(String(offer("choose_peer", -1, 3).id)).get("reason") == "not_offered",
		"different fire target uses an independent, non-cancelable portrait confirmation"): return false
	return check(submit(Draft.option_id([3])).ok and int(k._players[3].hp) == 3 and events("skill").size() == 1
		and events("damage").size() == 1 and events("damage")[0].nature == "fire"
		and events("phase_skipped").map(func(ev: Dictionary) -> String: return ev.phase) == ["draw", "play"],
		"both branches activate once, keep their separate targets, and test post-action phase skips") and verified()


func equipment_and_own() -> bool:
	var heroes := [3,836,9,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(["heart", id % 13 + 1, {0: "qinggang", 1: "shandian"}.get(id, "shan")])
	k = K.new()
	if not (k.start_military_hero_batch(81, heroes[0], M.EIGHT,
			{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1)
		and reach(0, "play") and play("use", 0, 0) and play("use", 1, 0)
		and reach(1, Shi.ASK, "tan_main") and branches(1)): return false
	var rival := visible_row(0)
	var owner := visible_row(1)
	if not check(rival.cards.size() == 1 and rival.cards[0].id == 0 and rival.cards[0].zone == "equip"
		and rival.cards[0].slot == "weapon" and owner.hand_count == 0 and not owner.cards.is_empty()
		and owner.cards.all(func(card: Dictionary) -> bool: return card.zone == "hand" and card.id in k._players[1].hand)
		and not decision().pc_tanfeng_strip.flags.judge, "equipment card ID 0 and own hand are real; judge and opponent faces not offered"):
		return false
	if not check(submit(Shi.tan_strip_id(0, 0, [1])).get("reason") == "not_offered"
		and submit(Shi.tan_strip_id(0, 0, [0, 0])).get("reason") == "not_offered"
		and k._players[0].weapon == 0 and k._players[0].judgment.size() == 1,
		"reject judgment and duplicate public card without moving either"): return false
	return check(submit(Shi.tan_strip_id(0, 1, [0])).ok and 0 in k._discard and k._players[0].weapon == -1
		and k._players[0].judgment.size() == 1 and events("discard").size() == 2 and not decision().has("pc_target_draft"),
		"mixed batch only discards its legal hand/equipment choices and no unselected damage branch") and verified()


func optional_and_fire() -> bool:
	if not (start(836) and reach(0, Shi.ASK, "tan_main")): return false
	var option := Ai.pick(k.view_for(0))
	if not check(option.get("action") == "pass" and submit(option.id).ok and events("skill").is_empty(),
		"AI can pass the genuine optional two-branch request"): return false
	if not (start(836) and reach(0, Shi.ASK, "tan_main") and branches(2)): return false
	option = Ai.pick(k.view_for(0))
	if not check(String(option.id).begins_with(Draft.PREFIX) and submit(option.id).ok
		and events("damage").size() == 1 and events("discard").is_empty() and verified(),
		"fire-only AI uses the explicit legal portrait receipt; no discard stage"): return false
	if not (start(836) and reach(0, Shi.ASK, "tan_main") and branches(1)): return false
	option = Ai.pick(k.view_for(0))
	if not check(String(option.id).begins_with(Shi.TAN_STRIP_PREFIX) and submit(option.id).ok
		and not events("discard").is_empty() and events("damage").is_empty() and verified(),
		"strip-only AI uses the same atomic receipt, no fire stage"): return false
	if not (start(836) and reach(0, Shi.ASK, "tan_main") and branches(1)): return false
	var own_id := int(visible_row(0).cards[0].id)
	return check(submit(Shi.tan_strip_id(0, 0, [own_id])).ok and own_id in k._discard
		and events("discard").size() == 1 and not decision().has("pc_tanfeng_strip"),
		"own visible hand may be chosen, and a one-card selection commits without adding a second") and verified()
