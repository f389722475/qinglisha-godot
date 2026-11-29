extends "res://tests/test_original_pc_country_practice_live.gd"
## Desktop graphics + normal input + independent replay storage on native deck.
const Recipes := preload("res://tests/test_original_pc_country_wei_completion_rules.gd")
const ROUTES := {"field": [1, Recipes.ZHANG], "win": [2, Recipes.XUN], "lose": [2, Recipes.XUN], "estate": [28, Recipes.CAO]}
var _lane := ""
var _observed := {}
var _voices: Array[String] = []


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--wei-lane="):
			_lane = arg.trim_prefix("--wei-lane=")
	var route: Array = ROUTES.get(_lane, [])
	if not _ok(route.size() == 2 and DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "isolated Windows run"):
		return
	_seed = int(route[0])
	var pair: Array = route[1]
	_flavor = Country.WEI_COMPLETE
	if not _ok("--seed=%d" % _seed in args, "confirmed seed"):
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
	var until := Time.get_ticks_msec() + 5800
	while _app._page != "picker" and Time.get_ticks_msec() < until:
		await process_frame
	var picker := _app.find_child("CountryPicker", true, false) as Control
	if not _ok(picker != null and _view().is_empty(), "new rule comes from existing country menu"):
		return
	var selector := _button("CountryRules") as OptionButton
	var index := Country.OPTIONS.keys().find(_flavor)
	selector.select(index)
	selector.item_selected.emit(index)
	await _settle()
	if not _ok(picker._candidates.size() == 25 and picker._note.text.contains("25") and picker._start.disabled,
			"all 15 standard Wei plus 10 previously supported generals"):
		return
	if not await _choose(picker, pair[0]) or not await _choose(picker, pair[1]):
		return
	var portrait := int(Country.Practice.hero_for(pair[0]).avatar)
	if not _ok(picker._preview_faces[0].texture.resource_path.ends_with("country_wei_completion/portrait_%d.png" % portrait)
			and (_lane != "estate" or picker._status.text.contains("珠联璧合")), "original pinned portrait and native Cao Pi/Zhen Ji bond"):
		return
	if not await _capture("01-native-wei-chooser.png") or not await _tap("CountryStart"):
		return
	var board := _app._table as BOARD
	if not _ok(_view().country_ruleset == _flavor and board._seat_total == 6 and _view().players[0].gz_main == pair[0]
			and _view().players[0].gz_vice == pair[1] and _view().players[0].gz_revealed == 0, "real shuffled deck and ordered dark pair"):
		return
	match _lane:
		"field":
			if not await _field(board):
				return
		"win", "lose":
			if not await _comparison(board, _lane == "win"):
				return
		"estate":
			if not await _estate(board):
				return
	_session.set_fast(true)
	if not await _finish_game():
		return
	var path := _out.path_join(Country.RECORD_NAMES[_flavor])
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var verified := Replay.validate_replay(record, false)
	var hash_at := FileAccess.get_sha256(path)
	if not _ok(verified.ok and verified.hash == _session._kernel.fingerprint() and record.setup == {"gz_deputy": pair[1]}
			and not FileAccess.file_exists(_out.path_join(Country.RECORD_NAMES[Country.WEI])),
			"native v4 replay never touches the v3 path"):
		return
	await _await_result(board.original_pc_result)
	if not await _tap("LastReplayResult"):
		return
	if not _ok(_view().replay and _view().decision.is_empty() and _view().replay_index == 0, "readonly replay starts at zero"):
		return
	var compare_in_replay := false
	board = _app._table as BOARD
	for i: int in record.commands.size():
		_session.step_playback()
		if _lane in ["win", "lose"] and board._wei_compare != null and board._wei_compare._entry.get("kind") == "wei_pindian":
			compare_in_replay = true
		if i % 24 == 0:
			await process_frame
	if not _ok(_session._kernel.fingerprint() == record.hash and FileAccess.get_sha256(path) == hash_at
			and (_lane not in ["win", "lose"] or compare_in_replay) and _errors.is_empty(), "exact playback and result panel without writes"):
		return
	_app.queue_free()
	await _settle()
	until = Time.get_ticks_msec() + 7000
	while Loads.live().is_processing() and Time.get_ticks_msec() < until:
		await process_frame
	if not _ok(not Loads.live().is_processing(), "scene workers stopped"):
		return
	var receipt := FileAccess.open(_out.path_join("country-wei-completion-live.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"status": "PASS", "case": _lane, "seed": _seed,
		"pair": pair, "checks": _checks, "screens": _frames, "layout": _capture_sizes, "voices": _voices,
		"observed": _observed, "replay_sha256": hash_at, "hash": record.hash, "winner": verified.winner,
		"commands": record.commands.size()}, "	"))
	receipt.close()
	print("PC_WEI_COMPLETE_LIVE PASS %s checks=%d commands=%d" % [_lane, _checks, record.commands.size()])
	quit()


func _cue(key: String) -> bool:
	var clip := _app._cue.stream as AudioStreamMP3
	if not _ok(clip != null and clip.resource_path.get_file().begins_with("SKILL_" + key + "_")
			and clip.get_length() > 0.0, "native voice stream decoded and routed for " + key):
		return false
	_voices.append(clip.resource_path.get_file())
	return true


func _event_at(kind: String, actor: int, extra: Dictionary = {}) -> Dictionary:
	var events: Array = _view().events
	for i in range(events.size() - 1, -1, -1):
		var e: Dictionary = events[i]
		if e.kind == kind and e.get("actor") == actor and extra.keys().all(func(key: Variant) -> bool: return e.get(key) == extra[key]):
			return e
	return {}


func _play_during(what: Callable, cap: int) -> bool:
	for i: int in cap:
		var v := _view()
		if what.call(v):
			await _settle()
			return true
		if not v.winner.is_empty() or not _advance_local_or_ai(v):
			break
		if i % 9 == 0:
			await process_frame
	return _ok(false, "could not reach authored live lane " + _lane)


func _field(board: BOARD) -> bool:
	if not await _play_during(func(v: Dictionary) -> bool:
			return (v.decision.get("kind") == "wei_qiao_pay" and v.decision.skip_phase == "play"
				and v.players[0].judgment.any(func(p: Dictionary) -> bool: return p.card.id == 10)), 85):
		return false
	var d: Dictionary = _view().decision
	if not await _tap("Hand_%d" % int(d.options[0].card)) or not await _tap("ConfirmAction") or not _cue("122_50"):
		return false
	if not await _tap("Seat_0") or not await _tap("Seat_5"):
		return false
	var panel: Control = board._wei_field
	var tile := _button("MoveCard_10")
	if not _ok(_view().decision.kind == "wei_qiao_board" and panel != null and panel.visible
			and tile != null and not tile.disabled and board._scroll.position.y >= panel.get_rect().end.y,
			"same public delayed card is interactive only in a fitted two-sided board"):
		return false
	if not await _capture("02-field-move-wide.png"):
		return false
	Prefs.live().choose_aspect("4:3")
	root.size = Vector2i(1024, 768)
	await _settle()
	if not _ok(tile.get_global_rect().size.x * board._screen_unit() >= 26.0
			and panel.get_rect().end.y <= board._scroll.position.y, "card remains legible and separate from the hand at 4:3"):
		return false
	if not await _tap("MoveCard_10") or not await _capture("03-field-move-selected-4x3.png") or not await _tap("MoveFieldConfirm"):
		return false
	var moved := _event_at("wei_field_moved", 0)
	if not _ok(not moved.is_empty() and int(moved.source) == 0 and int(moved.target) == 5 and moved.zone == "judgment"
			and int(moved.shown.id) == 10 and _view().players[5].judgment.any(func(p: Dictionary) -> bool: return p.card.id == 10)
			and not _view().players[0].judgment.any(func(p: Dictionary) -> bool: return p.card.id == 10), "confirmed transfer changed the same material exactly once"):
		return false
	_observed.move = moved
	return true


func _comparison(board: BOARD, victory: bool) -> bool:
	if not await _play_during(func(v: Dictionary) -> bool: return v.decision.get("kind") == "play" and v.decision.options.any(
			func(o: Dictionary) -> bool: return o.action == "wei_start_quhu"), 60):
		return false
	if not await _tap("CountrySkill0") or not _ok(_view().decision.kind == "wei_quhu_peer", "native skill button starts the target prompt"):
		return false
	if not await _tap("Seat_1"):
		return false
	var plate: Control = board._wei_compare
	var other: Dictionary = _session._kernel.view_for(2)
	var card := 25 if victory else 54
	var before := int(_view().players[0].hand_count)
	if not _ok(_view().decision.kind == "wei_pindian_first" and plate != null and plate.visible and plate._pending
			and not plate._cards[0].visible and not plate._cards[1].visible
			and not other.has("pindian") and other.decision.is_empty(), "precommit shows blank wells just to the initiator"):
		return false
	if not await _capture("02-pindian-private.png") or not await _tap("Hand_%d" % card) or not await _tap("ConfirmAction"):
		return false
	var peer: Dictionary = _session._kernel.view_for(1)
	if not _ok(_view().decision.is_empty() and _view().pindian.locked and peer.decision.kind == "wei_pindian_second"
			and peer.pindian.size() == 4 and int(peer.players[0].hand_count) == before
			and not plate._cards[0].visible and not plate._cards[1].visible and _event_at("wei_pindian", 0).is_empty(),
			"second chooser gets only own options; first face and hand count stay hidden"):
		return false
	if not _cue("92_35"):
		return false
	# Exercise the native result stamps with the full-motion preference in
	# the winning case; the loss case verifies the static reduced-motion path.
	if victory:
		Prefs.live().choose_motion("full")
	_session._tick()
	await _settle()
	if victory:
		await create_timer(0.25).timeout
	var reveal := _event_at("wei_pindian", 0)
	if not _ok(not reveal.is_empty() and int(reveal.cards[0].id) == card and (int(reveal.winner) == 0) == victory
			and plate.visible and plate._cards.all(func(c: Control) -> bool: return c.visible)
			and plate._stamps[0].texture.resource_path.get_file() == ("pd_result_win00.png" if victory else "pd_result_lose00.png")
			and plate._stamps[0].modulate.a >= 0.95, "both faces appear only with the native outcome artwork"):
		return false
	if not await _capture("03-pindian-public.png"):
		return false
	if victory:
		if not _ok(_view().decision.kind == "wei_quhu_hit", "a win offers only the other role's attack range"):
			return false
		var target := int(_view().decision.options.back().target)
		if not await _tap("Seat_%d" % target):
			return false
		if not _ok(not _event_at("damage", 1, {"card": "quhu", "target": target}).is_empty(), "opponent, not initiator, caused damage"):
			return false
	else:
		if not await _tap("Action_pcgz_first_jieming"):
			return false
		var offer: Dictionary = _view().decision
		var target := -1
		for seat: int in offer.draw_counts:
			if int(offer.draw_counts[seat]) > 0:
				target = seat
				break
		if not _ok(offer.kind == "wei_jieming" and target >= 0, "failed comparison activated an actual Jieming target window"):
			return false
		var amount := int(offer.draw_counts[target])
		if not await _tap("Seat_%d" % target) or not _cue("93_35"):
			return false
		if not _ok(not _event_at("draw", target, {"amount": amount}).is_empty(), "the selected target draws the projected count"):
			return false
	_observed.pindian = reveal
	return true


func _estate(board: BOARD) -> bool:
	if not await _until_local("wei_fangzhu", 40):
		return false
	var d: Dictionary = _view().decision
	var target := -1
	for op: Dictionary in d.options:
		if op.action == "wei_target" and not _view().players[int(op.target)].wei_turned:
			target = int(op.target)
			break
	if not _ok(target == 1 and int(d.amount) > 0, "Fangzhu offers other living seats after actual damage") or not await _tap("Seat_1"):
		return false
	if not _cue("106_43") or not _ok(board._layout_seats[target]._status.text == "已翻面", "real projected turnover on the chosen seat"):
		return false
	if not await _capture("02-target-turned.png"):
		return false
	if not await _play_during(func(v: Dictionary) -> bool:
			if v.decision.get("kind") != "wei_xingshang" or _event_at("turn_skipped", target).is_empty():
				return false
			var h := int(v.players[int(v.decision.target)].hand_count)
			return h > 0 and h < int(v.decision.amount), 125):
		return false
	var claim: Dictionary = _view().decision
	var victim := int(claim.target)
	if not _ok(not _view().players[victim].alive and not _view().players[target].wei_turned
			and _session._kernel.view_for(5).decision.is_empty() and int(claim.amount) == 2, "estate holds one hand card and one equipment after skip"):
		return false
	if not await _capture("03-estate-offer.png") or not await _tap("Action_invoke") or not _cue("105_43"):
		return false
	var got := _event_at("wei_estate_taken", 0, {"target": victim})
	if not _ok(not got.is_empty() and int(got.hand_count) == 1 and got.equipment.size() == 1 and _view().players[victim].hand_count == 0
			and _view().hand.any(func(c: Dictionary) -> bool: return int(c.id) == int(got.equipment[0].id)),
			"inheritance moved only the actual hand and equipment"):
		return false
	_observed.estate = got
	_observed.skipped = target
	return true
