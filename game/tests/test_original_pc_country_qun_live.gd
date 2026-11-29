extends "res://tests/test_original_pc_country_wei_completion_live.gd"
## Real Windows landscape controls, stock deck, isolated v7 file and playback.
const QunRecipes := preload("res://tests/test_original_pc_country_qun_rules.gd")
const LANES := {"cast": [16, QunRecipes.HUA, QunRecipes.YUAN], "compare": [20, QunRecipes.JI, QunRecipes.TIAN]}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--qun-lane="):
			_lane = arg.trim_prefix("--qun-lane=")
	var route: Array = LANES.get(_lane, [])
	if not _ok(route.size() == 3 and DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "fresh Windows directory"):
		return
	_seed = int(route[0])
	_flavor = Country.QUN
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
	if not _ok(picker._candidates.size() == 60 and picker._note.text.contains("60") and picker._start.disabled, "show 60 supported candidates"):
		return
	if not await _choose(picker, pair[0]) or not await _choose(picker, pair[1]):
		return
	var avatar := int(Country.Practice.hero_for(pair[0]).avatar)
	if not _ok(picker._preview_faces[0].texture.resource_path.ends_with("country_qun/portrait_%d.png" % avatar),
			"new portrait from the pinned PC installation"):
		return
	if not await _capture("01-qun-picker.png") or not await _tap("CountryStart"):
		return
	var table := _app._table as BOARD
	if not _ok(_view().country_ruleset == Country.QUN and table._seat_total == 6 and _view().players[0].gz_vice == pair[1],
			"six seats and authored main/secondary pair from actual startup"):
		return
	if _lane == "cast":
		if not await _cast_line(table):
			return
	elif not await _compare_line(table):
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
			and not FileAccess.file_exists(_out.path_join(Country.RECORD_NAMES[Country.WU])), "separate stock v7 file, no fixture in export"):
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
	var receipt := FileAccess.open(_out.path_join("country-qun-live.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"status": "PASS", "case": _lane, "seed": _seed, "pair": pair,
		"checks": _checks, "commands": rec.commands.size(), "winner": verify.winner, "layout": _capture_sizes,
		"screens": _frames, "voices": _voices, "observed": _observed, "hash": rec.hash, "replay_sha256": hash_at}, "\t"))
	receipt.close()
	print("PC_QUN_LIVE PASS %s checks=%d commands=%d" % [_lane, _checks, rec.commands.size()])
	quit()



func _cast_line(table: BOARD) -> bool:
	if not await _play_during(func(v: Dictionary) -> bool: return v.decision.get("kind") == "play" and v.decision.options.any(
			func(o: Dictionary) -> bool: return o.action == "qun_luanji"), 110):
		return false
	if not await _tap("CountrySkill2") or not _ok(_view().decision.kind == "qun_luanji_pay", "original PC skill control starts real Luanji"):
		return false
	var chosen: Array[int] = []
	for i: int in 2:
		var d: Dictionary = _view().decision
		var id: int = int(d.options.filter(func(o: Dictionary) -> bool: return o.action == "select" and not int(o.card) in chosen)[0].card)
		chosen.append(id)
		if not await _tap("Hand_%d" % id):
			return false
	if not _ok(_view().decision.selected_ids == chosen and _session._kernel.audit_zones().is_empty() and table._prompt.text.contains("乱击"),
		"both materials selected privately and the card prompt reports the current count"):
		return false
	if not await _capture("02-luanji-wide.png"):
		return false
	Prefs.live().choose_aspect("4:3")
	root.size = Vector2i(1024, 768)
	await _settle()
	var commit := _button("ConfirmAction")
	if not _ok(commit != null and commit.is_visible_in_tree() and commit.get_global_rect().size.x * table._screen_unit() >= 30,
		"confirm remains visible and usable in the narrower landscape window") or not await _capture("03-luanji-4x3.png"):
		return false
	if not await _tap("ConfirmAction") or not _cue("102_41"):
		return false
	_observed.arrow = _event_at("use", 0, {"card": "wanjian", "skill_form": "luanji"})
	return _ok(not _observed.arrow.is_empty() and _observed.arrow.materials.map(
		func(c: Dictionary) -> int: return int(c.id)) == chosen, "real Wide Archery announcement contains the two selected physical faces")


func _compare_line(table: BOARD) -> bool:
	if not await _play_during(func(v: Dictionary) -> bool: return v.decision.get("kind") == "qun_shuangren_peer", 130):
		return false
	var peer := int(_view().decision.options[0].target)
	if not await _tap("Seat_%d" % peer):
		return false
	var best := {}
	for card: Dictionary in _view().hand:
		if best.is_empty() or int(best.rank) < int(card.rank):
			best = card
	if not _ok(_view().decision.kind == "qun_shuangren_first" and not best.is_empty() and table._wei_compare != null
			and table._wei_compare.visible and table._wei_compare._heading.text.begins_with("双刃"), "native comparison panel captions this exact skill"):
		return false
	if not await _capture("02-shuangren-private.png") or not await _tap("Hand_%d" % int(best.id)) \
			or not await _tap("ConfirmAction") or not _cue("2108_2056"):
		return false
	var opponent: Dictionary = _session._kernel.view_for(peer)
	if not _ok(opponent.pindian.locked and int(opponent.waiting_for) == peer and _event_at("qun_pindian", 0).is_empty()
			and not JSON.stringify(opponent.decision).contains('"card":%d,' % int(best.id)),
			"waiting opponent has no first commitment to read"):
		return false
	_session._tick()
	await _settle()
	_observed.pindian = _event_at("qun_pindian", 0)
	if not _ok(not _observed.pindian.is_empty() and _observed.pindian.cards.size() == 2
			and int(_observed.pindian.cards[0].id) == int(best.id) and table._wei_compare._entry.get("kind") == "qun_pindian",
			"both previously locked materials are now rendered together"):
		return false
	return await _capture("03-shuangren-result.png")
