extends RefCounted
## Common native chrome for the Army8 opening pages.
const Assets := preload("res://appearance/local_resources.gd")
const HudArt := preload("res://presentation/original_pc/hud/hud_art.gd")
const KIT := "original_pc/army_opening/"
const DRAFT := "original_pc/army_draft/"
const BASE := "res://assets/local/original_pc/front/"
const HALL := "original_pc/front/lobby/"
const BOARD := "original_pc/board_surface/table_19_1.jpg"
const FRAME := "original_pc/army_lord_select/game_chr_info_bg.png"
const INK := Color("#d7c09c")
const PAPER := Color("#f8f2d5")
const BAR_SIZE := Vector2(726,27)


static func put(parent: Node, node: Control, rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size


static func art(parent: Node, id: String, path: String, rect: Rect2) -> TextureRect:
	var tex := TextureRect.new()
	tex.name = id
	tex.texture = Assets.get_local(path) as Texture2D
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(parent,tex,rect)
	return tex


static func background(parent: Control) -> void:
	var tex := art(parent,"OpeningBoard",BOARD,Rect2())
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func label(parent: Control,id: String,words: String, points: int,rect: Rect2,
		color := INK, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var n := Label.new()
	n.name = id
	n.text = words
	n.horizontal_alignment = align
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_theme_font_override("font",HudArt.FONT)
	n.add_theme_font_size_override("font_size",points)
	n.add_theme_color_override("font_color",color)
	n.add_theme_color_override("font_outline_color",Color("#302925"))
	n.add_theme_constant_override("outline_size",3)
	put(parent,n,rect)
	return n


static func frame(parent: Control, id: String, rect: Rect2) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.name = id
	n.texture = Assets.get_local(FRAME) as Texture2D
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if n.texture:
		var border := n.texture.get_size()/3
		for side in [SIDE_LEFT,SIDE_RIGHT]: n.set_patch_margin(side,int(border.x))
		for side in [SIDE_TOP,SIDE_BOTTOM]: n.set_patch_margin(side,int(border.y))
	put(parent,n,rect)
	return n


# Both of the original opening lists scroll horizontally without a visible bar.
# Keep drag capture through GUI release, or a drag ending on the same card can
# confirm a general/skin rather than just moving the list.
class OpeningLane extends ScrollContainer:
	signal pan_started
	const DRAG_SLOP := 7.0
	var _tracking := false
	var _panning := false
	var _origin_x := 0.0
	var _scroll_from := 0

	func _ready() -> void:
		vertical_scroll_mode = SCROLL_MODE_DISABLED
		horizontal_scroll_mode = SCROLL_MODE_SHOW_NEVER
		follow_focus = true
		visibility_changed.connect(_reset_when_hidden)

	func blocks_card() -> bool:
		return _panning

	func _reset_when_hidden() -> void:
		if not is_visible_in_tree():
			_tracking = false
			_panning = false

	func _can_pan() -> bool:
		var bar := get_h_scroll_bar()
		return bar.max_value - bar.page > 0.5

	func _input(event: InputEvent) -> void:
		if not is_visible_in_tree(): return
		if event is InputEventMouseButton:
			var pointer: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
			if event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					_panning = false
					_tracking = _can_pan() and Rect2(Vector2.ZERO, size).has_point(pointer)
					_origin_x = pointer.x
					_scroll_from = scroll_horizontal
				else:
					_tracking = false
					if _panning: _end_pan.call_deferred()
			elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] \
					and _can_pan() and Rect2(Vector2.ZERO, size).has_point(pointer):
				var direction := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
				scroll_horizontal += direction * maxi(1, roundi(120.0 * event.factor))
				pan_started.emit()
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion and _tracking:
			var pointer: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
			var dx := pointer.x - _origin_x
			if not _panning and absf(dx) > DRAG_SLOP:
				_panning = true
				pan_started.emit()
			if _panning: scroll_horizontal = _scroll_from - roundi(dx)

	func _end_pan() -> void:
		_panning = false


class TimeBar extends "res://presentation/original_pc/hud/self_timebar.gd":
	func begin(span: int) -> void:
		var back := Assets.get_local(KIT+"timebar_bg2.png") as Texture2D
		var foreground := Assets.get_local(KIT+"timebar_bg.png") as Texture2D
		if back and foreground:
			_patch(backdrop,back)
			_patch(fill,foreground)
		size = BAR_SIZE
		backdrop.size = BAR_SIZE
		clipping.position = Vector2.ZERO
		fill.size = BAR_SIZE
		bind_window({"deadline_ms":Time.get_ticks_msec()+span,"duration_ms":span})
