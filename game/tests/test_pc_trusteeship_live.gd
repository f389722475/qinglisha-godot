extends SceneTree
## The real native demo host, its ordinary Army match and GUI events.
## Isolated profile and preferences; never reads or writes a user replay.

const Demo := preload("res://presentation/original_pc/front/demo_match.gd")
const Board := preload("res://presentation/original_pc/table/table.gd")
const Trusteeship := preload("res://presentation/original_pc/menu/trusteeship.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Ai := preload("res://rules/identity_ai.gd")
const STANDARD := Vector2i(1334, 750)
const ULTRAWIDE := Vector2i(1680, 720)

var _out := ""
var _assertions: Array[String] = []
var _issued: Array[String] = []
var _layouts: Array[Dictionary] = []
var _demo: Demo
var _table: Board


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=94" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty() and DirAccess.get_directories_at(_out).is_empty(),
			"Windows window, pinned seed and fresh isolated output"):
		return
	root.size = STANDARD
	Prefs.live().choose_motion("off")
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_audio_level("music", 0)
	_demo = Demo.new()
	root.add_child(_demo)
	_demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _check(_demo.open_mode(Army.EIGHT, _out.path_join("profile")), "build actual military picker"):
		return
	_demo._start_army("guanyu")
	_table = _demo._table as Board
	_table.choice_requested.connect(func(_request: int, _revision: int, id: String) -> void: _issued.append(id))
	await _frames()
	var session := _demo._session
	var deadline := Time.get_ticks_msec() + 3000
	while session.current_view().decision.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	var before := session.current_view()
	if not _check(not before.decision.is_empty() and before.players.size() == 8 and before.seed == 94,
			"native Army game has a real local choice"):
		return
	var expected := String(Ai.pick(before).id)
	if not await _enable():
		return
	var plate := _table.get_node_or_null("AutoStop") as Trusteeship
	if not _check(plate != null and plate.is_visible_in_tree() and plate.available and _table._flow.get_node_or_null("AutoStop") == null,
			"original panel, not generic cancel/duplicate"):
		return
	if not _check(plate.size == Vector2(440, 190) and is_equal_approx(plate.position.y + plate.size.y * plate.scale.y, _table.size.y)
			and _table._auto_timer.time_left > 0 and session.current_view().decision.request_id == before.decision.request_id,
			"source dimensions and bottom anchor; enabling does not submit a command"):
		return
	if not _check_bottom_center(plate, STANDARD):
		return
	if not _check(not plate.is_processing() and (plate.get_node("TrusteeshipTitle/TrusteeshipDot3") as TextureRect).modulate.a == 1.0,
			"motion off gives a stable title and dots"):
		return

	# A tray covering the game stops both the local auto timer and the visual.
	if not await _click(_table.original_pc_menu.corner):
		return
	await create_timer(0.8).timeout
	if not _check(not plate.visible and _table._auto_timer.is_stopped() and _issued.is_empty(),
			"menu layer suspends panel hit target and local autoplay"):
		return
	if not await _click(_table.original_pc_menu.corner):
		return
	deadline = Time.get_ticks_msec() + 2000
	while _issued.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _check(_issued == [expected] and session.current_view().revision > before.revision,
			"the existing local AI submits the real offered choice"):
		return
	var after := int(session.current_view().revision)
	if not await _click(plate):
		return
	if not _check(not _table._autoplay and not plate.visible and _table._auto_timer.is_stopped()
			and _issued.size() == 1 and int(session.current_view().revision) == after,
			"click takes control immediately without submitting a choice"):
		return

	# Leave the real rule session running; temporarily stretch the test delay
	# to capture the animation and verify that a resize doesn't reset autoplay.
	_table._auto_timer.wait_time = 10.0
	Prefs.live().choose_motion("full")
	if not await _enable():
		return
	await create_timer(0.34).timeout
	var lead := plate.get_node("TrusteeshipTitle/TrusteeshipDot1") as TextureRect
	var tail := plate.get_node("TrusteeshipTitle/TrusteeshipDot3") as TextureRect
	if not _check(plate.is_processing() and lead.modulate.a > 0.5 and tail.modulate.a == 0.0,
			"the title dots start in source order with staggered opacity"):
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _check(frame.get_size() == STANDARD and frame.save_png(_out.path_join("01-trusteeship.png")) == OK,
			"capture the standard native board"):
		return
	root.size = ULTRAWIDE
	await _frames()
	var rect := plate.get_global_rect()
	if not _check(_table._autoplay and plate.visible and _table.get_global_rect().grow(1.0).encloses(rect),
			"resizing the landscape game keeps the entire board inside the game and clickable"):
		return
	if not _check_bottom_center(plate, ULTRAWIDE):
		return
	await RenderingServer.frame_post_draw
	frame = root.get_texture().get_image()
	if not _check(frame.get_size() == ULTRAWIDE and frame.save_png(_out.path_join("02-trusteeship-wide.png")) == OK,
			"capture the ultrawide native board"):
		return
	if not await _click(plate) or not _check(not _table._autoplay and not plate.is_processing(), "cancel ends the dots and returns input"):
		return
	if not await _enable():
		return
	var sim := session._kernel
	for i in 1800:
		if sim.finished():
			break
		var player: int = sim.waiting_seat()
		var view: Dictionary = sim.view_for(player)
		var pick := Ai.pick(view)
		if pick.is_empty() or not sim.submit(player, view.decision.request_id, view.revision, pick.id).ok:
			break
	if not _check(sim.finished(), "same rule session reaches a real terminal state"):
		return
	session._publish()
	await _frames()
	if not _check(not plate.visible and not _table._autoplay and _table._auto_timer.is_stopped(),
			"settlement tears down trusteeship automatically"):
		return
	if not _check(_demo.open_profile_replay().is_empty() and bool(session.current_view().replay), "open the finished game's replay"):
		return
	_table = _demo._table as Board
	if not _check(_table.get_node_or_null("AutoStop") == null and not _table._autoplay
			and not (_table.original_pc_menu.find_child("PC_auto", true, false) as Control).visible,
			"replay has no trusteeship or active menu entry"):
		return
	session.stop()
	root.remove_child(_demo)
	_demo.queue_free()
	await _frames()
	var receipt := FileAccess.open(_out.path_join("trusteeship-live.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"status": "PASS", "assertions": _assertions, "local_gui_choices": _issued,
		"seed": 94, "layouts": _layouts, "screenshots": ["01-trusteeship.png", "02-trusteeship-wide.png"]}, "\t") + "\n")
	print("PC_TRUSTEESHIP_LIVE PASS: %d checks" % _assertions.size())
	quit()


func _check_bottom_center(plate: Trusteeship, viewport: Vector2i) -> bool:
	# The panel is itself a Button; this is both the visible face and hit box.
	var pixels := root.get_stretch_transform() * plate.get_global_rect()
	var offset := pixels.get_center().x - viewport.x * 0.5
	var bottom_gap := viewport.y - pixels.end.y
	_layouts.append({
		"viewport": [viewport.x, viewport.y],
		"panel_hit_rect": [pixels.position.x, pixels.position.y, pixels.size.x, pixels.size.y],
		"center_offset_px": offset,
		"bottom_gap_px": bottom_gap,
	})
	return _check(root.size == viewport and absf(offset) < 1.0 and absf(bottom_gap) < 1.0,
		"panel and hit box at viewport bottom-center (%s, offset %.2f px, bottom gap %.2f px)" % [viewport, offset, bottom_gap])


func _enable() -> bool:
	if not await _click(_table.original_pc_menu.corner):
		return false
	if Prefs.live().motion == "full":
		await create_timer(0.35).timeout
	return await _click(_table.original_pc_menu.find_child("PC_auto", true, false) as Button)


func _click(button: Button) -> bool:
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "real, enabled widget"):
		return false
	var point := button.get_global_rect().get_center()
	var tray := _table.original_pc_menu
	if button == tray.corner:
		point = tray.get_global_transform() * tray.corner_hit_bounds().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	return true


func _frames() -> void:
	for i in 4:
		await process_frame


func _check(ok: bool, label: String) -> bool:
	if ok:
		_assertions.append(label)
	else:
		push_error("PC_TRUSTEESHIP_LIVE FAIL [%d] %s" % [_assertions.size() + 1, label])
		quit(1)
	return ok
