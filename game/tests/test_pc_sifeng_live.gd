extends "res://tests/test_pc_sifeng_distribution.gd"
## Real tabletop, no request fabrication and no direct calls into drag logic.
const Scene := preload("res://presentation/original_pc/table/arena.tscn")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")

var table: Control
var session: Session
var replies: Array[String] = []
var rejects: Array[String] = []
var out := ""


func frame(name_at: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img.get_size() == Vector2i(1334,750) and img.save_png(out.path_join(name_at + ".png")) == OK,
		"Windows capture " + name_at)


func settle() -> void:
	for _frame in 5: await process_frame


func center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func motion(at: Vector2, buttons := 0) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	m.button_mask = buttons
	root.push_input(m, true)


func button(at: Vector2, down: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	click.pressed = down
	click.position = at
	click.global_position = at
	root.push_input(click, true)


func click(control: Control) -> void:
	if not check(is_instance_valid(control) and control.is_visible_in_tree(), "real click on visible control"):
		return
	var at := center(control)
	motion(at)
	button(at, true)
	button(at, false)
	await settle()


func drop(card: Control, at: Vector2, shot := "") -> void:
	var from := center(card)
	motion(from)
	button(from, true)
	motion(from.lerp(at, 0.48), MOUSE_BUTTON_MASK_LEFT)
	motion(at, MOUSE_BUTTON_MASK_LEFT)
	if not shot.is_empty(): await frame(shot)
	button(at, false)
	await create_timer(0.38).timeout


func point_at(lane: int, x: float) -> Vector2:
	var view = table._sifeng_dialog
	return view._tiles.get_global_transform_with_canvas() * Vector2(
		view._boxes[lane].position.x + x, view._boxes[lane].get_center().y)


func open_table() -> void:
	table = Scene.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	session = Session.new()
	session.local_pc_play_seconds = 80
	root.add_child(session)
	session.changed.connect(table.apply_view)
	table.choice_requested.connect(func(req: int, rev: int, wire: String) -> void:
		replies.append(wire)
		if not session.local_choice(req, rev, wire): rejects.append(wire)
		session._timer.stop())
	session._begin_live(k,M.EIGHT)
	session._timer.stop()
	await settle()


func run_windows() -> void:
	if not start(): return
	await open_table()
	var before := k.fingerprint()
	for at: int in [2,1,3]:
		await click(table._layout_seats[at].face_hit)
	if not check(replies.is_empty() and k.fingerprint() == before and table._skill_input.picked_seats == [2,1,3]
			and table._sifeng_dialog == null, "three true portrait clicks do not see or reserve any cards"):
		return
	await frame("01-sifeng-first-choose-three")
	await click(table._flow.get_node_or_null("ConfirmAction"))
	var dlg = table._sifeng_dialog
	if not check(dlg != null and dlg.visible and dlg._boxes.size() == 4 and dlg._lanes == [[34,35,36],[],[],[]]
			and dlg._confirm.disabled and dlg._clock.visible and not table._self_timebar.visible
			and dlg._tip.text == "请确认伺锋牌的放置顺序" and dlg._tip.position.y == 584.0
			and table._flow.get_child_count() == 0 and not decision().has("materials")
			and table._row.get_children().all(func(tile: Control) -> bool:
				return int(String(tile.name).trim_prefix("Hand_")) not in [34,35,36]),
			"three frozen seat-name wells, draft cards never appear as equipment in the real hand"):
		return
	await frame("02-sifeng-original-queue-art")
	var captured := k.fingerprint()
	var count := replies.size()
	var request: int = decision().request_id
	var deadline: int = session._clock_end
	await click(dlg._cards[36])
	check(dlg._lanes == [[34,35,36],[],[],[]], "plain tap doesn't assign")
	await drop(dlg._cards[36], point_at(2,110), "03-sifeng-dragging-true-spade")
	check(dlg._lanes == [[34,35],[ ],[36],[ ]] and dlg._confirm.disabled, "recipient sees a local physical draft only")
	await drop(dlg._cards[36], Vector2(15,40))
	check(dlg._lanes[2] == [36], "outside drop leaves queue unchanged")
	await drop(dlg._cards[36], point_at(0,18))
	check(dlg._lanes[0] == [34,35,36], "return to deck reinstates original order, not pointer order")
	await drop(dlg._cards[34], point_at(2,100))
	await drop(dlg._cards[35], point_at(1,120))
	await click(dlg._reset_button)
	check(dlg._lanes == [[34,35,36],[],[],[]] and dlg._confirm.disabled,
		"reset clears every recipient and restores real top order")
	await create_timer(0.38).timeout
	await drop(dlg._cards[34], point_at(2,120))
	await drop(dlg._cards[36], point_at(2,34))
	await drop(dlg._cards[35], point_at(1,123))
	check(dlg._lanes == [[],[35],[36,34],[]] and not dlg._confirm.disabled
		and replies.size() == count and k.fingerprint() == captured
		and decision().request_id == request and session._clock_end == deadline and rejects.is_empty(),
		"reversed recipient order and one empty named row, no state or deadline writes")
	await frame("04-sifeng-ready-reordered")
	await click(dlg._confirm)
	check(replies.size() == count + 1 and replies.back() == "pc_sifeng_distribute:2=35;1=36,34;3="
		and rejects.is_empty() and not dlg.visible and dlg._cards.is_empty()
		and Cao._queue(k,1,0) == [36,34] and stored(1,1).count == 2
		and not stored(1,1).has("faces") and k.audit_zones().is_empty() and Legacy.validate_replay(k.replay_record(),true).ok,
		"one accepted batch clears private draft and publishes counts; strict replay")
	await frame("05-sifeng-after-confirm")
	session.stop()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and out.is_absolute_path() and DisplayServer.get_name() == "Windows",
		"isolated native-resolution Windows test"):
		quit(2)
		return
	Prefs.live().choose_motion("full")
	await run_windows()
	print("PC_082_SIFENG_LIVE_PASS" if not errors else "PC_082_SIFENG_LIVE_FAIL")
	quit(int(errors != 0))
