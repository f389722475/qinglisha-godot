extends SceneTree
## Real viewport tests. Seed 17 covers actual material use; only stress/layout and the
## native-size render swatches use synthetic cards. They never submit kernel commands.

const Scene := preload("res://presentation/original_pc/live/choice_source_hand.tscn")
const Lab := preload("res://presentation/original_pc/live/choice_lab.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Prefs := preload("res://application/client_preferences.gd")
const C := preload("res://content/identity_catalog.gd")
const BASE := Vector2i(1334, 750)
const NARROW := Vector2i(540, 760)
const MATERIAL := 56
const SHORT := 6
const STRESS := 30

var _lab: Lab
var _row: Control
var _scroll: ScrollContainer
var _prefs: Node
var _previous_motion: String
var _output := ""
var _checks := 0
var _events: Array[Dictionary] = []
var _screens := PackedStringArray()
var _stress_report := {}
var _live_report := {}
var _fixture: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_output = arg.trim_prefix("--capture-dir=")
	if not _expect(DisplayServer.get_name().to_lower() != "headless" and
			"--isolated-prefs" in OS.get_cmdline_user_args() and _output.is_absolute_path()
			and DirAccess.dir_exists_absolute(_output) and DirAccess.get_files_at(_output).is_empty()
			and DirAccess.get_directories_at(_output).is_empty(), "fresh output directory and real window"):
		return
	root.unresizable = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = BASE
	_lab = Scene.instantiate() as Lab
	_lab.auto_start = false
	_lab.seed_value = 17
	root.add_child(_lab)
	_row = _lab.get_node("%Hand")
	_scroll = _lab.get_node("%HandScroll")
	_prefs = Prefs.live()
	_previous_motion = _prefs.motion
	_set_motion("full")
	_lab.session.replay_path = _output.path_join("seed17-replay.json")
	_lab.session.presentation_events.connect(func(batch: Array[Dictionary], _view: Dictionary) -> void:
		_events.append_array(batch))
	await _settle()
	if not await _run_material_match() or not await _run_stress() or not await _run_swatches():
		return
	_set_motion(_previous_motion)
	var out := FileAccess.open(_output.path_join("hand-test.json"), FileAccess.WRITE)
	if not _expect(out != null, "write the receipt"):
		return
	out.store_string(JSON.stringify({
		"result": "PASS", "engine": Engine.get_version_info().string, "display": DisplayServer.get_name(),
		"adapter": RenderingServer.get_video_adapter_name(), "assertions": _checks,
		"live": _live_report, "synthetic": _stress_report, "captures": _screens,
	}, "  ", true) + "\n")
	print("ORIGINAL_PC_HAND PASS: %d checks · seed 17 actual equip/Wusheng · %d pointer slots · %d screen captures"
		% [_checks, STRESS, _screens.size()])
	quit()


func _run_material_match() -> bool:
	await _click(_action("Start"))
	var first := _lab.session.current_view()
	var card := _card(MATERIAL)
	if not _expect(not first.is_empty() and first.seed == 17 and first.decision.kind == "play"
			and first.hand.size() == SHORT and card != null and not card.disabled,
			"ordinary seed 17 offers a real diamond A crossbow"):
		return false
	if not _expect(not card._equipment and card.accessibility_name.begins_with("♦A") and
			_row.get_child_count() == SHORT and not _scroll.get_h_scroll_bar().visible,
			"held gear is not marked equipped; short row fits without scrolling"):
		return false
	var rest := card.position
	_press(card.get_global_rect().get_center())
	if not _expect(card.selected and _lab._selection.variants().size() == 2
			and card.position.y > rest.y - Tile.LIFT * card._unit
			and card.z_index > 0
			and _lab.session.current_view() == first,
			"click selects material in foreground without submitting or snapping the lift"):
		return false
	await create_timer(0.17).timeout
	if not _expect(is_equal_approx(rest.y - card.position.y, 12.0 * card._unit)
			and card.position.x == rest.x and not _action("Confirm").disabled,
			"final lift matches source and the default option is equipping"):
		return false
	var wusheng: Button
	for key: String in _lab._variant_buttons:
		if key.ends_with(":wusheng"):
			wusheng = _lab._variant_buttons[key]
	if not _expect(is_instance_valid(wusheng), "same physical card offers distinct Wusheng choice"):
		return false
	await _click(wusheng)
	var target := _lab._target_buttons[1]
	if not _expect(target.visible and _action("Confirm").disabled and card.selected, "conversion needs an offered target"):
		return false
	await _click(target)
	if not _expect(not _action("Confirm").disabled and _lab._selection.confirm_option() == "use:56:1:sha:wusheng",
			"target completes the converted option but doesn't send it"):
		return false
	if not await _capture("01-live-two-uses.png"):
		return false
	_key(KEY_ESCAPE)
	await create_timer(0.17).timeout
	if not _expect(_lab.session.current_view() == first and root.gui_get_focus_owner() == card
			and _lab._selection.material < 0 and card.position == rest and not target.visible,
			"Escape cancels without a command, lowers tile and restores focus"):
		return false
	_set_motion("off")
	_key(KEY_ENTER)
	await _settle()
	if not _expect(card.selected and _lab._selection.confirm_option() == "use:56:0:zhuge:"
			and is_equal_approx(rest.y - card.position.y, 12.0 * card._unit),
			"keyboard Enter selects the original face option again; motion off settles immediately"):
		return false
	await _click(_action("Confirm"))
	var equipped := _lab.session.current_view()
	if not _expect(equipped.players[0].weapon.id == MATERIAL and equipped.hand.size() == SHORT - 1
			and not equipped.hand.any(func(c: Dictionary) -> bool: return c.id == MATERIAL)
			and _card(MATERIAL) == card and card._equipment and not card.disabled,
			"same tile is moved to eligible equipment; material leaves the actual hand"):
		return false
	var hand_label: Label = _lab.get_node("%HandCount")
	if not _expect(hand_label.text.ends_with(str(SHORT - 1)) and _row.get_child_count() == SHORT
			and card.tooltip_text.begins_with("已装备"),
			"equipped badge is shown without adding to hand count"):
		return false
	if not await _capture("02-live-equipped-material.png"):
		return false
	await _click(card)
	if not _expect(_lab._variant_buttons.is_empty() and target.visible and _action("Confirm").disabled,
			"equipped material now offers only the actual conversion"):
		return false
	await _click(target)
	await _click(_action("Confirm"))
	var used := _lab.session.current_view()
	var raw := _events.filter(func(event: Dictionary) -> bool:
		return (event.get("kind") == "use" and event.get("actor") == 0
			and event.get("shown", {}).get("id") == MATERIAL))
	if not _expect(used.players[0].weapon.is_empty() and _card(MATERIAL) == null and raw.size() == 2
			and raw[0].card == "zhuge" and not raw[0].virtual and raw[1].card == "sha"
			and raw[1].virtual and raw[1].target == 1 and raw[1].shown.type == "zhuge",
			"kernel accepted the equipment and the converted attack, and removed the exact material"):
		return false
	_live_report = {"seed": int(first.seed), "material_id": MATERIAL,
		"initial_hand": int(first.hand.size()), "equipped_hand": int(equipped.hand.size()), "use_events": raw}
	# Keep the public table shell for the layout-only fixture, then stop the real kernel.
	_fixture = first.duplicate(true)
	_lab._leave()
	await _settle()
	return true


func _run_stress() -> bool:
	_set_motion("off")
	root.size = BASE
	_show_fixture(1)
	await _settle()
	var one := _card(1000)
	if not _expect(one != null and is_equal_approx(one.size.x, Tile.FACE.x * one._unit)
			and not _scroll.get_h_scroll_bar().visible, "one card takes full hit width"):
		return false
	_show_fixture(13)
	await _settle()
	var gap := _card(1001).position.x - _card(1000).position.x
	if not _expect(gap < (Tile.FACE.x - 5) * one._unit and gap >= 36.0
			and not _scroll.get_h_scroll_bar().visible, "equal compression fits 13 cards without scroll"):
		return false
	_show_fixture(STRESS)
	root.size = NARROW
	await _settle()
	if not _expect(_scroll.get_h_scroll_bar().visible and _scroll.scroll_horizontal == 0
			and _lab.session.current_view().is_empty(), "30-card fixture overflows without any running kernel"):
		return false
	if not await _capture("03-stress-first.png"):
		return false
	var min_hit := INF
	for i in range(STRESS):
		var id := i + 1000
		var tile := _card(id)
		if not _scroll.get_global_rect().encloses(tile.get_global_rect()):
			_scroll.ensure_control_visible(tile)
			await _settle()
		var hit := tile.get_global_rect()
		min_hit = minf(min_hit, hit.size.x)
		if not _expect(hit.size.x >= 35.9 and _scroll.get_global_rect().has_point(hit.get_center()),
				"physical hit %d remains visible and at least 36 px wide" % i):
			return false
		await _click(tile)
		if not _expect(_lab._selection.material == id and tile.selected and root.gui_get_focus_owner() == tile
				and tile.z_index == 0, "slot %d selects the painted card without hiding the next strip" % i):
			return false
	if not await _capture("04-stress-last-selected.png"):
		return false

	_key(KEY_ESCAPE)
	await _settle()
	var position_at_end := _scroll.scroll_horizontal
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	await _settle()
	if not _expect(_scroll.scroll_horizontal < position_at_end and _lab._selection.material < 0,
			"wheel travels across hand without activating a tile"):
		return false
	var first := _card(1000)
	first.grab_focus()
	await _settle()
	if not _expect(root.gui_get_focus_owner() == first and _scroll.scroll_horizontal <= ceilf(first.position.x)
			and _scroll.get_global_rect().encloses(first.get_global_rect()),
			"focusing the first card brings its entire hit strip into view"):
		return false
	for i in range(1, STRESS):
		_key(KEY_TAB)
		await _settle()
		var next := _card(1000 + i)
		# ScrollContainer stores integer offsets while card rects can be fractional.
		if not _expect(root.gui_get_focus_owner() == next and _scroll.get_global_rect().grow(1).encloses(next.get_global_rect()),
				"Tab automatically reveals focus on card %d" % i):
			return false
	_key(KEY_ENTER)
	var last := _card(1000 + STRESS - 1)
	if not _expect(_lab._selection.material == 1000 + STRESS - 1 and last.selected,
			"Enter selects the last card after keyboard scrolling"):
		return false
	var scroll_at_end := _scroll.scroll_horizontal
	root.size = BASE
	await _settle()
	if not _expect(last.selected and root.gui_get_focus_owner() == last,
			"resizing doesn't switch the selected card or focus"):
		return false
	_show_fixture(0)
	await _settle()
	if not _expect(_row.get_child_count() == 0 and not _scroll.get_h_scroll_bar().visible and _scroll.scroll_horizontal == 0,
			"empty hand clears old nodes and resets overflow"):
		return false
	_stress_report = {"steps_for_13_layout_units": gap, "stress_count": STRESS,
		"stress_window_px": [NARROW.x, NARROW.y], "minimum_hit_px": min_hit, "scroll_at_end": scroll_at_end,
		"all_pointer_slots": STRESS, "keyboard_tab_steps": STRESS - 1}
	return true


func _show_fixture(count: int) -> void:
	var cards: Array[Dictionary] = []
	var options: Array[Dictionary] = []
	var types := C.CARDS.keys()
	for i in range(count):
		var id := 1000 + i
		cards.append({"id": id, "type": types[i % types.size()],
			"suit": ["heart", "diamond", "spade", "club"][i % 4], "rank": i % 13 + 1})
		options.append({"id": "layout-only:%d" % id, "action": "discard", "card": id,
			"effective": cards.back().type, "skill": "", "target": -1})
	_fixture.hand = cards
	_fixture.players[0].hand_count = count
	_fixture.decision = {"request_id": 1000 + count, "revision": 1000 + count, "kind": "discard", "actor": 0, "options": options}
	_lab._on_view(_fixture)


func _run_swatches() -> bool:
	_lab.hide()
	root.size = Vector2i(800, 452)
	var background := ColorRect.new()
	background.color = Color("#423931")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(background)
	var types := ["sha", "shan", "tao", "guohe", "wuzhong", "juedou", "wuxie", "bagua", "zhuge", "qinggang"]
	var ranks := [1, 2, 3, 4, 5, 6, 7, 10, 12, 13]
	for i in range(types.size()):
		var tile := Tile.new()
		background.add_child(tile)
		tile.setup({"id": i, "type": types[i], "suit": ["heart", "diamond", "spade", "club"][i % 4],
			"rank": ranks[i]}, false, false, false, true, true)
		tile.set_slot(Vector2(24 + (i % 5) * 152, 26 + floorf(i / 5.0) * 201), Tile.FACE.x, 1.0)
	await _settle()
	return await _capture("05-native-atlas-swatches.png")


func _set_motion(mode: String) -> void:
	# Exercise the existing settings signal without writing preferences in this test.
	_prefs.motion = mode
	_prefs.motion_changed.emit()


func _action(key: String) -> Button:
	return _lab.get_node_or_null("%Actions/" + key) as Button


func _card(id: int) -> Tile:
	return _row.get_node_or_null("Hand_%d" % id) as Tile


func _click(control: Control) -> void:
	if not _expect(is_instance_valid(control), "click target exists"):
		return
	_press(control.get_global_rect().get_center())
	await _settle()


func _press(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	for down in [true, false]:
		_mouse(at, MOUSE_BUTTON_LEFT, down)


func _wheel(index: MouseButton) -> void:
	_mouse(_scroll.get_global_rect().get_center(), index, true)


func _mouse(at: Vector2, index: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = index
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if index == MOUSE_BUTTON_LEFT and down else 0
	root.push_input(event, true)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _settle() -> void:
	await process_frame
	await process_frame


func _capture(name: String) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _expect(frame != null and frame.get_size() == root.size
			and frame.save_png(_output.path_join(name)) == OK, name + " read from Windows framebuffer"):
		return false
	_screens.append(name)
	return true


func _expect(ok: bool, detail: String) -> bool:
	_checks += 1
	if not ok:
		push_error("ORIGINAL_PC_HAND FAIL [%d]: %s" % [_checks, detail])
		quit(1)
	return ok
