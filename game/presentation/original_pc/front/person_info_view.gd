extends Control
## PersonInfoDlg/BaseDlg1, default light version. No official-account data is projected here.
const Badges := preload("res://presentation/original_pc/front/hall_badge_reference.gd")
const Catalog := preload("res://application/lobby_catalog.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Art := "lobby/person_info/"
const TitleArt := "lobby/profile_titles/"
const TitleExtent := Vector2(660,64)
const TitleDuration := 0.10
const Extent := Vector2(1330, 666) # 1150×526 + BaseDlg1 padding 90,60,90,80
const TopLeft := Vector2(2, 82) # display centre with the original +40 downward shift
const ShadeAlpha := 0.55
var _back: Control
var _back_offset := 0.0
var _visible_area := Rect2()
var _badge_panel: TextureRect
var _default_rail: TextureRect
var _badge_open: Button
var _panel: Control
var _title_trigger: Button
var _title_arrow: TextureRect
var _title_clip: Control
var _title_item: Button
var _title_motion: Tween
var _title_open := false
var _title_outside_press := false
var _favorite_adjust: Button
var _favorite_gate: Control
var _favorite_scrim: ColorRect


func build(host: Control, account: Dictionary, edit: Callable, records: Callable, back: Callable, badge_id := -1) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = host.DESIGN
	var panel := Control.new()
	panel.name = "PersonInfoFrame"
	_panel = panel
	Prefs.live().motion_changed.connect(_apply_title_motion_preference)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.position = TopLeft
	panel.size = Extent
	panel.pivot_offset = Extent / 2
	add_child(panel)
	var ribbon := host._tex(panel,Art+"public_base1_ttl_frm_bg.png",Vector2(665,-15.5),Vector2(962,73)) as TextureRect
	ribbon.name = "PersonInfoHeader"
	var title := host._tex(ribbon,Art+"personui_label_tittle.png",Vector2(481,36.5),Vector2(206,46)) as TextureRect
	title.name = "PersonInfoTitle"
	_patch(host,panel,"public_base1_frm.png",Rect2(Vector2.ZERO,Extent),Vector2(127,110))
	var banner := host._tex(panel,Art+"personui_info_bg.png",Vector2(193,338.5),Vector2(250,603)) as TextureRect
	banner.name = "PersonInfoBanner"
	var rail := host._tex(panel,Art+"personui_light_bg.png",Vector2(788.5,140),Vector2(1033,202)) as TextureRect
	rail.name = "PersonInfoMedals"
	_default_rail=rail
	var badge_data:=Badges.read()
	# Only a local head icon exists (not a selected collection portrait/skin).
	var frame := host._tex(banner,"lobby/ui/lobby_userinfo_head_bg.png",Vector2(125,151),Vector2(162,162)) as TextureRect
	var avatar := TextureRect.new()
	avatar.name = "PersonInfoAvatar"
	avatar.texture = Catalog.face(str(account.get("avatar","")))
	avatar.mouse_filter = MOUSE_FILTER_IGNORE
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(avatar)
	avatar.position = Vector2(9,9)
	avatar.size = Vector2(144,144)
	var nick := host._label(banner,str(account.get("nickname","")),25,Vector2(125,265),Vector2(208,44)) as Label
	nick.name = "PersonInfoNickname"
	nick.clip_text = true
	nick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text(host,banner,"本机档案",17,Vector2(125,302),Vector2(175,30),"#efcf9c")
	_text(host,rail,"官阶、会员与收藏徽章未同步",22,Vector2(625,62),Vector2(520,46),"#f1d8ac")
	_text(host,rail,"本地档案不显示官方权益、等级或货币",17,Vector2(625,111),Vector2(560,37),"#dfc6a0")
	var region := _patch(host,rail,"personui_region_bg.png",Rect2(142,135,670,43),Vector2(33,14))
	region.name = "PersonInfoTitleRegion"
	_mount_titles(host,region)
	if not badge_data.is_empty():
		_badge_open=host._image_button(rail,"ProfileOpenBadges","查看武将包徽章图鉴",Art+"public-btn7-bg.png",
			Vector2(903,88),Vector2(144,48),_open_badges.bind(host,panel,badge_data,-1),"徽章图鉴")
		_badge_open.tooltip_text="仅查阅原版分组，不读取账号点亮状态。"

	var fav := _patch(host,panel,"pub_dlg_content_bg.png",Rect2(347,290,876,280),Vector2(20,20))
	fav.name = "PersonInfoFavoriteArea"
	host._tex(fav,Art+"personui_tab_changyong.png",Vector2(438,-3),Vector2(322,27))
	host._tex(fav,Art+"personui_label_changyong.png",Vector2(438,-3),Vector2(133,37))
	_text(host,fav,"未同步擅长武将",28,Vector2(438,105),Vector2(620,50),"#392e1d")
	var progress: Dictionary = account.get("progress",{})
	var total := 0
	for count in progress.values(): total += int(count)
	var summary := _text(host,fav,"本机已结算 %d 局" % total,23,Vector2(438,157),Vector2(620,42),"#59452e")
	summary.name = "PersonInfoLocalTotals"
	_favorite_adjust=host._image_button(panel,"ProfileAdjustFavorites","查看调整擅长武将条件",Art+"public-btn7-bg.png",
		Vector2(471,607),Vector2(160,62),_show_favorite_gate.bind(host),"调整武将")
	_favorite_adjust.tooltip_text="调整条件（需同步官方武将星级）"
	host._image_button(panel,"EditLocalProfile","编辑本地昵称和头像",Art+"public-btn7-bg.png",
		Vector2(778,607),Vector2(184,62),edit,"编辑本地名片")
	host._image_button(panel,"ProfileLocalRecords","查看本地战绩",Art+"public-btn7-bg.png",
		Vector2(1085,607),Vector2(160,62),records,"本地战绩")
	_back = Control.new()
	_back.name = "ProfileBackMount"
	_back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_back)
	var corner := host._tex(_back,"lobby/ui/pub_corner_bg.png",Vector2(-7,67),Vector2(214,134)) as TextureRect
	corner.flip_v = true
	var button := host._image_button(_back,"Close","返回大厅","pubbtn_back.png",
		Vector2(-45,55),Vector2(44,44),back) as Button
	# Keep the actual corner plate decorative; the right-aligned hit box is independent.
	button.grab_focus()
	var shade := get_parent().get_node("Shade") as ColorRect
	shade.color = Color(0,0,0,ShadeAlpha)
	if Prefs.live().motion == "full":
		panel.scale = Vector2(0.8,0.8)
		panel.modulate.a = 0.0
		shade.color.a = 0.0
		var intro := create_tween().set_parallel()
		intro.tween_property(panel,"scale",Vector2.ONE,0.15)
		intro.tween_property(panel,"modulate:a",1.0,0.15)
		intro.tween_property(shade,"color:a",ShadeAlpha,0.15)
		_back_offset = -134.0
		_back.modulate.a = 0.0
		button.disabled = true
		var entrance := create_tween().set_parallel()
		entrance.tween_method(_move_back,-134.0,0.0,0.3)
		entrance.tween_property(_back,"modulate:a",1.0,0.3)
		entrance.finished.connect(func() -> void:
			button.disabled = false
			if get_viewport().gui_get_focus_owner() == null: button.grab_focus())
	# FrontShell fits the scrim and the top-right back anchor to the live viewport.
	relayout(Rect2(shade.position,shade.size))
	if badge_id>=0 and not badge_data.is_empty():_open_badges(host,panel,badge_data,badge_id)


func _mount_titles(host: Control, region: Control) -> void:
	# PersonInfoDlg:L3629–3648,3829–3867, TitleSelectBox:L30,59,74,143–185.
	_title_trigger = host._hit(region,"ProfileOpenTitles","展开个人称号",Vector2(335,20),Vector2(670,40),
		_toggle_titles,"TinyButton")
	_title_trigger.tooltip_text = "官方称号未同步；本机仅显示空选项。"
	var label := _text(host,_title_trigger,"暂无称号",22,Vector2(148,20),Vector2(246,39),"#f5d48d")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title_arrow = host._tex(_title_trigger,TitleArt+"pub_arrow_down.png",Vector2(640,20),Vector2(31.2,28))
	_title_arrow.name = "PersonInfoTitleArrow"
	_title_clip = Control.new()
	_title_clip.name = "ProfileTitleChoices"
	_title_clip.position = _default_rail.position+region.position+Vector2(5,38)
	_title_clip.size = Vector2(TitleExtent.x,0)
	_title_clip.clip_contents = true
	_title_clip.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.add_child(_title_clip)
	_patch(host,_title_clip,"pub_background_s1.png",Rect2(Vector2.ZERO,TitleExtent),Vector2(32,16),TitleArt)
	_title_item = host._hit(_title_clip,"ProfileNoTitle","暂无称号（当前）",TitleExtent/2,TitleExtent,
		_set_titles_open.bind(false),"TinyButton",false)
	var selected := _patch(host,_title_item,"pub_item_selected_s1.png",Rect2(175,8,310,48),Vector2(32,13),TitleArt)
	selected.name = "ProfileTitleSelectedPlate"
	_text(host,_title_item,"暂无称号",22,TitleExtent/2,Vector2(310,48),"#ffe291")
	# Keep the overlapping trigger reachable throughout the list's clipping animation.
	_title_clip.hide()


func _toggle_titles() -> void:
	_set_titles_open(not _title_open)


func _set_titles_open(open: bool) -> void:
	if _title_open==open: return
	if _title_motion: _title_motion.kill()
	_title_open = open
	_title_outside_press = false
	_title_arrow.flip_v = open
	_title_trigger.accessibility_name = "收起个人称号" if open else "展开个人称号"
	_title_item.disabled = true
	if open: _title_clip.show()
	else: _title_trigger.grab_focus()
	if Prefs.live().motion!="full":
		_finish_title_motion()
		return
	_title_motion = _title_clip.create_tween()
	_title_motion.tween_property(_title_clip,"size:y",TitleExtent.y if open else 0.0,TitleDuration)
	_title_motion.finished.connect(_finish_title_motion)


func _finish_title_motion() -> void:
	_title_motion = null
	_title_clip.size.y = TitleExtent.y if _title_open else 0.0
	_title_clip.visible = _title_open
	_title_item.disabled = not _title_open
	if _title_open: _title_item.grab_focus()


func _apply_title_motion_preference() -> void:
	if _title_motion and Prefs.live().motion!="full":
		_title_motion.kill()
		_finish_title_motion()


func _input(event: InputEvent) -> void:
	if not _title_open or not is_visible_in_tree(): return
	if event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		if not _title_item.disabled:
			if _title_item.has_focus(): _title_trigger.grab_focus()
			else: _title_item.grab_focus()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT: return
	if event.pressed:
		_title_outside_press = not (_contains(_title_trigger,event.position) or _contains(_title_clip,event.position))
		if _title_outside_press: get_viewport().set_input_as_handled()
	elif _title_outside_press:
		# Close the list without activating whatever sits beneath the same click.
		get_viewport().set_input_as_handled()
		_title_outside_press = false
		if not event.canceled: _set_titles_open(false)


static func _contains(control: Control, pointer: Vector2) -> bool:
	var at := control.get_global_transform_with_canvas().affine_inverse()*pointer
	return Rect2(Vector2.ZERO,control.size).has_point(at)


func _show_favorite_gate(host: Control) -> void:
	if is_instance_valid(_favorite_gate): return
	_panel.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_back.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_favorite_gate = Control.new()
	_favorite_gate.name = "ProfileFavoriteGate"
	_favorite_gate.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_favorite_gate)
	_favorite_scrim = ColorRect.new()
	_favorite_scrim.color = Color(0,0,0,0.55)
	_favorite_scrim.mouse_filter = MOUSE_FILTER_STOP
	_favorite_gate.add_child(_favorite_scrim)
	_favorite_scrim.position = _visible_area.position
	_favorite_scrim.size = _visible_area.size
	var box := _patch(host,_favorite_gate,"public_base1_frm.png",
		Rect2((size-Vector2(690,308))/2,Vector2(690,308)),Vector2(127,110))
	host._label(box,"调整武将",31,Vector2(345,63),Vector2(540,51))
	var requirement := _text(host,box,"拥有至少4个4星以上武将才可调整武将",24,Vector2(345,123),Vector2(580,44),"#473525")
	requirement.name = "ProfileFavoriteRequirement"
	var hint := _text(host,box,"官方武将星级未同步，本机无法核验调整资格。",20,Vector2(345,171),Vector2(580,42),"#473525")
	hint.name = "ProfileFavoriteOffline"
	var ok: Button = host._image_button(box,"ProfileFavoriteGateOk","关闭调整条件",Art+"public-btn7-bg.png",
		Vector2(345,239),Vector2(158,54),_close_favorite_gate,"确定")
	ok.grab_focus()


func _close_favorite_gate() -> void:
	remove_child(_favorite_gate)
	_favorite_gate.queue_free()
	_favorite_gate = null
	_favorite_scrim = null
	_panel.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	_back.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	_favorite_adjust.grab_focus()


func close_profile_layer() -> bool:
	if is_instance_valid(_favorite_gate):
		_close_favorite_gate()
		return true
	if _title_open:
		_set_titles_open(false)
		return true
	return close_badge_reference()


func _open_badges(host: Control, panel: Control, data: Dictionary, selected: int) -> void:
	if is_instance_valid(_badge_panel):return
	_default_rail.hide()
	_badge_panel=Badges.mount_profile(host,panel,data,selected,close_badge_reference)


func close_badge_reference() -> bool:
	if not is_instance_valid(_badge_panel):return false
	_badge_panel.get_parent().remove_child(_badge_panel)
	_badge_panel.queue_free()
	_badge_panel=null
	_default_rail.show()
	if is_instance_valid(_badge_open):_badge_open.grab_focus()
	return true


func relayout(area: Rect2) -> void:
	_visible_area = area
	_move_back(_back_offset)
	if is_instance_valid(_favorite_scrim):
		_favorite_scrim.position = area.position
		_favorite_scrim.size = area.size


func _move_back(y: float) -> void:
	_back_offset = y
	if is_instance_valid(_back):
		_back.position = Vector2(_visible_area.end.x,_visible_area.position.y+y)


func _patch(host: Control, parent: Control, file: String, rect: Rect2, cap: Vector2, folder := Art) -> NinePatchRect:
	var item := NinePatchRect.new()
	var path: String = host.BASE+folder+file
	item.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	item.patch_margin_left = int(cap.x)
	item.patch_margin_right = int(cap.x)
	item.patch_margin_top = int(cap.y)
	item.patch_margin_bottom = int(cap.y)
	item.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(item)
	item.position = rect.position
	item.size = rect.size
	return item


func _text(host: Control, parent: Control, value: String, point: int, at: Vector2, extent: Vector2, ink: String) -> Label:
	var item := host._label(parent,value,point,at,extent) as Label
	item.add_theme_color_override("font_color",Color(ink))
	item.add_theme_constant_override("outline_size",0)
	return item
