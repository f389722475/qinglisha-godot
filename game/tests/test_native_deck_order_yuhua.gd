extends "res://tests/test_native_deck_order.gd"

const HERO_YU := 30001
const YU := "sp4_yuhua"


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
	var live := not _out.is_empty()
	if not _check("--isolated-prefs" in OS.get_cmdline_user_args() and (not live or
			(_out.is_absolute_path() and DisplayServer.get_name() == "Windows")), "isolated Yuhua fixture"):
		quit(2)
		return
	if live:
		await _yuhua_window(false)
		await _yuhua_window(true)
	else:
		for count in [1, 2, 3]: _yuhua_rule(count)
		var equal := _yuhua_start(0, A.FIVE)
		_check(equal != null and equal.view_for(0).players[0].hand_count == equal.view_for(0).players[0].hp
			and equal.view_for(0).decision.get("effect") != YU, "genuine basic discard to HP does not invoke Yuhua")
	print("PC_YUHUA_1623 ", "PASS" if _errors.is_empty() else "FAIL",
		" ", "2 military eight Windows confirm/timer" if live else "3 category cases + no-trigger")
	quit(int(not _errors.is_empty()))


func _yuhua_start(count: int, mode: String) -> K:
	var deck := []
	var faces := [["heart", 7, "wuzhong"], ["heart", 3, "tao"], ["club", 1, "zhuge"]]
	for i in 100: deck.append(faces[1] if count == 0 else faces[i % count])
	var ids := [HERO_YU, 3, 5, 9, 10]
	if mode == A.EIGHT: ids.append_array([14, 16, 25])
	var heroes := ids.map(func(n: int) -> String: return R.key(n))
	var k := K.new()
	if not _check(k.start_military_hero_batch(SEED, heroes[0], mode,
		{"heroes": heroes, "roles": A.roles(mode), "deck": deck}, R.REVISION_B5_V1), "Yuhua roster and deterministic deck"):
		return null
	if not _engine_pick(k, "end"): return null
	if count == 0:
		while k.view_for(0).decision.get("kind", "") == "discard":
			var discard: Dictionary = k.view_for(0).decision
			if not _check(k.submit(0, discard.request_id, discard.revision, discard.options[0].id).ok, "real discard boundary"):
				return null
	elif not _check(k._phase == "end" and k.view_for(0).decision.get("effect") == YU
			and k.view_for(0).decision.has("pc_deck_order"), "real end phase auto-triggers Yuhua"):
		return null
	return k


func _yuhua_rule(count: int) -> void:
	var grouped := _yuhua_start(count, A.FIVE)
	var old := _yuhua_start(count, A.FIVE)
	if grouped == null or old == null: return
	var d: Dictionary = grouped.view_for(0).decision
	var spec: Dictionary = d.pc_deck_order
	var ids: Array = spec.faces.map(func(f: Dictionary) -> int: return int(f.id))
	_check(int(spec.spell) == 1623 and ids.size() == count and spec.min_top == 0 and spec.max_top == count,
		"count is actual 1–3 categories")
	_check(grouped.view_for(1).decision.is_empty() and grouped.view_for(1).public_ordering_ids.is_empty()
		and not d.options.any(func(o: Dictionary) -> bool: return o.action == "pass"), "private and explicit confirm only")
	var top: Array = [] if count == 1 else [ids[1], ids[0]]
	var bottom: Array = ids.duplicate() if count == 1 else ids.slice(2)
	var wire := Order.option_id(top, bottom, 1623)
	var want: String = ["", "0,1,22", "2,0,22,23", "2,1,22,23,24"][count]
	_check(wire == Order.YUHUA_PREFIX + want, "native count counts and reversed top")
	var stamp := grouped.fingerprint()
	for bad in [Order.option_id(top, bottom), Order.YUHUA_PREFIX + "-1,4,22,23,24",
			Order.YUHUA_PREFIX + "1,2,22,22,22", Order.YUHUA_PREFIX + "3,0,33,34,35",
			Order.YUHUA_PREFIX + "0,1,+22", "pass:-1:-1::"]:
		_check(not grouped.submit(0, d.request_id, d.revision, bad).ok and grouped.fingerprint() == stamp,
			"reject wrong receipt family, count, slot, spelling or pass")
	_check(grouped.submit(0, d.request_id, d.revision, wire).ok and grouped.audit_zones().is_empty()
		and grouped._v5_state.get("b4_private_order", []).is_empty(), "one guarded command unmarks private cards")
	for id: int in top:
		_engine_pick(old, "sp4_yu_place", id, -1, YU)
	if not bottom.is_empty():
		_engine_pick(old, "sp4_yu_switch", -1, -1, YU)
		for id: int in bottom: _engine_pick(old, "sp4_yu_place", id, -1, YU)
	_check(_physical(grouped) == _physical(old), "new payload vs old order, no zone/effect regression")
	if not top.is_empty():
		_check(grouped._players[1].hand.slice(-2) == top, "next draw receives exact top order")
	if not bottom.is_empty():
		_check(grouped._deck.slice(-bottom.size()) == bottom, "next draw preserves expected bottom order")
	_check(Replay.validate_replay(grouped.replay_record(), true).ok and Replay.validate_replay(old.replay_record(), true).ok,
		"new and legacy Yuhua replays both validate")
	print("PC_YUHUA_RULE_COUNT ", count, " ", wire)


func _yuhua_window(timeout: bool) -> void:
	var k := _yuhua_start(3, A.EIGHT)
	if k == null: return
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
	var accepted_id := [""]
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(request: int, revision: int, key: String) -> void:
		_submitted += 1
		accepted_id[0] = key
		_rejected += int(not host.local_choice(request, revision, key)))
	host._begin_live(k, A.EIGHT)
	for _i in 10: await process_frame
	var picker = table._deck_order
	if _check(picker != null and picker.visible and picker._clock.visible and picker._title.texture != null
			and picker._title.texture.resource_path.ends_with("game_skill_tittle_1623.png") and table._flow.get_child_count() == 0
			and picker._hint.text == "你已触发羽化，观看并任意操作牌堆顶的3张牌",
			"native 羽化 title, measured caption and one reply timer"):
		var before := k.fingerprint()
		var end := host._clock_end
		var xf: Transform2D = picker._rows.get_global_transform_with_canvas()
		await _drag(picker._cards[35], xf * MoveArt.center(0, 0, 3))
		await _press(picker._cards[36])
		_check(picker._lines == [[35, 34], [36]] and not picker._confirm.disabled, "real drag reorder plus tap")
		_check(_submitted == 0 and k.fingerprint() == before and host._clock_end == end, "draft does not change state or extend timer")
		var n: int = k.replay_record().commands.size()
		if timeout:
			host._clock_end = Time.get_ticks_msec() - 50
			host._timer.start(0.01)
			await create_timer(0.06).timeout
			_check(_submitted == 0 and k._players[1].hand.slice(-2) == [34, 35]
				and k.replay_record().commands.back().option == Order.YUHUA_PREFIX + "3,0,36,35,34",
				"real local timer returns initial order, discards draft rather than choosing it")
		else:
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png(_out.path_join("30001-yuhua-order.png")) == OK, "record real window")
			await _press(picker._confirm)
			_check(_submitted == 1 and _rejected == 0 and accepted_id[0] == Order.YUHUA_PREFIX + "2,1,34,35,36"
				and k._players[1].hand.slice(-2) == [35, 34] and k._deck.back() == 36,
				"one counted commit, exact real next draw and bottom")
		_check(k.replay_record().commands.size() == n + 1 and not picker.visible and k.audit_zones().is_empty(),
			"one receipt closes dialog and leaves physically valid state")
		print("PC_YUHUA_WINDOW 30001 timeout=", timeout)
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame
