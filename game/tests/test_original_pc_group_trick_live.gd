extends SceneTree
## A live human uses the two original PC full-table effects through MatchSession.

const Scene := preload("res://presentation/original_pc/table/native_primary_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Rules := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const BASE := Vector2i(1334, 750)
const NARROW := Vector2i(540, 420)
var _out := ""
var _checks := 0
var _app: App
var _session: Session
var _table: Control
var _fx: Control
var _starts: Array[Dictionary] = []
var _snapshots: Array[String] = []
var _errors: Array[String] = []
var _profile: Array[float] = []
var _replay_record: Dictionary = {}
var _latest_card := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _need(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and "--seed=1141" in OS.get_cmdline_user_args()
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty(), "isolated Windows run"):
		return
	root.unresizable = true
	root.size = BASE
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.replay_path = _out.path_join("no-write-legacy.json")
	_session.pc_identity_replay_path = _out.path_join("no-write-native.json")
	_session.storage_error.connect(_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_identity_opening_redraw("disabled")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	await _settle()
	if not _need(not ResourceLoader.has_cached(_asset("nanman")) and not ResourceLoader.has_cached(_asset("wanjian")),
			"title loads neither group effect"):
		return
	if not await _normal_start():
		return
	if not await _battle("nanman", "full", false, false) or not await _battle("wanjian", "full", false, true):
		return
	if (not await _battle("wanjian", "off", false, false) or not await _battle("nanman", "reduced", false, false)
			or not await _battle("wanjian", "full", true, false)):
		return
	if not await _replay():
		return
	if not _need(_errors.is_empty() and not FileAccess.file_exists(_session.replay_path)
			and not FileAccess.file_exists(_session.pc_identity_replay_path), "fixtures do not touch real saves"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	if not _need(await _loads(), "existing asset loader drained on exit"):
		return
	_profile.sort()
	var report := {"status":"PASS","assertions":_checks,"starts":_starts,"screens":_snapshots,
		"window_frame_interval_p95_ms":_profile[floori((_profile.size()-1)*0.95)],
		"frame_interval_samples":_profile.size(), "replay_hash":_replay_record.hash,
		"real_replay_commands":_replay_record.commands.size(),
		"renderer":RenderingServer.get_current_rendering_method(),"engine":Engine.get_version_info().string}
	var file := FileAccess.open(_out.path_join("group-trick-live.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  ",true,true)+"\n")
	file.close()
	print("ORIGINAL_PC_GROUP_TRICK_LIVE PASS: ",_checks," assertions, ", _starts.size(), " starts, ",_snapshots.size()," screenshots")
	quit()


func _match(card: String) -> Rules:
	var deck := [ ["spade", 7, card], ["heart", 7, "tao"], ["heart", 8, "tao"], ["heart", 9, "tao"] ]
	for i in 35:
		deck.append(["club", i%13+1, "tao"])
	var setup := {"roles":["zhu","fan","zhong","nei"], "heroes":["zhangfei","ganning","zhaoyun","guanyu"], "deck":deck}
	var sim := Rules.new()
	return sim if sim.start_match(61,"zhangfei",setup,"disabled",true) else null


func _normal_start() -> bool:
	for action in ["OfflineMode", "identity", "ModeStart"]:
		if not await _tap(action):
			return false
	var deadline := Time.get_ticks_msec() + 5000
	while _app._page != "picker" and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _need(_app._page == "picker" and not ResourceLoader.has_cached(_asset("wanjian")),
			"ordinary hero picker also remains free of group-effect assets"):
		return false
	if not await _tap("FreeChoose") or not await _tap("Hero_zhangfei"):
		return false
	var view := _session.current_view()
	if not _need(view.seed == 1141 and view.pc_group_tricks and view.players[0].role == "zhu"
			and view.hand.any(func(c: Dictionary) -> bool: return c.type == "nanman")
			and view.hand.any(func(c: Dictionary) -> bool: return c.type == "wanjian"),
			"shuffled play, without fixture injection, has both test cards"):
		return false
	_table = _app._table
	_table.source_group_trick_played.connect(_on_started)
	if not _need(await _loads(), "newly mounted live game prefetch"):
		return false
	var first: Dictionary = view.hand.filter(func(c: Dictionary) -> bool: return c.type == "nanman").front()
	if not await _tap("Hand_%d" % int(first.id)) or not await _tap("ConfirmAction"):
		return false
	return _need(_starts.size() == 1 and _starts.back().card == "nanman" and _session.current_view().revision == view.revision+1,
			"title to selection to actual use through the ordinary replayable deck")


func _begin(sim: Rules) -> void:
	_session.stop()
	_app._new_table()
	_table = _app._table
	_table.source_group_trick_played.connect(_on_started)
	_session._begin_live(sim,"identity")
	_session._timer.stop()


func _on_started(sequence: int, card: StringName, length: float) -> void:
	_starts.append({"seq":sequence,"card":String(card),"seconds":length,"aspect":Prefs.live().aspect,
		"replay":_session.current_view().replay})


func _battle(card: String, motion: String, fast: bool, narrow: bool) -> bool:
	Prefs.live().choose_motion(motion)
	Prefs.live().choose_aspect("9:20" if narrow else "auto")
	root.size = NARROW if narrow else BASE
	_session.set_fast(fast)
	var sim := _match(card)
	if not _need(sim != null, "fixed fixture starts"):
		return false
	_begin(sim)
	if not _need(await _loads(), "selected local assets available"):
		return false
	var echo := _starts.size()
	var start := sim.view_for(0)
	var on := motion == "full" and not fast
	if not await _tap("Hand_0",narrow) or not await _tap("ConfirmAction",narrow):
		return false
	if not _need(sim.view_for(0).revision == start.revision + 1 and sim.audit_zones().is_empty()
			and not sim.view_for(0).hand.any(func(c: Dictionary) -> bool: return c.id == 0), "real card leaves hand through kernel"):
		return false
	var player := _app.find_child("CardFx",true,false) as AudioStreamPlayer
	var sound := "card_%d_1.mp3" % (9 if card == "nanman" else 10)
	if not _need(player.stream != null and player.stream.resource_path.ends_with(sound),
			"ordinary retail card voice still selected, independent of visual mode"):
		return false
	_latest_card = card
	_fx = _table.find_child("OriginalPCGroupTrick",true,false) as Control
	if not on:
		await create_timer(0.12).timeout
		return _need(_starts.size() == echo and (_fx == null or not _fx.is_processing()),
			"no past or pending animation with %s / fast=%s" % [motion,fast])
	if not _need(_starts.size() == echo+1 and _starts.back().card == card and _fx.is_processing(),
			"one full-table clip per ordinary use, never per affected seat"):
		return false
	if not _need(_fx.clip_contents and _fx.get_mouse_filter_with_override() == Control.MOUSE_FILTER_IGNORE
			and _fx.get_global_rect().is_equal_approx(_table.get_global_rect())
			and _fx._pivot.position.is_equal_approx(_table.size * 0.5), "safe board bounds, center and no input interception"):
		return false
	if not await _visible_frame(card+"-live.png",0.44):
		return false
	var before_menu := int(sim.view_for(0).revision)
	# While the animation is still visible, interaction through it remains live.
	if not await _tap("RoundMenuButton",narrow) or not _need(_table._round_open() and not _fx.is_processing()
			and sim.view_for(0).revision == before_menu, "actual round overlay cancels current animation without changing rules"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	if not _need(not _fx.is_processing() and _starts.size() == echo+1, "dismiss does not restart a previous animation"):
		return false
	# Use the same card from a fresh initialized table for the completion case.
	_begin(_match(card))
	if not _need(await _loads(), "restarted fixture has its own load delivery"):
		return false
	if not await _tap("Hand_0",narrow) or not await _tap("ConfirmAction",narrow):
		return false
	_fx = _table.find_child("OriginalPCGroupTrick",true,false)
	var cutoff := Time.get_ticks_msec() + 2250
	var last := Time.get_ticks_usec()
	while _fx.is_processing() and Time.get_ticks_msec() < cutoff:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		_profile.append((now-last)/1000.0)
		last = now
	if not _need(_starts.size() == echo+2 and _fx._tick == -1 and not _fx._pivot.visible
			and not _fx.is_processing(), "normal completion hides clip without looping"):
		return false
	# A paused recording and ongoing playback have separate expectations.
	if card == "wanjian":
		_replay_record = _session._kernel.replay_record()
	return true


func _replay() -> bool:
	var record := _replay_record
	if not _need(record.commands.size() == 1 and Replay.validate_replay(record,true).ok, "exact live command replays as fixture"):
		return false
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	_session.set_fast(false)
	root.size = BASE
	_session.stop()
	_app._new_table()
	_table = _app._table
	_table.source_group_trick_played.connect(_on_started)
	_session._kernel = Replay.start_record(record,true)
	_session._record = record
	_session._mode = "replay"
	_session._publish()
	var was := _starts.size()
	if not await _tap("ReplayStep") or not _need(_session.current_view().replay_index == 1
			and _starts.size() == was and _session._kernel.fingerprint() == record.hash,
			"real single step consumes stored choice, not stale animation"):
		return false
	# Play the same one-command record through the real session event route,
	# while controlling the scheduler because the next fixture is measured.
	_session.stop()
	_app._new_table()
	_table = _app._table
	_table.source_group_trick_played.connect(_on_started)
	_session._kernel = Replay.start_record(record,true)
	_session._record = record
	_session._mode = "replay"
	_session._publish()
	if not await _tap("ReplayToggle") or not _need(await _loads() and _session.current_view().playing,
			"playback warms the clip on its own board"):
		return false
	# Add a valid following command, so this test is not tied to end-of-stream
	# pause logic; the full use must reappear on the first running step.
	var rules: Rules = Replay.start_record(record,true)
	var c: Dictionary = record.commands[0]
	rules.submit(c.actor,c.request_id,c.revision,c.option)
	var seat := rules.waiting_seat()
	var v := rules.view_for(seat)
	var next := Ai.pick(v)
	if not _need(rules.submit(seat,v.decision.request_id,v.revision,next.id).ok, "append valid replay continuation"):
		return false
	_session._record = rules.replay_record()
	_session._tick()
	if not _need(_session.current_view().replay_index == 1 and _starts.size() == was+1
			and _starts.back().replay and _table._group_trick.is_processing(), "playing replay animates the recorded card once"):
		return false
	if not await _tap("ReplayToggle"):
		return false
	return _need(not _session.current_view().playing and not _table._group_trick.is_processing(),
		"pausing real replay removes animation at the current cursor")


func _loads() -> bool:
	var cutoff := Time.get_ticks_msec() + 2600
	while Loads.live().is_processing() and Time.get_ticks_msec() < cutoff:
		await process_frame
	await _settle()
	return not Loads.live().is_processing()


func _asset(card: String) -> String:
	return "res://assets/local/original_pc/group_tricks/%s_poses.tres" % card


func _visible_frame(filename: String, at_seconds: float) -> bool:
	var cutoff := Time.get_ticks_msec()+1850
	while _fx.is_processing() and _fx._clock < at_seconds and Time.get_ticks_msec() < cutoff:
		await process_frame
	if not _need(_fx.is_processing() and _fx._slots.any(func(slot: Node2D) -> bool: return slot.visible),
			"measurable live draw for " + _latest_card):
		return false
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not _need(image.get_size() == root.size and image.save_png(_out.path_join(filename)) == OK, filename):
		return false
	_snapshots.append(filename)
	return true


func _tap(name_at: String, touch := false) -> bool:
	await _settle()
	var button := _app.find_child(name_at,true,false) as BaseButton
	if not _need(button != null and not button.disabled and button.is_visible_in_tree(), "available "+name_at):
		return false
	var hit := button.get_global_rect()
	var ancestor := button.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(button)
			await _settle()
			hit = button.get_global_rect().intersection(ancestor.get_global_rect())
			break
		ancestor = ancestor.get_parent()
	if not _need(hit.size.x > 3.0 and hit.size.y > 3.0, "usable visible rectangle "+name_at):
		return false
	var at := hit.get_center()
	for pressed in [true,false]:
		if touch:
			var e := InputEventScreenTouch.new()
			e.window_id = root.get_window_id()
			e.index = 0
			e.position = root.get_stretch_transform() * at
			e.pressed = pressed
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
			root.push_input(e,true)
	await _settle()
	return true


func _key(which: Key) -> void:
	for press in [true,false]:
		var e := InputEventKey.new()
		e.keycode = which
		e.pressed = press
		root.push_input(e,true)


func _settle() -> void:
	for _i in 4:
		await process_frame


func _need(ok: bool, description: String) -> bool:
	_checks += 1
	if not ok:
		push_error("ORIGINAL_PC_GROUP_TRICK_LIVE FAIL [%d] %s" % [_checks,description])
		quit(1)
	return ok
