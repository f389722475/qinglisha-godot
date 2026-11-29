extends Control
## Liuli's round menu: a responsive shortcut layer over the live table.

signal picked(action: String)
signal dismiss_requested

const S := preload("res://presentation/liuli/skin.gd")
const U := preload("res://presentation/ui_kit.gd")
const DISC := preload("res://presentation/liuli/round_disc.gdshader")
const COMPACT_WIDTH := 360.0
const HIT_SIZE := 44.0
const EDGE := 10.0
const TOP_ACTIONS := [
	["options", "选项", "打开本机选项"],
	["sound", "♫", "打开音效设置"],
	["ban", "禁将", "禁将扩展尚未接入"],
	["search", "全能搜索", "原版搜索扩展尚未接入"],
	["deck", "牌堆", "查看公开牌池统计，不显示牌堆顺序"],
	["wuxie", "不出无懈", ""],
	["identities", "显示身份", "当前不会读取暗置身份"],
	["edit_motion", "编辑动皮参数", "运行时动皮参数编辑尚未接入"],
	["spine", "预览 Spine", "打开已导入动皮的原生预览"],
]
const ROUNDS := [
	["restart", "重来", Vector2.UP],
	["history", "记录", Vector2.LEFT],
	["auto", "托管", Vector2.RIGHT],
	["leave", "退出", Vector2.DOWN],
]

class RoundAction extends Button:
	func _has_point(point: Vector2) -> bool:
		var radius := size.x * 0.5
		return point.distance_squared_to(size * 0.5) <= radius * radius

var _stage: Control
var _scroll: ScrollContainer
var _top: HFlowContainer
var _options: Button
var _wuxie: Button
var _rounds: Dictionary = {}
var _fitted_width := -1.0
var _compact := false
var _native_raster_font: FontFile


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	var shade := ColorRect.new()
	shade.color = Color("#3c342c63")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.fit(shade, self)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(EDGE))
	U.fit(margin, self)
	# Keep the modal viewport bounded even if a portrait/short window cannot
	# fit all the wrapped controls. The same buttons scroll, no parallel menu.
	_scroll = ScrollContainer.new()
	_scroll.name = "RoundShortcutScroll"
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_scroll.follow_focus = true
	margin.add_child(_scroll)
	_scroll.get_v_scroll_bar().custom_minimum_size.x = 8.0
	_scroll.get_v_scroll_bar().add_theme_stylebox_override("scroll", U.box(Color("#201a1677"), Color.TRANSPARENT, 4))
	_scroll.get_v_scroll_bar().add_theme_stylebox_override("grabber", U.box(Color("#b29964cf"), Color.TRANSPARENT, 4))
	_scroll.get_v_scroll_bar().add_theme_stylebox_override("grabber_highlight", U.box(Color("#e0c38ae0"), Color.TRANSPARENT, 4))
	_scroll.get_v_scroll_bar().add_theme_stylebox_override("grabber_pressed", U.box(Color("#f3d79ee0"), Color.TRANSPARENT, 4))
	var content := U.vbox(6)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	var focus := U.box(Color.TRANSPARENT, Color("#cab17a88"), 7)
	_top = HFlowContainer.new()
	_top.name = "RoundSystemBar"
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_theme_constant_override("h_separation", 6)
	_top.add_theme_constant_override("v_separation", 6)
	content.add_child(_top)
	for entry in TOP_ACTIONS:
		var key: String = entry[0]
		var label: String = entry[1]
		var b := Button.new()
		b.name = "Round_" + key
		b.text = label
		b.tooltip_text = entry[2]
		b.disabled = key not in ["options", "sound", "deck", "spine"]
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not b.disabled else Control.CURSOR_ARROW
		b.custom_minimum_size = Vector2(maxf(46.0, label.length() * 24.0 + 20.0), 43.0)
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_stylebox_override("normal", U.box(Color("#29221dc7"), Color("#110e0d5c"), 7))
		b.add_theme_stylebox_override("hover", U.box(Color("#463629e8"), Color("#a78d56b8"), 7))
		b.add_theme_stylebox_override("pressed", U.box(Color("#221b16ef"), Color("#c8a965aa"), 7))
		b.add_theme_stylebox_override("disabled", U.box(Color("#2b241fb9"), Color("#18120d50"), 7))
		b.add_theme_stylebox_override("focus", focus)
		b.pressed.connect(_choose.bind(key))
		_top.add_child(b)
		if key == "options":
			_options = b
		elif key == "wuxie":
			_wuxie = b
			b.toggle_mode = true
			b.add_theme_stylebox_override("pressed", U.box(Color("#725927ef"), Color("#e6c274"), 7))
			b.add_theme_stylebox_override("hover_pressed", U.box(Color("#84682eef"), Color("#ffda86"), 7))
			b.add_theme_color_override("font_pressed_color", Color("#fff5cc"))
	set_wuxie_state(false, false)
	_stage = Control.new()
	_stage.name = "RoundActions"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.custom_minimum_size.y = 185.0
	content.add_child(_stage)
	var plate_shader := ShaderMaterial.new()
	plate_shader.shader = DISC
	var empty := StyleBoxEmpty.new()
	for entry in ROUNDS:
		var key: String = entry[0]
		var b := RoundAction.new()
		b.name = "Round_" + key
		b.text = entry[1]
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(state, empty)
		var round_focus := U.box(Color.TRANSPARENT, Color("#cab17aaa"), 256)
		b.add_theme_stylebox_override("focus", round_focus)
		b.add_theme_color_override("font_color", Color("#fff8ed"))
		b.pressed.connect(_choose.bind(key))
		_stage.add_child(b)
		var plate := S.image("arena.RoundClockArt")
		plate.material = plate_shader
		plate.show_behind_parent = true
		U.fit(plate, b)
		b.mouse_entered.connect(func() -> void:
			if not b.disabled:
				plate.self_modulate = Color(1.14, 1.10, 1.00))
		b.mouse_exited.connect(func() -> void: plate.self_modulate = Color.WHITE)
		_rounds[key] = b
	_stage.resized.connect(_arrange)
	_arrange()


func set_wuxie_state(allowed: bool, enabled: bool, present := true) -> void:
	_wuxie.visible = present
	_wuxie.disabled = not allowed
	_wuxie.set_pressed_no_signal(enabled and allowed)
	_wuxie.mouse_default_cursor_shape = CURSOR_POINTING_HAND if allowed else CURSOR_ARROW
	_wuxie.accessibility_name = "不出无懈 · " + ("已开启" if enabled and allowed else "未开启")
	_wuxie.tooltip_text = ("本局跳过本席无懈询问，再点关闭" if enabled else "本局跳过本席无懈询问，可随时关闭") \
		if allowed else "只在本席存活的实局可用"
	_wuxie.accessibility_description = _wuxie.tooltip_text


func fit_width(width: float) -> void:
	if is_equal_approx(_fitted_width, width):
		return
	_fitted_width = width
	_compact = width < COMPACT_WIDTH
	var inner := maxf(HIT_SIZE, width - EDGE * 2.0 - _scroll.get_v_scroll_bar().get_combined_minimum_size().x)
	var gap := float(_top.get_theme_constant("h_separation"))
	var tile := floorf((inner - gap * (2.0 if inner >= 214.0 else 1.0)) / (3.0 if inner >= 214.0 else 2.0))
	for button: Button in _top.get_children():
		var count := float(button.text.length())
		var font_size := 24 if not _compact else clampi(floori((tile - 8.0) / count), 10, 17)
		button.add_theme_font_size_override("font_size", font_size)
		if _compact:
			button.custom_minimum_size = Vector2(maxf(HIT_SIZE, tile), HIT_SIZE)
			button.clip_text = true
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			button.custom_minimum_size = Vector2(maxf(46.0, count * 24.0 + 20.0), HIT_SIZE)
			button.clip_text = false
			button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if _compact and _native_raster_font == null:
		# The panel uses actual pixels; the inherited window oversampling
		# no longer describes this layer after the scale is compensated.
		var font := _options.get_theme_font("font") as FontFile
		if font != null:
			_native_raster_font = font.duplicate() as FontFile
			_native_raster_font.oversampling = 1.0
	for button: Button in _top.get_children() + _stage.get_children():
		if _compact and _native_raster_font != null:
			button.add_theme_font_override("font", _native_raster_font)
		else:
			button.remove_theme_font_override("font")
	_arrange()


func open(autoplay: bool, replay: bool) -> void:
	_rounds.auto.text = "取消托管" if autoplay else "托管"
	_rounds.auto.disabled = replay
	_rounds.restart.disabled = replay
	_rounds.auto.modulate = Color(0.72, 0.72, 0.72) if replay else (Color(1.13, 1.08, 0.80) if autoplay else Color.WHITE)
	_rounds.restart.modulate = Color(0.72, 0.72, 0.72) if replay else Color.WHITE
	_scroll.scroll_vertical = 0
	show()
	_arrange()
	_options.grab_focus()


func _arrange() -> void:
	if _stage.size.x <= 0.0 or _stage.size.y <= 0.0:
		return
	var diameter := minf(154.0, minf(_stage.size.x, _stage.size.y) / 3.52)
	var center := _stage.size * 0.5
	for entry in ROUNDS:
		var b: Button = _rounds[entry[0]]
		var offset: Vector2 = entry[2]
		var font_ratio := 0.27 if b.text.length() > 2 else 0.43
		b.add_theme_font_size_override("font_size", maxi(12 if _compact else 16, roundi(diameter * font_ratio)))
		S.rect(b, Rect2(center + offset * diameter * 1.12 - Vector2.ONE * diameter * 0.5, Vector2.ONE * diameter))


func _choose(action: String) -> void:
	picked.emit(action)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not event.pressed:
			dismiss_requested.emit()
