extends "res://tests/test_original_pc_cards_live.gd"
## Windows: real menu, projected dual faces, legal requests, recap and replay.

const Country := preload("res://content/country_catalog.gd")
const CountryArt := preload("res://presentation/original_pc/country/country_art.gd")
const BOARD := preload("res://presentation/original_pc/table/table.gd")
const RESULT := preload("res://presentation/original_pc/result/result_panel.gd")
var _seed := 96
var _privacy_case := false

var _flavor := Country.CLASSIC


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--country-ruleset="):
			_flavor = arg.trim_prefix("--country-ruleset=")
	_privacy_case = "--private-peek" in args
	_seed = 107 if _privacy_case else 96
	if not _ok(Country.OPTIONS.has(_flavor) and DisplayServer.get_name() == "Windows" and "--seed=%d" % _seed in args
			and "--isolated-prefs" in args and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"run a new Windows landscape instance with isolated output and the selected country recipe"):
		return
	Prefs.live().choose_aspect("20:9" if _flavor == Country.JUNWEI else "auto")
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music", 0)
	root.size = WIDER if _flavor == Country.JUNWEI else WIDE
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
	var end := Time.get_ticks_msec() + 5200
	while _app._page != "picker" and Time.get_ticks_msec() < end:
		await process_frame
	var picker := _app.find_child("CountryPicker", true, false) as Control
	if not _ok(picker != null and _app._rule_mode == Country.ID and _view().is_empty()
			and _app.find_child("PickerBackdrop", true, false) == null, "real source table route stages the country chooser"):
		return
	var rules := _button("CountryRules") as OptionButton
	var index := Country.OPTIONS.keys().find(_flavor)
	rules.select(index)
	rules.item_selected.emit(index)
	var main := "gz_jun_sunquan" if _flavor == Country.JUNWEI else "guanyu"
	var vice := "ganning" if _flavor == Country.JUNWEI else "zhangfei"
	if not await _tap("CountryPair_" + main):
		return
	if not _ok(picker._main == main and picker._vice == vice and picker._reverse.disabled == (_flavor == Country.JUNWEI)
			and picker._replay.disabled, "only the legal pair/order is offered, and no previous record is fabricated"):
		return
	if _flavor == Country.CLASSIC:
		if not await _tap("CountryReverse") or not _ok(picker._main == vice and picker._vice == main, "classic may swap the roles") or not await _tap("CountryReverse"):
			return
	if not await _capture("01-country-chooser.png") or not await _tap("CountryStart"):
		return
	var first := _view()
	var board := _app._table as BOARD
	if not _ok(first.get("mode_id") == Country.ID and first.get("country_ruleset", Country.CLASSIC) == _flavor and first.seed == _seed
			and first.players[0].gz_main == main and first.players[0].gz_vice == vice and board._seat_total == Country.seat_count(_flavor),
			"session started the selected original rule recipe, with the actual pair and actual seat count"):
		return
	if not _geometry(board) or not _dark(first, board):
		return
	if not await _capture("02-country-dealt.png"):
		return
	if _flavor == Country.JUNWEI:
		Prefs.live().choose_aspect("4:3")
		root.size = Vector2i(1024, 768)
		await _settle()
		if not _geometry(board) or not await _capture("02b-country-six-seats-4x3.png"):
			return
		Prefs.live().choose_aspect("20:9")
		root.size = WIDER
		await _settle()
	if not await _tap("DeckView"):
		return
	var deck := board._board_deck
	if not _ok(deck.visible and deck._catalog_ruleset == _flavor and deck._entries.gz_yiyi.visible
			and deck._entries.gz_wenheluanwu.visible == (_flavor in [C.Buchen.RULESET, Country.JUNWEI]),
			"the browsable catalogue is the actual country recipe, not the identity deck or field-only equipment"):
		return
	board._dismiss_deck()
	_session.set_fast(true)
	if not await _until_local("gz_reveal", 96):
		return
	var first_reveal := "gz_both" if _flavor == Country.JUNWEI else "gz_main"
	if not _ok(_button("Action_" + first_reveal).background_texture != null
			and (not is_instance_valid(_button("Action_gz_vice")) if _flavor == Country.JUNWEI else _button("Action_gz_vice").visible)
			and _button("Action_pass").text == "暂不明置", "original reveal button is bound to the options actually supplied by the kernel"):
		return
	if not await _tap("Action_" + first_reveal):
		return
	var revealed: Dictionary = _view().players[0]
	if not _ok(revealed.gz_revealed == (3 if _flavor == Country.JUNWEI else 1) and not revealed.role.is_empty()
			and board._layout_seats[0].country_faces._cam == Country.camp_key(revealed.role)
			and board._layout_seats[0]._badge.texture.resource_path.contains("/cntryGz_"),
			"explicit reveal updates only the accepted slot(s) and publishes the authentic camp badge"):
		return
	if not await _until_local("play", 75):
		return
	if _flavor == Country.JUNWEI:
		if not await _summon():
			return
	if not await _capture("03-country-revealed.png"):
		return
	var history: Array = _view().events.filter(func(e: Dictionary) -> bool: return e.kind == "gz_reveal")
	if not _ok(not history.is_empty() and not JSON.stringify(history).contains("gz_vice")
			and board._event_text(history.back()).contains("已明置"), "public history names the event but contains no private pair"):
		return
	if _privacy_case and not await _private_peek():
		return
	if not await _finish_game():
		return
	var path := _out.path_join(Country.RECORD_NAMES[_flavor])
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var verdict := Replay.validate_replay(data, false)
	var result := board.original_pc_result as RESULT
	if not _ok(verdict.ok and verdict.hash == _session._kernel.fingerprint() and Replay.mode_id(data) == Country.ID
			and data.ruleset == _flavor and data.hero == main and result._country and result._rows.get_child_count() == board._seat_total + 1
			and not result._showcase_button.visible, "authentic game-over: all seats and independent country recording"):
		return
	var terminal_sha := FileAccess.get_sha256(path)
	await _await_result(result)
	if not _ok(result._animation != null and not result._animation.is_playing(), "native result clip reached the motion-off hold"):
		return
	if not await _capture("04-country-result.png") or not await _tap("LastReplayResult"):
		return
	if not _ok(_view().replay and _view().replay_index == 0 and _view().decision.is_empty()
			and _dark(_view(), _app._table), "a local replay starts in the same private projection before anyone revealed"):
		return
	if not await _tap("ReplayStep"):
		return
	var began := int(_view().replay_index)
	for i in range(began, data.commands.size()):
		_session.step_playback()
		if i % 18 == 0:
			await process_frame
	result = _app._table.original_pc_result as RESULT
	if not _ok(_view().replay and _view().replay_index == data.commands.size() and _session._kernel.fingerprint() == data.hash
			and result._country and result._restart_button.disabled and not result._replay_button.visible
			and FileAccess.get_sha256(path) == terminal_sha, "replay rebuilds exactly the same ending with no nested restart or writes"):
		return
	if not await _tap("FinishedLeave"):
		return
	picker = _app.find_child("CountryPicker", true, false) as Control
	if not _ok(picker != null and picker._ruleset == _flavor and not picker._replay.disabled, "exit returns to the exact rule's selector"):
		return
	if not await _tap("CountryPair_" + main) or not await _tap("CountryStart"):
		return
	if not _ok(_view().winner.is_empty() and not _view().replay and _view().seed == _seed
			and FileAccess.get_sha256(path) == terminal_sha and _errors.is_empty()
			and LEGACY.all(func(key: String) -> bool: return not FileAccess.file_exists(_session.get(key)))
			and not FileAccess.file_exists(_session.card_rules_replay_path),
			"new local match is playable; its unended state and old identity/duel storage stay untouched"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	end = Time.get_ticks_msec() + 5000
	while Loads.live().is_processing() and Time.get_ticks_msec() < end:
		await process_frame
	await _settle()
	if not _ok(not Loads.live().is_processing(), "all resource requests drained"):
		return
	var receipt := FileAccess.open(_out.path_join("country-table-live.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"status": "PASS", "rules": _flavor, "checks": _checks,
		"frames": _frames, "landscapes": _capture_sizes, "renderer": RenderingServer.get_current_rendering_method(),
		"commands": data.commands.size(), "winner": verdict.winner, "fingerprint": data.hash, "record_sha256": terminal_sha
	}, "  ", true, true) + "\n")
	receipt.close()
	print("PC_COUNTRY_TABLE_LIVE PASS: %s, %d checks, %d legal commands" % [_flavor, _checks, data.commands.size()])
	quit()


func _geometry(board: BOARD) -> bool:
	var last_x := INF
	for seat in range(1, board._seat_total):
		var b := board._layout_seats[seat] as Control
		var rect := Rect2(b.position, b.size * b.scale)
		if not _ok(b.visible and rect.get_center().x < last_x and Rect2(Vector2.ZERO, board.size).grow(0.01).encloses(rect),
				"usable seat %d fits in right-to-left authored topology" % seat):
			return false
		last_x = rect.get_center().x
		for previous in range(1, seat):
			var other := board._layout_seats[previous] as Control
			if not _ok(not rect.intersects(Rect2(other.position, other.size * other.scale)), "no overlap among target hit regions"):
				return false
	return true


func _dark(view: Dictionary, board: BOARD) -> bool:
	for seat in range(1, view.players.size()):
		var remote: Dictionary = view.players[seat]
		var panel := board._layout_seats[seat]
		if not _ok(remote.gz_main.is_empty() and remote.gz_vice.is_empty() and remote.role.is_empty()
				and panel.country_faces._faces[0].texture.atlas.resource_path.ends_with("/portrait_default.png")
				and panel.country_faces._faces[1].texture.atlas.resource_path.ends_with("/portrait_default.png")
				and not panel.country_faces._names[0].visible and not panel.country_faces._names[1].visible
				and panel._badge.texture.resource_path.ends_with("/player_gz_cntry.png"),
				"unrevealed remote seat %d shows the genuine neutral art with no hidden hero texture, name or camp" % seat):
			return false
	return true


func _until_local(kind: String, limit: int) -> bool:
	for i in limit:
		var view := _view()
		if view.decision.get("kind") == kind:
			await _settle()
			return true
		if not view.winner.is_empty():
			break
		if not _advance_local_or_ai(view):
			return false
		if i % 10 == 0:
			await process_frame
	return _ok(false, "could not reach live local request " + kind)


func _advance_local_or_ai(view: Dictionary) -> bool:
	if not view.decision.is_empty():
		var op := AI.pick(view)
		return not op.is_empty() and _session.local_choice(view.decision.request_id, view.revision, op.id)
	if int(view.waiting_for) <= 0:
		return false
	var revision := int(view.revision)
	_session._tick()
	return _view().revision > revision


func _finish_game() -> bool:
	for i in 1700:
		var view := _view()
		if not view.winner.is_empty():
			return _ok(_session._kernel.audit_zones().is_empty(), "the connected match finished with physical card zones conserved")
		if not _ok(_advance_local_or_ai(view), "advance through existing session command in the natural match: " + str(view.waiting_for)):
			return false
		if i % 12 == 0:
			await process_frame
	return _ok(false, "game did not end inside the command limit")


func _private_peek() -> bool:
	var d: Dictionary = _view().decision
	var available: Dictionary
	for op: Dictionary in d.options:
		if op.action == "use" and op.effective == "gz_zhibi" and int(op.target) == 1:
			available = op
			break
	if not _ok(not available.is_empty() and _view().players[1].gz_vice.is_empty(), "deterministic natural deck supplies a private read against a dark deputy"):
		return false
	if not await _tap("Hand_%d" % int(available.card)) or not await _tap("Seat_1") or not await _tap("ConfirmAction"):
		return false
	if not await _until_local("gz_inspect", 24) or not await _tap("Action_gz_look_vice"):
		return false
	var board := _app._table as BOARD
	var latest: Dictionary = _view()
	var keeper := board._zone_picker as Control
	var spectator: Dictionary = _session._kernel.view_for(2)
	if not _ok(latest.decision.kind == "gz_read" and latest.decision.intel.hero == "ganning"
			and keeper != null and keeper.visible and keeper._caption.text.contains("甘宁")
			and latest.players[1].gz_vice.is_empty() and not board._layout_seats[1].tooltip_text.contains("甘宁")
			and not board._layout_seats[1].country_faces._names[1].visible
			and spectator.decision.is_empty() and not JSON.stringify(spectator.events).contains('"intel"'),
			"private intel exists only in the owner's inspect overlay; public seats, events and the other viewer stay private"):
		return false
	if not await _capture("05-private-peek-local-only.png") or not await _tap("Action_gz_ack"):
		return false
	return _ok(not keeper.visible and keeper._request == -1 and _view().decision.get("intel", {}).is_empty(),
		"closing the private read clears its presentation and no confirmation stays active")


func _summon() -> bool:
	var view := _view()
	var chosen: Dictionary
	for op: Dictionary in view.decision.options:
		if op.action == C.Junwei.CALL and not view.decision.options.any(func(other: Dictionary) -> bool:
				return other.card == op.card and other.action != C.Junwei.CALL):
			chosen = op
			break
	if not _ok(not chosen.is_empty() and _app._table._skill.caption_texture.resource_path.ends_with("/game_gz_zhaohuan_btn_text.png"),
			"local Junwei choice has the original summon glyph and a real material"):
		return false
	if not await _tap("Hand_%d" % int(chosen.card)) or not await _tap("ConfirmAction"):
		return false
	var own: Dictionary = _view().players[0]
	return _ok(own.treasure.get("type") == C.Junwei.PEARL and _view().events.any(func(e: Dictionary) -> bool:
		return e.kind == "use" and e.get("from_outside", false) and e.actor == 0 and e.card == C.Junwei.PEARL),
		"pointer selection paid one legal material and equipped the real outside-game exclusive")


func _await_result(panel: RESULT) -> void:
	var until := Time.get_ticks_msec() + 2100
	while panel._animation == null and Time.get_ticks_msec() < until:
		await process_frame
