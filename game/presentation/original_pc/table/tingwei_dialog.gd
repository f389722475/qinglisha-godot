extends Control
## UITingWeiDlg 17–235, original 1599. This component only edits a private
## draft; the available set and commit IDs come from the current reply.
signal submitted(id: String, request: int, revision: int)

const Assets := preload("res://appearance/local_resources.gd")
const Art := preload("res://presentation/original_pc/hud/hud_art.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const Tone := preload("res://presentation/original_pc/corner_tone.gdshader")
const DIR := "original_pc/tingwei_dialog/"
const CANVAS := Vector2(1334, 750)
const GROUP := Vector2(667, 410.5)
const CAPTIONS := ["非锁定技失效", "给出指定牌", "本次伤害+1", "随机被弃置牌"]
const NONE := Vector2i(-1, -1)


var _canvas := Control.new()
var _clock := Clock.new()
var _buttons: Array[TextureButton] = []
var _labels: Array[Label] = []
var _confirm: TextureButton
var _tip: Label
var _idle_art: Texture2D
var _active_art: Texture2D
var _disabled_art: Texture2D
var _gray := ShaderMaterial.new()
var _stamp := NONE
var _offers := {}
var _allowed := 0
var mask := 0
var _sent := false


func _ready() -> void:
	name = "PCTingWei1599"
	z_index = 33
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	add_child(_canvas)
	_canvas.size = CANVAS
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	# SgsConfig:71–75 and UITingWeiDlg:51,185,193,201:
	# bg 1350×764 centered; contentbg is 303 tall (top inset 35).
	# Position is converted from original up-Y to the native PC canvas.
	_picture("TingWeiBackdrop", _art("jnmb_smc_di"), CANVAS * 0.5)
	_picture("TingWeiTitle", _art("game_skill_tittle_1599"), Vector2(667, 147))
	_idle_art = _art("jnmb_smc_txt_di")
	_active_art = _art("jnmb_smc_txt_di_2")
	_disabled_art = _art("jnmb_smc_txt_di_3")
	_gray.shader = Tone
	_gray.set_shader_parameter("disabled_tone", true)
	for i in 4:
		var center := GROUP + Vector2(-161 + (i % 2) * 350, -125 + floori(i / 2.0) * 103)
		var b := _button("TingWeiOption%d" % (i + 1), CAPTIONS[i], _idle_art, center, Vector2(322,84))
		b.pressed.connect(_toggle.bind(i))
		_buttons.append(b)
		var text := _label(CAPTIONS[i], 36, Color8(255,247,222), center, Vector2(330,88))
		text.name = "TingWeiOptionText%d" % (i + 1)
		_labels.append(text)
	_confirm = _button("TingWeiConfirm", "确定", _art("jnmb_smc_btn1"), GROUP + Vector2(0,176), Vector2(328,108))
	_confirm.pressed.connect(_commit)
	_tip = _label("", 24, Color8(221,187,78), Vector2(667,471), Vector2(850,40))
	var text_font := FontVariation.new()
	text_font.base_font = Art.FONT
	text_font.spacing_glyph = -2
	_tip.add_theme_font_override("font", text_font)
	_canvas.add_child(_clock)
	_clock.visibility_changed.connect(_clock_changed)
	_clock.name = "TingWeiClock"
	_clock._patch(_clock.backdrop, _art("jnmb_smc_jindutiaodi"))
	_clock._patch(_clock.fill, _art("jnmb_smc_jindutiao"))
	# UIGameBaseDlg:L6 imports UITimeBar, not the unrelated GameTimeBar.
	# UITimeBar:25–39: root 798×18, centered clip 830×66, fill moves up by 7.
	_clock.size = Vector2(798,18)
	_clock.backdrop.size = _clock.size
	_clock.fill.size = Vector2(830,66)
	_clock.fill.position.y = -7
	_clock.clipping.position = Vector2(-16,-24)
	_clock.scale.x = 0.8
	_clock.position = Vector2(667.0 - 798.0 * 0.4,628)
	resized.connect(_layout)
	hide()


func _art(key: String) -> Texture2D:
	return Assets.get_local(DIR + key + ".png") as Texture2D


func _picture(node_name: String, art: Texture2D, center: Vector2) -> void:
	var rect := TextureRect.new()
	rect.name = node_name
	rect.texture = art
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	rect.position = center - art.get_size() * 0.5
	_canvas.add_child(rect)


func _button(node_name: String, a11y: String, art: Texture2D, center: Vector2, extent: Vector2) -> TextureButton:
	var button := TextureButton.new()
	button.name = node_name
	button.accessibility_name = a11y
	button.ignore_texture_size = true
	button.texture_normal = art
	button.size = extent
	button.position = center - extent * 0.5
	_canvas.add_child(button)
	return button


func _label(text: String, point: int, ink: Color, center: Vector2, extent: Vector2) -> Label:
	var box := Label.new()
	box.text = text
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_font_override("font", Art.FONT)
	box.add_theme_font_size_override("font_size", point)
	box.add_theme_color_override("font_color", ink)
	box.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.size = extent
	box.position = center - extent * 0.5
	_canvas.add_child(box)
	return box


func present(d: Dictionary, room_clock: Dictionary, uncovered: bool) -> void:
	var spec: Dictionary = d.get("pc_tingwei_choice", {})
	if spec.is_empty():
		_stamp = NONE
		mask = 0
		_offers.clear()
		_sent = false
		_clock.bind_window({})
		hide()
		return
	var next := Vector2i(int(d.request_id), int(d.revision))
	if _stamp != next:
		_stamp = next
		mask = 0
		_sent = false
	_tip.text = d.get("hint", "")
	_offers = spec.ids.duplicate()
	_allowed = int(spec.allowed)
	mask &= _allowed
	_update_controls()
	_clock.bind_window(room_clock if uncovered else {})
	visible = uncovered and not _expired()
	_layout()


func _expired() -> bool:
	return _clock.deadline_ms >= 0 and Time.get_ticks_msec() >= _clock.deadline_ms


func _clock_changed() -> void:
	if visible and _expired():
		hide()


func _toggle(index: int) -> void:
	var bit := 1 << index
	if not visible or _sent or _expired() or (bit & _allowed) == 0: return
	mask ^= bit
	_update_controls()


func _update_controls() -> void:
	for i in 4:
		var b := _buttons[i]
		var bit := 1 << i
		b.texture_normal = _active_art if (mask & bit) != 0 else _idle_art
		b.texture_disabled = _disabled_art
		b.disabled = (bit & _allowed) == 0
		b.material = _gray if b.disabled else null
		_labels[i].add_theme_color_override("font_color", Color8(108,81,39) if (mask & bit) != 0 else Color8(255,247,222))
	_confirm.disabled = _sent or not _offers.has(mask)


func _commit() -> void:
	if not visible or _sent or _expired() or not _offers.has(mask): return
	_sent = true
	_confirm.disabled = true
	submitted.emit(_offers[mask], _stamp.x, _stamp.y)


func _layout() -> void:
	var fit := minf(size.x / CANVAS.x, size.y / CANVAS.y)
	_canvas.scale = Vector2.ONE * fit
	_canvas.position = (size - CANVAS * fit) * 0.5


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
