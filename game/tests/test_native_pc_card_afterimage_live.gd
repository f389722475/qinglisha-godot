extends "res://tests/test_original_pc_drag_play_live.gd"

const Stack := preload("res://presentation/original_pc/table/played_stack.gd")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args() \
			and DirAccess.dir_exists_absolute(_capture), "isolated real Windows"):
		quit(1)
		return
	root.size = Vector2i(1334, 750)
	AudioServer.set_bus_mute(0, true)
	Prefs.live().choose_motion("full")
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app._session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_table = _app._table as Table
	_table.choice_requested.connect(func(id: int, rev: int, choice: String) -> void: _sent.append([id, rev, choice]))
	var kernel := _fixture()
	if not _check(kernel != null, "real Army8 decision fixture"):
		_finish()
		return
	_session._begin_live(kernel, Army.EIGHT)
	var deadline := Time.get_ticks_msec() + 5000
	while _table._opening != null and Time.get_ticks_msec() < deadline: await process_frame
	var hand := _table.find_child("Hand_0", true, false) as Tile
	if not _check(hand != null and _table._opening == null, "live hand available"):
		_finish()
		return
	await _tap(hand)
	await _tap(_table._layout_seats[1].face_hit)
	_check(_sent.is_empty() and _table._played.get_children().all(func(node: Node) -> bool:
		return not node is Stack.Afterimage), "selection is not an accepted flight")
	await _tap(_table.find_child("ConfirmAction", true, false) as Control)
	var entry: Stack.Entry
	for row: Stack.Entry in _table._played._entries:
		if row.id == 0: entry = row
	if not _check(entry != null and entry.trails.size() == 2 and _sent.size() == 1,
		"one real Slash, main face and two public-only paint copies"):
		_finish()
		return
	var near := entry.trails[1]
	var far := entry.trails[0]
	_check(is_equal_approx(near.modulate.a, 1.0/3.0) and is_equal_approx(far.modulate.a, 2.0/3.0)
		and near._layers == entry.tile._layers and far._layers == entry.tile._layers
		and near.get_mouse_filter_with_override() == Control.MOUSE_FILTER_IGNORE and near.focus_mode == Control.FOCUS_NONE,
		"real face paints, alpha and inert copies")
	var alpha1 := near.position.distance_to(entry.tile.position)
	var alpha2 := far.position.distance_to(entry.tile.position)
	_check(alpha1 > 0.0 and alpha2 > alpha1, "copies offset along source flight")
	await _screenshot("01-live-slash-trails")
	_session._publish()
	_check(entry.trails.size() == 2 and entry.trails[0] == far and _sent.size() == 1,
		"same legal snapshot does not recreate afterimages")
	deadline = Time.get_ticks_msec() + 1400
	while not entry.trails.is_empty() and Time.get_ticks_msec() < deadline: await process_frame
	_check(entry.trails.is_empty() and not near.is_inside_tree() if is_instance_valid(near) else entry.trails.is_empty(),
		"afterimages removed on arrival")
	_check(kernel.audit_zones().is_empty() and Replay.validate_replay(kernel.replay_record()).ok,
		"no change to replay or physical zones")
	_verify_other_routes()
	_finish()

func _verify_other_routes() -> void:
	var stack := Stack.new()
	root.add_child(stack)
	var bounds := Rect2(480, 250, 500, 150)
	stack.set_lane(bounds, 1.0, 1.0)
	var origins := {0: Vector2(1080, 630), 1: Vector2(250, 65)}
	stack.set_seat_origins(origins)
	var events: Array = [card_event(1, &"discard", "sha")]
	var view := {"turn":1,"viewer":0,"fast":false,"replay":false,"playing":true,
		"events":events,"public_ordering_ids":[],"players":[{"hero":"liubei"},{"hero":"zhangfei"}]}
	stack.sync_view(view, "full", false)
	_check(stack._entries[0].trails.size() == 2, "ordinary fresh discard uses a two-copy trail")
	stack.set_lane(Rect2(450, 250, 500, 150), 1.0, 1.0)
	_check(stack._entries[0].trails.is_empty(), "layout change immediately clears stale positions")
	stack.clear_display()
	stack.set_seat_origins(origins)
	events.clear()
	for i in range(1, 6): events.append(card_event(i, &"discard", "sha"))
	stack.sync_view(view, "full", false)
	_check(stack._entries.size() == 5 and stack._entries.all(func(row: Stack.Entry) -> bool: return row.trails.is_empty()),
		"large contiguous discard batch uses native single-face fallback")
	stack.clear_display()
	stack.set_seat_origins(origins)
	events.clear()
	var transformed := card_event(1, &"respond", "shan")
	transformed.shown.type = "sha"
	transformed.virtual = true
	events.append(transformed)
	events.append({"seq":2,"turn":1,"kind":"draw","actor":1,"amount":2})
	stack.sync_view(view, "full", false)
	_check(stack._entries.size() == 1 and stack._entries[0].trails.is_empty(), "transformation and unshown hand get no extra faces")
	stack.clear_display()
	stack.set_lane(bounds, 1.0, 1.0)
	stack.set_seat_origins(origins)
	events.clear()
	events.append(card_event(1, &"use", "qinggang"))
	view.public_card_routes = {1:{"to":&"equip","seat":1}}
	stack.sync_view(view, "full", false)
	_check(stack._flights.size() == 1 and stack._flights[0].trails.size() == 2
		and is_equal_approx(stack._flights[0].trails[0].modulate.a, 1.0),
		"equipment uses full-opacity offset copies and the existing equip flight")
	stack.sync_view(view, "off", false)
	_check(stack.get_child_count() == 0, "reduced motion removes equipment copies and pending flight")
	stack.queue_free()

func card_event(seq: int, kind: StringName, print_name: String) -> Dictionary:
	return {"seq":seq,"turn":1,"actor":0,"target":-1,"kind":kind,"card":print_name,"reason":"limit",
		"shown":{"id":seq,"rank":7,"suit":"spade","type":print_name}}
