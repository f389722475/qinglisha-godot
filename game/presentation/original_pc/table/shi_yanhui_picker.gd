extends Control
## 1644 sets UISelCardDlg.isCastSpell/minSelectCnt=1/maxSelCard=1/useSpellCancel.
## Each back is an opaque option. The client never builds card faces from hidden slots.
signal submitted(option: String, request: int, revision: int)
signal canceled

const Art := preload("res://presentation/original_pc/table/portrait_art.gd")
const Hand := preload("res://presentation/original_pc/hand/hand_art.gd")
const FontArt := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const Form := preload("res://presentation/original_pc/table/shi_zhouyu_forms.gd")
const Assets := preload("res://appearance/local_resources.gd")
const FACE := Vector2(136, 182)
const CONTENT_WIDTH := 1000.0

var _band := NinePatchRect.new()
var _header: TextureRect
var _well: NinePatchRect
var _tip: RichTextLabel
var _clock := Clock.new()
var _back: TextureButton
var _slots: Array[TextureButton] = []
var _stamp := Vector3i(-1, -1, -1)
var _spent := false


func _ready() -> void:
	name = "ShiYanHuiCardDialog"
	z_index = 32
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_band.texture = Assets.get_local("original_pc/avatar_cards/game_skill_tittle_bg.png") as Texture2D
	_band.patch_margin_left = 659
	_band.patch_margin_right = 674
	_band.patch_margin_top = 72
	_band.patch_margin_bottom = 52
	_band.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_band)
	_header = Art.pic(_band, Form.art("game_skill_tittle_1644"), Vector2.ZERO)
	_well = NinePatchRect.new()
	_well.texture = Assets.get_local("original_pc/response/card-well.png") as Texture2D
	_well.mouse_filter = MOUSE_FILTER_IGNORE
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		_well.set_patch_margin(side, 4)
	_band.add_child(_well)
	_band.add_child(_clock)
	_tip = RichTextLabel.new()
	_tip.mouse_filter = MOUSE_FILTER_IGNORE
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip.scroll_active = false
	_tip.add_theme_font_override("normal_font", FontArt.FONT)
	_tip.add_theme_font_size_override("normal_font_size", 24)
	_tip.add_theme_color_override("default_color", Color8(221, 187, 78))
	Art.mount(_band, _tip, Vector2.ZERO, Vector2(650, 40))
	var bg := Assets.get_local("original_pc/avatar_cards/game_skill_btn_cancel.png") as Texture2D
	_back = Art.hit(_band, "YanHuiBack", "取消", bg, Vector2.ZERO, bg.get_size())
	var word := Assets.get_local("original_pc/avatar_cards/game_skill_btn_label_cancel.png") as Texture2D
	if word != null: Art.pic(_back, word, (bg.get_size() - word.get_size()) * 0.5)
	_back.pressed.connect(canceled.emit)
	resized.connect(_layout)
	hide()


func present(d: Dictionary, peer: int, title: String, window: Dictionary) -> void:
	if d.is_empty() or peer < 0:
		hide()
		_clock.bind_window({})
		_stamp = Vector3i(-1, -1, -1)
		return
	var stamp := Vector3i(int(d.request_id), int(d.revision), peer)
	if stamp != _stamp:
		for old in _slots:
			_band.remove_child(old)
			old.queue_free()
		_slots.clear()
		_spent = false
		_stamp = stamp
		_tip.clear()
		_tip.add_text("请展示")
		_tip.push_color(Color("#b5ff90"))
		_tip.add_text(title)
		_tip.pop()
		_tip.add_text("的1张手牌")
		for op: Dictionary in d.options:
			if op.action != "yan_reveal" or int(op.target) != peer: continue
			var button := Art.hit(_band, "YanHuiCardBack_%d" % int(op.slot), "暗手牌 %d" % (int(op.slot) + 1),
				Hand.frame_texture(&"card0"), Vector2.ZERO, FACE)
			button.pressed.connect(_pick.bind(String(op.id)))
			_slots.append(button)
	_clock.bind_window(window)
	visible = not _slots.is_empty()
	_layout()


func _layout() -> void:
	if _header == null or _slots.is_empty(): return
	# UISelCardDlg / UIGameBaseDlg: 136×182 backs at original size;
	# squeeze slot spacing, not the card art, when the hand overflows.
	var panel_height := 50.0 + FACE.y + 20.0 + Clock.DESIGN.y + 40.0 + 40.0
	_band.position = Vector2(0, (size.y - panel_height) * 0.5)
	_band.size = Vector2(size.x, panel_height)
	_header.position = Vector2(size.x * 0.5 - _header.size.x * 0.5, 0)
	var width := minf(size.x - 30.0, CONTENT_WIDTH)
	var y := 63.0
	_well.position = Vector2((size.x - width) * 0.5, y - 3.0)
	_well.size = Vector2(width, FACE.y + 6.0)
	var stride := clampf((width - FACE.x) / maxf(1.0, _slots.size() - 1.0), 1.0, FACE.x)
	var span := FACE.x + stride * (_slots.size() - 1)
	for i in _slots.size():
		_slots[i].position = Vector2((size.x - span) * 0.5 + stride * i, y)
	_clock.position = Vector2((size.x - Clock.DESIGN.x) * 0.5, y + FACE.y + 8.0)
	_tip.position = Vector2((size.x - _tip.size.x) * 0.5, _clock.position.y + Clock.DESIGN.y)
	_back.position = Vector2(minf(size.x * 0.5 + 400, size.x - _back.size.x), _tip.position.y + 15) - _back.size * 0.5


func _pick(id: String) -> void:
	if not visible or _spent: return
	_spent = true
	submitted.emit(id, _stamp.x, _stamp.y)
