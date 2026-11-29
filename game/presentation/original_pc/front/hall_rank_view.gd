extends Control
## LobbyScene:6210 -> OfficalUI. Rank definitions are not account rank or progress.
const Prefs := preload("res://application/client_preferences.gd")
const Rewards := preload("res://presentation/original_pc/front/hall_rank_rewards_view.gd")
const ART := "lobby/rank/"
const BASE := "res://assets/local/original_pc/"
const PATH := BASE + "front/" + ART
const LABELS := [
	"shibin","shifuzhang","baifuzhang","qianfuzhang","jiaowei","xianfengjiangjun",
	"zhongjunjiangjun","lingjunjiangjun","biaoqijiangjun","dajiangjun",
]
const MAP_SIZE := Vector2(862,540)
const MAP_CENTER := Vector2(837.5,314.5) # OfficalUI:412: width * 0.627811..., height * 0.419333...
const ROW_IDS := [0,10,20,30,40,41,42,50,51,52,60,61,62,70,71,72,80,81,82,90,91,92]

var _app: Control
var _rows: Array[Dictionary] = []
var _tiers: Dictionary[int,Button] = {}
var _page: Control
var _detail: Control
var _detail_panel: Control
var _rewards: Dictionary
var _reward_view: Rewards
var _reward_source: Button
var _wallpaper: TextureRect
var _corner: Control
var _close: Button
var _map: Control
var _sidebar: Control
var _selected := -1
var _area: Rect2


static func read_rows() -> Array[Dictionary]:
	var file := PATH+"rank-criteria.json"
	var rows: Array[Dictionary] = []
	if not FileAccess.file_exists(file):return rows
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not raw is Array or raw.size()!=ROW_IDS.size():return rows
	for i in ROW_IDS.size():
		var row: Variant = raw[i]
		if not row is Dictionary or int(row.get("id",-1))!=ROW_IDS[i] or str(row.get("name","")).is_empty() 				or not row.get("sub") is String or int(row.get("power",-1))<0 or int(row.get("generals",-1))<0:
			return []
		rows.append(row)
	return rows


static func available() -> bool:
	return ResourceLoader.exists(PATH+"officalui_items_bg.png") and not read_rows().is_empty()


func build(app: Control) -> void:
	_app=app
	mouse_filter=MOUSE_FILTER_IGNORE
	size=app.DESIGN
	_rows=read_rows()
	_rewards=Rewards.read_source(app.BASE)
	_wallpaper=app._tex(self,ART+"lobby_bg.jpg",size/2,size)
	_wallpaper.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_page=Control.new()
	_page.mouse_filter=MOUSE_FILTER_IGNORE
	_page.size=size
	add_child(_page)
	app._tex(_page,ART+"public_view_tittlebg.png",Vector2(166,40),Vector2(298,80))
	app._tex(_page,ART+"offical_main_tittle.png",Vector2(165,36.5),Vector2(114,61))
	_sidebar=Control.new()
	_sidebar.mouse_filter=MOUSE_FILTER_IGNORE
	_page.add_child(_sidebar)
	_account_panels()
	_map=app._tex(_page,ART+"officalui_items_bg.png",MAP_CENTER,MAP_SIZE)
	_map.name="OfficialRankMap"
	for tier in LABELS.size():_build_tier(tier)
	_txt(_page,"点击徽章查看官阶条件 · 仅供查阅",26,Vector2(830,649),Vector2(660,50))
	_corner=Control.new()
	_corner.mouse_filter=MOUSE_FILTER_IGNORE
	_page.add_child(_corner)
	var frame: TextureRect=app._tex(_corner,"lobby/ui/pub_corner_bg.png",Vector2(-7,67),Vector2(214,134))
	frame.flip_v=true # OfficalUI:230 affixes the flipped bottom-corner plate at the top right.
	_close=app._hit(_corner,"RankBack","返回大厅",Vector2(-45,55),Vector2(62,62),app._dismiss_overlay,"HugeButtom")
	app._tex(_close,"pubbtn_back.png",_close.size/2.0,Vector2(44,44))
	# OfficalUI:208/211–213 fades the map and side panels independently of the account request.
	if Prefs.live().motion=="full":
		_map.modulate.a=0.0
		_sidebar.modulate.a=0.0
		_map.mouse_behavior_recursive=MOUSE_BEHAVIOR_DISABLED
		_map.focus_behavior_recursive=FOCUS_BEHAVIOR_DISABLED
		var reveal:=create_tween().set_parallel()
		reveal.tween_property(_map,"modulate:a",1.0,0.30)
		reveal.tween_property(_sidebar,"modulate:a",1.0,0.30)
		reveal.chain().tween_callback(func()->void:
			_map.mouse_behavior_recursive=MOUSE_BEHAVIOR_INHERITED
			_map.focus_behavior_recursive=FOCUS_BEHAVIOR_INHERITED)
	_close.grab_focus()


func _account_panels() -> void:
	var rank := _patch(_sidebar,"public-rank_content-bg.png",Rect2(18,115,328,136),36)
	var my := _txt(rank,"我的官阶 · 未同步",27,Vector2(164,40),Vector2(300,44))
	my.name="OfficialRankAccount"
	_txt(rank,"将力、收藏与周薪资格未读取",20,Vector2(164,93),Vector2(300,39))
	var top := _patch(_sidebar,"public-rank_content-bg.png",Rect2(18,318,328,350),36)
	_app._tex(top,ART+"offical_menu_ttile.png",Vector2(164,38),Vector2(136,37))
	_app._tex(top,ART+"pubui_winsep.png",Vector2(164,69),Vector2(300,3))
	var empty := _txt(top,"未连接官方排行服务",23,Vector2(164,169),Vector2(300,48))
	empty.name="OfficialRankLeaderboard"


func _build_tier(tier: int) -> void:
	var entry := _group(tier)[0]
	var icon := "mvp/offical_icon_%d.png" % (tier+1)
	var name_art := "offical_label_%s.png"%LABELS[tier]
	var point := tier_point(tier)
	var b: Button = _app._hit(_map,"OfficialRankTier%d"%tier,String(entry.name)+" · 查看条件",point,
		Vector2(166,148),_inspect.bind(tier),"MidButton")
	_tiers[tier]=b
	b.tooltip_text=String(entry.name).trim_suffix(str(entry.sub)) if not str(entry.sub).is_empty() else entry.name
	var face := TextureRect.new()
	face.name="RankEmblem"
	face.texture=load(BASE+icon)
	face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	face.mouse_filter=MOUSE_FILTER_IGNORE
	face.size=Vector2(153,170)
	face.position=(b.size-face.size)/2.0
	b.add_child(face)
	var title: Texture2D = load(PATH+name_art)
	_app._tex(b,ART+name_art,Vector2(b.size.x/2.0,b.size.y/2.0+55.0),title.get_size())


static func tier_point(tier: int) -> Vector2:
	# OfficalUI:439–456; convert the Cocos local bottom-origin positions.
	if tier==9:return Vector2(418,MAP_SIZE.y-478)
	if tier>=5:return Vector2(688-(tier-5)*176.2,MAP_SIZE.y-287)
	return Vector2(80+tier*176.2,MAP_SIZE.y-96)


func _group(tier: int) -> Array[Dictionary]:
	return _rows.filter(func(row:Dictionary)->bool:return floori(float(row.id)/10.0)==tier)


func _inspect(tier: int) -> void:
	if is_instance_valid(_detail):return
	_selected=tier
	var data:=_group(tier)
	_page.mouse_behavior_recursive=MOUSE_BEHAVIOR_DISABLED
	_page.focus_behavior_recursive=FOCUS_BEHAVIOR_DISABLED
	_detail=Control.new()
	_detail.name="RankDetail"
	_detail.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(_detail)
	var scrim:=ColorRect.new()
	scrim.color=Color(0,0,0,0.46)
	scrim.mouse_filter=MOUSE_FILTER_STOP
	_detail.add_child(scrim)
	scrim.position=_area.position
	scrim.size=_area.size
	var center:=Vector2(830,365)
	var rect:=Rect2(center-Vector2(240,180),Vector2(480,360)) # OfficalLevelItem:333
	var panel:=_patch(_detail,"lobby_help_bg.png",rect,40)
	panel.mouse_filter=MOUSE_FILTER_STOP
	_detail_panel=panel
	var title:=String(data[0].name)
	var suffix:=String(data[0].sub)
	if not suffix.is_empty():title=title.trim_suffix(suffix)
	_txt(panel,title+" · 官阶条件",29,Vector2(240,49),Vector2(400,46)).name="RankDetailTitle"
	_app._tex(panel,ART+"pubui_winsep.png",Vector2(240,83),Vector2(389,3))
	_txt(panel,"档次",23,Vector2(92,116),Vector2(122,39))
	_txt(panel,"将力",23,Vector2(240,116),Vector2(124,39))
	_txt(panel,"武将数",23,Vector2(389,116),Vector2(124,39))
	for i in data.size():
		var row:=data[i]
		var line_y:=144+44*i
		var sub:=str(row.sub) if not str(row.sub).is_empty() else "—"
		var line:=_txt(panel,sub,22,Vector2(92,line_y),Vector2(122,38))
		line.name="RankCriterion_%d"%int(row.id)
		line.set_meta("condition",row.duplicate())
		_txt(panel,str(int(row.power)),24,Vector2(240,line_y),Vector2(124,38))
		_txt(panel,str(int(row.generals)),24,Vector2(389,line_y),Vector2(124,38))
	var available_rows := _reward_rows(tier)
	var with_prize := available_rows.any(func(row:Dictionary)->bool:return not row.prize.is_empty())
	var with_salary := available_rows.any(func(row:Dictionary)->bool:return not row.salary.is_empty())
	if with_prize or with_salary:
		_txt(panel,"原包配置，非当前账号进度",16,Vector2(240,303),Vector2(420,26))
		if with_prize:
			var button: Button = _app._image_button(panel,"RankPrize","查看官阶配置奖励","lobby/person_info/public-btn7-bg.png",
				Vector2(159 if with_salary else 240,267),Vector2(144,42),_open_rewards.bind(false),"官阶奖励","TinyWindow")
			button.tooltip_text = "只读查看原包官阶奖励"
		if with_salary:
			var button: Button = _app._image_button(panel,"RankSalary","查看各档周薪","lobby/person_info/public-btn7-bg.png",
				Vector2(321 if with_prize else 240,267),Vector2(144,42),_open_rewards.bind(true),"周薪奖励","TinyWindow")
			button.tooltip_text = "只读查看各档周薪，不读取当前档"
	else:
		_txt(panel,"原包配置，非当前账号进度",20,Vector2(240,270),Vector2(420,37))
	var close: Button = _app._image_button(panel,"RankDetailClose","返回官阶路线",
		"lobby/person_info/public-btn7-bg.png",Vector2(240,333 if with_prize or with_salary else 319),Vector2(123,44 if with_prize or with_salary else 48),back,"返回")
	close.grab_focus()


func _reward_rows(tier: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var levels: Dictionary = _rewards.get("levels",{})
	for rank: Dictionary in _group(tier):
		var reward: Dictionary = levels.get(str(int(rank.id)),{})
		if reward.get("prize") is Array and reward.get("salary") is Array:
			rows.append(rank.merged(reward))
	return rows


func _open_rewards(weekly: bool) -> void:
	if is_instance_valid(_reward_view): return
	var rows := _reward_rows(_selected)
	if weekly:
		rows = rows.filter(func(r:Dictionary)->bool:return not r.salary.is_empty())
	if rows.is_empty(): return
	_reward_source = _detail_panel.get_node("RankSalary" if weekly else "RankPrize")
	_detail_panel.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_detail_panel.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_reward_view = Rewards.new()
	add_child(_reward_view)
	_reward_view.build(_app,rows,_rewards,weekly,back)
	_reward_view.relayout(_area)


func back() -> bool:
	if is_instance_valid(_reward_view):
		remove_child(_reward_view)
		_reward_view.queue_free()
		_reward_view = null
		_detail_panel.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
		_detail_panel.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
		_reward_source.grab_focus()
		_reward_source = null
		return true
	if not is_instance_valid(_detail):return false
	remove_child(_detail)
	_detail.queue_free()
	_detail=null
	_detail_panel=null
	_page.mouse_behavior_recursive=MOUSE_BEHAVIOR_INHERITED
	_page.focus_behavior_recursive=FOCUS_BEHAVIOR_INHERITED
	_tiers[_selected].grab_focus()
	_selected=-1
	return true


func relayout(area: Rect2) -> void:
	_area=area
	_wallpaper.position=area.position
	_wallpaper.size=area.size
	_corner.position=Vector2(area.end.x,area.position.y)
	if is_instance_valid(_detail):
		var scrim:=_detail.get_child(0) as ColorRect
		scrim.position=area.position
		scrim.size=area.size
	if is_instance_valid(_reward_view):_reward_view.relayout(area)


func _patch(parent: Control,file: String,rect: Rect2,margin: int) -> NinePatchRect:
	var patch:=NinePatchRect.new()
	patch.texture=load(PATH+file)
	patch.patch_margin_left=margin
	patch.patch_margin_right=margin
	patch.patch_margin_top=margin
	patch.patch_margin_bottom=margin
	patch.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(patch)
	patch.position=rect.position
	patch.size=rect.size
	return patch


func _txt(parent: Control,value: String,fs: int,center: Vector2,extent: Vector2) -> Label:
	var label: Label=_app._label(parent,value,fs,center,extent)
	label.add_theme_constant_override("outline_size",2)
	return label
