extends "res://tests/test_original_pc_country_wei_completion_live.gd"
## Real Windows landscape controls, stock deck, isolated v6 file and playback.
const WuRecipes := preload("res://tests/test_original_pc_country_wu_rules.gd")
const LANES := {"field": [6, WuRecipes.MENG_WU, WuRecipes.ZHOU], "compare": [7, WuRecipes.SHICI, WuRecipes.DING]}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--wu-lane="):
			_lane = arg.trim_prefix("--wu-lane=")
	var route: Array = LANES.get(_lane, [])
	if not _ok(route.size() == 3 and DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "fresh Windows directory"):
		return
	_seed = int(route[0])
	_flavor = Country.WU
	var pair := route.slice(1)
	if not _ok("--seed=%d" % _seed in args, "fixed documented stock deck seed"):
		return
	Prefs.live().choose_aspect("20:9")
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("voice", 70)
	root.size = WIDER
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	for key in LEGACY:
		_session.set(key, _out.path_join(key + "-untouched.json"))
	_session.card_rules_replay_path = _out.path_join("identity-untouched.json")
	_session.country_replay_root = _out
	_session.changed.connect(func(_next: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	for item: String in ["OfflineMode", Country.ID, "ModeStart"]:
		if not await _tap(item):
			return
	var until := Time.get_ticks_msec() + 6500
	while _app._page != "picker" and Time.get_ticks_msec() < until:
		await process_frame
	var picker := _app.find_child("CountryPicker", true, false) as Control
	if not _ok(picker != null, "normal native country picker"):
		return
	var selector := _button("CountryRules") as OptionButton
	var index := Country.OPTIONS.keys().find(_flavor)
	selector.select(index)
	selector.item_selected.emit(index)
	await _settle()
	if not _ok(picker._candidates.size() == 48 and picker._note.text.contains("48") and picker._start.disabled, "show 48 supported candidates"):
		return
	if not await _choose(picker, pair[0]) or not await _choose(picker, pair[1]):
		return
	var avatar := int(Country.Practice.hero_for(pair[0]).avatar)
	if not _ok(picker._preview_faces[0].texture.resource_path.ends_with("country_wu/portrait_%d.png" % avatar),
			"new portrait from the pinned PC installation"):
		return
	if not await _capture("01-wu-picker.png") or not await _tap("CountryStart"):
		return
	var table := _app._table as BOARD
	if not _ok(_view().country_ruleset == Country.WU and table._seat_total == 6 and _view().players[0].gz_vice == pair[1],
			"six seats and authored main/secondary pair from actual startup"):
		return
	if _lane == "field":
		if not await _field_line(table):
			return
	elif not await _pindian_line(table):
		return
	# The lane already verified the native cue resources. Stop the mixer
	# before the rest of the synthetic fast-forward and wait one audio tick.
	_app._battle_audio.set_enabled(false)
	await create_timer(0.20).timeout
	_session.set_fast(true)
	if not await _finish_game():
		return
	var path := _out.path_join(Country.RECORD_NAMES[_flavor])
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var verify := Replay.validate_replay(rec, false)
	var hash_at := FileAccess.get_sha256(path)
	if not _ok(verify.ok and verify.hash == _session._kernel.fingerprint() and rec.setup == {"gz_deputy": pair[1]}
			and not FileAccess.file_exists(_out.path_join(Country.RECORD_NAMES[Country.SHU])), "separate stock v6 file, no fixture in export"):
		return
	await _await_result(table.original_pc_result)
	if not await _tap("LastReplayResult") or not _ok(_view().replay and _view().decision.is_empty(), "read-only playback"):
		return
	for n in rec.commands.size():
		_session.step_playback()
		if n % 24 == 0:
			await process_frame
	if not _ok(_session._kernel.fingerprint() == rec.hash and FileAccess.get_sha256(path) == hash_at and _errors.is_empty(),
			"played back all commands without changing the saved file"):
		return
	_app.queue_free()
	await _settle()
	until = Time.get_ticks_msec() + 7000
	while Loads.live().is_processing() and Time.get_ticks_msec() < until:
		await process_frame
	if not _ok(not Loads.live().is_processing(), "scene loaders released"):
		return
	var receipt := FileAccess.open(_out.path_join("country-wu-live.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"status": "PASS", "case": _lane, "seed": _seed, "pair": pair,
		"checks": _checks, "commands": rec.commands.size(), "winner": verify.winner, "layout": _capture_sizes,
		"screens": _frames, "voices": _voices, "observed": _observed, "hash": rec.hash, "replay_sha256": hash_at}, "\t"))
	receipt.close()
	print("PC_WU_LIVE PASS %s checks=%d commands=%d" % [_lane, _checks, rec.commands.size()])
	quit()


func _field_line(table: BOARD) -> bool:
	if not await _play_during(func(v: Dictionary) -> bool: return v.decision.get("kind") == "wu_mouduan_first", 150):
		return false
	for kind in ["wu_mouduan_first", "wu_mouduan_second"]:
		var d: Dictionary = _view().decision
		if not _ok(d.kind == kind and d.options[0].action == "wu_target", "legal two-seat movement"):
			return false
		if not await _tap("Seat_%d" % int(d.options[0].target)):
			return false
	var panel: Control = table._wei_field
	var pick: Dictionary = _view().decision.options[0]
	var button_name := "MoveCard_%d" % int(pick.card)
	if not _ok(_view().decision.kind == "wu_mouduan_board" and pick.skill == "mouduan" and panel != null and panel.visible
			and panel._heading.text.begins_with("谋断") and _button(button_name) != null, "shared original-PC panel shows the active Wu skill"):
		return false
	if not await _capture("02-mouduan-wide.png"):
		return false
	Prefs.live().choose_aspect("4:3")
	root.size = Vector2i(1024, 768)
	await _settle()
	if not _ok(panel.get_rect().end.y <= table._scroll.position.y and _button(button_name).get_global_rect().size.x * table._screen_unit() >= 26,
			"interactive strip remains separated from the hand in 4:3"):
		return false
	if not await _tap(button_name) or not await _capture("03-mouduan-4x3.png") or not await _tap("MoveFieldConfirm") or not _cue("12008_32032"):
		return false
	_observed.move = _event_at("wu_field_moved", 0)
	return _ok(not _observed.move.is_empty() and int(_observed.move.shown.id) == int(pick.card)
		and int(_observed.move.target) == int(pick.target), "applies the actual selected original card and destination")


func _pindian_line(table: BOARD) -> bool:
	if not await _play_during(func(v: Dictionary) -> bool: return v.decision.get("kind") == "wu_fenxun", 100):
		return false
	var d: Dictionary = _view().decision
	var peer := int(d.options[0].target)
	for o: Dictionary in d.options:
		if o.action == "wu_target" and int(o.target) == 3:
			peer = 3
	if not await _tap("Seat_%d" % peer) or not _cue("2104_126"):
		return false
	if not _ok(not _event_at("wu_distance", 0, {"target": peer}).is_empty() and _session._kernel._distance(0, peer) == 1,
			"Fenxun picked normally and affects actual range"):
		return false
	if not await _tap("CountrySkill0"):
		return false
	d = _view().decision
	if not _ok(d.kind == "wu_tianyi_peer" and d.options[0].action == "wu_target", "skill button opened Tianyi opponents"):
		return false
	var compare := int(d.options[0].target)
	if not await _tap("Seat_%d" % compare):
		return false
	var best := {}
	for card: Dictionary in _view().hand:
		if best.is_empty() or int(best.rank) < int(card.rank):
			best = card
	if not _ok(_view().decision.kind == "wu_tianyi_first" and not best.is_empty() and table._wei_compare != null
		and table._wei_compare.visible and table._wei_compare._heading.text.begins_with("天义"), "live secret compare uses the Tianyi caption"):
		return false
	if not await _capture("02-tianyi-private.png"):
		return false
	if not await _tap("Hand_%d" % int(best.id)) or not await _tap("ConfirmAction") or not _cue("99_38"):
		return false
	if not _ok(_view().pindian.locked and not _view().pindian.has("first") and int(_view().waiting_for) == compare,
			"opponent sees a locked comparison, not its value"):
		return false
	_session._tick()
	await _settle()
	_observed.pindian = _event_at("wu_pindian", 0)
	if not _ok(not _observed.pindian.is_empty() and int(_observed.pindian.winner) == 0 and
			int(_observed.pindian.cards[0].id) == int(best.id) and table._wei_compare._entry.get("kind") == "wu_pindian",
			"exact cards are simultaneously revealed; local Tianyi wins"):
		return false
	return await _capture("03-tianyi-result.png")
