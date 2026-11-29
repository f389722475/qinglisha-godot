extends Control
## Native BidDiZhuDlg geometry and art; no match authority or timer policy here.
## Mount full rect in the table visual layer, below the local player's HUD.

signal chosen(revision: int, value: int)

const Round := preload("res://rules/landlord_bid_round.gd")
const Local := preload("res://appearance/local_resources.gd")
const TONE := preload("res://presentation/original_pc/corner_tone.gdshader")
const ASSET := "original_pc/landlord_bid/"
const ART := ["happy_fight_cancel", "happy_fight_time1", "happy_fight_time2", "happy_fight_time3"]
const LABELS := ["取消叫倍（放弃）", "1倍", "2倍", "3倍"]
const EXTENTS := [Vector2(94, 98), Vector2(161, 169), Vector2(161, 169), Vector2(164, 177)]
const CENTER_STEP := 206.0
const CENTER_Y_OFFSET := 180.0

class BidButton extends Button:
	var art: Texture2D
	var tone: ShaderMaterial

	func _draw() -> void:
		var mode := get_draw_mode()
		tone.set_shader_parameter("pressed_tone", mode in [DRAW_PRESSED, DRAW_HOVER_PRESSED])
		tone.set_shader_parameter("disabled_tone", disabled)
		draw_texture(art, Vector2.ZERO)
		if has_focus(true):
			draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color("#d7c09c"), false, 1.5)

var _buttons: Dictionary[int, BidButton] = {}
var _revision := -1
var _retired_revision := -1
var _values := PackedInt32Array()
var _ready_to_render := false
var _input_allowed := false
var _pressed_revision := -1
var _pressed_value := -1


func _ready() -> void:
	name = "LandlordBidDialog"
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	_ready_to_render = true
	for value in ART.size():
		var image := Local.get_local(ASSET + ART[value] + ".png") as Texture2D
		if image == null or image.get_size() != EXTENTS[value]:
			_ready_to_render = false
			break
		var button := BidButton.new()
		button.name = "Bid_%d" % value
		button.art = image
		button.tone = ShaderMaterial.new()
		button.tone.shader = TONE
		button.material = button.tone
		button.size = EXTENTS[value]
		button.accessibility_name = LABELS[value]
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for style: StringName in [&"normal", &"focus", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		add_child(button)
		button.hide()
		button.button_down.connect(_arm.bind(value))
		button.pressed.connect(_choose.bind(value))
		_buttons[value] = button
	resized.connect(_arrange)


func present(view: Dictionary, input_allowed := true) -> void:
	var revision := int(view.get("revision", -1))
	if revision < _revision:
		return
	if revision > _revision:
		_clear_press()
	_revision = revision
	var offered: Variant = view.get("legal_bids", PackedInt32Array())
	# Do not arm from observers, malformed data, stale/out-of-order responses or a re-render of this submission.
	_values = offered if offered is PackedInt32Array and _ready_to_render and revision >= 0 and revision > _retired_revision 		and int(view.get("phase", Round.Phase.CLOSED)) == Round.Phase.BIDDING and int(view.get("active_seat", -1)) >= 0 		and offered == Round.legal_values(int(view.get("highest_bid", -1))) else PackedInt32Array()
	_input_allowed = input_allowed
	_sync()


func dismiss() -> void:
	_retired_revision = maxi(_revision, _retired_revision)
	_values.clear()
	_input_allowed = false
	_sync()


func _sync() -> void:
	if not _input_allowed or not _values.has(_pressed_value):
		_clear_press()
	for value in _buttons:
		var button := _buttons[value]
		button.visible = _values.has(value)
		button.disabled = not _input_allowed or not button.visible
		if button.disabled and button.has_focus():
			button.release_focus()
	visible = not _values.is_empty()
	_arrange()


func _clear_press() -> void:
	_pressed_revision = -1
	_pressed_value = -1


func _arm(value: int) -> void:
	if is_visible_in_tree() and _input_allowed and _values.has(value):
		_pressed_revision = _revision
		_pressed_value = value


func _choose(value: int) -> void:
	# A release from a press made under an older request cannot select a still-visible icon for the next seat.
	if not is_visible_in_tree() or not _input_allowed or not _values.has(value) \
			or _pressed_value != value or _pressed_revision != _revision:
		return
	var revision := _revision
	dismiss() # Original callback hides immediately; stale input may not submit again.
	chosen.emit(revision, value)


func _arrange() -> void:
	# Original L182–205 / L225–234: 161px nominal positions, 45px gap;
	# with two entries the expanded gap retains the end positions of the 3-slot row.
	var stride := CENTER_STEP if _values.size() == 3 else CENTER_STEP * 2
	for i in _values.size():
		var button := _buttons[_values[i]]
		var x := (float(i) - float(_values.size() - 1) * 0.5) * stride
		button.position = size * 0.5 + Vector2(x, CENTER_Y_OFFSET) - button.size * 0.5
