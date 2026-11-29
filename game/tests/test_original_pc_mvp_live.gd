extends "res://tests/test_original_pc_cards_live.gd"
## Natural v17 match and its own replay, with either a real offline report
## or a fixture passed at the presentation boundary (never into the kernel).

const MvpData := preload("res://presentation/original_pc/result/mvp_data.gd")
const Portraits := preload("res://appearance/skin_library.gd")
var _fixture := false
var _view_pixels := {}
var _dispose_deadline := 0


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	_fixture = "--mvp-fixture" in args
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=3926" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"actual Windows renderer, isolated preferences, unique proof directory"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	for key in LEGACY:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.card_rules_replay_path = _out.path_join("mvp-v17-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	Prefs.live().choose_skin("zhangfei", Portraits.variants("zhangfei")[0] if _fixture else "")
	if _fixture:
		_session.changed.disconnect(_app._session_changed)
		_session.changed.connect(func(view: Dictionary) -> void:
			var visible_at := view.duplicate(false)
			if not view.replay and not String(view.winner).is_empty():
				visible_at.pc_mvp_notice = _sample_notice()
			_app._session_changed(visible_at))
	for key in ["OfflineMode", "identity", "ModeStart"]:
		if not await _tap(key):
			return
	var limit := Time.get_ticks_msec() + 6000
	while _app._page != "picker" and Time.get_ticks_msec() < limit:
		await process_frame
	if not _ok(_app._page == "picker", "entry reached the ordinary picker"):
		return
	for key in ["FreeChoose", "Hero_zhangfei"]:
		if not await _tap(key):
			return
	if not _ok(_view().pc_identity_ruleset == C.PC_CARD_RULES and _view().seed == SEED
			and _view().players[0].hero == "zhangfei" and MvpData.from_local_events(_view()).is_empty(),
			"normal v17 deal: no MVP or offline report before settlement"):
		return
	if not _complete_real_game():
		return
	var path := _session.card_rules_replay_path
	var raw := FileAccess.get_file_as_string(path)
	var record: Dictionary = JSON.parse_string(raw)
	if not _ok(Replay.validate_replay(record, false).ok and not raw.contains("pc_mvp_notice"),
			"natural legal game is already saved before any overlay; notice never enters replay"):
		return
	var result: Control = _app._table.original_pc_result
	if not _check_gates(_view()) or not await _showcase(result):
		return
	if not _ok(FileAccess.get_file_as_string(path) == raw and _errors.is_empty(), "no animation access wrote the record"):
		return
	if not await _tap("LastReplayResult"):
		return
	for i in record.commands.size():
		_session.step_playback()
	await _settle()
	if not _ok(_view().replay and _view().replay_index == record.commands.size()
			and not _view().winner.is_empty() and not _button("LocalShowcaseResult").is_visible_in_tree()
			and _app.find_child("SourceMvp", true, false) == null and FileAccess.get_file_as_string(path) == raw,
			"real replay reaches result without auto, manual or persisted MVP and never rewrites the original"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	_dispose_deadline = Time.get_ticks_msec() + 4000
	while Loads.live().is_processing() and Time.get_ticks_msec() < _dispose_deadline:
		await process_frame
	await _settle()
	var file := FileAccess.open(_out.path_join("mvp-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "readback and cleanup"):
		return
	file.store_string(JSON.stringify({"status": "PASS", "fixture_notice": _fixture, "checks": _checks,
		"captures": _view_pixels, "commands": record.commands.size(), "identity_hash": record.hash,
		"renderer": RenderingServer.get_current_rendering_method(), "engine": Engine.get_version_info().string}, "  ", true, true) + "\n")
	file.close()
	print("PC_MVP_LIVE PASS: %s, %d checks, %d frames" % ["notice-fixture" if _fixture else "offline-report", _checks, _frames.size()])
	quit()


func _sample_notice() -> Dictionary:
	return {"show": true, "seatid": 0, "display_name": "本地通知样本",
		"mvp_score": 173, "stars": 3, "max_stars": 4, "officallevel": 50, "officalrank": 0,
		"scoreDetails": [{"score": 24, "isBest": true}, {"score": 5}, {"score": 12}, {"score": 135}, {"score": -3}]}


func _check_gates(view: Dictionary) -> bool:
	var fixture := view.duplicate(false)
	fixture.pc_mvp_notice = _sample_notice()
	var accepted := MvpData.from_notice(fixture)
	if not _ok(accepted.retail and accepted.seat == 0 and accepted.score == 173 and accepted.rows.size() == 5
			and accepted.rows[0] == {"label": "攻击分数", "value": 24, "best": true} and accepted.rows[4].value == -3,
			"score/details are translated only from the provided sample; retail rows match the PC schema"):
		return false
	for mode in ["dianjiang", "guozhan", "junwei", "shanhai", "cmpt1v2"]:
		fixture.mode_id = mode
		if not _ok(MvpData.from_notice(fixture).is_empty() and MvpData.from_local_events(fixture).is_empty(),
				"not a universal settlement substitution: " + mode):
			return false
	fixture.mode_id = "identity"
	fixture.pc_mvp_notice.show = false
	if not _ok(MvpData.from_notice(fixture).is_empty(), "skip or delay in the mode policy is not an automatic view"):
		return false
	fixture.pc_mvp_notice = _sample_notice()
	fixture.pc_mvp_notice.seatid = 25
	if not _ok(MvpData.from_notice(fixture).is_empty(), "unknown claimant cannot reveal a view"):
		return false
	fixture.pc_mvp_notice = {"show": true, "seatid": 0}
	var neutral := MvpData.from_notice(fixture)
	if not _ok(not neutral.is_empty() and not neutral.has("score") and not neutral.has("rank_icon")
			and neutral.rows.is_empty() and neutral.max_stars == 0, "missing info is not replaced with fictional scores or badges"):
		return false
	fixture.pc_mvp_notice.officallevel = 90
	fixture.pc_mvp_notice.officalrank = 1
	var special := MvpData.from_notice(fixture)
	return _ok(special.rank_kind == &"marshal" and not special.has("rank_icon"),
		"marshal flag selects the original separate rank slot, not an ordinary badge")


func _complete_real_game() -> bool:
	var sim = _session._kernel
	for i in range(650):
		if sim.finished():
			_session._publish()
			return _ok(not _view().winner.is_empty() and sim.audit_zones().is_empty(),
				"all seats played valid AI commands to a genuine outcome")
		var who: int = sim.waiting_seat()
		var view: Dictionary = sim.view_for(who)
		var pick := AI.pick(view)
		if pick.is_empty() or not sim.submit(who, view.decision.request_id, view.revision, pick.id).ok:
			return _ok(false, "AI failed to find a legal action")
	return _ok(false, "single bounded game unexpectedly unfinished")


func _showcase(result: Control) -> bool:
	var impact := _app.find_child("ImpactFx", true, false) as AudioStreamPlayer
	if not _ok(result.visible and result.get_node("Actions/LocalShowcaseResult").visible and
			(result._showcase != null) == _fixture and result.result_sound_deferred() == _fixture,
			"offline needs a click; a valid notice shows up before ordinary result"):
		return false
	if not _fixture:
		if not await _tap("LocalShowcaseResult"):
			return false
		# Independently sum the natural events for the displayed report.
		var damage := 0
		var played := 0
		for event: Dictionary in _view().events:
			if event.kind == "use" and event.get("actor") == 0:
				played += 1
			if event.kind == "damage" and event.actor == 0 and event.target != 0:
				damage += int(event.amount)
		if not _ok(result._report.rows[0].value == damage and result._report.rows[4].value == played
				and not result._report.has("score"), "local tally is exact and clearly no invented technology score"):
			return false
	var mvp: Control = result._showcase
	var close := _button("MvpContinue")
	if not _ok(mvp._family == ("full" if _fixture else "small") and mvp._intro.visible and mvp._intro_action.is_playing()
			and impact.playing and impact.stream.resource_path.ends_with("/mvp/Mvp.mp3")
			and close.has_focus() and not _button("FinishedLeave").is_visible_in_tree(),
			"portrait-driven family, authored intro, real MVP cue, independent input and focus"):
		return false
	var current_at := mvp._intro_action.current_animation_position as float
	await create_timer(0.34).timeout
	if not _ok(mvp._intro.visible and mvp._intro_action.current_animation_position > current_at,
			"entry clock actually advances on the Windows renderer"):
		return false
	var limit := Time.get_ticks_msec() + 3300
	while mvp._intro.visible and Time.get_ticks_msec() < limit:
		await process_frame
	if not _ok(mvp._loop.visible and not mvp._intro.visible and mvp._loop_action.is_playing()
			and is_equal_approx(mvp._loop_action.current_animation_length, 50.0 / 60.0),
			"106-tick entry hands off to the source 50-tick loop"):
		return false
	var score: Label = mvp._loop.get_node_or_null("NameSlot/TechScore")
	var rank_badge: TextureRect = mvp._loop.get_node_or_null("RankSlot/RankBadge")
	if not _ok(rank_badge == null if not _fixture else (rank_badge != null
			and rank_badge.texture.resource_path.ends_with("/offical_icon_6.png")),
			"only real rank fields from the notice bind the original ordinary badge atlas"):
		return false
	var face: TextureRect = mvp._loop.get_node("HeroCard/PresentedPortrait/Face")
	if not _ok((score != null and score.text == "技术分：173" if _fixture else score == null)
			and face.texture == _app._table._layout_seats[0]._portrait.texture,
			"actual selected art is captured without resetting the skin; no score label offline"):
		return false
	if not await _capture("01-result-mvp-wide.png"):
		return false
	Prefs.live().choose_motion("off")
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	await _settle()
	var scale_px := (root.get_stretch_transform() * close.get_global_transform()).get_scale().abs()
	if not _ok(not mvp._loop_action.is_playing() and mvp._loop.visible and close.size.y * scale_px.y >= 43.8,
			"20:9 motion-off keeps the static native art and 44px continue control"):
		return false
	if not await _capture("02-result-mvp-20x9.png") or not await _tap("MvpContinue", true):
		return false
	var after := result.get_node("Actions/FinishedLeave") as Button
	if not _ok(result._showcase == null and not result.result_sound_deferred() and after.is_visible_in_tree()
			and result.get_node("Panel").visible, "continue restores the unchanged settlement/list/actions"):
		return false
	if _fixture:
		if not _ok(impact.playing and impact.stream.resource_path.contains("/original_pc/result/"),
				"terminal Win/Fail plays once after fixture MVP, not concurrently"):
			return false
	else:
		if not _ok(not impact.playing and _button("LocalShowcaseResult").has_focus(),
				"local report sound stopped, normal outcome not replayed and focus returned"):
			return false
		Prefs.live().choose_audio_level("effects", 0)
		if not await _tap("LocalShowcaseResult") or not _ok(not impact.playing, "zero effects volume suppresses MVP cue"):
			return false
		if not await _tap("MvpContinue"):
			return false
	return await _capture("03-returned-outcome.png")


func _capture(name_at: String) -> bool:
	if not await super._capture(name_at):
		return false
	_view_pixels[name_at] = [root.size.x, root.size.y]
	return _ok(root.size.x > root.size.y, "landscape framebuffer " + name_at)
