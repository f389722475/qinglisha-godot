extends Control
## The installed PC picture-and-text guide, mounted above (not instead of) its room.
signal dismissed

const OLD_ART := "activity_hulao/"
const ART := "activity_hulao_front/"
const NEXT_SIZE := Vector2(216,62)
const GUIDE_PICTURES := ["hulaoguan_yindao_img_03.png","hulaoguan_yindao_img_04.png"]
# Only HulaoCfg 2026101601 guide.items, with a separate local/offline disclaimer.
const RULES := [
	"【模式介绍】\n玩家和两名前锋队友组成“联合军”阵营，共同挑战强大的敌人“吕布”",
	"【模式介绍】\n每局牌局会随机从吕布的4个形态中选择一位作为对手",
]

var step := 0
var _shade: ColorRect
var _title: TextureRect
var _rule: Label
var _picture: TextureRect
var _next_button: Button
var _next_label: Label
var _previous: Button
var _scope: Label
var _content: Control
var _app
var _blank_started := false

func setup(host) -> void:
	_app = host
	# HulaoGuideDlg L54–58/L245–259: full-screen 75% black swallow layer.
	mouse_filter = MOUSE_FILTER_STOP
	_shade = ColorRect.new()
	_shade.name = "GuideShade"
	_shade.color = Color(0,0,0,0.75)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_shade)
	_content = Control.new()
	_content.name = "GuideContent"
	_content.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_content)
	_title = _app._tex(_content,OLD_ART+"img_hlg_title_02.png",Vector2.ZERO,Vector2(464,99))
	_title.name = "GuideTitle"
	var heading: Label = _app._label(_title,"虎牢关玩法介绍",32,Vector2(232,51.5),Vector2(464,99))
	_style(heading,"#ffeac9","#6f2d06",2,-5)
	_rule = _app._label(_content,"",26,Vector2.ZERO,Vector2(600,0))
	_rule.name = "GuideRule"
	_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rule.add_theme_constant_override("line_spacing",0)
	_style(_rule,"#f9d794","#000000",0)
	_picture = _app._tex(_content,OLD_ART+GUIDE_PICTURES[0],Vector2.ZERO,Vector2(760,440))
	_picture.name = "GuidePicture"
	_next_button = _app._image_button(_content,"HulaoGuideNext","继续",ART+"pub_btn_common2.png",
		Vector2.ZERO,NEXT_SIZE,_advance,"","TinyButton")
	_next_label = _app._label(_next_button,"继续",34,NEXT_SIZE/2,NEXT_SIZE)
	_next_label.name = "GuideNextText"
	_style(_next_label,"#f5ffdf","#656d4a",3,-7)
	_previous = _app._hit(_content,"HulaoGuidePrevious","上一步",Vector2.ZERO,Vector2.ZERO,
		_previous_step,"TinyButton",false)
	var link: Label = _app._label(_previous,"上一步",24,Vector2.ZERO,Vector2.ZERO)
	_style(link,"#e4c28c","#32271f",2,-3)
	var link_size := link.get_minimum_size()
	_previous.size = link_size+Vector2(30,30)
	link.position = Vector2(15,15)
	link.size = link_size
	var underline := ColorRect.new()
	underline.name = "GuideUnderline"
	underline.color = Color("#e4c28c")
	underline.mouse_filter = MOUSE_FILTER_IGNORE
	underline.position = link.position+Vector2(0,link_size.y-3)
	underline.size = Vector2(link_size.x,2)
	_previous.add_child(underline)
	_previous.button_down.connect(func()->void: _previous.modulate = Color(1.25,1.25,1.25))
	_previous.button_up.connect(func()->void: _previous.modulate = Color.WHITE)
	_scope = _app._label(self,"原版已结束活动图示 · 本地演练不含吕布形态切换",19,Vector2.ZERO,Vector2(800,28))
	_scope.name = "GuideLocalScope"
	_update_step()

func _style(label: Label, color: String, outline: String, edge: int, glyph_spacing := 0) -> void:
	label.add_theme_color_override("font_color",Color(color))
	label.add_theme_color_override("font_outline_color",Color(outline))
	label.add_theme_constant_override("outline_size",edge)
	if glyph_spacing:
		var font := FontVariation.new()
		font.base_font = label.get_theme_font("font")
		font.spacing_glyph = glyph_spacing
		label.add_theme_font_override("font",font)

func fit(area: Rect2) -> void:
	position = area.position
	size = area.size
	_shade.size = size
	_layout_content()

func _layout_content() -> void:
	# HulaoGuideDlg L141–164 measures wrapped rule height, then centers the full
	# contiguous title/rule/picture/button stack, with no stretched source frames.
	_rule.size = Vector2(minf(_picture.size.x-50.0,600.0),0)
	var rule_height := _rule.get_minimum_size().y
	_rule.size.y = rule_height
	var h := _title.size.y + rule_height + _picture.size.y + NEXT_SIZE.y
	_content.position = Vector2(size.x/2.0,(size.y-h)/2.0)
	_title.position = Vector2(-_title.size.x/2.0,0)
	_rule.position = Vector2(-_rule.size.x/2.0,_title.size.y)
	_picture.position = Vector2(-_picture.size.x/2.0,_rule.position.y+rule_height)
	_next_button.position = Vector2(-NEXT_SIZE.x/2.0,_picture.position.y+_picture.size.y)
	# L167–187 bases the underlined link on measured glyphs, 180 to the left
	# of the main button, with original extra touch area of 15 on each side.
	_previous.position = Vector2(_next_button.position.x-180.0-_previous.size.x+15.0,
		_next_button.position.y+(NEXT_SIZE.y-_previous.size.y)/2.0)
	_scope.position = Vector2((size.x-_scope.size.x)/2.0,minf(size.y-_scope.size.y, _content.position.y+h+9.0))

func _update_step() -> void:
	_rule.text = RULES[step]
	_picture.texture = load(_app.BASE+OLD_ART+GUIDE_PICTURES[step]) as Texture2D
	_next_label.text = "知道了" if step==RULES.size()-1 else "继续"
	_next_button.accessibility_name = _next_label.text
	_previous.visible = step>0
	_layout_content()

func _advance() -> void:
	if step==RULES.size()-1:
		dismissed.emit()
	else:
		step += 1
		_update_step()

func _previous_step() -> void:
	if step>0:
		step -= 1
		_update_step()
		if not _previous.visible: _next_button.grab_focus()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():return
	var pointer := event as InputEventMouseButton
	if not pointer or pointer.button_index!=MOUSE_BUTTON_LEFT:return
	if pointer.pressed:
		_blank_started = not _on_content(pointer.position)
	elif _blank_started:
		_blank_started = false
		# Began on blank consumes the corresponding release even over a button.
		# Began on content does not turn into a dismiss on drag-out (L249–254).
		get_viewport().set_input_as_handled()
		if not pointer.canceled: dismissed.emit()

func _on_content(where: Vector2) -> bool:
	for child: Control in [_title,_rule,_picture,_next_button,_previous]:
		if child.is_visible_in_tree() and Rect2(Vector2.ZERO,child.size).has_point(
				child.get_global_transform_with_canvas().affine_inverse()*where):return true
	return false
