extends Control
## BrawlScene (historical ActivityView 3012, mode 68/5). Account-dependent controls are not simulated.
const ART := "activity_midautumn/"
const Prefs := preload("res://application/client_preferences.gd")
const READY_SECONDS := 0.20
const PLATE := Vector2(1200,600)
var _host: Control
var _card: NinePatchRect
var _buttons: Control
var _start: Button
var _help_button: Button
var _help: Control
var _shade: ColorRect
var _help_box: Control
var _enter: Tween
var _area: Rect2


static func available(base: String) -> bool:
	for file in ["activity_mode_pic21.png","activity_mode_pic_title15.png","lobby_activityname15.png",
			"table_activity_bg21.png","pub_inner_bg.png","mode_sec_ttl_bg2.png","pub_btn_qmark.png","lobby_battle_one.png"]:
		if not ResourceLoader.exists(base+ART+file,"Texture2D"): return false
	return true


func setup(host: Control, start: Callable, animate: bool) -> void:
	_host = host
	mouse_filter = MOUSE_FILTER_IGNORE
	_card = _plate(self,ART+"pub_inner_bg.png",PLATE,Vector2(50,36))
	_card.name = "BrawlRoomFrame"
	# BrawlScene L305–325: preserve the cropped 560-high left backdrop inside a 1200x600 plate.
	host._tex(_card,ART+"table_activity_bg21.png",Vector2(50+450.0*560/554,300),Vector2(900.0*560/554,560)).name = "BrawlModeBackground"
	var title: TextureRect = host._tex(_card,ART+"mode_sec_ttl_bg2.png",Vector2(282.5,76.5),Vector2(425,83))
	host._tex(title,ART+"lobby_activityname15.png",Vector2(144,40),Vector2(230,80))
	var label: Label = host._label(title,"· 中秋",27,Vector2(290,41),Vector2(114,48))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_help_button = host._image_button(title,"MidautumnHelp","查看本地中秋演练说明",ART+"pub_btn_qmark.png",
		Vector2(377,41),Vector2(54,48),_show_help,"","TinyButton")
	_buttons = Control.new()
	_buttons.mouse_filter = MOUSE_FILTER_IGNORE
	_card.add_child(_buttons)
	# The original one-player button sits in the right 293x332 group.
	_start = host._image_button(_buttons,"MidautumnStart","开始本地幻化中秋卡牌演练",ART+"lobby_battle_one.png",
		Vector2(1045,386),Vector2(302,159),start,"","MidButton")
	_start.tooltip_text = "直接开始本机八席卡牌演练，其他席位由本机 AI 接手。"
	host._label(_buttons,"本地八席卡牌演练",24,Vector2(1045,476),Vector2(290,45))
	host._label(_buttons,"历史活动 · 不连接原服",18,Vector2(1045,513),Vector2(278,33))
	Prefs.live().motion_changed.connect(_sync_motion)
	if animate and Prefs.live().motion=="full":
		_buttons.modulate.a = 0.0
		_start.disabled = true
		_enter = create_tween()
		_enter.tween_property(_buttons,"modulate:a",1.0,READY_SECONDS)
		_enter.finished.connect(_finish)


func fit(area: Rect2) -> void:
	_area = area
	_card.position = area.get_center()-PLATE/2
	if is_instance_valid(_help):
		_shade.position = area.position
		_shade.size = area.size
		_help_box.position = area.get_center()-_help_box.size/2


func _sync_motion() -> void:
	if _enter and Prefs.live().motion!="full":
		_enter.kill()
		_finish()


func _finish() -> void:
	_enter = null
	_buttons.modulate.a = 1.0
	_start.disabled = is_instance_valid(_help)


func _plate(parent: Control, file: String, extent: Vector2, margins: Vector2) -> NinePatchRect:
	var panel := NinePatchRect.new()
	panel.texture = load(_host.BASE+file) as Texture2D
	panel.patch_margin_left = int(margins.x)
	panel.patch_margin_right = int(margins.x)
	panel.patch_margin_top = int(margins.y)
	panel.patch_margin_bottom = int(margins.y)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	panel.size = extent
	return panel


func _show_help() -> void:
	if is_instance_valid(_help):return
	_card.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_card.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_help = Control.new()
	_help.name = "MidautumnLocalHelp"
	_help.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_help)
	_shade = ColorRect.new()
	_shade.color = Color(0,0,0,0.55)
	_help.add_child(_shade)
	_help_box = _plate(_help,"lobby/person_info/public_base1_frm.png",Vector2(685,375),Vector2(127,110))
	var title: Label = _host._label(_help_box,"幻化中秋 · 本地演练",30,Vector2(342.5,73),Vector2(610,56))
	title.add_theme_color_override("font_color",Color("#49331e"))
	title.add_theme_constant_override("outline_size",0)
	var text := RichTextLabel.new()
	text.name = "MidautumnHelpText"
	text.add_theme_font_override("normal_font",load(_host.FONT))
	text.add_theme_font_size_override("normal_font_size",21)
	text.add_theme_color_override("default_color",Color("#503a24"))
	text.add_theme_constant_override("line_separation",6)
	text.text = "八席使用本机中秋牌组；其他席位由本机 AI 操作。\n月桂酒可得月饼；吴刚入场后可交付玉兔或附体。\n不连接原服，不提供在线匹配、组队、任务或奖励。"
	text.scroll_active = false
	text.mouse_filter = MOUSE_FILTER_IGNORE
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.position = Vector2(92,104)
	text.size = Vector2(501,179)
	_help_box.add_child(text)
	var close: Button = _host._image_button(_help_box,"MidautumnHelpClose","返回幻化中秋房间",
		"lobby/person_info/public-btn7-bg.png",Vector2(342.5,313),Vector2(154,52),close_help,"知道了","TinyButton")
	fit(_area)
	close.grab_focus()


func close_help() -> bool:
	if not is_instance_valid(_help):return false
	remove_child(_help)
	_help.queue_free()
	_help = null
	_card.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	_card.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	_help_button.grab_focus()
	return true
