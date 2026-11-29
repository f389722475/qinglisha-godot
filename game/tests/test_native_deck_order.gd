extends "res://tests/test_native_skill_material_edit.gd"

const Order := preload("res://content/pc_deck_order.gd")
const Prefs := preload("res://application/client_preferences.gd")
const MoveArt := preload("res://presentation/original_pc/tricks/move_card_art.gd")
const SPECS := {
	4: ["guanxing", "invoke", 35],
	401: ["jie_guanxing", "invoke", 686],
	317: ["sp_xunxun", "sp_p_xun_start", 725],
}


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
	var live := not _out.is_empty()
	if not _check("--isolated-prefs" in OS.get_cmdline_user_args() and (not live or
		(_out.is_absolute_path() and DisplayServer.get_name() == "Windows")), "isolated native deck fixture"):
		quit(2)
		return
	for id: int in SPECS:
		if live:
			await _window(id, false)
			if id == 317: await _window(id, true)
		else:
			_rule(id)
	print("NATIVE_DECK_ORDER ", "PASS" if _errors.is_empty() else "FAIL",
		" 3 real triggers ", "Windows drag/tap/commit + Xun timer" if live else "atomic and legacy rules")
	quit(int(not _errors.is_empty()))


func _start(id: int, mode := A.FIVE) -> K:
	var deck := []
	var faces := [["club", 1, "zhuge"], ["spade", 5, "sha"], ["club", 8, "sha"], ["heart", 3, "tao"]]
	for i in 76:
		deck.append(faces[i % faces.size()])
	var ids := [id, 3, 5, 9, 10]
	if mode == A.EIGHT: ids.append_array([14, 16, 25])
	var heroes := ids.map(func(n: int) -> String: return R.key(n))
	var k := K.new()
	if not _check(k.start_military_hero_batch(SEED, heroes[0], mode,
		{"heroes": heroes, "roles": A.roles(mode), "deck": deck}, R.REVISION_B5_V1), "start fixture"):
		return null
	var d: Dictionary = k.view_for(0).decision
	for op: Dictionary in d.options:
		if op.action == SPECS[id][1] and op.skill == SPECS[id][0]:
			if _check(k.submit(0, d.request_id, d.revision, op.id).ok and k.view_for(0).decision.has("pc_deck_order"), "%d real sort phase" % id):
				return k
			return null
	_check(false, "missing real invoke %d" % id)
	return null


func _rule(id: int) -> void:
	var k := _start(id)
	var old := _start(id)
	if k == null or old == null:
		return
	var d: Dictionary = k.view_for(0).decision
	var projection: Dictionary = d.pc_deck_order
	var cards: Array = projection.faces.map(func(face: Dictionary) -> int: return int(face.id))
	_check(projection.spell == SPECS[id][2] and cards.size() == (4 if id == 317 else 5)
		and k.view_for(1).decision.is_empty() and k.view_for(1).public_ordering_ids.is_empty()
		and not k._choice.has("pc_deck_order"), "private projected original IDs")
	var fingerprint := k.fingerprint()
	for wire: String in [Order.PREFIX + "20,20:21,22,23", Order.PREFIX + "20:21,22", Order.PREFIX + "20:19,21,22,23", Order.PREFIX + "020:21,22,23"]:
		_check(not k.submit(0, d.request_id, d.revision, wire).ok and k.fingerprint() == fingerprint, "refuse forged sort")
	var top := [22, 20]
	var bottom := [23, 21] if id == 317 else [23, 24, 21]
	if id == 401:
		top = []
		bottom = [24, 22, 20, 21, 23]
	var order := Order.option_id(top, bottom)
	_check(not k.submit(1, d.request_id, d.revision, order).ok and not k.submit(0, int(d.request_id) - 1, d.revision, order).ok,
		"wrong actor and stale request never reorder")
	_check(k.submit(0, d.request_id, d.revision, order).ok and k.audit_zones().is_empty(), "one grouped decision")
	for pair: Array in [[top, "deck_top"], [bottom, "deck_bottom"]]:
		for card: int in pair[0]:
			_engine_pick(old, "sp_p_xun_choose" if id == 317 else pair[1], card, -1, SPECS[id][0])
	_check(_physical(k) == _physical(old), "old staged vs grouped physical results")
	_check(k._deck.slice(-bottom.size()) == bottom, "physical bottom order, not reversed")
	if id == 401:
		_check(k._hero_turn.guanxing_bottom and _engine_pick(k, "end"), "all bottom arms native end-phase repeat")
		while k.view_for(0).decision.get("kind", "") == "discard":
			var discard: Dictionary = k.view_for(0).decision
			if not _check(k.submit(0, discard.request_id, discard.revision, discard.options[0].id).ok, "settle real discard"):
				break
		_check(k.view_for(0).phase == "end" and k.view_for(0).decision.effect == "jie_guanxing",
			"real native end-phase repeat")
		if _engine_pick(k, "invoke", -1, 0, "jie_guanxing"):
			_check(k.view_for(0).decision.pc_deck_order.end_phase, "second arrange projects end phase")
	else:
		_check(k._players[0].hand.slice(-2) == top, "following draw consumes top in UI order")
	_check(Replay.validate_replay(k.replay_record(), true).ok and Replay.validate_replay(old.replay_record(), true).ok,
		"new and old command streams replay without conversion")
	if id == 317:
		var remixed := _start(id)
		# A reshuffled identity may have been used publicly a prior turn.
		# Controlled older use receipt; no fake public exposure on peek.
		remixed._events.push_front({"kind": "use", "actor": 2, "target": 2, "shown": remixed._public_card(20)})
		_check(remixed.view_for(1).public_ordering_ids.is_empty(), "old public use cannot expose a privately re-peeked identity")
	print("NATIVE_DECK_ORDER_RULE ", id)


func _window(id: int, timer: bool) -> void:
	var k := _start(id, A.EIGHT)
	if k == null:
		return
	Prefs.live().choose_motion("off")
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds = 25
	root.add_child(host)
	_submitted = 0
	_rejected = 0
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(request: int, revision: int, option: String) -> void:
		_submitted += 1
		_rejected += int(not host.local_choice(request, revision, option)))
	host._begin_live(k, A.EIGHT)
	for _i in 10: await process_frame
	var picker = table._deck_order
	if _check(picker != null and picker.visible and picker._title.texture != null and table._flow.get_child_count() == 0
			and picker._clock.visible and not table._self_timebar.visible, "native titled modal owns single timer and no fallback buttons"):
		var end := host._clock_end
		var before := k.fingerprint()
		var xf: Transform2D = picker._rows.get_global_transform_with_canvas()
		var cnt: int = picker._spec.faces.size()
		var ids: Array = picker._spec.faces.map(func(f: Dictionary) -> int: return int(f.id))
		_check(picker._confirm.disabled == (id == 317), "initial confirm state matches source")
		var hint := "全放牌堆底结束阶段可再来一次" if id == 401 else (
			"将这些牌任意置于牌堆顶或牌堆底（左侧靠上，右侧靠下）" if id == 4 else "")
		_check(picker._hint.text == hint, "only native prompt displays")
		if id == 317:
			# One real tap, then one drag to the lower, top-of-deck row.
			await _press(picker._cards[ids[2]])
			_check(picker._confirm.disabled, "one top card cannot confirm XunXun")
			await _drag(picker._cards[ids[0]], xf * MoveArt.center(1, 1, cnt))
			var before_swap := [[ids[1], ids[3]], [ids[2], ids[0]]]
			_check(picker._lines == before_swap and not picker._confirm.disabled, "恂恂下排两张才可确定")
			await _press(picker._cards[ids[1]])
			_check(picker._lines == before_swap, "full top row ignores extra card")
			await _drag(picker._cards[ids[1]], xf * MoveArt.center(0, 1, cnt))
			_check(picker._lines == [[ids[2], ids[3]], [ids[1], ids[0]]], "drag onto occupied slot swaps across full rows")
			await _drag(picker._cards[ids[2]], xf * MoveArt.center(0, 1, cnt))
		else:
			await _drag(picker._cards[ids[2]], xf * MoveArt.center(0, 0, cnt))
			await _drag(picker._cards[ids[3]], xf * MoveArt.center(0, 1, cnt))
			_check(picker._lines == [[ids[2], ids[0], ids[1], ids[4]], [ids[3]]], "same-row reorder and cross-row move")
			await _press(picker._cards[ids[4]])
			_check(picker._lines == [[ids[2], ids[0], ids[1]], [ids[3], ids[4]]], "tap appends to opposite row")
			await _press(picker._cards[ids[4]])
			_check(picker._lines == [[ids[2], ids[0], ids[1], ids[4]], [ids[3]]], "tap moves back without commit")
		_check(k.fingerprint() == before and _submitted == 0 and host._clock_end == end, "draft no movement, command or renewed deadline")
		var count: int = k.replay_record().commands.size()
		if timer:
			host._clock_end = Time.get_ticks_msec() - 50
			host._timer.start(0.01)
			await create_timer(0.06).timeout
			_check(_submitted == 0 and k._players[0].hand.slice(-2) == ids.slice(0, 2), "timeout uses safe initial-order fallback, no draft")
		else:
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png(_out.path_join("%d-deck-order.png" % id)) == OK, "capture native rows")
			await _press(picker._confirm)
			_check(_submitted == 1 and _rejected == 0 and k._players[0].hand.slice(-2) == [ids[2], ids[0]],
				"one real confirmation and physical draw matches rows")
		_check(k.replay_record().commands.size() == count + 1 and not picker.visible and k.audit_zones().is_empty(),
			"one command cleans up the overlay")
		print("NATIVE_DECK_ORDER_LIVE ", id, ", timeout=", timer)
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame


func _drag(card: Control, destination: Vector2) -> void:
	var at := card.get_global_transform_with_canvas() * (card.size * 0.5)
	_mouse_at(at, false)
	_mouse_button(at, true)
	_mouse_at(at.lerp(destination, 0.5), true)
	_mouse_at(destination, true)
	_mouse_button(destination, false)
	for _i in 3: await process_frame


func _mouse_at(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(event, true)


func _mouse_button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event, true)
