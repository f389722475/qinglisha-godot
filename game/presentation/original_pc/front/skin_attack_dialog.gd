extends Control
## Local port of DynamicSkinSet. The native dialog is a skin-ID setting,
## independent of battle motion, shake, card resolution and remote seats.
signal attack_setting_changed
signal attack_setting_failed

const A := preload("res://presentation/original_pc/table/portrait_art.gd")
const Faces := preload("res://appearance/pc_skill_portraits.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ART := "res://assets/local/original_pc/skin_attack_settings/"
const ON := preload(ART + "checkbtn_selected.png")
const OFF := preload(ART + "checkbtn_unselected.png")
const ENTRY_ON := preload(ART + "char_skin_set_on.png")
const ENTRY_OFF := preload(ART + "char_skin_set_off.png")
const HIT := preload(ART + "pubui_null.png")
const ROW := preload("res://assets/local/original_pc/front/lobby/ui/publicui_setting_btn_bg.png")
const SPAN := Vector2(634, 298)
const CHECK_SCALE := 0.66
const ROW_AT := Vector2(55, 121)
const ROW_SPAN := Vector2(524, 56)
const COLOR_TEXT := Color8(74, 45, 34)
const TITLE := "动态皮肤攻击特效设置"
const TIP := "勾选后，牌局内此皮肤会显示动态皮肤攻击特效"

var _skin_id := ""
var _panel: Control
var _tick: TextureRect
var _toggle: TextureButton
var _outside_pressed := false


static func entry_icon(skin_id: String) -> Texture2D:
	return ENTRY_ON if Prefs.live().skin_attack_enabled(skin_id) else ENTRY_OFF


func install(parent: Control, hero: String, skin_id: String) -> bool:
	if is_inside_tree() or Faces.motion_for(hero, skin_id) == null:
		return false
	_skin_id = skin_id
	name = "PCDynamicSkinAttackDialog"
	mouse_filter = MOUSE_FILTER_STOP
	parent.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.name = "NativeAttackShade"
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.color = Color(0, 0, 0, 0.55)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_panel = Control.new()
	_panel.name = "NativeAttackSettingsFrame"
	_panel.mouse_filter = MOUSE_FILTER_STOP
	A.mount(self, _panel, (size - SPAN) * 0.5, SPAN)
	A.nine(_panel, "public-dialog-bg", Vector2.ZERO, SPAN)
	resized.connect(func() -> void: _panel.position = (size - SPAN) * 0.5)
	var row := NinePatchRect.new()
	row.texture = ROW
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var cap := ROW.get_size() / 3.0
	row.patch_margin_left = roundi(cap.x)
	row.patch_margin_right = roundi(cap.x)
	row.patch_margin_top = roundi(cap.y)
	row.patch_margin_bottom = roundi(cap.y)
	A.mount(_panel, row, ROW_AT, ROW_SPAN)
	var title := _label(TITLE, Vector2(0, 52), Vector2(SPAN.x, 44), 30, COLOR_TEXT)
	title.name = "NativeAttackTitle"
	var label := _label("局内攻击特效", ROW_AT + Vector2(51, 0), Vector2(225, 56), 24, Color8(215, 192, 156))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var desc := _label(TIP, Vector2(0, 208), Vector2(SPAN.x, 40), 22, COLOR_TEXT)
	var font := FontVariation.new()
	font.base_font = A.HUD.FONT
	font.spacing_glyph = -2
	desc.add_theme_font_override(&"font", font)

	var box := ON.get_size() * CHECK_SCALE
	var end_at := ROW_AT + Vector2(ROW_SPAN.x - 80.0, ROW_SPAN.y * 0.5)
	_tick = A.pic(_panel, ON, end_at - Vector2(box.x, box.y * 0.5), box)
	_tick.name = "NativeAttackCheckmark"
	var hit_size := box + Vector2(30, 30)
	_toggle = A.hit(_panel, "DynamicSkinAttackToggle", "局内攻击特效", HIT,
			end_at - Vector2(hit_size.x, hit_size.y * 0.5), hit_size)
	_toggle.pressed.connect(_pick)
	get_viewport().gui_release_focus()
	_sync()
	return true


func _label(value: String, at: Vector2, span: Vector2, pt: int, ink: Color) -> Label:
	var n := A.label(_panel, value, at, span, pt, ink)
	n.add_theme_constant_override("outline_size", 0)
	return n


func _sync() -> void:
	var checked: bool = Prefs.live().skin_attack_enabled(_skin_id)
	_tick.texture = ON if checked else OFF
	_toggle.accessibility_name = "局内攻击特效，" + ("已开启" if checked else "已关闭")


func _pick() -> void:
	var prefs := Prefs.live()
	if prefs.choose_skin_attack(_skin_id, not prefs.skin_attack_enabled(_skin_id)):
		_sync()
		attack_setting_changed.emit()
	else:
		attack_setting_failed.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_outside_pressed = true
		elif _outside_pressed:
			_outside_pressed = false
			queue_free()
		accept_event()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _toggle == null:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
	elif event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_focus_prev"):
		_toggle.grab_focus()
		get_viewport().set_input_as_handled()
