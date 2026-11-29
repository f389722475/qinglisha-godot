extends Control
## Public slots are immutable in order. Only the current seat's offered cards
## receive input; the same face stays in its slot after somebody takes it.

signal card_chosen(option: String, request: int, revision: int)

const C := preload("res://content/identity_catalog.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const FaceArt := preload("res://presentation/original_pc/hand/hand_art.gd")
const Ink := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Atlas := preload("res://assets/local/original_pc/harvest/harvest_atlas.gd")
const PLATE := preload("res://assets/local/original_pc/harvest/wugu_background.png")
const TITLE := preload("res://assets/local/original_pc/harvest/game_skill_tittle_6.png")
const TAKEN_SCALE := 0.8
const PC_CANVAS := Vector2(1334.0, 750.0)
const PC_PROMPT_SIZE := 24.0
const PC_COUNTER_SIZE := 28.0

var _back := NinePatchRect.new()
var _title: TextureRect
var _caption: Label
var _blocked_label: Label
var _notice_head: TextureRect
var _blocked_heads: Array[TextureRect] = []
var _slots: Array[Dictionary] = []
var _picks: Dictionary[int, String] = {}
var _request := -1
var _revision := -1
var _use_id := -1
var _blocked_count := 0
var _caption_text := ""
var _compact_caption := ""
var _tiny: SystemFont
var _entry: Tween


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_back.name = "SourceDialogPlate"
	_back.mouse_filter = MOUSE_FILTER_IGNORE
	_back.texture = PLATE
	# UIGameBaseDlg.lua:175 cap inset (659,72,1,1).
	_back.patch_margin_left = 659
	_back.patch_margin_right = 674
	_back.patch_margin_top = 72
	_back.patch_margin_bottom = 52
	add_child(_back)
	_title = _image(self, TITLE, "Title")
	_title.accessibility_name = "五谷丰登"
	_caption = _caption_node(self, "Picker")
	_caption.add_theme_color_override(&"font_color", Color8(221, 187, 78))
	_notice_head = _head(self, &"game_skill_normal_bg", "CurrentSeat")
	_blocked_label = _caption_node(self, "Blocked")
	_blocked_label.add_theme_color_override(&"font_color", Color.WHITE)
	_blocked_label.text = "被无懈："
	_tiny = SystemFont.new()
	_tiny.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC"])
	_tiny.font_weight = 600


func present(state: Dictionary, decision: Dictionary, portraits: Dictionary,
		roster: Array, viewer: int, suppressed: bool, allow_motion: bool, auto_skip: bool) -> void:
	if state.is_empty():
		clear()
		return
	var next := int(state.card_use)
	var opening := next != _use_id
	if opening:
		clear()
		_use_id = next
		for entry: Dictionary in state.slots:
			_make_slot(entry.card)
		# The numbered slots always keep their public reveal ordering.
	_picks.clear()
	_request = -1
	_revision = -1
	if not suppressed and decision.get("kind") == "harvest_pick" and int(decision.card_use) == _use_id:
		_request = int(decision.request_id)
		_revision = int(decision.revision)
		for offered: Dictionary in decision.options:
			_picks[int(offered.card)] = String(offered.id)
	for i in _slots.size():
		var slot := _slots[i]
		var material: int = state.slots[i].card.id
		var seat: int = state.slots[i].taken_by
		var tile: Tile = slot.tile
		var selectable := _picks.has(material)
		tile.set_interaction(selectable, false, false, seat < 0)
		tile.mouse_filter = MOUSE_FILTER_STOP if selectable else MOUSE_FILTER_IGNORE
		slot.taken = seat >= 0
		slot.tag.visible = seat >= 0
		slot.head.visible = seat >= 0
		if seat >= 0:
			_head_portrait(slot.head, portraits.get(seat))
			var label := C.player_name(roster[seat])
			slot.label.text = label
			tile.accessibility_name += " · " + label + "已获得"
	var target := int(state.target)
	var in_pick: bool = state.stage == "harvest_pick"
	var recipient := C.player_name(roster[target]) if target >= 0 else ""
	_caption_text = ("你正在选牌" if target == viewer else "%s正在选牌" % recipient) if in_pick else (
		"%s的五谷丰登正在等待无懈" % C.player_name(roster[state.source]))
	_compact_caption = _caption_text
	if not in_pick:
		if auto_skip:
			_compact_caption = "本轮忽略"
		elif decision.get("kind") == "counter":
			_compact_caption = "将%s · 出无懈？" % ("失效" if decision.negated else "生效")
		else:
			_compact_caption = "正在等待无懈"
	# Retail presents just text for oneself, with an avatar for another picker.
	var current_head: Texture2D = portraits.get(target) if in_pick and target >= 0 and target != viewer else null
	_head_portrait(_notice_head, current_head)
	_blocked_count = state.blocked.size()
	_blocked_label.visible = _blocked_count > 0
	while _blocked_heads.size() < _blocked_count:
		_blocked_heads.append(_head(self, &"game_skill_cha_bg", "Nullified_%d" % _blocked_heads.size(), true))
	for i in _blocked_heads.size():
		var head := _blocked_heads[i]
		head.visible = i < _blocked_count
		if head.visible:
			var seat: int = state.blocked[i]
			_head_portrait(head, portraits.get(seat))
			head.accessibility_name = C.player_name(roster[seat]) + "被无懈"
	visible = not suppressed
	if opening and visible and allow_motion:
		# Original layout remains fixed; reveal only animates the face opacity.
		modulate.a = 0.58
		_entry = create_tween()
		_entry.tween_property(self, "modulate:a", 1.0, 0.14)
	elif not allow_motion or suppressed:
		_stop_reveal()


func arrange(board: Vector2, usable: Rect2, pixels: float) -> void:
	if not visible or _slots.is_empty():
		return
	var count := _slots.size()
	var width_px := usable.size.x * pixels
	var compact := width_px < 420.0
	# UIWuGuDlg L45–55 uses the board's authored card size, and
	# UIGameBaseDlg L817–830 uses a 40-high lane with a 24pt prompt.
	# The old physical-pixel cap shrank the entire tray relative to a 4K table.
	var zoom := maxf(1.0, minf(board.x / PC_CANVAS.x, board.y / PC_CANVAS.y) * pixels) if not compact else 1.0
	var metric := pixels / zoom
	var gap := (3.0 if compact else 6.0) / metric
	var single_head := usable.size.y * metric < 158.0 or usable.size.x * metric < 290.0
	var title_height := 18.0 if single_head else float(TITLE.get_height())
	var header := (20.0 if single_head else title_height + 40.0) / metric
	var footer := 36.0 / metric if _blocked_count > 0 and not single_head else 0.0
	var pad := (3.0 if single_head else 6.0) / metric
	var available := maxf(1.0, usable.size.y - header - footer - pad * 2.0)
	var cols := count
	if compact and count > 2 and available * pixels >= 126.0:
		# Compare capacity instead of forcing a breakpoint. This fits full
		# faces in two rows when noticeably larger than the single row.
		var single := minf((usable.size.x - gap * (count - 1)) / count, available * Tile.FACE.x / Tile.FACE.y)
		var pair := minf((usable.size.x - gap) * 0.5, (available - gap) * 0.5 * Tile.FACE.x / Tile.FACE.y)
		if pair > single * 1.1:
			cols = 2
	var rows := ceili(float(count) / float(cols))
	var h := maxf(1.0, (available - gap * (rows - 1)) / rows)
	var w := maxf(1.0, (usable.size.x - gap * (cols - 1)) / cols)
	var unit := minf(minf(h / Tile.FACE.y, w / Tile.FACE.x), 1.0 / metric)
	var face := Tile.FACE * unit
	var height := header + footer + 2.0 * pad + face.y * rows + gap * (rows - 1)
	# Keep the native tray above the table center, bounded by live seats and
	# the real response controls rather than a stored 1334x750 offset.
	var center := board.y * (0.42 if compact else 0.40)
	position = Vector2(0, clampf(center - height * 0.5, usable.position.y, maxf(usable.position.y, usable.end.y - height)))
	size = Vector2(board.x, height)
	var ratio := maxf(0.001, minf(board.x / float(PLATE.get_width()), height / float(PLATE.get_height())))
	_back.scale = Vector2.ONE * ratio
	_back.size = size / ratio
	var mid := usable.get_center().x
	var title_h := minf(header, title_height / metric)
	var title_w := minf(TITLE.get_width() * title_h / TITLE.get_height(), usable.size.x * (0.32 if single_head else 1.0))
	var caption_x := usable.position.x
	var caption_w := usable.size.x
	var head := minf(34.0 / metric, header - title_h)
	if single_head:
		_rect(_title, Vector2(caption_x, pad), Vector2(title_w, header))
		caption_x += title_w + gap
		caption_w -= title_w + gap
	else:
		_rect(_title, Vector2(mid - title_w * 0.5, pad), Vector2(title_w, title_h))
	var line_y := pad if single_head else pad + title_h
	var line_h := header - (0.0 if single_head else title_h)
	_notice_head.visible = not single_head and (_notice_head.get_node("Portrait") as TextureRect).texture != null
	_caption.text = _compact_caption if single_head else _caption_text
	_set_text_size(_caption, 12.0 if single_head else PC_PROMPT_SIZE, metric, single_head)
	if single_head:
		caption_w = maxf(1.0, caption_w - _blocked_count * 15.0 / metric)
	elif _notice_head.visible:
		var font := _caption.get_theme_font(&"font")
		var text_w := font.get_string_size(_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_caption.get_theme_font_size(&"font_size")).x
		caption_w = minf(usable.size.x - head - gap, text_w + 4.0 / metric)
		var group_x := mid - (caption_w + head + gap) * 0.5
		_rect(_notice_head, Vector2(group_x, line_y + (line_h - head) * 0.5), Vector2.ONE * head)
		caption_x = group_x + head + gap
	_rect(_caption, Vector2(caption_x, line_y), Vector2(caption_w, line_h))
	var first_row_y := header + pad
	for i in count:
		@warning_ignore("integer_division")
		var row := i / cols
		var col := i % cols
		var run := mini(cols, count - row * cols)
		var extent := run * (face.x + gap) - gap
		var at := Vector2(mid - extent * 0.5 + col * (face.x + gap), first_row_y + row * (face.y + gap))
		_arrange_slot(_slots[i], at, face, unit, metric)
	_place_blocked(single_head, usable, pad, footer, metric)


func clear() -> void:
	hide()
	_stop_reveal()
	_use_id = -1
	_picks.clear()
	for slot in _slots:
		remove_child(slot.mount)
		slot.mount.queue_free()
	_slots.clear()


func _stop_reveal() -> void:
	if _entry != null:
		_entry.kill()
		_entry = null
	modulate.a = 1.0


func _make_slot(card: Dictionary) -> void:
	var mount := Control.new()
	mount.name = "Slot_%d" % int(card.id)
	mount.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(mount)
	var backing := _image(mount, _sprite(&"game_skill_cardbg"), "Backing")
	var tile := Tile.new()
	tile.setup(card, false, false, false, false, true)
	mount.add_child(tile)
	tile.pressed.connect(_select.bind(int(card.id)))
	var tag := _image(mount, _sprite(&"game_wugu_namebg"), "OwnerTag")
	tag.stretch_mode = TextureRect.STRETCH_SCALE
	var label := _caption_node(tag, "OwnerName")
	var head := _head(mount, &"game_skill_wugu_sel_bg", "OwnerPortrait")
	_slots.append({"mount": mount, "back": backing, "tile": tile, "tag": tag, "label": label,
		"head": head, "taken": false})


func _arrange_slot(slot: Dictionary, at: Vector2, face: Vector2, unit: float, pixels: float) -> void:
	var scale_at := TAKEN_SCALE if slot.taken else 1.0
	var painted := face * scale_at
	_rect(slot.mount, at, face)
	var inner := (face - painted) * 0.5
	_rect(slot.back, inner, painted)
	var tile: Tile = slot.tile
	tile.set_slot(inner, painted.x, unit * scale_at)
	if not slot.taken:
		return
	var badge := clampf(43.2 * unit, 16.0 / pixels, painted.y * 0.43)
	var namesize := minf(18.0 / pixels, maxf(9.0 / pixels, 16.0 * unit))
	var name_h := namesize * 1.25
	_rect(slot.head, Vector2(maxf(0.0, inner.x - 7.0 * unit), face.y - badge), Vector2.ONE * badge)
	var tag_left := badge
	_rect(slot.tag, Vector2(tag_left, face.y - name_h), Vector2(maxf(1.0, face.x - tag_left), name_h))
	_rect(slot.label, Vector2.ZERO, slot.tag.size)
	_set_text_size(slot.label, namesize * pixels, pixels, painted.x * pixels < 55.0)


func _place_blocked(tiny: bool, usable: Rect2, pad: float, footer: float, pixels: float) -> void:
	if _blocked_count <= 0:
		return
	var head := (15.0 if tiny else 32.0) / pixels
	var text := 126.0 / pixels
	var row := size.y - footer - pad
	var start := usable.get_center().x - (text + head * _blocked_count) * 0.5
	_blocked_label.visible = not tiny
	if tiny:
		start = usable.end.x - head * _blocked_count
		row = pad + 2.0 / pixels
	else:
		_set_text_size(_blocked_label, PC_COUNTER_SIZE, pixels, false)
		_rect(_blocked_label, Vector2(start, row), Vector2(text, footer))
		start += text
	for i in _blocked_count:
		_rect(_blocked_heads[i], Vector2(start + i * head, row), Vector2.ONE * head)


func _select(id: int) -> void:
	var option: String = _picks.get(id, "")
	if is_visible_in_tree() and not option.is_empty() and _request >= 0:
		card_chosen.emit(option, _request, _revision)


static func _sprite(key: StringName) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = Atlas.TEXTURE
	a.region = Rect2(Atlas.REGIONS[key])
	a.filter_clip = true
	return a


static func _image(parent: Control, tex: Texture2D, node_name: String) -> TextureRect:
	var pic := TextureRect.new()
	pic.name = node_name
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = tex
	parent.add_child(pic)
	return pic


static func _caption_node(parent: Control, node_name: String) -> Label:
	var label := Ink.caption("", 18, Color("#f5ffdf"))
	label.name = node_name
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_outline_color", Color("#432f1b"))
	label.add_theme_constant_override("outline_size", 3)
	parent.add_child(label)
	return label


static func _head(parent: Control, key: StringName, node_name: String, cross := false) -> TextureRect:
	var plate := _image(parent, _sprite(key), node_name)
	var crop := _image(plate, null, "Portrait")
	crop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	crop.set_anchor_and_offset(SIDE_RIGHT, 0.75, 0)
	crop.set_anchor_and_offset(SIDE_BOTTOM, 0.75, 0)
	crop.set_anchor_and_offset(SIDE_LEFT, 0.25, 0)
	crop.set_anchor_and_offset(SIDE_TOP, 0.25, 0)
	if cross:
		_image(plate, _sprite(&"game_skill_cha"), "Cross").set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return plate


static func _head_portrait(plate: TextureRect, portrait: Texture2D) -> void:
	(plate.get_node("Portrait") as TextureRect).texture = portrait


func _set_text_size(label: Label, points: float, pixels: float, tiny: bool) -> void:
	label.add_theme_font_override(&"font", _tiny if tiny else Ink.FONT)
	label.add_theme_font_size_override(&"font_size", maxi(1, roundi(points / pixels)))


static func _rect(node: Control, at: Vector2, extent: Vector2) -> void:
	node.position = at
	node.size = extent
