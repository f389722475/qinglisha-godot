extends "res://tests/test_native_delayed_judgment_sequence_live.gd"
## Fixed Army8 route: real card movement, then actual painted seal pixels.


func _seal(seat: int, kind: String) -> Control:
	return _app._table._judgment_marks.get(seat, {}).get(kind)


func _window_rect(node: Control) -> Rect2:
	return node.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, node.size)


func _cast_and_land(state: Kernel, id: int, target: int, kind: String) -> bool:
	if not _submit(state, 0, "use", id, target):
		return false
	var mark := _seal(target, kind)
	if not _require(is_instance_valid(mark) and mark.visible and mark.get("_material_id") == id,
			kind + " mounts on the exact public material's receiving seat"):
		return false
	var landing := _window_rect(mark).get_center()
	var best := INF
	var smallest := INF
	var until := Time.get_ticks_msec() + 730
	while Time.get_ticks_msec() < until:
		var flying := false
		for row in _app._table._played._flights:
			if row.id != id:
				continue
			flying = true
			var face := _window_rect(row.tile)
			best = minf(best, face.get_center().distance_to(landing))
			smallest = minf(smallest, face.size.x)
			break
		if not flying:
			break
		await process_frame
	_require(best < 4.0 and absf(smallest - _window_rect(mark).size.x) < 4.0,
		kind + " flies and shrinks to the small seal, not to the portrait center")
	_proof.append({"case": "landing", "kind":kind, "target":target, "id":id,
		"closest_px":best if is_finite(best) else -1.0, "min_flight_width":smallest if is_finite(smallest) else -1.0,
		"slot_width":_window_rect(mark).size.x})
	return true


func _painted_seals(marks: Array[Control]) -> void:
	Prefs.live().choose_motion("off")
	await RenderingServer.frame_post_draw
	var on := root.get_texture().get_image()
	for mark: Control in marks:
		mark.hide()
	await RenderingServer.frame_post_draw
	var off := root.get_texture().get_image()
	_require(on.save_png(_out.path_join("three-seals-1600.png")) == OK, "save the painted window")
	var viewport := Rect2(Vector2.ZERO, Vector2(on.get_size()))
	for mark: Control in marks:
		var bounds := _window_rect(mark)
		_require(bounds.position.x >= 7.0 and bounds.end.x <= viewport.end.x - 7.0
			and bounds.position.y >= 0.0 and bounds.end.y <= viewport.end.y, mark.name + " fits clear of the window edge")
		var area := bounds.intersection(viewport)
		var count := 0
		for y: int in range(ceili(area.position.y), floori(area.end.y)):
			for x: int in range(ceili(area.position.x), floori(area.end.x)):
				var delta := on.get_pixel(x,y) - off.get_pixel(x,y)
				if absf(delta.r) + absf(delta.g) + absf(delta.b) > 0.28:
					count += 1
		_require(count >= 160, mark.name + " paints the original art, not just a visible node")
		mark.show()
		_proof.append({"case":"paint", "seal":String(mark.name), "changed_pixels":count,
			"bounds":[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y]})


func _placement_removal() -> void:
	var state := await _fixture(15, {0:["diamond",6,"lebu"], 1:["spade",11,"bingliang"],
		2:["spade",1,"shandian"], 3:["heart",6,"lebu"], 32:["club",3,"guohe"]})
	if state == null or not _to_play(state,0) or not await _cast_and_land(state,0,1,"lebu") \
			or not await _cast_and_land(state,1,1,"bingliang") or not await _cast_and_land(state,2,0,"shandian") \
			or not await _cast_and_land(state,3,7,"lebu"):
		return
	var joy := _seal(1,"lebu")
	var grain := _seal(1,"bingliang")
	_require(_window_rect(joy).position.x < _window_rect(grain).position.x, "two rightmost marks are distinct and latest is rightmost")
	await _painted_seals([joy,grain,_seal(0,"shandian"),_seal(7,"lebu")])
	root.size = Vector2i(960,540)
	for i in 5:
		await process_frame
	_require(_window_rect(grain).end.x <= root.size.x-7 and _window_rect(joy).position.x < _window_rect(grain).position.x,
		"rightmost pair stays inside a smaller live window without exchanging slots")
	await _shot("three-seals-960")
	if not _submit(state,0,"use",32,1) or not _submit(state,0,"remove_judgment",1,1):
		return
	_require(not grain.visible and joy.visible and _seal(7,"lebu").visible and _seal(0,"shandian").visible,
		"dismantlement clears only the selected physical judgment seal")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record(), true).ok,
		"placement and removal do not change card conservation or deterministic replay")
	_proof.append({"case":"remove", "remaining":[joy.get("_material_id"), _seal(7,"lebu").get("_material_id")]})
	root.size = Vector2i(1600,900)
	Prefs.live().choose_motion("full")


func _lightning_move_and_hit() -> void:
	var state := await _fixture(15, {0:["spade",1,"shandian"], 48:["club",6,"shan"], 51:["spade",6,"sha"]})
	if state == null or not _to_play(state,0) or not _submit(state,0,"use",0,0):
		return
	for i in range(8):
		if not _to_play(state,i) or not _submit(state,i,"end"):
			return
	if not _to_play(state,0):
		return
	var old := _seal(0,"shandian")
	var next := _seal(1,"shandian")
	if not _require(is_instance_valid(old) and is_instance_valid(next) and not old.visible and next.visible
			and next.get("_material_id") == 0, "Lightning safe judgment moves the same seal, without a stale copy"):
		return
	await _shot("lightning-transferred")
	if not _start_next_turn(state):
		return
	var checks := _events(state, func(event: Dictionary) -> bool: return event.kind == "judge" and event.get("effect") == "shandian")
	_require(checks.size() == 2 and checks[0].shown.id == 48 and not checks[0].effective
		and checks[1].shown.id == 51 and checks[1].effective and not next.visible and not old.visible,
		"safe club transfers and black spade hit consumes the seal on the actual recipient")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record(), true).ok,
		"Lightning transfer and hit preserve zones and replay")
	_proof.append({"case":"transfer-and-hit", "judgments":checks})


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(),
			"isolated real Windows renderer"):
		quit(2)
		return
	create_timer(40).timeout.connect(func() -> void: printerr("JUDGMENT SEAL TIMEOUT"); quit(2))
	root.size = Vector2i(1600,900)
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music",0)
	_app = Demo.instantiate() as App
	root.add_child(_app)
	_session = _app._session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	await _placement_removal()
	await _lightning_move_and_hit()
	_require(_proof.size() == 10, "all four landings, four painted marks, one removal and one transfer/hit verified")
	var report := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if report == null:
		quit(2)
		return
	report.store_string(JSON.stringify({"pass":not failed,"cases":_proof,"driver":AudioServer.get_driver_name()}, "  "))
	report.close()
	print("NATIVE_JUDGMENT_SEALS cases=%d failed=%s" % [_proof.size(), failed])
	_session.stop()
	quit(int(failed))
