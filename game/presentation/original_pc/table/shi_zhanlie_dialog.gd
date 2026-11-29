extends Control
## UIZhanLieDlg, not a sequence of one-button-per-command choice rows.
signal submitted(option: String, request: int, revision: int)

const Rule := preload("res://rules/pc_native_shi_attack_rules.gd")
const Art := preload("res://presentation/original_pc/table/portrait_art.gd")
const Chrome := preload("res://presentation/original_pc/table/shi_zhenfeng_dialog.gd")
const Hud := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const Played := preload("res://presentation/original_pc/table/played_stack.gd")

const CAPTIONS := ["目标+1", "伤害+1", "需额外弃置一张牌响应", "结算结束后摸%d张牌"]
const TITLE_ROOT := "original_pc/shi_taishici/dialog/"
const CONTENT_Y := 35.0
const CONTENT_H := 182.0 + 2.0 * 10 + 10.0
const HEIGHT := 435.0
const ITEM := Vector2(350, 72)
const BUTTON_Y := CONTENT_Y + CONTENT_H + 20.0
const CLOCK_Y := BUTTON_Y + 66.0
const SHA_VIRTUAL_ID := -1351 # View-only; never an option.card or zone member.

var _request := -1
var _revision := -1
var _limit := 0
var _waiting := false
var _selected: Array[int] = []
var _options: Array = []
var _confirm: Button
var _cancel: Button
var _band: NinePatchRect
var _title: TextureRect
var _clock: Clock
var _tip: RichTextLabel
var _buttons: Array[Button] = []
var _lights: Array[NinePatchRect] = []


class VirtualHand extends Played.PlayedCard:
	func setup(card: Dictionary, _allowed: bool, _picked: bool, _equipment_material := false,
			_read_only := false, _bright_preview := false) -> void:
		name = "Hand_%s" % card.id
		setup_virtual("sha", "战烈 · 虚拟杀")
		# GameActionLogic:739–752 passes unDeselect=true and selects the new tile immediately.
		set_interaction(false, true, false, true)


static func stage(d: Dictionary) -> String:
	return String(d.get("stage", "")) if d.get("effect") == Rule.LIE and d.has("zhanlie_form") else ""


static func option(d: Dictionary, action: String, value := -1, field := "target") -> Dictionary:
	for op: Dictionary in d.get("options", []):
		if op.action == action and (value < 0 or int(op.get(field, -1)) == value):
			return op
	return {}


func _ready() -> void:
	name = "SourceZhanLieDialog"
	z_index = 32
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_layout)
	hide()


func present(d: Dictionary, window: Dictionary, allowed: bool) -> void:
	if stage(d) != "zhan_enhance":
		_request = -1
		if _clock != null: _clock.bind_window({})
		hide()
		return
	if _band == null: _build()
	if _request != int(d.request_id) or _revision != int(d.revision):
		_request = int(d.request_id)
		_revision = int(d.revision)
		_options = d.options
		_limit = int(d.zhanlie_form.max_count)
		_selected.clear()
		_waiting = false
	visible = allowed
	_clock.bind_window(window if visible else {})
	_layout()
	_refresh()


func _build() -> void:
	_band = Chrome._patch(self, Chrome._tex(Chrome.TAG + "game_skill_tittle_bg.png"),
			Vector2.ZERO, Vector2(1334, HEIGHT), [659,72,674,52])
	_title = Art.pic(_band, Chrome._tex(TITLE_ROOT + "game_skill_tittle_1351.png"), Vector2.ZERO)
	for i in CAPTIONS.size():
		var b := Button.new()
		b.name = "ZhanLieEffect_%d" % (i + 1)
		b.text = CAPTIONS[i] if i != 3 else CAPTIONS[i] % Rule.ZHANLIE_DRAW
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.add_theme_font_override("font", Hud.FONT)
		b.add_theme_font_size_override("font_size", 30)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(key, Color8(36,31,20))
		for key in ["normal", "pressed", "hover", "focus", "disabled"]:
			b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		Art.mount(_band, b, Vector2.ZERO, ITEM)
		var plate := Chrome._patch(b, Chrome._tex(TITLE_ROOT + "game_item_txt_bg_long.png"), Vector2.ZERO, ITEM)
		plate.show_behind_parent = true
		var mask := Chrome._patch(b, Chrome._tex(TITLE_ROOT + "game_item_txt_bg_sel_light.png"),
				Vector2(-5, -2.5), ITEM + Vector2(10, 5))
		mask.name = "NativeSelectedLight"
		mask.hide()
		b.pressed.connect(_toggle.bind(i + 1))
		_buttons.append(b)
		_lights.append(mask)
	_confirm = Chrome.panel_action(true)
	_confirm.name = "ZhanLieConfirm"
	Art.mount(_band, _confirm, Vector2.ZERO, _confirm.custom_minimum_size)
	_confirm.pressed.connect(_submit.bind(false))
	_cancel = Chrome.panel_action(false)
	_cancel.name = "ZhanLieCancel"
	Art.mount(_band, _cancel, Vector2.ZERO, _cancel.custom_minimum_size)
	_cancel.pressed.connect(_submit.bind(true))
	_clock = Clock.new()
	_clock.scale.x = 0.8
	_band.add_child(_clock)
	_tip = RichTextLabel.new()
	_tip.mouse_filter = MOUSE_FILTER_IGNORE
	_tip.scroll_active = false
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip.add_theme_font_override("normal_font", Hud.FONT)
	_tip.add_theme_font_size_override("normal_font_size", 24)
	_tip.add_theme_color_override("default_color", Color8(221,187,78))
	_tip.add_text("请为此")
	_tip.push_color(Color("#8ffff6"))
	_tip.add_text("杀")
	_tip.pop()
	_tip.add_text("选择额外效果")
	_band.add_child(_tip)


func _layout() -> void:
	if _band == null or not visible: return
	var unit := minf(size.x / 1334.0, size.y / 750.0)
	if unit <= 0: return
	var width := size.x / unit
	var cx := width * 0.5
	_band.scale = Vector2.ONE * unit
	_band.size = Vector2(width, HEIGHT)
	_band.position = Vector2(0, (size.y - HEIGHT * unit) * 0.5)
	_title.position.x = cx - _title.size.x * 0.5
	var ordinal := 0
	for i in _buttons.size():
		var b := _buttons[i]
		var exists := _options.any(func(op: Dictionary) -> bool:
			return op.action == Rule.ZHANLIE_CONFIRM and op.effects.size() == 1 and int(op.effects[0]) == i + 1)
		b.visible = exists
		if not exists: continue
		# Native moves the content layer around its center before placing
		# 350×72 items at (-175,34), (195,34), (-175,-38), (195,-38).
		b.position = Vector2(cx - 175 + (ordinal % 2) * 370, CONTENT_Y + CONTENT_H * 0.5 - 4 + (ordinal >> 1) * 72) - ITEM * 0.5
		ordinal += 1
	_confirm.position = Vector2(cx, BUTTON_Y + 33) - _confirm.size * 0.5
	_cancel.position = Vector2(cx + 200, BUTTON_Y + 33) - _cancel.size * 0.5
	_clock.position = Vector2(cx - Clock.DESIGN.x * 0.4, CLOCK_Y)
	_tip.position = Vector2(0, CLOCK_Y + Clock.DESIGN.y)
	_tip.size = Vector2(width, 40)


func _toggle(index: int) -> void:
	if _waiting or not visible or _limit < 1 or not _buttons[index - 1].visible: return
	if _selected.has(index):
		_selected.erase(index)
	else:
		_selected.append(index)
		if _selected.size() > _limit:
			_selected.pop_front()
	_refresh()


func _refresh() -> void:
	for i in _lights.size():
		_lights[i].visible = _selected.has(i + 1)
	_confirm.disabled = _waiting or _selected.is_empty()
	_cancel.disabled = _waiting


func cancel() -> bool:
	if not visible: return false
	_submit(true)
	return true


func _submit(canceled: bool) -> void:
	if _waiting or not visible or (not canceled and _selected.is_empty()): return
	for op: Dictionary in _options:
		if (canceled and op.action == "pass") or (not canceled and op.action == Rule.ZHANLIE_CONFIRM and op.effects == _selected):
			_waiting = true
			_refresh()
			submitted.emit(op.id, _request, _revision)
			return
