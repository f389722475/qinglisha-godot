extends Control
## The hotfix's SkillDescTip, attached to the touched skill, never an always-on board caption.
const ROOT := "res://assets/local/original_pc/skill_input/"
const FONT := preload("res://assets/local/original_pc/player/wenq.ttf")
const WIDTH := 441.0
const PADDING := 24.0
const GAP := 10.0
const INK := Color("#f8e0b5")
var panel := NinePatchRect.new()
var icon := TextureRect.new()
var strip := TextureRect.new()
var title := Label.new()
var scroll := ScrollContainer.new()
var description := Label.new()
var anchor_button: Control
var _dismiss_press := false

func _init() -> void:
	hide()
	z_index = 110
	mouse_filter = Control.MOUSE_FILTER_STOP
	panel.texture = preload(ROOT + "pubui_tip.9.png")
	# Cocos Scale9Sprite without an explicit capInset uses the centre third.
	for side in [SIDE_LEFT,SIDE_RIGHT]: panel.set_patch_margin(side, roundi(panel.texture.get_width()/3.0))
	for side in [SIDE_TOP,SIDE_BOTTOM]: panel.set_patch_margin(side, roundi(panel.texture.get_height()/3.0))
	add_child(panel)
	panel.add_child(strip)
	panel.add_child(icon)
	panel.add_child(title)
	panel.add_child(scroll)
	scroll.add_child(description)
	strip.texture = preload(ROOT + "chr_detail_skill_name_bg.png")
	for child in [panel,strip,icon,title,description]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label in [title, description]:
		label.add_theme_font_override(&"font", FONT)
		label.add_theme_color_override(&"font_color", INK)
	title.add_theme_font_size_override(&"font_size", 30)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description.add_theme_font_size_override(&"font_size", 26)
	description.add_theme_constant_override(&"line_spacing", 4)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.x = WIDTH - PADDING * 2
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS

func show_at(button: Control, name_text: String, body: String, active: bool) -> void:
	anchor_button = button
	title.text = name_text
	description.text = body
	icon.texture = preload(ROOT + "sp_zhu.png") if active else preload(ROOT + "sp_bei.png")
	accessibility_name = name_text + "：" + body
	_dismiss_press = false
	scroll.scroll_vertical = 0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show()
	reanchor()

func reanchor() -> void:
	if not is_instance_valid(anchor_button) or not anchor_button.is_visible_in_tree():
		hide()
		return
	var b := anchor_button
	var box := get_global_transform().affine_inverse() * b.get_global_rect()
	# SkillDescTip is attached to the table's full-screen layer, NOT scaled with the rail button.
	var factor := minf(size.x/1334.0,size.y/750.0)
	if factor <= 0: return
	var head_h := maxf(36, icon.texture.get_height())
	var inner_w := WIDTH - 2 * PADDING
	var body_h := FONT.get_multiline_string_size(description.text,HORIZONTAL_ALIGNMENT_LEFT,inner_w,26).y
	description.size.x = inner_w
	body_h = maxf(body_h, description.get_minimum_size().y)
	var ph := minf(2*PADDING+head_h+GAP+body_h+10, size.y/factor-40)
	var top := PADDING + head_h + GAP
	panel.size = Vector2(WIDTH,ph)
	panel.scale = Vector2.ONE * factor
	var span := panel.size*factor
	var off := 10 * factor
	var y := box.position.y - span.y - off
	if y < off: y = box.end.y + off
	panel.position = Vector2(clampf(box.get_center().x-span.x/2,off,maxf(off,size.x-span.x-off)),clampf(y,off,maxf(off,size.y-span.y-off)))
	var mid := PADDING + head_h/2
	var start := PADDING + icon.texture.get_width() + 2
	icon.position = Vector2(PADDING,mid-icon.texture.get_height()/2.0)
	strip.position = Vector2(start-10, mid-strip.texture.get_height()/2.0)
	title.position = Vector2(start+6, PADDING)
	title.size = Vector2(WIDTH-PADDING-title.position.x,head_h)
	scroll.position = Vector2(PADDING,top)
	scroll.size = Vector2(inner_w,maxf(1,ph-top-PADDING))
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS if body_h > scroll.size.y else Control.MOUSE_FILTER_IGNORE

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		var outside := not panel.get_global_rect().has_point(get_global_mouse_position())
		if event.pressed: _dismiss_press = outside
		elif outside and _dismiss_press: hide()
		accept_event()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()
