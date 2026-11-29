extends "res://tests/test_pc_cuifu_dialog.gd"
## Real starting 1476 and 1475 decisions on the source-style 1334×750 table.
const Picker := preload("res://presentation/original_pc/table/cuifu_caiqiu.gd")
const Pref := preload("res://application/client_preferences.gd")
const Replay := preload("res://rules/replay_codec.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")


func _initial() -> K:
	var source := K.new()
	var heroes := [860, 9, 10, 5, 13, 7, 11, 16].map(func(id: int) -> String: return R.key(id))
	if not source.start_military_hero_batch(278, heroes[0], Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": heroes,
	}, R.REVISION_B5_V1): return null
	for _i in 75:
		var seat := source.waiting_seat()
		if seat < 0: return null
		var v := source.view_for(seat)
		var d: Dictionary = v.decision
		if seat == 0 and d.kind == Rules.ASK and d.options[0].action == "cx_dress":
			return source
		var op := Ai.pick(v)
		if op.is_empty() or not source.submit(seat, d.request_id, d.revision, op.id).ok: return null
	return null


func _advance_to_caiqiu(source: K) -> Dictionary:
	for _i in 75:
		var seat := source.waiting_seat()
		if seat < 0: break
		var v := source.view_for(seat)
		var d: Dictionary = v.decision
		if seat == 0 and Rules.is_caiqiu_pick(d): return d
		var op := Ai.pick(v)
		if op.is_empty() or not source.submit(seat, d.request_id, d.revision, op.id).ok: break
	return {}


func _choose(source: K, action: String, id := -1) -> bool:
	var d: Dictionary = source.view_for(0).decision
	for op: Dictionary in d.options:
		if op.action == action and (id < 0 or int(op.card) == id):
			return source.submit(0, d.request_id, d.revision, op.id).ok
	return false


func _real_window(seconds: int) -> Picker:
	kernel = _initial()
	if not ck(kernel != null, "seeded rules reach 袭裳"): return null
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
	await click(table._cuifu_dress.buttons[0])
	await click(table._cuifu_dress.buttons[0])
	var d := _advance_to_caiqiu(kernel)
	if not ck(accepted and submitted == 1 and not d.is_empty()
			and kernel.view_for(1).decision.is_empty(), "one 袭裳 commit enters private 裁裘"): return null
	game._publish()
	await frames(3)
	var panel: Picker = table._cuifu_dress._caiqiu
	if not ck(panel != null and panel.is_visible_in_tree() and not table._cuifu_dress._canvas.visible
			and table._flow.get_child_count() == 0 and panel._confirm.disabled,
			"own two-row dialog replaces generic command buttons"): return null
	if not ck(panel._order.size() == 8 and panel._tiles.size() == 8 and panel._title.size == Vector2(105, 47)
			and panel._clock.deadline_ms == int(game.current_view().decision_clock.deadline_ms)
			and panel._clock.is_visible_in_tree() and not table._self_timebar.visible
			and is_equal_approx(panel._clock.scale.x, 0.8),
			"8 private faces, distinct original title, exactly one modal countdown"): return null
	return panel


func _drag_in_tile(tile: Control) -> void:
	var at := tile.get_global_transform_with_canvas() * (tile.size * 0.5)
	for i in 3:
		if i == 1:
			var m := InputEventMouseMotion.new()
			m.position = at + Vector2(20, 0)
			m.global_position = m.position
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(m, true)
		else:
			var e := InputEventMouseButton.new()
			e.position = at if i == 0 else at + Vector2(20, 0)
			e.global_position = e.position
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = i == 0
			e.button_mask = MOUSE_BUTTON_MASK_LEFT if e.pressed else 0
			root.push_input(e, true)
	await frames(3)


func _finish_window() -> void:
	game.stop()
	game.queue_free()
	table.queue_free()
	await frames(3)


func _check_against_legacy(ids: Array[int]) -> bool:
	var legacy := _initial()
	if not ck(legacy != null and _choose(legacy, "cx_dress")
			and not _advance_to_caiqiu(legacy).is_empty(), "separate legacy accepted-list baseline"): return false
	for id in ids:
		if not ck(_choose(legacy, "cx_keep", id), "old staged command still valid"): return false
	if not ck(_choose(legacy, "cx_done"), "old finish command still valid"): return false
	return ck(legacy._players == kernel._players and legacy._deck == kernel._deck
		and legacy._discard == kernel._discard and legacy.view_for(0).events == kernel.view_for(0).events
		and Replay.validate_replay(legacy.replay_record()).ok and Replay.validate_replay(kernel.replay_record()).ok,
		"identical physical cards/public events, both new and old replay records round-trip")


func _commit_test() -> bool:
	var panel := await _real_window(60)
	if panel == null: return false
	var before := kernel.fingerprint()
	var a := panel._order[0]
	var b := panel._order[1]
	var c := panel._order[2]
	var pitch: Vector2 = panel._tiles[b].position - panel._tiles[a].position
	var deadline: int = panel._clock.deadline_ms
	if not ck(pitch == Vector2(146, 0) and panel._tiles[a].size == Vector2(136, 182)
			and panel._band.size.x == 1334 and panel._cancel.get_rect().get_center().x -
			panel._confirm.get_rect().get_center().x == 200, "original 146 pitch, 136×182 face, +200 cancel"): return false
	await shot("01-caiqiu-open")
	await _drag_in_tile(panel._tiles[a])
	if not ck(panel._draft.is_empty() and panel._confirm.disabled, "drag does not move a 裁裘 tile"): return false
	await click(panel._tiles[a])
	await create_timer(0.32).timeout
	await click(panel._tiles[b])
	await create_timer(0.32).timeout
	await click(panel._tiles[a])
	await create_timer(0.32).timeout
	await click(panel._tiles[c])
	await create_timer(0.32).timeout
	if not ck(panel._draft == [b, c] and panel._tiles[a].position.y + 192.0 == panel._tiles[b].position.y
			and panel._tiles[b].position.x < panel._tiles[c].position.x and not panel._confirm.disabled
			and kernel.fingerprint() == before and panel._clock.deadline_ms == deadline and submitted == 1,
			"tap toggles rows, deselection restores top order; draft neither spends nor resets the clock"): return false
	await shot("02-caiqiu-picked")
	var d: Dictionary = kernel.view_for(0).decision
	var repeat: Array[int] = [b, b]
	var foreign: Array[int] = [999]
	if not ck(not kernel.submit(0, d.request_id, d.revision, MaterialEdit.option_id(repeat, -1)).ok
			and not kernel.submit(0, d.request_id, d.revision, MaterialEdit.option_id(foreign, -1)).ok
			and kernel.fingerprint() == before, "bad drafts change no authoritative state"): return false
	await click(panel._confirm)
	var ids: Array[int] = [c, b]
	if not ck(accepted and submitted == 2 and not panel.visible
			and kernel.replay_record().commands.back().option == MaterialEdit.option_id(ids, -1),
			"one confirmation sends obtained row right-to-left and dismisses the modal"): return false
	if not _check_against_legacy(ids): return false
	await _finish_window()
	return true


func _decline_test(timeout: bool) -> bool:
	var panel := await _real_window(2 if timeout else 60)
	if panel == null: return false
	await click(panel._tiles[panel._order[0]])
	if timeout: await create_timer(2.1).timeout
	else: await click(panel._cancel)
	if not ck(not panel.visible and kernel.replay_record().commands.back().option.begins_with("cx_done:")
			and submitted == (1 if timeout else 2), "timeout or Cancel submits empty, not the draft"): return false
	if not _check_against_legacy([]): return false
	await _finish_window()
	return true


func run() -> void:
	create_timer(45).timeout.connect(func() -> void: ck(false, "1475 suite timeout"))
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
	if not await _commit_test(): return
	if not await _decline_test(false): return
	if not await _decline_test(true): return
	print("PC_CUIFU_CAIQIU_1475_PASS")
	quit()
