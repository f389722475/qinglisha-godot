extends "res://tests/test_pc_tingwei_window.gd"
## Live production Window/MatchSession with normal pointer input. The fixture
## supplies only the original eight-player roster/deck, never game receipts.
const Bique := preload("res://rules/pc_native_mougong_commitment_rules.gd")
var published: Array[Dictionary] = []


func _new_match() -> bool:
	var heroes := [909,715,3,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	var faces := {0: "sha", 1: "tao", 2: "tao", 3: "shunshou", 4: "sha"}
	for i in 150:
		deck.append(["spade" if i == 4 else "heart", i % 13 + 1, String(faces.get(i, "shan"))])
	k = K.new()
	return check(k.start_military_hero_batch(82, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1),
		"real native military-8 starts")


func _setup_live() -> void:
	table = Scene.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	session = Session.new()
	session.local_pc_play_seconds = 90
	root.add_child(session)
	session.changed.connect(table.apply_view)
	session.changed.connect(func(view: Dictionary) -> void:
		published.append({"stage":view.decision.get("stage",""), "request":view.decision.get("request_id",-1)}))
	session.presentation_events.connect(func(batch: Array[Dictionary], view: Dictionary) -> void:
		table.show_battle_events(batch, bool(view.fast)))
	table.choice_requested.connect(func(req: int, rev: int, wire: String) -> void:
		replies.append(wire)
		if not session.local_choice(req,rev,wire):
			rejected.append(wire))
	session._begin_live(k,M.EIGHT)
	await settle(8)


func _skill_button() -> Control:
	var binds: Array = table._view.players[0].native_skill_buttons
	for index in binds.size():
		if binds[index].spell == 1633:
			return table._standard_skills[index]
	return null


func _confirm() -> Button:
	return table._flow.get_node_or_null("ConfirmAction") as Button


func _tablet() -> void:
	if not _new_match():
		return
	await _setup_live()
	var before := k.fingerprint()
	var skill := _skill_button()
	if not await mouse(skill):
		await end_window()
		return
	check(table._skill_input.mode == "portrait" and table._skill_input.spell == 1633
		and replies.is_empty() and _confirm() != null and _confirm().disabled, "touch 1633 only arms portrait mode")
	await mouse(table._layout_seats[1].face_hit)
	check(table._skill_input.seat == 1 and replies.is_empty() and k.fingerprint() == before,
		"real portrait choice is cancellable local draft")
	await mouse(table._flow.get_node_or_null("SkillCancel"))
	check(table._skill_input.mode.is_empty() and replies.is_empty() and k.fingerprint() == before, "target cancellation does not use the skill")
	await mouse(skill)
	await mouse(table._layout_seats[1].face_hit)
	await frame("01-local-portrait-draft")
	if not await mouse(_confirm()):
		await end_window()
		return
	var d := decision()
	var board = table._zone_picker
	if not check(d.get("pc_bique_view", false) and replies.size() == 1 and is_instance_valid(board) and board.visible,
		"accepted real portrait confirmation mounts the private display"):
		await end_window()
		return
	var read_hash := k.fingerprint()
	var read_id := int(d.request_id)
	var read_deadline := session._clock_end
	var read_duration := session._clock_duration
	var readonly_first = board.find_child("ZoneFace_4", true, false)
	check(board._groups.size() == 1 and board._groups[0].index == 0 and board._groups[0].tiles.size() == 4
		and board._title.texture.resource_path.ends_with("/hero_skill_titles/1633.png") and board._title.size==Vector2(70,34)
		and k.view_for(1).decision.is_empty() and k.view_for(2).decision.is_empty(),
		"only true four card faces in original hand row/title, no peer DTO")
	check(readonly_first != null and readonly_first._caption.begins_with("♠") and readonly_first.disabled
		and readonly_first.mouse_filter == Control.MOUSE_FILTER_IGNORE and readonly_first._hand_red_tags.is_empty()
		and table._flow.get_child_count() == 0 and not table._self_timebar.visible and board._caption.text.is_empty(),
		"printed spade is read-only, not borrowed Hongyan, menu, visible timer or edit")
	await frame("02-native-private-read")
	if readonly_first != null:
		await mouse(readonly_first)
	check(k.fingerprint() == read_hash and replies.size() == 1 and readonly_first != null and not readonly_first.selected
		and session._clock_end == read_deadline and read_duration == 4000,
		"pointer on revealed card changes neither hand/UI selection nor local 4-second command deadline")
	var now := Time.get_ticks_msec()
	var limit := now + 6200
	while decision().get("stage") == "bq_view" and Time.get_ticks_msec() < limit:
		await process_frame
	await settle(5)
	var gift := decision()
	var trace: Array = k.replay_record().commands
	print("PC_082_BIQUE_WINDOW_READ_EXIT ", JSON.stringify({"stage":gift.get("stage",""), "gift_request":gift.get("request_id",-1),
		"read_request":read_id, "mouse_replies":replies, "commands":trace.map(func(c:Dictionary)->String:return c.option),
		"relative_to_deadline_ms":Time.get_ticks_msec()-read_deadline, "zone_visible":board.visible,
		"remaining_groups":board._groups.size()}))
	if not check(gift.get("stage") == "bq_give" and gift.request_id != read_id and replies.size() == 1
		and trace.size() == 2 and String(trace[-1].option).begins_with(Bique.VIEW_DONE)
		and Time.get_ticks_msec() >= read_deadline and not board.visible and board._groups.is_empty(),
		"automatic authority advance after four seconds clears viewer faces without a pointer receipt"):
		await end_window()
		return
	check(published.any(func(row:Dictionary) -> bool: return row.stage == "bq_view")
		and published.any(func(row:Dictionary) -> bool: return row.stage == "bq_give")
		and not gift.has("private_read"), "new gift publication has no stale opponent cards")
	var ui_hash := k.fingerprint()
	await mouse(table._row.get_node_or_null("Hand_0"))
	check(table._skill_input.picked.is_empty() and replies.size() == 1, "same-name own Sha cannot be donated")
	for card in [1,2,3]:
		await mouse(table._row.get_node_or_null("Hand_%d" % card))
	await mouse(table._row.get_node_or_null("Hand_2"))
	check(table._skill_input.picked == [1,3] and k.fingerprint() == ui_hash and replies.size() == 1, "real hand toggles/removes in local draft")
	await mouse(table._row.get_node_or_null("Hand_2"))
	check(table._skill_input.picked == [1,3,2] and not _confirm().disabled
		and k.view_for(0).hand.size()==6 and k.view_for(1).hand.size()==4,
		"three selected cards are still in the original hands before OK")
	await frame("03-batch-gift-draft")
	await mouse(_confirm())
	check(replies.size() == 2 and decision().get("pc_bique_adjust", false)
		and k.view_for(0).hand.size()==3 and k.view_for(1).hand.size()==7, "one true OK moves all three cards")
	check(table._prompt.text == "你是否将手牌数调整至2张" and table._flow.has_node("BiQueAdjustCancel"),
		"independent native confirm/decline counts two donated names")
	await frame("04-adjust-two-names")
	await mouse(_confirm())
	if check(decision().get("pc_bique_material") == "trim" and _confirm().disabled
		and not table._flow.has_node("SkillCancel"), "mandatory trim has no cancel and requires one owned hand card"):
		await mouse(table._row.get_node_or_null("Hand_0"))
		check(replies.size() == 3 and k.view_for(0).hand.size() == 3 and not _confirm().disabled,
			"trim draft only changes the UI, no early discard")
		await frame("05-exact-own-trim")
		await mouse(_confirm())
	check(replies.size() == 4 and rejected.is_empty() and decision().kind == "play"
		and k.view_for(0).hand.size() == 2 and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok,
		"one final commit returns to play and replays all five authoritative commands")
	await frame("06-closed-return")
	await end_window()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			out = arg.trim_prefix("--capture-dir=")
	if not check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and out.is_absolute_path() and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),
		"isolated Window capture only"):
		quit(2)
		return
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("voice", 0)
	await _tablet()
	if not errors:
		print("PC_082_BIQUE_NATIVE_WINDOW_PASS")
	quit(1 if errors else 0)
