extends "res://tests/test_original_pc_country_wei_completion_live.gd"
## Real Windows landscape controls, stock deck, isolated v5 file and playback.
const ShuRecipes := preload("res://tests/test_original_pc_country_shu_rules.gd")
const LANES := {"private": [1, ShuRecipes.LIUBEI, ShuRecipes.ZHUGE], "compare": [2, ShuRecipes.ZHU, ShuRecipes.YUE]}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--shu-lane="):
			_lane = arg.trim_prefix("--shu-lane=")
	var route: Array = LANES.get(_lane, [])
	if not _ok(route.size() == 3 and DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "fresh Windows directory"):
		return
	_seed = int(route[0])
	_flavor = Country.SHU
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
	if not _ok(picker._candidates.size() == 37 and picker._note.text.contains("37") and picker._start.disabled, "show 37 supported candidates"):
		return
	if not await _choose(picker, pair[0]) or not await _choose(picker, pair[1]):
		return
	var avatar := int(Country.Practice.hero_for(pair[0]).avatar)
	if not _ok(picker._preview_faces[0].texture.resource_path.ends_with("country_shu/portrait_%d.png" % avatar),
			"new portrait from the pinned PC installation"):
		return
	if not await _capture("01-shu-picker.png") or not await _tap("CountryStart"):
		return
	var table := _app._table as BOARD
	if not _ok(_view().country_ruleset == Country.SHU and table._seat_total == 6 and _view().players[0].gz_vice == pair[1],
			"six seats and authored main/secondary pair from actual startup"):
		return
	if _lane == "private":
		if not await _private_line(table):
			return
	elif not await _pindian_line(table):
		return
	_session.set_fast(true)
	if not await _finish_game():
		return
	var path := _out.path_join(Country.RECORD_NAMES[_flavor])
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var verify := Replay.validate_replay(rec, false)
	var hash_at := FileAccess.get_sha256(path)
	if not _ok(verify.ok and verify.hash == _session._kernel.fingerprint() and rec.setup == {"gz_deputy": pair[1]}
			and not FileAccess.file_exists(_out.path_join(Country.RECORD_NAMES[Country.WEI_COMPLETE])), "separate stock v5 file, no fixture in export"):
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
	var receipt := FileAccess.open(_out.path_join("country-shu-live.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"status": "PASS", "case": _lane, "seed": _seed, "pair": pair,
		"checks": _checks, "commands": rec.commands.size(), "winner": verify.winner, "layout": _capture_sizes,
		"screens": _frames, "voices": _voices, "observed": _observed, "hash": rec.hash, "replay_sha256": hash_at}, "\t"))
	receipt.close()
	print("PC_SHU_LIVE PASS %s checks=%d commands=%d" % [_lane, _checks, rec.commands.size()])
	quit()


func _private_line(table: BOARD) -> bool:
	if not await _play_during(func(v: Dictionary) -> bool: return v.decision.get("kind") == "shu_guanxing", 160):
		return false
	if not await _tap("Action_invoke") or not _cue("35_4"):
		return false
	var d: Dictionary = _view().decision
	var offered: Array = d.options.filter(func(o: Dictionary) -> bool: return o.action == "shu_star_top")
	var expected: int = mini(5, _view().players.filter(func(p: Dictionary) -> bool: return p.alive).size())
	if not _ok(d.kind == "shu_stargaze" and offered.size() == expected and _session._kernel.view_for(1).decision.is_empty(),
			"private faces only on acting seat (%s %d/%d)" % [d.kind, offered.size(), expected]):
		return false
	if not await _capture("02-guanxing-wide.png"):
		return false
	Prefs.live().choose_aspect("4:3")
	root.size = Vector2i(1024, 768)
	await _settle()
	var top := "Action_shu_star_top_%d" % String(offered[0].id).hash()
	var button := _button(top)
	if not _ok(button != null and button.get_global_rect().end.y <= table._scroll.get_global_rect().position.y,
			"compact stargazing controls stay above the actual hand"):
		return false
	if not await _capture("03-guanxing-4x3.png") or not await _tap(top) or not await _tap("Action_shu_star_done"):
		return false
	if not _ok(not _event_at("shu_stargazed", 0, {"top": 1, "bottom": expected - 1}).is_empty(), "exact committed top/bottom counts"):
		return false
	if not await _play_during(func(v: Dictionary) -> bool:
			return (v.decision.get("kind") == "play" and
				v.decision.options.any(func(o: Dictionary) -> bool: return o.action == "shu_rende")), 50):
		return false
	if not await _tap("CountrySkill0"):
		return false
	d = _view().decision
	if not _ok(d.kind == "shu_rende_peer", "actual skill button opens the peer request"):
		return false
	var peer := int(d.options[0].target)
	if not await _tap("Seat_%d" % peer):
		return false
	var cards: Array = _view().hand.slice(0, 2)
	for card: Dictionary in cards:
		if not await _tap("Hand_%d" % int(card.id)) or not await _tap("ConfirmAction"):
			return false
	if not _ok(_view().decision.selected_ids.size() == 2, "same larger hand and draft counter reflect both choices"):
		return false
	if not await _tap("Action_shu_commit") or not _cue("699_299"):
		return false
	var gift := _event_at("skill_given", 0, {"skill": "rende", "target": peer, "amount": 2})
	if not _ok(not gift.is_empty() and not gift.has("shown") and _view().decision.kind == "shu_rende_basic",
			"physical gift changes only the owner, then offers one virtual basic"):
		return false
	var wine: Array = _view().decision.options.filter(func(o: Dictionary) -> bool: return o.action == "shu_basic" and o.effective == "jiu")
	if not _ok(wine.size() == 1, "ordinary Wine is one legal basic"):
		return false
	if not await _tap("Action_shu_basic_%d" % String(wine[0].id).hash()):
		return false
	_observed.gift = gift
	_observed.wine = _event_at("use", 0, {"skill_form": "rende", "card": "jiu", "virtual": true})
	return _ok(not _observed.wine.is_empty() and _observed.wine.materials.is_empty(), "virtual Wine played from the real tabletop")


func _pindian_line(table: BOARD) -> bool:
	if not await _play_during(func(v: Dictionary) -> bool: return v.decision.get("kind") == "shu_lieren_first", 150):
		return false
	var d: Dictionary = _view().decision
	var best := {}
	for card: Dictionary in _view().hand:
		if best.is_empty() or int(card.rank) > int(best.rank):
			best = card
	if not _ok(not best.is_empty() and table._wei_compare != null and table._wei_compare.visible
			and table._wei_compare._heading.text.begins_with("烈刃"), "shared native comparison scene shows this skill, not Quhu"):
		return false
	if not await _capture("02-lieren-private.png") or not await _tap("Hand_%d" % int(best.id)) or not await _tap("ConfirmAction") or not _cue("114_46"):
		return false
	if not _ok(_view().pindian.locked and not _view().pindian.has("first") and int(_view().waiting_for) == int(d.target),
			"first pledge remains hidden until second seat accepts"):
		return false
	_session._tick()
	await _settle()
	var outcome := _event_at("shu_pindian", 0)
	if not _ok(not outcome.is_empty() and int(outcome.cards[0].id) == int(best.id)
			and table._wei_compare != null and table._wei_compare._entry.get("kind") == "shu_pindian", "correct simultaneous reveal and board overlay"):
		return false
	_observed.pindian = outcome
	if not await _capture("03-lieren-result.png"):
		return false
	if _view().decision.get("kind") == "shu_lieren_take":
		if not _ok(table._zone_picker_visible(), "winning comparison reuses the protected zone picker"):
			return false
	return true
