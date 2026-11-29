extends Control
## Positions in the native 1334x750 design area. Edge groups track the actual wide viewport; middle stays centred.
const Cat:=preload("res://application/lobby_catalog.gd")
const Prefs:=preload("res://application/client_preferences.gd")
const Nav:=preload("res://presentation/original_pc/front/hall_navigation.gd")
const LayoutMotion := preload("res://presentation/original_pc/front/hall_layout_motion.gd")
const DOUBLE_RELEASE_MS := 350 # LobbyScene L1869–1880, not the OS double-click interval.
const UI:="lobby/ui/"
const PROFILE_UI:="lobby/profile/"
const NAV_UI:="lobby/navigation/"
const DESIGN:=Vector2(1334,750)
# UILobbyMiddleView2026:13–18, 832–842. The 1128×750 root is centered;
# the 750 high inner content loses 16 at the right (center moves left by 8).
const ANN_CONTENT_CENTER := DESIGN / 2 - Vector2(8, 0)
# Stock sprite size/center offset, then stock title size and Cocos (Y-up)
# bottom-center anchor offset/pivot. UILobbyMiddleView2026:43–74, 158–206,
# 328–346, 454–472. Keep the title's position independent of the face.
const ANN_MODE_SPECS := [
	["Classic", "经典场", "04", "jdc", Vector2(250,112), Vector2(-389,-188.6), Vector2(108,34), Vector2(9.7,43), 0.0],
	["Ranked", "排位赛", "03", "pws", Vector2(250,112), Vector2(-153.6,-184.5), Vector2(110,34), Vector2(-3.7,38.4), 0.0],
	["Landlord", "斗地主", "01", "ddz", Vector2(250,112), Vector2(179.3,-184.5), Vector2(108,34), Vector2(8.6,38.2), 0.0],
	["Event", "活动场", "02", "hdc", Vector2(255,112), Vector2(413.3,-188.6), Vector2(108,32), Vector2(-4.1,60), 0.5],
]
# UILobbyMiddleView L11–18, 28–33, 133–138, 292–297, 417–422, 540–545.
# id, title, atlas key, hit/face and frame sizes, parent X anchor, PC offset
# (Y up), title size, title Y above bottom, title Y pivot.
const CLASSIC_MODE_SPECS := [
	["Classic","经典场","jindian",Vector2(404,494),Vector2(404,494),0.0,Vector2(202,0),Vector2(383,76),20.0,0.0],
	["Ranked","排位赛","paiwei",Vector2(310,494),Vector2(310,494),0.5,Vector2(2,0),Vector2(287,76),20.0,0.0],
	["Landlord","斗地主","doudizhu",Vector2(402,250),Vector2(402,250),1.0,Vector2(-201,124),Vector2(388,83),12.0,0.0],
	["Event","活动场","huodong",Vector2(149,252),Vector2(148,250),1.0,Vector2(-328,-120),Vector2(148,84),54.0,0.5],
	["Legend","征战天下","legend",Vector2(269,250),Vector2(256,250),1.0,Vector2(-128,-120),Vector2(269,76),20.0,0.0],
]

# config4/lobby.lua order, filtered down to routes implemented by this local client.
# LobbyMenuDlg:12–31, 707, 731–737, 760–837, 1052–1112.
const DRAWER_ROWS := [
	[2, "我的:", [["LocalRecords", "本地战绩", 5018]]],
	[4, "系统:", [
		["LocalReplays", "本地录像", 4024], ["LobbySettings", "设置", 4014],
		["Resources", "校验本地资源（不联网）", 4051], ["Privacy", "隐私", 4086],
		["Logout", "退出本地账号", 4018]]],
]
const Badges := preload("res://presentation/original_pc/front/hall_badge_reference.gd")
const DRAWER_COLUMNS := 6
const DRAWER_ROW_HEIGHT := 120.0
const DRAWER_SIDE_WIDTH := 120.0
const DRAWER_HEADING_WIDTH := 110.0
const DRAWER_CELL_WIDTH := 86.0
const DRAWER_BUTTON := Vector2(105, 103) # UILBButton:30–31; distinct from cell spacing.
const DRAWER_ART := Vector2(107, 82)
const DRAWER_CORNER := Vector2(214, 134)
const DRAWER_CORNER_VISIBLE := Vector2(114, 134) # extensions.display:40–46 (no notch).
const DRAWER_DISMISS_TOP := 50.0
var app
var left:=Control.new()
var right:=Control.new()
var center:=Control.new()
var _mode_layers: Dictionary[String, Control] = {}
var _mode_layout := ""
var _mode_switch: Tween
var _arrival: Tween
var _arrival_time := 0.0
var _blank_started := false
var _last_blank_release := -1
var _blank_switch_enabled := true
var _top:=Control.new()
var _top_right:=Control.new()
var _bottom_left:=Control.new()
var _bottom_right:=Control.new()
var sheet:Control
var _drawer_motion: Tween
var _drawer_progress := 0.0
var _drawer_closing := false
const DRAWER_DURATION := 0.15
var edge_left:=0.0
var edge_right:=1334.0
var extra_y:=0.0
var nick:Label
var portrait:TextureRect
var _nickname_hit:Button
var _local_activity:Label
var _frame:=Vector2(1334,750)
var _capabilities: Dictionary = {}
var _badge_index: Dictionary = {}
func setup(host)->void:
	app=host;mouse_filter=MOUSE_FILTER_IGNORE
	_top.name="HallTop";_top_right.name="HallTopRight"
	_bottom_left.name="HallBottomLeft";_bottom_right.name="HallBottomRight"
	for n in _groups():n.mouse_filter=MOUSE_FILTER_IGNORE;add_child(n)
	_capabilities=app._panels.hall_local_capabilities()
	_badge_index=Badges.read()
	_blank_switch_enabled = app.accounts.hall_blank_switch_enabled()
	center.name = "HallModes"
	_mode_layout = str(app.accounts.current.hall_layout)
	_chrome()
	center.add_child(_mode_layer(_mode_layout))
	_identity()
	relayout(_frame)

func _groups()->Array[Control]:
	return [left,right,center,_top,_top_right,_bottom_left,_bottom_right]

func relayout(area:Vector2)->void:
	_frame=area;size=area;position=(DESIGN-area)/2
	edge_left=0.0;edge_right=area.x;extra_y=(area.y-750)/2
	left.position=Vector2(0,extra_y);right.position=Vector2(area.x-1334,extra_y)
	center.position=(area-DESIGN)/2
	if _mode_layers.has("classic"): _fit_classic_modes(_mode_layers["classic"])
	# LobbyScene:2043–2053. Top and bottom layers follow the viewport edges
	# independently of the middle page (not just a center translation).
	_place_entry_rails()
	if _arrival != null:
		LayoutMotion.apply_arrival(_mode_layer(_mode_layout),_mode_layout,_arrival_time,_frame.x)
	if is_instance_valid(sheet):_layout_drawer()

func play_arrival() -> void:
	if Prefs.live().motion == "off" or _arrival != null: return
	var layer := _mode_layer(_mode_layout)
	var duration := LayoutMotion.arrival_end(_mode_layout)
	_mode_input(layer,false)
	_arrival = create_tween()
	_sample_arrival(0.0)
	_arrival.tween_method(_sample_arrival,0.0,duration,duration)
	_arrival.finished.connect(_finish_arrival)

func _sample_arrival(secs: float) -> void:
	_arrival_time = secs
	_place_entry_rails()
	LayoutMotion.apply_arrival(_mode_layer(_mode_layout),_mode_layout,secs,_frame.x)

func _place_entry_rails() -> void:
	# StartAnim3's top/bottom MoveBy runs independently of the middle.
	var moving := _arrival != null and _arrival_time < LayoutMotion.CHROME_DURATION
	var shift := LayoutMotion.CHROME_TRAVEL * (1.0-_arrival_time/LayoutMotion.CHROME_DURATION) if moving else 0.0
	_top.position=Vector2(0,-shift)
	_top_right.position=Vector2(_frame.x-DESIGN.x,-shift)
	_bottom_left.position=Vector2(0,_frame.y-DESIGN.y+shift)
	_bottom_right.position=_frame-DESIGN+Vector2(0,shift)
	for rail in [_top,_top_right,_bottom_left,_bottom_right]:
		_mode_input(rail,not moving)
	left.visible = _arrival == null or _arrival_time >= LayoutMotion.LEFT_REVEAL

func _finish_arrival() -> void:
	_arrival = null
	_place_entry_rails()
	var layer := _mode_layer(_mode_layout)
	LayoutMotion.reset(layer)
	_mode_input(layer,true)

func _t(n:Control,id:String,c:Vector2,sz:Vector2)->TextureRect:return app._tex(n,UI+id+".png",c,sz)
func _word(n:Control,s:String,fs:int,c:Vector2,sz:Vector2)->Label:return app._label(n,s,fs,c,sz)
func _btn(n:Control,id:String,desc:String,c:Vector2,sz:Vector2,cb:=Callable(),cue:="")->Button:
	return app._hit(n,id,desc,c,sz,cb if cb.is_valid() else app._unavailable,cue)
func _art_btn(n:Control,id:String,desc:String,art:String,c:Vector2,sz:Vector2,cb:=Callable(),bg:=true,cue:="")->Button:
	var b:=_btn(n,id,desc,c,sz,cb,cue)
	if bg:_t(b,"lobbyui_btn_bg2",sz/2,Vector2(sz.y,sz.y))
	_t(b,art,sz/2,sz);return b
func _corner(n:Control,id:String,desc:String,x:float,art:String,cb:Callable,mirrored:bool,cue:="")->void:
	# The button frame occupies only the outer part of the wider ornament.
	var frame:=_t(n,"pub_corner_bg",Vector2(x+(38 if mirrored else -38),695),Vector2(214,134));frame.flip_h=not mirrored
	var b:=_btn(n,id,desc,Vector2(x,706),Vector2(85,88),cb,cue);_t(b,art,b.size/2,Vector2(51,51))

func _identity()->void:
	# LobbyScene:5516–5586. All extents are the logical atlas frame lengths.
	var plate:=_t(_top,"lobby_userinfo_bg2",Vector2(264,68),Vector2(528,136))
	plate.name="ProfilePlate"
	# ChrLightsPanel:29–38 keeps a 690x36 red backing (40% solid, 60% fade).
	# Local progress is not a server rank or package entitlement.
	_local_activity=_local_profile_ribbon()
	var frame:=_t(_top,"lobby_userinfo_head_bg",Vector2(53,54),Vector2(90,90))
	frame.name="ProfileAvatarFrame"
	portrait=TextureRect.new();portrait.name="ProfilePortrait"
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.mouse_filter=MOUSE_FILTER_IGNORE
	_top.add_child(portrait);portrait.position=Vector2(9,10);portrait.size=Vector2(88,88)
	_btn(_top,"ProfileAvatar","打开本地个人资料",Vector2(54,55),Vector2(90,90),app._profile)
	# Keep the original name slot. There is no gender stored in the local account.
	nick=_word(_top,"",22,Vector2(0,18),Vector2(203,30))
	nick.name="ProfileNickname";nick.position=Vector2(163,3)
	nick.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	nick.clip_text=true;nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	nick.add_theme_color_override("font_color",Color.WHITE)
	nick.add_theme_constant_override("outline_size",0)
	_nickname_hit=_btn(_top,"ProfileName","打开本地个人资料",Vector2.ZERO,Vector2(20,30),app._profile)
	# 5588–5622: this is a double-XP purchase glyph, not a disclosure arrow.
	var boost:=app._tex(_top,PROFILE_UI+"more_better_gray.png",Vector2(415,18),Vector2(76,36)) as TextureRect
	boost.name="UnavailableXPBoost"
	boost.mouse_filter=MOUSE_FILTER_PASS
	boost.tooltip_text="原版双倍经验入口；本机不提供购买或账号等级。"
	_btn(boost,"HeaderXPStatus","双倍经验（离线）",boost.size/2,boost.size,app._panels.show_hall_header_service.bind("xp"),"MidButton")
	var local:=_word(_top,"本地",22,Vector2(337,18),Vector2(60,30))
	local.name="LocalProfileScope"
	local.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	local.add_theme_color_override("font_color",Color("#f3d88c"))
	local.add_theme_constant_override("outline_size",0)
	# The original limits the display nickname (LobbyScene:5530); reserve the
	# extra local-only scope badge before measuring or clipping its neighbour.
	nick.size.x = local.position.x - nick.position.x - 8
	_account_bar("MembershipStatus",Vector2(609.4,31.5),false)
	_account_bar("YuanBaoStatus",Vector2(811,31.5),true)
	_profile_lights()
	refresh_identity()

func _profile_lights()->void:
	var rank:=_btn(_top,"ProfileRankStatus","官阶未同步，查看个人资料",Vector2(172,76),Vector2(139,30),app._profile,"MidButton")
	var text:=_word(rank,"官阶未同步",17,rank.size/2,rank.size)
	text.add_theme_color_override("font_color",Color("#eed1a3"))
	rank.tooltip_text="原版栏位只显示官方官阶。点这里打开个人信息；独立官阶路线在大厅右下方。"
	if not _badge_index.is_empty():
		Badges.mount_hall(app,_top,_badge_index.hall,func(id:int)->void:app._panels.show_profile(true,id))
	else:
		var empty:=_word(_top,"武将包徽章未同步",16,Vector2(392,76),Vector2(190,28))
		empty.name="BadgeReferenceUnavailable"

func _local_profile_ribbon()->Label:
	var band:=TextureRect.new()
	band.name="ProfileRibbon";band.mouse_filter=MOUSE_FILTER_IGNORE
	var fade:=Gradient.new()
	fade.offsets=PackedFloat32Array([0.0,0.4,1.0])
	fade.colors=PackedColorArray([Color8(162,59,26,102),Color8(162,59,26,102),Color8(162,59,26,0)])
	var ink:=GradientTexture2D.new()
	ink.gradient=fade;ink.width=690;ink.height=36
	band.texture=ink
	_top.add_child(band);band.position=Vector2(0,61)
	var label:=_word(band,"",13,Vector2(163,47),Vector2(136,24))
	label.name="LocalActivitySummary";label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	return label

func _account_bar(id:String,at:Vector2,coins:bool)->void:
	# LobbyScene:5627–5655 + YuanBaoInfoBar style 1: 202x45, plus right inset 22.
	# Show the original shelf shape without creating a local VIP level or wallet.
	var bar:=app._tex(_top,PROFILE_UI+"lobby_top_btn1.png",at,Vector2(202,45)) as TextureRect
	bar.name=id
	bar.mouse_filter=MOUSE_FILTER_PASS
	bar.tooltip_text="本地演示不接入"+("官方元宝或充值。" if coins else "官方会员等级或购买。")
	if coins:_t(bar,"lobbyui_item_yuanbao",Vector2(33.5,22.5),Vector2(37,33))
	else:
		var title:=app._tex(bar,PROFILE_UI+"vip_txt_huiyuan.png",Vector2(53,22.5),Vector2(51,27.6)) as TextureRect
		title.modulate=Color("#e3d8c1")
	var dash:=_word(bar,"—",22,Vector2(92,22.5),Vector2(50,30))
	dash.name="NoServerValue";dash.add_theme_constant_override("outline_size",0)
	var plus:=app._tex(bar,PROFILE_UI+"pub_btn_plus.png",Vector2(152.5,22.5),Vector2(55,49)) as TextureRect
	plus.modulate=Color(0.73,0.71,0.66,0.68)
	var action:=_btn(bar,"HeaderWalletStatus" if coins else "HeaderMembershipStatus",
		"元宝（离线）" if coins else "会员（离线）",bar.size/2,bar.size,
		app._panels.show_hall_header_service.bind("wallet" if coins else "membership"),"MidButton")
	action.tooltip_text=bar.tooltip_text

func _chrome()->void:
	# The last badge row can reach the old local Records strip at the design ratio.
	var badge_preview:=not _badge_index.is_empty()
	var task_center:=Vector2(118 if badge_preview else 199,153)
	var task_width:=222.0 if badge_preview else 384.0
	_t(left,"pub_red_bg1",task_center,Vector2(task_width,51))
	_word(left,"任务",19,Vector2(52,153),Vector2(78,38))
	_word(left,"本地战绩" if badge_preview else "本地对局　·　战绩",19,
		Vector2(147 if badge_preview else 230,153),Vector2(116 if badge_preview else 242,40))
	_btn(left,"Task","查看本地战绩",task_center,Vector2(task_width-10,54),app._records.bind(false))
	for i in Nav.LEFT.size():
		var row: Dictionary=Nav.LEFT[i]
		var art: String=row.art
		var b:=_btn(left,row.id,row.label+"（未接入）",Vector2(49,240+97*i),Vector2(88,85),_nav_action(row),"MidButton")
		_t(b,"lobbyui_btn_bg2",b.size/2,Vector2(85,85)).modulate=Color(0.76,0.70,0.64)
		var folder:=NAV_UI if row.id in ["Union","Video"] else UI
		app._tex(b,folder+art+".png",b.size/2,Vector2(88,85)).modulate=Color(0.75,0.69,0.62)
		b.tooltip_text=row.reason
		b.set_meta("source_route",row.source)
	_top_navigation()
	# No current official feed: do not carry last November's static billboard,
	# official gifts or claims into the offline branch.
	_corner(_bottom_left,"HallChat","打开聊天频道",45,"pubbtn_chat",app._panels.show_hall_chat,false,"HugeButtom")
	_local_dock()
	_bottom_navigation()
	_corner(_bottom_right,"HallPlus","大厅更多功能",1290,"pubbtn_menu",open_drawer,true,"HugeButtom")

func _top_navigation()->void:
	var rows:=Nav.visible_top(_capabilities)
	for i in rows.size():
		var row:=rows[i]
		var b:=_btn(_top_right,row.id,row.label,Nav.top_center(DESIGN.x,i),Nav.TOP_SIZE,_nav_action(row),"MidButton")
		_t(b,"lobbyui_btn_bg",b.size/2,Nav.TOP_SIZE)
		app._tex(b,NAV_UI+row.art+".png",b.size/2,Vector2(96,70))
		if row.id=="HallNotice":
			var local:=_word(b,"本地",14,Vector2(35,68),Vector2(42,20))
			local.add_theme_color_override("font_color",Color("#fff1cf"))
		b.set_meta("slot",i)
		b.tooltip_text="只显示本机可用功能，不读取官方公告或账号红点。"

func _bottom_navigation()->void:
	for i in Nav.BOTTOM.size():
		var row: Dictionary=Nav.BOTTOM[i]
		var active:=Nav.allows(row,_capabilities)
		var b:=_btn(_bottom_right,row.id,row.label if active else row.label+"（未接入）",
			Nav.bottom_center(DESIGN.x,DESIGN.y,i),Nav.BOTTOM_SIZE,_nav_action(row),"MidButton")
		var face:=_t(b,"lobby_menu_bg",b.size/2,Vector2(105,101))
		var folder:=NAV_UI if row.id in ["Characters","Skins","OfficialRank"] else UI
		var icon: TextureRect=app._tex(b,folder+"icon-"+str(row.icon)+".png",b.size/2,Vector2(101,86))
		if not active:
			face.modulate=Color(0.65,0.59,0.52)
			icon.modulate=Color(0.86,0.79,0.71)
		b.set_meta("source_route",row.source)
		b.set_meta("local_available",active)
		b.tooltip_text=row.get("active_hint","浏览已安装的本机图鉴；不显示官方收藏状态。") if active else row.reason

func _local_dock()->void:
	if not _capabilities.get("local_records",false):return
	# Retain the native dock footprint, not the unrelated Dreams/Treasure activities.
	_t(_bottom_left,"lobby_lb_enter_bg",Vector2(326,701),Vector2(453,101))
	for i in 2:
		var id: String=["DockRecords","DockReplays"][i]
		var title: String=["本地战绩","本地录像"][i]
		var b:=_btn(_bottom_left,id,title,Vector2(215+222*i,701),Vector2(212,86),app._records.bind(i==1),"MidButton")
		_t(b,"lobby_menu_bg",b.size/2,Vector2(203,84))
		_t(b,"icon-"+str([5018,4024][i]),Vector2(53,43),Vector2(95,77))
		_word(b,title,21,Vector2(143,44),Vector2(115,44))

func _nav_action(row: Dictionary)->Callable:
	match str(row.id):
		"HallNotice":return app._panels.show_hall_notice
		"OfficialRank":
			if Nav.allows(row,_capabilities): return app._panels.show_hall_rank
		"Characters","Skins":
			if Nav.allows(row,_capabilities): return app._panels.show_collection.bind(row.id=="Skins")
	return app._panels.show_hall_unavailable.bind(str(row.label),str(row.get("reason","这项官方服务未接入。")))

func refresh_identity()->void:
	nick.text=str(app.accounts.current.nickname);portrait.texture=Cat.face(str(app.accounts.current.avatar))
	var font:=nick.get_theme_font("font")
	var width:=font.get_string_size(nick.text,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	_nickname_hit.position=nick.position
	_nickname_hit.tooltip_text=nick.text
	_nickname_hit.size=Vector2(clampf(ceilf(width)+4,20,nick.size.x),nick.size.y)
	_local_activity.text="本地对局 · 已结算 %d 局"%app._completed()
func _mode_layer(style: String) -> Control:
	if _mode_layers.has(style): return _mode_layers[style]
	var layer := Control.new()
	layer.name = "ClassicModes" if style == "classic" else "AnniversaryModes"
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	_modes(layer, style)
	LayoutMotion.capture(layer)
	_mode_layers[style] = layer
	return layer

func _modes(layer: Control, style: String) -> void:
	if style == "classic":
		var root_width := _classic_content_width()
		for row: Array in CLASSIC_MODE_SPECS:
			var z: Vector2 = row[3]
			var offset: Vector2 = row[6]
			var c := Vector2(_classic_mode_x(root_width,row[5],offset.x),DESIGN.y/2-offset.y)
			var b := _mode_button(layer,row[0],row[1],c,z)
			var art := b.get_node("ModeArt") as Control
			var prefix := "lobby_mode_" + String(row[2]) + "_"
			_t(art,prefix+"01",z/2,z).name = "ModeFace"
			_t(art,prefix+"02",z/2,row[4]).name = "ModeFrame"
			var title_size: Vector2 = row[7]
			var at := Vector2(z.x/2,z.y-float(row[8])+(float(row[9])-0.5)*title_size.y)
			# The alternate beginner title is a distinct hidden asset, not the default.
			var title: TextureRect = app._tex(art,NAV_UI+prefix+"03_1.png",at,title_size) if row[0]=="Ranked" \
				else _t(art,prefix+"03",at,title_size)
			title.name = "RankTitle" if row[0]=="Ranked" else "ModeTitle"
			_annotate_mode(b,row[0],art)
		return
	for row: Array in ANN_MODE_SPECS:
		var z: Vector2 = row[4]
		var b := _anniversary_button(layer, row[0], row[1], _anniversary_center(row[5]), z,
			"dt_btn_moshi"+str(row[2])+".png")
		var art := b.get_node("ModeArt") as Control
		var title_size: Vector2 = row[6]
		var anchor_offset: Vector2 = row[7]
		var title_center := Vector2(z.x/2 + anchor_offset.x,
			z.y - anchor_offset.y + (float(row[8])-0.5)*title_size.y)
		var title := app._tex(art,"dt_img_moshi_"+str(row[3])+".png",title_center,title_size) as TextureRect
		title.name = "ModeTitle"
		_annotate_mode(b,row[0],art)
	# Keep the original neutral mount, but never invent official rank and level.
	var medal := _anniversary_button(layer, "RankMedal","段位未接入",_anniversary_center(Vector2(12.5,-183.7)),
		Vector2(152,145),UI+"dt_btn_duanweidi.png","Ranked") # GUI:783–792
	_word(medal.get_node("ModeArt"),"未接入",20,medal.size/2,Vector2(105,40))
	medal.tooltip_text="本地不读取官方排位段位"
	var legend := _anniversary_button(layer, "Legend","征战天下",_anniversary_center(Vector2(406,16.9)),
		Vector2(250,120),UI+"dt_zztx_pic_25.png") # GUI:537–546
	var legend_art := legend.get_node("ModeArt") as Control
	_word(legend_art,"征战天下",21,legend.size/2,Vector2(148,38))
	_annotate_mode(legend,"Legend",legend_art)
	# The second tile only exists with a real recommended activity.

func _classic_content_width() -> float:
	# LobbyMiddleView:56–77. Original Windows has no notch inset.
	# Expand the root at wide aspect, rather than scaling up the individual art.
	var extra := minf((_frame.x-DESIGN.x)/DESIGN.x*1128.0,_frame.x/DESIGN.x*60.0) if _frame.x>DESIGN.x else 0.0
	return 1128.0 + extra

func _classic_mode_x(root_width: float, anchor: float, offset: float) -> float:
	return (DESIGN.x-root_width)/2 + (root_width-16.0)*anchor + offset

func _fit_classic_modes(layer: Control) -> void:
	var root_width := _classic_content_width()
	for row: Array in CLASSIC_MODE_SPECS:
		var tile := layer.get_node(row[0]) as Control
		var offset: Vector2 = row[6]
		var rest: Vector2 = tile.get_meta("switch_rest")
		rest.x = _classic_mode_x(root_width,row[5],offset.x)-tile.size.x/2
		tile.set_meta("switch_rest",rest)
		# Only Y is animated for classic. Relayout X without disturbing that course.
		tile.position.x = rest.x

func switch_layout(style: String) -> bool:
	if _arrival != null or _mode_switch != null or style == _mode_layout or not Cat.CHOICES.hall_layout.has(style): return false
	if not app.accounts.set_lobby_choice("hall_layout",style):
		app._toast(app.accounts.last_error)
		return false
	_reset_blank_gesture()
	var old := _mode_layer(_mode_layout)
	var next := _mode_layer(style)
	var previous := _mode_layout
	_mode_layout = style
	if Prefs.live().motion == "off":
		center.remove_child(old)
		center.add_child(next)
		LayoutMotion.reset(next)
		return true
	# LobbyScene L1914–1962. The old root remains over the initially transparent
	# new root, but neither half-visible copy should accept keyboard or mouse.
	_mode_input(old,false)
	_mode_input(next,false)
	LayoutMotion.apply(old,previous,false,0.0)
	LayoutMotion.apply(next,style,true,0.0)
	next.hide()
	center.add_child(next)
	center.move_child(next,0)
	_mode_switch = create_tween()
	_mode_switch.tween_method(_sample_layout_switch.bind(old,next,previous,style),0.0,
		LayoutMotion.ENTER_DELAY + LayoutMotion.enter_end(style),LayoutMotion.ENTER_DELAY + LayoutMotion.enter_end(style))
	_mode_switch.finished.connect(_finish_layout_switch.bind(old,next))
	return true

func _sample_layout_switch(t: float, old: Control, next: Control, previous: String, style: String) -> void:
	if t >= LayoutMotion.EXIT_END:
		old.hide()
	else:
		LayoutMotion.apply(old,previous,false,t)
	if t >= LayoutMotion.ENTER_DELAY:
		if not next.visible:
			next.show()
			center.move_child(next,-1)
		LayoutMotion.apply(next,style,true,t-LayoutMotion.ENTER_DELAY)

func _finish_layout_switch(old: Control, next: Control) -> void:
	center.remove_child(old)
	old.show()
	LayoutMotion.reset(old)
	_mode_input(old,true)
	LayoutMotion.reset(next)
	_mode_input(next,true)
	_mode_switch = null

func _mode_input(layer: Control, enabled: bool) -> void:
	layer.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if enabled else MOUSE_BEHAVIOR_DISABLED
	layer.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if enabled else FOCUS_BEHAVIOR_DISABLED

func set_blank_switch_enabled(enabled: bool) -> bool:
	if not app.accounts.set_hall_blank_switch_enabled(enabled):
		app._toast(app.accounts.last_error)
		return false
	_blank_switch_enabled = enabled
	_reset_blank_gesture()
	return true

func _reset_blank_gesture() -> void:
	_blank_started = false
	_last_blank_release = -1

func _input(event: InputEvent) -> void:
	# The PC listener observes the full scene without swallowing other input.
	# Desktop touch already dispatches OS mouse emulation when enabled; don't count twice.
	var mouse := event as InputEventMouseButton
	if not mouse or mouse.button_index != MOUSE_BUTTON_LEFT or not is_visible_in_tree(): return
	if not _blank_switch_enabled or _arrival != null or _mode_switch != null or app.state != "lobby" \
			or is_instance_valid(sheet) or is_instance_valid(app._overlay):
		_reset_blank_gesture()
		return
	var blank := _is_hall_blank(mouse.position)
	if mouse.pressed:
		_blank_started = blank
		if not blank: _last_blank_release = -1
		return
	if not _blank_started or not blank or mouse.canceled:
		_reset_blank_gesture()
		return
	_blank_started = false
	var now := Time.get_ticks_msec()
	if _last_blank_release >= 0 and now-_last_blank_release <= DOUBLE_RELEASE_MS:
		switch_layout("classic" if _mode_layout == "anniversary" else "anniversary")
	else:
		_last_blank_release = now

func _is_hall_blank(where: Vector2) -> bool:
	if not get_viewport().get_visible_rect().has_point(where): return false
	# Unlike a sprite hit test, this matches each live button's stable Godot rect,
	# including edge rails and the scaled/letterboxed center's viewport transform.
	for hit: BaseButton in find_children("*","BaseButton",true,false):
		if hit.is_visible_in_tree() and Rect2(Vector2.ZERO,hit.size).has_point(
				hit.get_global_transform_with_canvas().affine_inverse()*where): return false
	return true

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT: _reset_blank_gesture()

func _exit_tree() -> void:
	for layer: Control in _mode_layers.values():
		if is_instance_valid(layer) and not layer.get_parent(): layer.free()

func _anniversary_center(cocos: Vector2) -> Vector2:
	return ANN_CONTENT_CENTER + Vector2(cocos.x,-cocos.y)

func _anniversary_button(layer: Control, id: String, desc: String, at: Vector2, extent: Vector2,
		face: String, route := "") -> Button:
	var b := _mode_button(layer,id,desc,at,extent,route)
	var art := b.get_node("ModeArt") as Control
	var sprite := app._tex(art,face,extent/2,extent) as TextureRect
	sprite.name = "ModeFace"
	return b

func _mode_button(layer: Control, id: String, desc: String, at: Vector2, extent: Vector2,
		route := "") -> Button:
	var b: Button = app._hit(layer,id,desc,at,extent,_mode_action(id if route.is_empty() else route),
		"HugeButtom",false)
	# Center the complete stock art while keeping the authored input rect stable.
	# Keep Godot's same-button release/cancel and accessible hit area.
	var art := Control.new()
	art.name = "ModeArt"
	art.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(art)
	art.size = extent
	art.pivot_offset = extent / 2
	b.button_down.connect(_pulse_mode_art.bind(art))
	return b

func _pulse_mode_art(art: Control) -> void:
	if art.has_meta("press_motion"):
		var old := art.get_meta("press_motion") as Tween
		if old and old.is_valid(): old.kill()
	if Prefs.live().motion == "off":
		art.scale = Vector2.ONE
		return
	# LobbyMiddleView L545–567 and LobbyMiddleView2026 L692–709, 719–733.
	var pulse := art.create_tween()
	art.set_meta("press_motion",pulse)
	pulse.tween_property(art,"scale",Vector2.ONE*0.95,0.1)
	pulse.tween_interval(0.1)
	pulse.tween_property(art,"scale",Vector2.ONE,0.1)
	pulse.finished.connect(func() -> void: art.remove_meta("press_motion"))

func _annotate_mode(b:Button,id:String,art: Control = null)->void:
	var row: Dictionary=Nav.MODES[id]
	b.set_meta("source_route",row.source)
	if id=="Classic":return
	if id=="Landlord" and Nav.allows(row,_capabilities):
		b.tooltip_text="欢乐斗地主：可预览场次、体验本地叫倍与本地开局准备；不连接原服开战。"
		b.accessibility_description=b.tooltip_text
		return
	if id=="Event" and Nav.allows(row,_capabilities):
		b.tooltip_text="活动场：仅本机有虎牢关卡牌演练，没有原版当期活动服务。"
		b.accessibility_description=b.tooltip_text
		return
	b.tooltip_text=str(row.get("reason","此入口尚未接入本地。"))
	b.accessibility_description=b.tooltip_text
	var left: float=maxf(2.0,b.size.x-83.0)
	var corner:=Vector2(left+39.0,20)
	var note:=_word(art if art else b,"未接入",16,corner,Vector2(78,24))
	var plate:=StyleBoxFlat.new()
	plate.bg_color=Color("#251e14df")
	plate.set_corner_radius_all(3)
	note.add_theme_stylebox_override("normal",plate)

func open_drawer(animated := true) -> void:
	_reset_blank_gesture()
	if is_instance_valid(sheet):
		return
	app._close_overlay()
	get_viewport().gui_release_focus()
	for group in _groups():
		group.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		group.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_drawer_progress = 0.0
	_drawer_closing = false
	sheet = Control.new()
	sheet.name = "HallDrawer"
	add_child(sheet)

	var shade := ColorRect.new()
	shade.name = "Dim"
	shade.color = Color(0, 0, 0, 178.0 / 255)
	shade.mouse_filter = MOUSE_FILTER_STOP
	sheet.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(_drawer_pointer.bind(shade))

	var panel := Control.new()
	panel.name = "Panel"
	panel.mouse_filter = MOUSE_FILTER_STOP
	sheet.add_child(panel)
	panel.gui_input.connect(_drawer_pointer.bind(panel))
	var art := NinePatchRect.new()
	art.name = "Backdrop"
	art.mouse_filter = MOUSE_FILTER_IGNORE
	var frame_path: String = app.BASE + UI + "lobby_menu_box_bg.png"
	if ResourceLoader.exists(frame_path):
		art.texture = load(frame_path)
		# Default Cocos Scale9Sprite cap insets are the center third of the source.
		var caps := (art.texture.get_size() / 3.0).round()
		art.patch_margin_left = int(caps.x)
		art.patch_margin_right = int(caps.x)
		art.patch_margin_top = int(caps.y)
		art.patch_margin_bottom = int(caps.y)
	panel.add_child(art)

	for row: Array in DRAWER_ROWS:
		var category: int = row[0]
		var heading := _word(panel, row[1], 30, Vector2.ZERO, Vector2(DRAWER_HEADING_WIDTH, 40))
		heading.name = "Heading%d" % category
		heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		heading.add_theme_color_override("font_color", Color8(132, 115, 95))
		heading.add_theme_constant_override("outline_size", 0)
		if category != 4:
			var rule := ColorRect.new()
			rule.name = "Rule%d" % category
			rule.mouse_filter = MOUSE_FILTER_IGNORE
			rule.color = Color(132.0 / 255, 115.0 / 255, 95.0 / 255, 0.5)
			panel.add_child(rule)
		for data: Array in row[2]:
			var id: String = data[0]
			var cb: Callable
			match id:
				"LobbySettings": cb = app._lobby_settings
				"LocalRecords": cb = app._records.bind(false)
				"LocalReplays": cb = app._records.bind(true)
				"Resources": cb = app._panels.show_resources
				"Privacy": cb = app._panels.show_privacy
				"Logout": cb = app._confirm.bind("退出当前本地账号？", app._logout)
			# UILBButton:102–169 listens to the icon, not to the full slot.
			var slot := Control.new()
			slot.name = "Slot" + id
			slot.size = DRAWER_BUTTON
			slot.mouse_filter = MOUSE_FILTER_IGNORE
			panel.add_child(slot)
			_t(slot, "lobby_menu_bg", DRAWER_BUTTON / 2, DRAWER_ART)
			var button := _btn(slot, id, data[1], DRAWER_BUTTON / 2, DRAWER_ART, cb, "MidButton")
			button.tooltip_text = data[1]
			_t(button, "icon-%d" % int(data[2]), DRAWER_ART / 2, DRAWER_ART)

	# Native corner frame extends 100 design px outside the right edge; its
	# visible portion is clickable, including the crest above the cross itself.
	var cross := _btn(panel, "DrawerClose", "收起更多功能", Vector2.ZERO, DRAWER_CORNER_VISIBLE, close_drawer)
	cross.tooltip_text = "收起"
	_paint_drawer_corner(cross)
	_layout_drawer()
	if animated:
		_animate_drawer(1.0)
	else:
		_set_drawer_progress(1.0)
	app._trace("drawer")

func _paint_drawer_corner(parent: Control) -> void:
	_t(parent, "pub_corner_bg", DRAWER_CORNER / 2, DRAWER_CORNER)
	_t(parent, "pubbtn_close", Vector2(70, DRAWER_CORNER.y - 50), Vector2(42, 44))

func _drawer_pointer(event: InputEvent, target: Control) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	target.accept_event()
	if event.pressed or _drawer_closing:
		return
	var panel := sheet.get_node("Panel") as Control
	var in_sheet: Vector2 = sheet.get_global_transform().affine_inverse() * (target.get_global_transform() * event.position)
	# LobbyMenuDlg:1234–1242. Interpret the release location, not the node
	# holding the press; the ornamental 50 px top band is outside the body.
	var body_top := _frame.y - panel.size.y + DRAWER_DISMISS_TOP
	if in_sheet.x < 0.0 or in_sheet.x > _frame.x or in_sheet.y < body_top or in_sheet.y > _frame.y:
		close_drawer()

func _layout_drawer() -> void:
	sheet.size = _frame
	var panel := sheet.get_node("Panel") as Control
	var total_rows := 0
	for row: Array in DRAWER_ROWS:
		total_rows += ceili(float(row[2].size()) / DRAWER_COLUMNS)
	panel.size = Vector2(_frame.x, DRAWER_ROW_HEIGHT * total_rows)
	_set_drawer_progress(_drawer_progress)
	var bg := panel.get_node("Backdrop") as NinePatchRect
	bg.size = panel.size
	var content_w := panel.size.x - 2.0 * DRAWER_SIDE_WIDTH
	var gap := (content_w - DRAWER_HEADING_WIDTH - DRAWER_COLUMNS * DRAWER_CELL_WIDTH) / (DRAWER_COLUMNS + 3)
	if gap <= 0:
		gap = 10.0
	var x := DRAWER_SIDE_WIDTH + DRAWER_HEADING_WIDTH + gap + DRAWER_CELL_WIDTH / 2.0
	var row_start := 0
	for row: Array in DRAWER_ROWS:
		var n := ceili(float(row[2].size()) / DRAWER_COLUMNS)
		var y := DRAWER_ROW_HEIGHT * (row_start + 0.5)
		var heading := panel.get_node("Heading%d" % int(row[0])) as Label
		heading.position = Vector2(DRAWER_SIDE_WIDTH, y + 15.0 - heading.size.y)
		row_start += n
		var rule := panel.get_node_or_null("Rule%d" % int(row[0])) as ColorRect
		if rule:
			rule.position = Vector2(DRAWER_SIDE_WIDTH, row_start * DRAWER_ROW_HEIGHT - 1.0)
			rule.size = Vector2(content_w, 1)
		for i in row[2].size():
			var slot := panel.get_node("Slot" + str(row[2][i][0])) as Control
			var col: int = i % DRAWER_COLUMNS
			var offset_y := floorf(float(i) / DRAWER_COLUMNS) * DRAWER_ROW_HEIGHT
			slot.position = Vector2(x + col * (gap + DRAWER_CELL_WIDTH), y + offset_y) - slot.size / 2.0
	panel.get_node("DrawerClose").position = panel.size - DRAWER_CORNER_VISIBLE
	var closing_emblem := sheet.get_node_or_null("ClosingCorner") as Control
	if closing_emblem:
		closing_emblem.position = _frame - DRAWER_CORNER_VISIBLE

func _set_drawer_progress(progress: float) -> void:
	_drawer_progress = progress
	var panel := sheet.get_node("Panel") as Control
	panel.position.y = _frame.y - panel.size.y * progress

func _animate_drawer(target: float) -> void:
	if _drawer_motion != null and _drawer_motion.is_valid():
		_drawer_motion.kill()
	if Prefs.live().motion == "off":
		_set_drawer_progress(target)
		if _drawer_closing:
			_finish_drawer_close()
		return
	_drawer_motion = create_tween().set_trans(Tween.TRANS_LINEAR)
	_drawer_motion.tween_method(_set_drawer_progress, _drawer_progress, target, DRAWER_DURATION)
	if _drawer_closing:
		_drawer_motion.tween_callback(_finish_drawer_close)

func close_drawer() -> void:
	if not is_instance_valid(sheet) or _drawer_closing:
		return
	_drawer_closing = true
	app._front_audio.play_cue("PopUp")
	var panel := sheet.get_node("Panel") as Control
	panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	if Prefs.live().motion != "off":
		# The original keeps a temporary fixed X above the descending panel (L1172–1188).
		var emblem := Control.new()
		emblem.name = "ClosingCorner"
		emblem.mouse_filter = MOUSE_FILTER_IGNORE
		sheet.add_child(emblem)
		emblem.position = _frame - DRAWER_CORNER_VISIBLE
		_paint_drawer_corner(emblem)
		panel.get_node("DrawerClose").hide()
	_animate_drawer(0.0)

func _finish_drawer_close() -> void:
	app._clear(sheet)
	sheet = null
	app._trace("lobby")
	for group in _groups():
		group.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		group.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	var plus := _bottom_right.get_node_or_null("HallPlus") as Button
	if plus:
		plus.grab_focus()

func _mode_action(id:String)->Callable:
	var row: Dictionary=Nav.MODES[id]
	if Nav.allows(row,_capabilities):
		if id=="Classic":return app._classic
		if id=="Landlord":return app._panels.show_landlord
		if id=="Event":return app._activity
	return app._panels.show_hall_unavailable.bind(str(row.label),str(row.get("reason","本地尚未接入。")))
