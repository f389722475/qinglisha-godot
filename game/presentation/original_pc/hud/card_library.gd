extends Control
## UICardLibraryDlg. Renders only the projected data; never requests or reveals a card.
signal dismissed

const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Art := preload("res://assets/local/original_pc/harvest/harvest_atlas.gd")
const BACK := preload("res://assets/local/original_pc/harvest/wugu_background.png")
const WENQ := preload("res://assets/local/original_pc/player/wenq.ttf")
const HandArt := preload("res://presentation/original_pc/hand/hand_art.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ROOT := "res://assets/local/original_pc/card_library/"
const TITLE := preload(ROOT + "game_skill_tittle_pk.png")
const ARROW := preload(ROOT + "game_skill_bg_arrow.png")
const ROW_LABEL := preload(ROOT + "game_skill_name_bg.png")
const CONTENT_WIDTH := 950.0
const ROW_STEP := 192.0
const SCROLL_HEIGHT := 182.0 * (2.0 + 1.0 / 3.0) + 20.0
const WUYI_RECORDS := {"sha": 1, "shan": 2, "tao": 3, "jiu": 82}


class RecordedBasicFace extends Control:
	var spell := 0

	func _draw() -> void:
		# initQiCeUI with only spellId: plain background, printed name and original
		# illustration. Neither a physical card nor an instance of Wuyi's converted card art.
		var face_name := StringName("card_normal_%d" % spell)
		var illustration := StringName("card_texture_%d" % spell)
		HandArt.paint(self, &"card1", Vector2.ZERO)
		HandArt.paint(self, face_name, Vector2(72, 36) - HandArt.extent(face_name) * 0.5)
		HandArt.paint(self, illustration, Vector2(68, 121) - HandArt.extent(illustration) * 0.5)

var seat := -1
var _rows: Array[Dictionary] = []
var _fuji_tiles: Array[Tile] = []
var _band_clip := Control.new()
var _plate := NinePatchRect.new()
var _crop := Control.new()
var _cards := Control.new()
var _title := TextureRect.new()
var _arrow := TextureButton.new()
var _expanded := true
var _fade := 1.0
var _clip_height := 1.0
var _dock := 0.0
var _expand: Tween
var _press := false
var _drag := false
var _start := Vector2.ZERO
var _scroll := 0.0


static func rows(player: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not player.get("alive", false): return out
	var piles: Dictionary = player.get("general_piles", {})
	for pile: Dictionary in piles.values():
		var entry: Dictionary = pile.get("library", {})
		var faces: Array = pile.get("faces", [])
		if not entry.is_empty() and not faces.is_empty():
			var row := {"label": entry.label, "faces": faces, "tag": int(entry.get("tag", 0))}
			if entry.get("separate_count", false): row.separate_count = true
			out.append(row)
	# FuJi:462–475 + UICardLibraryDlg:686–696. The same printed skill
	# name gets one distinct row per source seat, not a merged pile.
	# Counts alone never grant access to anything in another player's hand.
	var fuji: Dictionary = {}
	for entry: Dictionary in player.get("pc_fuji_library", []):
		var source := int(entry.get("source", -1))
		var faces: Array = entry.get("faces", [])
		if source >= 0 and not faces.is_empty() and not fuji.has(source):
			fuji[source] = {"key": "1374_%d" % source, "label": "符济", "faces": faces,
				"tag": 0, "separate_count": true, "fuji_water": true}
	var sources := fuji.keys()
	sources.sort()
	for source: int in sources:
		out.append(fuji[source])
	# Only public normalized card names from the resolved skill. Never card IDs,
	# hand data, ranks or suits, including if another caller passes malformed data.
	var used: Variant = player.get("pc_wuyi_library", [])
	if used is Array:
		var names: Array[String] = []
		for value: Variant in used:
			if value is String and WUYI_RECORDS.has(value) and not names.has(value):
				names.append(value)
		if not names.is_empty():
			out.append({"label": "武翊", "faces": names, "wuyi_records": true})
	return out


func _ready() -> void:
	name = "PCPlayerCardLibrary"
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 37
	accessibility_name = "牌库"
	for child: Control in [_band_clip, _plate, _crop, _cards, _title]:
		child.mouse_filter = MOUSE_FILTER_IGNORE
	_band_clip.clip_contents = true
	add_child(_band_clip)
	_plate.name = "SourceLibraryPlate"
	_plate.texture = BACK
	_plate.patch_margin_left = 659
	_plate.patch_margin_right = 674
	_plate.patch_margin_top = 72
	_plate.patch_margin_bottom = 52
	_band_clip.add_child(_plate)
	_crop.clip_contents = true
	add_child(_crop)
	_cards.name = "LibraryRows"
	_crop.add_child(_cards)
	_title.name = "LibraryTitle"
	_title.texture = TITLE
	_title.size = TITLE.get_size()
	add_child(_title)
	_arrow.name = "ExpandLibrary"
	_arrow.texture_normal = ARROW
	_arrow.size = ARROW.get_size()
	_arrow.focus_mode = FOCUS_NONE
	_arrow.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_arrow.accessibility_name = "收起牌库"
	_arrow.pressed.connect(_toggle)
	add_child(_arrow)
	resized.connect(_arrange)
	Prefs.live().motion_changed.connect(_sync_fuji_motion)
	hide()


func show_player(index: int, player: Dictionary) -> void:
	seat = index
	_expanded = true
	_fade = 1.0
	_clip_height = 1.0
	_dock = 0.0
	_scroll = 0.0
	_arrow.rotation = 0
	_arrow.accessibility_name = "收起牌库"
	_rows.clear()
	sync_player(player)
	if seat >= 0: show()


func sync_player(player: Dictionary) -> void:
	var current := rows(player)
	if current.is_empty():
		dismiss()
		return
	if current == _rows: return
	_rows = current
	_fuji_tiles.clear()
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	for i in _rows.size():
		var row := _rows[i]
		var y := i * ROW_STEP
		var well := NinePatchRect.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = Art.TEXTURE
		atlas.region = Art.REGIONS[&"game_skill_cardbg"]
		well.texture = atlas
		well.position = Vector2(65, y + 16)
		well.size = Vector2(CONTENT_WIDTH, Tile.FACE.y)
		if row.has("key"):
			well.name = "LibraryRow_" + String(row.key)
		well.patch_margin_left = 64
		well.patch_margin_right = 64
		well.mouse_filter = MOUSE_FILTER_IGNORE
		_cards.add_child(well)
		var stamp := TextureRect.new()
		stamp.texture = ROW_LABEL
		stamp.mouse_filter = MOUSE_FILTER_IGNORE
		stamp.position = Vector2(53.0 - ROW_LABEL.get_width(), y + 20.0)
		stamp.size = ROW_LABEL.get_size()
		_cards.add_child(stamp)
		var label := Label.new()
		label.name = "LibraryKind"
		if row.has("key"):
			stamp.name = "LibraryCaption_" + String(row.key)
		label.text = "\n".join(String(row.label).split(""))
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override(&"font", WENQ)
		label.add_theme_font_size_override(&"font_size", 28)
		label.add_theme_color_override(&"font_color", Color("#e2e1d9"))
		stamp.add_child(label)
		label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var faces: Array = row.faces
		# UICardLibraryDlg L1022–1023 and L1286: dense rows reduce
		# the origin pitch by 7, not the art width or normal x/y inset.
		var step := Tile.FACE.x if faces.size() <= 7 else CONTENT_WIDTH / faces.size() - 7.0
		for col in faces.size():
			if row.get("wuyi_records", false):
				var record := RecordedBasicFace.new()
				record.name = "WuyiRecordedBasic_%s" % faces[col]
				record.spell = WUYI_RECORDS[faces[col]]
				record.mouse_filter = MOUSE_FILTER_IGNORE
				record.position = Vector2(67 + step * col, y + 19)
				record.size = Tile.FACE
				_cards.add_child(record)
				continue
			var tile := Tile.new()
			tile.setup(faces[col], false, false, false, true)
			if row.has("key"):
				tile.name = "LibraryCard_%s_%d" % [String(row.key), int(faces[col].id)]
			tile.set_pile_tag(int(row.tag))
			tile.set_slot(Vector2(67 + step * col, y + 19), Tile.FACE.x, 1)
			_cards.add_child(tile)
			# The original generic PlayCardUI constructor also checks WATER
			# on real IDs in UICardLibraryDlg:1284, not just in the hand rail.
			if row.get("fuji_water", false):
				tile.set_fuji_water(true, Prefs.live().motion == "full")
				_fuji_tiles.append(tile)
	_arrange()


func _sync_fuji_motion() -> void:
	var animate: bool = Prefs.live().motion == "full"
	for tile: Tile in _fuji_tiles:
		tile.set_fuji_water_motion(animate)


func dismiss() -> void:
	if _expand != null:
		_expand.kill()
		_expand = null
	_press = false
	_drag = false
	seat = -1
	_rows.clear()
	_fuji_tiles.clear()
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	if visible:
		hide()
		dismissed.emit()


func _height() -> float:
	return 40 + Tile.FACE.y + (_rows.size() - 1) * ROW_STEP


func _arrange() -> void:
	if _rows.is_empty(): return
	var height := minf(_height(), SCROLL_HEIGHT)
	var expanded := Rect2(0, (size.y - height - 100) * 0.5, size.x, height + 100)
	_band_clip.position = Vector2(0, lerpf(expanded.position.y, size.y - 280, _dock))
	_band_clip.size = Vector2(size.x, lerpf(40, expanded.size.y, _clip_height))
	_plate.size = expanded.size
	_title.position = Vector2((size.x - _title.size.x) * 0.5, _band_clip.position.y)
	# RIGHT_CENTER is mirrored by the PC button's 180-degree rotation.
	_arrow.position = _title.position + Vector2(lerpf(_title.size.x + 30 - _arrow.size.x,
		_title.size.x - 12, _dock), (_title.size.y - _arrow.size.y) * 0.5)
	_crop.position = Vector2(0.0, expanded.position.y + 80)
	_crop.size = Vector2(size.x, height)
	_crop.modulate.a = _fade
	_crop.visible = _fade > 0
	_scroll = clampf(_scroll, 0.0, _height() - height)
	_cards.position = Vector2((size.x - CONTENT_WIDTH) * 0.5, -_scroll)


func _toggle() -> void:
	if _expand != null and _expand.is_running(): return
	_expanded = not _expanded
	_arrow.rotation = 0 if _expanded else PI
	_arrow.pivot_offset = _arrow.size * 0.5
	_arrow.accessibility_name = "收起牌库" if _expanded else "展开牌库"
	# UIGameBaseDlg:224–432. Fold the actual band with a clip, never
	# squeeze a 1334px nine-slice into the collapsed title's hit rectangle.
	_expand = create_tween()
	if _expanded:
		_expand.tween_method(func(v: float) -> void: _dock = v; _arrange(), 1.0, 0.0, 0.2)
		_expand.tween_method(func(v: float) -> void: _clip_height = v; _fade = v; _arrange(), 0.0, 1.0, 0.2)
	else:
		_expand.tween_method(func(v: float) -> void: _fade = v; _arrange(), 1.0, 0.0, 0.2)
		_expand.tween_method(func(v: float) -> void: _clip_height = v; _arrange(), 1.0, 0.0, 0.2)
		_expand.tween_method(func(v: float) -> void: _dock = v; _arrange(), 0.0, 1.0, 0.2)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press = true
				_drag = false
				_start = event.position
			elif _press:
				_press = false
				var hit := _band_clip.get_rect() if _expanded else _title.get_rect()
				if not _drag and not hit.has_point(event.position): dismiss()
			accept_event()
		elif event.pressed and _expanded and _crop.get_rect().has_point(event.position):
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_scroll += ROW_STEP * (-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				_arrange()
				accept_event()
	elif (event is InputEventMouseMotion and _press and _expanded
			and _height() > SCROLL_HEIGHT and _crop.get_rect().has_point(_start)):
		_drag = _drag or absf(event.position.y - _start.y) >= 5
		if _drag:
			_scroll -= event.relative.y
			_arrange()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		dismiss()
		get_viewport().set_input_as_handled()
