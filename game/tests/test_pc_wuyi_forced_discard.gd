extends "res://tests/test_pc_wuyi_hand_area.gd"
const AI := preload("res://rules/identity_ai.gd")


func open_overflow() -> bool:
	return (through_three() and play("use", 2, 0) and qualified() and reach(0, Wu.ASK, "wu_fix")
		and check(k._native_079_skill_cast_rules() and decision().get("pc_wuyi_fix", false)
			and int(decision().amount) == 2 and k._players[0].hand.size() == 6
			and decision().pc_material_edit.cards == k._players[0].hand
			and not k.view_for(1).decision.has("pc_material_edit"),
			"next real Draw yields a private two-of-six discard offer"))


func committed(d: Dictionary, chosen: Array[int], prior: int) -> bool:
	var moves: Array = k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "discard" and e.get("reason") == Wu.WU and int(e.actor) == 0)
	return check(k._commands.size() == prior + 1 and k._commands.back().option == EDIT.option_id(chosen, -1)
		and k._players[0].hand.size() == 4 and decision().get("request_id") != d.request_id
		and decision().get("stage") != "wu_fix" and moves.size() == 2
		and moves.map(func(e: Dictionary) -> int: return int(e.shown.id)) == chosen
		and k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"one strict replay receipt discards the exact two physical cards, with no second WuYi request")


func run_rules() -> void:
	if not open_overflow(): return
	var d := decision()
	var ids: Array[int] = []
	ids.assign(d.pc_material_edit.cards)
	var prior: int = k._commands.size()
	check(not submit(d.options[0].id).ok and not submit(EDIT.option_id([ids[0]], -1)).ok
		and not submit(EDIT.option_id([ids[0],ids[0]], -1)).ok and not submit(EDIT.option_id([ids[0],-1], -1)).ok
		and not submit(EDIT.option_id([ids[0],ids[1],ids[2]], -1)).ok and not submit("pass").ok
		and k._commands.size() == prior and decision() == d,
		"single, duplicate, absent, excessive and cancel input never pay or advance the request")
	var auto := AI.pick(k.view_for(0))
	var checked := EDIT.checked_choice(d.pc_material_edit, auto.id)
	if check(not checked.is_empty() and submit(auto.id).ok, "autoplay uses the same legal batch protocol"):
		committed(d, checked.materials, prior)


func run_window() -> void:
	if not open_overflow(): return
	await begin_table()
	var d := decision()
	var ids: Array = d.pc_material_edit.cards
	var prior: int = k._commands.size()
	var ok := button("ConfirmAction")
	if not check(is_instance_valid(ok) and ok.disabled and button("SkillCancel") == null
			and table._prompt.text == "你已触发【武翊】，请弃置手牌至4张" and host.current_view().has("decision_clock"),
			"mandatory native hint, single disabled confirm, no Cancel, real shared clock"):
		await end_table()
		return
	await take_photo("01-wuyi-discard-open")
	await click(hand(int(ids[0])))
	check(button("ConfirmAction").disabled and sends == 0, "first hand click is a preview only")
	await click(hand(int(ids[1])))
	check(not button("ConfirmAction").disabled and sends == 0, "exact count arms confirm without a send")
	await click(hand(int(ids[0])))
	check(button("ConfirmAction").disabled and sends == 0, "picked material can be undone")
	await click(hand(int(ids[2])))
	await take_photo("02-wuyi-discard-ready")
	await click(button("ConfirmAction"))
	check(sends == 1 and accepted, "real button sends one accepted batch")
	committed(d, [int(ids[1]),int(ids[2])], prior)
	await take_photo("03-wuyi-discard-settled")
	await end_table()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty()
			or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750))),
			"isolated native-size WuYi discard test"):
		quit(2)
		return
	if capture.is_empty(): run_rules()
	else: await run_window()
	print("PC_WUYI_DISCARD_1673_PASS" if failures == 0 else "PC_WUYI_DISCARD_1673_FAIL")
	quit(int(failures > 0))
