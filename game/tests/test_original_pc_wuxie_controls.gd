extends SceneTree
## Main native PC candidate, real Windows input, session and public playback.

const Scene := preload("res://presentation/original_pc/table/native_primary_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const Kernel := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const C := preload("res://content/identity_catalog.gd")
const PASS := "pass:-1:-1::"
const BASE := Vector2i(1334, 750)
const NARROW := Vector2i(540, 420)

var _out := ""
var _checks := 0
var _app: App
var _session: Session
var _table: Control
var _sim: Kernel
var _commands: Array[Array] = []
var _captures: Array[String] = []
var _geometry: Array[Dictionary] = []
var _errors: Array[String] = []
var _audio_stream := ""
var _native_record := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty() and DirAccess.get_directories_at(_out).is_empty(),
			"Windows renderer, isolated preferences and a fresh evidence destination"):
		return
	root.unresizable = true
	root.size = BASE
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.pc_identity_replay_path = _out.path_join("native-last.json")
	_session.replay_path = _out.path_join("legacy-last.json")
	_session.storage_error.connect(func(msg: String) -> void: _errors.append(msg))
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	Prefs.live().choose_identity_opening_redraw("disabled")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 70)
	Prefs.live().choose_aspect("auto")
	await _settle()
	if not _normal_entry() or not await _ignore_chain():
		return
	var record := _native_record
	if not await _playback(record):
		return
	if not _ok(_errors.is_empty() and not FileAccess.file_exists(_session.pc_identity_replay_path)
			and not FileAccess.file_exists(_session.replay_path), "no diagnostics or disk writes to real recordings"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var loads := Loads.live()
	var cutoff := Time.get_ticks_msec() + 2000
	while loads.is_processing() and Time.get_ticks_msec() < cutoff:
		await process_frame
	await _settle()
	if not _ok(not loads.is_processing(), "drain scene loads on exit"):
		return
	var f := FileAccess.open(_out.path_join("native-wuxie.json"), FileAccess.WRITE)
	if not _ok(f != null, "write receipt"):
		return
	f.store_string(JSON.stringify({
		"status":"PASS", "engine":Engine.get_version_info().string, "display":DisplayServer.get_name(),
		"checks":_checks, "captures":_captures, "geometry":_geometry, "local_inputs":_commands,
		"card_voice":_audio_stream, "fixture":record,
	}, "  ", true, true) + "\n")
	f.close()
	print("ORIGINAL_PC_WUXIE_CONTROLS PASS: %d assertions · %d local commands · %d real frames" %
		[_checks, _commands.size(), _captures.size()])
	quit()


func _normal_entry() -> bool:
	_app._start_match(521, "zhangfei")
	if not _ok(_session.pc_identity_aoe and _session._kernel != null
			and _session._kernel.replay_record().ruleset == C.PC_AOE_RULESET
			and _session._replay_path_for("identity") == _session.pc_identity_replay_path,
			"entry uses the expanded native rules and a separate writable replay path"):
		return false
	var deck: Array = _session._kernel._cards
	return _ok(deck.any(func(c: Dictionary) -> bool: return c.type == "nanman")
		and deck.any(func(c: Dictionary) -> bool: return c.type == "wanjian"),
		"both source card faces are genuinely in the normal playable deck")


func _ignore_chain() -> bool:
	var spec := ["nanman","nanman","wuzhong","guohe","wuxie","tao","tao","tao",
		"tao","tao","tao","tao","wuxie","sha","tao","tao"]
	var deck := []
	for name_at in spec:
		deck.append(["club", 7, name_at])
	for i in 22:
		deck.append(["spade", i % 13 + 1, "guohe"])
	var setup := {"roles":["zhong","zhu","nei","fan"],
		"heroes":["zhangfei","ganning","zhaoyun","caocao"], "deck":deck}
	_sim = Kernel.new()
	if not _ok(_sim.start_match(521, "zhangfei", setup, "disabled", true), "start fixed rules at the real session boundary"):
		return false
	_app._new_table()
	_session._begin_live(_sim, "identity")
	_session._timer.stop()
	_table = _app._table
	_table.choice_requested.connect(func(req: int, rev: int, id: String) -> void: _commands.append([req, rev, id]))
	if not _remote(1, "use", 0) or not _remote(2, "pass"):
		return false
	var first := _view()
	var active := int(first.card_use)
	var player := _app.find_child("CardFx", true, false) as AudioStreamPlayer
	_audio_stream = player.stream.resource_path if player.stream != null else ""
	if not _ok(_audio_stream.ends_with("original_pc/aoe/card_9_1.mp3")
			and first.decision.target == 2 and first.decision.card_use == active,
			"real use supplies original voice and a public per-use token"):
		return false
	if not await _geometry_check("wide") or not await _capture("01-native-wide.png"):
		return false
	if not await _press("RoundMenuButton"):
		return false
	if not _ok(_table._round_open() and not _node("Round_wuxie").is_visible_in_tree()
			and _view().revision == first.revision, "native clock has no match-wide Liuli toggle"):
		return false
	_key(KEY_ESCAPE)
	Prefs.live().choose_aspect("9:20")
	root.size = NARROW
	await _settle()
	if not await _geometry_check("9:20") or not await _capture("02-native-9x20.png"):
		return false
	if not await _press("SkipCurrentWuxie", true, true):
		return false
	if not _ok(_view().revision == first.revision and _table._ignored_card_use < 0,
			"a cancelled touch neither arms the skip nor submits a choice"):
		return false
	if not await _press("SkipCurrentWuxie", true):
		return false
	if not _ok(_view().revision == first.revision + 1 and _sim.waiting_seat() == 2
			and _commands == [[first.decision.request_id, first.revision, PASS]]
			and _view().hand == first.hand and _table._ignored_card_use == active,
			"the source button submits exactly the offered cancel and does not spend the selected card"):
		return false
	if not _remote(2, "respond", 4):
		return false
	var next := _view()
	if not _ok(next.decision.kind == "counter" and next.decision.target == 3 and next.decision.negated
			and next.card_use == active and _table._prompt.text.contains("本轮忽略")
			and _node("SkipCurrentWuxie") == null and _node("Action_pass") == null,
			"same card, different recipient: queued pass without duplicate controls"):
		return false
	if not await _capture("03-same-card-auto-pass.png"):
		return false
	_app._confirm_leave()
	await create_timer(0.80).timeout
	if not _ok(_app._exit_dialog.visible and _table._auto_timer.is_stopped()
			and _view().revision == next.revision, "real modal freezes the pending native pass"):
		return false
	_key(KEY_ESCAPE)
	if not _ok(await _revision(next.revision + 1), "closing the modal releases exactly one pass"):
		return false
	var own := _view()
	if not _ok(own.card_use == active and own.decision.target == 0 and not own.decision.negated
			and own.players[2].hp == 3 and own.players[3].hp == 4
			and _commands.back() == [next.decision.request_id,next.revision,PASS]
			and not own.public_ordering_ids.has(4), "Wuxie parity and ordering are independent per recipient"):
		return false
	await create_timer(0.79).timeout
	if not _ok(_view().revision == own.revision and _node("SkipCurrentWuxie") == null
			and _node("Action_pass") != null and not (_node("Hand_12") as Button).disabled,
			"self-target stays interactive; no timed acceptance and no second skip button"):
		return false
	if not await _capture("04-self-still-manual.png") or not await _press("Action_pass"):
		return false
	if not _ok(_view().decision.kind == "aoe_sha" and _view().players[0].hp == 4
			and _node("SkipCurrentWuxie") == null, "rejecting Wuxie still requires the real Nanman Sha response"):
		return false
	if not await _press("Hand_13") or not await _press("ConfirmAction"):
		return false
	if not _ok(_sim.waiting_seat() == 1 and not _view().has("card_use")
			and _table._ignored_card_use < 0 and _view().public_ordering_ids.is_empty()
			and _sim.audit_zones().is_empty(), "successful Sha settles the first root and clears ignore"):
		return false
	if not _remote(1, "use", 1):
		return false
	if not _ok(_view().decision.target == 2 and _view().card_use != active and _node("SkipCurrentWuxie") != null
			and _table._auto_timer.is_stopped(), "second card with the same name has a fresh offer"):
		return false
	# Consume the held Wuxie on target 2 of the second card. This traverses the
	# real click controls without arming ignore; remaining recipients resolve.
	if not await _press("Hand_12") or not await _press("ConfirmAction"):
		return false
	if _view().decision.get("kind") == "rescue":
		if not await _press("Action_pass"):
			return false
	_native_record = _sim.replay_record()
	# Start fresh to show that a different single-target trick is never eligible.
	var single := setup.duplicate(true)
	single.deck[0][2] = "wuzhong"
	_sim = Kernel.new()
	if not _ok(_sim.start_match(521, "zhangfei", single, "disabled", true), "single-target comparison fixture"):
		return false
	_session._begin_live(_sim, "identity")
	_session._timer.stop()
	if not _remote(1, "use", 0) or not _remote(2, "pass"):
		return false
	return _ok(_view().decision.kind == "counter" and _node("SkipCurrentWuxie") == null
		and _node("Action_pass") != null and _view().decision.effect == "wuzhong"
		and not _view().has("card_use"), "single-target Wuxie always stays ordinary")


func _playback(record: Dictionary) -> bool:
	var replica := Replay.start_record(record, true)
	if not _ok(replica != null and Replay.validate_replay(record, true).ok, "native replay codec verifies the exact commands"):
		return false
	_session.stop()
	_session._kernel = replica
	_session._record = record
	_session._mode = "replay"
	_session._publish()
	var index: int = _view().replay_index
	if not await _press("ReplayStep"):
		return false
	for _i in range(1, record.commands.size()):
		_session.step_playback()
	return _ok(_view().replay_index == record.commands.size() and index == 0
		and _table._ignored_card_use < 0 and _node("SkipCurrentWuxie") == null
		and replica.fingerprint() == record.hash, "read-only replay executes commands, never the live skip policy")


func _view() -> Dictionary:
	return _session.current_view()


func _node(which: String) -> Control:
	return _table.find_child(which, true, false) as Control


func _remote(seat: int, verb: String, card := -1) -> bool:
	var d: Dictionary = _sim.view_for(seat).decision
	for op: Dictionary in d.get("options", []):
		if op.action == verb and (card < 0 or op.card == card):
			if not _ok(_sim.submit(seat, d.request_id, d.revision, op.id).ok
					and _sim.audit_zones().is_empty(), "legal remote command; zones conserved"):
				return false
			_session._publish()
			_session._timer.stop()
			return true
	return _ok(false, "missing remote %s:%d for seat %d: %s" % [verb,card,seat,d])


func _geometry_check(preset: String) -> bool:
	await _settle()
	var skip := _node("SkipCurrentWuxie")
	var cancel := _node("Action_pass")
	var confirm := _node("ConfirmAction")
	var convert := root.get_stretch_transform()
	if not _ok(skip != null and cancel != null and confirm != null and skip._word == &"game_btn_txt_ignore",
			"source ink, confirm and ordinary pass exist"):
		return false
	var bounds: Rect2 = convert * _table.get_global_rect()
	var rects: Array[Rect2] = [convert*skip.get_global_rect(), convert*confirm.get_global_rect(), convert*cancel.get_global_rect()]
	for i in rects.size():
		var rect: Rect2 = rects[i]
		if not _ok(bounds.grow(0.3).encloses(rect) and rect.size.y >= 43.75 and rect.size.x >= 43.75,
				"44px responsive target at %s: %s within %s" % [preset, rect, bounds]):
			return false
		for j in range(i+1, rects.size()):
			if not _ok(not rect.intersects(rects[j]), "action targets do not overlap"):
				return false
	var two_rows := rects[0].position.y > rects[1].position.y and is_equal_approx(rects[0].position.y, rects[2].position.y)
	if not _ok(two_rows if preset == "9:20" else rects[0].position.x < rects[1].position.x,
			"secondary actions share a row on 9:20; source ignore stays left on wide screens"):
		return false
	_geometry.append({"preset":preset,"window":[root.size.x,root.size.y],"ignore_hit":[rects[0].size.x,rects[0].size.y]})
	return true


func _press(which: String, touch := false, cancel := false) -> bool:
	await _settle()
	var button := _node(which) as BaseButton
	if not _ok(button != null and button.is_visible_in_tree() and not button.disabled, "eligible widget "+which):
		return false
	var at := button.get_global_rect().get_center()
	for pressed in [true,false]:
		if touch:
			var e := InputEventScreenTouch.new()
			e.window_id = root.get_window_id()
			e.index = 0
			e.pressed = pressed
			e.canceled = not pressed and cancel
			e.position = root.get_stretch_transform() * at
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			await process_frame
		else:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			e.pressed = pressed
			e.position = at
			e.global_position = at
			root.push_input(e, true)
	await _settle()
	return true


func _key(key: Key) -> void:
	for press in [true,false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.pressed = press
		root.push_input(e,true)


func _revision(value: int) -> bool:
	var cutoff := Time.get_ticks_msec() + 1800
	while int(_view().revision) < value and Time.get_ticks_msec() < cutoff:
		await process_frame
	return int(_view().revision) == value


func _settle() -> void:
	for _i in 4:
		await process_frame


func _capture(title: String) -> bool:
	await RenderingServer.frame_post_draw
	var bitmap := root.get_texture().get_image()
	if not _ok(bitmap.get_size() == root.size and bitmap.save_png(_out.path_join(title)) == OK, "framebuffer "+title):
		return false
	_captures.append(title)
	return true


func _ok(result: bool, description: String) -> bool:
	_checks += 1
	if not result:
		push_error("ORIGINAL_PC_WUXIE_CONTROLS FAIL [%d]: %s" % [_checks, description])
		quit(1)
	return result
