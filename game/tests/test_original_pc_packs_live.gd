extends SceneTree
## Real Windows menu, FileDialog, picker and match (no fixed-deck override).

const Root := preload("res://presentation/original_pc/table/packs_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const Corner := preload("res://presentation/original_pc/menu/tray_corner.gd")
const Repo := preload("res://application/data_pack_repository.gd")
const Zip := preload("res://content/data_pack_zip.gd")
const C := preload("res://content/identity_catalog.gd")
const AI := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const HERO := "pkg_ink_warden__runci"
const L0 := "pkg_ink_warden__suqu"
const STUDY := "pkg_ink_warden__study"
const CLOAK := "pkg_ink_warden__ink_cloak"
const ARCHIVE := "ink_warden-1.0.0.zip"
const TOGGLE := "PackToggle_ink_warden_1_0_0"

var _app: App
var _session: Session
var _fixture := ""
var _out := ""
var _checks := 0
var _screens: Array[String] = []
var _errors: Array[String] = []
var _hash := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--fixture-dir="):
			_fixture = arg.trim_prefix("--fixture-dir=")
		elif arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=1" in args
			and _fixture.is_absolute_path() and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty() and DirAccess.get_directories_at(_out).is_empty(), "isolated Windows runtime"):
		return
	root.size = Vector2i(1600, 720)
	root.unresizable = true
	_app = Root.instantiate() as App
	_app.pack_store_path = _out.path_join("installed")
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.pack_replay_path = _out.path_join("identity-v18-live.json")
	_session.card_rules_replay_path = _out.path_join("older-v17-not-written.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	Prefs.live().choose_aspect("20:9")
	root.size = Vector2i(1600, 720)
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_identity_opening_redraw("disabled")
	if not await _import_and_pick() or not await _skills() or not await _disable_in_match():
		return
	var result := await _settle_and_replay()
	if result.is_empty():
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var output := FileAccess.open(_out.path_join("packs-live.json"), FileAccess.WRITE)
	if not _ok(output != null and _errors.is_empty() and not Loads.live().is_processing(), "save Windows proof"):
		return
	result.merge({"status":"PASS", "assertions":_checks, "seed":1, "archive_sha256":_hash,
		"screens":_screens, "landscapes":["1600x720","1334x750"], "renderer":RenderingServer.get_current_rendering_method()})
	output.store_string(JSON.stringify(result, "  ", true, true) + "\n")
	output.close()
	print("PC_PACKS_LIVE PASS: %d assertions, %d frames, %d replay commands" % [_checks, _screens.size(), result.commands])
	quit()


func _import_and_pick() -> bool:
	for name_at in ["OfflineMode", "Page_extension", "Ext_data_packs"]:
		if not await _tap(name_at):
			return false
	if not _ok(_app.find_child("Ext_dynamic", true, false) != null and _app.find_child("Ext_static", true, false) != null,
			"dynamic and static skin entries remain separate"):
		return false
	if not await _choose_zip("traversal.zip"):
		return false
	if not _ok(_status().contains("未许可") and _session.pack_repository.listings().is_empty(),
			"malformed ZIP refused through the same UI"):
		return false
	if not await _choose_zip(ARCHIVE):
		return false
	var item: Dictionary = _session.pack_repository.listings()[0]
	_hash = Zip.digest(FileAccess.get_file_as_bytes(_fixture.path_join(ARCHIVE)))
	if not _ok(_status().contains("已导入") and item.ref.sha256 == _hash and not item.enabled and _button(TOGGLE).text == "启用",
			"imported archive and displayed disabled state"):
		return false
	if not await _tap(TOGGLE, true):
		return false
	if not _ok(_button(TOGGLE).text == "停用" and _session.pack_repository.enabled_catalog().heroes.has(HERO), "explicit activation"):
		return false
	if not await _capture("01-installed-20x9.png") or not await _tap("Page_start") or not await _tap("ModeStart"):
		return false
	var deadline := Time.get_ticks_msec() + 6000
	while _app._page != "picker" and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(_app._page == "picker", "ordinary native identity picker"):
		return false
	if not await _tap("FreeChoose"):
		return false
	var tile := _button("Hero_" + HERO)
	var no_art := _button("Hero_" + L0)
	if not _ok(tile != null and tile.tooltip_text.contains("阮辞") and tile._portrait.texture is ImageTexture
			and no_art != null and no_art.tooltip_text.contains("无技能")
			and no_art._portrait.texture.resource_path.ends_with("portrait_default.png"), "L1 portrait and independent L0 default"):
		return false
	return await _tap("Hero_" + HERO)


func _choose_zip(name_at: String) -> bool:
	if not await _tap("PackImport"):
		return false
	var picker := _app.find_child("PackZipDialog", true, false) as FileDialog
	if not _ok(picker != null and picker.visible and not picker.deleting_enabled and not picker.folder_creation_enabled,
			"read-only FileDialog"):
		return false
	picker.current_dir = _fixture
	picker.current_file = name_at
	await _settle()
	var button := picker.get_ok_button()
	if not _ok(picker.is_embedded() and picker.current_file == name_at and not button.disabled, "ZIP selected by actual embedded FileDialog"):
		return false
	# The parent window forwards input to the focused embedded sub-window.
	_click_at(root, Vector2(picker.position) + button.get_global_rect().get_center())
	await _settle()
	return _ok(not picker.visible, "native OK confirmed the selected file")


func _skills() -> bool:
	var v := _view()
	var seat: Control = _app._table._layout_seats[0]
	if not _ok(v.pc_identity_ruleset == C.PC_PACKS_RULESET and v.seed == 1 and v.players[0].hero == HERO
			and _session._kernel.replay_record().setup.size() == 1
			and seat.paper.visible and seat._portrait.texture is ImageTexture and seat.accessibility_name.contains("阮辞"),
			"source seat shows installed portrait and correct name in a naturally shuffled game"):
		return false
	if not await _tap("Action_end"):
		return false
	for id in [112,145,77]:
		if not await _tap("Hand_%d" % id) or not await _tap("ConfirmAction"):
			return false
	if not _ok(_view().decision.kind == "pack_end" and _app._table._prompt.text.contains("静卷")
		and _button("Action_invoke").accessibility_name.contains("静卷")
		and _button("Action_pass").accessibility_name == "不发动", "readable declared end-skill prompt"):
		return false
	if not await _capture("02-study-decision-20x9.png") or not await _tap("Action_invoke", true):
		return false
	if not _ok(_event("skill", STUDY) and _view().hand.size() == 4, "touch invoked a real draw after discard"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = Vector2i(1334, 750)
	await _settle()
	var sim = _session._kernel
	var d: Dictionary = sim.view_for(1).decision
	if not _ok(sim.submit(1, d.request_id, d.revision, "use:110:0:sha:").ok, "natural opponent Sha, no injected state"):
		return false
	_session._publish()
	await _settle()
	if not _ok(_view().decision.kind == "dodge" and _button("Hand_60").disabled, "red actual hand card cannot pay Ink Cloak"):
		return false
	if not await _tap("Hand_73") or not await _capture("03-ink-cloak-16x9.png") or not await _tap("ConfirmAction"):
		return false
	return _ok(_event("skill", CLOAK) and _view().players[0].hp == 3
		and _view().events.any(func(e: Dictionary) -> bool: return e.kind == "respond" and e.virtual and e.shown.id == 73),
		"mouse uses actual black material as Shan; no damage")


func _disable_in_match() -> bool:
	if not await _tap("OriginalPCPlus"):
		return false
	await create_timer(0.34).timeout
	for name_at in ["PC_settings", "Page_extension", "Ext_data_packs", TOGGLE, "CloseSettings"]:
		if not await _tap(name_at):
			return false
	return _ok(_session.pack_repository.enabled_catalog().packages.is_empty() and _view().packs[0].sha256 == _hash
		and _app._table._layout_seats[0]._portrait.texture is ImageTexture, "disabling does not alter the current table")


func _settle_and_replay() -> Dictionary:
	var sim = _session._kernel
	var snapshot: Array = _view().players.duplicate(true)
	var prefix: int = sim.replay_record().commands.size()
	Prefs.live().choose_motion("off")
	for i in 1700:
		if sim.finished():
			break
		var actor: int = sim.waiting_seat()
		var v: Dictionary = sim.view_for(actor)
		var op := AI.pick(v)
		if not _ok(not op.is_empty() and sim.submit(actor, v.decision.request_id, v.revision, op.id).ok, "same match completes with legal actions"):
			return {}
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "full match ends with every card accounted for"):
		return {}
	_session._publish()
	await _settle()
	var path := _session.pack_replay_path
	var disk := FileAccess.get_file_as_string(path)
	var record: Dictionary = JSON.parse_string(disk) if not disk.is_empty() else {}
	var resolved := _session.pack_repository.resolve_record(record.get("packs"))
	if not _ok(resolved.ok and record.ruleset == C.PC_PACKS_RULESET and record.packs[0].sha256 == _hash
			and Replay.validate_replay(record, false, resolved.catalog).ok and not FileAccess.file_exists(_session.card_rules_replay_path),
			"only v18 store saved, pinned record validates"):
		return {}
	if not await _tap("LastReplayResult"):
		return {}
	for i in prefix:
		_session.step_playback()
	await _settle()
	if not _ok(_view().replay and _view().players == snapshot and _view().replay_index == prefix
			and _event("skill", STUDY) and _event("skill", CLOAK) and FileAccess.get_file_as_string(path) == disk,
			"disabled original pack still replays; current selection not substituted"):
		return {}
	var other := Repo.new(_out.path_join("wrong-version-only"))
	if not _ok(other.import_zip(_fixture.path_join("ink_warden-2.0.0.zip")).ok, "isolated alternate library only has v2"):
		return {}
	var alternate := Session.new()
	alternate.pack_repository = other
	alternate.pack_replay_path = path
	root.add_child(alternate)
	var rejected := alternate.start_last_replay()
	alternate.queue_free()
	if not _ok(rejected.contains("ink_warden @ 1.0.0") and rejected.contains(_hash.left(12)), "actual session rejects missing original hash"):
		return {}
	return {"commands":record.commands.size(),"checked_step":prefix,"ruleset":record.ruleset,"identity_hash":record.hash}


func _event(kind: String, skill: String) -> bool:
	return _view().events.any(func(e: Dictionary) -> bool: return e.kind == kind and e.get("skill") == skill)


func _status() -> String:
	return (_app.find_child("PackStatus", true, false) as Label).text


func _view() -> Dictionary:
	return _session.current_view()


func _button(key: String) -> BaseButton:
	return _app.find_child(key, true, false) as BaseButton


func _tap(key: String, touch := false) -> bool:
	await _settle()
	var b := _button(key)
	if not _ok(b != null and b.is_visible_in_tree() and not b.disabled, "clickable " + key):
		return false
	var hit := b.get_global_rect()
	var parent := b.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			parent.ensure_control_visible(b)
			await _settle()
			hit = b.get_global_rect().intersection(parent.get_global_rect())
			break
		parent = parent.get_parent()
	var xy := b.get_global_transform() * Corner.HIT.get_center() if key == "OriginalPCPlus" else hit.get_center()
	if touch:
		for pressed in [true, false]:
			var event := InputEventScreenTouch.new()
			event.window_id = root.get_window_id()
			event.position = root.get_stretch_transform() * xy
			event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await process_frame
	else:
		_click_at(root, xy)
	await _settle()
	return true


func _click_at(target: Viewport, pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	target.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		target.push_input(event, true)


func _settle() -> void:
	for i in 4:
		await process_frame


func _capture(name_at: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var expected := Vector2i(1600, 720) if name_at.contains("20x9") else Vector2i(1334, 750)
	if not _ok(image.get_size() == expected and image.save_png(_out.path_join(name_at)) == OK, "capture " + name_at + " at " + str(image.get_size())):
		return false
	_screens.append(name_at)
	return true


func _ok(value: bool, message: String) -> bool:
	_checks += 1
	if not value:
		push_error("PC_PACKS_LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return value
