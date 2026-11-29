extends SceneTree
## Windows DemoMatch from actual pointer input to Army8; no test-only game logic.
const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Pick := preload("res://presentation/original_pc/front/military_picker.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ART := "res://assets/local/original_pc/cuifu_dialog/"
var _app: App
var _picker: Pick
var _out := ""
var _submitted: Array[String] = []
var _starts := 0
var _checks: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	_checks.append({"check": label, "ok": ok})
	print("PC_ARMY_PICKER ", "PASS " if ok else "FAIL ", label)
	return ok


func _paint() -> void:
	for i in 3:
		await process_frame


func _capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var bitmap := root.get_texture().get_image()
	_check(bitmap.save_png(_out.path_join(name + ".png")) == OK, "captured " + name)


func _move(to: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.global_position = to
	root.push_input(motion, true)


func _press(at: Vector2, down: bool) -> void:
	_move(at)
	var ev := InputEventMouseButton.new()
	ev.position = at
	ev.global_position = at
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	ev.pressed = down
	root.push_input(ev, true)


func _at(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _tap(control: Control) -> void:
	var point := _at(control)
	_press(point, true)
	_press(point, false)


func _open(name: String) -> bool:
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_app._session.changed.connect(func(_view: Dictionary) -> void: _app._session._timer.stop.call_deferred())
	_app._session.presentation_events.connect(func(batch: Array[Dictionary], _view: Dictionary) -> void:
		for ev: Dictionary in batch:
			if ev.kind == "match_start": _starts += 1)
	if not _app.open_mode(Army.EIGHT, _out.path_join(name)):
		return false
	# Army8 now enters through the genuine preparation gate.
	var ready_by := Time.get_ticks_msec()+15000
	while _app._page in ["prepare","army_identity"] and Time.get_ticks_msec()<ready_by: await process_frame
	_picker = _app._screen as Pick
	if _picker == null:
		return false
	_picker.chosen.connect(func(hero: String) -> void: _submitted.append(hero))
	await _paint()
	return _picker._row.get_child_count() >= 2


func _wait_for_arena() -> void:
	var deadline := Time.get_ticks_msec()+15000
	while _app._page in ["army_skin","army_brief"] and Time.get_ticks_msec()<deadline:
		await process_frame


func _placed(c: Control) -> bool:
	return _picker._selection_art.get_global_transform_with_canvas().origin.is_equal_approx(
		c.get_global_transform_with_canvas() * (c.size * 0.5))


func _case_card_confirmation() -> void:
	if not _check(await _open("card-release"), "production Army8 picker is visible"):
		return
	var first := _picker._row.get_child(0) as Pick.DraftCard
	var point := _at(first)
	_press(point, true)
	_check(_picker._selected.is_empty() and _submitted.is_empty(), "first press does not preselect or submit")
	_press(point, false)
	if not _check(_picker._selected == first.option_id and _starts == 0 and _submitted.is_empty()
			and _picker._selection_art != null and _picker._selection_art.visible, "first release selects only and mounts native art"):
		return
	var art := _picker._selection_art
	var rim := art.get_node_or_null("SelectedRim") as Node2D
	var sure := art.get_node_or_null("SelectedRim/SelectedSure") as Node2D
	_check(rim != null and sure != null and rim.scene_file_path == ART+"XuanZeWuJiang1.tscn"
		and sure.scene_file_path == ART+"QueRenAnNiu1.tscn" and sure.position == Vector2(0,60),
		"two original scenes with correct parent relationship and offset")
	var sources := _picker._art_players
	var loop_ok := sources.size() == 2
	for player: AnimationPlayer in sources:
		var anim := player.get_animation(&"native")
		loop_ok = loop_ok and player.is_playing() and anim.loop_mode == Animation.LOOP_LINEAR and is_equal_approx(anim.length, 31.0/60.0)
	if not _check(loop_ok, "both verified timelines loop their 31 samples"):
		return
	var frame_before := sources[0].get_current_animation_position()
	await create_timer(0.14).timeout
	_check(not is_equal_approx(frame_before, sources[0].get_current_animation_position()) and _placed(first),
		"render advances timeline with artwork at actual card center")
	await _capture("01-native-selected-card")
	_press(point, true)
	var flash := _picker._flash
	_check(flash.visible and is_equal_approx(flash.modulate.a, 1.0) and flash.size == Pick.CARD_SIZE
		and flash.mouse_filter == Control.MOUSE_FILTER_IGNORE and _starts == 0 and _submitted.is_empty(),
		"second press paints only card-sized white flash, no submission")
	await _capture("02-card-local-press")
	await create_timer(0.13).timeout
	_check(flash.visible and flash.modulate.a > 0.0 and flash.modulate.a < 0.9, "held flash decays before mouse release")
	_press(Vector2(35, 100), false)
	_check(_picker._selected == first.option_id and _starts == 0 and _submitted.is_empty(), "release outside cancels confirmation")
	await create_timer(0.35).timeout
	_check(not flash.visible, "0.4s flash retires after canceled release")
	_press(point, true)
	_press(Vector2(35, 100), false)
	var second := _picker._row.get_child(1) as Pick.DraftCard
	_tap(second)
	_check(_picker._selected == second.option_id and not flash.visible and art == _picker._selection_art
		and _placed(second) and _submitted.is_empty(), "changing cards moves only one native overlay and clears stale flash")
	root.size = Vector2i(1024,768)
	await _paint()
	_check(_placed(second) and art.scale.is_equal_approx(Vector2.ONE * second.paint_scale()), "resized window tracks actual face scale and position")
	await _capture("03-selection-1024x768")
	_tap(_picker.find_child("FreeChoose", true, false) as BaseButton)
	_check(_picker._free and _picker._selected.is_empty() and not art.visible
		and sources.all(func(p: AnimationPlayer) -> bool: return not p.is_playing()), "pool switch clears the old selection and pauses loops")
	if not _check(_picker._row.get_child_count() >= 1, "local free picker retains its cards"):
		return
	await _paint()
	var free := _picker._row.get_child(0) as Pick.DraftCard
	_tap(free)
	var hero := free.option_id
	point = _at(free)
	_press(point, true)
	_check(flash.visible and _submitted.is_empty(), "same free card flashes without pre-submit")
	Prefs.live().choose_motion("off")
	_check(art.visible and not flash.visible and sources.all(func(p: AnimationPlayer) -> bool: return not p.is_playing())
		and is_equal_approx(free._zoom, 1.0) and (free._spring == null or not free._spring.is_valid()),
		"motion off shows a still and clears the active flash and residual zoom")
	await _capture("04-motion-off-still")
	_press(point, false)
	await _paint()
	await _wait_for_arena()
	_check(_submitted == [hero] and _starts == 1 and _app._page == "arena"
		and _app._session.current_view().players[0].hero == hero and not is_instance_valid(art),
		"motion-off release confirms same card exactly once and retires art during live match entry")
	await _capture("05-live-army8-after-release")
	_app.queue_free()
	await _paint()


func _case_toolbar() -> void:
	Prefs.live().choose_motion("reduced")
	if not _check(await _open("toolbar"), "second production match can return to picker"):
		return
	var card := _picker._row.get_child(0) as Pick.DraftCard
	_tap(card)
	var hero := card.option_id
	var toolbar := _picker.find_child("ConfirmGeneral", true, false) as BaseButton
	if _check(toolbar != null and toolbar.visible and not toolbar.disabled, "local bottom confirm remains enabled"):
		_tap(toolbar)
		await _paint()
		await _wait_for_arena()
		_check(_submitted.size() == 2 and _submitted.back() == hero and _starts == 2 and _app._page == "arena",
			"bottom confirm still submits one real match in reduced motion")


func _case_full_release() -> void:
	_app.queue_free()
	await _paint()
	Prefs.live().choose_motion("full")
	if not _check(await _open("full-release"), "third production picker has full motion"):
		return
	var card := _picker._row.get_child(0) as Pick.DraftCard
	_tap(card)
	var art := _picker._selection_art
	var hero := card.option_id
	var point := _at(card)
	_press(point, true)
	_check(_picker._flash.visible and _submitted.size() == 2, "full-motion flash is still visible at confirmation press")
	_press(point, false)
	await _paint()
	await _wait_for_arena()
	_check(_submitted.size() == 3 and _submitted.back() == hero and _starts == 3 and _app._page == "arena"
		and not is_instance_valid(art), "release over live FX is interactive and submits one real match")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name() != "Windows" or not "--isolated-prefs" in args or not _out.is_absolute_path():
		quit(2)
		return
	root.size = Vector2i(1334,750)
	Prefs.live().choose_motion("full")
	await _case_card_confirmation()
	if _checks.all(func(r: Dictionary) -> bool: return r.ok):
		await _case_toolbar()
	if _checks.all(func(r: Dictionary) -> bool: return r.ok):
		await _case_full_release()
	# Let the real table's existing asynchronous VFX prewarm collect its
	# load tokens before throwing away the SceneTree, as a live client does.
	var loads := root.get_node("VisualLoads")
	var until := Time.get_ticks_msec() + 5000
	while not loads._pending.is_empty() and Time.get_ticks_msec() < until:
		await process_frame
	_check(loads._pending.is_empty(), "live table background resources drained before test exit")
	if is_instance_valid(_app):
		_app.queue_free()
		await _paint()
	var file := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"checks":_checks,"confirmed":_submitted,"match_starts":_starts,
			"engine":Engine.get_version_info()}, "\t"))
		file.close()
	quit(0 if _checks.all(func(r: Dictionary) -> bool: return r.ok) else 1)
