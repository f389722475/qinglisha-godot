extends Control
## SettingMenu.lua:55–62,96–123,148–162,658–673,1100–1441;
## BaseTabDlg.lua:10–16,72–118; BaseDlg2.lua:77–82,118–129.
## Layout is in the retail padded dialog's coordinates, converted from Cocos Y-up.

const Prefs := preload("res://application/client_preferences.gd")
const ART := "res://assets/local/original_pc/front_system_settings/"
const SOUND_ART := "res://assets/local/original_pc/front_sound_widgets/"
const FONT := preload("res://assets/local/original_pc/player/wenq.ttf")
const FRAME_SIZE := Vector2(729 + 32 + 32, 470 + 32 + 60)
const TAB_SIZE := Vector2(214, 106)
const TAB_POS := Vector2(-122, 18)
const TAB_PITCH := 106.0 - 25.0
const WIDTH := 610.0
const ROW := 57.0
const GOLD := Color("#d7c09c")
const INK := Color("#773f1e")
const TABS := ["系统", "游戏", "个性化"]
const IDS := ["TabSystem", "TabGame", "TabPersonal"]

var app
var content: Control
var scroller: ScrollContainer
var _fullscreen: Button
var _resolution: OptionButton
var _vsync: Button
var _hdr: Button
var _status: Label
var _resolution_note: Label
var _resolution_options: Dictionary
var _checks: Dictionary[String, TextureRect] = {}


func build(front: Control, tab: String, select_tab: Callable) -> void:
	app = front
	name = "NativeSettingPane"
	size = FRAME_SIZE
	position = (front.DESIGN - FRAME_SIZE) * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backing := NinePatchRect.new()
	backing.name = "NativeSettingsFrame"
	backing.texture = _art("public-dialog-bg")
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.size = FRAME_SIZE
	# BaseDlg2 uses a Scale9Sprite without an explicit cap rect (default thirds).
	backing.patch_margin_left = 100
	backing.patch_margin_right = 100
	backing.patch_margin_top = 100
	backing.patch_margin_bottom = 100
	add_child(backing)
	for i in TABS.size():
		var b := TextureButton.new()
		b.name = IDS[i]
		b.disabled = tab == TABS[i]
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_SCALE
		b.size = TAB_SIZE
		b.position = TAB_POS + Vector2(0, i * TAB_PITCH)
		b.texture_normal = _art("public-tab-unselected")
		b.texture_disabled = _art("public-tab-selected")
		b.accessibility_name = TABS[i]
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		add_child(b)
		label(b, TABS[i], Rect2(Vector2.ZERO, TAB_SIZE), 35, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		b.pressed.connect(select_tab.bind(TABS[i]))
	# Local explicit dismissal continues to share the normal modal policy and Escape handling.
	app._image_button(self, "Close", "返回", "pubbtn_back.png",
		Vector2(FRAME_SIZE.x - 30, 28), Vector2(38, 38), app._close_overlay)

	scroller = ScrollContainer.new()
	scroller.name = "NativeSettingsScroll"
	scroller.position = Vector2(100, 30)
	scroller.size = FRAME_SIZE - Vector2(100, 100)
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroller.follow_focus = true
	scroller.scroll_deadzone = 10
	add_child(scroller)
	content = Control.new()
	content.name = "SettingsContent"
	content.custom_minimum_size = Vector2(WIDTH, 430)
	scroller.add_child(content)
	if tab == "系统":
		_build_system()


func label(parent: Control, words: String, rect: Rect2, points: int, ink := INK,
		alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var item := Label.new()
	item.text = words
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.horizontal_alignment = alignment
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_font_override("font", FONT)
	item.add_theme_font_size_override("font_size", points)
	item.add_theme_color_override("font_color", ink)
	item.position = rect.position
	item.size = rect.size
	parent.add_child(item)
	return item


func heading(words: String, y: float) -> void:
	label(content, words, Rect2(0, y, WIDTH, 32), 27)


func _backplate(at: Rect2) -> void:
	var bg := NinePatchRect.new()
	bg.texture = _art("publicui_setting_btn_bg", SOUND_ART)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.position = at.position
	bg.size = at.size
	bg.patch_margin_left = 93
	bg.patch_margin_right = 93
	bg.patch_margin_top = 19
	bg.patch_margin_bottom = 19
	content.add_child(bg)


func toggle_row(key: String, caption: String, at: Rect2, change: Callable) -> Button:
	_backplate(at)
	var b := Button.new()
	b.name = key
	b.accessibility_name = caption
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.position = at.position
	b.size = at.size
	b.flat = true
	b.toggle_mode = true
	content.add_child(b)
	label(b, caption, Rect2(25, 0, at.size.x - 100, at.size.y), 24, GOLD)
	var mark := TextureRect.new()
	mark.name = "Checkmark"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.position = Vector2(at.size.x - 76, (at.size.y - 34.0) / 2.0)
	mark.size = Vector2(34, 34)
	b.add_child(mark)
	_checks[key] = mark
	b.toggled.connect(change)
	return b


func checked(b: Button, active: bool) -> void:
	b.set_pressed_no_signal(active)
	var mark := _checks.get(String(b.name)) as TextureRect
	if mark != null:
		mark.texture = _art("checkbtn_selected" if active else "checkbtn_unselected", SOUND_ART)


func _style_option(box: OptionButton, at: Rect2, key: String, caption: String) -> void:
	box.name = key
	box.accessibility_name = caption
	box.position = at.position
	box.size = at.size
	box.add_theme_font_override("font", FONT)
	box.add_theme_font_size_override("font_size", 25)
	for s: StringName in [&"font_color", &"font_focus_color", &"font_pressed_color", &"font_hover_color"]:
		box.add_theme_color_override(s, GOLD)
	var style := StyleBoxTexture.new()
	style.texture = _art("publicui_setting_btn_bg", SOUND_ART)
	style.content_margin_left = 25
	style.content_margin_right = 22
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	style.set_texture_margin(SIDE_LEFT, 93)
	style.set_texture_margin(SIDE_RIGHT, 93)
	style.set_texture_margin(SIDE_TOP, 19)
	style.set_texture_margin(SIDE_BOTTOM, 19)
	for s: StringName in [&"normal", &"pressed", &"hover", &"disabled"]:
		box.add_theme_stylebox_override(s, style)
	var arrow := _art("pub_arrow_down")
	if arrow != null:
		box.add_theme_icon_override("arrow", arrow)
		box.add_theme_constant_override("arrow_margin", 24)
	var popup := box.get_popup()
	popup.add_theme_font_override("font", FONT)
	popup.add_theme_font_size_override("font_size", 24)
	popup.add_theme_color_override("font_color", GOLD)
	popup.add_theme_constant_override("v_separation", 9)
	var selection := StyleBoxTexture.new()
	selection.texture = _art("pub_item_selected_s1")
	popup.add_theme_stylebox_override("hover", selection)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#483a30")
	plate.border_color = Color("#ab9267")
	plate.set_border_width_all(1)
	popup.add_theme_stylebox_override("panel", plate)
	content.add_child(box)


func _build_system() -> void:
	content.custom_minimum_size.y = 576
	var prefs := Prefs.live()
	heading("分辨率", 0)
	_resolution = OptionButton.new()
	_resolution.allow_reselect = true
	_style_option(_resolution, Rect2(0, 36, 280, ROW), "WindowResolution", "窗口分辨率")
	_resolution.item_selected.connect(func(index: int) -> void:
		var key: String = _resolution.get_item_metadata(index)
		var now: Dictionary = app._display.retail_window_choices()
		if now.available and now.options.has(key):
			prefs.choose_retail_window_resolution(key))
	_fullscreen = toggle_row("WindowMode", "全屏", Rect2(330, 36, 280, ROW), func(on: bool) -> void:
		prefs.choose_display_mode("fullscreen" if on else "windowed"))
	_resolution_note = label(content, "", Rect2(2, 94, WIDTH, 25), 17)

	heading("显示设置", 120)
	var fps := OptionButton.new()
	_style_option(fps, Rect2(0, 156, 280, ROW), "FrameCap", "帧率上限")
	fps.tooltip_text = "实际渲染帧率还取决于设备负载和垂直同步。"
	for cap: int in Prefs.FRAME_CAPS:
		fps.add_item("%d FPS" % cap, cap)
	fps.select(fps.get_item_index(prefs.frame_cap))
	fps.item_selected.connect(func(index: int) -> void: prefs.choose_frame_cap(fps.get_item_id(index)))
	_vsync = toggle_row("VSync", "垂直同步", Rect2(330, 156, 280, ROW), prefs.choose_vsync)
	_hdr = toggle_row("HDROutput", "HDR 输出", Rect2(0, 216, 280, ROW), prefs.choose_hdr_output)
	var shake := toggle_row("SkinAttackShake", "皮肤抖屏效果", Rect2(330, 216, 280, ROW),
		func(on: bool) -> void:
			prefs.choose_skin_attack_shake(on)
			checked(content.get_node("SkinAttackShake") as Button, on))
	checked(shake, prefs.skin_attack_shake)
	_status = label(content, "", Rect2(2, 273, WIDTH, 23), 16)
	_status.name = "HDROutputStatus"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading("声音设置", 293)
	app._sound_rows(content, Vector2(0, 326))
	var baseline := label(content, "%d × %d · 原版设计基准；窗口大小不改变牌桌比例。" % [app.DESIGN.x, app.DESIGN.y],
		Rect2(2, 552, WIDTH, 23), 16)
	baseline.name = "RetailDisplayBaseline"
	_refresh()
	prefs.display_output_changed.connect(_refresh)
	app._display.display_changed.connect(_refresh)
	var timer := Timer.new()
	timer.wait_time = 0.8
	add_child(timer)
	timer.timeout.connect(_refresh)
	timer.start()


func _refresh() -> void:
	var prefs := Prefs.live()
	var output: Dictionary = app._display.output_status()
	_fullscreen.disabled = not app._display.can_change_window()
	checked(_fullscreen, prefs.display_mode == "fullscreen")
	var window: Dictionary = app._display.retail_window_choices()
	var options: Dictionary = window.options
	if options != _resolution_options:
		_resolution_options = options
		_resolution.clear()
		for key: String in options:
			_resolution.add_item(options[key])
			_resolution.set_item_metadata(_resolution.item_count - 1, key)
	for i in _resolution.item_count:
		if _resolution.get_item_metadata(i) == window.selected:
			_resolution.select(i)
			break
	_resolution.disabled = not window.available
	var extent: Vector2i = window.extent
	_resolution_note.text = ("当前窗口 %d × %d · 仅显示能放入当前桌面工作区的档位。" % [extent.x, extent.y]
		if window.available else "全屏跟随所在屏幕；回到窗口模式后可选择窗口大小。")
	_vsync.disabled = not output.vsync_available
	checked(_vsync, output.vsync_mode == DisplayServer.VSYNC_ENABLED)
	_hdr.disabled = not output.hdr_available and not prefs.hdr_output
	checked(_hdr, prefs.hdr_output)
	var hdr_text := "HDR 已启用"
	if not output.hdr_enabled:
		if not output.hdr_available:
			hdr_text = "HDR 不可用 · SDR：需要 Windows 独立窗口及 Direct3D 12"
		elif not output.hdr_screen_supported:
			hdr_text = "已请求 HDR，仍为 SDR" if output.hdr_requested else "显示器未提供 HDR · SDR，请检查 Windows 的使用 HDR"
		elif prefs.hdr_output:
			hdr_text = "已请求 HDR，仍为 SDR"
		else:
			hdr_text = "关闭 HDR · SDR"
	_hdr.tooltip_text = hdr_text
	var refresh_hz: float = output.refresh_hz
	var sync_text := "屏幕 %.0f Hz" % refresh_hz if refresh_hz > 0.0 else "未取得屏幕刷新率"
	if output.vsync_available and prefs.vsync != (output.vsync_mode == DisplayServer.VSYNC_ENABLED):
		sync_text = "当前后端未采用所选垂直同步方式"
	_status.text = "%s · %s" % [sync_text, hdr_text]


func _art(key: String, folder := ART) -> Texture2D:
	var path := folder + key + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
