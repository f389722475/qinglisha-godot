extends "res://tests/test_original_pc_cards_live.gd"
## Genuine native-rule outcomes, actual Windows renderer; country uses its
## existing rule/replay entry until its separate battle UI is finished.

const Result := preload("res://presentation/original_pc/result/result_panel.gd")
const ResultScene := preload("res://presentation/original_pc/result/result_panel.tscn")
const Mode := preload("res://presentation/original_pc/result/country_result_data.gd")
const Match := preload("res://rules/match_kernel.gd")
const Duel := preload("res://rules/dianjiang_rules.gd")
const U := preload("res://presentation/ui_kit.gd")
const MODE_SEED := 96
var _records := {}
var _country_lane := false


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	_country_lane = "--country-results" in args
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=96" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"Windows renderer, isolated preferences, fresh landscape output"):
		return
	root.size = WIDE
	root.unresizable = true
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	if _country_lane:
		if not await _country():
			return
	else:
		if not await _point_duel():
			return
		_session.stop()
		root.remove_child(_app)
		_app.queue_free()
	var deadline := Time.get_ticks_msec() + 5000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var receipt := FileAccess.open(_out.path_join("mode-result-live.json"), FileAccess.WRITE)
	if not _ok(receipt != null and not Loads.live().is_processing(), "capture result and all visual loads collected"):
		return
	receipt.store_string(JSON.stringify({"status": "PASS", "lane": "country" if _country_lane else "single",
		"checks": _checks, "screens": _frames, "landscapes": _capture_sizes, "records": _records,
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(),
	}, "  ", true, true) + "\n")
	receipt.close()
	print("PC_MODE_RESULT_LIVE PASS: %s, %d checks, %d screenshots" % ["country" if _country_lane else "single", _checks, _frames.size()])
	quit()


func _play(sim: Match, passing: bool = false) -> bool:
	for _i in 1900:
		if sim.finished():
			return _ok(sim.audit_zones().is_empty(), "complete with physical card zones conserved")
		var who := sim.waiting_seat()
		if who < 0:
			return _ok(false, "waiting seat unavailable")
		var v := sim.view_for(who)
		var pick := AI.pick(v)
		if passing:
			for op: Dictionary in v.decision.options:
				if op.action in ["end", "pass"]:
					pick = op
					break
		if pick.is_empty() or not sim.submit(who, v.decision.request_id, v.revision, pick.id).ok:
			return _ok(false, "rejected legal decision in natural mode")
	return _ok(false, "mode exceeded the command bound")


func _restore(record: Dictionary) -> Match:
	var sim := Replay.start_record(record, false)
	if sim == null:
		return null
	for cmd: Dictionary in record.commands:
		if not sim.submit(int(cmd.actor), int(cmd.request_id), int(cmd.revision), cmd.option).ok:
			return null
	return sim if sim.finished() and sim.fingerprint() == record.hash else null


func _point_duel() -> bool:
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	for key in LEGACY:
		_session.set(key, _out.path_join(key + "-untouched.json"))
	_session.card_rules_replay_path = _out.path_join("identity-untouched.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	for key in ["OfflineMode", "single", "ModeStart"]:
		if not await _tap(key):
			return false
	var ready_by := Time.get_ticks_msec() + 5000
	while _app._page != "picker" and Time.get_ticks_msec() < ready_by:
		await process_frame
	if not _ok(_app._page == "picker", "actual point duel picker opens from native mode menu"):
		return false

	_session.duel_replay_path = _out.path_join("duel-fail.json")
	if not await _pick_duel(false):
		return false
	var loss := _finish_duel("fail")
	if loss == null:
		return false
	var original := loss.get_global_transform() * Vector2(19, 20)
	_click_at(original)
	if not _ok(loss.is_inside_tree() and loss._solo != null and not loss._single_end
			and not loss._panel.visible and not loss._actions.visible and not loss._restart_button.is_visible_in_tree(),
			"the generic identity roster never appears and early outside-click cannot leave the match"):
		return false
	if not await _await_single(loss, "game_sg_result_fail.png", "Fail.mp3"):
		return false
	if not await _capture("01-single-fail-wide.png"):
		return false
	_click_at(loss.get_global_transform() * loss._emblem_bounds().get_center())
	if not _ok(_app._page == "arena" and not loss._single_leaving, "click inside the native emblem keeps the result"):
		return false
	_click_at(original)
	await _settle()
	if not _ok(_app._page == "picker" and _view().is_empty(), "completed single-mode result returns via the actual local picker"):
		return false

	_session.duel_replay_path = _out.path_join("duel-victory.json")
	if not await _pick_duel(true):
		return false
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	await _settle()
	var win_panel := _finish_duel("victory")
	if win_panel == null or not await _await_single(win_panel, "game_sg_result_win.png", "Win.mp3"):
		return false
	if not await _capture("02-single-victory-20x9.png") or not await _tap("RestartMatch"):
		return false
	if not _ok(_view().seed == MODE_SEED and _view().mode_id == Duel.ID and _view().winner.is_empty()
			and _view().players[0].hero == "caocao" and _view().players[1].hero == "guanyu"
			and _view().players[0].role == "zhu"
			and FileAccess.get_sha256(_session.duel_replay_path) == _records.victory.sha256,
			"the native retry button restarts with the same heroes/order/seed and does not overwrite an ended replay"):
		return false
	# Exercise the real low-motion path and the solo draw sound difference.
	_session.duel_replay_path = _out.path_join("duel-draw.json")
	Prefs.live().choose_motion("off")
	var draw := _finish_duel("draw", true)
	if draw == null or not await _await_single(draw, "game_sg_result_fail.png", "Fail.mp3"):
		return false
	if not _ok(not draw._animation.is_playing() and draw._single_end, "motion-off settles draw without waiting for animation"):
		return false
	if not await _capture("03-single-draw-motion-off.png") or not await _tap("LastReplayResult"):
		return false
	for _i in int(_records.draw.commands):
		_session.step_playback()
	await _settle()
	var replay := _app._table.original_pc_result as Result
	if not _ok(replay.visible and replay._solo == null and replay._panel.visible and replay._rows.get_child_count() == 3
			and replay._restart_button.disabled and not replay._replay_button.visible and replay._outcome == "draw"
			and replay.finish_sound_path().ends_with("/Win.mp3") and _view().replay
			and FileAccess.get_sha256(_session.duel_replay_path) == _records.draw.sha256 and _errors.is_empty(),
			"replay follows the preserved roster, no nested replay/retry and no storage changes"):
		return false
	return await _capture("04-single-draw-replay.png")


func _pick_duel(first: bool) -> bool:
	var keys := ["GoFirst", "Dianjiang_caocao", "Dianjiang_guanyu"] if first else ["GoSecond", "Dianjiang_guanyu", "Dianjiang_caocao"]
	for key: String in keys:
		if not await _tap(key):
			return false
	return _ok(_view().mode_id == Duel.ID and _view().seed == MODE_SEED and _view().players.size() == 2,
		"confirmed a real staged duel, not a synthetic final dictionary")


func _finish_duel(outcome: String, passing: bool = false) -> Result:
	if not _play(_session._kernel, passing):
		return null
	_session._publish()
	var result := _app._table.original_pc_result as Result
	var path := _session.duel_replay_path
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var proof := Replay.validate_replay(record, false)
	if not _ok(result.visible and result._outcome == outcome and _view().replay == false and proof.ok
			and Replay.mode_id(record) == Duel.ID and proof.winner == _view().winner and result._solo != null
			and not result._panel.visible and not result._showcase_button.visible and result._rows.get_child_count() == 0
			and is_equal_approx((result.get_node("Veil") as ColorRect).color.a, 128.0 / 255.0),
			"correct local-mode result, no invented award/MVP, native half-black veil and independently verified record"):
		return null
	_records[outcome] = {"winner": proof.winner, "commands": record.commands.size(),
		"sha256": FileAccess.get_sha256(path), "hash": proof.hash}
	return result


func _await_single(panel: Result, tip_path: String, cue: String) -> bool:
	var limit := Time.get_ticks_msec() + 3000
	while not panel._single_end and Time.get_ticks_msec() < limit:
		await process_frame
	await _settle()
	var impact := _app.find_child("ImpactFx", true, false) as AudioStreamPlayer
	var button := panel._restart_button
	var extent := (root.get_stretch_transform() * button.get_global_transform()).get_scale().abs() * button.size
	return _ok(panel._single_end and panel._solo.visible and panel._solo.tip.texture.resource_path.ends_with(tip_path)
		and panel._animation != null and panel._emblem_bounds().has_area()
		and not panel._animation.is_playing() and panel._solo._word.texture.resource_path.ends_with("/game_one_again.png")
		and extent.y >= 43.9 and button.has_focus() and impact.stream != null and impact.stream.resource_path.ends_with(cue),
		"native End/hold reveals the source text art and accessible retry; cue uses the real outcome lane")


func _click_at(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed = down
		root.push_input(e, true)


func _country() -> bool:
	if not _ok(Mode.outcome_for("wild_4", "wild_0") == "fail" and Mode.outcome_for("wild_0", "wild_0") == "victory"
			and Mode.outcome_for("", "shu") == "fail" and Mode.outcome_for("wu", "draw") == "draw"
			and Mode.generals({"hero": "caocao", "gz_main": "", "gz_vice": ""}) == "未明置\n未明置",
			"public roles only; wilds are distinct and hidden generals cannot be recovered from the owning selection"):
		return false
	var holder := Control.new()
	root.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for variant in ["classic", "junwei"]:
		var sim := Match.new()
		var started := sim.start_guozhan(MODE_SEED, "guanyu") if variant == "classic" else sim.start_junwei(MODE_SEED, "gz_jun_sunquan")
		if not _ok(started, "natural existing rule entry: " + variant) or not _play(sim):
			return false
		var record := sim.replay_record()
		var clone := _restore(record)
		if not _ok(Replay.mode_id(record) == Mode.MODE and clone != null and clone.fingerprint() == sim.fingerprint(),
				"actual replay rebuilds the same native-rule terminal state: " + variant):
			return false
		var view := (sim if variant == "classic" else clone).view_for(0)
		if variant == "junwei":
			view.replay = true # Same display-only modifier as MatchSession.
			Prefs.live().choose_aspect("20:9")
			root.size = WIDER
		else:
			Prefs.live().choose_aspect("auto")
			root.size = WIDE
		Prefs.live().choose_motion("off")
		var panel := ResultScene.instantiate() as Result
		U.fit(panel, holder)
		panel.present(view)
		var load_by := Time.get_ticks_msec() + 2600
		while panel._animation == null and Time.get_ticks_msec() < load_by:
			await process_frame
		await _settle()
		var crest := (panel._row_modes[1].row as Control).find_child("CountryCrest", true, false) as TextureRect
		var header: Label = panel._row_modes[0].labels[1]
		var version := "经典国战" if variant == "classic" else "国战君威"
		var result := "victory" if variant == "classic" else "fail"
		var count := 4 if variant == "classic" else 6
		if not _ok(panel.visible and panel._country and panel._solo == null and panel._panel.visible
				and panel._outcome == result and panel._detail.text.begins_with("蜀获胜")
				and panel._detail.text.contains(version) and header.text == "势力"
				and panel._rows.get_child_count() == count + 1 and view.winner == "shu"
				and panel._animation != null and not panel._animation.is_playing(),
				"faction outcome + all authentic seats accumulate, not treated as an identity loss"):
			return false
		var pair: Label = panel._row_modes[1].labels[2]
		var expect := "关羽\n张飞" if variant == "classic" else "君孙权\n甘宁"
		if not _ok(crest != null and crest.material is ShaderMaterial and pair.text == expect
				and crest.texture.resource_path.ends_with("game_fig_gz_%s.png" % view.players[0].role)
				and not panel._showcase_button.visible and (not panel._replay_button.visible if variant == "junwei" else panel._replay_button.visible),
				"both public generals and the original dead-camp crest, with no online scoring fields"):
			return false
		var target := _out.path_join("guozhan-" + variant + ".json")
		var f := FileAccess.open(target, FileAccess.WRITE)
		if not _ok(f != null, "store locally reproduced result record"):
			return false
		f.store_string(JSON.stringify(record, "", true, true))
		f.close()
		_records[variant] = {"winner": view.winner, "commands": record.commands.size(),
			"hash": record.hash, "sha256": FileAccess.get_sha256(target)}
		var scroll_bar := panel._roster.get_v_scroll_bar()
		if variant == "classic" and not _ok(not scroll_bar.visible, "four seats fit without scrolling"):
			return false
		if not await _capture("01-country-classic.png" if variant == "classic" else "02-country-junwei-replay-20x9.png"):
			return false
		if variant == "junwei":
			if not _ok(scroll_bar.visible and scroll_bar.max_value > scroll_bar.page, "six-seat roster remains scrollable"):
				return false
			var last: Control = panel._row_modes.back().row
			panel._roster.ensure_control_visible(last)
			await _settle()
			if not _ok(panel._roster.scroll_vertical > 0 and panel._roster.get_global_rect().grow(1.0).encloses(last.get_global_rect()),
					"scrolling reveals the entire last seat"):
				return false
			if not await _capture("03-country-junwei-final-rows.png"):
				return false
		holder.remove_child(panel)
		panel.queue_free()
		await _settle()
	root.remove_child(holder)
	holder.queue_free()
	return true
