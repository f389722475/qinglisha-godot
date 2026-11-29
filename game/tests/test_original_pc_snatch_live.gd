extends SceneTree
## One physical-deck Windows path: select a public judgment and an anonymous hand back.

const Scene := preload("res://presentation/original_pc/table/snatch_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const PHONE := Vector2i(540, 420)
const SEED := 12992
var _app: App
var _session: Session
var _table: Control
var _out := ""
var _checks := 0
var _screens: Array[String] = []
var _errors: Array[String] = []
var _portrait_px := {}
var _replay_commands := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=12992" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"real Windows display, isolated settings, fresh capture and deterministic shuffled deck"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.replay_path = _out.path_join("v1-not-touched.json")
	_session.pc_identity_replay_path = _out.path_join("v3-not-touched.json")
	_session.harvest_replay_path = _out.path_join("v4-not-touched.json")
	_session.taoyuan_replay_path = _out.path_join("v5-not-touched.json")
	_session.delayed_replay_path = _out.path_join("v6-not-touched.json")
	_session.supply_replay_path = _out.path_join("v7-not-touched.json")
	_session.lightning_replay_path = _out.path_join("v8-not-touched.json")
	_session.snatch_replay_path = _out.path_join("identity-v9-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	if not await _enter() or not await _choose_judgment():
		return
	if not await _choose_hidden_and_dismantle() or not await _record_and_replay():
		return
	if not _ok(_errors.is_empty() and not FileAccess.file_exists(_session.replay_path)
			and not FileAccess.file_exists(_session.pc_identity_replay_path)
			and not FileAccess.file_exists(_session.harvest_replay_path)
			and not FileAccess.file_exists(_session.taoyuan_replay_path) and not FileAccess.file_exists(_session.delayed_replay_path)
			and not FileAccess.file_exists(_session.supply_replay_path)
			and not FileAccess.file_exists(_session.lightning_replay_path), "no error or existing-version save target touched"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var file := FileAccess.open(_out.path_join("snatch-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write receipt after stop"):
		return
	file.store_string(JSON.stringify({"status":"PASS", "assertions":_checks, "seed":SEED, "screens":_screens,
		"portrait_pixels":_portrait_px, "replay_commands":_replay_commands,
		"engine":Engine.get_version_info().string, "renderer":RenderingServer.get_current_rendering_method()}, "  ", true, true)+"\n")
	file.close()
	print("ORIGINAL_PC_SNATCH_LIVE PASS: %d assertions, %d frames" % [_checks,_screens.size()])
	quit()


func _enter() -> bool:
	for key in ["OfflineMode", "identity", "ModeStart"]:
		if not await _tap(key):
			return false
	var deadline := Time.get_ticks_msec()+5000
	while _app._page != "picker" and Time.get_ticks_msec()<deadline:
		await process_frame
	if not _ok(_app._page == "picker", "reached regular free picker"):
		return false
	for key in ["FreeChoose", "Hero_zhangfei"]:
		if not await _tap(key):
			return false
	_table = _app._table
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_SNATCH_RULESET
		and not ResourceLoader.has_cached("res://assets/local/original_pc/snatch/sheep.tscn")
		and _view().players[0].judgment.is_empty(), "v9 real deal, marker lazy-loaded")


func _choose_judgment() -> bool:
	for key in ["Hand_85","Seat_1","ConfirmAction","Hand_93"]:
		if not await _tap(key):
			return false
	var rejected := _app.find_child("Seat_2",true,false) as BaseButton
	if not _ok(rejected != null and rejected.disabled,"ordinary Snatch cannot reach the opposite seat"):
		return false
	for key in ["Seat_1","ConfirmAction"]:
		if not await _tap(key):
			return false
	var v := _view()
	var popup: Control = _table._zone_picker
	var anim: Node2D = _table._snatch_animation
	var cue := _app.find_child("CardFx",true,false) as AudioStreamPlayer
	if not _ok(v.decision.kind == "dismantle" and v.decision.effect == "shunshou"
			and popup != null and popup.visible and popup._groups.size() == 2 and popup._buttons.size() == 5
			and popup._groups[0].tiles.size() == 4 and popup._groups[1].tiles[0].name == "ZoneFace_85"
			and not _table._flow.visible and anim != null and anim.visible and anim._phase >= 1
			and cue.stream.resource_path.ends_with("/snatch/card_4_1.mp3"),
			"stock voice and rope; the source selector offers four backs and the physical judgment card"):
		return false
	# Capture a natural source tick of the throw/reveal before selection (no
	# await on this clip is required to make the action legal).
	var stop := Time.get_ticks_msec() + 1800
	while anim._phase == 1 and Time.get_ticks_msec() < stop:
		await process_frame
	if not _ok(anim._phase == 2 and anim._sheep.visible and anim._sheep.clip == &"yangchuxian",
			"actual rope reaches the target and starts the imported sheep clip"):
		return false
	stop = Time.get_ticks_msec() + 1000
	while anim._phase == 2 and Time.get_ticks_msec() < stop:
		await process_frame
	if not _ok(anim._phase == 3 and anim._sheep.visible and anim._sheep.clip == &"yang",
			"original reveal completes and switches to the sheep pose for rope retraction"):
		return false
	if not await _capture("01-wide-zone-and-rope.png"):
		return false
	Prefs.live().choose_aspect("9:20")
	root.size = PHONE
	await _settle()
	var pub := _app.find_child("ZoneFace_85",true,false) as BaseButton
	if not _ok(pub != null and _view().revision == v.revision and popup.visible and not anim.visible,
			"changing physical aspect keeps the same choice, cancels previous visual path"):
		return false
	popup._scroll.ensure_control_visible(pub)
	await _settle()
	var target: Rect2 = _px(pub).intersection(_px(popup._scroll))
	if not await _capture("02-portrait-zone.png"):
		return false
	if not _ok(target.size.x >= 43.5 and target.size.y >= 43.5 and not target.intersects(_px(_table._scroll)),
			"portrait public target ≥44×44px and outside hand strip: %s" % target):
		return false
	_portrait_px["ZoneFace_85"] = [target.size.x,target.size.y]
	if not await _tap("ZoneFace_85",true):
		return false
	v = _view()
	var taken := _takes(v)
	return _ok(taken.size() == 1 and taken[0].shown.id == 85 and taken[0].zone == "judgment"
		and v.players[1].judgment.is_empty() and v.hand.any(func(c: Dictionary) -> bool: return c.id == 85)
		and not popup.visible and _table._flow.visible and _table._played.visible
		and not _session._kernel._discard.has(85) and _session._kernel.audit_zones().is_empty(),
		"touch moves the exact public material into hand and resumes normal table controls")


func _choose_hidden_and_dismantle() -> bool:
	for key in ["Hand_91","Seat_1","ConfirmAction","ZoneBack_2"]:
		if not await _tap(key, key == "ZoneBack_2"):
			return false
	var v := _view()
	var taken := _takes(v)
	if not _ok(taken.size() == 2 and not taken[1].has("shown") and not taken[1].has("id")
			and taken[1].zone == "hand" and v.hand.any(func(c: Dictionary) -> bool: return c.id == 40)
			and v.players[1].hand_count == 3 and not _session._kernel.view_for(2).hand.any(
				func(c: Dictionary) -> bool: return c.id == 40) and _table._event_text(taken[1]).ends_with("一张手牌"),
			"all backs share one anonymous selection; only the receiver sees the real new card"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await _settle()
	for key in ["Hand_66","Seat_1","ConfirmAction"]:
		if not await _tap(key):
			return false
	var panel: Control = _table._zone_picker
	if not _ok(panel.visible and panel._title.texture.resource_path.ends_with("game_skill_tittle_5.png")
			and panel._caption.text.ends_with("弃置") and panel._groups.size() == 1,
			"same translated window, distinct Guohe title and action"):
		return false
	if not await _capture("03-shared-guohe-dialog.png") or not await _tap("ZoneBack_0"):
		return false
	v = _view()
	return _ok(v.players[1].hand_count == 2 and _takes(v).size() == 2 and not panel.visible
		and v.events.any(func(e: Dictionary) -> bool: return e.kind == "discard" and e.get("reason") == "guohe" and e.actor == 1) and _session._kernel.audit_zones().is_empty(),
		"shared window still discards for Guohe, without awarding a third card")


func _record_and_replay() -> bool:
	var sim: RefCounted = _session._kernel
	for i in 1600:
		if sim.finished():
			break
		var seat: int = sim.waiting_seat()
		var visible: Dictionary = sim.view_for(seat)
		var op := Ai.pick(visible)
		if op.is_empty() or not sim.submit(seat,visible.decision.request_id,visible.revision,op.id).ok:
			return _ok(false, "regular AI could not finish at step %d" % i)
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "shuffled match reaches settlement"):
		return false
	_session._publish()
	var recording := FileAccess.get_file_as_string(_session.snatch_replay_path)
	var record: Dictionary = JSON.parse_string(recording) if not recording.is_empty() else {}
	if not _ok(Replay.validate_replay(record,false).ok and record.ruleset == C.PC_SNATCH_RULESET,
			"on-disk v9 record re-evaluates deterministically"):
		return false
	_replay_commands = record.commands.size()
	_app._open_replay()
	_table = _app._table
	for i in 4:
		if not await _tap("ReplayStep"):
			return false
	var v := _view()
	if not _ok(v.replay_index == 4 and v.replay and not v.playing and v.decision.is_empty()
			and _takes(v).size() == 1 and _table._zone_picker == null and _table._snatch_animation == null,
			"paused replay has the first result but no interactive window or rope"):
		return false
	if not await _tap("ReplayStep"):
		return false
	v = _view()
	return _ok(v.replay_index == 5 and _takes(v).size() == 2 and not _takes(v)[1].has("shown")
		and v.hand.any(func(c: Dictionary) -> bool: return c.id == 40)
		and FileAccess.get_file_as_string(_session.snatch_replay_path) == recording,
		"the same hidden card returns to its owner view on replay without a public reveal or rewriting the file")


func _takes(v: Dictionary) -> Array:
	return v.events.filter(func(e: Dictionary) -> bool: return e.kind == "snatch_taken")


func _view() -> Dictionary:
	return _session.current_view()


func _px(c: Control) -> Rect2:
	return root.get_stretch_transform() * (c.get_global_transform() * Rect2(Vector2.ZERO,c.size))


func _tap(key: String, touch := false) -> bool:
	await _settle()
	var button := _app.find_child(key,true,false) as BaseButton
	if not _ok(button != null and not button.disabled and button.is_visible_in_tree(),"real widget "+key):
		return false
	var hit := button.get_global_rect()
	var ancestor: Node = button.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(button)
			await _settle()
			hit = button.get_global_rect().intersection(ancestor.get_global_rect())
			break
		ancestor = ancestor.get_parent()
	if not _ok(hit.size.x >= 3.0 and hit.size.y >= 3.0, "visible hit "+key):
		return false
	for pressed in [true,false]:
		if touch:
			var event := InputEventScreenTouch.new()
			event.window_id = root.get_window_id()
			event.index = 0
			event.position = root.get_stretch_transform() * hit.get_center()
			event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await process_frame
		else:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			event.pressed = pressed
			event.position = hit.get_center()
			event.global_position = event.position
			root.push_input(event,true)
	await _settle()
	return true


func _settle() -> void:
	for i in 4:
		await process_frame


func _capture(label: String) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _ok(frame.get_size() == root.size and frame.save_png(_out.path_join(label)) == OK, "save drawn frame "+label):
		return false
	_screens.append(label)
	return true


func _ok(value: bool, what: String) -> bool:
	_checks += 1
	if not value:
		push_error("SNATCH LIVE FAIL [%d] %s" % [_checks,what])
		quit(1)
	return value
