extends SceneTree
## Run against an isolated project with a real renderer. Capture before mutating
## fixtures so the default captures are stable references for the pixel oracle.

const DemoScene := preload("res://tests/original_pc_player_demo.tscn")
const Demo := preload("res://tests/original_pc_player_demo.gd")
const PlayerPanel := preload("res://presentation/original_pc/player_panel.gd")
const CASES := [
	Vector2i(1334, 750), Vector2i(1024, 768), Vector2i(1280, 800),
	Vector2i(1600, 720), Vector2i(960, 540), Vector2i(540, 760),
]
var _demo: Demo
var _output := ""
var _checks := 0
var _captures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_output = argument.trim_prefix("--capture-dir=")
	if not _expect("--isolated-prefs" in OS.get_cmdline_user_args() and _output.is_absolute_path()
			and DirAccess.dir_exists_absolute(_output) and DirAccess.get_files_at(_output).is_empty(),
			"existing empty absolute capture directory, isolated preferences"):
		return
	if not _expect(DisplayServer.get_name().to_lower() != "headless", "actual renderer required"):
		return
	root.unresizable = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = CASES[0]
	_demo = DemoScene.instantiate() as Demo
	root.add_child(_demo)
	var cases: Array = []
	for target: Vector2i in CASES:
		root.size = target
		await _settle()
		if not _expect(root.size == target and _demo.size.is_equal_approx(Vector2(target)), "real resize " + str(target)):
			return
		var view: Control = _demo.get_node("Exhibits")
		var grid: GridContainer = view.get_node("Grid")
		if not _expect(grid.columns == (2 if target.x < target.y else 4), "wraps in portrait only for these cases"):
			return
		var bounds := view.get_global_rect()
		var tiles: Array[Rect2] = []
		var panel_positions: Array = []
		for panel in _demo.panels:
			var transform := panel.get_global_transform_with_canvas()
			var occupied := transform * Rect2(Vector2.ZERO, Vector2(193, 307))
			var contained := bounds.grow(0.01).encloses(occupied)
			var equal_scale := is_equal_approx(transform.x.length(), transform.y.length())
			var separate := not tiles.any(func(tile: Rect2) -> bool: return tile.intersects(occupied))
			if not _expect(contained and equal_scale and separate and panel.is_visible_in_tree(),
					"visible tile, no clip/overlap/distortion " + str(target)):
				return
			tiles.append(occupied)
			panel_positions.append([transform.origin.x, transform.origin.y])
		cases.append({"size": [target.x, target.y], "columns": grid.columns,
			"scale": grid.scale.x, "panel_positions": panel_positions})
		if not await _capture("panel-%dx%d.png" % [target.x, target.y], target):
			return

	var a := _demo.panels[0]
	var b := _demo.panels[1]
	var c := _demo.panels[2]
	var d := _demo.panels[3]
	if not _expect(_same_sprite(a, "Role", "game_figure_unknow.png")
			and _same_sprite(b, "Role", "game_figure_zhu.png")
			and _same_sprite(c, "Role", "game_figure_fan.png")
			and _same_sprite(c, "DeathStamp", "dead_fan.png"),
			"four fixtures use projected identity only"):
		return
	if not _expect(_pips(a, 4, 4, "game_blood_green.png") and _pips(b, 2, 4, "game_blood_yellow.png")
			and _pips(d, 1, 4, "game_blood_red.png"), "bottom-up pips with the correct textures"):
		return
	if not _expect(_same_sprite(d, "Portrait", "portrait_default.png")
			and not _node(c, "Health").visible and not _node(c, "HandBadge").visible,
			"default portrait and dead stats suppression"):
		return
	if not _expect(_name(a, "关羽", 58) and _name(b, "张飞", 58) and _name(c, "关羽", 58)
			and _name(d, "未知将", 82) and _node(c, "Name").modulate == Color(0.8, 0.8, 0.8),
			"name uses 24 px glyphs at 19 px intervals and nine-slice backing: 24n+10"):
		return
	if not _expect(PlayerPanel.COUNT_FONT.get_ascent(32) == 26
			and PlayerPanel.COUNT_FONT.get_height(32) == 32
			and PlayerPanel.COUNT_FONT.get_char_size(49, 32).x == 23,
			"native BMFont uses original metrics"):
		return
	for code: int in "关羽张飞未知将".to_utf32_buffer().to_int32_array():
		if not _expect(PlayerPanel.NAME_FONT.has_char(code), "name font has fixture glyph " + char(code)):
			return

	# Resize back to unit scale, then drive four updates through the actual Button.
	root.size = CASES[0]
	await _settle()
	var button := _demo.get_node("Cycle") as Button
	for fixture in [1, 2, 3, 0]:
		var pt := button.get_global_rect().get_center()
		_mouse_button(pt, true)
		_mouse_button(pt, false)
		await _settle()
		if not _expect(a.get_node("FrameOrigin/Name/Glyph0").text == Demo.STATES[fixture][1].left(1),
				"actual button applies fixture " + str(fixture)):
			return
		if fixture == 2:
			if not _expect(_node(a, "DeathStamp").visible and _node(a, "FrameOrigin").material != _node(b, "FrameOrigin").material,
					"defeat state remains per instance"):
				return
		if fixture == 3:
			if not _expect(_name(a, "未知将", 82), "changing to three glyphs adds the third label and grows the backing"):
				return
		if fixture == 0:
			if not _expect(not _node(a, "DeathStamp").visible and _node(a, "HandBadge").visible
					and _same_sprite(a, "Role", "game_figure_unknow.png") and _pips(a, 4, 4, "game_blood_green.png")
					and _name(a, "关羽", 58),
					"reused seat cleared prior reveal, defeat and count state"):
				return
			if not await _capture("restored.png", CASES[0]):
				return

	if not _expect(a.apply_public_state({"role": "zhong", "alive": true, "hp": 2, "max_hp": 3, "hand_count": 99},
			"关羽", "shu", Demo.GUAN) and _same_sprite(a, "Role", "game_figure_zhong.png")
			and _pips(a, 2, 3, "game_blood_yellow.png"), "2/3 is still yellow; two-digit bound"):
		return
	if not _expect(a.apply_public_state({"role": "nei", "alive": true, "hp": 1, "max_hp": 3, "hand_count": 1},
			"关羽", "shu", Demo.GUAN) and _same_sprite(a, "Role", "game_figure_nei.png")
			and _pips(a, 1, 3, "game_blood_red.png"), "1/3 is red; max HP reduction clears a slot"):
		return
	if not _expect(a.apply_public_state({"role": "", "alive": true, "hp": 0, "max_hp": 5, "hand_count": 0},
			"关羽", "shu", Demo.GUAN) and _pips(a, 0, 5, ""),
			"zero HP in a still-alive projection only shows empty pips"):
		return
	if not _expect(a.apply_public_state({"role": "", "alive": false, "hp": -1, "max_hp": 4, "hand_count": 0},
			"关羽", "shu", Demo.GUAN) and not _node(a, "DeathStamp").visible
			and _same_sprite(a, "Role", "game_figure_unknow.png"), "unrevealed death never infers a role"):
		return
	if not _expect(not a.apply_public_state({"role": "zhu", "alive": true, "hp": 6, "max_hp": 6, "hand_count": 0},
			"关羽", "shu", Demo.GUAN) and not a.visible and _node(a, "Role").texture == null,
			"unsupported numeric-HP style fails closed"):
		return
	if not _expect(not a.apply_public_state({"role": [], "alive": true, "hp": 4, "max_hp": 4, "hand_count": 4},
			"关羽", "shu", Demo.GUAN) and not a.visible, "malformed identity cannot expose the prior portrait"):
		return
	if not _expect(not a.apply_public_state({"alive": true, "hp": 4, "max_hp": 4, "hand_count": 4},
			"关羽", "shu", b.get_node("FrameOrigin/Role").texture), "reject wrong-size portrait rather than distort"):
		return

	var path := _output.path_join("player-test.json")
	var result := FileAccess.open(path, FileAccess.WRITE)
	if not _expect(result != null, "write test result"):
		return
	result.store_string(JSON.stringify({
		"status": "PASS", "assertions": _checks, "captures": _captures, "cases": cases,
		"engine": Engine.get_version_info().string, "display": DisplayServer.get_name(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"scope": "isolated ordinary single-general panel, projected fixture data, no gameplay integration",
	}, "\t") + "\n")
	result.close()
	print("ORIGINAL_PC_PLAYER PASS: %d assertions, %d framebuffer images" % [_checks, _captures])
	quit()


func _node(panel: PlayerPanel, suffix: String) -> CanvasItem:
	return panel.get_node(suffix if suffix == "FrameOrigin" else "FrameOrigin/" + suffix) as CanvasItem


func _same_sprite(panel: PlayerPanel, name_suffix: String, resource_name: String) -> bool:
	var sprite := _node(panel, name_suffix) as Sprite2D
	return sprite.texture != null and sprite.texture.resource_path.get_file() == resource_name


func _pips(panel: PlayerPanel, filled: int, total: int, texture_name: String) -> bool:
	for i in range(5):
		var slot := _node(panel, "Health/Slot%d" % i) as Sprite2D
		var fill := slot.get_node("Fill") as Sprite2D
		if slot.visible != (i < total) or fill.visible != (i < filled):
			return false
		if i < filled and not _same_sprite(panel, "Health/Slot%d/Fill" % i, texture_name):
			return false
	return true


func _name(panel: PlayerPanel, plain_name: String, bg_height: int) -> bool:
	var backing := _node(panel, "NameBackground") as NinePatchRect
	if backing.size != Vector2(37, bg_height) or backing.position != Vector2(-3, 25):
		return false
	for i in range(3):
		var glyph := _node(panel, "Name/Glyph%d" % i) as Label
		var column := glyph.get_parent() as Node2D
		var glyph_axis := column.position.x + glyph.position.x + glyph.size.x / 2.0
		if not is_equal_approx(glyph_axis, 18.0) or glyph.position.y != 19 * i \
				or glyph.horizontal_alignment != HORIZONTAL_ALIGNMENT_CENTER \
				or glyph.text != plain_name.substr(i, 1) \
				or glyph.visible != (i < plain_name.length()) or glyph.get_theme_font_size(&"font_size") != 24:
			return false
	return true


func _mouse_button(pt: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = pt
	event.global_position = pt
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)


func _settle() -> void:
	for i in range(4):
		await process_frame


func _capture(filename: String, target: Vector2i) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _expect(frame != null and frame.get_size() == target, "real framebuffer: " + filename):
		return false
	_captures += 1
	return _expect(frame.save_png(_output.path_join(filename)) == OK, "save framebuffer: " + filename)


func _expect(ok: bool, detail: String) -> bool:
	if not ok:
		push_error("ORIGINAL_PC_PLAYER FAIL: " + detail)
		quit(1)
		return false
	_checks += 1
	return true
