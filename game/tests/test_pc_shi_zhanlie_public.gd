extends "res://tests/test_pc_shi_zhanlie.gd"
## Real 1334×750 Windows table. No mutation of the live fixture's marks.
const Buff := preload("res://presentation/original_pc/hud/divine_mark_area.gd")
const REMOTE := 1


func _until_play(seat: int) -> bool:
	for _i in 150:
		var d := decision()
		if d.get("kind") == "play" and int(d.actor) == seat: return true
		if d.is_empty(): return false
		var next := option("end" if d.kind == "play" else "pass")
		if next.is_empty(): next = AI.pick(k.view_for(int(d.actor)))
		if not submit(next): return false
	return false


func _refresh_actual_view() -> void:
	session._publish()
	session._timer.stop()
	await settle()


func _words(mark: Buff) -> PackedStringArray:
	var list := PackedStringArray()
	for label: Label in mark._labels:
		if label.visible: list.append(label.text)
	return list


func _has_text(mark: Buff, expected: Array[String], height: float) -> bool:
	if not mark.visible or _words(mark) != PackedStringArray(expected): return false
	if mark.size != Vector2(148, height) or mark.position + Vector2(0, height) != Vector2(26, 156.5): return false
	if not mark.texture.resource_path.ends_with("game_buff_bg9.png"): return false
	for i in expected.size():
		var label := mark._labels[i]
		if label.position != Vector2(4, height - 35 - 30 * i): return false
		if (label.get_theme_font_size("font_size") != 24 or label.get_theme_constant("outline_size") != 2
				or label.get_theme_color("font_color") != Color("#fff7ea")
				or mark._font.spacing_glyph != -5): return false
	return true


func _tap_above_mark(n: Control) -> void:
	var at := n.get_global_transform_with_canvas() * Vector2(64, 45)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(e, true)
	await settle()


func _change_counts() -> bool:
	if not ck(_start_817(REMOTE, NEW, false) and _until_play(0), "real turn-one military-eight entry"): return false
	await begin()
	var seat = table._layout_seats[REMOTE]
	var mark: Buff = seat.divine_marks
	if not ck(_has_text(mark, ["战烈 可获得1"], 40) and not table._layout_seats[0].divine_marks.visible
			and (table._zhan_charge == null or not table._zhan_charge.visible)
			and not k.view_for(0).players[REMOTE].has("hand"),
			"remote zero has only the available-amount row and no private cards or battery"): return false
	await photo("00-remote-before-sha")
	await click(mark)
	if not ck((table._face_actions == null or not table._face_actions.visible)
			and replies.is_empty(), "clicking bare public status opens no invented menu"): return false
	await _tap_above_mark(seat.face_hit)
	if not ck(table._face_actions != null and table._face_actions.visible,
			"same portrait outside the status still opens its action menu"): return false
	table._face_actions.hide()
	await settle()
	await click(hand(0))
	await click(mark)
	if not ck(table._target == REMOTE and not b("ConfirmAction").disabled and replies.is_empty(),
			"the same marked portrait hit selects a legal Sha target"): return false
	await click(b("ConfirmAction"))
	session._timer.stop()
	if not ck(accepted and decision().kind == "dodge" and int(decision().actor) == REMOTE
			and int(k.view_for(0).players[REMOTE].zhanlie.marks) == 0
			and submit(option("respond")), "legal Sha and Shan put the physical Sha into discard"): return false
	await _refresh_actual_view()
	if not ck(_has_text(mark, ["烈 1   ", "战烈 可获得0"], 70),
			"both real counts update and long title wraps above the held-row anchor"): return false
	await photo("01-remote-gained")
	var seq := int(k.view_for(0).events.back().seq)
	if not ck(submit(option("end")) and _until_play(REMOTE), "actual next player turn resets X but keeps the held mark"): return false
	await _refresh_actual_view()
	if not ck(_has_text(mark, ["烈 1   ", "战烈 可获得1"], 70),
			"new turn's quota does not change the accumulated count"): return false
	await photo("02-remote-next-turn")
	if not ck(submit(option("end")) and Dialog.stage(decision()) == "zhan_first"
			and submit(option("choose_peer", -1, 0)) and decision().kind == "dodge",
			"remote 817 really commits the virtual Sha, no grant from a fake event"): return false
	await _refresh_actual_view()
	var uses := _recent(seq, "use")
	if not ck(uses.size() == 1 and uses[0].actor == REMOTE and uses[0].virtual
			and _has_text(mark, ["战烈 可获得1"], 40)
			and not mark._labels[1].visible and Replay.validate_replay(k.replay_record()).ok,
			"mark consumption removes the old row and keeps its true quota, replay is valid"): return false
	await photo("03-remote-spent")
	await end_board()
	return true


func _death() -> bool:
	k = Kernel.new()
	var heroes := [9, 817, 11, 10, 14, 3, 4, 7].map(func(id: int) -> String: return Roster.key(id))
	var deck := [["club", 1, "sha"]]
	for i in range(1, 100): deck.append(["heart", i % 13 + 1, "shan"])
	if not ck(k.start_military_hero_batch(81758, heroes[0], Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck, "hp": [4,1,4,4,4,4,4,4],
	}, Roster.REVISION_B5_V1) and _until_play(0), "low-HP remote fixture without state injection"): return false
	await begin()
	var mark: Buff = table._layout_seats[REMOTE].divine_marks
	if not ck(mark.visible and not option("use", 0, REMOTE).is_empty(), "low-HP status visible before actual hit"): return false
	if not submit(option("use", 0, REMOTE)): return false
	for _i in 50:
		if not k.view_for(0).players[REMOTE].alive: break
		var decline := option("pass")
		if decline.is_empty(): break
		if not submit(decline): return false
	await _refresh_actual_view()
	if not ck(not k.view_for(0).players[REMOTE].alive and not k.view_for(0).players[REMOTE].has("zhanlie")
			and not mark.visible and Replay.validate_replay(k.replay_record()).ok,
			"real Sha and declined rescue remove the tag when the owner dies"): return false
	await photo("04-remote-dead")
	await end_board()
	return true


func _full_charge() -> bool:
	if not ck(_prime(6, REMOTE), "remote seat earns all six marks with physical Sha"): return false
	await begin()
	session._timer.stop()
	var mark: Buff = table._layout_seats[REMOTE].divine_marks
	if not ck(_has_text(mark, ["烈 6   ", "战烈 可获得1"], 70),
			"public quota is the rule's turn budget, not the unfilled battery capacity"): return false
	await photo("06-remote-full")
	await end_board()
	return true


func _local_and_projection() -> bool:
	if not ck(_fixture(5, NEW), "local old battery path fixture"): return false
	await begin()
	var mark: Buff = table._layout_seats[0].divine_marks
	if not ck(table._zhan_charge != null and table._zhan_charge.visible and not mark.visible,
			"own seat retains only the battery at the left of 战烈"): return false
	await photo("05-owner-keeps-battery")
	# Isolated ownership check; don't claim this mutation is a match replay.
	var p: Dictionary = k._players[0]
	p.v5_nonlocked_off = k._turn
	if not ck(k._has_skill(0, Attack.LIE, true) and k.view_for(1).players[0].has("zhanlie"),
			"temporary invalidation is not loss of the printed skill"): return false
	p.hero_severed = true
	if not ck(p.has("b4_lie_budget") and not k.view_for(1).players[0].has("zhanlie"),
			"stale counters don't project after loss of skill ownership"): return false
	await end_board()
	return true


func run() -> void:
	create_timer(120).timeout.connect(func() -> void: ck(false, "public mark test timeout"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750), "fixed PC 1334×750 viewport"): return
	Prefs.live().choose_skin(HERO, "")
	Prefs.live().choose_motion("off")
	if not await _change_counts(): return
	if not await _death(): return
	if not await _full_charge(): return
	if not await _local_and_projection(): return
	print("PC_SHI_ZHANLIE_PUBLIC_PASS")
	quit()
