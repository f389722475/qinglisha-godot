extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Original PC 1234: real equipment + delayed cards create variable price quotes.
const Diplomacy := preload("res://rules/pc_native_divine_diplomacy_rules.gd")
const AI := preload("res://rules/identity_ai.gd")
const NativeInput := preload("res://presentation/original_pc/table/native_skill_input.gd")
const FORMS40 := "native-military-forms-40"
const FORMS41 := "native-military-forms-41"
const TWO := 7
const ONE := 2
var evidence := ""


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--proof-dir="):
			evidence = arg.trim_prefix("--proof-dir=")
	var okay := check(evidence.is_absolute_path() and "--isolated-prefs" in args, "isolated profile and absolute replay directory")
	var legacy := "--write-legacy" in args
	if okay:
		okay = write_legacy() if legacy else validate_history() and grouped_exchange() and one_card_and_fallback()
	print("PC_DINGZHOU_106_%s_%s" % ["BASELINE" if legacy else "RULES", "PASS" if okay and failures == 0 else "FAIL"])
	quit(int(not okay or failures > 0))


func natural(form: String, one_cost := false) -> bool:
	var heroes := [226,5,9,10,14,19,25,3].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	roles[TWO] = "zhu"
	roles[0] = "nei"
	var stock := {0:"zhuge", 1:"shandian", 4:"qinggang", 6:"lebu"}
	if one_cost:
		for id: int in [5,7,34,35]:
			stock[id] = "qinggang"
	var deck: Array = []
	for id in 120:
		deck.append(["heart" if id % 2 == 0 else "spade", id % 13 + 1, stock.get(id, "shan")])
	k = K.new()
	k._military_form_revision = form
	if not check(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {
		"roles":roles, "heroes":heroes, "deck":deck,
	}, H.REVISION_B5_V1), "real Military-8 deal: " + form) or not reach(TWO, "play"):
		return false
	if not (play("use", 0, TWO) and reach(TWO, "play") and play("use", 1, TWO) and reach(TWO, "play")
			and play("end") and reach(0, "play") and play("use", 6, ONE) and reach(0, "play")):
		return false
	var equipments: Array = k._players[0].hand.duplicate() if one_cost else [4]
	for id: int in equipments:
		if not (play("use", id, 0) and reach(0, "play")):
			return false
	return check(int(k._players[TWO].weapon) == 0 and k._players[TWO].judgment[0].id == 1
		and k._players[ONE].judgment[0].id == 6 and (not one_cost or k._players[0].hand.is_empty()),
		"opponent boards derive from natural play; 7 holds a weapon and Lightning, 2 holds Indulgence")


func strict(tape: Variant, form: String) -> bool:
	return check(tape is Dictionary and tape.get("form_rules") == form and REPLAY.validate_replay(tape, true).ok,
		"strict deterministic replay: " + form)


func roundtrip() -> Variant:
	return JSON.parse_string(JSON.stringify(k.replay_record()))


func write_legacy() -> bool:
	if not natural(FORMS40) or not play(Diplomacy.PLAY, -1, TWO):
		return false
	var first := decision()
	if not check(first.get("stage") == "dingzhou_pay" and first.get("amount") == 2, "legacy opens two-price payment after bare target"):
		return false
	if not play("select", 4) or not check(decision().get("selected_count") == 1 and decision().request_id != first.request_id,
			"legacy first material opens a second authority request") or not play("select", 5):
		return false
	var tape: Variant = roundtrip()
	if not strict(tape, FORMS40):
		return false
	var output := FileAccess.open(evidence.path_join("legacy-forms40.json"), FileAccess.WRITE)
	if not check(output != null, "archive the natural pre-edit three-request tape"):
		return false
	output.store_string(JSON.stringify(tape))
	output.close()
	return true


func validate_history() -> bool:
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(evidence.path_join("legacy-forms40.json")))
	return strict(tape, FORMS40)


func projection(d: Dictionary) -> Dictionary:
	return d.get("pc_material_play", {}).get(Diplomacy.DING, {})


func grouped_exchange() -> bool:
	if not natural(FORMS41):
		return false
	var d := decision()
	var spec := projection(d)
	var own: Array = k._players[0].hand.duplicate()
	var rival := int(k._players[TWO].hand[0])
	var n: int = k.replay_record().commands.size()
	if not check(spec.get("targets") == [ONE,TWO] and spec.get("exact_by_target") == {ONE:1,TWO:2}
			and spec.get("min") == 1 and spec.get("max") == 2 and 4 in spec.cards and 5 in spec.cards and not 6 in spec.cards
			and k.view_for(TWO).decision.is_empty() and k.view_for(ONE).decision.is_empty(),
			"private costs match each target's equipment + judgments; only own hand and equip are payable"):
		return false
	if not check(EDIT.can_submit(spec, [4,5], TWO) and not EDIT.can_submit(spec, [4], TWO)
			and EDIT.can_submit(spec, [5], ONE) and not EDIT.can_submit(spec, [4,5], ONE)
			and d.options.filter(func(o: Dictionary) -> bool: return o.get("skill") == Diplomacy.DING).all(
				func(o: Dictionary) -> bool: return o.id.begins_with(EDIT.PREFIX) and o.has("materials")),
			"current material-draft contract enables confirm only for the selected target's exact price"):
		return false
	var view := k.view_for(0)
	var button: Dictionary = {}
	for row: Dictionary in view.players[0].native_skill_buttons:
		if row.get("spell") == 1234:
			button = row
			break
	if not check(not button.is_empty(), "real skill rail has the licensed native 定州 1234 binding"):
		return false
	var classified := NativeInput.classify(button, d, view.hand)
	var local := NativeInput.new()
	if not check(classified.get("mode") == "material_edit", "existing native skill input opens a local draft directly from play"):
		return false
	local.arm_material_edit(button, d, classified.edit)
	local.seat = TWO
	local.toggle_material(4)
	if not check(local.selected().is_empty() and local.can_target(ONE) and k.replay_record().commands.size() == n,
			"drafting a valid gear and a target with higher fee does not reach authority"):
		return false
	local.seat = ONE
	if not check(local.selected().get("id") == EDIT.option_id([4], ONE), "changing target re-evaluates the exact fee locally"):
		return false
	local.seat = TWO
	local.toggle_material(5)
	for invalid: String in ["pc_native_divine_diplomacy_play:-1:7:shen_dingzhou:shen_dingzhou",
			"select:4:-1:shen_dingzhou:shen_dingzhou", EDIT.option_id([], TWO), EDIT.option_id([4], TWO),
			EDIT.option_id([4,5], ONE), EDIT.option_id([4,5,7], TWO), EDIT.option_id([4,4], TWO),
			EDIT.option_id([0,5], TWO), EDIT.option_id([4,rival], TWO), EDIT.option_id([4,6], TWO),
			EDIT.option_id([4], 0), EDIT.option_id([4], 1), EDIT.option_id([4], -1), EDIT.option_id([4], 8)]:
		if not check(not submit(invalid).ok and k.replay_record().commands.size() == n and decision().request_id == d.request_id
				and k._players[0].hand == own and int(k._players[0].weapon) == 4 and int(k._players[TWO].weapon) == 0,
				"invalid receipt cannot partially move branches: " + invalid):
			return false
	var receipt := String(local.selected().get("id", ""))
	if not check(receipt == EDIT.option_id([4,5], TWO), "the existing input model emits one grouped confirmation"):
		return false
	if not check(not k.submit(TWO,d.request_id,d.revision,receipt).ok and not k.submit(0,d.request_id,int(d.revision)-1,receipt).ok,
			"stale revision or wrong actor cannot exchange"):
		return false
	var event_count := k._events.size()
	host = Session.new()
	root.add_child(host)
	host._begin_live(k, M.EIGHT)
	var valid := host.local_choice(d.request_id, d.revision, receipt)
	var duplicate := host.local_choice(d.request_id, d.revision, receipt)
	host.free()
	host = null
	if not check(valid and not duplicate and k.replay_record().commands.size() == n + 1
			and k.replay_record().commands.back().option == receipt and decision().kind == "play"
			and projection(decision()).is_empty() and not submit(receipt).ok,
			"real MatchSession accepts once, resumes same play phase, and consumes the once-per-phase quota"):
		return false
	var self_player: Dictionary = k._players[0]
	var other: Dictionary = k._players[TWO]
	var moves := k._events.slice(event_count).filter(func(e: Dictionary) -> bool:
		return e.get("skill") == Diplomacy.DING and e.kind in ["skill_given","skill_taken"])
	return check(0 in self_player.hand and 1 in self_player.hand and not 5 in self_player.hand and self_player.weapon == -1
		and 4 in other.hand and 5 in other.hand and other.weapon == -1 and other.judgment.is_empty()
		and k._players[ONE].judgment[0].id == 6 and k.audit_zones().is_empty()
		and moves.size() == 2 and moves.all(func(e: Dictionary) -> bool: return e.amount == 2 and e.target == TWO),
		"equipment and judgment move into owner's hand together, hand plus equipped cost to target, untouched third seat") \
		and strict(roundtrip(), FORMS41)


func one_card_and_fallback() -> bool:
	if not natural(FORMS41, true):
		return false
	var d := decision()
	var spec := projection(d)
	var held := int(k._players[0].weapon)
	if not check(held >= 0 and spec.get("cards") == [held] and spec.get("targets") == [ONE]
			and spec.get("exact_by_target") == {ONE:1} and not submit(EDIT.option_id([held], TWO)).ok,
			"with no hand and one equipped card, unaffordable two-card target is not offered"):
		return false
	var fallback: Array = d.options.filter(func(o: Dictionary) -> bool: return o.get("skill") == Diplomacy.DING)
	var plan := AI.pick(k.view_for(0))
	if plan.get("skill") != Diplomacy.DING:
		plan = fallback[0] if fallback.size() == 1 else {}
	return check(not plan.is_empty() and plan.id == EDIT.option_id([held], ONE) and submit(plan.id).ok
		and held in k._players[ONE].hand and 6 in k._players[0].hand and k._players[ONE].judgment.is_empty()
		and int(k._players[TWO].weapon) == 0 and k._players[TWO].judgment[0].id == 1 and k.audit_zones().is_empty(),
		"one exact material (equipment only) settles through the legal AI fallback; more expensive seat stays untouched") \
		and strict(roundtrip(), FORMS41)
