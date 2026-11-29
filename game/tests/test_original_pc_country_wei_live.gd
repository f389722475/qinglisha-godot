extends "res://tests/test_original_pc_country_practice_live.gd"
## Three Windows paths: real menu/input, new original portraits, two phase
## skips, a private distribution (with a second observer), and a skipped turn.

const WeiScenario := preload("res://tests/test_original_pc_country_wei_rules.gd")
var _case := "swift"
var _observed: Dictionary = {}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--wei-case="):
			_case = arg.trim_prefix("--wei-case=")
	_seed = 8 if _case == "guard" else 5
	_flavor = Country.WEI
	var pair: Array = {"swift": WeiScenario.SWIFT, "private": WeiScenario.PRIVATE,
		"guard": ["gz_32010", "gz_32011"]}.get(_case, [])
	if not _ok(not pair.is_empty() and DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
			and "--seed=%d" % _seed in args and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"isolated viewport and storage"):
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
	var until := Time.get_ticks_msec() + 5600
	while _app._page != "picker" and Time.get_ticks_msec() < until:
		await process_frame
	var picker := _app.find_child("CountryPicker", true, false) as Control
	if not _ok(picker != null and _view().is_empty(), "real country menu opens the picker"):
		return
	var rules := _button("CountryRules") as OptionButton
	var index := Country.OPTIONS.keys().find(_flavor)
	rules.select(index)
	rules.item_selected.emit(index)
	await _settle()
	if not _ok(picker._candidates.size() == 22 and picker._note.text.contains("22")
			and not picker._candidates.has("gz_32008") and picker._start.disabled, "only fully ported choices appear"):
		return
	if not await _choose(picker, pair[0]) or not _ok(picker._candidates.gz_32017.disabled, "cross-faction pairs unavailable"):
		return
	if not await _choose(picker, pair[1]):
		return
	var avatar := int(Country.Practice.hero_for(pair[0]).avatar)
	if not _ok(picker._preview_faces[0].texture.resource_path.ends_with("country_wei/portrait_%d.png" % avatar)
		and (_case != "swift" or picker._status.text.contains("珠联璧合")), "native portrait and authored pairing"):
		return
	if not await _capture("01-wei-pick.png") or not await _tap("CountryStart"):
		return
	var board := _app._table as BOARD
	if not _ok(_view().country_ruleset == _flavor and board._seat_total == 6 and _view().players[0].gz_main == pair[0]
			and _view().players[0].gz_vice == pair[1] and _view().players[0].gz_revealed == 0,
			"real six-seat match with the selected ordered pair"):
		return
	if _case == "swift":
		if not await _swift():
			return
	elif _case == "private":
		if not await _private():
			return
	else:
		if not await _guard():
			return
	_session.set_fast(true)
	if not await _finish_game():
		return
	var path := _out.path_join(Country.RECORD_NAMES[_flavor])
	var hash_at := FileAccess.get_sha256(path)
	var replay: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var check := Replay.validate_replay(replay, false)
	if not _ok(check.ok and check.hash == _session._kernel.fingerprint() and replay.setup == {"gz_deputy": pair[1]}
			and not FileAccess.file_exists(_out.path_join(Country.RECORD_NAMES[Country.FIERCE])), "exact independent v3 record"):
		return
	await _await_result(board.original_pc_result)
	if not await _tap("LastReplayResult"):
		return
	if not _ok(_view().replay and _view().replay_index == 0 and _view().decision.is_empty(), "fresh readonly replay"):
		return
	for i: int in replay.commands.size():
		_session.step_playback()
		if i % 24 == 0:
			await process_frame
	if not _ok(_session._kernel.fingerprint() == replay.hash and FileAccess.get_sha256(path) == hash_at and _errors.is_empty(),
			"same terminal state and unchanged record bytes"):
		return
	_app.queue_free()
	await _settle()
	until = Time.get_ticks_msec() + 7000
	while Loads.live().is_processing() and Time.get_ticks_msec() < until:
		await process_frame
	if not _ok(not Loads.live().is_processing(), "scene workers finished before engine exit"):
		return
	var winner: String = check.winner
	var out := FileAccess.open(_out.path_join("country-wei-live.json"), FileAccess.WRITE)
	out.store_string(JSON.stringify({"status": "PASS", "case": _case, "seed": _seed,
		"pair": pair, "checks": _checks, "screens": _frames, "layout": _capture_sizes,
		"observed": _observed, "replay_sha256": hash_at, "hash": replay.hash, "winner": winner,
		"commands": replay.commands.size()}, "\t"))
	out.close()
	print("PC_WEI_LIVE PASS %s checks=%d commands=%d" % [_case, _checks, replay.commands.size()])
	quit()


func _swift() -> bool:
	if not await _tap("Action_pass"):
		return false
	var forms: Array = []
	for phase in ["judge", "play"]:
		var v := _view()
		if not _ok(v.decision.kind == "wei_shensu" and v.decision.skip_phase == phase
				and not _session._kernel._sha_in_range(0, 3, ""), "further target by new Shensu"):
			return false
		if not await _tap("Seat_3"):
			return false
		if not _ok(_view().events.any(func(e: Dictionary) -> bool:
			return (e.kind == "use" and e.actor == 0 and e.target == 3 and e.virtual and e.get("skill_form") == "shensu"
				and e.materials.is_empty())), "no fabricated printed card or equipment cost"):
			return false
		forms.append(phase)
		if phase == "judge":
			if not await _capture("02-swift-virtual-sha.png"):
				return false
			if not await _until_local("wei_shensu", 20):
				return false
	var skips: Array = _view().events.filter(func(e: Dictionary) -> bool:
		return e.kind == "phase_skipped" and e.actor == 0 and e.card == "shensu" and e.turn == 1)
	_observed.phase_skips = skips.map(func(e: Dictionary) -> String: return e.phase)
	_observed.forms = forms
	return _ok(_observed.phase_skips == ["judge", "draw", "play"], "both two-phase and one-phase conditions")


func _private() -> bool:
	if not await _tap("Action_pass") or not await _tap("Action_invoke"):
		return false
	if not await _until_local("wei_tiandu", 40):
		return false
	var proof: Dictionary = _view().decision.shown
	if not await _tap("Action_invoke"):
		return false
	if not _ok(_view().hand.any(func(c: Dictionary) -> bool: return c.id == proof.id)
			and not _session._kernel._discard.has(int(proof.id)), "final judged card claimed once by TianDu"):
		return false
	_observed.judgment = proof
	_session.set_fast(true)
	if not await _until_local("wei_yiji", 265) or not await _tap("Action_invoke"):
		return false
	var before: Dictionary = _view().decision
	var stranger: Dictionary = _session._kernel.view_for(1)
	if not _ok(before.kind == "wei_yiji_give" and before.materials.size() == 2 and stranger.decision.is_empty()
			and before.materials.all(func(c: Dictionary) -> bool: return c.id not in stranger.public_ordering_ids),
			"only owner sees the two real top-deck faces"):
		return false
	root.size = Vector2i(1024, 768)
	Prefs.live().choose_aspect("4:3")
	await _settle()
	if not await _capture("02-yiji-own-two-faces-4x3.png"):
		return false
	var first := int(before.materials[0].id)
	var second := int(before.materials[1].id)
	var other := -1
	for op: Dictionary in before.options:
		if int(op.card) == first and int(op.target) != 0:
			other = int(op.target)
			break
	if not _ok(other > 0, "a living receiver is eligible") or not await _tap("Hand_%d" % first):
		return false
	if not await _tap("Seat_%d" % other) or not await _tap("ConfirmAction"):
		return false
	if not _ok(_session._kernel.view_for(other).hand.any(func(c: Dictionary) -> bool: return int(c.id) == first),
			"first private face reached actual receiver"):
		return false
	if not await _tap("Hand_%d" % second) or not await _tap("Seat_0") or not await _tap("ConfirmAction"):
		return false
	if not _ok(_view().hand.any(func(c: Dictionary) -> bool: return int(c.id) == second)
			and _view().events.filter(func(e: Dictionary) -> bool: return e.kind == "skill_given" and e.actor == 0).all(
				func(e: Dictionary) -> bool: return not e.has("shown") and not e.has("materials")),
			"self-receive and non-revealing public history"):
		return false
	_observed.private_distribution = true
	return true


func _guard() -> bool:
	_session.set_fast(true)
	for i in 245:
		var v := _view()
		if v.decision.get("kind") == "wei_jushou" and int(v.decision.amount) > 2:
			_observed.guard_draw = int(v.decision.amount)
			break
		if not _ok(_advance_local_or_ai(v), "follow six-seat match to the real defend window"):
			return false
		if i % 12 == 0:
			await process_frame
	if not _ok(_observed.has("guard_draw"), "Jushou has known three-camp count") or not await _tap("Action_invoke"):
		return false
	var pay: Dictionary = AI.pick(_view())
	if not _ok(int(pay.card) >= 0 and _view().decision.kind == "wei_jushou_pay", "must resolve one hand card"):
		return false
	if not await _tap("Hand_%d" % int(pay.card)) or not await _tap("ConfirmAction"):
		return false
	if not _ok(_view().players[0].wei_turned and _app._table._layout_seats[0]._status.text == "已翻面",
			"public turn state is shown without hiding identities"):
		return false
	if not await _capture("02-guard-turned.png"):
		return false
	for i in 210:
		var v := _view()
		if v.events.any(func(e: Dictionary) -> bool: return e.kind == "turn_skipped" and e.actor == 0):
			_observed.guard_skipped = true
			break
		if not _ok(_advance_local_or_ai(v), "advance live to the next turn"):
			return false
		if i % 12 == 0:
			await process_frame
	return _ok(_observed.get("guard_skipped", false) and not _view().players[0].wei_turned,
		"facedown skips exactly its next turn and returns face-up")
