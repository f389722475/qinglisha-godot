extends Control
## An offline fixed catalog. The only match inputs are two public integers.

signal dismiss_requested(explicit_button: bool)

const Ink := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const C := preload("res://content/identity_catalog.gd")
const Country := preload("res://content/country_catalog.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const SanJun := preload("res://content/pc_event_cards.gd")
const Assets := preload("res://appearance/local_resources.gd")
const EXTRA_LABELS := {"stab": "刺杀", "fire_sha": "火杀", "thunder_sha": "雷杀"}
const TITLES := ["基本牌", "锦囊牌", "装备牌", "花色"]
const SUITS := {"spade": "黑桃", "heart": "红桃", "club": "梅花", "diamond": "方片"}
const OUTER := 22.0 # nine-patch shadow inset, in rendered UI pixels.
const PC_WIDTH := 890.0
const PC_LIST_X := [12.0, 227.0, 439.0, 650.0] # CardRecorderDlg:244,287,325,364
const PC_HEAD_X := [126.0, 333.0, 557.0, 764.0]
const PC_MUTED := Color("#947e68")

var _sheet: Panel
var _title: Label
var _counts: Label
var _note: Label
var _close: Button
var _scroll: ScrollContainer
var _columns: GridContainer
var _catalog_ruleset := ""
var _catalog_mode := ""
var _entries: Dictionary[String, Label] = {}
var _rows: Dictionary[String, HBoxContainer] = {}
var _fixed_amounts: Dictionary[String, int] = {}
var _groups: Array[VBoxContainer] = []
var _heading_rows: Array[PanelContainer] = []
var _wide_head: Panel
var _wide_heads: Array[Label] = []
var _wide_scrolls: Array[ScrollContainer] = []
var _name_plate: StyleBox
var _empty_plate := StyleBoxEmpty.new()
var _native_wide := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	mouse_behavior_recursive = MOUSE_BEHAVIOR_ENABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	var shade := Button.new()
	shade.name = "Dismiss"
	shade.theme_type_variation = &"Flat"
	shade.mouse_behavior_recursive = MOUSE_BEHAVIOR_ENABLED
	shade.focus_mode = FOCUS_NONE
	shade.mouse_force_pass_scroll_events = false
	var dim := U.box(Ink.DIM, Color.TRANSPARENT, 0, 0)
	for state in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		shade.add_theme_stylebox_override(state, dim)
	U.fit(shade, self)
	shade.pressed.connect(func() -> void: dismiss_requested.emit(false))


func _build() -> void:
	_sheet = Panel.new()
	_sheet.name = "Sheet"
	_sheet.add_theme_stylebox_override(&"panel", Ink.style(&"deck_paper", 33))
	add_child(_sheet)
	_title = Ink.overlay_caption("牌堆", 28, Ink.GOLD)
	_title.name = "Title"
	_sheet.add_child(_title)
	_counts = Ink.overlay_caption("", 17)
	_counts.name = "PublicCounts"
	_sheet.add_child(_counts)
	_note = Ink.overlay_caption("固定牌表（不含暗牌）", 14, Ink.GOLD)
	_note.name = "Disclaimer"
	_sheet.add_child(_note)
	_close = Button.new()
	_close.name = "ClosePCDeck"
	_sheet.add_child(_close)
	Ink.style_close(_close)
	_close.pressed.connect(func() -> void: dismiss_requested.emit(true))
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.mouse_force_pass_scroll_events = false
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.focus_mode = FOCUS_ALL
	_scroll.accessibility_name = "本模式固定牌表"
	_scroll.add_theme_stylebox_override(&"focus", Ink.focus_style())
	_sheet.add_child(_scroll)
	_columns = GridContainer.new()
	_columns.name = "Columns"
	_columns.size_flags_horizontal = SIZE_EXPAND_FILL
	_columns.add_theme_constant_override(&"h_separation", 8)
	_columns.add_theme_constant_override(&"v_separation", 14)
	_scroll.add_child(_columns)
	_link_focus([_close, _scroll])
	_wide_head = Panel.new()
	_wide_head.name = "OriginalHeaderStrip"
	_wide_head.mouse_filter = MOUSE_FILTER_IGNORE
	_wide_head.add_theme_stylebox_override(&"panel", Ink.style(&"column_heading", 19))
	_wide_head.hide()
	_sheet.add_child(_wide_head)
	_name_plate = _empty_plate
	var texture := Assets.get_local("original_pc/convert_names/guhuotextbg.png") as Texture2D
	if texture != null:
		var skin := StyleBoxTexture.new()
		skin.texture = texture
		skin.set_texture_margin_all(7)
		skin.set_content_margin_all(0)
		_name_plate = skin

	var groups := [[], [], [], []]
	var keys: Array = C.CARDS.keys() + C.Yongjian.CARDS.keys() + C.Special.CARDS.keys() + [Supreme.FLOOD]
	for id: String in SanJun.CARDS:
		if id.begins_with("ys_"):
			keys.append(id)
	for ruleset in Country.OPTIONS:
		for spec: Array in Country.deck(ruleset):
			if not keys.has(spec[2]):
				keys.append(spec[2])
	for id: String in keys:
		var item: Dictionary = C.definition(id)
		var at := 0 if item.kind == "basic" else (1 if item.kind in ["trick", "delayed"] else 2)
		groups[at].append([id, item.name])
	for face: String in EXTRA_LABELS:
		groups[0].append([face, EXTRA_LABELS[face]])
	for suit: String in SUITS:
		groups[3].append([suit, SUITS[suit]])
	for i in TITLES.size():
		var col := VBoxContainer.new()
		col.name = "Column_%d" % i
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_theme_constant_override(&"separation", 4)
		_columns.add_child(col)
		_groups.append(col)
		var header := PanelContainer.new()
		header.add_theme_stylebox_override(&"panel", Ink.style(&"column_heading", 19))
		header.custom_minimum_size.y = 30
		header.add_child(Ink.overlay_caption(TITLES[i], 18, Ink.GOLD))
		col.add_child(header)
		_heading_rows.append(header)
		var native_head := Ink.overlay_caption(TITLES[i], 30, PC_MUTED)
		_wide_head.add_child(native_head)
		_wide_heads.append(native_head)
		var pool := ScrollContainer.new()
		pool.name = "OriginalPool_%d" % i
		pool.focus_mode = FOCUS_ALL
		pool.accessibility_name = TITLES[i] + "固定牌表"
		pool.mouse_force_pass_scroll_events = false
		pool.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		pool.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER # CardRecorderDlg:245,288,326,365
		pool.add_theme_stylebox_override(&"focus", Ink.focus_style())
		pool.hide()
		_sheet.add_child(pool)
		_wide_scrolls.append(pool)
		for item: Array in groups[i]:
			var row := HBoxContainer.new()
			row.name = "Row_" + item[0]
			row.mouse_filter = MOUSE_FILTER_IGNORE
			row.custom_minimum_size.y = 24
			row.add_theme_constant_override(&"separation", 6)
			col.add_child(row)
			var chip := PanelContainer.new()
			chip.mouse_filter = MOUSE_FILTER_IGNORE
			chip.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(chip)
			var label := Ink.overlay_caption(item[1], 16)
			label.name = "Catalog_" + item[0]
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_entries[item[0]] = label
			chip.add_child(label)
			var count := Ink.overlay_caption("", 30, Ink.GOLD)
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			count.custom_minimum_size.x = 54
			count.hide()
			row.add_child(count)
			_rows[item[0]] = row


func open(deck_count: int, discard_count: int, canvas: Vector2, unit: float, ruleset := C.RULESET, mode := "") -> void:
	if _sheet == null:
		_build()
	if ruleset != _catalog_ruleset or mode != _catalog_mode:
		_set_catalog(ruleset, mode)
	update_counts(deck_count, discard_count)
	show()
	arrange(canvas, unit)
	_scroll.scroll_vertical = 0
	for pool in _wide_scrolls:
		pool.scroll_vertical = 0
	_close.grab_focus()


func _set_catalog(ruleset: String, mode: String) -> void:
	_catalog_ruleset = ruleset
	_catalog_mode = mode
	_fixed_amounts.clear()
	# Production Army uses a revision-specific hero ruleset ID. Room mode
	# still fixes the source print catalog; never fall back to classic here.
	var military := Army.MODES.has(mode) or Army.MODES.values().any(func(room: Dictionary) -> bool: return room.ruleset == ruleset)
	var recipe: Array
	if mode == Supreme.ID:
		recipe = Supreme.PRINTS.keys().map(Supreme.face)
	elif mode == SanJun.YUANSHOU_MODE and ruleset == SanJun.YUANSHOU:
		recipe = SanJun.YUANSHOU_DECK
	elif military:
		recipe = Army.Prints.ROWS
	else:
		recipe = Country.deck(ruleset) if Country.OPTIONS.has(ruleset) else C.identity_deck(ruleset)
	for spec: Array in recipe:
		var face: String = "stab" if spec.size() > 3 and spec[3] == "stab" else spec[2]
		if (military or mode in [Supreme.ID, SanJun.YUANSHOU_MODE]) and face == "sha" and spec.size() == 4:
			face = String(spec[3]) + "_sha"
		for key: String in [spec[0], face]:
			_fixed_amounts[key] = _fixed_amounts.get(key, 0) + 1
	_style_catalog()


func _style_catalog() -> void:
	for id: String in _entries:
		var amount: int = _fixed_amounts.get(id, 0)
		var title: String = SUITS.get(id, EXTRA_LABELS.get(id, C.card_name(id)))
		var label := _entries[id]
		var row := _rows[id]
		var chip := row.get_child(0) as PanelContainer
		var count := row.get_child(1) as Label
		label.visible = amount > 0
		row.visible = label.visible
		row.custom_minimum_size.y = 46 if _native_wide else 24
		chip.size_flags_horizontal = SIZE_FILL if _native_wide else SIZE_EXPAND_FILL
		chip.custom_minimum_size = Vector2(131, 37) if _native_wide else Vector2.ZERO
		chip.add_theme_stylebox_override(&"panel", _name_plate if _native_wide else _empty_plate)
		chip.size_flags_vertical = SIZE_SHRINK_CENTER if _native_wide else SIZE_FILL
		label.add_theme_font_size_override(&"font_size", 24 if _native_wide else 16)
		label.add_theme_color_override(&"font_color", Color.BLACK if _native_wide else Ink.INK)
		label.text = title if _native_wide else "%s  ×%d" % [title, amount]
		count.text = "x%d" % amount
		count.visible = _native_wide and amount > 0


func update_counts(deck_count: int, discard_count: int) -> void:
	if _counts != null:
		_counts.text = "牌堆 %d  ·  弃牌 %d" % [deck_count, discard_count]


func arrange(canvas: Vector2, unit: float) -> void:
	if _sheet == null or canvas.x < 1 or canvas.y < 1:
		return
	var px := canvas * unit
	var native_wide := ((_catalog_mode == Army.EIGHT or _catalog_ruleset == Army.MODES[Army.EIGHT].ruleset)
		and px.x >= PC_WIDTH + 28 and px.y >= 500)
	_use_native_columns(native_wide)
	if native_wide:
		_arrange_native(px, unit)
		return
	var compact := px.x < 430
	var outer := 4.0 if compact else OUTER
	var width := minf(842, px.x - (2.0 if compact else 28.0))
	var height := minf(408 if compact else 314, px.y - (12.0 if compact else 40.0))
	_sheet.scale = Vector2.ONE / unit
	_sheet.position = (px - Vector2(width, height)) * 0.5 / unit
	_sheet.size = Vector2(width, height)
	_place(_title, Rect2(outer + 47, 14, width - 2 * outer - 94, 33))
	_place(_close, Rect2(width - outer - 45, 10, 44, 44))
	_place(_counts, Rect2(outer + 6, 54, width - 2 * outer - 12, 24))
	_place(_note, Rect2(outer + 4, 78, width - 2 * outer - 8, 20))
	_title.add_theme_font_size_override(&"font_size", 28)
	_counts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_color_override(&"font_color", Ink.GOLD)
	_counts.add_theme_font_size_override(&"font_size", 15 if px.x < 220.0 else 17)
	_note.add_theme_font_size_override(&"font_size", 12 if px.x < 220.0 else 13)
	var inset := 21.0 if compact else 40.0
	var body := Rect2(inset, 107, width - 2 * inset, maxf(1, height - 131))
	_columns.columns = 4 if body.size.x >= 442 else (2 if body.size.x >= 226 else 1)
	_place(_scroll, body)
	# 4.8 beta3 measures its scroll extent from the wrapped grid minimum.
	_scroll.get_minimum_size()
	_scroll.queue_sort()


func _use_native_columns(value: bool) -> void:
	if _native_wide == value:
		return
	_native_wide = value
	_wide_head.visible = value
	var focus: Array[Control] = [_close]
	for i in _groups.size():
		var col := _groups[i]
		col.reparent(_wide_scrolls[i] if value else _columns, false)
		col.add_theme_constant_override(&"separation", 0 if value else 4)
		_heading_rows[i].visible = not value
		_wide_scrolls[i].visible = value
		if value:
			focus.append(_wide_scrolls[i])
	_scroll.visible = not value
	if not value:
		focus.append(_scroll)
	_link_focus(focus)
	if is_visible_in_tree():
		_close.grab_focus()
	_style_catalog()


func _link_focus(items: Array[Control]) -> void:
	for i in items.size():
		var current := items[i]
		current.focus_next = current.get_path_to(items[posmod(i + 1, items.size())])
		current.focus_previous = current.get_path_to(items[posmod(i - 1, items.size())])


func _arrange_native(px: Vector2, unit: float) -> void:
	# CardRecorderDlg:18–21,81–83: full-height nine patch overflows below
	# the viewport, but the four lists, footer and local Close are all inside it.
	var height := px.y + 10.0
	_sheet.scale = Vector2.ONE / unit
	_sheet.position = Vector2((px.x - PC_WIDTH) * 0.5, 5.0) / unit
	_sheet.size = Vector2(PC_WIDTH, height)
	_title.add_theme_font_size_override(&"font_size", 40)
	_counts.add_theme_font_size_override(&"font_size", 24)
	_counts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.add_theme_font_size_override(&"font_size", 20)
	_note.add_theme_color_override(&"font_color", PC_MUTED)
	_place(_title, Rect2(280, 26, 330, 48))
	_place(_counts, Rect2(523, 14, 300, 32))
	_place(_close, Rect2(PC_WIDTH - 59.0, 9, 44, 44))
	_place(_note, Rect2(82, height - 59.0, PC_WIDTH - 164, 26))
	_place(_wide_head, Rect2(28, 73.5, 834, 45))
	for i in _wide_scrolls.size():
		_place(_wide_heads[i], Rect2(PC_HEAD_X[i] - 28.0 - 80.0, 0, 160, 45))
		_place(_wide_scrolls[i], Rect2(PC_LIST_X[i], 124, 210, height - 188.0))


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
