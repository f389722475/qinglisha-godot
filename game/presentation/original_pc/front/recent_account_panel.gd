extends Control
## LoginSelectAccountListView + BaseDlg2, using only local account names.

const STAGE := Vector2(1334, 750)
const LIST_SIZE := Vector2(500, 300)
const ROW_HEIGHT := 100
const ART := "recent_account/"
const TEXTURES := "res://assets/local/original_pc/front/" + ART
const FRAME_ART := "res://assets/local/original_pc/front_system_settings/public-dialog-bg.png"

var _frame := NinePatchRect.new()
var _list := ScrollContainer.new()
var _slider := VSlider.new()
var _first: Button
var _row_count := 0


func build(front: Control, names: Array[String], current: String, picked: Callable) -> void:
	name = "NativeRecentAccounts"
	mouse_filter = MOUSE_FILTER_STOP
	# BaseDlg2 uses default thirds of the 300×300 original frame.
	_frame.name = "RecentFrame"
	_frame.texture = load(FRAME_ART) if ResourceLoader.exists(FRAME_ART) else null
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_frame.patch_margin_left = 100
	_frame.patch_margin_top = 100
	_frame.patch_margin_right = 100
	_frame.patch_margin_bottom = 100
	add_child(_frame)

	_list.name = "RecentList"
	_list.size = LIST_SIZE
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_list.follow_focus = true
	_list.scroll_deadzone = 12
	add_child(_list)
	var rows := VBoxContainer.new()
	rows.name = "Rows"
	rows.add_theme_constant_override("separation", 0)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(rows)
	var ordered := names.duplicate()
	if ordered.has(current):
		ordered.erase(current)
		ordered.push_front(current)
	_row_count = ordered.size()
	for i in _row_count:
		var account: String = ordered[i]
		var row := Control.new()
		row.custom_minimum_size = Vector2(LIST_SIZE.x, ROW_HEIGHT)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		rows.add_child(row)
		var b := front._hit(row, "Recent" if i == 0 else "Recent%d" % i,
			"选择本地账号 " + account, row.custom_minimum_size / 2.0, row.custom_minimum_size, picked.bind(account)) as Button
		var marker := front._tex(b, ART + "list_item_selected.png", Vector2(182, 50), Vector2(364, 49)) as TextureRect
		marker.name = "CurrentAccount"
		marker.visible = account == current
		b.mouse_entered.connect(func() -> void: marker.visible = true)
		b.mouse_exited.connect(func() -> void: marker.visible = account == current)
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.border_color = Color("#957539")
		style.set_border_width_all(1)
		b.add_theme_stylebox_override("focus", style)
		var label := front._label(b, account, 24, Vector2(226, 50), Vector2(424, 48)) as Label
		label.name = "AccountName"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.add_theme_color_override("font_color", Color8(112,96,23))
		label.add_theme_constant_override("outline_size", 0)
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if i == 0:
			_first = b

	_slider.name = "RecentScrollbar"
	_slider.size = Vector2(18, LIST_SIZE.y - 60)
	_slider.step = 1
	_slider.focus_mode = Control.FOCUS_NONE
	var trough := StyleBoxTexture.new()
	var rail := TEXTURES + "pubui_slider_bar.png"
	if ResourceLoader.exists(rail):trough.texture = load(rail)
	trough.texture_margin_top = 8
	trough.texture_margin_bottom = 8
	_slider.add_theme_stylebox_override("slider", trough)
	_slider.add_theme_stylebox_override("grabber_area", StyleBoxEmpty.new())
	_slider.add_theme_stylebox_override("grabber_area_highlight", StyleBoxEmpty.new())
	var grip := TEXTURES + "pubui_slider_tick.png"
	if ResourceLoader.exists(grip):
		var native_grip := load(grip) as Texture2D
		_slider.add_theme_icon_override("grabber", native_grip)
		_slider.add_theme_icon_override("grabber_highlight", native_grip)
	add_child(_slider)
	_slider.visible = _row_count * ROW_HEIGHT > LIST_SIZE.y
	_slider.value_changed.connect(func(value: float) -> void: _list.scroll_vertical = roundi(_slider.max_value - value))
	var native_bar := _list.get_v_scroll_bar()
	native_bar.value_changed.connect(_sync_slider)
	native_bar.changed.connect(_refresh_slider_range)
	_refresh_slider_range.call_deferred()
	relayout(Rect2(Vector2.ZERO, STAGE))


func relayout(area: Rect2) -> void:
	# LoginSelectAccountListView:312–338 fixed 500×300 scroll/click window;
	# BaseDlg2:18–20,77–80 raw width 540 and default 40% visible height plus padding.
	var frame_size := Vector2(604, area.size.y * 0.4 + 72.0)
	size = Vector2(maxf(frame_size.x, 600), maxf(frame_size.y, 400))
	position = area.get_center() - size * 0.5
	_frame.size = frame_size
	_frame.position = (size - frame_size) * 0.5
	_list.position = (size - LIST_SIZE) * 0.5
	_slider.position = Vector2(_frame.position.x + frame_size.x - 70 - 9, (size.y - _slider.size.y) * 0.5)


func focus_first() -> void:
	if is_instance_valid(_first):
		_first.grab_focus()


func _refresh_slider_range() -> void:
	var native_bar := _list.get_v_scroll_bar()
	_slider.set_block_signals(true)
	_slider.max_value = maxf(0.0, native_bar.max_value - native_bar.page)
	_sync_slider(native_bar.value)
	_slider.set_block_signals(false)


func _sync_slider(offset: float) -> void:
	_slider.set_value_no_signal(_slider.max_value - offset)
