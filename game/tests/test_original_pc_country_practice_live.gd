extends "res://tests/test_original_pc_country_table_live.gd"
## Real Windows input/responsive deck, skill controls, marks and file replay.

var _balance := false
var _asserted_private := false


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	_balance = "--balance" in args
	_seed = 19
	_flavor = Country.STANDARD
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=19" in args
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "fresh isolated Windows run"):
		return
	Prefs.live().choose_aspect("20:9")
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music", 0)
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
	for key in ["OfflineMode", Country.ID, "ModeStart"]:
		if not await _tap(key):
			return
	var end := Time.get_ticks_msec() + 5600
	while _app._page != "picker" and Time.get_ticks_msec() < end:
		await process_frame
	var picker := _app.find_child("CountryPicker", true, false) as Control
	if not _ok(picker != null and _app._rule_mode == Country.ID and _view().is_empty(), "standard comes from the real country menu"):
		return
	var rules := _button("CountryRules") as OptionButton
	var index := Country.OPTIONS.keys().find(_flavor)
	rules.select(index)
	rules.item_selected.emit(index)
	await _settle()
	var main := "gz_32030" if _balance else "gz_32046"
	var vice := "gz_32033" if _balance else "gz_32047"
	if not _ok(picker._candidates.size() == 14 and picker._start.disabled and picker._replay.disabled, "four factions and no preselected pair"):
		return
	if not await _choose(picker, main):
		return
	if not _ok(picker._start.disabled and picker._candidates.gz_32000.disabled and not picker._candidates[vice].disabled
			and picker._status.text.contains("副将"), "same-camp requirement is immediate before queueing the match"):
		return
	if not await _choose(picker, vice):
		return
	if not await _tap("CountryReverse") or not _ok(picker._main == vice and picker._vice == main, "swap true main/deputy, independently selected"):
		return
	if not await _tap("CountryReverse"):
		return
	if not _balance and not _ok(picker._status.text.contains("珠联璧合"), "native 32046/32047 bond displayed before deal"):
		return
	if not await _capture("01-standard-chooser.png") or not await _tap("CountryStart"):
		return
	var board := _app._table as BOARD
	var first := _view()
	if not _ok(first.get("country_ruleset") == _flavor and first.players[0].gz_main == main
			and first.players[0].gz_vice == vice and board._seat_total == 6 and first.active == 0,
			"live session uses the two picks and true six-seat rules"):
		return
	if not _geometry(board) or not _dark(first, board):
		return
	if not _ok(board._standard_skills.size() == (2 if _balance else 3) and board._standard_skills[0].visible
			and board._standard_skills[0].accessibility_name.contains("主将")
			and board._standard_skills.back().accessibility_name.contains("暗置"),
			"private skill rail matches the owned native pair and both mask states"):
		return
	if not await _capture("02-standard-dark.png"):
		return
	Prefs.live().choose_aspect("4:3")
	root.size = Vector2i(1024, 768)
	await _settle()
	if not _geometry(board) or not await _capture("02b-standard-4x3.png"):
		return
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	await _settle()
	if not await _tap("DeckView"):
		return
	if not _ok(board._board_deck.visible and board._board_deck._catalog_ruleset == _flavor and board._board_deck._entries.gz_yiyi.visible
			and not board._board_deck._entries.gz_wenheluanwu.visible, "true group 15 inventory has no Buchen cards"):
		return
	board._dismiss_deck()
	_session.set_fast(true)
	if not await _tap("Action_pass") or not await _until_local("play", 18):
		return
	if _balance:
		if not await _balance_play():
			return
	else:
		if not await _start_wushuang():
			return
	if not await _finish_game():
		return
	var path := _out.path_join(Country.RECORD_NAMES[_flavor])
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var verdict := Replay.validate_replay(data, false)
	var result := board.original_pc_result as RESULT
	if not _ok(verdict.ok and verdict.hash == _session._kernel.fingerprint() and data.setup == {"gz_deputy":vice}
			and data.hero == main and result._country and result._rows.get_child_count() == 7 and not result._showcase_button.visible,
			"independent recording stores ordered picks and the real six-seat terminal roster"):
		return
	var terminal_sha := FileAccess.get_sha256(path)
	await _await_result(result)
	if not await _capture("06-standard-result.png") or not await _tap("LastReplayResult"):
		return
	if not _ok(_view().replay and _view().replay_index == 0 and _view().decision.is_empty() and _dark(_view(), _app._table),
			"replay starts with the dark projection and no actionable/private popup"):
		return
	if not await _tap("ReplayStep"):
		return
	for i in range(int(_view().replay_index), data.commands.size()):
		_session.step_playback()
		if i % 18 == 0:
			await process_frame
	if not _ok(_view().replay and _view().replay_index == data.commands.size() and _session._kernel.fingerprint() == data.hash
			and FileAccess.get_sha256(path) == terminal_sha, "same terminal fingerprint and original replay file not rewritten"):
		return
	if not await _tap("FinishedLeave"):
		return
	picker = _app.find_child("CountryPicker", true, false) as Control
	if not _ok(picker != null and picker._ruleset == _flavor and not picker._replay.disabled
			and _errors.is_empty() and LEGACY.all(func(key: String) -> bool: return not FileAccess.file_exists(_session.get(key)))
			and not FileAccess.file_exists(_session.card_rules_replay_path), "go back, old identity and duel storage untouched"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	end = Time.get_ticks_msec() + 5000
	while Loads.live().is_processing() and Time.get_ticks_msec() < end:
		await process_frame
	await _settle()
	if not _ok(not Loads.live().is_processing(), "resources released before exit"):
		return
	var receipt := FileAccess.open(_out.path_join("country-standard-live.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"status": "PASS", "rules": _flavor, "checks": _checks, "private_mark": _asserted_private,
		"balance": _balance, "frames": _frames, "landscapes": _capture_sizes, "renderer": RenderingServer.get_current_rendering_method(),
		"commands": data.commands.size(), "winner": verdict.winner, "fingerprint": data.hash, "record_sha256": terminal_sha,
		"seed": _seed, "main": main, "vice": vice}, "  ", true, true) + "\n")
	receipt.close()
	print("PC_STANDARD_LIVE PASS: %s, %d checks, %d legal commands" % ["balance" if _balance else "vanguard", _checks, data.commands.size()])
	quit()


func _choose(picker: Control, id: String) -> bool:
	var key := "CountryGeneral_" + id
	picker._scroll.ensure_control_visible(_button(key))
	await _settle()
	return await _tap(key)


func _start_wushuang() -> bool:
	var d: Dictionary = _view().decision
	var sha: Dictionary = {}
	for option: Dictionary in d.options:
		if option.action == "use" and option.effective == "sha" and int(option.target) == 1:
			sha = option
			break
	if not _ok(not sha.is_empty() and _view().players[0].gz_revealed == 0, "deck offers legal Sha at a neighbor while dark"):
		return false
	if not await _tap("Hand_%d" % int(sha.card)) or not await _tap("Seat_1") or not await _tap("ConfirmAction"):
		return false
	var state := _view()
	if not _ok(state.decision.kind == "pcgz_wushuang" and state.players[0].gz_revealed == 0
			and _app._table._standard_skills[0].accessibility_name.contains("暗置"), "optional reveal from the actual Sha, not pre-exposed"):
		return false
	if not await _capture("03-wushuang-offer.png") or not await _tap("CountrySkill0"):
		return false
	if not _ok(_view().players[0].gz_revealed == 1 and int(_view().players[0].gz_marks.gz_vanguard) == 1, "skill button reveals just Lü Bu and awards first marker"):
		return false
	if not await _until_local("play", 24):
		return false
	var first_mark := _button("Action_pcgz_vanguard_begin")
	if not _ok(first_mark != null and first_mark.leading_texture.resource_path.ends_with("gz_ic_xianqu.png")
			and first_mark.background_texture.resource_path.ends_with("gz_btn_biaoji00.png"), "source icon/backing bound to the live first mark"):
		return false
	if not await _capture("04-first-reveal-marker.png") or not await _tap("Action_pcgz_vanguard_begin"):
		return false
	var selected_target := -1
	for op: Dictionary in _view().decision.options:
		if op.action == "pcgz_mark_target" and _view().players[int(op.target)].gz_vice.is_empty():
			selected_target = int(op.target)
			break
	if not _ok(selected_target > 0, "another surviving seat still has a dark deputy"):
		return false
	if not await _tap("Seat_%d" % selected_target) or not await _tap("Action_gz_look_vice"):
		return false
	var private_view := _view()
	var peek: Control = _app._table._zone_picker
	var stranger: Dictionary = _session._kernel.view_for(2)
	_asserted_private = (private_view.decision.kind == "pcgz_read" and private_view.decision.intel.has("hero")
		and peek != null and peek.visible and peek.accessibility_name.begins_with("先驱") and private_view.players[selected_target].gz_vice.is_empty()
		and stranger.decision.is_empty() and not JSON.stringify(stranger.events).contains('"intel"'))
	if not _ok(_asserted_private and peek._peek_face.is_visible_in_tree() and peek._peek_face.texture != null
			and peek._peek_face.size.y * _app._table._screen_unit() >= 75.0,
			"look has a measurable original portrait only in the private overlay, not a public event"):
		return false
	if not await _capture("05-vanguard-only-you.png"):
		return false
	Prefs.live().choose_aspect("4:3")
	root.size = Vector2i(1024, 768)
	await _settle()
	if not _ok(peek.visible and peek._peek_face.size.y * _app._table._screen_unit() >= 55.0
			and peek.size.y > peek._peek_face.size.y, "portrait remains in bounds at 4:3 landscape"):
		return false
	if not await _capture("05b-private-portrait-4x3.png") or not await _tap("Action_gz_ack"):
		return false
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	await _settle()
	return _ok(not peek.visible and peek._request == -1 and int(_view().players[0].gz_marks.gz_vanguard) == 0,
		"marker consumption and closing clear the owner's temporary intel")


func _balance_play() -> bool:
	if not await _tap("CountrySkill0"):
		return false
	var chosen: Array[int] = []
	if not _ok(_view().decision.kind == "pcgz_zhiheng_cards" and _view().players[0].gz_revealed == 0,
			"opening multi-card selection is not skill activation"):
		return false
	for i in range(2):
		var id := int(_view().hand[i].id)
		chosen.append(id)
		if not await _tap("Hand_%d" % id) or not await _tap("ConfirmAction"):
			return false
	if not _ok(_view().decision.selected_ids == chosen and _view().players[0].gz_revealed == 0
			and _app._table._prompt.text.contains("2／最多 4"), "native maximum and selected materials visible; nothing committed yet"):
		return false
	if not await _capture("03-zhiheng-two-materials.png") or not await _tap("Action_pcgz_balance_commit"):
		return false
	if not _ok(_view().players[0].gz_revealed == 1 and _view().hand.all(func(card: Dictionary) -> bool: return int(card.id) not in chosen)
			and _view().hand.size() == 6, "commit pays two physical cards and draws two; only Sun Quan is exposed"):
		return false
	var d: Dictionary = _view().decision
	var op: Dictionary = {}
	for option: Dictionary in d.options:
		if option.action == "pcgz_kurou" and not d.options.any(func(other: Dictionary) -> bool:
				return int(other.card) == int(option.card) and other.action != "pcgz_kurou"):
			op = option
			break
	if op.is_empty():
		for option: Dictionary in d.options:
			if option.action == "pcgz_kurou":
				op = option
				break
	if not _ok(not op.is_empty(), "modern Kurou eligible"):
		return false
	if not await _tap("Hand_%d" % int(op.card)):
		return false
	if _app._table._selected_skill != "kurou" and not await _tap("As_kurou"):
		return false
	if not await _tap("ConfirmAction"):
		return false
	if not _ok(_view().players[0].gz_revealed == 3 and _view().players[0].hp == 3 and _view().hand.size() == 8
			and _view().decision.options.all(func(o: Dictionary) -> bool: return o.action != "pcgz_kurou"),
			"Kurou costs one card and one HP, draws three, and is not offered again this play phase"):
		return false
	return await _capture("04-finished-skill-costs.png")
