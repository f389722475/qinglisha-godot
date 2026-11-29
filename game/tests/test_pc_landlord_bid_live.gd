extends SceneTree
## Windows standalone fixture for the actual bidder contract. No live room entry.

const Round := preload("res://rules/landlord_bid_round.gd")
const Dialog := preload("res://presentation/original_pc/landlord/bid_dialog.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const Loc := preload("res://appearance/local_resources.gd")
const RETAIL := Vector2i(1334, 750)

var _round := Round.new()
var _dialog: Dialog
var _status: Label
var _active_view := -1
var _taps: Array[Vector3i] = []
var _checks: Array[Dictionary] = []
var _failed := false
var _out := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String, proof: Variant = null) -> void:
	_checks.append({"ok": ok, "check": label, "proof": proof})
	if not ok:
		_failed = true
		push_error("LANDLORD BID QA: " + label)


func _frames(count: int = 4) -> void:
	for i in count:
		await process_frame


func _finish() -> void:
	var output := FileAccess.open(_out.path_join("results.json"), FileAccess.WRITE)
	if output != null:
		output.store_string(JSON.stringify({"render": RenderingServer.get_current_rendering_driver_name(),
			"engine": Engine.get_version_info().string, "input": "Windows Control.push_input",
			"table": "standalone fixture", "checks": _checks, "taps": _taps}, "  ") + "\n")
	print("LANDLORD_BID_LIVE ", "FAIL" if _failed else "PASS", " (", _checks.size(), " checks)")
	quit(1 if _failed else 0)


func _scene() -> void:
	root.size = RETAIL
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = RETAIL
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := TextureRect.new()
	background.texture = Loc.get_local("original_pc/board_surface/table_19_1.jpg") as Texture2D
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.fit(background, stage)
	_status = U.label("斗地主 · 本地叫倍控件测试（非对局）", 26, Color("#d7c09c"))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(_status)
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_status.offset_top = 150
	_status.offset_bottom = 192
	_dialog = Dialog.new()
	U.fit(_dialog, stage)
	_dialog.chosen.connect(func(revision: int, value: int) -> void:
		_taps.append(Vector3i(_active_view, revision, value))
		_check(not _dialog.visible and _round.apply(_active_view, revision, value),
			"activation retires the exact request before its accepted host command", [_active_view, revision, value]))


func _render(viewer: int, interactive := true, allowed := true) -> Dictionary:
	_active_view = viewer
	var view := _round.view_for(viewer, interactive)
	_dialog.present(view, allowed)
	_status.text = "斗地主 · 本地控件验证 · 当前 %d 倍" % int(view.highest_bid)
	return view


func _showing() -> Array[int]:
	var options: Array[int] = []
	for v in range(4):
		var n := _dialog.get_node_or_null("Bid_%d" % v) as Button
		if n != null and n.is_visible_in_tree():
			options.append(v)
	return options


func _center(v: int) -> Vector2:
	var control := _dialog.get_node("Bid_%d" % v) as Control
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _motion(at: Vector2, mask: int = 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = mask
	root.push_input(event, true)


func _pointer(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event, true)


func _click(v: int) -> void:
	var at := _center(v)
	_motion(at)
	_pointer(at, true)
	_pointer(at, false)
	await _frames()


func _geometry(values: Array[int]) -> bool:
	if not _dialog.visible or _dialog.size.x <= 0:
		return false
	var step := 206 if values.size() == 3 else 412
	for i in values.size():
		var v := values[i]
		var hit := _dialog.get_node("Bid_%d" % v) as Control
		var center := hit.position + hit.size * 0.5
		var expected := _dialog.size * 0.5 + Vector2((i - (values.size() - 1) * 0.5) * step, 180)
		if not center.is_equal_approx(expected) or hit.size != Dialog.EXTENTS[v] 				or not Rect2(Vector2.ZERO, _dialog.size).encloses(hit.get_rect()):
			return false
	return true


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_out.path_join(file)) == OK, "native screenshot " + file)


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name() != "Windows" or not _out.is_absolute_path() or not DirAccess.dir_exists_absolute(_out):
		push_error("Pass an existing absolute capture directory and an actual Windows display.")
		quit(2)
		return
	_scene()
	await _frames()
	_check(_dialog._ready_to_render and _dialog._buttons.size() == 4 and not _dialog.visible,
		"four native textures are complete; no request means hidden")
	if not _dialog._ready_to_render:
		_finish()
		return
	var order := PackedInt32Array([2, 0, 1])
	_check(not _round.begin(PackedInt32Array([1, 2, 2])) and _round.begin(order) and not _round.begin(order),
		"only a complete unique three-seat order can begin; an in-flight round cannot be overwritten")
	var opening := _render(2)
	_check(_showing() == [1, 2, 3] and _geometry([1, 2, 3]) and opening.landlord_seat == -1,
		"first active seat sees 1/2/3 only in native three-button slots", _dialog.size)
	_check(not _round.apply(2, opening.revision, 0) and not _round.apply(1, opening.revision, 3)
		and _round.view_for(2) == opening, "no first-seat pass, out-of-turn move, or mutation after denial")
	await _shot("01-first-bid.png")
	var one := _dialog.get_node("Bid_1") as Button
	var at := _center(1)
	_motion(at)
	_pointer(at, true)
	await _frames()
	_check(_taps.is_empty() and (one.material as ShaderMaterial).get_shader_parameter("pressed_tone"),
		"button presses brighten native pixels without committing before release")
	await _shot("02-pressed.png")
	_motion(Vector2(25, 25), MOUSE_BUTTON_MASK_LEFT)
	_pointer(Vector2(25, 25), false)
	await _frames()
	_check(_taps.is_empty() and _dialog.visible, "press-drag-release outside cancels instead of submitting")
	_render(2, true, false)
	await _frames()
	_check(_showing() == [1, 2, 3] and one.disabled
		and (one.material as ShaderMaterial).get_shader_parameter("disabled_tone"),
		"explicit host input lock renders original grayscale with stable geometry")
	await _shot("03-locked.png")
	await _click(1)
	_check(_taps.is_empty() and _dialog.visible, "disabled hit cannot submit")
	_render(2)
	await _click(1)
	var turn_one := _round.view_for(0)
	_check(not _dialog.visible and turn_one.highest_bid == 1 and int(turn_one.active_seat) == 0,
		"accepted 1 bet advances to the next real seat and old buttons disappear")
	_dialog.present(opening)
	_check(not _dialog.visible and not _round.apply(2, opening.revision, 3), "old view and duplicate command cannot reopen")
	_render(1)
	_check(not _dialog.visible and _round.view_for(1).legal_bids.is_empty(),
		"nonacting seat sees public current bet, never gets private controls")
	_render(0, false)
	_check(not _dialog.visible and _round.view_for(0, false).legal_bids.is_empty(),
		"spectator/replay view has no active controls even at acting viewpoint")
	_render(0)
	_check(_showing() == [0, 2, 3] and _geometry([0, 2, 3]) and not _round.apply(0, turn_one.revision, 1),
		"after 1, pass/2/3 remain; equal or downward stakes are not actions")
	root.size = Vector2i(1720, 720)
	await _frames(7)
	_check(_geometry([0, 2, 3]), "native virtual slots fit real ultrawide window", _dialog.size)
	await _shot("04-raise-wide.png")
	await _click(2)
	_render(1)
	root.size = Vector2i(1024, 768)
	await _frames(7)
	_check(_showing() == [0, 3] and _geometry([0, 3]),
		"after 2, native two-button spacing keeps the ends after true 4:3 resize", _dialog.size)
	await _shot("05-two-options-4x3.png")
	await _click(0)
	var complete := _round.view_for(1)
	_check(complete.phase == Round.Phase.RESOLVED and complete.active_seat == -1 and complete.landlord_seat == 0
		and complete.highest_bid == 2 and complete.legal_bids.is_empty() and _taps.size() == 3,
		"one real ordered round resolves to the highest bidder when last seat passes", complete)
	_render(1)
	_check(not _dialog.visible and not _round.apply(1, complete.revision, 3), "resolved rounds do not take more bids")
	_check(_round.begin(PackedInt32Array([0, 1, 2])), "a new explicit round supersedes the resolved revision")
	_render(0)
	await _click(3)
	var instant := _round.view_for(1)
	_check(instant.phase == Round.Phase.RESOLVED and instant.landlord_seat == 0 and instant.highest_bid == 3
		and not _dialog.visible and _taps.size() == 4, "real 3x click ends the round immediately", instant)
	_check(_round.begin(order), "repeatable fixture resets after an immediate win")
	var stale_press := _render(2)
	var third := _center(3)
	_motion(third)
	_pointer(third, true)
	await _frames()
	_check(_dialog._pressed_revision == stale_press.revision
		and _round.apply(2, stale_press.revision, 1), "fixture advances while a previously legal 3x press is held")
	var active := _render(0)
	_pointer(third, false)
	await _frames()
	_check(_taps.size() == 4 and _round.view_for(0) == active and _showing() == [0, 2, 3],
		"the stale release cannot spend a new request even when the same 3x button remains visible")
	await _click(0)
	_render(1)
	await _click(0)
	var passes := _round.view_for(1)
	_check(passes.phase == Round.Phase.RESOLVED and passes.landlord_seat == 2 and passes.highest_bid == 1
		and _taps.size() == 6, "two genuine passes leave the first legal bidder as landlord", passes)
	_check(_round.begin(order), "repeatable fixture resets after the confirmed one-round outcome")
	var retire := _render(2)
	_round.abort()
	_render(2)
	_dialog.dismiss()
	_dialog.present(retire)
	_check(not _dialog.visible and not _round.apply(2, retire.revision, 1) and _taps.size() == 6,
		"closing an active session clears controls and rejects late submissions")
	_finish()
