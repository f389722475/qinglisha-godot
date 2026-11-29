extends "res://tests/test_original_pc_mvp_live.gd"
## The original notification is represented at the presentation boundary.
## Starting and finishing this v17 game and its replay use the real session.

const SeatRank := preload("res://presentation/original_pc/table/seat_rank.gd")
const Emblem := preload("res://presentation/original_pc/rank_emblem.gd")
const Seat := preload("res://presentation/original_pc/table/seat.gd")
const RANK := "PanelArt/FrameOrigin/SourceSeatRank"
var _offer_ranks := false
var _offer_result := false


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=3926" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"actual Windows renderer and a fresh isolated lane"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	for key in LEGACY:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.card_rules_replay_path = _out.path_join("rank-v17-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	_session.changed.disconnect(_app._session_changed)
	_session.changed.connect(func(view: Dictionary) -> void:
		var display := view.duplicate(false)
		if _offer_ranks:
			display.pc_seat_rank_notice = _notice()
		if _offer_result and not view.replay and not String(view.winner).is_empty():
			display.pc_mvp_notice = {"show": true, "seatid": 0, "officallevel": 90, "officalrank": 2,
				"display_name": "本地通知样本", "mvp_score": 173}
		_app._session_changed(display))
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	Prefs.live().choose_skin("zhangfei", Portraits.variants("zhangfei")[0])
	for key in ["OfflineMode", "identity", "ModeStart"]:
		if not await _tap(key):
			return
	var limit := Time.get_ticks_msec() + 6000
	while _app._page != "picker" and Time.get_ticks_msec() < limit:
		await process_frame
	if not _ok(_app._page == "picker", "new source identity room opened"):
		return
	for key in ["FreeChoose", "Hero_zhangfei"]:
		if not await _tap(key):
			return
	var table: Control = _app._table
	if not _ok(_view().pc_identity_ruleset == C.PC_CARD_RULES and _view().seed == SEED and _view().players.size() == 4
			and table.has_node("SourceOpening") and not table._seat_rank_handled and _live_entries().is_empty(),
			"authored board opening is distinct; normal offline AI is not assigned rank"):
		return
	if not _gates():
		return
	limit = Time.get_ticks_msec() + 2100
	while table.has_node("SourceOpening") and Time.get_ticks_msec() < limit:
		await process_frame
	if not _ok(not table.has_node("SourceOpening") and _live_entries().is_empty(), "board opening leaves no rank residue"):
		return
	if "--rank-cancel" in args:
		if not await _settings_cancel():
			return
	elif not await _capture("00-rank-no-notice.png") or not await _seat_cues():
		return
	_offer_result = true
	if not _complete_real_game():
		return
	_offer_result = false
	var path := _session.card_rules_replay_path
	var raw := FileAccess.get_file_as_string(path)
	var record: Dictionary = JSON.parse_string(raw)
	if not _ok(Replay.validate_replay(record, false).ok and not raw.contains("pc_seat_rank_notice")
			and not raw.contains("pc_mvp_notice") and _live_entries().is_empty(),
			"entry and MVP flags never touch the valid replay or rule projection"):
		return
	if not await _mvp_spine():
		return
	if not await _tap("LastReplayResult"):
		return
	for _i in record.commands.size():
		_session.step_playback()
	await _settle()
	if not _ok(_view().replay and _view().replay_index == record.commands.size()
			and _live_entries().is_empty() and FileAccess.get_file_as_string(path) == raw
			and _errors.is_empty(), "actual replay reaches the same outcome without rank or writeback"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	limit = Time.get_ticks_msec() + 4000
	while Loads.live().is_processing() and Time.get_ticks_msec() < limit:
		await process_frame
	await _settle()
	var out := FileAccess.open(_out.path_join("seat-rank-live.json"), FileAccess.WRITE)
	if not _ok(out != null and not Loads.live().is_processing(), "record renderer evidence and cleanup"):
		return
	out.store_string(JSON.stringify({"status": "PASS", "fixture_notice": true, "checks": _checks,
		"captures": _view_pixels, "commands": record.commands.size(), "identity_hash": record.hash,
		"renderer": RenderingServer.get_current_rendering_method(), "engine": Engine.get_version_info().string}, "  ", true, true) + "\n")
	out.close()
	print("PC_SEAT_RANK_LIVE PASS: %d checks, %d frames" % [_checks, _frames.size()])
	quit()


func _notice() -> Dictionary:
	# Ordered only for screenshots. The presenter uses IDs, not differences
	# between network-array order and table view indices.
	return {"animationid": 3, "source_mode": 0, "seats": [
		{"seatid": 3, "officiallevel": 9, "subOfficialLevel": 0, "officialrank": 2},
		{"seatid": 1, "officiallevel": 6, "subOfficialLevel": 1, "officialrank": 0},
		{"seatid": 2, "officiallevel": 9, "subOfficialLevel": 2, "officialrank": 3},
		{"seatid": 0, "officiallevel": 4, "subOfficialLevel": 2, "officialrank": 0}]}


func _gates() -> bool:
	var v := _view().duplicate(false)
	var n := _notice()
	v.pc_seat_rank_notice = n
	var routes := SeatRank.entries(v)
	if not _ok(routes.size() == 4 and routes[0].clip == 1 and routes[0].subname == "一等"
			and routes[1].clip == 2 and routes[1].subname == "二等"
			and routes[2].clip == 3 and routes[2].rank_kind == &"marshal" and routes[2].subname.is_empty()
			and routes[3].clip == 3 and routes[3].rank_kind == &"legend" and routes[3].subname == "三等",
			"all three pinned bands, bit precedence and marshal text suppression"):
		return false
	n.source_mode = 72
	if not _ok(SeatRank.entries(v).is_empty(), "native competitive 1v2 does not show portraits"):
		return false
	n.source_mode = 50
	if not _ok(SeatRank.entries(v).is_empty(), "native ranked mode does not show portraits"):
		return false
	n.source_mode = 0
	n.animationid = 1
	if not _ok(SeatRank.entries(v).is_empty(), "animationid=1 cannot be confused with the seat lane"):
		return false
	n.animationid = 3
	v.round = 2
	if not _ok(SeatRank.entries(v).is_empty(), "late start snapshot will not draw in the middle of the match"):
		return false
	v.round = 1
	n.seats = [{"seatid": 0, "officiallevel": 2}, {"seatid": 4, "officiallevel": 9},
		{"seatid": 1, "officiallevel": "9"}, {"seatid": 0, "officialrank": 3}]
	return _ok(SeatRank.entries(v).is_empty(), "low, unknown, malformed and absent ranks never create fallback badges")


func _live_entries() -> Array[SeatRank]:
	var found: Array[SeatRank] = []
	for i in 4:
		var node := _button("Seat_%d" % i).get_node_or_null(RANK) as SeatRank
		if node != null:
			found.append(node)
	return found


func _seat_cues() -> bool:
	var before := _view()
	var table = _app._table
	_offer_ranks = true
	_session._publish()
	var entries := _live_entries()
	var limit := Time.get_ticks_msec() + 1700
	if not _ok(entries.size() == 4 and table._seat_rank_handled and not table.has_node("SourceOpening"),
			"valid independent packet drives just the visible avatars, not the board opening"):
		return false
	for i in 4:
		var node := entries[i]
		var seat: Seat = table._layout_seats[i]
		if not _ok(node.player.is_playing() and is_equal_approx(node.player.current_animation_length, 81.0 / 60.0)
				and node.get_parent().get_parent().get_parent() == seat
				and (seat.get_global_transform() * Seat.PC_PIVOT).is_equal_approx(node.global_position),
				"one-shot is anchored to the face of seat %d" % i):
			return false
	var base := entries[0].slot.get_node("BaseIcon") as Sprite2D
	var badge := entries[0].slot.get_node("RankBadge") as Sprite2D
	if not _ok(base.texture.resource_path.ends_with("/seat_rank/offical_icon_5.png")
			and badge.texture.resource_path.ends_with("/mvp/offical_icon_5.png")
			and badge.get_node("SubRank").text == "一等", "plain ranks use the configured frame and exact subrank caption"):
		return false
	var marshal := entries[2].slot.get_node("RankEmblem") as Emblem
	var legend := entries[3].slot.get_node("RankEmblem") as Emblem
	if not _ok(marshal.get_meta("rank_kind") == &"marshal" and legend.get_meta("rank_kind") == &"legend"
			and marshal._pose.ticks() == 199 and legend._pose.ticks() == 199,
			"both source Spine streams, distinct from ordinary art, are decoded"):
		return false
	var pulse := (entries[1].get_node("NativeRankArt/N1") as MultiMeshInstance2D)
	var early := pulse.transform
	var focus := root.gui_get_focus_owner()
	_session._publish()
	if not _ok(_live_entries() == entries and _view().revision == before.revision
			and root.gui_get_focus_owner() == focus, "repeat snapshot does not restart effects or disturb input"):
		return false
	while entries[0].player.current_animation_position < 0.41 and Time.get_ticks_msec() < limit:
		await process_frame
	if not _ok(pulse.multimesh.visible_instance_count > 0 and not early.is_equal_approx(pulse.transform)
			and marshal._layers.any(func(part: Node2D) -> bool: return part.visible and not part.run.is_empty()),
			"the moved emitter actually draws live seeded particles; the marshal geometry is nonempty"):
		return false
	if not await _capture("01-seat-ranks-wide.png"):
		return false
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	await _settle()
	if not _ok(entries[1].is_inside_tree() and entries[1].is_visible_in_tree()
			and (table._layout_seats[1].get_global_transform() * Seat.PC_PIVOT).is_equal_approx(entries[1].global_position)
			and root.size == WIDER, "active notice keeps the same avatar attachment during a 20:9 resize"):
		return false
	if not await _capture("02-seat-ranks-20x9.png"):
		return false
	while not _live_entries().is_empty() and Time.get_ticks_msec() < limit:
		await process_frame
	if not _ok(_live_entries().is_empty() and _view().revision == before.revision
			and _view().decision == before.decision, "animation clears itself without advancing rule phase or cursor"):
		return false
	_session._publish()
	_offer_ranks = false
	if not _ok(_live_entries().is_empty(), "a consumed packet is not shown a second time"):
		return false
	return true


func _settings_cancel() -> bool:
	var revision := int(_view().revision)
	_offer_ranks = true
	_session._publish()
	if not _ok(_live_entries().size() == 4, "fresh seat effects started"):
		return false
	_app._open_menu("options", "display")
	await _settle()
	if not _ok(_app._table._settings_open and _live_entries().is_empty(), "actual display menu stops every running badge and particle host"):
		return false
	_app._close_settings()
	await _settle()
	_session._publish()
	_offer_ranks = false
	return _ok(not _app._table._settings_open and _live_entries().is_empty() and _view().revision == revision,
		"returning from options does not revive a cue or change the match")


func _mvp_spine() -> bool:
	var result: Control = _app._table.original_pc_result
	var mvp: Control = result._showcase
	if not _ok(mvp != null and mvp._intro.visible, "valid fixture reached separate MVP scene"):
		return false
	var limit := Time.get_ticks_msec() + 3600
	while mvp._intro.visible and Time.get_ticks_msec() < limit:
		await process_frame
	var legendary := mvp._loop.get_node_or_null("RankSlot/RankEmblem") as Emblem
	if not _ok(mvp._loop.visible and legendary != null and legendary.get_meta("rank_kind") == &"legend"
			and legendary.is_processing() and not mvp._loop.has_node("RankSlot/RankBadge"),
			"same retail legendary asset fills the MVP repeat slot, not a guessed ordinary rank"):
		return false
	var at := legendary._tick
	await create_timer(0.2).timeout
	if not _ok(at != legendary._tick, "MVP special emblem advances on the real render loop"):
		return false
	Prefs.live().choose_motion("off")
	if not _ok(not legendary.is_processing() and legendary._tick == Emblem.STILL_TICK
			and not mvp._loop_action.is_playing(), "motion off freezes badge and MVP independently"):
		return false
	if not await _capture("03-native-special-mvp.png") or not await _tap("MvpContinue", true):
		return false
	return _ok(result._showcase == null and _button("LastReplayResult").is_visible_in_tree(),
		"closing the MVP restores the result and ends its rank renderer")
