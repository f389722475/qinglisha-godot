extends Control
## PC UIDaoShuDlg: immediate TYPE_SELECT and confirmed TYPE_MUL_SELECT.
## The caller supplies authorised rows and opaque receipts; toggles are local.
signal submitted(id: String, request: int, revision: int)

const Art := preload("res://presentation/original_pc/table/portrait_art.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const Tone := preload("res://presentation/original_pc/corner_tone.gdshader")
const FontPC := preload("res://assets/local/original_pc/player/wenq.ttf")
const Band := preload("res://assets/local/original_pc/avatar_cards/game_skill_tittle_bg.png")
const CancelPlate := preload("res://assets/local/original_pc/avatar_cards/game_skill_btn_cancel.png")
const CancelWord := preload("res://assets/local/original_pc/avatar_cards/game_skill_label_cancel.png")
const DESIGN := Vector2(1334, 750)
const OPTION := Vector2(300, 72)
const MULTI_OPTION := Vector2(320, 72)
const CONTENT_H := 212.0 # UIDaoShuDlg:69–84; 182 + 2×10 + 10.
const TIP_H := 40.0

var _canvas := Control.new()
var _band := NinePatchRect.new()
var _items := Control.new()
var _title: TextureRect
var _cancel: Action
var _confirm: Button
var _hint: Label
var _clock: Clock
var _buttons: Array[TextureButton] = []
var _stamp := Vector2i(-1, -1)
var _cancel_id := ""
var _pending := false
var _gray: ShaderMaterial
var _multi := false
var _mask := 0
var _receipts := {}


func _ready() -> void:
	name = "PCDaoShuSelectString"
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_band.texture = Band
	_band.patch_margin_left = 659
	_band.patch_margin_right = 674
	_band.patch_margin_top = 72
	_band.patch_margin_bottom = 52
	_band.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.add_child(_band)
	_title = Art.pic(_canvas, null, Vector2.ZERO)
	_items.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.add_child(_items)
	_cancel = Action.new()
	_cancel.name = "DaoShuCancel"
	_cancel.text = "取消"
	_cancel.accessibility_name = _cancel.text
	_cancel.background_texture = CancelPlate
	_cancel.word_texture = CancelWord
	_cancel.word_centered = true
	_cancel.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Art.mount(_canvas, _cancel, Vector2.ZERO, CancelPlate.get_size())
	_cancel.pressed.connect(back)
	_confirm = Action.make_dialog_confirm("DaoShuConfirm")
	Art.mount(_canvas, _confirm, Vector2.ZERO, _confirm.custom_minimum_size)
	_confirm.pressed.connect(func() -> void: _send(String(_receipts.get(_mask, ""))))
	_confirm.hide()
	_clock = Clock.new()
	_clock.name = "DaoShuClock"
	_clock.scale.x = 0.8
	_canvas.add_child(_clock)
	_clock.visibility_changed.connect(_clock_changed)
	_hint = Label.new()
	_hint.mouse_filter = MOUSE_FILTER_IGNORE
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.add_theme_font_override(&"font", FontPC)
	_hint.add_theme_font_size_override(&"font_size", 24)
	_hint.add_theme_color_override(&"font_color", Color("#e2e1d9"))
	_canvas.add_child(_hint)
	_gray = ShaderMaterial.new()
	_gray.shader = Tone
	_gray.set_shader_parameter(&"disabled_tone", true)
	resized.connect(_layout)
	hide()


func present(title: Texture2D, plate: Texture2D, options: Array[Dictionary], hint: String,
		cancel_id: String, stamp: Vector2i, window: Dictionary) -> void:
	if stamp != _stamp or _multi:
		_clear()
		_multi = false
		_confirm.hide()
		_stamp = stamp
		_cancel_id = cancel_id
		_cancel.name = "DaoShuCancel"
		_cancel.visible = not cancel_id.is_empty()
		for option: Dictionary in options:
			var i := _buttons.size()
			var id := String(option.get("id", ""))
			var forbidden: bool = option.get("disabled", false) or id.is_empty()
			var button := Art.hit(_items, "DaoShuOption_%d" % int(option.index), option.caption, plate,
					Vector2((i % 2) * 340 - 160, int(i / 2.0) * 72 - 34) - OPTION * 0.5, OPTION)
			button.stretch_mode = TextureButton.STRETCH_SCALE
			# UIDaoShuDlg:147–160 uses size 30 and RGB(36,31,20) only.
			var label := Art.label(button, option.caption, Vector2.ZERO, OPTION, 30, Color8(36,31,20))
			label.add_theme_constant_override(&"outline_size", 0)
			if forbidden:
				# UIDaoShuDlg:197–199 keeps the original slot and applies
				# graySprite to the whole button, rather than removing it.
				button.disabled = true
				button.focus_mode = Control.FOCUS_NONE
				button.mouse_default_cursor_shape = Control.CURSOR_ARROW
				button.material = _gray
				label.use_parent_material = true
			else:
				button.pressed.connect(_send.bind(id))
			_buttons.append(button)
		_hint.text = hint
		_title.texture = title
		_title.size = title.get_size()
	_clock.bind_window(window)
	show()
	_layout()


func present_multi(title: Texture2D, plate: Texture2D, glow: Texture2D,
		options: Array, receipts: Dictionary, hint: String, cancel_id: String,
		stamp: Vector2i, window: Dictionary, prefix: String) -> void:
	if stamp != _stamp or not _multi:
		_clear()
		_stamp = stamp
		_multi = true
		_receipts = receipts.duplicate()
		_cancel_id = cancel_id
		_cancel.name = prefix + "BranchesCancel"
		_cancel.visible = not cancel_id.is_empty()
		_confirm.name = prefix + "BranchesConfirm"
		_confirm.show()
		for option: Dictionary in options:
			var i := _buttons.size()
			var bit := int(option.bit)
			var at := Vector2((i % 2) * 340 - 160, floori(i / 2.0) * 72 - 34)
			var button := Art.hit(_items, "%sOption_%d" % [prefix, int(option.index)], option.caption,
				null, at - MULTI_OPTION * 0.5, MULTI_OPTION)
			_nine_patch(button, "ScrollPlate", plate, MULTI_OPTION)
			var label := Art.label(button, option.caption, Vector2.ZERO, MULTI_OPTION, 30, Color8(36, 31, 20))
			label.add_theme_constant_override(&"outline_size", 0)
			# UIDaoShuDlg L302–305: the 316×77 nine-patch and the scroll
			# deliberately have different sizes but exactly the same center.
			var light := _nine_patch(button, "SelectionGlow", glow, MULTI_OPTION + Vector2(-4, 5))
			light.hide()
			button.pressed.connect(_toggle.bind(bit, light))
			_buttons.append(button)
		_hint.text = hint
		_title.texture = title
		_title.size = title.get_size()
		_confirm.disabled = not _receipts.has(_mask)
	_clock.bind_window(window)
	visible = not _expired()
	_layout()


func _nine_patch(button: TextureButton, node_name: String, art: Texture2D, span: Vector2) -> NinePatchRect:
	var patch := NinePatchRect.new()
	patch.name = node_name
	patch.texture = art
	patch.mouse_filter = MOUSE_FILTER_IGNORE
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		var edge := art.get_width() if side in [SIDE_LEFT, SIDE_RIGHT] else art.get_height()
		patch.set_patch_margin(side, int(edge / 3.0))
	Art.mount(button, patch, (MULTI_OPTION - span) * 0.5, span)
	return patch


func _toggle(bit: int, light: NinePatchRect) -> void:
	if not _multi or not is_visible_in_tree() or _pending or _expired(): return
	_mask ^= bit
	light.visible = (_mask & bit) != 0
	_confirm.disabled = not _receipts.has(_mask)


func back() -> bool:
	if _cancel_id.is_empty() or not is_visible_in_tree(): return false
	_send(_cancel_id)
	return true


func _expired() -> bool:
	return _clock.deadline_ms >= 0 and Time.get_ticks_msec() >= _clock.deadline_ms


func _clock_changed() -> void:
	if _multi and visible and _expired(): hide()


func _layout() -> void:
	if _title == null: return
	var factor := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_canvas.scale = Vector2.ONE * factor
	_canvas.position = (size - DESIGN * factor) * 0.5
	var clock_h := Clock.DESIGN.y if _clock.deadline_ms >= 0 else 0.0
	var height := 50.0 + CONTENT_H + clock_h + TIP_H + 40.0
	var y := (DESIGN.y - height) * 0.5
	var cx := DESIGN.x * 0.5
	_band.position = Vector2(0, y)
	_band.size = Vector2(DESIGN.x, height)
	_title.position = Vector2(cx - _title.size.x * 0.5, y)
	_items.position = Vector2(cx, y + 35 + CONTENT_H * 0.5 + (30 if _multi else 10))
	if _multi:
		# L323/L334: cancel and confirm share the same row and retain their centers.
		_cancel.position = _items.position + Vector2(208, 67) - _cancel.size * 0.5
		_confirm.position = _items.position + Vector2(0, 67) - _confirm.size * 0.5
	else:
		_cancel.position = _items.position + Vector2(0, 90) - _cancel.size * 0.5
	var clock_y := y + 35 + CONTENT_H + 20
	_clock.position = Vector2(cx - Clock.DESIGN.x * 0.4, clock_y)
	_hint.position = Vector2(0, clock_y + clock_h + 10)
	_hint.size = Vector2(DESIGN.x, TIP_H)


func _clear() -> void:
	for b: TextureButton in _buttons:
		_items.remove_child(b)
		b.queue_free()
	_buttons.clear()
	_pending = false
	_mask = 0
	_receipts.clear()


func dismiss() -> void:
	_stamp = Vector2i(-1, -1)
	_cancel_id = ""
	_clear()
	_clock.bind_window({})
	hide()


func _send(id: String) -> void:
	if id.is_empty() or _pending or not is_visible_in_tree() or (_multi and _expired()): return
	_pending = true
	submitted.emit(id, _stamp.x, _stamp.y)
