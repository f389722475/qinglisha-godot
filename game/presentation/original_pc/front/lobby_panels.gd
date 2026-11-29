extends RefCounted
const Catalog:=preload("res://application/lobby_catalog.gd")
const HallRank:=preload("res://presentation/original_pc/front/hall_rank_view.gd")
const HallChat:=preload("res://presentation/original_pc/front/hall_chat_view.gd")
const PersonInfo:=preload("res://presentation/original_pc/front/person_info_view.gd")
const Collection:=preload("res://presentation/original_pc/front/hall_collection_view.gd")
const Archive:=preload("res://application/local_replay_archive.gd")
const Prefs:=preload("res://application/client_preferences.gd")
const Heroes:=preload("res://content/pc_hero_batch01.gd")
const PCDynamicSkins:=preload("res://appearance/pc_skill_portraits.gd")
const Skins:=preload("res://appearance/pc_skin_catalog.gd")
const SkinAttackDialog:=preload("res://presentation/original_pc/front/skin_attack_dialog.gd")
const PortraitArt:=preload("res://presentation/original_pc/table/portrait_art.gd")
const Army:=preload("res://content/pc_military_identity.gd")
const Country:=preload("res://content/country_catalog.gd")
const SettingsPane:=preload("res://presentation/original_pc/front/system_settings_pane.gd")
const Mid:=preload("res://content/pc_midautumn_cards.gd")
const Activity:=preload("res://presentation/original_pc/front/activity_view.gd")
const LandlordRoom:=preload("res://presentation/original_pc/front/landlord_room_preview.gd")
const Variants:=preload("res://content/pc_card_variants.gd")
const PAGE_SIZE:=18
const REPLAY_PAGE_SIZE:=4
var app
var _selected:=""
var _offset:=0
var _query:LineEdit
var _nickname:LineEdit
var _profile_focus: WeakRef
var _collection_focus: WeakRef
var _grid:Control
var _status:Label
var _draft:TextureRect
var _page_count:Label
var _matches:Array[String]=[]
var _names:Dictionary={}
var _settings_keys:=["hall_theme","welcome_theme","hall_layout"]
func _button(id:String,desc:String,c:Vector2,z:Vector2,cb:Callable)->Button:
	var b:Button=app._image_button(app._overlay,id,desc,"lobby/ui/publicui_setting_btn_bg.png",c,z,cb,desc)
	var label:=b.get_child(-1) as Label
	label.add_theme_color_override("font_color",Color("#fff1cb"));label.add_theme_color_override("font_outline_color",Color("#352513"));label.add_theme_constant_override("outline_size",5)
	return b
func _text(text:String,fs:int,x:float,y:float,w:float)->Label:
	var n:Label=app._label(app._overlay,text,fs,Vector2(x,y),Vector2(w,40))
	n.add_theme_color_override("font_color",Color("#342316"));n.add_theme_color_override("font_outline_color",Color("#e0cda4"));n.add_theme_constant_override("outline_size",2)
	return n
func hall_local_capabilities() -> Dictionary:
	var signed_in: bool = app.state=="lobby" and not app.accounts.current.is_empty()
	if not signed_in:return {}
	return {
		"local_notice": ResourceLoader.exists("res://assets/local/original_pc/front/lobby/navigation/lobbyui_btn_notice.png"),
		"local_records": true,
		"official_rank_reference": HallRank.available(),
		"hero_book": Collection.available(false),
		"skin_book": Collection.available(true),
		"skin_effects": not PCDynamicSkins.local_attack_skins().is_empty(),
		"classic": true,
		"landlord_rules": true,
		"local_activity": Activity.available_any(app.BASE),
		"hulao_practice": Activity.available(app.BASE),
		"midautumn_practice": Activity.available_midautumn(app.BASE),
	}

func show_hall_rank() -> void:
	if not HallRank.available() or app.state!="lobby":return
	app._modal("NativeHallRank","",Vector2.ZERO,false)
	app._trace("hall-rank")
	var rank:=HallRank.new()
	rank.name="HallRankPane"
	app._overlay.add_child(rank)
	rank.build(app)
	app._layout()


func hall_rank_back() -> bool:
	if not is_instance_valid(app._overlay) or app._overlay.name!="NativeHallRank":return false
	var rank:=app._overlay.get_node_or_null("HallRankPane") as HallRank
	if rank and rank.back():return true
	app._close_overlay()
	var opener:=app._hall.find_child("OfficialRank",true,false) as Control
	if is_instance_valid(opener) and opener.is_visible_in_tree():opener.grab_focus()
	return true


func show_hall_chat() -> void:
	if app.state!="lobby" or app.accounts.current.is_empty():return
	if not ResourceLoader.exists(app.BASE+HallChat.ART+"public-dialog-bg.png"):
		show_hall_unavailable("聊天","缺少本机聊天面板资源。")
		return
	app._modal("NativeHallChat","",Vector2.ZERO,false)
	app._trace("hall-chat")
	var chat := HallChat.new()
	chat.name = "HallChatPane"
	app._overlay.add_child(chat)
	chat.build(app,app._overlay.get_node("Shade"),hall_chat_back)
	app._layout()


func hall_chat_back() -> bool:
	if not is_instance_valid(app._overlay) or app._overlay.name!="NativeHallChat":return false
	app._close_overlay()
	var opener := app._hall.find_child("HallChat",true,false) as Button
	if is_instance_valid(opener) and opener.is_visible_in_tree(): opener.grab_focus()
	return true


func show_hall_notice() -> void:
	if not hall_local_capabilities().get("local_notice",false):return
	app._modal("HallLocalNotice","本地公告",Vector2(870,470))
	var active_layout: String = Catalog.CHOICES.hall_layout[app.accounts.current.hall_layout]
	_text("当前大厅布局：" + active_layout,23,667,310,630)
	_text("经典场支持本地八人军争和国战；录像和战绩仅保存于本机。",20,667,367,700)
	_text("本公告不读取官方活动、邮件、段位、匹配或付费服务。",20,667,414,700)
	_button("NoticeRecords","查看本地战绩",Vector2(667,484),Vector2(230,53),show_records.bind(false))

func show_hall_unavailable(title: String, explanation: String) -> void:
	if app.state!="lobby":return
	app._modal("HallUnavailable",title,Vector2(860,420))
	_text("此入口尚未接入本地",25,667,348,680)
	var detail:=_text(explanation,21,667,420,670)
	detail.size.y=83
	detail.position.y=379
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func show_collection(is_skin: bool) -> void:
	if not hall_local_capabilities().get("skin_book" if is_skin else "hero_book",false):return
	var opener: Control = app.get_viewport().gui_get_focus_owner()
	_collection_focus = weakref(opener) if opener != null else null
	app._modal("NativeCollection","",Vector2.ZERO,false)
	app._trace("collection-skins" if is_skin else "collection-heroes")
	var pane := Collection.new()
	pane.name = "CollectionPane"
	app._overlay.add_child(pane)
	pane.build(app,is_skin,_close_collection,show_skin_options)
	app._layout()


func collection_back() -> bool:
	if not is_instance_valid(app._overlay) or app._overlay.name!="NativeCollection":return false
	var pane := app._overlay.get_node_or_null("CollectionPane") as Collection
	if pane: pane.back()
	return true


func _close_collection() -> void:
	app._close_overlay()
	var opener: Control = _collection_focus.get_ref() as Control if _collection_focus != null else null
	_collection_focus = null
	if is_instance_valid(opener) and opener.is_visible_in_tree(): opener.grab_focus()


func show_skin_options() -> void:
	if not hall_local_capabilities().get("skin_effects",false):return
	show_settings("个性化")
	var pane: SettingsPane=app._overlay.get_node_or_null("NativeSettingPane") as SettingsPane
	# Navigate into the existing live skin-effects settings instead of making a
	# second skin catalog or claiming the official collection is connected.
	if pane==null:return
	await pane.get_tree().process_frame
	if is_instance_valid(pane) and pane.is_inside_tree():
		var first:=pane.content.find_child("SkinAttack_*",true,false) as Control
		if first!=null:pane.scroller.ensure_control_visible(first)

func show_hall_header_service(key: String) -> void:
	if app.state!="lobby":return
	var details: Dictionary = {
		"membership":["会员","官方会员等级与权益未同步；本地不打开会员购买界面。","HeaderMembershipStatus"],
		"wallet":["元宝","官方元宝余额未同步；本地不开放充值或支付。","HeaderWalletStatus"],
		"xp":["双倍经验","此入口在原版用于双倍经验；本地没有官方等级或购买服务。","HeaderXPStatus"],
	}
	if not details.has(key):return
	var row: Array=details[key]
	show_hall_unavailable(row[0],row[1])
	app._overlay.set_meta("header_return",row[2])
	var close:=app._overlay.get_node("Close") as Control
	close.grab_focus()


func hall_header_back() -> bool:
	if not is_instance_valid(app._overlay) or not app._overlay.has_meta("header_return"):return false
	var resume: String=app._overlay.get_meta("header_return")
	app._close_overlay()
	var btn:=app._hall.find_child(resume,true,false) as Control
	if is_instance_valid(btn) and btn.is_visible_in_tree():btn.grab_focus()
	return true


func show_profile(remember_focus := true, badge_id := -1)->void:
	if app.state!="lobby" or app.accounts.current.is_empty():return
	if remember_focus:
		var opener: Control = app.get_viewport().gui_get_focus_owner()
		_profile_focus = weakref(opener) if opener != null else null
	app._modal("NativePersonInfo","",Vector2.ZERO,false)
	app._trace("profile")
	var pane := PersonInfo.new()
	pane.name = "NativePersonInfoPane"
	app._overlay.add_child(pane)
	pane.build(app,app.accounts.current,_show_profile_editor,_show_profile_records,profile_back,badge_id)
	app._layout()


func _show_profile_records()->void:
	show_records(false)
	app._overlay.set_meta("from_profile",true)


func profile_back()->bool:
	if app.state!="lobby" or not is_instance_valid(app._overlay):
		return false
	if app._overlay.name=="LocalProfile" or app._overlay.get_meta("from_profile",false):
		show_profile(false)
		return true
	if app._overlay.name!="NativePersonInfo":
		return false
	var pane:=app._overlay.get_node_or_null("NativePersonInfoPane") as PersonInfo
	if pane and pane.close_profile_layer():return true
	app._close_overlay()
	var opener: Control = _profile_focus.get_ref() as Control if _profile_focus != null else null
	_profile_focus = null
	if is_instance_valid(opener) and opener.is_visible_in_tree():
		opener.grab_focus()
	return true


func _show_profile_editor()->void:
	if app.state!="lobby":return
	app._modal("LocalProfile","编辑本地名片",Vector2(1040,626));app._trace("profile-edit")
	var p:Control=app._overlay
	_selected=str(app.accounts.current.avatar);_offset=0
	_draft=app._tex(p,"lobby/ui/lobby_userinfo_head_bg.png",Vector2(308,243),Vector2(105,105));_draft.texture=Catalog.face(_selected)
	_text("本地昵称",20,420,194,110)
	_nickname=app._edit(p,"Nickname",Vector2(651,196),false);_nickname.placeholder_text="输入昵称";_nickname.accessibility_name="本地昵称";_nickname.max_length=16;_nickname.text=str(app.accounts.current.nickname)
	_text("头像查找",20,419,266,120)
	_query=app._edit(p,"AvatarSearch",Vector2(651,265),false);_query.placeholder_text="姓名或头像编号";_query.accessibility_name="查找头像";_query.max_length=32
	_button("SaveIdentity","保存",Vector2(970,226),Vector2(154,56),_save_identity)
	_status=_text("只修改本机显示，不改变登录账号。",16,672,315,680)
	_grid=Control.new();_grid.name="AvatarGrid";p.add_child(_grid);_grid.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_grid.position=Vector2(260,345);_grid.size=Vector2(820,171)
	_button("AvatarPrev","上一页",Vector2(441,578),Vector2(151,47),_turn.bind(-1))
	_page_count=_text("",21,667,578,300)
	_button("AvatarNext","下一页",Vector2(891,578),Vector2(151,47),_turn.bind(1))
	_query.text_changed.connect(func(_v:String)->void:_offset=0;_filter())
	_nickname.text_submitted.connect(func(_v:String)->void:_save_identity())
	_filter()
func _filter()->void:
	_matches.clear()
	var q:=_query.text.strip_edges().trim_prefix("#")
	for id:String in Catalog.ids():
		# Head IDs that are not a hero ID remain searchable by their actual native number.
		if not q.is_empty() and not id.contains(q):
			if q.is_valid_int():continue
			if not _names.has(id):_names[id]=str(Heroes.profile("pc_hero_"+id).get("name",""))
			if not str(_names[id]).contains(q):continue
		_matches.append(id)
	_render_faces()
func _turn(direction:int)->void:
	_offset=clampi(_offset+direction*PAGE_SIZE,0,maxi(0,floori((_matches.size()-1.0)/PAGE_SIZE)*PAGE_SIZE));_render_faces()
func _render_faces()->void:
	for c in _grid.get_children():_grid.remove_child(c);c.queue_free()
	for i in mini(PAGE_SIZE,_matches.size()-_offset):
		var id:=_matches[_offset+i];var center:=Vector2(44+(i%9)*91,38+floori(float(i)/9)*90)
		var b:Button=app._hit(_grid,"Avatar_"+id,"头像 "+id,center,Vector2(80,80),_pick.bind(id))
		var bg:=ColorRect.new();bg.color=Color("#f4c55b") if _selected==id else Color("#503b2d");bg.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(bg);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pic:=TextureRect.new();pic.mouse_filter=Control.MOUSE_FILTER_IGNORE;pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;pic.texture=Catalog.face(id);b.add_child(pic);pic.position=Vector2(3,3);pic.size=Vector2(74,74)
		b.tooltip_text=str(Heroes.profile("pc_hero_"+id).get("name","头像"))+" · "+id
	_page_count.text=("没有匹配的头像" if _matches.is_empty() else "%d / %d　共 %d 个"%[1+floori(float(_offset)/PAGE_SIZE),ceili(float(_matches.size())/PAGE_SIZE),_matches.size()])
	app._overlay.get_node("AvatarPrev").disabled=_offset==0;app._overlay.get_node("AvatarNext").disabled=_offset+PAGE_SIZE>=_matches.size()
func _pick(id:String)->void:
	_selected=id;_draft.texture=Catalog.face(id);_render_faces()
func _save_identity()->void:
	if not app.accounts.update_identity(_nickname.text,_selected):_status.text=app.accounts.last_error;return
	app._hall.refresh_identity();show_profile(false);app._toast("个人资料已保存")
func show_settings(tab:="系统")->void:
	if app.state!="lobby":return
	var current: String = tab if tab in SettingsPane.TABS else "系统"
	app._modal("HallSettingsPanel", "", Vector2.ZERO, false)
	app._trace("lobby-settings")
	var pane := SettingsPane.new()
	app._overlay.add_child(pane)
	pane.build(app, current, show_settings)
	var prefs := Prefs.live()
	match current:
		"游戏":
			pane.heading("操作设置", 0)
			var response := pane.toggle_row("ResponsePreselection", "响应预选", Rect2(0, 36, 610, 57), func(on: bool) -> void:
				prefs.choose_response_preselection(on)
				pane.checked(pane.content.get_node("ResponsePreselection") as Button, on))
			pane.checked(response, prefs.response_preselection)
			var drag := pane.toggle_row("CardSlide", "拖动出牌", Rect2(0, 115, 610, 57), func(on: bool) -> void:
				prefs.choose_card_slide(on)
				pane.checked(pane.content.get_node("CardSlide") as Button, on))
			pane.checked(drag, prefs.card_slide)
		"个性化":
			pane.heading("大厅外观", 0)
			for i in _settings_keys.size():
				var key: String = _settings_keys[i]
				var choices: Dictionary = Catalog.CHOICES[key]
				var selected := str(app.accounts.current[key])
				var y := 36.0 + i * 58.0
				pane.label(pane.content, ["大厅主题", "开屏主题", "大厅布局"][i], Rect2(0, y, 320, 54), 23)
				app._image_button(pane.content, "Choice_"+key, str(choices[selected]), "lobby/ui/publicui_setting_btn_bg.png",
					Vector2(470, y + 27.0), Vector2(280, 54), func() -> void: _choose(key, _next(choices, selected)), str(choices[selected]))
			var motion := pane.toggle_row("HallMotion", "大厅动态画面", Rect2(0, 215, 610, 57), func(on: bool) -> void:
				prefs.choose_motion("full" if on else "off")
				app._apply_hall()
				pane.checked(pane.content.get_node("HallMotion") as Button, on))
			pane.checked(motion, prefs.motion != "off")
			var blank := pane.toggle_row("HallBlankLayoutSwitch", "空白处双击切换大厅布局", Rect2(0, 283, 610, 57), func(on: bool) -> void:
				app._hall.set_blank_switch_enabled(on)
				pane.checked(pane.content.get_node("HallBlankLayoutSwitch") as Button, app._hall._blank_switch_enabled))
			blank.tooltip_text = "本机各账号共用开关；切换后的布局按当前账号保存。"
			pane.checked(blank, app._hall._blank_switch_enabled)
			_show_skin_effects(pane)


func _show_skin_effects(pane: SettingsPane) -> void:
	pane.heading("皮肤效果", 359)
	var installed := PCDynamicSkins.local_attack_skins()
	if installed.is_empty():
		pane.label(pane.content, "本机尚未安装支持攻击特效的传说动皮。", Rect2(0, 396, 610, 40), 20)
		return
	var i := 0
	for hero: String in installed:
		var base: String = installed[hero]
		var caption := str(Heroes.profile(hero).get("name", "")) + " · " + str(Skins.lookup(hero, base).get("name", base)).get_slice("*", 0)
		var y := 398.0 + i * 74.0
		pane.label(pane.content, caption, Rect2(0, y, 490, 61), 22)
		var b := PortraitArt.hit(pane.content, "SkinAttack_"+base, caption+" · 动态皮肤攻击特效设置",
				SkinAttackDialog.entry_icon(base), Vector2(528, y), Vector2(34, 61))
		b.stretch_mode=TextureButton.STRETCH_SCALE
		b.pressed.connect(_skin_attack_dialog.bind(hero, base, b))
		i += 1
	var end := 398.0 + float(i) * 74.0
	pane.label(pane.content, "仅影响本家使用这套皮肤时的出击演出。", Rect2(0, end, 610, 40), 18)
	pane.content.custom_minimum_size.y = maxf(430.0, end + 48.0)

func _skin_attack_dialog(hero:String,base:String,source:TextureButton)->void:
	if app._overlay.has_node("PCDynamicSkinAttackDialog"): return
	var dlg:=SkinAttackDialog.new()
	if dlg.install(app._overlay,hero,base):
		dlg.attack_setting_changed.connect(func()->void:source.texture_normal=SkinAttackDialog.entry_icon(base))
		dlg.attack_setting_failed.connect(func()->void:app._toast("设置未保存"))
	else:
		dlg.free()

func _next(values:Dictionary,old:String)->String:
	var keys:=values.keys();return str(keys[(keys.find(old)+1)%keys.size()])
func _choose(k:String,v:String)->void:
	if k == "hall_layout":
		if not app._hall.switch_layout(v): return
	else:
		if not app.accounts.set_lobby_choice(k,v):app._toast(app.accounts.last_error);return
		app._apply_hall()
	show_settings("个性化")
func show_records(replays:bool)->void:
	if app.state!="lobby":return
	if replays:
		_show_replays("",0,app.replay_entries())
		return
	app._modal("HallRecords","本地战绩",Vector2(875,482));app._trace("records")
	var rows:=[["army8","八人军争"],["country","国战"]]
	if hall_local_capabilities().get("hulao_practice",false):rows.append([Variants.HULAO_MODE,"虎牢关演练"])
	if hall_local_capabilities().get("midautumn_practice",false):rows.append([Mid.MODE,"幻化中秋演练"])
	for i in rows.size():
		var r:Array=rows[i];var y:=301+i*(51 if rows.size()==4 else 69)
		_text(str(r[1]),24,512,y,224)
		_text("已结算 %d 局"%int(app.accounts.current.progress.get(r[0],0)),23,808,y,258)
	_text("仅显示此账号在本机完成的对局，不读取其他玩家的档案。",18,667,509,640)

func _show_replays(mode:String,page:int,all_rows:Array[Dictionary])->void:
	if app.state!="lobby":return
	app._modal("HallReplays","本地录像",Vector2(1050,628));app._trace("recordings")
	var filters:=[["","全部"],["army8","八人军争"],["country","国战"]]
	if hall_local_capabilities().get("hulao_practice",false):filters.append([Variants.HULAO_MODE,"虎牢关演练"])
	if hall_local_capabilities().get("midautumn_practice",false) or all_rows.any(func(r: Dictionary)->bool:return r.mode==Mid.MODE):
		filters.append([Mid.MODE,"中秋演练"])
	var pitch := 210 if filters.size()==3 else (174 if filters.size()==5 else 194)
	var origin := 667.0 - (filters.size()-1)*pitch*0.5
	var rows:=all_rows.filter(func(row:Dictionary)->bool:return mode.is_empty() or row.mode==mode)
	for i in filters.size():
		var filter:String=filters[i][0]
		var selected:=filter==mode
		var art:="personui_tab_select.png" if selected else "personui_tab.png"
		var b:Button=app._image_button(app._overlay,"ReplayFilter_"+(filter if not filter.is_empty() else "all"),
			filters[i][1],"lobby/ui/"+art,Vector2(origin+pitch*i,224),Vector2(168,52),_show_replays.bind(filter,0,all_rows),filters[i][1])
		b.disabled=selected
	var pages:=maxi(1,ceili(float(rows.size())/REPLAY_PAGE_SIZE))
	page=clampi(page,0,pages-1)
	if rows.is_empty():
		_text("此账号还没有该范围的已结算录像",24,667,400,630).name="ReplayEmpty"
	for i in mini(REPLAY_PAGE_SIZE,rows.size()-page*REPLAY_PAGE_SIZE):
		var row:Dictionary=rows[page*REPLAY_PAGE_SIZE+i]
		var y:=287.0+i*69
		app._tex(app._overlay,"lobby/ui/publicui_setting_btn_bg.png",Vector2(667,y),Vector2(819,58))
		var title:= "八人军争" if row.mode=="army8" else ("1V1至尊" if row.mode==preload("res://content/pc_native_1v1_table.gd").ID else String(Country.OPTIONS.get(row.ruleset,"国战")))
		if row.mode==Variants.HULAO_MODE:title="虎牢关 · 卡牌演练"
		elif row.mode==Mid.MODE:title="幻化中秋 · 卡牌演练"
		elif row.mode==preload("res://content/pc_event_cards.gd").YUANSHOU_MODE:title="统率三军·元狩"
		var name:=_text(title,19,450,y,354)
		name.clip_text=true
		name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var day:=Time.get_datetime_string_from_unix_time(row.finished_at+int(Time.get_time_zone_from_system().bias)*60, true)
		var date_label:=_text(day.left(19),17,725,y-10,204)
		var result:=_text(Archive.result_label(row.result),18,725,y+12,204)
		for label:Label in [name,date_label,result]:
			label.add_theme_color_override("font_color",Color("#ffebc3"))
			label.add_theme_color_override("font_outline_color",Color("#493524"))
			label.add_theme_constant_override("outline_size",3)
		var b:=_button("SavedReplay_"+str(i),"播放",Vector2(966,y),Vector2(123,44),app.open_saved_replay.bind(row.id))
		b.accessibility_name="播放 %s · %s"%[title,day]
		b.set_meta("record_id",row.id)
	_button("ReplayPrevious","上一页",Vector2(466,550),Vector2(132,48),_show_replays.bind(mode,page-1,all_rows)).disabled=page==0
	_text("%d / %d　共 %d 局"%[page+1,pages,rows.size()],18,667,550,224)
	_button("ReplayNext","下一页",Vector2(868,550),Vector2(132,48),_show_replays.bind(mode,page+1,all_rows)).disabled=page+1>=pages
	_text("仅保存在当前本地账号；播放不会改变战绩，也不会改写录像。",17,667,587,750)

func show_landlord()->void:
	if app.state!="lobby":return
	app._modal("LocalLandlordRoom","",Vector2.ZERO,false);app._trace("landlord")
	var room:=LandlordRoom.new()
	app._overlay.add_child(room)
	room.setup(app)

func show_privacy()->void:
	app._modal("LocalPrivacy","本地隐私",Vector2(970,493));app._trace("privacy")
	_text("登录名只用来选择本机存档，不是官方账号认证。",22,667,299,778)
	_text("密码不保存，也不发送；昵称、头像、设置和录像留在本机。",21,667,359,807)
	_text("本地服务只监听 127.0.0.1；不会向其他玩家公开你的资料。",21,667,419,810)
	_text("同一 Windows 用户能读取本地文件；请不要输入真实密码。",19,667,491,804)

func show_resources()->void:
	app._modal("LocalResources","本地资源",Vector2(950,513));app._trace("resources")
	_text("可用头像：%d　　大厅主题：185、186"%Catalog.heads().size(),22,667,279,760)
	_text("离线校验头像图集、菜单和开屏动画，不联网下载。",20,667,333,770)
	var status:=_text("尚未校验",19,667,463,770)
	var b:=_button("VerifyArt","校验本地资源",Vector2(667,400),Vector2(251,56),_verify_art.bind(status))
	b.tooltip_text="按本机导入时记录的 SHA-256 核对"
	_text("在线资源下载暂未开放。",17,667,516,660)

func _verify_art(status:Label)->void:
	var view:Control=app._overlay
	view.get_node("VerifyArt").disabled=true
	var files:Dictionary={};var issues:=0
	for manifest:String in ["ui/source.json","origin-185.json","origin-186.json"]:
		var path:=Catalog.ART+manifest
		var data=JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		var items:Dictionary={}
		if data is Dictionary:items=data.get("output" if manifest.begins_with("ui/") else "art",{})
		if items.is_empty():issues+=1
		for id:String in items:
			if id!=id.get_file() or id.contains(":") or id.contains(".."):issues+=1;continue
			files[Catalog.ART+("ui/" if manifest.begins_with("ui/") else "")+id]=items[id]
	var n:=0
	for path:String in files:
		if not is_instance_valid(view) or app._overlay!=view:return
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=files[path]:issues+=1
		n+=1
		if n%5==0:
			status.text="正在校验　%d / %d"%[n,files.size()];await app.get_tree().process_frame
	if is_instance_valid(view) and app._overlay==view:
		status.text="校验通过：%d 个文件"%n if not issues else "%d 项异常；请从检查点恢复，不会改写现有资源。"%issues
		view.get_node("VerifyArt").disabled=false
