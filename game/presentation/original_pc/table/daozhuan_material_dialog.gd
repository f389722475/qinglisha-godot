extends Control
## UIDaoZhuanDlg: two player rows and exactly one provisional payment.
## No room action is sent here. The parent only receives the opaque source key.
signal confirmed(source_key: String, stamp: Vector2i)
signal canceled(stamp: Vector2i)

const Art := preload("res://presentation/original_pc/table/portrait_art.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Band := preload("res://assets/local/original_pc/avatar_cards/game_skill_tittle_bg.png")
const Well := preload("res://assets/local/original_pc/response/card-well.png")
const NamePlate := preload("res://assets/local/original_pc/card_library/game_skill_name_bg.png")
const CancelPlate := preload("res://assets/local/original_pc/avatar_cards/game_skill_btn_cancel.png")
const CancelWord := preload("res://assets/local/original_pc/avatar_cards/game_skill_label_cancel.png")
const TITLE_PATH := "original_pc/skill_zone_titles/game_skill_tittle_1375.png"
const DESIGN := Vector2(1334, 750)
const CONTENT := Vector2(1000, 460)
const WELL_HEIGHT := 162.0
const WELL_MAX := 1100.0
const FACE_X := 60.0
# SgsConfig.CARDSIZE_SCALE: keep the 162px retail row and fit the 182px card art inside it.
const ROW_CARD_UNIT := 0.85
const NAME_FONT_SIZE := 38
const NAME_LINE_HEIGHT := 32.0
const INVALID := Vector2i(-1, -1)
const TURN_ROW := 0
const OWN_ROW := 1

var _canvas := Control.new()
var _band := NinePatchRect.new()
var _title: TextureRect
var _hint: Label
var _room_clock := Clock.new()
var _ok: Button
var _cancel: Action
var _wells: Array[NinePatchRect] = []
var _names: Array[Label] = []
var _selected: Tile
var _rows: Array = [[], []]
var _render_key := {}
var _stamp := INVALID
var _acted := false
var read_only_comparison := false
var _reveal_frame := -1


func _ready() -> void:
	name = "PCZhenWeiDiscardReveal" if read_only_comparison else "PCDaoZhuanMaterialDialog"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 34
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.size = DESIGN
	_band.texture = Band
	_band.patch_margin_left = 659
	_band.patch_margin_right = 674
	_band.patch_margin_top = 72
	_band.patch_margin_bottom = 52
	_band.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.add_child(_band)
	_title = Art.pic(_canvas, title_art(), Vector2.ZERO)
	_title.name = "DaoTitle"
	for row: int in [TURN_ROW, OWN_ROW]:
		var well := NinePatchRect.new()
		well.name = (["ZhenWeiTargetRow", "ZhenWeiOwnRow"] if read_only_comparison else ["DaoCurrentRow", "DaoOwnRow"])[row]
		well.texture = Well
		well.mouse_filter = MOUSE_FILTER_IGNORE
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var extent := Well.get_width() if side in [SIDE_LEFT, SIDE_RIGHT] else Well.get_height()
			well.set_patch_margin(side, int(extent / 3.0))
		_canvas.add_child(well)
		_wells.append(well)
		var tab := Art.pic(well, NamePlate, Vector2.ZERO)
		tab.name = "PlayerNamePlate"
		var label := Art.label(tab, "", Vector2.ZERO, Vector2.ZERO, NAME_FONT_SIZE, Color("#f9e1ba"))
		label.name = "PlayerName"
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.add_theme_constant_override("outline_size", 0)
		var font_height := label.get_theme_font("font").get_height(NAME_FONT_SIZE)
		label.add_theme_constant_override("line_spacing", roundi(NAME_LINE_HEIGHT - font_height))
		_names.append(label)
	_ok = Action.make_dialog_confirm("DaoPaymentConfirm")
	Art.mount(_canvas, _ok, Vector2.ZERO, _ok.custom_minimum_size)
	_ok.pressed.connect(_confirm)
	_cancel = Action.new()
	_cancel.name = "DaoPaymentCancel"
	_cancel.accessibility_name = "取消"
	_cancel.background_texture = CancelPlate
	_cancel.word_texture = CancelWord
	_cancel.word_centered = true
	Art.mount(_canvas, _cancel, Vector2.ZERO, CancelPlate.get_size())
	_cancel.pressed.connect(cancel)
	_room_clock.name = "ZhenWeiRevealClock" if read_only_comparison else "DaoPaymentClock"
	_room_clock.scale.x = 0.8
	_canvas.add_child(_room_clock)
	_hint = Art.label(_canvas, "", Vector2.ZERO, Vector2(DESIGN.x, 40), 24, Color("#e2e1d9"))
	_hint.name = "DaoPaymentTip"
	_hint.add_theme_constant_override("outline_size", 0)
	resized.connect(_layout)
	hide()


static func title_art() -> Texture2D:
	return Assets.get_local(TITLE_PATH) as Texture2D


func present(spec: Dictionary, names: Dictionary, hint: String, stamp: Vector2i, window: Dictionary) -> void:
	var actor := int(spec.get("actor", -1))
	var active := int(spec.get("turn_seat", -1))
	if stamp == INVALID or actor < 0 or active < 0 or active == actor or int(spec.get("amount", 0)) != 1:
		dismiss()
		return
	# One request keeps the same rendered anonymous slot and selected highlight.
	# A different offer or timeline generation cannot inherit the old pick.
	if stamp != _stamp or spec != _render_key:
		_clear()
		_stamp = stamp
		_render_key = spec.duplicate(true)
		_build_rows(spec, actor, active)
	_names[TURN_ROW].text = _vertical(String(names.get(active, "未知")))
	_names[OWN_ROW].text = _vertical(String(names.get(actor, "未知")))
	_hint.text = hint
	accessibility_name = hint
	_room_clock.bind_window(window)
	_update_controls()
	visible = not _rows[TURN_ROW].is_empty() or not _rows[OWN_ROW].is_empty()
	_layout()


func present_reveal(frame: int, rows: Array, title: Texture2D, window: Dictionary) -> void:
	if not read_only_comparison or frame < 0 or rows.size() != 2 or title == null:
		dismiss()
		return
	if _reveal_frame != frame:
		_clear()
		_reveal_frame = frame
		_title.texture = title
		_title.size = title.get_size()
		_title.name = "ZhenWeiRevealTitle"
		for row: int in [TURN_ROW, OWN_ROW]:
			var spec: Dictionary = rows[row]
			_names[row].text = _vertical(String(spec.get("label", "")))
			for card: Dictionary in spec.get("cards", []):
				var tile := Tile.new()
				tile.setup(card, true, false, false, true, true)
				tile.focus_mode = Control.FOCUS_NONE
				_wells[row].add_child(tile)
				_rows[row].append(tile)
	_ok.hide()
	_cancel.hide()
	_hint.hide()
	accessibility_name = "镇围：展示双方已弃置的牌"
	_room_clock.bind_window(window)
	show()
	_layout()


func dismiss() -> void:
	hide()
	_room_clock.bind_window({})
	_clear()
	_stamp = INVALID
	_reveal_frame = -1
	_render_key = {}


func cancel() -> bool:
	if read_only_comparison or not is_visible_in_tree() or _acted:
		return false
	_acted = true
	_update_controls()
	canceled.emit(_stamp)
	return true


func _vertical(value: String) -> String:
	var letters := PackedStringArray()
	for i: int in value.length():
		letters.append(value.substr(i, 1))
	return "\n".join(letters)


func _build_rows(spec: Dictionary, actor: int, active: int) -> void:
	var backs := {}
	var source_rows: Array = [[], []]
	for source: Dictionary in spec.get("sources", []):
		var payer := int(source.get("payer", -1))
		var zone := String(source.get("zone", ""))
		if String(source.get("key", "")).is_empty() or source.get("offers", []).is_empty():
			continue
		if payer == active and zone == "hidden":
			backs = source
		elif payer == actor and zone in ["hand", "equip"] and source.has("face"):
			source_rows[OWN_ROW].append(source)
		elif payer == active and zone == "equip" and source.has("face"):
			source_rows[TURN_ROW].append(source)
	if not backs.is_empty():
		for index: int in range(int(spec.get("hidden_count", 0))):
			var tile := Tile.new()
			tile.setup_back("暗手牌 %d" % (index + 1))
			tile.name = "DaoHidden_%d" % index
			_add_tile(tile, TURN_ROW, String(backs.key))
	for row: int in [TURN_ROW, OWN_ROW]:
		for source: Dictionary in source_rows[row]:
			var tile := Tile.new()
			tile.setup(source.face, true, false, false, false, true)
			tile.name = "DaoFace_%d_%d" % [int(source.payer), int(source.card)]
			_add_tile(tile, row, String(source.key))


func _add_tile(tile: Tile, row: int, key: String) -> void:
	tile.set_meta(&"dao_source_key", key)
	_wells[row].add_child(tile)
	tile.pressed.connect(_pick.bind(tile))
	_rows[row].append(tile)


func _clear() -> void:
	for row: int in [TURN_ROW, OWN_ROW]:
		for tile: Tile in _rows[row]:
			_wells[row].remove_child(tile)
			tile.queue_free()
		_rows[row].clear()
	_selected = null
	_acted = false


func _pick(tile: Tile) -> void:
	if not is_visible_in_tree() or _acted or tile.disabled:
		return
	_selected = null if tile == _selected else tile
	_update_controls()


func _confirm() -> void:
	if read_only_comparison or not is_visible_in_tree() or _acted or _selected == null:
		return
	_acted = true
	_update_controls()
	confirmed.emit(String(_selected.get_meta(&"dao_source_key")), _stamp)


func _update_controls() -> void:
	_ok.disabled = _acted or _selected == null
	_cancel.disabled = _acted
	for row: int in [TURN_ROW, OWN_ROW]:
		for tile: Tile in _rows[row]:
			tile.set_interaction(not _acted and (_selected == null or tile == _selected), tile == _selected, false)


func _layout() -> void:
	if _title == null:
		return
	var factor := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_canvas.scale = Vector2.ONE * factor
	_canvas.position = (size - DESIGN * factor) * 0.5
	var clock_h := Clock.DESIGN.y if _room_clock.deadline_ms >= 0 else 0.0
	var height := 50.0 + CONTENT.y + clock_h + 80.0
	var center := DESIGN.x * 0.5
	# UIGameBaseDlg:175–186 anchors the stock full-width band to display
	# center; the constructor's centerY is not used by this layout branch.
	var y := (DESIGN.y - height) * 0.5
	_band.position = Vector2(0, y)
	_band.size = Vector2(DESIGN.x, height)
	_title.position = Vector2(center - _title.size.x * 0.5, y)
	var content_top := y + 35.0 # UIGameBaseDlg:544–551
	var max_count := maxi(1, maxi(_rows[TURN_ROW].size(), _rows[OWN_ROW].size()))
	# 镇围 sets UIPoXiDlg.bUseCardBgWith: full-width shared card wells,
	# even if either public discard array is empty.
	var width := WELL_MAX if read_only_comparison else minf(float(max_count) * Tile.FACE.x, WELL_MAX)
	var face := Tile.FACE * ROW_CARD_UNIT
	var inset := Vector2(FACE_X - face.x * 0.5, (WELL_HEIGHT - face.y) * 0.5)
	# UIPoXiDlg L141/L239 advances by a face width when there is room. Use the
	# painted width, not the unscaled source, and reserve the last full face.
	var step := minf(face.x, (width - inset.x * 2.0 - face.x) / float(maxi(1, max_count - 1)))
	for row: int in [TURN_ROW, OWN_ROW]:
		var well := _wells[row]
		# UIPoXiDlg:124–126, 183–200: Cocos center-bottom y262 / y80.
		var bottom := 262.0 if row == TURN_ROW else 80.0
		well.position = Vector2(center - width * 0.5, content_top + CONTENT.y - bottom - WELL_HEIGHT)
		well.size = Vector2(width, WELL_HEIGHT)
		var plate := well.get_node(^"PlayerNamePlate") as TextureRect
		plate.position = Vector2(-40.0 - NamePlate.get_width() * 0.5, (WELL_HEIGHT - NamePlate.get_height()) * 0.5)
		var label := _names[row]
		# Position after measuring the shaped text; a 38px glyph cannot fit inside
		# the original 30px wrapping hint without growing a Godot Label to the right.
		label.size = label.get_minimum_size().max(Vector2(plate.size.x, 1.0))
		var fit := minf(plate.size.x / label.size.x, plate.size.y / label.size.y)
		label.scale = Vector2.ONE * minf(1.0, fit)
		label.position = (plate.size - label.size * label.scale) * 0.5
		var count: int = _rows[row].size()
		for i: int in count:
			var tile: Tile = _rows[row][i]
			var hit_width := minf(step, face.x) if i + 1 < count else face.x
			tile.set_slot(inset + Vector2(step * i, 0.0), hit_width, ROW_CARD_UNIT, 0.0, false)
	var button_layer := content_top + CONTENT.y + 20.0
	_ok.position = Vector2(center - 160.0, button_layer - 25.0) - _ok.size * 0.5
	_cancel.position = Vector2(center + 160.0, button_layer - 25.0) - _cancel.size * 0.5
	_room_clock.position = Vector2(center - Clock.DESIGN.x * 0.4, button_layer)
	_hint.position = Vector2(0, button_layer + clock_h + 10.0)
