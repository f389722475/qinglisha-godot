extends Panel
## Source portrait tabs and right-hand log. Contents come only from the board's
## public projection; no translated markup or online report/replay commands.

signal filter_changed

const Ink := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const SEAT_NUMERALS := "一二三四五六七八九十"
const GAP := 5.0
const DESIGN := Vector2(1334, 750)
const SOURCE_PAPER := Vector2(675, 747)
const SOURCE_PAPER_OFFSET := Vector2(88, 6) # UIGameHist:173–176, Y down.
const SOURCE_LIST := Vector2(597, 667)
const SOURCE_RAIL := Vector2(92, 718)
const SOURCE_RAIL_GAP := 86.0 # L164–165, standard non-reporter rail vs. paper.
const SOURCE_TAB := 88.0
const MIN_NATIVE_SCALE := 0.65

var history: RichTextLabel
var seat := -1
var retail_army := false
var native_layout := false
var _paper: Panel
var _rail_hit: Control
var _paper_style: StyleBoxTexture
var _title: Label
var _close: Button
var _tabs: GridContainer
var _buttons: Array[Button] = []
var _group := ButtonGroup.new()
var _shown: Array[Dictionary] = []


func _ready() -> void:
	_paper_style = Ink.style(&"record_paper", 33.0)
	add_theme_stylebox_override(&"panel", _paper_style)
	_paper = Panel.new()
	_paper.name = "RecordPaper"
	_paper.add_theme_stylebox_override(&"panel", _paper_style)
	_paper.hide()
	add_child(_paper)
	_rail_hit = Control.new()
	_rail_hit.mouse_filter = MOUSE_FILTER_STOP
	_rail_hit.hide()
	add_child(_rail_hit)
	_title = Ink.overlay_caption("对局记录", 25, Ink.GOLD)
	_title.name = "Title"
	add_child(_title)
	history = RichTextLabel.new()
	history.name = "History"
	history.add_theme_font_override(&"normal_font", Ink.overlay_font())
	history.add_theme_font_size_override(&"normal_font_size", 17)
	history.add_theme_constant_override(&"line_separation", 5)
	history.add_theme_stylebox_override(&"focus", Ink.focus_style())
	history.add_theme_color_override(&"default_color", Ink.INK)
	history.mouse_filter = MOUSE_FILTER_STOP
	history.mouse_force_pass_scroll_events = false
	history.focus_mode = FOCUS_ALL
	history.accessibility_name = "公开对局记录"
	add_child(history)
	_tabs = GridContainer.new()
	_tabs.name = "RecordSeatTabs"
	_tabs.mouse_filter = MOUSE_FILTER_IGNORE
	_tabs.add_theme_constant_override(&"h_separation", int(GAP))
	_tabs.add_theme_constant_override(&"v_separation", int(GAP))
	add_child(_tabs)


func install_close() -> void:
	_close = $ClosePCRecord
	Ink.style_close(_close)
	_close.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)


func select_roster(entries: Array[Dictionary]) -> void:
	# Names, still portraits and seats are already visible on the board.
	# Only rebuild if the roster or chosen static portrait changes.
	if _shown != entries:
		_shown = entries
		if not _buttons.is_empty() and _buttons[0].get_parent() != _tabs:
			remove_child(_buttons[0])
			_buttons[0].queue_free()
		U.clear(_tabs)
		_buttons.clear()
		_add_tab(-1, "全部", "全部", null)
		for i in entries.size():
			var entry := entries[i]
			var head := Ink.seat_portrait(entry.hero, entry.art, entry.stock)
			var number:=SEAT_NUMERALS.substr(i,1) if i<SEAT_NUMERALS.length() else str(i+1)
			_add_tab(i, entry.name, "%s号位 · %s" % [number, entry.name], head)
	seat = -1
	_buttons[0].button_pressed = true
	_sync_focus_order()


func _sync_focus_order() -> void:
	var order: Array[Control] = [_close]
	for b in _buttons:
		order.append(b)
	order.append(history)
	for i in order.size():
		var src := order[i]
		src.focus_next = src.get_path_to(order[(i + 1) % order.size()])
		src.focus_previous = src.get_path_to(order[posmod(i - 1, order.size())])


func _add_tab(index: int, text: String, hint: String, portrait: Texture2D) -> void:
	var button := Button.new()
	button.name = "RecordAll" if index < 0 else "RecordSeat_%d" % index
	button.tooltip_text = hint
	button.accessibility_name = hint
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.toggle_mode = true
	button.button_group = _group
	var selected := Ink.style(&"seat_tab", 5.0, Color("#f3d282"))
	button.add_theme_stylebox_override(&"normal", Ink.style(&"seat_tab", 5.0))
	button.add_theme_stylebox_override(&"hover", Ink.style(&"seat_tab", 5.0, Color("#fff3d5")))
	button.add_theme_stylebox_override(&"pressed", selected)
	button.add_theme_stylebox_override(&"hover_pressed", selected)
	button.add_theme_stylebox_override(&"focus", Ink.focus_style())
	button.pressed.connect(_select.bind(index))
	_tabs.add_child(button)
	_buttons.append(button)
	if portrait != null:
		var face := TextureRect.new()
		face.name = "VisibleHero"
		face.texture = portrait
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.mouse_filter = MOUSE_FILTER_IGNORE
		U.fit(face, button)
		face.offset_left = 4
		face.offset_right = -4
		face.offset_top = 4
		face.offset_bottom = -18
	var label := Ink.overlay_caption(text, 14)
	label.name = "Name"
	U.fit(label, button)
	if portrait != null:
		label.anchor_top = 1.0
		label.offset_top = -19
		label.offset_bottom = -2
	var rim := Ink.icon(&"seat_tab_selected")
	rim.stretch_mode = TextureRect.STRETCH_SCALE
	rim.modulate = Color("#e5be7dc6")
	U.fit(rim, button)
	rim.visible = false
	button.toggled.connect(func(active: bool) -> void: rim.visible = active)


func _select(index: int) -> void:
	if seat == index:
		if not retail_army:
			return
		if index < 0:
			_buttons[0].button_pressed = true # The local explicit "全部" is not a second filter.
			return
		# UIGameHist:1405–1418: clicking the selected seat returns to all.
		index = -1
		_buttons[0].button_pressed = true
	seat = index
	filter_changed.emit()


func arrange(canvas: Vector2, unit: float) -> void:
	if canvas.x < 1 or canvas.y < 1:
		return
	var px := canvas * unit
	var native_scale := minf(px.x / DESIGN.x, px.y / DESIGN.y)
	_group.allow_unpress = retail_army
	native_layout = retail_army and native_scale >= MIN_NATIVE_SCALE and _buttons.size() == 9
	_layout_layers(native_layout)
	if native_layout:
		_arrange_native(px / native_scale, native_scale / unit)
	else:
		_arrange_compact(px, unit)


func _layout_layers(native: bool) -> void:
	_paper.visible = native
	_rail_hit.visible = native
	mouse_filter = MOUSE_FILTER_IGNORE if native else MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new() if native else _paper_style)
	if not _buttons.is_empty():
		var all := _buttons[0]
		var host: Control = self if native else _tabs
		if all.get_parent() != host:
			all.reparent(host, false)
			host.move_child(all, -1 if native else 0)
			_sync_focus_order()
	var inset := StyleBoxEmpty.new()
	# CtListView:597 design width, with the original RichLabel capped at 540.
	inset.content_margin_right = 48.0 if native else 0.0
	history.add_theme_stylebox_override(&"normal", inset)
	history.add_theme_constant_override(&"line_separation", 2 if native else 5)
	history.add_theme_font_size_override(&"normal_font_size", 24 if native else 18)


func _arrange_native(design_canvas: Vector2, unit: float) -> void:
	var paper := Rect2((design_canvas - SOURCE_PAPER) * 0.5 + SOURCE_PAPER_OFFSET, SOURCE_PAPER)
	var rail := Rect2(paper.position.x - SOURCE_RAIL_GAP - SOURCE_RAIL.x,
		(design_canvas.y - SOURCE_RAIL.y) * 0.5, SOURCE_RAIL.x, SOURCE_RAIL.y)
	var extent := paper.merge(rail)
	position = extent.position * unit
	size = extent.size
	scale = Vector2.ONE * unit
	paper.position -= extent.position
	rail.position -= extent.position
	_place(_paper, paper)
	_place(_rail_hit, rail)
	# The explicit close, title and all switch are local affordances and
	# fit above the source scroll body without adding a ninth portrait row.
	_place(_title, Rect2(paper.position + Vector2(140, 4), Vector2(paper.size.x - 280, 24)))
	_place(_close, Rect2(paper.position + Vector2(paper.size.x - 49, 1), Vector2(44, 44)))
	var all := _buttons[0]
	all.custom_minimum_size = Vector2.ZERO
	_place(all, Rect2(paper.position + Vector2(41, 1), Vector2(60, 28)))
	_tabs.columns = 1
	_tabs.add_theme_constant_override(&"v_separation", roundi(SOURCE_RAIL.y / 8.0 - SOURCE_TAB))
	for i in range(1, _buttons.size()):
		_buttons[i].custom_minimum_size = Vector2.ONE * SOURCE_TAB
	_place(_tabs, Rect2(rail.position + Vector2(2, 1), Vector2(SOURCE_TAB, SOURCE_RAIL.y - 2)))
	var list_pos := (paper.size - SOURCE_LIST) * 0.5 + Vector2(0, -10)
	_place(history, Rect2(paper.position + list_pos, SOURCE_LIST))


func _arrange_compact(px: Vector2, unit: float) -> void:
	_tabs.add_theme_constant_override(&"v_separation", int(GAP))
	var narrow := px.x < 520.0
	var width := minf(640, px.x - (4.0 if narrow else 34.0))
	var height := minf(494, px.y - (14.0 if narrow else 40.0))
	var body_left := 21.0 if narrow else 33.0
	var room := width - body_left * 2.0
	# Source has a left tab rail and list to its right. Reflow the same
	# entries above the list when the canvas can't host both columns.
	var count := maxi(1, _buttons.size())
	var rail_rows := maxi(1, floori((height - 82.0 + GAP) / (44.0 + GAP)))
	var across := clampi(floori((room + GAP) / (44.0 + GAP)), 1, count) if narrow else ceili(float(count) / rail_rows)
	var tab_w := minf(68.0, floorf((room - GAP * (across - 1)) / across)) if narrow else 68.0
	var rows := ceili(float(count) / across)
	var tab_h := 44.0 if narrow else clampf(floorf((height - 82.0 - GAP * (rows - 1)) / rows), 44.0, 62.0)
	var tab_body := Vector2(across * tab_w + (across - 1) * GAP, 0)
	tab_body.y = rows * tab_h + (rows - 1) * GAP
	scale = Vector2.ONE / unit
	position = (px - Vector2(width, height)) * 0.5 / unit
	size = Vector2(width, height)
	var title_left := body_left if narrow else body_left + 44.0
	_place(_title, Rect2(title_left, 17, width - title_left * 2.0, 29))
	_place(_close, Rect2(width - body_left - 38, 10, 44, 44))
	_tabs.columns = across
	for b in _buttons:
		b.custom_minimum_size = Vector2(tab_w, tab_h)
	_place(_tabs, Rect2(Vector2((width - tab_body.x) * 0.5 if narrow else body_left, 57), tab_body))
	var inset := Vector2(body_left, 57)
	if narrow:
		inset.y += tab_body.y + 9.0
	else:
		inset.x += tab_body.x + 12.0
	_place(history, Rect2(inset, Vector2(width - inset.x - body_left, maxf(1, height - inset.y - 22.0))))
	history.add_theme_font_size_override(&"normal_font_size", 14 if narrow else 18)


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size


func begin_update(to_tail: bool) -> float:
	var bar := history.get_v_scroll_bar()
	var offset := -1.0 if to_tail or bar.value + bar.page >= bar.max_value - 2.0 else bar.value
	history.clear()
	return offset


func finish_update(offset: float) -> void:
	if history.get_parsed_text().is_empty():
		history.add_text("暂无相关公开记录。")
	history.scroll_to_line(maxi(0, history.get_line_count() - 1))
	if offset >= 0.0:
		history.get_v_scroll_bar().value = offset
