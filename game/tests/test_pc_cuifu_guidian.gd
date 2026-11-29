extends "res://tests/test_pc_cuifu_caiqiu.gd"
## Seeded real end-phase through native 1477 → nested 1475 → compulsory 1477.

const Select := preload("res://presentation/original_pc/table/select_string_dialog.gd")


func _reach_lower(source: K) -> bool:
	if not _choose(source, "cx_dress"): return false
	var initial := _advance_to_caiqiu(source)
	if initial.is_empty(): return false
	var ids: Array[int] = []
	for op: Dictionary in initial.options:
		if op.action == "cx_keep" and ids.size() < 7: ids.append(int(op.card))
	if ids.size() != 7 or not source.submit(0, initial.request_id, initial.revision, MaterialEdit.option_id(ids, -1)).ok:
		return false
	for _i in 110:
		var seat := source.waiting_seat()
		if seat < 0: break
		var view := source.view_for(seat)
		var decision: Dictionary = view.decision
		if seat == 0 and Rules.is_guidian_stat(decision) and decision.stage == "lower": return true
		var legal: Array = decision.options.filter(func(op: Dictionary) -> bool:
			return op.action in ["end", "pass", "discard"])
		var op: Dictionary = legal[0] if not legal.is_empty() else Ai.pick(view)
		if op.is_empty() or not source.submit(seat, decision.request_id, decision.revision, op.id).ok: return false
	return false


func _window(seconds: int) -> Select:
	kernel = _initial()
	if not ck(kernel != null and _reach_lower(kernel), "seeded round reaches natural 桂殿 at the end phase"): return null
	submitted = 0
	table = Hud.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game = Session.new()
	root.add_child(game)
	game.local_pc_play_seconds = seconds
	table.choice_requested.connect(submit)
	game.changed.connect(table.apply_view)
	game._begin_live(kernel, Army.EIGHT)
	await frames(3)
	var panel: Select = table._cuifu_dress._guidian
	if not ck(panel != null and panel.is_visible_in_tree() and panel._buttons.size() == 4 and panel._cancel.visible
			and panel._buttons[2].accessibility_name == "手牌上限" and panel._buttons[0].size == Vector2(300, 72)
			and panel._buttons[1].position - panel._buttons[0].position == Vector2(340, 0)
			and panel._buttons[2].position - panel._buttons[0].position == Vector2(0, 72)
			and panel._clock.visible and not table._self_timebar.visible and table._flow.get_child_count() == 0,
			"1477 TYPE_SELECT two rows with only one dialog clock and Cancel"): return null
	return panel


func _transition_test() -> bool:
	var panel := await _window(60)
	if panel == null: return false
	var before := Rules.stat(kernel, 0, 2)
	await shot("01-guidian-lower")
	await click(panel._buttons[2])
	var d: Dictionary = kernel.view_for(0).decision
	var picker: Picker = table._cuifu_dress._caiqiu
	if not ck(accepted and submitted == 1 and Rules.stat(kernel, 0, 2) == before - 1 and not panel.visible
			and Rules.is_caiqiu_pick(d) and d.effect == Rules.GUI and picker.is_visible_in_tree()
			and picker._clock.visible and not table._self_timebar.visible and kernel.view_for(1).decision.is_empty(),
			"one stat click spends hand limit and opens only the private nested 1475"): return false
	var order: Array[int] = picker._order.duplicate()
	var before_nested := kernel.fingerprint()
	await click(picker._tiles[order[0]])
	await create_timer(0.31).timeout
	await click(picker._tiles[order[1]])
	await create_timer(0.31).timeout
	if not ck(kernel.fingerprint() == before_nested and submitted == 1,
			"nested draft stays local"): return false
	await shot("02-guidian-nested-caiqiu")
	await click(picker._confirm)
	d = kernel.view_for(0).decision
	if not ck(accepted and submitted == 2 and not picker.visible and panel.is_visible_in_tree()
			and d.stage == "raise" and d.effect == Rules.GUI and not panel._cancel.visible
			and panel._hint.text.ends_with("+1") and kernel.view_for(1).players[0].get("faceup_hand", []).any(
				func(face: Dictionary) -> bool: return int(face.id) == order[1]),
			"nested two-card gain reveals hand and opens mandatory non-cancellable +1"): return false
	await shot("03-guidian-raise")
	await click(panel._buttons[2])
	if not ck(accepted and submitted == 3 and not panel.visible and Rules.stat(kernel, 0, 2) == before
			and Replay.validate_replay(kernel.replay_record()).ok, "mandatory correction and new accepted-command replay"): return false
	await _finish_window()
	return true


func _lower_decline(timeout: bool) -> bool:
	var panel := await _window(2 if timeout else 60)
	if panel == null: return false
	var before := Rules.stat(kernel, 0, 2)
	var d: Dictionary = kernel.view_for(0).decision
	var expected: String = d.options.filter(func(op: Dictionary) -> bool: return op.action == "pass")[0].id
	if timeout: await create_timer(2.12).timeout
	else: await click(panel._cancel)
	var replies: Array = kernel.replay_record().commands.filter(func(cmd: Dictionary) -> bool:
		return int(cmd.actor) == 0 and int(cmd.request_id) == int(d.request_id) and int(cmd.revision) == int(d.revision))
	if not ck(not panel.visible and (table._cuifu_dress._caiqiu == null or not table._cuifu_dress._caiqiu.visible)
			and Rules.stat(kernel, 0, 2) == before and replies.size() == 1
			and replies[0].option == expected and submitted == (0 if timeout else 1),
			"Cancel or timeout is one decline with no stat change or nested view"): return false
	await _finish_window()
	return true


func run() -> void:
	create_timer(45).timeout.connect(func() -> void: ck(false, "1477 suite timeout"))
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture_dir = arg.trim_prefix("--capture-dir=")
	if not ck("--isolated-prefs" in args and capture_dir.is_absolute_path()
			and DisplayServer.get_name() == "Windows", "isolated Windows window and capture path"): return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	DisplayServer.window_set_size(Vector2i(1334, 750))
	Engine.max_fps = 60
	Pref.live().choose_motion("full")
	await frames()
	if not ck(root.size == Vector2i(1334, 750), "1334×750 viewport"): return
	if not await _transition_test(): return
	if not await _lower_decline(false): return
	if not await _lower_decline(true): return
	print("PC_CUIFU_GUIDIAN_1477_PASS")
	quit()
