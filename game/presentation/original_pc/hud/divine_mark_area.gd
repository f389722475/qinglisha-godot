extends NinePatchRect
## Ordinary PlayerView.newBuffArea, UIBuffArea.onLayout and UIBuffItem.
## Use the public totals, not the last animation or a private player object.

signal library_requested(pointer: Vector2)
const CardLibrary := preload("res://presentation/original_pc/hud/card_library.gd")
const Cards := preload("res://content/identity_catalog.gd")
const BACK := preload("res://assets/local/original_pc/hud/game_buff_bg9.png")
const WENQ := preload("res://assets/local/original_pc/player/wenq.ttf")
const FIELDS := ["rage_marks", "endurance_marks", "stratagem_marks"]
const FORMATS := ["暴怒%d", "忍 %d", "军略%d"]
const SUIT_FLAGS := ["heart", "diamond", "spade", "club"] # cflag0–3.
const DAO_NAMES := {"sha": "杀", "shan": "闪", "tao": "桃", "jiu": "酒"}
# Cocos anchors at the bottom of the area; the ordinary 175 × 233 faction
# frame is centered on offX/offY. Godot's frame-local Y points downwards.
const BOTTOM := Vector2(26.0, 233.0 / 2.0 + 40.0)
const WIDTH := 148.0
const ITEM := Vector2(65, 30)
var _font := FontVariation.new()
var _labels: Array[Label] = []
var _values := PackedStringArray()
var _suit_rows: Dictionary = {}
var _suit_icons: Dictionary = {}
var _library_enabled := false
var _library_pressed := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	texture = BACK
	patch_margin_left = 48
	patch_margin_right = 48
	patch_margin_top = 15
	patch_margin_bottom = 15
	_font.base_font = WENQ
	_font.spacing_glyph = -5
	hide()


func present(player: Dictionary, local := false, targetable := false) -> void:
	var values := PackedStringArray()
	var suits: Dictionary = {}
	var charge_rows := 0
	var sifeng := 0
	var yuji_items := false
	var dingyi := false
	var faen := false
	var jianyu := false
	var xunchen_status := false
	if player.get("alive", false) and not player.has("gz_revealed"):
		for i in FIELDS.size():
			var n := int(player.get(FIELDS[i], 0))
			if n > 0:
				values.append(FORMATS[i] % n)
		# The owner has SelfPlayView's charge plate instead. Other seats
		# get two SpellData items, not another battery or a skill button.
		var charge: Dictionary = player.get("zhanlie", {})
		if not local and not charge.is_empty():
			var held := int(charge.get("marks", 0))
			if held > 0:
				values.append("烈 %d   " % held)
			values.append("战烈 可获得%d" % int(charge.get("remaining_this_turn", 0)))
			charge_rows = 2 if held > 0 else 1
		var fanjian: Array = player.get("mou_fanjian_spent", []).filter(func(s: String) -> bool: return s in SUIT_FLAGS)
		if not fanjian.is_empty():
			suits[values.size()] = {"name": "FanjianSuit", "flags": fanjian}
			values.append("反间 ")
		# These are portrait buffs, never physical hand tags or a card library.
		var moushi := String(player.get("pc_moushi_suit", ""))
		if moushi in SUIT_FLAGS:
			suits[values.size()] = {"name": "MoushiSuit", "flags": [moushi]}
			values.append("谋识 ")
			xunchen_status = true
		for mark: Dictionary in player.get("pc_weipo_badges", []):
			var card := String(mark.get("card", ""))
			var known: bool = not card.is_empty() and Cards.definition(card).get("kind", "") == "trick"
			values.append("危迫 " + Cards.card_name(card) if known else "危迫")
			xunchen_status = true
		sifeng = int(player.get("pc_sifeng_count", 0))
		if sifeng > 0: values.append("伺锋 %d" % sifeng)
		dingyi = not player.get("dingyi_sources", []).is_empty()
		if dingyi:
			values.append("定仪")
			if player.get("dingyi_boosted", false): values.append("定仪 翻倍")
		# OnMsgUpdateRoleDataLogic L152–165 applies SpellCArg to both named
		# portraits. JianYu:getCArgInfos returns just the spell's name.
		for _source: int in player.get("pc_jianyu_sources", []):
			values.append("谏喻")
			jianyu = true
		var fa_branch := String(player.get("faen_pending", ""))
		faen = fa_branch in ["draw", "discard"]
		if faen: values.append("法恩 摸牌" if fa_branch == "draw" else "法恩 弃牌")
		var dao := _daozhuan_caption(player.get("pc_dao_status", {}))
		if not dao.is_empty():
			values.append(dao)
			yuji_items = true
		for group: Dictionary in player.get("pc_fuji_counts", []) if local else []:
			var count := int(group.get("count", 0))
			if count > 0:
				values.append("符济 %d" % count)
				yuji_items = true
	var libraries: Array[Dictionary] = []
	if not player.has("gz_revealed"):
		libraries = CardLibrary.rows(player)
	for row: Dictionary in libraries:
		if not row.get("separate_count", false):
			values.append("%s %d" % [row.label, row.faces.size()])
	_library_enabled = (not libraries.is_empty() or dingyi) and not targetable
	if not _library_enabled: _library_pressed = false
	# OtherPlayerView:378–405 tests target selection before ClickCardLibrary.
	# A bare 战烈 data item has no card library or custom click-tip payload.
	var status_only := charge_rows > 0 and charge_rows == values.size() and not targetable
	# Source hit routing consumes the public buff area even when the
	# controller refuses the library. It does not fall through to portraits.
	var accepts_input := status_only or _library_enabled or ((sifeng > 0 or yuji_items or faen or jianyu
		or xunchen_status) and not targetable)
	mouse_filter = MOUSE_FILTER_STOP if accepts_input else MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if accepts_input else MOUSE_BEHAVIOR_DISABLED
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if _library_enabled else CURSOR_ARROW
	accessibility_name = "查看" + "、".join(values) if _library_enabled else ""
	visible = not values.is_empty()
	if values == _values and suits == _suit_rows:
		return
	_values = values
	_suit_rows = suits
	while _labels.size() < values.size():
		var label := Label.new()
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", _font)
		label.add_theme_font_size_override("font_size", 24)
		label.add_theme_color_override("font_color", Color("#fff7ea"))
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 2)
		add_child(label)
		_labels.append(label)
	var row := 0
	var occupied := 0.0
	var slots: Array[Vector2] = []
	for i in _labels.size():
		var label := _labels[i]
		label.visible = i < values.size()
		if label.visible:
			label.text = values[i]
			label.size = Vector2(maxf(ITEM.x, label.get_minimum_size().x), ITEM.y)
			if suits.has(i):
				label.size.x = _caption_width(label) + 23 * suits[i].flags.size()
			if occupied > 0.0 and occupied + 5 + label.size.x > WIDTH:
				row += 1
				occupied = 0.0
			slots.append(Vector2(4 if occupied == 0.0 else WIDTH - 4 - label.size.x, row))
			occupied = label.size.x if occupied == 0.0 else WIDTH
	size = Vector2(WIDTH, (row + 1) * ITEM.y + 10)
	position = BOTTOM - Vector2(0, size.y)
	for i in slots.size():
		_labels[i].position = Vector2(slots[i].x, size.y - 5 - ITEM.y * (1 + slots[i].y))
	_layout_suit_icons()


static func _daozhuan_caption(data: Dictionary) -> String:
	match data.get("mode", ""):
		"invalid": return "道转 技能失效"
		"unavailable": return "道转 无法使用"
		"remaining":
			var names: Array = data.get("names", [])
			var available := ""
			for key: String in DAO_NAMES:
				if key in names: available += DAO_NAMES[key]
			return "道转 " + available
	return ""


func _gui_input(event: InputEvent) -> void:
	if not _library_enabled or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return
	if event.pressed:
		_library_pressed = true
	else:
		if _library_pressed and Rect2(Vector2.ZERO, size).has_point(event.position):
			library_requested.emit(get_global_transform_with_canvas() * event.position)
		_library_pressed = false
	accept_event()


func _caption_width(label: Label) -> float:
	return _font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x


func _layout_suit_icons() -> void:
	for pool: Array in _suit_icons.values():
		for icon: TextureRect in pool:
			icon.hide()
	for row: int in _suit_rows:
		var sign: Dictionary = _suit_rows[row]
		var name_prefix: String = sign.name
		var pool: Array = _suit_icons.get_or_add(name_prefix, [])
		var label := _labels[row]
		var offset := Vector2(_caption_width(label), 3)
		for i in sign.flags.size():
			if i == pool.size():
				var created := TextureRect.new()
				created.name = "%s%d" % [name_prefix, i]
				created.mouse_filter = MOUSE_FILTER_IGNORE
				created.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				created.size = Vector2(23, 24)
				add_child(created)
				pool.append(created)
			var icon: TextureRect = pool[i]
			icon.texture = load("res://assets/local/original_pc/mou_fanjian/cflag%d.png" % SUIT_FLAGS.find(sign.flags[i]))
			icon.position = label.position + offset
			icon.show()
			offset.x += 23
