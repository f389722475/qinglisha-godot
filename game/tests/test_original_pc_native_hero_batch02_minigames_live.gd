extends "res://tests/test_original_pc_cards_live.gd"
## Real Windows render/input through the native PC table and MatchSession.
## Setup is a fixture, not a claim that the retail menu offers these entries.
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Table := preload("res://presentation/original_pc/table/table.gd")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and _out.is_absolute_path()
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "isolated Windows rendering"):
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
	if not await _flight() or not await _slice() or not await _valves():
		return
	_ok(_errors.is_empty() and DirAccess.get_files_at(_out).size() == _frames.size(), "no preference or replay file is overwritten")
	var receipt := FileAccess.open(_out.path_join("hero-minigames-live.json"), FileAccess.WRITE)
	if not _ok(receipt != null, "capture receipt"):
		return
	receipt.store_string(JSON.stringify({"status": "PASS", "checks": _checks, "renderer": RenderingServer.get_current_rendering_method(),
		"engine": Engine.get_version_info().string, "screens": _frames, "landscapes": _capture_sizes}, "  ") + "\n")
	receipt.close()
	_session.stop()
	print("PC_HERO_BATCH02_MINIGAMES_LIVE PASS checks=%d frames=%d" % [_checks, _frames.size()])
	quit()


func _open(id: int, mode: String, dimensions: Vector2i) -> bool:
	_session.stop()
	root.size = dimensions
	var ids := [id, 9, 45, 429, 3] if mode == Army.FIVE else [id, 9, 10, 45, 3, 5, 7, 223]
	var roles := ["zhu", "zhong", "fan", "nei", "fan"] if mode == Army.FIVE else ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"]
	var cards: Array = []
	for i in range(72):
		cards.append(["club", i % 13 + 1, "chitu"])
	var sim := Session.Kernel.new()
	var hero := Heroes.key(id)
	var setup := {"roles": roles, "heroes": ids.map(func(slot: int) -> String: return Heroes.key(slot)), "deck": cards}
	if not _ok(sim.start_military_hero_batch(27, hero, mode, setup), "opens authorized local stage fixture"):
		return false
	_app._rule_mode = mode
	_app._new_table()
	_session._begin_live(sim, mode)
	await _settle()
	return _ok(_app._table is Table and _view().players[0].hero == hero and _view().players.size() == roles.size(),
		"actual native table shows the fixture's mode, hero and player count")


func _pick_action(action: String, skill := "") -> bool:
	var d: Dictionary = _view().decision
	for choice: Dictionary in d.options:
		if choice.action == action and (skill.is_empty() or choice.skill == skill):
			var button := "Action_" + action
			if action != "pass":
				button += "_%d" % choice.id.hash()
			return await _tap(button)
	return _ok(false, "visible action exposed: " + action)


func _board(game: String) -> Control:
	var board := _app._table.get_node_or_null("HeroMinigame") as Control
	if not _ok(board != null and _view().decision.get("minigame", {}).get("type") == game
			and board.visible and _app._table.get_global_rect().grow(1).encloses(board.get_global_rect()),
			"the %s client surface occupies the table" % game):
		return null
	return board


func _game_end(button: String, reason: String, score: int, timeout := 1025, skill := "") -> bool:
	for _i in timeout:
		if _button(button).visible:
			break
		await process_frame
	if not _ok(_button(button).visible, "minigame returns a result") or not await _tap(button):
		return false
	var v := _view()
	var events: Array = v.events.filter(func(e: Dictionary) -> bool: return e.kind == "minigame_result" and (skill.is_empty() or e.skill == skill))
	return _ok(_app._table.get_node_or_null("HeroMinigame") == null and not events.is_empty()
		and (reason.is_empty() or events.back().get("finish") == reason) and int(events.back().score) == score
		and Replay.validate_replay(_session._kernel.replay_record()).ok, "input crosses the live session and replays exactly")


func _flight() -> bool:
	if not await _open(548, Army.FIVE, WIDE):
		return false
	var table: Table = _app._table
	var home = table._layout_seats[0].paper
	var long_name = table._layout_seats[3].paper
	var high_hp = table._layout_seats[2].paper
	if not _ok(home.visible and home._name_labels[3].text == "仙" and long_name.visible and long_name._name_labels[4].text == "葛"
			and high_hp.visible and high_hp._hp_slots.size() == 8 and high_hp._hp_slots[7].visible
			and table._layout_seats[0]._portrait.texture != null
			and table._layout_seats[0]._portrait.texture != home.DEFAULT_PORTRAIT
			and table._layout_seats[0]._portrait.texture.get_size() == Vector2(138, 253)
			and table._skill.tooltip_text.contains("御风飞行") and table._skill.tooltip_text.contains("天书")
			and not table._skill.tooltip_text.contains("<a "), "long native names, eight pips and exact skill texts are live"):
		return false
	if not await _capture("00-native-heroes-table.png") or not await _pick_action("pass") or not await _pick_action("pc_native_yufeng_play"):
		return false
	var board := _board("yufeng")
	if board == null or not _ok(board._assets.has("fb_niao.png") and board._assets.has("yufeng_bg1.jpg"), "native fly art loaded"):
		return false
	if not await _capture("01-yufeng-16x9.png") or not await _tap("FlightAction"):
		return false
	var input := InputEventKey.new()
	input.physical_keycode = KEY_SPACE
	input.keycode = KEY_SPACE
	input.pressed = false
	root.push_input(input, true)
	await _settle()
	if not _ok(board._flaps.size() == 1, "space input produces precisely one timed flap") or not await _capture("02-yufeng-flight.png"):
		return false
	return await _game_end("FlightAction", "", 0, 845, "mobile_yufeng")


func _pointer(at: Vector2, down: bool) -> void:
	var input := InputEventMouseButton.new()
	input.position = at
	input.global_position = at
	input.button_index = MOUSE_BUTTON_LEFT
	input.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	input.pressed = down
	root.push_input(input, true)


func _slice() -> bool:
	if not await _open(521, Army.EIGHT, WIDER) or not await _pick_action("pc_native_zhengjing_play"):
		return false
	var deity = _app._table._layout_seats[7].paper
	if not _ok(deity.visible and deity._frame.texture.resource_path.ends_with("_shen.png"), "native god hero is shown with the source divine frame"):
		return false
	var board := _board("zhengjing")
	if board == null or not _ok(board.textures.has("zj_bg.png") and board.textures.has("zj_bomb.png"), "native books and firecracker art loaded"):
		return false
	if not await _capture("03-zhengjing-20x9.png") or not await _tap("HeroGameAction"):
		return false
	var fired := false
	for _i in 1020:
		if not board._running:
			break
		for item: Dictionary in board._game.live:
			var point := Vector2(item.at)
			if int(item.group) != -1 or not Rect2(55, 110, 1170, 320).has_point(point):
				continue
			var transform: Transform2D = board.field.get_global_transform()
			var a := transform * (point - Vector2(16, 0))
			var b := transform * (point + Vector2(16, 0))
			_pointer(a, true)
			var move := InputEventMouseMotion.new()
			move.position = b
			move.global_position = b
			move.relative = b - a
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(move, true)
			_pointer(b, false)
			fired = true
			break
		if fired:
			break
		await process_frame
	if not _ok(fired and board._trace.size() == 1 and board._game.terminal == "bomb", "a real drag hits the moving firecracker") \
			or not await _capture("04-zhengjing-bomb.png"):
		return false
	return await _game_end("HeroGameAction", "bomb", 0, 12, "mobile_zhengjing")


func _valves() -> bool:
	if not await _open(425, Army.FIVE, WIDE) or not await _pick_action("pc_native_majun_play", "mobile_qiaosi"):
		return false
	var board := _board("qiaosi")
	if board == null or not _ok(board.textures.has("baixitu_bg.png") and board.textures.has("baixitu_water_bg.png"), "native water artwork loaded"):
		return false
	if not await _tap("HeroGameAction"):
		return false
	for i in 5:
		for _n in 300:
			if board._water.can_press(0):
				break
			await process_frame
		if not await _tap("Valve_0") or not _ok(board._commands.size() == i + 1, "valve click records one real press"):
			return false
		if i == 0 and not await _capture("05-qiaosi-pipe-flow.png"):
			return false
	if not await _game_end("HeroGameAction", "", 2, 605, "mobile_qiaosi"):
		return false
	return _ok(_view().decision.stage == "qiao_branch", "the live table exposes the genuine two-card pay/share decision")
