extends Control
## Native UIYinHuiDlg: two routes, but the same skill cards, selection and authored rigs.

signal submitted(option: String, request: int, revision: int)
signal cancelled

const Rig := preload("res://appearance/pc_spine36.gd")
const Text := preload("res://content/pc_hero_skill_text.gd")
const FONT_PATH := "res://assets/local/original_pc/player/wenq.ttf"
const ART := "res://assets/local/original_pc/xiaoqiao_skill_dialog/"
const CARD_BG := preload(ART + "jnmb_sxq_txt_di.png")
const BG_SIZE := Vector2(1534, 742)
const SURFACE := Vector2(1600, 900) # Uniform authored-art fit; never stretch the board on either axis.
const ITEM_SIZE := Vector2(325, 180)
const STRIDE := Vector2(335, 188)
const PAGE_WIDTH := 1330.0
const CLOCK_CENTER := Vector2(767, 695)

var _shade: ColorRect
var _body: Control
var _skill_scroll: ScrollContainer
var _confirm: TextureButton
var _clock_layer: Control
var _fill_clip: Control
var _marker: Node2D
var _rows: Array[Dictionary] = []
var _cards: Dictionary = {}
var _tracks: Array[Dictionary] = []
var _selection: Rig
var _stamp := Vector3i(-1, -1, -1)
var _selected := 0
var _press_start := Vector2.ZERO
var _press_id := 0
var _drag_from := 0
var _desc_drag_from := 0.0
var _drag_description := false
var _deadline := -1
var _clock_span := 1
var _opened_at := -1
var _glow_started := false


func _ready() -> void:
	name = "OriginalPCYinHuiDialog"
	z_index = 7
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(_relayout)
	hide()
	set_process(false)


func reset() -> void:
	hide()
	set_process(false)
	for node in get_children():
		remove_child(node)
		node.queue_free()
	_stamp = Vector3i(-1, -1, -1)
	_rows.clear()
	_cards.clear()
	_tracks.clear()
	_body = null
	_clock_layer = null
	_fill_clip = null
	_selection = null
	_marker = null
	_selected = 0
	_press_id = 0
	_glow_started = false


func show_choice(d: Dictionary, target: int, opts: Array[Dictionary], tip: String, clock: Dictionary) -> void:
	if opts.is_empty():
		if visible: reset()
		return
	var next := Vector3i(int(d.request_id), int(d.revision), target)
	var lose: bool = d.pc_xiaoqiao_stage == "lose"
	_deadline = int(clock.get("deadline_ms", -1))
	if _stamp == next:
		show()
		return
	reset()
	_stamp = next
	_rows = opts.duplicate()
	_opened_at = Time.get_ticks_msec()
	# The source's button dialog receives the time remaining at its creation.
	# Bind that interval to the inherited absolute deadline; do not grant time.
	_clock_span = maxi(1, _deadline - _opened_at)

	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 128.0 / 255.0)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_body = Control.new()
	_body.name = "YinHuiBody"
	_body.size = BG_SIZE
	_body.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_body)
	_spawn_rig(_body, "ui_jm", BG_SIZE / 2.0, "play", "loop")
	_spawn_rig(_body, "ui_hy", Vector2(767, 100), "play" if lose else "play2", "loop" if lose else "loop2")
	_make_skill_cards()

	_confirm = _button("btn", "确认", 44, Color("#2d5344"), Vector2(767, 599))
	_confirm.name = "YinHuiConfirm"
	_confirm.disabled = true
	_confirm.modulate = Color(0.55, 0.55, 0.55)
	_confirm.pressed.connect(_commit)
	if lose:
		var cancel := _button("btn2", "取消", 30, Color("#27473a"), Vector2(1056, 599))
		cancel.name = "YinHuiCancel"
		cancel.pressed.connect(func() -> void: cancelled.emit())
	_label(_body, "YinHuiTips", tip, Rect2(0, 706, BG_SIZE.x, 36), 24, Color("#f2f1b7"))
	if _deadline >= 0:
		_make_clock()

	show()
	_relayout()
	set_process(true)


func _make_skill_cards() -> void:
	_skill_scroll = ScrollContainer.new()
	_skill_scroll.name = "YinHuiSkillCards"
	_skill_scroll.position = Vector2((BG_SIZE.x - PAGE_WIDTH) / 2.0, 96)
	_skill_scroll.size = Vector2(PAGE_WIDTH, 428)
	_skill_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_skill_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_skill_scroll)
	var page := Control.new()
	page.mouse_filter = MOUSE_FILTER_IGNORE
	var n := _rows.size()
	var one_page: bool = n <= 8
	var used_columns := n if n <= 4 else 4
	var span := ITEM_SIZE.x + float(used_columns - 1) * STRIDE.x
	var row_start := (PAGE_WIDTH - span) / 2.0 if one_page else 0.0
	var last_n := ceili(float(((n - 1) % 8) + 1) / 2.0)
	var scroll_width := (float((n - 1) >> 3) * PAGE_WIDTH) + ITEM_SIZE.x + float(last_n - 1) * STRIDE.x
	page.custom_minimum_size = Vector2(PAGE_WIDTH if one_page else maxf(PAGE_WIDTH, scroll_width), 428)
	_skill_scroll.add_child(page)
	for i in n:
		var local_index := i % 8
		var col := (i % 4) if one_page else (local_index >> 1)
		var row := (i >> 2) if one_page else (local_index % 2)
		var x := row_start + STRIDE.x * col + float(i >> 3) * PAGE_WIDTH
		var y := 214.0 if n <= 4 else (128.0 + STRIDE.y * row)
		# LEFT_CENTER anchors the actual 324×176 art. 325×180 only
		# defines the logical grid/pitch, not the card or its click target.
		var pos := Vector2(x, y - CARD_BG.get_height() / 2.0)
		var card := _make_card(page, _rows[i], pos + Vector2(0, -15))
		card.modulate.a = 0.0
		var enter := create_tween().set_parallel(true)
		enter.tween_property(card, "position", pos, 0.2).set_delay(0.1 + col * 0.1)
		enter.tween_property(card, "modulate:a", 1.0, 0.2).set_delay(0.1 + col * 0.1)


func _make_card(page: Control, option: Dictionary, p: Vector2) -> Control:
	var id := int(option.spell_id)
	var caption := String(option.label)
	var control := Control.new()
	control.name = "YinHuiSkill_%d" % id
	control.position = p
	control.size = CARD_BG.get_size()
	control.mouse_filter = MOUSE_FILTER_STOP
	control.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	control.focus_mode = FOCUS_ALL
	control.accessibility_name = caption
	page.add_child(control)
	_cards[id] = control
	_sprite(control, "txt_di", Rect2(Vector2.ZERO, control.size))
	var title := _label(control, "SkillName", caption, Rect2(0, 23, control.size.x, 35), 32, Color("#fff5cb"))
	title.add_theme_color_override("font_outline_color", Color("#27534d"))
	title.add_theme_constant_override("outline_size", 2)
	var desc := RichTextLabel.new()
	desc.name = "SkillDescription"
	desc.position = Vector2((control.size.x - 262) / 2.0, 57)
	desc.size = Vector2(262, 93)
	desc.mouse_filter = MOUSE_FILTER_PASS
	desc.add_theme_font_override("normal_font", _font())
	desc.add_theme_color_override("default_color", Color("#dfffd7"))
	desc.text = Text.DESCRIPTIONS.get(id, "")
	desc.scroll_active = false
	var points := 24
	desc.add_theme_font_size_override("normal_font_size", points)
	control.add_child(desc)
	while points > 18 and desc.get_content_height() > 93:
		points -= 1
		desc.add_theme_font_size_override("normal_font_size", points)
	desc.scroll_active = desc.get_content_height() > 93
	# UIYinHuiDlg:346 keeps CtScrollView's wheel/drag, but never shows a scrollbar.
	var scroll := desc.get_v_scroll_bar()
	scroll.modulate.a = 0.0
	scroll.mouse_filter = MOUSE_FILTER_IGNORE
	var empty := StyleBoxEmpty.new()
	for style: StringName in [&"scroll", &"scroll_focus", &"grabber", &"grabber_highlight", &"grabber_pressed"]:
		scroll.add_theme_stylebox_override(style, empty)
	control.gui_input.connect(_card_input.bind(id))
	return control


func _card_input(event: InputEvent, id: int) -> void:
	if event is InputEventKey and event.is_action_pressed("ui_accept", false):
		_choose(id)
		_cards[id].accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_id = id
			_press_start = get_local_mouse_position()
			_drag_from = _skill_scroll.scroll_horizontal
			var desc: RichTextLabel = _cards[id].get_node("SkillDescription")
			_drag_description = desc.scroll_active and desc.get_global_rect().has_point(get_global_mouse_position())
			_desc_drag_from = desc.get_v_scroll_bar().value
		elif _press_id == id:
			var delta := (get_local_mouse_position() - _press_start).abs() / _body.scale.x
			if maxf(delta.x, delta.y) <= 15.0:
				_choose(id)
			_press_id = 0
	elif event is InputEventMouseMotion and _press_id == id and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var delta := (get_local_mouse_position() - _press_start) / _body.scale.x
		if _drag_description and absf(delta.y) > maxf(15.0, absf(delta.x)):
			var desc: RichTextLabel = _cards[id].get_node("SkillDescription")
			desc.get_v_scroll_bar().value = _desc_drag_from - delta.y
		elif _rows.size() > 8 and absf(delta.x) > maxf(15.0, absf(delta.y)):
			_skill_scroll.scroll_horizontal = _drag_from - roundi(delta.x)


func _choose(id: int) -> void:
	if not _cards.has(id): return
	if is_instance_valid(_selection):
		_tracks = _tracks.filter(func(row: Dictionary) -> bool: return row.rig != _selection)
		_selection.hide()
		_selection.queue_free()
		_selection = null
	_selected = 0 if _selected == id else id
	_confirm.disabled = _selected == 0
	_confirm.modulate = Color(0.55, 0.55, 0.55) if _confirm.disabled else Color.WHITE
	if _selected > 0:
		var selected: Control = _cards[_selected]
		# UIYinHuiDlg L313 offsets the Spine pivot from the actual
		# backing center by (+4,+7); Godot's Y axis points downward.
		_selection = _spawn_rig(selected, "ui_xz", selected.size / 2.0 + Vector2(4, -7), "play", "loop")


func _commit() -> void:
	if not visible or _selected <= 0: return
	for option: Dictionary in _rows:
		if int(option.spell_id) == _selected:
			submitted.emit(String(option.id), _stamp.x, _stamp.y)
			return


func _make_clock() -> void:
	_clock_layer = Control.new()
	_clock_layer.position = CLOCK_CENTER
	_clock_layer.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_child(_clock_layer)
	_clock_layer.hide()
	_sprite(_clock_layer, "txt_jindutiao1", Rect2(-364, -11, 728, 22))
	_fill_clip = Control.new()
	_fill_clip.position = Vector2(-361, -9)
	_fill_clip.size = Vector2(722, 18)
	_fill_clip.clip_contents = true
	_fill_clip.mouse_filter = MOUSE_FILTER_IGNORE
	_clock_layer.add_child(_fill_clip)
	_sprite(_fill_clip, "txt_jindutiao2", Rect2(0, 0, 722, 18))
	_marker = Node2D.new()
	_clock_layer.add_child(_marker)
	_spawn_rig(_clock_layer, "ui_jdt", Vector2.ZERO, "play", "")
	_spawn_rig(_marker, "ui_hh", Vector2(0, -5), "play", "loop")


func _process(delta: float) -> void:
	for row: Dictionary in _tracks:
		var node: Rig = row.rig
		if node.duration <= 0.0 or row.get("done", false): continue
		if not row.running:
			row.elapsed += delta
			node.advance(delta)
			if row.elapsed >= node.duration + 1.0 / 30.0:
				row.running = not String(row.next).is_empty() and node.play_track(row.next, true)
				row.done = not row.running
		else:
			node.advance(delta)
	if _deadline >= 0 and is_instance_valid(_clock_layer):
		var now := Time.get_ticks_msec()
		if now - _opened_at >= 100: _clock_layer.show()
		var remaining := _deadline - now
		var progress := clampf(float(remaining) / _clock_span, 0.0, 1.0)
		_fill_clip.size.x = 722.0 * progress
		_marker.position.x = -361.0 + _fill_clip.size.x
		if not _glow_started and remaining <= 5000:
			_glow_started = true
			_spawn_rig(_body, "effect_glow", BG_SIZE / 2.0, "loop", "", true)


func _spawn_rig(parent: Node, suffix: String, p: Vector2, track: String, next: String, loop := false) -> Rig:
	var node := Rig.new()
	node.name = "Native_" + suffix
	node.position = p
	parent.add_child(node)
	if not node.open_effect(ART + "Ss_vfx_sxq_" + suffix, track, loop):
		node.queue_free()
		return null
	_tracks.append({"rig": node, "elapsed": 0.0, "next": next, "running": loop})
	return node


func _button(asset: String, caption: String, points: int, ink: Color, center: Vector2) -> TextureButton:
	var node := TextureButton.new()
	node.texture_normal = _texture(asset)
	var extent := node.texture_normal.get_size() if node.texture_normal != null else Vector2(154, 60)
	node.size = extent
	node.position = center - extent / 2.0
	node.accessibility_name = caption
	node.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_body.add_child(node)
	_label(node, "Caption", caption, Rect2(Vector2.ZERO, extent), points, ink)
	return node


func _label(parent: Node, caption_name: String, caption: String, bounds: Rect2, points: int, ink: Color) -> Label:
	var node := Label.new()
	node.name = caption_name
	node.text = caption
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_override("font", _font())
	node.add_theme_color_override("font_color", ink)
	node.add_theme_font_size_override("font_size", points)
	node.position = bounds.position
	node.size = bounds.size
	parent.add_child(node)
	return node


func _sprite(parent: Node, asset: String, bounds: Rect2) -> void:
	var sprite := TextureRect.new()
	sprite.texture = _texture(asset)
	sprite.mouse_filter = MOUSE_FILTER_IGNORE
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.position = bounds.position
	sprite.size = bounds.size
	parent.add_child(sprite)


func _texture(asset: String) -> Texture2D:
	var path := ART + "jnmb_sxq_" + asset + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null


func _font() -> Font:
	return load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH, "Font") else ThemeDB.fallback_font


func _relayout() -> void:
	if not is_instance_valid(_body): return
	var unit := minf(size.x / SURFACE.x, size.y / SURFACE.y)
	_body.scale = Vector2.ONE * unit
	_body.position = (size - BG_SIZE * unit) / 2.0
