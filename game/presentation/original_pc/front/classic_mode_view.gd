extends Control
## Native ModeDetailView, with a local route whitelist independent of retail availability.
signal back_requested
signal play_requested(route: String)
signal selection_changed(entry_type: int, section_key: String)
signal cue_requested(cue: String)

const SanJun := preload("res://content/pc_event_cards.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ART := "res://assets/local/original_pc/classic/"
const BRIGHTNESS := preload("res://presentation/original_pc/brightness_filter.gdshader")
const TONE := preload("res://presentation/original_pc/corner_tone.gdshader")
const Info := preload("res://presentation/original_pc/front/classic_info.gd")
const Book := preload("res://presentation/original_pc/landlord/room_book_view.gd")
const FONT := "res://assets/local/original_pc/player/wenq.ttf"
const DESIGN := Vector2(1334, 750)
# ModeDetailView L10, L474–481, converted from the Cocos y-up center.
const FRAME := Rect2(Vector2(112.5, 60), Vector2(1109, 580))
const TITLE := Vector2(262.5, 125)
const SECTION_TITLE := Vector2(557.5, 125)
const START_CENTER := Vector2(1071.5, 350)
const START_SIZE := Vector2(288, 336)
const IDENTITY := 2
const COUNTRY := 14
const FREE := 5
const HIGHNESS := 6
const ENTRY_ORDER := [IDENTITY, COUNTRY, FREE, HIGHNESS]
const ENTRY_NAMES := {IDENTITY:"身份场", COUNTRY:"国战场", FREE:"自由场", HIGHNESS:"至尊场"}
# Source names/ids/pictures from ModeViews, rule IDs checked in ModeCfg, not a retail
# entitlement or server-room list. A local route is explicitly marked; 47/4 and 47/10
# stay separate from the existing local country picker (different practice rulesets).
const SECTIONS := {
	IDENTITY:[
		{"key":"standard5", "name":"5人标准", "mode":5, "section":4, "rule":1, "pic":2},
		{"key":"army5", "name":"5人军争", "mode":16, "section":4, "rule":1, "pic":2},
		{"key":"army8", "name":"8人军争", "mode":15, "section":4, "rule":54, "pic":16, "local":"army8"},
	],
	COUNTRY:[
		{"key":"country_standard", "name":"国战标准", "mode":47, "section":10, "rule":59, "pic":5},
		{"key":"country_advanced", "name":"国战进阶", "mode":47, "section":4, "rule":12, "pic":20},
		{"key":"country_local", "name":"本地国战", "pic":5, "local":"country"},
	],
	FREE:[
		{"key":"team2", "name":"团战2V2", "mode":33, "section":3, "pic":5},
		{"key":"team3", "name":"团战3V3", "mode":63, "section":5, "pic":5},
		{"key":"army_free", "name":"军争自由", "mode":15, "section":3, "pic":17},
		{"key":"country_free", "name":"国战自由", "mode":47, "section":3, "pic":9},
	],
	HIGHNESS:[
		{"key":"duel_high", "name":"1V1至尊", "mode":30, "section":4, "pic":6, "local":Supreme.ID},
		{"key":"command", "name":"统率三军·元狩", "mode":67, "section":3, "pic":1, "local":SanJun.YUANSHOU_MODE},
		{"key":"country_high", "name":"国战至尊", "mode":47, "section":6, "pic":14},
		{"key":"army_high", "name":"军争至尊", "mode":15, "section":6, "pic":6},
	],
}
const DEFAULTS := {IDENTITY:"army8", COUNTRY:"country_local", FREE:"army_free", HIGHNESS:"army_high"}

var active_entry := IDENTITY
var selected_key := ""
var _choices: Dictionary = {}
var _tabs: Dictionary[int, TextureRect] = {}
var _tab_text: Dictionary[int, Label] = {}
var _outer: TextureRect
var _inner: NinePatchRect
var _enter: Tween
var _title_mount: Control
var _title_echo: Control
var _title_fade: Tween
var _section_targets: Dictionary[Button, Vector2] = {}
var _mode_art: TextureRect
var _mode_title: TextureRect
var _section_name: Label
var _bitmap_name: Control
var _back_frame: TextureRect
var _back_hit: Button
var _mode_info: Dictionary
var _info_panel: Control
var _info_scroll: ScrollContainer
var _info_text: RichTextLabel
var _info_icons := 0
var _info_drag := false
var _info_drag_origin := 0.0
var _info_drag_value := 0
var _help_button: Button
var _book: Book
var _section_column: Control
var _room_actions: Control
var _start: Button
var _base_start: Control
var _press_start: TextureRect
var _animated_start: Node2D
var _idle: AnimationPlayer
var _creation_art: Node2D
var _creation: AnimationPlayer
var _start_available := false
var _start_gray: ShaderMaterial
var _start_armed := false
var _start_press_id := 0
var _title_metrics: Dictionary = {}
var _title_atlas: Texture2D
var _animate := true
var _last_tab_at := -1000
var _visible_area := Rect2(Vector2.ZERO,DESIGN)

func setup(entry: int, saved: Dictionary, animate: bool, host: Control) -> void:
	size=DESIGN
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	_animate=animate
	_choices=saved.duplicate()
	_title_atlas=_asset("modeTtl_0.png")
	_title_metrics=load(ART+"mode_title_metrics.tres").get_meta("glyphs")
	_outer=_texture(self,"lobby_bg.jpg",Rect2(Vector2.ZERO,DESIGN),"ModeOuter")
	_outer.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_inner=NinePatchRect.new()
	_inner.name="ModeInner"
	_inner.texture=_asset("pub_inner_bg.png")
	_inner.position=FRAME.position
	_inner.size=FRAME.size
	_inner.patch_margin_left=30
	_inner.patch_margin_right=30
	_inner.patch_margin_top=28
	_inner.patch_margin_bottom=28
	_inner.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_inner)
	_inner.pivot_offset=FRAME.size/2
	_mode_art=_texture(self,"modebg2.png",FRAME.grow(-17),"ModeBackdrop")
	_mode_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_adopt(_mode_art)
	_adopt(_center_art(self,"mode_ttl_bg.png",TITLE))
	_mode_title=_center_art(self,"mode_ttl2.png",TITLE)
	_adopt(_mode_title)
	var section_plate:=_center_art(self,"mode_sec_ttl_bg.png",SECTION_TITLE)
	_adopt(section_plate)
	_section_name=_label(self,"",30,Rect2(SECTION_TITLE-Vector2(144,30),Vector2(288,60)))
	_bitmap_name=Control.new()
	_bitmap_name.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_inner.add_child(_bitmap_name)
	_bitmap_name.position=-FRAME.position
	_adopt(_section_name)
	var mark := _asset("pub_btn_qmark.png").get_size()
	var mark_at := SECTION_TITLE+Vector2(section_plate.size.x/2-mark.x/2-75,0)
	_help_button=_hit(self,"ModeHelp","玩法说明",Rect2(mark_at-mark/2,mark),_open_help)
	var help_face := _texture(_help_button,"pub_btn_qmark.png",Rect2(Vector2.ZERO,mark))
	var help_tone := ShaderMaterial.new()
	help_tone.shader=BRIGHTNESS
	_help_button.draw.connect(func() -> void:
		var tone := help_tone if _help_button.get_draw_mode() in [Button.DRAW_PRESSED,Button.DRAW_HOVER_PRESSED] else null
		if help_face.material!=tone: help_face.material=tone)
	_adopt(_help_button)
	_title_mount=Control.new()
	_title_mount.name="SectionTitle"
	_title_mount.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_inner.add_child(_title_mount)
	_title_mount.position=SECTION_TITLE-FRAME.position
	for paint: Control in [section_plate,_bitmap_name,_section_name,_help_button]:
		var offset:=paint.position-_title_mount.position
		paint.reparent(_title_mount,false)
		paint.position=offset
	# Retail createBackButton / createOptButton (Utils L1994–2044).
	_back_frame=_texture(self,"pub_corner_bg.png",Rect2(0,0,214,134),"ModeBackCorner")
	_back_frame.flip_v=true
	_back_hit=_hit(self,"ModeBack","返回大厅",Rect2(0,0,84,88),_back)
	_center_art(_back_hit,"pubbtn_back.png",Vector2(42,44))
	_back_hit.button_down.connect(func() -> void: _back_frame.modulate=Color("#cab798"))
	_back_hit.button_up.connect(func() -> void: _back_frame.modulate=Color.WHITE)

	_section_column=Control.new()
	_section_column.name="Sections"
	_section_column.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_section_column)
	_room_actions=Control.new()
	_room_actions.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_room_actions)
	_add_room_action("CreateRoom","创建房间","pubbtn_create_room.png",Vector2(978,146))
	_add_room_action("FindRoom","查找房间","pubbtn_find_room.png",Vector2(1078,146))

	_adopt(_room_actions)
	_build_info()
	_build_start()
	_build_tabs()
	_book=Book.new()
	add_child(_book)
	_book.setup(host,true)
	_book.dismissed.connect(_close_help)
	Prefs.live().motion_changed.connect(_motion_changed)
	_select_entry(entry if ENTRY_ORDER.has(entry) else IDENTITY, false)

func relayout(area: Rect2) -> void:
	_visible_area=area
	_outer.position=area.position
	_outer.size=area.size
	_back_frame.position.x=area.end.x-114
	_back_hit.position.x=area.end.x-45-_back_hit.size.x/2
	_book.fit(area)
	if not _enter or not _enter.is_running():
		_back_frame.position.y=area.position.y
		_back_hit.position.y=area.position.y+55-_back_hit.size.y/2

func _adopt(node: Control) -> void:
	var at:=node.position-FRAME.position
	node.reparent(_inner,false)
	node.position=at

func _asset(file: String) -> Texture2D:
	return load(ART+file) as Texture2D

func _texture(parent: Node, file: String, rect: Rect2, id := "") -> TextureRect:
	var image:=TextureRect.new()
	if not id.is_empty(): image.name=id
	image.texture=_asset(file)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	image.position=rect.position
	image.size=rect.size
	return image

func _center_art(parent: Node,file: String,pos: Vector2) -> TextureRect:
	var dimensions:=_asset(file).get_size()
	return _texture(parent,file,Rect2(pos-dimensions/2,dimensions))

func _label(parent: Node, words: String,font_size: int,rect: Rect2) -> Label:
	var label:=Label.new()
	label.text=words
	label.add_theme_font_override("font",load(FONT) as Font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("#f3e5cb"))
	label.add_theme_color_override("font_outline_color",Color("#312718"))
	label.add_theme_constant_override("outline_size",3)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	label.position=rect.position
	label.size=rect.size
	return label

func _hit(parent: Node,id: String,description: String,rect: Rect2, action: Callable) -> Button:
	var button:=Button.new()
	button.name=id
	button.accessibility_name=description
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for style in ["normal","hover","pressed","disabled"]:
		button.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	var focus_style:=StyleBoxFlat.new()
	focus_style.draw_center=false
	focus_style.border_color=Color("#ead4a0")
	focus_style.set_border_width_all(2)
	focus_style.set_corner_radius_all(4)
	button.add_theme_stylebox_override("focus",focus_style)
	parent.add_child(button)
	button.position=rect.position
	button.size=rect.size
	if action.is_valid(): button.pressed.connect(action)
	return button

func _art_hit(parent: Node,id: String,description: String,file: String,pos: Vector2, action: Callable) -> Button:
	var sz:=_asset(file).get_size()
	var hit:=_hit(parent,id,description,Rect2(pos-sz/2,sz),action)
	_texture(hit,file,Rect2(Vector2.ZERO,sz))
	hit.button_down.connect(func() -> void: hit.modulate=Color("#cab798"))
	hit.button_up.connect(func() -> void: hit.modulate=Color.WHITE)
	return hit

func _add_room_action(id: String, description: String,file: String,pos: Vector2) -> void:
	var room:=_art_hit(_room_actions,id,description,file,pos,Callable())
	room.disabled=true
	room.modulate=Color("#908674")
	room.tooltip_text="原服房间服务未连接"
	room.accessibility_description=room.tooltip_text

func _build_info() -> void:
	# ModeDetailView L578–597: two horizontal fades with a black 110/255 center.
	_info_panel=Control.new()
	_info_panel.name="ModeInfoPanel"
	_info_panel.mouse_filter=MOUSE_FILTER_IGNORE
	_inner.add_child(_info_panel)
	_info_panel.position=Vector2(0,FRAME.size.y-110)
	_info_panel.size=Vector2(FRAME.size.x,90)
	var shade:=GradientTexture2D.new()
	shade.width=256
	shade.height=1
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0.0,0.25,0.75,1.0])
	var center:=Color(0,0,0,110.0/255.0)
	shade.gradient.colors=PackedColorArray([Color(0,0,0,0),center,center,Color(0,0,0,0)])
	shade.fill_from=Vector2.ZERO
	shade.fill_to=Vector2.RIGHT
	var panel:=TextureRect.new()
	panel.name="ModeInfoShade"
	panel.texture=shade
	panel.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_info_panel.add_child(panel)
	panel.size=Vector2(FRAME.size.x,90)
	# L604–611: margins left 270, right 350, top/bottom 5.
	_info_scroll=ScrollContainer.new()
	_info_scroll.name="ModeInfoScroll"
	_info_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_info_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_info_panel.add_child(_info_scroll)
	_info_scroll.position=Vector2(270,5)
	_info_scroll.size=Vector2(FRAME.size.x-620,80)
	var content := VBoxContainer.new()
	content.custom_minimum_size=Vector2(0,80)
	content.size_flags_horizontal=SIZE_EXPAND_FILL
	content.alignment=BoxContainer.ALIGNMENT_CENTER
	content.mouse_filter=MOUSE_FILTER_IGNORE
	_info_scroll.add_child(content)
	_info_text=RichTextLabel.new()
	_info_text.name="ModeInfoText"
	_info_text.fit_content=true
	_info_text.scroll_active=false
	_info_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_info_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_info_text.mouse_filter=MOUSE_FILTER_IGNORE
	_info_text.add_theme_font_override("normal_font",load(FONT) as Font)
	_info_text.add_theme_font_size_override("normal_font_size",24)
	_info_text.add_theme_color_override("default_color",Color("#d7c097"))
	content.add_child(_info_text)

func _show_info(mode: int, section: int) -> void:
	_mode_info=Info.section(mode,section)
	_info_drag=false
	var parts: Array=_mode_info.get("info",[])
	_info_icons=Info.fill(_info_text,parts)
	_info_scroll.scroll_vertical=0
	_info_panel.visible=not parts.is_empty()
	_help_button.visible=not _mode_info.get("desc",[]).is_empty()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():return
	if is_instance_valid(_book) and _book.visible:
		if event.is_action_pressed("ui_cancel") and not event.is_echo():
			if not _book.close_tip(): _close_help()
			get_viewport().set_input_as_handled()
		return
	if not is_instance_valid(_info_panel) or not _info_panel.visible: return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if not event.pressed and _info_drag:
			_info_drag=false
			get_viewport().set_input_as_handled()
		elif event.pressed:
			var local: Vector2=_info_scroll.get_global_transform_with_canvas().affine_inverse()*event.position
			if Rect2(Vector2.ZERO,_info_scroll.size).has_point(local):
				_info_drag=true
				_info_drag_origin=local.y
				_info_drag_value=_info_scroll.scroll_vertical
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _info_drag:
		var local: Vector2=_info_scroll.get_global_transform_with_canvas().affine_inverse()*event.position
		_info_scroll.scroll_vertical=roundi(_info_drag_value+_info_drag_origin-local.y)
		get_viewport().set_input_as_handled()

func _build_tabs() -> void:
	for i in ENTRY_ORDER.size():
		var type: int=ENTRY_ORDER[i]
		var pos:=Vector2(FRAME.position.x+28+i*206,DESIGN.y-58-60)
		# The transparent sprite tails overlap by 32, but the clickable areas do not.
		var contact:=_hit(self,"Entry_"+str(type),ENTRY_NAMES[type],Rect2(pos+Vector2(0,12),Vector2(206,99)),_select_entry.bind(type,true))
		_tabs[type]=_texture(contact,"mode_entry_bg_off.png",Rect2(0,-12,238,120))
		_tab_text[type]=_label(contact,ENTRY_NAMES[type],29,Rect2(0,0,206,96))

func _build_start() -> void:
	var idle_scene:=load(ART+"start_idle.tscn") as PackedScene
	_animated_start=idle_scene.instantiate() as Node2D
	_animated_start.position=START_CENTER
	_inner.add_child(_animated_start)
	_animated_start.position-=FRAME.position
	_idle=_animated_start.get_node("AnimationPlayer") as AnimationPlayer
	var path := ART+"start_entrance.tscn"
	if ResourceLoader.exists(path):
		var intro := load(path) as PackedScene
		_creation_art=intro.instantiate() as Node2D
		_creation_art.position=START_CENTER-FRAME.position
		_inner.add_child(_creation_art)
		_creation_art.hide()
		_creation=_creation_art.get_node("AnimationPlayer") as AnimationPlayer
		_creation.animation_finished.connect(_on_start_entrance_finished)
	_start=_hit(self,"StartGame","开战",Rect2(START_CENTER-START_SIZE/2,START_SIZE),_play_selected)
	_base_start=Control.new()
	_base_start.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_start.add_child(_base_start)
	_texture(_base_start,"lobbyui_quickbtn_norma_bg.png",Rect2(Vector2.ZERO,START_SIZE))
	_texture(_base_start,"lobbyui_quickbtn_normal_label.png",Rect2(Vector2.ZERO,START_SIZE))
	_start_gray=ShaderMaterial.new()
	_start_gray.shader=TONE
	_start_gray.set_shader_parameter("disabled_tone",true)
	_press_start=_texture(_start,"lobbyui_quickbtn_norma_bg.png",Rect2(Vector2.ZERO,START_SIZE),"PressedArt")
	var pressed_word := _texture(_press_start,"lobbyui_quickbtn_normal_label.png",Rect2(Vector2.ZERO,START_SIZE))
	# L852–874: brighten the two stock sprites, not the running CSB.
	var tone := ShaderMaterial.new()
	tone.shader=BRIGHTNESS
	_press_start.material=tone
	pressed_word.material=tone
	_press_start.hide()
	_start.button_down.connect(_on_start_down)
	_start.button_up.connect(_on_start_up)
	_adopt(_start)

func _on_start_down() -> void:
	_start_press_id+=1
	_start_armed=_start_available and not _start.disabled
	_press_start.visible=_start_armed

func _on_start_up() -> void:
	_press_start.hide()
	# The same release may still dispatch Button.pressed. Do not allow a
	# held press from the disabled entrance to become an enabled release.
	_disarm_start.call_deferred(_start_press_id)

func _disarm_start(press_id: int) -> void:
	if press_id==_start_press_id: _start_armed=false

func _open_help() -> void:
	if _book.visible or not _help_button.visible:return
	var row := _row(selected_key)
	cue_requested.emit("TinyButton")
	_info_drag=false
	_lock_for_book(true)
	_book.present_classic(int(row.mode),int(row.section),_mode_info)

func _close_help() -> void:
	_book.hide()
	_lock_for_book(false)
	_help_button.grab_focus()

func _lock_for_book(locked: bool) -> void:
	var controls: Array[Control]=[_inner,_section_column,_back_hit]
	for tab: TextureRect in _tabs.values():
		controls.append(tab.get_parent() as Control)
	for control: Control in controls:
		control.mouse_behavior_recursive=MOUSE_BEHAVIOR_DISABLED if locked else MOUSE_BEHAVIOR_INHERITED
		control.focus_behavior_recursive=FOCUS_BEHAVIOR_DISABLED if locked else FOCUS_BEHAVIOR_INHERITED

func _back() -> void:
	back_requested.emit()

func _select_entry(type: int, tapped: bool) -> void:
	if tapped:
		cue_requested.emit("Label")
		if _enter and _enter.is_running(): return
		var now:=Time.get_ticks_msec()
		if type==active_entry or now-_last_tab_at<500: return
		_last_tab_at=now
	active_entry=type
	for id: int in ENTRY_ORDER:
		var on:=id==type
		_tabs[id].texture=_asset("mode_entry_bg_%s%s.png" % ["on" if on else "off","1" if id==HIGHNESS else ""])
		_tab_text[id].add_theme_color_override("font_color",Color.WHITE if on else Color("#d7c09c"))
	_mode_title.texture=_asset("mode_ttl%d.png" % type)
	_room_actions.visible=(type==FREE)
	_select_section(str(_choices.get(type,DEFAULTS[type])),false)
	_play_entry_transition()

func _row(key: String) -> Dictionary:
	for row: Dictionary in SECTIONS[active_entry]:
		if row.key==key: return row
	return {}

func _select_section(key: String, tapped: bool) -> void:
	var row:=_row(key)
	if row.is_empty(): row=_row(DEFAULTS[active_entry])
	if tapped:
		cue_requested.emit("Label")
		if _enter and _enter.is_running(): _settle_entry()
		if selected_key==row.key: return
	selected_key=row.key
	_choices[active_entry]=selected_key
	selection_changed.emit(active_entry,selected_key)
	for node: Node in _section_column.get_children():
		_section_column.remove_child(node)
		node.queue_free()
	_section_targets.clear()
	var index:=0
	for item: Dictionary in SECTIONS[active_entry]:
		var pos:=Vector2(TITLE.x,TITLE.y+80+90*index)
		var hit:=_hit(_section_column,"Section_"+str(item.key),item.name,Rect2(pos-Vector2(126,35.5),Vector2(252,71)),_select_section.bind(item.key,true))
		var on: bool=item.key==selected_key
		var local: bool=item.has("local")
		_center_art(hit,"mode_sec_bg_on.png" if on else "mode_sec_bg_off.png",Vector2(126,35.5))
		if not local:
			_center_art(hit,"mode_sec_bg_mask_on.png" if on else "mode_sec_bg_mask_off.png",Vector2(126,35.5))
			_center_art(hit,"mode_sec_lock.png",Vector2(126,35.5))
		_label(hit,item.name,23,Rect2(20,0,212,71))
		hit.accessibility_description="本地可用" if local else "仅可查看说明，不能开战"
		_section_targets[hit]=hit.position
		index+=1
	_set_section_name(row.name)
	_show_info(int(row.get("mode",0)),int(row.get("section",0)))
	_play_title_echo()
	var picture:="modebg%d.png" % int(row.pic)
	_mode_art.texture=_asset(picture if ResourceLoader.exists(ART+picture) else "modebg2.png")
	_start_available=row.has("local")
	_start.accessibility_description="本地对局" if _start_available else "此赛道未接入"
	_present_start(true)

# L930–932/L1861–1867: available mode entry replays the authored intro.
# L920–925: only after endAnim are the idle visual and input handed over.
func _present_start(replay_intro: bool) -> void:
	_start_armed=false
	_press_start.hide()
	if _creation:
		_creation.stop(true)
		_creation_art.hide()
	if _animate and not _idle.is_playing():
		_idle.play(&"idle")
	elif not _animate:
		_idle.stop()
	if replay_intro and _start_available and Prefs.live().motion=="full" and _creation:
		_base_start.hide()
		_animated_start.hide()
		_start.disabled=true
		_creation_art.show()
		_creation.play(&"entrance")
		_creation.advance(0.0)
	else:
		_settle_start()


func _on_start_entrance_finished(clip: StringName) -> void:
	if clip==&"entrance":
		_creation_art.hide()
		_settle_start()


func _settle_start() -> void:
	_animated_start.visible=_start_available and _animate
	_base_start.visible=not _animated_start.visible
	for art: TextureRect in _base_start.get_children():
		art.material=null if _start_available else _start_gray
	_start.disabled=not _start_available

# ModeDetailView::enterAnim / secBtnsEnterAnim, L2693–2775 and L4431–4433.
# Keep the back corner and bottom entry tabs out of the zooming inner panel.
func _play_entry_transition() -> void:
	if not _animate: return
	_inner.scale=Vector2.ONE*0.7
	_inner.modulate.a=0.0
	_back_hit.position.y-=_back_frame.size.y
	_back_frame.position.y-=_back_frame.size.y
	_enter=create_tween().set_parallel(true)
	_enter.tween_property(_back_hit,"position:y",_back_hit.position.y+_back_frame.size.y,0.1)
	_enter.tween_property(_back_frame,"position:y",_back_frame.position.y+_back_frame.size.y,0.1)
	_enter.tween_property(_inner,"scale",Vector2.ONE*1.1,0.18)
	_enter.tween_property(_inner,"modulate:a",1.0,0.18)
	_enter.tween_property(_inner,"scale",Vector2.ONE,0.02).set_delay(0.18)
	var index:=0
	for hit: Button in _section_targets:
		var target: Vector2=_section_targets[hit]
		# PC positions by center inside bg; the section column uses design-space top left.
		hit.position.x=-(target.x+hit.size.x/2-FRAME.position.x)-hit.size.x*1.5
		_enter.tween_property(hit,"position:x",target.x,0.2).set_delay(0.2+0.05*index).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_IN_OUT)
		index+=1
	_enter.finished.connect(_settle_entry,CONNECT_ONE_SHOT)


func _settle_entry() -> void:
	if _enter and _enter.is_running(): _enter.kill()
	_inner.scale=Vector2.ONE
	_inner.modulate.a=1.0
	_back_frame.position.y=_visible_area.position.y
	_back_hit.position.y=_visible_area.position.y+55-_back_hit.size.y/2
	for hit: Button in _section_targets:
		if is_instance_valid(hit): hit.position=_section_targets[hit]


func _motion_changed() -> void:
	_animate=Prefs.live().motion!="off"
	if not _animate:
		_settle_entry()
		_clear_title_echo()
	_present_start(false)

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(_press_start):
		_info_drag=false
		_start_armed=false
		_press_start.hide()

func _exit_tree() -> void:
	if is_instance_valid(_creation):
		# The creation clip binds Texture2D values as well as transforms.
		# Release cached bindings when the front page is replaced.
		_creation.stop(true)
		_creation.clear_caches()


# ModeDetailView L555–573, L1605–1606 and L2123–2140: duplicate the
# section heading art (including text and help mark), not the input target.
func _play_title_echo() -> void:
	_clear_title_echo()
	if not _animate: return
	_title_echo=_title_mount.duplicate(0) as Control
	_strip_echo_input(_title_echo)
	_title_echo.name="NativeSectionTitleEcho"
	_inner.add_child(_title_echo)
	_title_fade=create_tween().set_parallel(true)
	_title_fade.tween_property(_title_echo,"scale",Vector2.ONE*2,0.2)
	_title_fade.tween_property(_title_echo,"modulate:a",0.0,0.2)
	_title_fade.finished.connect(_clear_title_echo,CONNECT_ONE_SHOT)


func _strip_echo_input(node: Control) -> void:
	node.name="Echo_"+str(node.name)
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	node.focus_mode=Control.FOCUS_NONE
	node.accessibility_name=""
	for child: Node in node.get_children():
		if child is Control: _strip_echo_input(child)


func _clear_title_echo() -> void:
	if _title_fade and _title_fade.is_running(): _title_fade.kill()
	if is_instance_valid(_title_echo):
		_title_echo.hide()
		_title_echo.queue_free()
		_title_echo=null


func _set_section_name(words: String) -> void:
	_section_name.text=words
	_section_name.show()
	for node: Node in _bitmap_name.get_children():
		_bitmap_name.remove_child(node)
		node.queue_free()
	var placements: Array[Rect2] = []
	var regions: Array[Rect2] = []
	var pen:=0.0
	var bounds:=Rect2()
	for i in words.length():
		var raw: Array=_title_metrics.get(words.unicode_at(i),[])
		if raw.is_empty():return
		var original: Rect2=raw[0]
		var metric: Vector3=raw[1]
		var box:=Rect2(Vector2(pen+metric.x,metric.y),original.size)
		bounds=box if i==0 else bounds.merge(box)
		placements.append(box)
		regions.append(original)
		pen+=metric.z-12.0 # Native UILabel additional kerning (L541).
	if bounds.size.x>288.0:return
	_section_name.hide()
	for i in placements.size():
		var sprite:=TextureRect.new()
		var tex:=AtlasTexture.new()
		tex.atlas=_title_atlas
		tex.region=regions[i]
		tex.filter_clip=true
		sprite.texture=tex
		sprite.mouse_filter=Control.MOUSE_FILTER_IGNORE
		_bitmap_name.add_child(sprite)
		sprite.position=SECTION_TITLE-bounds.get_center()+placements[i].position
		sprite.size=placements[i].size

func _play_selected() -> void:
	if _start.disabled or not _start_armed: return
	_start_armed=false
	var route:=str(_row(selected_key).get("local",""))
	if route in ["army8","country",Supreme.ID,SanJun.YUANSHOU_MODE]:
		play_requested.emit(route)
