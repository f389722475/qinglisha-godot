extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Natural #915 army-eight reproduction: distinct same-name IDs and both actual dialogs.
const Qiao := preload("res://rules/pc_native_shi_xiaoqiao_rules.gd")
const Text := preload("res://content/pc_hero_skill_text.gd")


func setup_qiao() -> bool:
	k = K.new()
	var heroes := [915, 299, 1, 3, 9, 10, 14, 19].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120: deck.append(["heart", id % 13 + 1, "shan"])
	return check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1)
		and reach(0, Qiao.ASK, "yin_peer"), "start normal roster and opening round trigger")


func find_skill_option(d: Dictionary, action: String, peer: int, id: int) -> Dictionary:
	for row: Dictionary in d.options:
		if row.action == action and int(row.target) == peer and int(row.get("spell_id", -1)) == id:
			return row
	return {}


func old_replay(path: String) -> void:
	var hash := FileAccess.get_sha256(path)
	var expected := "4cc79bda73fc603550159799b80a542e9e5a0224de21ad3ba324c382c5b5d00d" if path.ends_with("cast.json") \
		else "228ec51f6f93d1be98998595b6d3dedeae66f5c1d99f1af24305f591f41858a2"
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var strict := REPLAY.validate_replay(old, true) if old is Dictionary else {"ok": false}
	check(hash == expected and strict.ok, "pre-081 byte-exact %s replay %s" % [path.get_file(), strict.get("reason", "")])


func rules() -> void:
	if not setup_qiao(): return
	check(decision().pc_xiaoqiao_stage == "peer" and decision().pc_reply_clock, "Yin Hui portrait reply has its own source clock")
	if not play("choose_peer", -1, 1): return
	var d := decision()
	var learn := find_skill_option(d, "learn_spell", 1, 699)
	if not check(d.pc_xiaoqiao_stage == "gain" and not learn.is_empty() and offer("pass").is_empty()
		and not submit(String(learn.id).trim_suffix("699") + "31").ok and k.view_for(2).decision.is_empty(),
		"one specific skill ID from fixed actor, no same-name substitution, no cancel, private"):
		return
	if not (submit(learn.id).ok and reach(0, "play") and play(Qiao.PLAY)): return
	d = decision()
	var n: int = k.replay_record().commands.size()
	var pay := find_skill_option(d, "drop_spell", 2, 699)
	var hand_count: int = k._players[2].hand.size()
	if not check(d.pc_xiaoqiao_stage == "lose" and d.pc_play_clock and not pay.is_empty()
		and not find_skill_option(d, "drop_spell", 2, 1647).is_empty()
		and not find_skill_option(d, "drop_spell", 2, 1648).is_empty()
		and find_skill_option(d, "drop_spell", 3, 699).is_empty()
		and not submit(String(pay.id).replace(":-1:2:", ":-1:3:")).ok
		and not submit(String(pay.id).trim_suffix("699") + "31").ok
		and k.replay_record().commands.size() == n, "all own current IDs eligible at only same-name target with no forged seat/ID"):
		return
	check(submit(pay.id).ok and k.replay_record().commands.size() == n + 1 and k._players[2].hand.size() == hand_count + 2
		and not k._has_skill(0, "jie_rende", true) and k._has_skill(2, "rende", true)
		and k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"single exact-ID action resolves and strictly replays with no extra target receipt")


func dlg_node(path: String) -> Control:
	return table._xiaoqiao.get_node_or_null(path) as Control


func select_skill(id: int) -> Control:
	return table._xiaoqiao._cards.get(id) as Control


func wait_entrance() -> void:
	await create_timer(0.76).timeout
	await process_frame


func live() -> void:
	if not setup_qiao(): return
	await begin_table()
	var trigger := host._clock_end
	await click(table._layout_seats[1].face_hit)
	check(sends == 0 and not button("ConfirmAction").disabled, "actual Yin Hui portrait first selects, not submits")
	await click(button("ConfirmAction"))
	await wait_entrance()
	var gain_clock := host._clock_end
	var gain_dialog: Control = table._xiaoqiao
	if not check(gain_dialog != null and gain_dialog.is_visible_in_tree() and sends == 1 and gain_clock > trigger
		and table._self_timebar.visible == false and not table._prompt.visible
		and dlg_node("YinHuiBody/YinHuiCancel") == null and dlg_node("YinHuiBody/YinHuiConfirm").disabled
		and dlg_node("YinHuiBody/YinHuiTips").text == "请获得1个界刘备的武将技能"
		and select_skill(699) != null and select_skill(31) == null
		and select_skill(699).get_node("SkillDescription").get_parsed_text() == Text.DESCRIPTIONS[699],
		"real original gain dialog with correct source, single clock, exact ID and empty confirm disabled"):
		await end_table()
		return
	var title: Node2D = gain_dialog.get_node_or_null("YinHuiBody/Native_ui_hy")
	var wallpaper: Node2D = gain_dialog.get_node_or_null("YinHuiBody/Native_ui_jm")
	check(title != null and title.duration == 0.0 and wallpaper != null and wallpaper._pages.size() == 2,
		"real title loop2 pose and doubly paged authored background rendered")
	var desc: RichTextLabel = select_skill(699).get_node("SkillDescription")
	var wheel := InputEventMouseButton.new()
	wheel.position = desc.get_global_rect().get_center()
	wheel.global_position = wheel.position
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel, true)
	var wheel_up := wheel.duplicate() as InputEventMouseButton
	wheel_up.pressed = false
	root.push_input(wheel_up, true)
	await process_frame
	check(desc.get_v_scroll_bar().modulate.a == 0.0 and desc.get_v_scroll_bar().value > 0.0
		and gain_dialog._selected == 0 and sends == 1,
		"original invisible description scrollbar still scrolls a real mouse wheel without selecting or submitting")
	await take_photo("01-1648-gain-empty")
	table._cancel_selection()
	check(gain_dialog.visible and sends == 1 and host._clock_end == gain_clock, "forced gain refuses Escape/cancel")
	await click(select_skill(32))
	await click(select_skill(699))
	await wait_entrance()
	check(sends == 1 and gain_dialog._selected == 699 and not dlg_node("YinHuiBody/YinHuiConfirm").disabled
		and host._clock_end == gain_clock and gain_dialog._selection != null and gain_dialog._selection.duration == 0.0,
		"replace selection by ID and real xz ends in the pinned static outline without a receipt")
	await take_photo("02-1648-gain-selected-699")
	await click(dlg_node("YinHuiBody/YinHuiConfirm"))
	check(sends == 2 and accepted and k._players[0].get("b9_yin_skill") == 699 and not gain_dialog.visible,
		"actual confirm learns exactly 699 and closes dialog")
	if not reach(0, "play"):
		await end_table()
		return
	await publish()
	var ply_clock := host._clock_end
	var skill: Control = null
	for node: Button in table._standard_skills:
		if node.text == "合韵": skill = node
	await click(skill)
	print("HEYUN_WINDOW ", {"stage": decision().get("pc_xiaoqiao_stage"), "replies": sends,
		"deadline": host._clock_end, "play_deadline": ply_clock, "seat2_disabled": table._layout_seats[2].disabled,
		"seat3_disabled": table._layout_seats[3].disabled, "prompt": table._prompt.visible})
	if not check(decision().get("pc_xiaoqiao_stage") == "lose" and sends == 3 and host._clock_end == ply_clock
		and not table._layout_seats[2].disabled and table._layout_seats[3].disabled and table._prompt.visible
		and table._prompt.text == "你可以发动合韵，失去1个技能，令1名与你有相同技能的角色执行增益",
		"active skill enters original portrait mode on same play deadline; ineligible seat is disabled"):
		await end_table()
		return
	var hand_count: int = k._players[2].hand.size()
	var request: int = decision().request_id
	await click(table._layout_seats[2].face_hit)
	await take_photo("03-1647-matches-own-699-to-peer-31")
	await click(button("ConfirmAction"))
	await wait_entrance()
	if not check(table._xiaoqiao == gain_dialog and gain_dialog.visible and table._self_timebar.visible == false
		and sends == 3 and k._players[2].hand.size() == hand_count and Qiao._used_he(k) == 0
		and host._clock_end == ply_clock and decision().request_id == request
		and select_skill(1647) != null and select_skill(1648) != null and select_skill(699) != null
		and dlg_node("YinHuiBody/YinHuiTips").text == "请选择你要失去的一个技能",
		"shared real loss dialog, own three choices, stage transition uses no wire or renewed clock"):
		await end_table()
		return
	await click(select_skill(699))
	await take_photo("04-1647-lose-selected-699")
	await click(dlg_node("YinHuiBody/YinHuiCancel"))
	check(not gain_dialog.visible and table._self_timebar.visible and sends == 3
		and host._clock_end == ply_clock and decision().request_id == request and k._players[0].get("b9_yin_skill") == 699,
		"loss cancel returns to same portrait choice/clock; only draft selection discarded")
	await take_photo("05-1647-returned-portrait-same-clock")
	await click(button("ConfirmAction"))
	await wait_entrance()
	await click(select_skill(699))
	await click(dlg_node("YinHuiBody/YinHuiConfirm"))
	check(sends == 4 and accepted and not gain_dialog.visible and k._players[2].hand.size() == hand_count + 2
		and not k._has_skill(0, "jie_rende", true) and k._has_skill(2, "rende", true)
		and Qiao._used_he(k) == 1 and host._clock_end == ply_clock
		and REPLAY.validate_replay(k.replay_record(), true).ok and k.audit_zones().is_empty(),
		"single real confirmation spends precisely #699, draw two, old #31 untouched, no stray phase clock")
	await take_photo("06-1647-confirmed")
	await end_table()


func live_reply_timeout() -> void:
	if not setup_qiao(): return
	await begin_table()
	# Still use the live Session timer: only the room duration is shortened for this fixture.
	host.local_pc_play_seconds = 3
	await click(table._layout_seats[1].face_hit)
	await click(button("ConfirmAction"))
	var reply_end := host._clock_end
	var receipts: int = k.replay_record().commands.size()
	host._schedule()
	await wait_entrance()
	var pane: Control = table._xiaoqiao
	check(pane.visible and pane._glow_started and pane.get_node_or_null("YinHuiBody/Native_effect_glow") != null
		and pane._clock_layer.visible and pane._marker != null and sends == 1,
		"source countdown glow and moving end marker are live under five seconds")
	await take_photo("07-1648-native-countdown-glow")
	while Time.get_ticks_msec() < reply_end + 100:
		await process_frame
	print("YINHUI_REPLY_TIMER ", {"deadline": reply_end, "now": Time.get_ticks_msec(),
		"visible": pane.visible, "receipts": k.replay_record().commands.size() - receipts,
		"sends": sends, "skill": k._players[0].get("b9_yin_skill", 0)})
	check(not pane.visible and k.replay_record().commands.size() == receipts + 1 and sends == 1
		and int(k._players[0].get("b9_yin_skill", 0)) in [32, 699]
		and REPLAY.validate_replay(k.replay_record(), true).ok,
		"live reply expiration performs one allowed local-room fallback, closes modal, no second UI submit")
	await end_table()


func _run() -> void:
	var old := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--old-inputs="): old = arg.trim_prefix("--old-inputs=")
		elif arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not old.is_empty():
		old_replay(old.path_join("080-xiaoqiao-cast.json"))
		old_replay(old.path_join("080-xiaoqiao-return.json"))
	rules()
	if failures == 0 and not capture.is_empty() and DisplayServer.get_name() == "Windows":
		DirAccess.make_dir_recursive_absolute(capture)
		await live()
		if failures == 0: await live_reply_timeout()
	print("PC_SHI_YINHUI_HEYUN_1647_1648_", "PASS" if failures == 0 else "FAIL")
	quit(int(failures != 0))
