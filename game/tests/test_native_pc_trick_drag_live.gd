extends "res://tests/test_original_pc_drag_play_live.gd"
## Actual army kernel + Windows viewport; a drop authorizes only the first choice.

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture), "isolated Windows render"):
		quit(2)
		return
	create_timer(28).timeout.connect(func() -> void: _check(false, "test timed out"); _finish())
	AudioServer.set_bus_mute(0,true)
	for flow: String in ["juedou","guohe","shunshou","shunshou-counter"]:
		await _exercise(flow.trim_suffix("-counter"),flow.ends_with("-counter"))
		if is_instance_valid(_app):
			_session.stop()
			_app.queue_free()
		await _frames()
	var errors := _checks.filter(func(item: Dictionary) -> bool: return not item.ok).size()
	var receipt := FileAccess.open(_capture.path_join("trick-drag.json"),FileAccess.WRITE)
	if receipt == null:
		errors += 1
	else:
		receipt.store_string(JSON.stringify(_checks,"  "))
		receipt.close()
	print("PC_NATIVE_TRICK_DRAG checks=%d failures=%d" % [_checks.size(),errors])
	quit(0 if errors == 0 else 1)


func _fixture_for(effect: String, counter: bool) -> Session.Kernel:
	var keys := [15,161,2,5,9,11,16,18].map(func(id: int) -> String: return Heroes.key(id))
	var cards: Array = [["heart",6,effect]]
	for i in range(1,91):
		cards.append(["spade",11,"wuxie"] if counter and i == 4 else ["club",7,"sha"])
	var state := Session.Kernel.new()
	if not state.start_military_hero_batch(2828,keys[0],Army.EIGHT,
			{"heroes":keys,"roles":Army.roles(Army.EIGHT),"deck":cards},Heroes.REVISION_B5_V1):
		return null
	for i in 24:
		var seat := state.waiting_seat()
		if seat < 0:
			return null
		var d: Dictionary = state.view_for(seat).decision
		if seat == 0 and d.kind == "play":
			return state
		var choice: Dictionary = d.options[0]
		for op: Dictionary in d.options:
			if op.action == "pass":
				choice = op
				break
		if not state.submit(seat,d.request_id,d.revision,choice.id).ok:
			return null
	return null


func _exercise(effect: String, counter: bool) -> void:
	_sent.clear()
	root.size = Vector2i(1600,720) if effect == "shunshou" else Vector2i(1334,750)
	var state := _fixture_for(effect,counter)
	if not _check(state != null,effect + ": valid fixed-deck eight-seat rules fixture"):
		return
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_table = _app._table as Table
	_table.choice_requested.connect(func(id: int, rev: int, choice: String) -> void: _sent.append([id,rev,choice]))
	_session._begin_live(state,Army.EIGHT)
	await _frames()
	var deadline := Time.get_ticks_msec()+5000
	while _table._opening != null and Time.get_ticks_msec()<deadline:
		await process_frame
	if not _check(_table._opening == null,effect + ": opening completes"):
		return
	var d: Dictionary = _session.current_view().decision
	var legal := {}
	for op: Dictionary in d.options:
		if op.card == 0 and op.effective == effect and op.action == "use" and op.skill == "":
			legal[int(op.target)] = String(op.id)
	var tile := _table.find_child("Hand_0",true,false) as Tile
	if not _check(tile != null and legal.has(1) and not legal.has(0),effect + ": fixture has real target options",legal):
		return
	var from := _center(tile)
	var at := _center(_table._layout_seats[1].face_hit)
	var reject := _center(_table._layout_seats[4 if effect == "shunshou" else 0].face_hit)
	if effect == "shunshou" and not _check(not legal.has(4),"snatch fixture distinguishes seat distance"):
		return
	var before := state.fingerprint()
	await _tap(tile)
	if not _check(_table._selected_id == 0 and _sent.is_empty() and state.fingerprint() == before,
			effect + ": simple click still only selects"):
		return
	await _tap(tile)
	from = _center(tile)
	await _begin(from,reject)
	var drag := _table._card_drag
	var missing := not is_instance_valid(drag) or not drag.dragging
	_check(not missing and drag.hovered_seat == -1,effect + ": threshold paints preview, not an illegal target")
	_button(reject,false)
	await _frames()
	_check(_sent.is_empty() and state.fingerprint() == before,effect + ": rejected drop does not spend card")
	await _begin(_center(tile),at)
	if not _check(is_instance_valid(_table._card_drag) and _table._card_drag.dragging
			and _table._card_drag.hovered_seat == 1 and _sent.is_empty() and state.fingerprint() == before,
			effect + ": aiming shows native ray and still does not send"):
		_button(at,false)
		return
	if not counter:
		await _screenshot(effect+"-aim")
	var count := int(state.view_for(0).players[1].hand_count)
	_button(at,false)
	await _frames()
	var next := _session.current_view()
	var cast: Array = next.events.filter(func(e: Dictionary) -> bool:
		return e.kind == "use" and e.actor == 0 and e.get("card") == effect)
	if not _check(_sent == [[d.request_id,d.revision,legal[1]]] and cast.size() == 1
			and not _table._card_drag.visible and not next.hand.any(func(card: Dictionary) -> bool: return card.id == 0),
			effect + ": legal release consumes only the chosen print and sends only one stamped command",{"sent":_sent}):
		return
	_button(at,false)
	await _frames()
	_check(_sent.size() == 1,effect + ": repeated release does not choose again")
	if effect == "juedou":
		_check(state.waiting_seat() == 1 and state.view_for(1).decision.kind == "duel",
			"duel still opens the other seat's usual response request")
	elif counter:
		var reply: Dictionary = state.view_for(1).decision
		if not _check(state.waiting_seat() == 1 and reply.get("kind") == "counter"
				and not _table._zone_picker_visible() and int(next.players[1].hand_count) == count,
				"dragged snatch waits for the ordinary Nullification before showing any material"):
			return
		var chosen: Dictionary = {}
		for op: Dictionary in reply.options:
			if op.action == "respond" and op.effective == "wuxie":
				chosen = op
				break
		if not _check(not chosen.is_empty() and state.submit(1,reply.request_id,reply.revision,chosen.id).ok,
				"opponent supplies the real independent Nullification command"):
			return
		_session._publish()
		await _frames()
		var cancelled := _session.current_view()
		_check(_sent.size() == 1 and cancelled.decision.get("kind") == "play" and not _table._zone_picker_visible()
				and cancelled.hand.size() == next.hand.size() and int(cancelled.players[1].hand_count) == count - 1,
				"Nullification spends itself, cancels Snatch and never opens or consumes a material")
	else:
		var picker := _table._zone_picker
		if not _check(next.decision.kind == "dismantle" and next.decision.target == 1
				and is_instance_valid(picker) and picker.visible and int(next.players[1].hand_count) == count,
				effect + ": a separate material request appears; the same drop does not take any hidden card"):
			return
		await _screenshot(effect+"-material-request")
		var face_down: Button
		for button: Button in picker._buttons:
			if String(button.name).begins_with("ZoneBack_"):
				face_down = button
				break
		if not _check(face_down != null,effect + ": opponent material is rendered face down"):
			return
		await _tap(face_down)
		var after := _session.current_view()
		_check(_sent.size() == 2 and int(after.players[1].hand_count) == count - 1
				and after.hand.size() == next.hand.size() + (1 if effect == "shunshou" else 0),
				effect + ": a separate real material click settles the effect")
	_check(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		effect + ": live zones and fixture replay remain auditable")
