extends Control
## UIZhenFengDlg: one editable option per skill, both on the same clock/reply.
signal edited
signal submitted(id: String, request: int, revision: int)

const Rule := preload("res://rules/pc_native_shi_attack_rules.gd")
const Art := preload("res://presentation/original_pc/table/portrait_art.gd")
const Hud := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const PropTip := preload("res://presentation/original_pc/table/shi_weiyan_hud.gd").Tip
const Texts := preload("res://content/pc_hero_skill_text.gd")
const ROOT := "original_pc/shi_taishici/dialog/"
const TAG := "original_pc/avatar_cards/"
const CAPTIONS := ["当前体力值", "已损失体力值", "存活角色数"]
const CONTENT_H := 3 * 72.0 + 70.0 + 20.0 + 10.0
const BUTTON_Y := 35.0 + CONTENT_H + 20.0
const BUTTON_LAYER_H := 66.0
const TIP_H := 40.0
const BANNER_H := 50.0 + CONTENT_H + BUTTON_LAYER_H + Clock.DESIGN.y + TIP_H + 40.0
const ROW_TIP := "你是否发动振锋，回复体力或修改其他技能"

var request := -1
var revision := -1
var editing := false
var _allowed := false
var _waiting := false
var _options: Array = []
var _chosen: Array[String] = ["", ""]
var _groups := [false, false]
var _band: NinePatchRect
var _header: TextureRect
var _actions: Array[Action] = []
var _clock: Clock
var _hint: RichTextLabel
var _show_help: PropTip
var _heads: Array[TextureButton] = []
var _buttons: Array[Button] = []
var _lights: Array[NinePatchRect] = []


static func matches(d: Dictionary) -> bool:
	return d.get("kind") == Rule.ASK and d.get("effect") == Rule.ZHEN and d.get("zhenfeng_form", false)


static func can_edit(d: Dictionary) -> bool:
	return d.options.any(func(op: Dictionary) -> bool: return op.action == Rule.REWRITE)


func _ready() -> void:
	name = "SourceZhenFengDialog"
	z_index = 32
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_layout)
	hide()


func bind(d: Dictionary, window: Dictionary, accessible: bool) -> void:
	if not matches(d):
		request = -1
		editing = false
		_waiting = false
		hide()
		if _clock != null: _clock.bind_window({})
		if _show_help != null: _show_help.hide()
		return
	if request != int(d.request_id) or revision != int(d.revision):
		request = int(d.request_id)
		revision = int(d.revision)
		editing = false
		_waiting = false
		if _show_help != null: _show_help.hide()
		_options = d.options.filter(func(op: Dictionary) -> bool: return op.action == Rule.REWRITE)
		_chosen = ["", ""]
		_groups = [
			_options.any(func(op: Dictionary) -> bool: return not op.han.is_empty()),
			_options.any(func(op: Dictionary) -> bool: return not op.lie.is_empty()),
		]
	_allowed = accessible
	visible = editing and _allowed
	if _clock != null: _clock.bind_window(window if visible else {})


func open_editor() -> void:
	if request < 0 or editing or _options.is_empty() or not _allowed: return
	if _band == null: _create()
	_waiting = false
	_chosen = ["", ""]
	editing = true
	show()
	_layout()
	_highlight()
	edited.emit()


func back() -> bool:
	if not editing or not _allowed: return false
	if _show_help != null and _show_help.visible:
		_show_help.hide()
		return true
	editing = false
	hide()
	edited.emit()
	return true


func _create() -> void:
	_band = _patch(self, _tex(TAG + "game_skill_tittle_bg.png"), Vector2.ZERO, Vector2.ZERO, [659,72,674,52])
	_header = Art.pic(_band, _tex(ROOT + "game_skill_tittle_1352.png"), Vector2.ZERO)
	_clock = Clock.new()
	_clock.scale.x = 0.8 # UIGameBaseDlg:716
	_band.add_child(_clock)
	_hint = RichTextLabel.new()
	_hint.mouse_filter = MOUSE_FILTER_IGNORE
	_hint.scroll_active = false
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.add_theme_font_override("normal_font", Hud.FONT)
	_hint.add_theme_font_size_override("normal_font_size", 24)
	_hint.add_theme_color_override("default_color", Color8(221,187,78))
	_band.add_child(_hint)
	for i in 2:
		var art := _tex(ROOT + "brawl_btn_spell.png")
		var header := Art.hit(_band, "ZhenFengColumn_%d" % i, ["酣战", "战烈"][i], art, Vector2.ZERO, Vector2(140,54))
		var label := _tex(ROOT + "%d.png" % (1350 + i))
		if label != null: Art.pic(header, label, (header.size - label.get_size()) * 0.5)
		header.pressed.connect(_describe.bind(i))
		_heads.append(header)
		for j in 3:
			var b := effect_button(_band, "ZhenFeng_%d_%d" % [i, j], CAPTIONS[j])
			_lights.append(b.get_node(^"SelectionLight") as NinePatchRect)
			b.pressed.connect(_select.bind(i, j))
			_buttons.append(b)
	for i in 2:
		var b := panel_action(i == 0)
		b.name = "ZhenFengConfirm" if i == 0 else "ZhenFengBack"
		Art.mount(_band, b, Vector2.ZERO, b.custom_minimum_size)
		if i == 0:
			b.pressed.connect(_commit)
		else:
			b.pressed.connect(func() -> void: back())
		_actions.append(b)


static func effect_button(parent: Control, node_name: String, caption: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = caption
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Hud.FONT)
	b.add_theme_font_size_override("font_size", 30)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, Color8(36,31,20))
	for key in ["focus", "normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	Art.mount(parent, b, Vector2.ZERO, Vector2(260, 72))
	var plate := _patch(b, _tex(ROOT + "game_item_txt_bg_long.png"), Vector2.ZERO, b.size)
	plate.show_behind_parent = true
	var light := _patch(b, _tex(ROOT + "game_item_txt_bg_sel_light.png"), Vector2(-5, -2.5), Vector2(270, 77))
	light.name = "SelectionLight"
	return b


static func panel_action(primary: bool) -> Action:
	# UIGameBaseDlg:createNeedBtn.
	var b := Action.new()
	b.text = "确定" if primary else "取消"
	b.set_art(primary, &"game_btn_ok" if primary else &"game_btn_txt_cancel")
	b.background_texture = _tex(TAG + ("game_skill_confirm.png" if primary else "game_skill_btn_cancel.png"))
	b.word_texture = _tex(TAG + ("game_skill_label_confirm.png" if primary else "game_skill_label_cancel.png"))
	b.word_centered = true
	b.custom_minimum_size = b.background_texture.get_size() if b.background_texture != null else Vector2(162,63)
	return b


func _layout() -> void:
	if _band == null or not editing: return
	var unit := minf(size.x / 1334.0, size.y / 750.0)
	if unit < 0.01: return
	var width := size.x / unit
	var cx := width * 0.5
	_band.scale = Vector2.ONE * unit
	_band.size = Vector2(width, BANNER_H)
	_band.position = Vector2(0, (size.y - BANNER_H * unit) * 0.5)
	_header.position = Vector2(cx - _header.size.x * 0.5, 0)
	for i in 2:
		var x := cx + ((i * 2.0 - 1.0) * 200.0 if _groups[0] and _groups[1] else 0.0)
		# createSpellItem's child has its own 30 px Cocos Y offset.
		_heads[i].position = Vector2(x - 70.0, 68.0)
		_heads[i].visible = _groups[i]
		for j in 3:
			var item := _buttons[i * 3 + j]
			item.position = Vector2(x - 130.0, 139.0 + j * 72.0)
			item.visible = _groups[i]
	for i in 2:
		var button := _actions[i]
		button.position = Vector2(cx + i * 200.0, BUTTON_Y + BUTTON_LAYER_H * 0.5) - button.size * 0.5
	_clock.position = Vector2(cx - Clock.DESIGN.x * 0.4, BUTTON_Y + BUTTON_LAYER_H)
	_hint.position = Vector2(0, BUTTON_Y + BUTTON_LAYER_H + Clock.DESIGN.y)
	_hint.size = Vector2(width, TIP_H)
	_hint.clear()
	_hint.add_text("请将")
	if _groups[0]: _mention("酣战")
	if _groups[0] and _groups[1]: _hint.add_text("及")
	if _groups[1]: _mention("战烈")
	_hint.add_text("中的X修改为其中一项")


func _mention(value: String) -> void:
	_hint.push_color(Color("#8ffff6"))
	_hint.add_text(value)
	_hint.pop()


func _select(group: int, row: int) -> void:
	if not visible or _waiting or not _groups[group]: return
	var key: String = Rule.MEASURES[row]
	_chosen[group] = "" if _chosen[group] == key else key
	_highlight()


func _highlight() -> void:
	for i in 2:
		for j in 3:
			_lights[i * 3 + j].visible = _chosen[i] == Rule.MEASURES[j]


func _commit() -> void:
	if not visible or _waiting: return
	for op: Dictionary in _options:
		if op.han == _chosen[0] and op.lie == _chosen[1]:
			_waiting = true
			submitted.emit(String(op.id), request, revision)
			return


func _describe(group: int) -> void:
	if not visible or _waiting: return
	if _show_help == null:
		_show_help = PropTip.new()
		add_child(_show_help)
		_show_help.name = "SourceZhenFengPropTip"
		_show_help.z_index = 75
	var spell_id := 1350 + group
	_show_help.open_text(Texts.DESCRIPTIONS.get(spell_id, ""), get_local_mouse_position(), size)


static func _tex(path: String) -> Texture2D:
	return Assets.get_local(path) as Texture2D


static func _patch(parent: Control, texture: Texture2D, pos: Vector2, extent: Vector2, caps: Array = []) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = texture
	n.mouse_filter = MOUSE_FILTER_IGNORE
	if texture != null:
		var minimum := texture.get_size() / 3
		for i in 4: n.set_patch_margin(i, int(caps[i]) if not caps.is_empty() else roundi(minimum.x if i % 2 == 0 else minimum.y))
	Art.mount(parent, n, pos, extent)
	return n
