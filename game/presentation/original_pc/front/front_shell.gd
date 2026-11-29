extends Control
const Back := preload("res://presentation/original_pc/front/login_backdrop.gd")
const Boot := preload("res://presentation/original_pc/front/boot_view.gd")
const Archive := preload("res://application/local_replay_archive.gd")
const Accounts := preload("res://application/local_demo_accounts.gd")
const Prefs := preload("res://application/client_preferences.gd")
const SanJun := preload("res://content/pc_event_cards.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Country := preload("res://content/country_catalog.gd")
const Mid := preload("res://content/pc_midautumn_cards.gd")
const Activity := preload("res://presentation/original_pc/front/activity_view.gd")
const Variants := preload("res://content/pc_card_variants.gd")
const Hall := preload("res://presentation/original_pc/front/hall_view.gd")
const Classic := preload("res://presentation/original_pc/front/classic_mode_view.gd")
const Panels := preload("res://presentation/original_pc/front/lobby_panels.gd")
const Season := preload("res://presentation/original_pc/front/season_layer.gd")
const LocalBridge := preload("res://presentation/original_pc/front/local_catalog_link.gd")
const SoundRow := preload("res://presentation/original_pc/front/sound_row.gd")
const FrontAudio := preload("res://presentation/original_pc/front/front_audio.gd")
const RecentAccountsView := preload("res://presentation/original_pc/front/recent_account_panel.gd")
const WelcomeChrome := preload("res://presentation/original_pc/front/welcome_chrome.gd")
const Surface := preload("res://presentation/display_surface.gd")
const BASE := Back.BASE
const MATCH_SETTINGS := preload("res://presentation/settings/settings_page.tscn")
const TABLE := "res://presentation/original_pc/front/demo_match.tscn"
const FONT := "res://assets/local/original_pc/player/wenq.ttf"
const DESIGN := Surface.RETAIL_PC
var accounts := Accounts.new()
var state := ""
var _background: Back
var _hall_back: TextureRect
var _back_layer: Control
var _stage: Control
var _visible_area := Rect2(Vector2.ZERO, DESIGN)
var _page: Control
var _overlay: Control
var _note: Label
var _fade: Tween
var _board: Control
var _mode := ""
var _account: LineEdit
var _password: LineEdit
var _message: Label
var _boot: Boot
var _hall:Hall
var _classic_view: Classic
var _activity_view: Activity
var _classic_entry := Classic.IDENTITY
var _classic_selection: Dictionary = {}
var _return_to_classic := false
var _return_to_activity := false
var _hall_season:=Season.new()
var _panels:=Panels.new()
var _link:=LocalBridge.new()
var _front_audio := FrontAudio.new()
var _welcome_music := 50
var _welcome_theme := ""
var _welcome_chrome: WelcomeChrome
var _fps_caption: Label
var _fps_clock: Timer
var _owns_keep_awake := false
var _previous_keep_awake := false
var _display:=preload("res://presentation/display_controller.gd").new()

func _ready() -> void:
	clip_contents=true
	add_child(_link);_link.start()
	Prefs.live().bind_demo_account()
	_back_layer = Control.new()
	_back_layer.name = "NativeFrontBackdrop"
	_back_layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_back_layer)
	resized.connect(_layout)
	_layout()
	_boot=Boot.new()
	_boot.name="NativeLoading"
	_boot.animate=bool(accounts.last_welcome_options().motion)
	_back_layer.add_child(_boot);_boot.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_front_audio.name="NativeFrontAudio";add_child(_front_audio)
	Prefs.live().audio_changed.connect(_sync_front_audio)
	Prefs.live().battle_hud_changed.connect(_sync_match_hud)
	state="loading"
	_display.name="FrontDisplay";_display.retail_pc=true;add_child(_display)
	_load_front.call_deferred()

func _load_front() -> void:
	await get_tree().process_frame
	if not is_inside_tree():return
	# Paint the loader while the actual welcome resources are prepared. A
	# cache hit may finish immediately; there is no artificial minimum dwell.
	get_tree().create_timer(15.0).timeout.connect(_boot_timed_out)
	$"/root/VisualLoads".prepare(PackedStringArray([
		BASE+"login-sky.jpg", BASE+"dengru.tres", BASE+"enter.mp3",
	]), _finish_front)

func _boot_timed_out() -> void:
	if state=="loading":
		state="load_error"
		_boot.fail("加载开屏素材超时，请重启游戏后重试。")

func _finish_front(_resources: Dictionary) -> void:
	if not is_inside_tree() or state!="loading":return
	# Keep the loaded resources alive during construction of the existing welcome.
	_background=Back.new();_back_layer.add_child(_background);_background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_background.entered.connect(_login_page)
	if not _background.native_ready:
		_background.hide()
		state="load_error"
		_boot.fail("缺少原生开屏素材，请恢复 Demo 检查点。")
		return
	_hall_back=TextureRect.new()
	_hall_back.mouse_filter=MOUSE_FILTER_IGNORE
	_hall_back.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_back_layer.add_child(_hall_back)
	_hall_back.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;_hall_back.set_anchors_and_offsets_preset(PRESET_FULL_RECT);_hall_back.hide()
	_hall_season.name="SeasonalHall";_hall_back.add_child(_hall_season);_hall_season.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_panels.app=self
	_stage=Control.new();_stage.name="NativeFront";_stage.mouse_filter=MOUSE_FILTER_IGNORE;add_child(_stage)
	_boot.hide();_boot.queue_free();_boot=null
	_layout()
	_welcome()

func _layout() -> void:
	if not is_instance_valid(_back_layer) or size.x < 1.0 or size.y < 1.0:
		return
	var pc := Surface.retail_layout(Rect2(Vector2.ZERO, size))
	_back_layer.position = pc.origin
	_back_layer.scale = Vector2.ONE * pc.unit
	_back_layer.size = pc.extent
	var visible_area := Rect2((DESIGN - pc.extent) / 2.0, pc.extent)
	_visible_area = visible_area
	if not is_instance_valid(_stage):
		return
	_stage.size = DESIGN
	_stage.scale = _back_layer.scale
	_stage.position = pc.origin - visible_area.position * pc.unit
	if is_instance_valid(_welcome_chrome):
		_welcome_chrome.position=visible_area.position
		_welcome_chrome.size=visible_area.size
	if is_instance_valid(_hall) and state=="lobby":_hall.relayout(visible_area.size)
	if is_instance_valid(_classic_view) and state=="classic":_classic_view.relayout(visible_area)
	if is_instance_valid(_activity_view) and state=="activity":_activity_view.relayout(visible_area)
	if state=="login" and is_instance_valid(_page):
		_fit_scrim(_page.get_node_or_null("LoginShade") as Control,visible_area)
	if is_instance_valid(_overlay):
		_fit_scrim(_overlay.get_node_or_null("Shade") as Control,visible_area)
		var recent:=_overlay.get_node_or_null("NativeRecentAccounts") as RecentAccountsView
		if recent:recent.relayout(visible_area)
		var person := _overlay.get_node_or_null("NativePersonInfoPane")
		if person:person.relayout(visible_area)
		var collection := _overlay.get_node_or_null("CollectionPane")
		if collection:collection.relayout(visible_area)
		var chat := _overlay.get_node_or_null("HallChatPane")
		if chat:chat.relayout(visible_area)
		var match_settings := _overlay.get_node_or_null("NativeMatchSettings")
		if match_settings:
			match_settings.safe_area = visible_area
			match_settings.arrange()
		var rank:=_overlay.get_node_or_null("HallRankPane")
		if rank:rank.relayout(visible_area)

func _fit_scrim(shade:Control,area:Rect2)->void:
	if not shade:return
	shade.position=area.position;shade.size=area.size

func _tex(where: Node, file: String, center: Vector2, extent: Vector2) -> TextureRect:
	var n:=TextureRect.new();n.mouse_filter=MOUSE_FILTER_IGNORE;n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	var path:=BASE+file
	if ResourceLoader.exists(path): n.texture=load(path)
	n.size=extent;n.position=center-extent/2;where.add_child(n);return n

func _label(where: Node, txt: String, fs: int, center: Vector2, extent: Vector2) -> Label:
	var n:=Label.new();n.text=txt;n.mouse_filter=MOUSE_FILTER_IGNORE;n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if ResourceLoader.exists(FONT):n.add_theme_font_override("font",load(FONT))
	n.add_theme_font_size_override("font_size",fs);n.add_theme_color_override("font_color",Color("#ffefd4"))
	n.add_theme_color_override("font_outline_color",Color("#352723"));n.add_theme_constant_override("outline_size",3)
	where.add_child(n);n.size=extent;n.position=center-extent/2;return n

func _hit(where: Node,id: String,desc: String,c: Vector2,extent: Vector2,cb: Callable,cue:="",tint_on_press:=true) -> Button:
	var b:=Button.new();b.name=id;b.accessibility_name=desc;b.flat=true;b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for st in ["normal","hover","pressed","disabled","focus"]: b.add_theme_stylebox_override(st,StyleBoxEmpty.new())
	where.add_child(b);b.size=extent;b.position=c-extent/2
	if not cue.is_empty():b.pressed.connect(_front_audio.play_cue.bind(cue))
	b.pressed.connect(cb)
	if tint_on_press:
		b.button_down.connect(func()->void:b.self_modulate=Color("#d4bfa2");b.modulate=Color("#d4bfa2"))
		b.button_up.connect(func()->void:b.self_modulate=Color.WHITE;b.modulate=Color.WHITE)
	return b

func _image_button(where:Node,id:String,desc:String,file:String,c:Vector2,extent:Vector2,cb:Callable,words:="",cue:="")->Button:
	var b:=_hit(where,id,desc,c,extent,cb,cue)
	_tex(b,file,extent/2,extent)
	if not words.is_empty():_label(b,words,24,extent/2,extent)
	return b

func _clear(node: Control) -> void:
	if is_instance_valid(node):
		if node.get_parent():node.get_parent().remove_child(node)
		node.queue_free()

func _new_page(key:String) -> Control:
	_close_overlay();_clear(_page)
	if _fade!=null and _fade.is_valid():_fade.kill()
	if is_instance_valid(_note):_clear(_note)
	_note=null;_account=null;_password=null
	_page=Control.new();_page.name=key;_page.size=DESIGN;_page.mouse_filter=MOUSE_FILTER_IGNORE;_stage.add_child(_page)
	state=key;_trace(key);return _page

func _welcome() -> void:
	var p:=_new_page("welcome");_hall_back.hide();_background.show();_background.show_menu(true)
	_welcome_chrome=WelcomeChrome.new()
	_welcome_chrome.name="NativeWelcomeChrome"
	_welcome_chrome.panel_requested.connect(_welcome_info)
	p.add_child(_welcome_chrome)
	_layout()
	var options:=accounts.last_welcome_options()
	_welcome_music=int(options.music)
	_welcome_theme = str(options.theme)
	if not _background.select_theme(options.theme,options.motion):_toast("缺少本地开屏主题资源")
	_sync_front_audio()

func _welcome_info(topic: String) -> void:
	var copy := {
		"notice": ["公告", "当前为青璃杀本地演示。\n可在大厅进入军争和国战，也可查看保存在本机的录像。\n不接入官方匹配、活动公告或付费服务。"],
		"service": ["本地帮助", "进入游戏后请创建一个仅用于本机演示的账号。\n不要填写官方账号或真实密码；本客户端不提供官方客服。\n显示、声音和界面设置可从大厅右下角的「＋」进入。"],
		"age": ["适龄提醒", "画面上的 12+ 标识为原版界面素材。\n建议未成年人在监护人指导下游玩，合理安排游戏时间。"],
	}
	if state!="welcome" or is_instance_valid(_overlay) or not copy.has(topic):return
	if topic in ["notice","service"]:_front_audio.play_cue("TinyButton")
	_modal("WelcomeInfo_"+topic,copy[topic][0])
	var details:=_label(_overlay,copy[topic][1],23,Vector2(667,396),Vector2(645,158))
	details.name="WelcomeInfoText"
	details.add_theme_color_override("font_color",Color("#422b16"))
	details.add_theme_constant_override("outline_size",0)
	(_overlay.get_node("Close") as Button).grab_focus()

func _dim(where:Control) -> ColorRect:
	var shade:=ColorRect.new();shade.color=Color(0.06,0.04,0.035,0.52);shade.mouse_filter=MOUSE_FILTER_STOP;where.add_child(shade)
	return shade

func _form_body(where:Control) -> void:
	_dim(where).name="LoginShade"
	_tex(where,"login-bg.png",DESIGN/2,Vector2(884,531))
	var left:=_tex(where,"login-bg-cr01.png",Vector2(273,220),Vector2(67,213))
	var right:=_tex(where,"login-bg-cr01.png",Vector2(1061,220),Vector2(67,213));right.flip_h=true

func _login_page() -> void:
	_background.show_menu(false);_background.show();_hall_back.hide()
	var p:=_new_page("login");_form_body(p)
	_layout()
	# LoginView's account/password layout: 884 x 531, 375 x 60 fields, 105 spacing; native baked labels.
	_account=_edit(p,"Account",Vector2(662,245),false);_password=_edit(p,"Password",Vector2(662,350),true)
	_tex(p,"login-account-tips.png",Vector2(405,245),Vector2(87,28))
	_tex(p,"login-pwd-tips.png",Vector2(405,350),Vector2(87,28))
	_image_button(p,"RecentAccounts","近期账号","login-btn-choose-account.png",Vector2(828,245),Vector2(33,32),_toggle_recent)
	_password_visibility(p,Vector2(828,350))
	_image_button(p,"LoginSubmit","登录","login-btn-login.png",Vector2(667,480),Vector2(566,178),_submit,"","HugeButtom")
	_image_button(p,"LoginBack","返回","pubbtn_back.png",Vector2(1028,167),Vector2(60,60),_welcome)
	_message=_label(p,"本地演示：输入任意非空账号和密码。请勿使用真实密码。",18,Vector2(667,566),Vector2(760,40))
	_account.text_submitted.connect(func(_t:String)->void:_password.grab_focus())
	_password.text_submitted.connect(func(_t:String)->void:_front_audio.play_cue("HugeButtom");_submit())
	var names:=accounts.recent()
	if not names.is_empty():_account.text=names[0]
	_account.grab_focus()

func _password_visibility(p:Control,eye_center:Vector2)->void:
	# Original LoginView: independent eye and slash, right-aligned 5px apart, expanded touch area.
	var size_px:=Vector2(74,72)
	var hit:=_hit(p,"RevealPassword","显示密码",eye_center-Vector2(0,5),size_px,_toggle_password)
	var center:=eye_center-hit.position
	_tex(hit,"login-cr-show-pwd.png",center,Vector2(34,22))
	_tex(hit,"psw×.png",center-Vector2(1,0),Vector2(26,18)).name="MaskedMark"

func _toggle_password()->void:
	_password.secret=not _password.secret
	var button:=_page.get_node("RevealPassword") as Button
	button.get_node("MaskedMark").visible=_password.secret
	button.accessibility_name="显示密码" if _password.secret else "隐藏密码"

func _edit(p:Control,id:String,c:Vector2,secret:bool)->LineEdit:
	var left:=_tex(p,"public-input-cr-left.png",c+Vector2(-178,0),Vector2(20,60))
	_tex(p,"public-input-cr-middle.png",c,Vector2(340,60))
	_tex(p,"public-input-cr-right.png",c+Vector2(178,0),Vector2(20,60))
	var n:=LineEdit.new();n.name=id;n.secret=secret;n.placeholder_text="本地密码" if secret else "本地账号";n.accessibility_name=n.placeholder_text
	n.context_menu_enabled=false
	for st in ["normal","focus","read_only"]:n.add_theme_stylebox_override(st,StyleBoxEmpty.new())
	n.add_theme_font_override("font",load(FONT));n.add_theme_font_size_override("font_size",24)
	n.add_theme_color_override("font_color",Color("#efe9be"));n.add_theme_color_override("font_placeholder_color",Color("#8b7466"))
	p.add_child(n);n.size=Vector2(302,54);n.position=c-Vector2(170,27);return n

func _toggle_recent() -> void:
	if state!="login" or is_instance_valid(_overlay):return
	var names:=accounts.recent()
	if names.is_empty():_message.text="尚无近期账号";return
	_front_audio.play_cue("Pop")
	if not _password.secret:_toggle_password()
	_modal("RecentAccountsPanel","",Vector2(600,400),false)
	# BaseDlg2 default: no second dark mask. Its full-window touch layer
	# still consumes the click and only dismisses on release.
	var shade:=_overlay.get_node("Shade") as ColorRect
	shade.color=Color.TRANSPARENT
	shade.gui_input.connect(func(event:InputEvent)->void:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			shade.accept_event()
			_close_overlay())
	var panel:=RecentAccountsView.new()
	_overlay.add_child(panel)
	panel.build(self,names,_account.text,_choose_recent)
	_layout()
	panel.focus_first()

func _choose_recent(account:String)->void:
	if account!=_account.text:_password.clear()
	_account.text=account
	_message.text="本地演示：输入任意非空账号和密码。请勿使用真实密码。"
	_front_audio.play_cue("passbutton")
	_close_overlay()
	_password.grab_focus()

func _submit(recover:=false) -> void:
	if state!="login":return
	if not accounts.login(_account.text,_password.text,recover):
		_message.text=accounts.last_error
		if not recover and accounts.last_error.begins_with("档案损坏"):_confirm("保留损坏档案，使用上一份完好记录？",func()->void:_submit(true))
		return
	_password.clear()
	Prefs.live().bind_demo_account(accounts)
	var entry := _new_page("login_loading")
	_background.hide()
	_boot = Boot.new()
	_boot.name = "NativeLoginLoading"
	_boot.lobby_entry = true
	_boot.animate = Prefs.live().motion != "off"
	_back_layer.add_child(_boot)
	_boot.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sync_front_audio()
	_load_lobby.call_deferred(entry.get_instance_id())


func _load_lobby(entry: int) -> void:
	# Leave one drawable frame even when the real hall textures are cached.
	await get_tree().process_frame
	await get_tree().process_frame
	if not _loading_lobby(entry):
		return
	var required := BASE + "lobby.jpg"
	get_tree().create_timer(15.0).timeout.connect(_abort_lobby_load.bind(entry))
	var paths := PackedStringArray([required])
	if str(accounts.current.hall_layout) == "classic":
		for tile: Array in Hall.CLASSIC_MODE_SPECS:
			paths.append(BASE + Hall.UI + "lobby_mode_%s_01.png" % tile[2])
	else:
		for tile: Array in Hall.ANN_MODE_SPECS:
			paths.append(BASE + "dt_btn_moshi%s.png" % tile[2])
	$"/root/VisualLoads".prepare(paths, _finish_lobby_load.bind(entry, required))


func _loading_lobby(entry: int) -> bool:
	return is_inside_tree() and state == "login_loading" and is_instance_valid(_page) and _page.get_instance_id() == entry


func _finish_lobby_load(resources: Dictionary, entry: int, required: String) -> void:
	if not _loading_lobby(entry):
		return
	var background := resources.get(required) as Texture2D
	if background == null:
		_abort_lobby_load(entry)
		return
	_hall_back.texture = background
	_clear(_boot)
	_boot = null
	_lobby(true)


func _abort_lobby_load(entry: int) -> void:
	if not _loading_lobby(entry):
		return
	_clear(_boot)
	_boot = null
	_login_page()
	_message.text = "大厅素材加载失败，请重试。"
	_sync_front_audio()

func _lobby(from_login := false) -> void:
	_background.hide();_hall_back.show()
	var p:=_new_page("lobby")
	_hall=Hall.new();_hall.name="NativeHall";p.add_child(_hall);_hall.setup(self);_layout();_apply_hall();_sync_front_audio()
	if from_login:_hall.play_arrival()

func _apply_hall()->void:
	var id:=str(accounts.current.hall_theme)
	if not _hall_season.configure(id,"hall",Prefs.live().motion!="off"):_toast("缺少本地大厅主题资源")

func _sync_front_audio() -> void:
	if not is_instance_valid(_background) or not _background.native_ready:
		return
	var in_lobby := state in ["lobby","classic","activity"]
	var level:int=Prefs.live().audio_level("music") if in_lobby else _welcome_music
	_front_audio.set_music(in_lobby or state in ["welcome","login"],level, "" if in_lobby else _welcome_theme)

func _profile()->void:_panels.show_profile()
func _lobby_settings()->void:_panels.show_settings()
func _records(replays:bool)->void:_panels.show_records(replays)
func _trace(page_id:String)->void:_link.record(page_id)

func _completed()->int:
	var count:=0
	for value in accounts.current.get("progress",{}).values():count+=int(value)
	return count

func _classic()->void:
	if state=="lobby" and not accounts.current.is_empty(): _show_classic()

func _show_classic()->void:
	_hall_back.hide()
	var p := _new_page("classic")
	_classic_view=Classic.new()
	_classic_view.name="ModeDetailView"
	p.add_child(_classic_view)
	_classic_view.back_requested.connect(_lobby)
	_classic_view.play_requested.connect(func(route: String) -> void:
		if state=="classic": _play(route))
	_classic_view.selection_changed.connect(func(entry: int, section: String) -> void:
		_classic_entry=entry
		_classic_selection[entry]=section)
	_classic_view.cue_requested.connect(_front_audio.play_cue)
	_classic_view.setup(_classic_entry,_classic_selection,Prefs.live().motion!="off",self)
	_layout()
	_sync_front_audio()

func _activity()->void:
	if state=="lobby" and not accounts.current.is_empty() and Activity.available_any(BASE):
		_show_activity()

func _show_activity(detail:=false, mode:="")->void:
	_hall_back.hide()
	var p := _new_page("activity")
	_activity_view=Activity.new()
	_activity_view.name="NativeActivity"
	p.add_child(_activity_view)
	_activity_view.back_requested.connect(_lobby)
	_activity_view.practice_requested.connect(func(id: String)->void:
		if state=="activity":_play(id))
	_activity_view.setup(self,detail,mode)
	_layout()
	_sync_front_audio()

func replay_entries()->Array[Dictionary]:
	return Archive.entries(accounts.replay_dir())

func open_saved_replay(id:String)->void:
	if state!="lobby":return
	var entry:=Archive.read_entry(accounts.replay_dir(),id)
	if entry.has("error"):
		_toast(entry.error)
		return
	_play(entry.mode,true,entry)

func _play(id:String,replay:=false,archived:Dictionary={})->void:
	if accounts.current.is_empty() or id not in ["army8","country",Supreme.ID,Variants.HULAO_MODE,Mid.MODE,SanJun.YUANSHOU_MODE]:_unavailable();return
	if id==Variants.HULAO_MODE and not Activity.available(BASE):_unavailable();return
	if id==Mid.MODE and not replay and not Activity.available_midautumn(BASE):_unavailable();return
	_close_overlay()
	var sc:=load(TABLE) as PackedScene
	if not sc:_unavailable();return
	var host=sc.instantiate()
	_board=host;_board._window_display=_display;add_child(_board);_board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_board.home_requested.connect(_leave);_board.panel_requested.connect(func(tab:String)->void:
		if tab=="options":_battle_settings()
		else:_unavailable())
	_board.restart_requested.connect(func()->void:
		var prompt := "重新选择本模式武将？"
		if id==Variants.HULAO_MODE: prompt = "重新开始本地虎牢关卡牌演练？"
		if id==Mid.MODE: prompt = "重新开始本地幻化中秋卡牌演练？"
		_confirm(prompt,func()->void:
			if id in [Variants.HULAO_MODE,Mid.MODE] and not replay:
				_return_from_board()
			else:_to_hall()
			_play(id)))
	_board.game_finished.connect(func()->void:
		if not accounts.record_finish(id):_toast(accounts.last_error))
	_mode=id
	_return_to_classic=state=="classic" and not replay
	_return_to_activity=state=="activity" and id in [Variants.HULAO_MODE,Mid.MODE] and not replay
	var mode := Army.EIGHT if id=="army8" else (Country.ID if id=="country" else id)
	var ok:bool=_board.open_mode(mode,accounts.replay_dir(),replay,{
		"avatar":accounts.current.get("avatar", ""), "nickname":accounts.current.get("nickname", ""),
	})
	if not ok:_to_hall();_toast("无法启动本地牌桌");return
	if replay:
		var replay_error:String=_board.open_profile_replay() if archived.is_empty() else _board.open_archived_replay(archived.data,archived.ruleset)
		if not replay_error.is_empty():_to_hall();_toast(replay_error);return
	_hall_back.hide();_page.hide();state="match";_sync_front_audio();_trace("replay" if replay else id)
	# Overlays must stay above the live table; empty front canvas lets board input through.
	move_child(_stage,-1)
	_sync_match_hud()

func _leave(ask:bool)->void:
	if ask:_confirm("离开当前牌局？",_return_from_board)
	elif _return_to_classic and is_instance_valid(_board) and _board._page in ["prepare", "picker"]:
		_dispose_board()
		_show_classic()
	else:_return_from_board()

func _return_from_board()->void:
	if _return_to_activity:
		var room := _mode
		_dispose_board()
		_show_activity(true,room)
	else:_to_hall()

func _dispose_board()->void:
	if is_instance_valid(_board):
		_board.hide();_board.demo_active=false;_board.queue_free();_board=null
	_sync_match_hud()
	_mode=""
	_return_to_classic=false
	_return_to_activity=false

func _to_hall()->void:
	_dispose_board()
	_lobby()

func _logout()->void:
	Prefs.live().bind_demo_account()
	accounts.logout();_classic_entry=Classic.IDENTITY;_classic_selection.clear();_welcome()

func _modal(id:String,title:String,extent:=Vector2(760,405),draw_frame:=true)->void:
	_close_overlay()
	_overlay=Control.new();_overlay.name=id;_overlay.size=DESIGN;_overlay.mouse_filter=MOUSE_FILTER_STOP;_stage.add_child(_overlay);_dim(_overlay).name="Shade"
	if draw_frame:
		_tex(_overlay,"login-bg.png",DESIGN/2,extent)
		var top:float=(DESIGN.y-extent.y)/2
		var heading:=_label(_overlay,title,31,Vector2(667,top+85),Vector2(600,55))
		heading.add_theme_color_override("font_color",Color("#422b16"));heading.add_theme_color_override("font_outline_color",Color("#e2cc9a"));heading.add_theme_constant_override("outline_size",2)
		_image_button(_overlay,"Close","返回","pubbtn_back.png",Vector2(667+extent.x/2-64,top+63),Vector2(60,60),_dismiss_overlay)
	_layout()
	if is_instance_valid(_board):
		_board.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
		if is_instance_valid(_board._table):_board._table.set_exit_dialog_open(true)
	# No keyboard input may fall through the modal to the underlying password field or table.
	if is_instance_valid(_page):_page.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED;_page.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
	if is_instance_valid(_background):
		_background.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
		_background.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
	if is_instance_valid(_board):_board.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	get_viewport().gui_release_focus()

func _dismiss_overlay()->void:
	if (_panels.hall_rank_back() or _panels.hall_chat_back() or _panels.hall_header_back()
			or _panels.collection_back() or _panels.profile_back()):return
	_close_overlay()

func _close_overlay()->void:
	var restore_recent_focus:=is_instance_valid(_overlay) and _overlay.name=="RecentAccountsPanel"
	if is_instance_valid(_overlay):_clear(_overlay);_overlay=null
	if is_instance_valid(_page):_page.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED;_page.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_INHERITED
	if is_instance_valid(_background):
		_background.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
		_background.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_INHERITED
	if is_instance_valid(_board):
		_board.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_INHERITED;_board.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
		if is_instance_valid(_board._table) and _board._table._exit_open:_board._table.set_exit_dialog_open(false)
	if restore_recent_focus and state=="login":
		var trigger:=_page.get_node_or_null("RecentAccounts") as Button
		if trigger:trigger.grab_focus()

func _confirm(msg:String,yes:Callable)->void:
	_modal("Confirm",msg)
	_image_button(_overlay,"Accept","确定","dt_btn_moshi01.png",Vector2(545,400),Vector2(190,80),func()->void:_close_overlay();yes.call(),"确定")
	_image_button(_overlay,"Dismiss","取消","dt_btn_moshi04.png",Vector2(781,400),Vector2(190,80),_close_overlay,"取消")

func _sound_rows(where:Control, origin:Vector2)->void:
	var prefs:=Prefs.live()
	var channels := [["effects","游戏音效"],["music","游戏音乐"],["voice","语音（本地）"]]
	for i in channels.size():
		var key:String=channels[i][0]
		var row:=SoundRow.new()
		row.name="Audio_"+key
		where.add_child(row)
		row.position=origin+Vector2(0,79*i)
		row.setup(channels[i][1],prefs.audio_slider_level(key),prefs.audio_enabled(key))
		row.level_changed.connect(func(level:int)->void:prefs.choose_audio_level(key,level))
		row.enabled_changed.connect(func(enabled:bool)->void:prefs.set_audio_enabled(key,enabled))

func _battle_settings()->void:
	_modal("MatchSettings","",Vector2.ZERO,false)
	_overlay.z_index = 400 # Inset paper must cover the board tray and seat effects.
	_trace("match-settings")
	var menu := MATCH_SETTINGS.instantiate()
	menu.name = "NativeMatchSettings"
	menu.qingli_match = true
	menu.safe_area = _visible_area
	menu.close_requested.connect(_dismiss_overlay)
	if is_instance_valid(_board): menu.menu_sound_requested.connect(_board._battle_audio.play_menu)
	menu.return_to_lobby_requested.connect(func()->void:_confirm("离开当前牌局，返回大厅？",_to_hall))
	_overlay.add_child(menu)
	menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# The shared settings layout uses the real board behind the existing scrim.
	menu.get_node("Backdrop").hide()
	var back := menu.get_node("CloseSettings") as TextureButton
	back.texture_normal = load(BASE+"pubbtn_back.png")
	back.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	back.grab_focus()

func _sync_match_hud() -> void:
	var prefs := Prefs.live()
	var running := is_instance_valid(_board) and state=="match"
	if running:
		if not _owns_keep_awake:
			_previous_keep_awake = DisplayServer.screen_is_kept_on()
			_owns_keep_awake = true
		DisplayServer.screen_set_keep_on(prefs.keep_awake)
	elif _owns_keep_awake:
		DisplayServer.screen_set_keep_on(_previous_keep_awake)
		_owns_keep_awake = false
	if not is_instance_valid(_stage): return
	if running and prefs.show_fps:
		if _fps_caption == null:
			_fps_caption = _label(_stage,"",17,Vector2(667,15),Vector2(90,25))
			_fps_caption.name = "NativeMatchFPS"
			_fps_clock = Timer.new()
			_fps_clock.wait_time = 0.5
			add_child(_fps_clock)
			_fps_clock.timeout.connect(_render_match_fps)
		_render_match_fps()
		_fps_caption.show()
		_fps_clock.start()
	elif _fps_caption != null:
		_fps_caption.hide()
		_fps_clock.stop()


func _render_match_fps() -> void:
	_fps_caption.text = "%d FPS" % Engine.get_frames_per_second()


func _exit_tree() -> void:
	if _owns_keep_awake: DisplayServer.screen_set_keep_on(_previous_keep_awake)


func _unavailable()->void: _toast("暂未开放")

func _toast(txt:String)->void:
	if is_instance_valid(_note):_clear(_note)
	if _fade!=null and _fade.is_valid():_fade.kill()
	_note=_label(_stage,txt,28,Vector2(667,362),Vector2(306,70));_note.name="Notice";_note.modulate=Color.WHITE
	var box:=StyleBoxFlat.new();box.bg_color=Color(1,1,1,0.70);box.set_corner_radius_all(9)
	_note.add_theme_stylebox_override("normal",box);_note.add_theme_color_override("font_color",Color("#352b22"));_note.add_theme_constant_override("outline_size",0)
	_fade=create_tween();_fade.tween_interval(0.8);_fade.tween_property(_note,"modulate:a",0,0.35);_fade.tween_callback(_note.queue_free)

func _input(event: InputEvent) -> void:
	# A focused LineEdit consumes cancel before unhandled-key routing.
	if (is_instance_valid(_overlay) and _overlay.name in ["LocalProfile","NativeCollection"]
			and event.is_action_pressed("ui_cancel") and not event.is_echo()):
		_dismiss_overlay()
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent)->void:
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(_overlay):_dismiss_overlay()
		elif state=="lobby" and is_instance_valid(_hall.sheet):_hall.close_drawer()
		elif state=="classic":_lobby()
		elif state=="activity" and is_instance_valid(_activity_view):_activity_view.go_back()
		elif state=="login":_welcome()
		elif state=="match" and is_instance_valid(_board):_board._confirm_leave()
		else:return
		get_viewport().set_input_as_handled()
