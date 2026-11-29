extends "res://tests/test_original_pc_native_hero_batch02_minigames_live.gd"
## Native table, real window/pointer, real match decisions; no timer/score injection.
const CourtArt := preload("res://presentation/original_pc/table/attendant_faces.gd")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and _out.is_absolute_path()
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "fresh landscape render"):
		return
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music", 0)
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_app._battle_audio.set_enabled(false)
	_session.military_identity_replay_root = _out
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	if not await _court() or not await _scratch() or not await _lotus():
		return
	if not _ok(_errors.is_empty() and DirAccess.get_files_at(_out).size() == _frames.size(), "no existing saves or prefs touched"):
		return
	var file := FileAccess.open(_out.path_join("capture.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":_checks,"frames":_frames,"landscape":_capture_sizes,"renderer":RenderingServer.get_current_rendering_method(),"version":Engine.get_version_info().string}, "  "))
	file.close()
	_session.stop()
	print("PHASE03_LIVE_PASS checks=", _checks, " shots=", _frames.size(), " ", _capture_sizes)
	quit()


func _court() -> bool:
	if not await _open(730, Army.FIVE, WIDE) or not _ok(_view().decision.kind == "pc_native_danggu_choice", "true starting court decision") or not await _pick_action("danggu_pair"):
		return false
	var seat = _app._table._layout_seats[0]
	var pair: Array = _view().players[0].attendant_faces
	if not _ok(pair.size() == 2 and seat._court_faces.is_visible_in_tree(), "two native half-portraits mounted, not tooltip-only"):
		return false
	for i in 2:
		var slot: Sprite2D = seat._court_faces._slots[i]
		if not _ok(slot.texture.region == CourtArt.CROP and slot.position.x == i * 69 and slot.texture == seat._court_faces._cache[int(pair[i])], "native centered portrait slice tracks public pair"):
			return false
	var names := {}
	for op: Dictionary in _view().decision.options:
		if op.skill != "scs_niqu" or int(op.target) < 0:
			continue
		var button := _button("Action_%s_%d" % [op.action, op.id.hash()])
		if not _ok(button != null and not names.has(button.text) and button.tooltip_text == op.label, "directed skills visibly distinguish the actual target"):
			return false
		names[button.text] = true
	if not _ok(names.size() == _view().players.size(), "five distinct, named fire targets including self"):
		return false
	if not await _capture("01-danggu-pair.png"):
		return false
	var s = _session._kernel
	for _i in 80:
		if s.view_for(0).players[0].attendant_resting:
			break
		var d: Dictionary = s.view_for(s.waiting_seat()).decision
		var pick: Dictionary = d.options[0]
		for a: String in ["discard","pass","end"]:
			for op: Dictionary in d.options:
				if op.action == a:
					pick = op
					break
		if not _ok(s.submit(d.actor, d.request_id, d.revision, pick.id).ok, "legal transition to real rest"):
			return false
	_session._publish()
	await _settle()
	var dead_faces: Array = _view().players[0].attendant_faces
	if not _ok(dead_faces == [int(pair[0]) + 10, int(pair[1]) + 10] and seat._court_faces.is_visible_in_tree() and seat._status.text == "休整" and not seat.paper._stamp.visible, "rest replaces both illustrations, no false death/identity stamp"):
		return false
	return await _capture("02-mowang-rest.png")


func _scratch() -> bool:
	if not await _open(30013, Army.EIGHT, WIDER) or not await _pick_action("pc_native_sp_pingcai_play","sp_pingcai") or not await _pick_action("ping_treasure"):
		return false
	var board := _board("pingcai")
	if board == null or not await _capture("03-pingcai-start.png"):
		return false
	var world: Transform2D = board.field.get_global_transform()
	var start := Vector2(343,106)
	_pointer(world * start, true)
	var prev := start
	for y in [106,155,204,253,302,351,392]:
		for x in ([931,343] if prev.x < 600.0 else [343,931]):
			var pos := Vector2(float(x),float(y))
			if not is_instance_valid(board) or board._locked:
				break
			var ev := InputEventMouseMotion.new()
			ev.position = world * pos
			ev.global_position = ev.position
			ev.relative = world * pos - world * prev
			ev.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(ev, true)
			prev = pos
		if not is_instance_valid(board) or board._locked:
			break
	_pointer(world * prev, false)
	await _settle()
	if not _ok(_view().decision.get("stage","") == "target" and _view().decision.options.any(func(o: Dictionary) -> bool: return o.action == "ping_pick"), "real strokes unlocked the genuine target picker"):
		return false
	if not await _pick_action("ping_pick"):
		return false
	var check := Replay.validate_replay(_session._kernel.replay_record())
	return _ok(check.ok and check.get("hash","") == _session._kernel.fingerprint(), "strokes replay independently")


func _lotus() -> bool:
	if not await _open(588, Army.FIVE, WIDE) or not await _pick_action("pc_native_sunhanhua_play","sp_chongxu"):
		return false
	var board := _board("chongxu")
	if board == null or not _ok(board.textures.has("board.jpg") and board.meta.has("walk"), "source stage art loaded") or not await _tap("HeroGameAction"):
		return false
	var mouse: Vector2 = board.field.get_global_transform() * Vector2(820,320)
	_pointer(mouse,true)
	for n in 35:
		await process_frame
	if not _ok(board.tape.size() > 0 and int(board.tape[0][1]) == 1 and int(board.state.tick) > 0, "real press is consumed by fixed-step simulation"):
		return false
	_pointer(mouse,false)
	if not await _capture("04-chongxu-live.png"):
		return false
	for _i in 1800:
		if not is_instance_valid(board) or _view().decision.get("kind","") != "pc_native_chongxu_control":
			break
		await process_frame
	var result: Array = _view().events.filter(func(e: Dictionary) -> bool: return e.kind == "skill_result" and e.get("skill","") == "sp_chongxu")
	if not _ok(not result.is_empty() and int(result[-1].score) >= 0 and int(result[-1].score) <= 5, "real round end validates movement tape and returns a score"):
		return false
	var check := Replay.validate_replay(_session._kernel.replay_record())
	return _ok(check.ok and check.get("hash","") == _session._kernel.fingerprint(), "real movement replay independently")
