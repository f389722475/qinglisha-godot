extends SceneTree
## Two natural Windows games; no test deck, HP/hand mutation, or fabricated views.

const Scene := preload("res://presentation/original_pc/table/skills_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const WIDER := Vector2i(1600, 720)

var _app: App
var _session: Session
var _table: Control
var _out := ""
var _checks := 0
var _frames: Array[String] = []
var _replays := {}
var _storage_errors: Array[String] = []
var _legacy := ["replay_path", "pc_identity_replay_path", "harvest_replay_path", "taoyuan_replay_path",
	"wine_replay_path", "delayed_replay_path", "supply_replay_path", "lightning_replay_path", "snatch_replay_path",
	"collateral_replay_path", "fire_attack_replay_path", "chain_replay_path", "elemental_sha_replay_path",
	"duel_replay_path", "military_replay_path"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and _out.is_absolute_path()
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "fresh Windows proof output"):
		return
	root.size = WIDE
	root.unresizable = true
	if not await _enter("simayi", 475, WIDER) or not await _sima() or not await _settle_and_replay("simayi"):
		return
	if not await _enter("daqiao", 199, WIDE) or not await _daqiao() or not await _settle_and_replay("daqiao"):
		return
	var file := FileAccess.open(_out.path_join("skill-live.json"), FileAccess.WRITE)
	if not _ok(file != null and _storage_errors.is_empty(), "write evidence with no storage errors"):
		return
	file.store_string(JSON.stringify({"status":"PASS", "assertions":_checks, "screens":_frames, "matches":_replays,
		"engine":Engine.get_version_info().string, "renderer":RenderingServer.get_current_rendering_method()}, "  ", true, true) + "\n")
	file.close()
	print("SKILLS_LIVE PASS: %d assertions, %d frames, %d replays" % [_checks,_frames.size(),_replays.size()])
	quit()


func _enter(hero: String, seed: int, span: Vector2i) -> bool:
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_app._reference_seed = seed
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_storage_errors.append)
	for key in _legacy:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.skills_replay_path = _out.path_join(hero + "-v16-live.json")
	Prefs.live().choose_aspect("auto" if span == WIDE else "20:9")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_audio_level("voice", 85)
	Prefs.live().choose_identity_opening_redraw("disabled")
	root.size = span
	for key in ["OfflineMode", "identity", "ModeStart"]:
		if not await _tap(key):
			return false
	var deadline := Time.get_ticks_msec() + 5000
	while _app._page != "picker" and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(_app._page == "picker", "lobby to standard picker") or not await _tap("FreeChoose"):
		return false
	var sima := _button("Hero_simayi")
	var da := _button("Hero_daqiao")
	if not _ok(sima != null and da != null and sima._portrait.texture.resource_path.ends_with("skill_windows/simayi.png")
			and da._portrait.texture.resource_path.ends_with("skill_windows/daqiao.png"), "both new picker tiles use native faces"):
		return false
	if not await _tap("Hero_" + hero):
		return false
	_table = _app._table
	var v := _view()
	var primary := _button("SkillCaption")
	var secondary := _button("SecondarySkillCaption")
	var skill_names := ["鬼才", "反馈"] if hero == "simayi" else ["国色", "流离"]
	var id_pair := ["48", "47"] if hero == "simayi" else ["60", "61"]
	if not _ok(primary != null and secondary != null and primary.is_visible_in_tree()
			and secondary.is_visible_in_tree() and [primary.text, secondary.text] == skill_names
			and not _pixels(primary).intersects(_pixels(secondary))
			and primary.caption_texture.resource_path.ends_with("skill-%s.png" % id_pair[0])
			and secondary.caption_texture.resource_path.ends_with("skill-%s.png" % id_pair[1]),
			"both skills have independent native assets and non-overlapping button bounds"):
		return false
	return _ok(v.pc_identity_ruleset == C.PC_SKILLS_RULESET and v.seed == seed and v.players[0].hero == hero
		and _table._layout_seats[0]._portrait.texture.resource_path.ends_with("skill_windows/" + hero + ".png"),
		"normal v16 draw; original portrait seated")


func _sima() -> bool:
	if not _offer(3,"use:158:3:zhuahuang:") or not _offer(3,"use:116:0:sha:"):
		return false
	if not _ok(_view().decision.get("kind") == "fankui_offer" and _table._prompt.text.contains("反馈")
			and _view().players[0].hp == 2, "actual thunder damage opened one Feedback offer"):
		return false
	if not await _tap("Action_invoke", true):
		return false
	if not _ok(_view().decision.get("kind") == "fankui_pick" and _table._zone_picker.is_visible_in_tree()
			and _button("ZoneFace_158") != null and _button("ZoneBack_0") != null
			and _voice("47_16"), "Feedback shows back versus visible equipment and plays original voice"):
		return false
	if not await _capture("01-fankui-20x9.png") or not await _tap("ZoneFace_158", true):
		return false
	if not _ok(_view().players[3].defensive_mount.is_empty() and _events("skill_taken").back().shown.id == 158,
			"real equipment transfer, not a styling change"):
		return false
	if not _offer(3,"use:85:0:bingliang:") or not _offer(3,"end:-1:-1::"):
		return false
	await _settle()
	var panel: Control = _table._judge_panel
	if not _ok(_view().decision.kind == "guicai" and panel != null and panel.is_visible_in_tree() and panel._result.pending
			and panel._result.shown.id == 114 and _table._prompt.text.contains("鬼才") and _events("judge").is_empty()
			and not _table._target_rays.visible,
			"flipped spade, UI shows pending rather than result before exchange"):
		return false
	if not await _tap("Hand_12", true):
		return false
	if not _ok(not _pixels(_button("ConfirmAction")).intersects(_pixels(panel)) and _pixels(_button("ConfirmAction")).size.y >= 43.5,
			"actual 20:9 judge card leaves the touch control reachable"):
		return false
	if not await _capture("02-guicai-20x9.png") or not await _tap("ConfirmAction", true):
		return false
	var result: Dictionary = _events("judge").back()
	return _ok(result.shown.id == 12 and result.effect == "bingliang" and not result.effective
		and _events("judge_replaced").back().previous.id == 114 and _view().phase == "play" and _voice("48_16"),
		"final club cancelled draw skip and original Guicai audio played")


func _daqiao() -> bool:
	for option in ["use:147:3:guding:","use:157:3:dilu:","use:115:0:sha:"]:
		if not _offer(3,option):
			return false
	if not _ok(_view().decision.kind == "liuli" and _events("damage").is_empty(), "redirect offered before resolution"):
		return false
	if not await _tap("Hand_155") or not await _tap("Seat_1"):
		return false
	if not _ok(_button("Seat_3").disabled and not _button("ConfirmAction").disabled
			and _table._prompt.text.contains("关羽"), "material plus legal new target; cannot choose source"):
		return false
	if not await _capture("03-liuli-16x9.png") or not await _tap("ConfirmAction"):
		return false
	var moved: Dictionary = _events("target_redirect").back()
	var hit: Dictionary = _events("damage").back()
	if not _ok(_table._played._entries.any(func(row) -> bool:
			return row.frame_id == moved.frame and row.tile._tail == "转向 关羽")
			and _table._target_rays._source == 3 and _table._target_rays._targets == [1],
			"visible caption and actual slash direction agree with the redirect"):
		return false
	if not _ok(moved.actor == 0 and moved.source == 3 and moved.target == 1 and hit.actor == 3 and hit.target == 1
			and hit.nature == "thunder" and _view().players[0].hp == 3 and _voice("61_13"), "same thunder Sha and attacker; only the target changed"):
		return false
	if not _offer(3,"end:-1:-1::") or not await _tap("Hand_154") or not await _tap("ConfirmAction"):
		return false
	if not _ok(_view().players[0].offensive_mount.id == 154, "equip the real diamond mount before Guose"):
		return false
	var mount: Button = _table._layout_seats[0].equipment._buttons[2]
	if not await _tap_node(mount, false, "equipped diamond mount") or not await _tap("Seat_1") or not await _tap("ConfirmAction"):
		return false
	var use: Dictionary = _events("use").back()
	if not _ok(_view().players[0].offensive_mount.is_empty() and _view().players[1].judgment[0].card.type == "lebu"
			and use.card == "lebu" and use.virtual and use.shown.type == "zixin" and use.shown.id == 154 and _voice("60_13"),
			"Guose converts selected equipment to effective delayed trick, stock voice and visible judgment seal"):
		return false
	return await _capture("04-guose-16x9.png")


func _offer(seat: int, id: String) -> bool:
	var sim = _session._kernel
	var d: Dictionary = sim.view_for(seat).decision
	if not _ok(sim.waiting_seat() == seat and not d.is_empty() and sim.submit(seat,d.request_id,d.revision,id).ok,
			"offered natural command at seat %d: %s" % [seat,id]):
		return false
	_session._publish()
	return true


func _voice(key: String) -> bool:
	return _app._cue.playing and _app._cue.stream.resource_path.contains("skill_windows/SKILL_" + key + "_")


func _settle_and_replay(hero: String) -> bool:
	var expected := _view().players.duplicate(true) as Array
	var sim = _session._kernel
	var prefix: int = sim.replay_record().commands.size()
	for i in 1900:
		if sim.finished():
			break
		var seat: int = sim.waiting_seat()
		var v: Dictionary = sim.view_for(seat)
		var op := Ai.pick(v)
		if op.is_empty() or not sim.submit(seat,v.decision.request_id,v.revision,op.id).ok:
			return _ok(false,"real AI settlement rejected")
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "same shuffled game finished and conserved zones"):
		return false
	_session._publish()
	var disk := FileAccess.get_file_as_string(_session.skills_replay_path)
	var record: Dictionary = JSON.parse_string(disk) if not disk.is_empty() else {}
	if not _ok(Replay.validate_replay(record, false).ok and record.ruleset == C.PC_SKILLS_RULESET, "v16 record is valid"):
		return false
	_app._open_replay()
	_table = _app._table
	for i in prefix:
		_session.step_playback()
	await _settle()
	if not _ok(_view().replay and not _view().playing and _view().replay_index == prefix and _view().players == expected
			and FileAccess.get_file_as_string(_session.skills_replay_path) == disk
			and _legacy.all(func(key: String) -> bool: return not FileAccess.file_exists(_session.get(key))),
			"paused replay reproduces the tested reveal/transfer state and leaves all stores untouched"):
		return false
	_replays[hero] = {"seed":record.seed,"commands":record.commands.size(),"checked_step":prefix,"viewport":[root.size.x,root.size.y]}
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	return _ok(not Loads.live().is_processing(), "loaders released before next match")


func _view() -> Dictionary:
	return _session.current_view()


func _events(kind: String) -> Array:
	return _view().events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _button(key: String) -> BaseButton:
	return _app.find_child(key, true, false) as BaseButton


func _pixels(c: Control) -> Rect2:
	return root.get_stretch_transform() * (c.get_global_transform() * Rect2(Vector2.ZERO, c.size))


func _tap(key: String, touch := false) -> bool:
	await _settle()
	return await _tap_node(_button(key), touch, key)


func _tap_node(button: BaseButton, touch: bool, key: String) -> bool:
	if not _ok(button != null and not button.disabled and button.is_visible_in_tree(), "live widget " + key):
		return false
	var hit := button.get_global_rect()
	var parent := button.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			parent.ensure_control_visible(button)
			await _settle()
			hit = button.get_global_rect().intersection(parent.get_global_rect())
			break
		parent = parent.get_parent()
	for pressed in [true, false]:
		if touch:
			var event := InputEventScreenTouch.new()
			event.window_id = root.get_window_id()
			event.position = root.get_stretch_transform() * hit.get_center()
			event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await process_frame
		else:
			var event := InputEventMouseButton.new()
			event.position = hit.get_center()
			event.global_position = event.position
			event.button_index = MOUSE_BUTTON_LEFT
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			event.pressed = pressed
			root.push_input(event, true)
	await _settle()
	return true


func _settle() -> void:
	for i in 4:
		await process_frame


func _capture(name_at: String) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _ok(frame.get_size() == root.size and frame.save_png(_out.path_join(name_at)) == OK, "capture " + name_at):
		return false
	_frames.append(name_at)
	return true


func _ok(value: bool, message: String) -> bool:
	_checks += 1
	if not value:
		push_error("SKILLS LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return value
