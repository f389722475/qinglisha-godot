extends Control
## LobbyScene:6070 -> SgsApp:8714 -> ChatMainView. Local chrome, not a transport.
const ART := "lobby/chat/"
const WIDTH := 735.0 # ChatMainView:244
const BODY_WIDTH := 683.0 # ChatLobbyView:14
const BODY_TOP := 93.0 # ChatMainView:347
const BODY_TRIM := 156.0 # ChatLobbyView:14
const SLIDE_TIME := 0.30 # ChatMainView:322
const CLOSE_DELAY := 0.20 # ChatMainView:331
const SCRIM_ALPHA := 180.0/255.0 # ChatMainView:14
const TAB_POS := [140.0, WIDTH/3.0+125.0, WIDTH*2.0/3.0+105.0] # :266,276,286
const TAB_NAME := ["大厅", "公会", "私聊"]
const TAB_ART := ["lobby", "union", "screct"]
const EMPTY := [
	"离线模式未连接大厅频道。\n不会接收或发送消息。",
	"当前未连接公会服务。\n没有可读取的公会资料或消息。",
	"当前未连接好友服务。\n没有可读取的私聊会话。",
]

var _area: Rect2
var _reveal := 0.0
var _slide: Tween
var _ready_to_close := false
var _selected := 0
var _drawer: Control
var _back: NinePatchRect
var _paper: NinePatchRect
var _bar: TextureRect
var _compose: Control
var _empty: Label
var _footer: Label
var _tabs: Array[Button] = []
var _selections: Array[NinePatchRect] = []


func build(app: Control, shade: ColorRect, dismiss: Callable) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_decorate_scrim(shade,dismiss)
	_drawer = Control.new()
	_drawer.name = "HallChatDrawer"
	_drawer.mouse_filter = MOUSE_FILTER_STOP
	add_child(_drawer)
	_drawer.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_drawer.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_back = _patch(app,_drawer,"public-dialog-bg.png",100)
	_paper = _patch(app,_drawer,"fchat_friend_chat_bg.png",3)
	_empty = app._label(_paper,"",23,Vector2.ZERO,Vector2(610,74))
	_empty.name = "HallChatEmpty"
	_empty.add_theme_constant_override("outline_size",0)
	_empty.add_theme_color_override("font_color",Color("#e2d4b4"))
	_compose = Control.new()
	_compose.name = "HallChatComposer"
	_compose.mouse_filter = MOUSE_FILTER_IGNORE
	_paper.add_child(_compose)
	_bar = app._tex(_compose,ART+"fchat_zhezhao.png",Vector2(338.5,27.5),Vector2(677,55))
	_edit(app)
	for i in TAB_NAME.size():
		var tab: Button = app._hit(_drawer,"HallChatTab"+TAB_ART[i].capitalize(),TAB_NAME[i],
			Vector2(TAB_POS[i],62),Vector2(228.66667,62),select.bind(i),"MidButton",false)
		_tabs.append(tab)
		var indicator := _patch(app,tab,"fchat_tab_bg_select.png",8)
		indicator.size = tab.size
		_selections.append(indicator)
		app._tex(tab,ART+"fchat_label_"+TAB_ART[i]+".png",tab.size/2,Vector2(69,31) if i==1 else Vector2(67,30))
	_footer = app._label(_drawer,"适度游戏益脑，过度游戏伤身，请合理安排游戏时间",24,Vector2.ZERO,Vector2(690,34))
	_footer.add_theme_constant_override("outline_size",0)
	_footer.add_theme_color_override("font_color",Color("#8f6f3f"))
	select(0)
	_slide = create_tween()
	_slide.tween_method(_set_reveal,0.0,1.0,SLIDE_TIME)
	_slide.tween_callback(_enable_controls)
	_slide.tween_interval(CLOSE_DELAY)
	_slide.tween_callback(func()->void: _ready_to_close = true)


func _edit(app: Control) -> void:
	# Keep source chrome visible, but never start an editor/emoji flow without a channel.
	var edit := LineEdit.new()
	edit.name = "HallChatInput"
	edit.accessibility_name = "聊天输入（离线不可用）"
	edit.editable = false
	edit.focus_mode = FOCUS_NONE
	edit.mouse_filter = MOUSE_FILTER_IGNORE
	edit.context_menu_enabled = false
	edit.placeholder_text = "离线不可输入"
	edit.add_theme_font_override("font",load(app.FONT))
	edit.add_theme_font_size_override("font_size",24)
	edit.add_theme_color_override("font_placeholder_color",Color("#d5c29c"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0,0,0,70.0/255.0)
	box.content_margin_left = 45
	edit.add_theme_stylebox_override("read_only",box)
	_compose.add_child(edit)
	edit.position = Vector2(6,5)
	edit.size = Vector2(385,46)
	app._tex(_compose,ART+"fchat_keboard_icon.png",Vector2(25,28),Vector2(34,21))
	var emoji: Button = app._image_button(_compose,"HallChatEmoji","表情（离线不可用）",ART+"fchat_emotional.png",
		Vector2(426.5,27.5),Vector2(53,53),func()->void: pass)
	var send: Button = app._image_button(_compose,"HallChatSend","发送（离线不可用）",ART+"fchat_btn_send.png",
		Vector2(573,27.5),Vector2(216,62),func()->void: pass,"发  送")
	for b: Button in [emoji,send]:
		b.disabled = true
		b.focus_mode = FOCUS_NONE
		b.modulate = Color(0.62,0.58,0.53)


func _decorate_scrim(shade: ColorRect, dismiss: Callable) -> void:
	shade.color = Color(0,0,0,SCRIM_ALPHA)
	shade.gui_input.connect(func(event: InputEvent)->void:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			shade.accept_event()
			if _ready_to_close: dismiss.call())


func _patch(app: Control, parent: Control, file: String, margin: int) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = load(app.BASE+ART+file)
	n.patch_margin_left = margin
	n.patch_margin_right = margin
	n.patch_margin_top = margin
	n.patch_margin_bottom = n.patch_margin_top
	n.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n


func relayout(area: Rect2) -> void:
	_area = area
	_drawer.size = Vector2(WIDTH,area.size.y)
	_back.size = _drawer.size
	var h := area.size.y-BODY_TRIM
	_paper.position = Vector2((WIDTH-BODY_WIDTH)*0.5+2.0,BODY_TOP) # ChatMainView:353
	_paper.size = Vector2(BODY_WIDTH,h)
	_empty.position = (_paper.size-_empty.size)*0.5-Vector2(0,20)
	_compose.position = Vector2(3,h-55)
	_footer.position = Vector2((WIDTH-_footer.size.x)*0.5,area.size.y-51)
	_set_reveal(_reveal)


func select(index: int) -> void:
	_selected = index
	for i in _tabs.size():
		_selections[i].visible = i==index
		_tabs[i].accessibility_description = "当前页签" if i==index else ""
	_empty.text = EMPTY[index]
	# The private conversation list has no lobby composer until a peer exists.
	_compose.visible = index!=2


func _set_reveal(value: float) -> void:
	_reveal = value
	_drawer.position = _area.position+Vector2(lerpf(-WIDTH,0.0,value),0)


func _enable_controls() -> void:
	_drawer.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	_drawer.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	_tabs[_selected].grab_focus()
