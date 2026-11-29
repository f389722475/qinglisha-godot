extends RefCounted
## Offline reference to lightDetail.lua; never a projection of a player's lit badges.
const Prefs := preload("res://application/client_preferences.gd")
const Rig := preload("res://appearance/pc_spine36.gd")
const MOTION_INDEX := "res://assets/local/original_pc/demo_integration/badges.json"
const ART := "lobby/badges/"
const PATH := "res://assets/local/original_pc/front/"+ART
const HALL_COLS := 16 # ChrLightsPanel:16/205/213–215
const HALL_PITCH := 34.0
const HALL_ORIGIN := Vector2(250,74)
const GROUP_NAMES := ["神话再临","谋攻篇","兵势篇","始计篇","一将成名","其他徽章"]
# PersonInfoDlg:3355–3373, x positions in the PC v5 art; y is 3 or 45 from the top.
const GROUP_X := [[126,184,244,301,155,214,273],[390,449,360,418,475],
	[544,605,544,605],[708,769,681,739,797],[856,913,971,1028,886,944,1002]]
const TOP_COUNTS := [4,2,2,2,4]
static var _motion_read := false
static var _motion_index: Dictionary = {}


class BadgeMotion extends Node2D:
	var rig: Rig
	var elapsed := 0.0
	var failed := false

	func _ready() -> void:
		visibility_changed.connect(sync)
		Prefs.live().motion_changed.connect(sync)
		sync()

	func sync() -> void:
		visible = not failed and Prefs.live().motion == "full"
		set_process(visible and is_visible_in_tree())

	func _process(delta: float) -> void:
		if rig.advance(delta):
			elapsed += delta
		else:
			failed = true
			sync()


static func _mount_motion(button: Button, id: int, unit: float) -> void:
	if not _motion_read:
		_motion_read = true
		if FileAccess.file_exists(MOTION_INDEX):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOTION_INDEX))
			if data is Dictionary: _motion_index = data
	var cfg: Dictionary = _motion_index.get(str(id), {})
	if cfg.is_empty(): return
	var motion := BadgeMotion.new()
	motion.name = "NativePackBadgeMotion"
	motion.position = button.size * 0.5
	motion.scale = Vector2.ONE * unit
	var rig := Rig.new()
	motion.add_child(rig)
	if not rig.open_effect(Rig.BADGE_ROOT + str(cfg.stem), str(cfg.track), true):
		motion.free()
		return
	rig.scale = Vector2.ONE * float(cfg.scale)
	motion.rig = rig
	button.add_child(motion)
	# UIProgressLight:59-65, the overlay without its own base goes behind the icon.
	if not bool(cfg.has_bg): button.move_child(motion, 0)


static func read() -> Dictionary:
	var path := PATH+"badge-index.json"
	if not FileAccess.file_exists(path) or not ResourceLoader.exists(PATH+"personui_light_bg5.png"):return {}
	var raw: Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Dictionary or int(raw.get("reference_layout",0))!=5:return {}
	var hall: Variant=raw.get("hall")
	var groups: Variant=raw.get("groups")
	if not hall is Array or hall.size()!=35 or not groups is Array or groups.size()!=6:return {}
	var entries: Dictionary[int,Dictionary]={}
	for row: Variant in hall:
		if not row is Dictionary:return {}
		var id:=int(row.get("id",0))
		var label:=str(row.get("name",""))
		var frame:=str(row.get("frame",""))
		if id<=0 or entries.has(id) or label.is_empty() or not frame.begins_with("light_") 				or frame.get_file()!=frame or not ResourceLoader.exists(PATH+frame):return {}
		entries[id]=row
	var sorted_ids: Array[int]=[]
	for i in groups.size():
		var group: Variant=groups[i]
		var cardinality: int=GROUP_X[i].size() if i<GROUP_X.size() else 7
		if not group is Array or group.size()!=cardinality:return {}
		for id: Variant in group:
			var key:=int(id)
			if not entries.has(key) or sorted_ids.has(key):return {}
			sorted_ids.append(key)
	return {"hall":hall,"groups":groups,"entries":entries}


static func mount_hall(host: Control, top: Control, rows: Array, open: Callable) -> Control:
	var layer:=Control.new()
	layer.name="HallBadgeReference"
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	top.add_child(layer)
	var label: Label=host._label(layer,"武将包 · 图鉴预览",15,Vector2(386,48),Vector2(200,19))
	label.name="HallBadgeScope"
	label.add_theme_color_override("font_color",Color("#f2dca8"))
	for i in rows.size():
		var id:=int(rows[i].id)
		var center:=HALL_ORIGIN+Vector2(i%HALL_COLS,floori(float(i)/HALL_COLS))*HALL_PITCH
		_tile(host,layer,rows[i],"HallBadge_%d"%id,center,0.4,open.bind(id),"MidButton")
	return layer


static func mount_profile(host: Control, parent: Control, index: Dictionary, selected: int,
		back: Callable) -> TextureRect:
	var rail: TextureRect=host._tex(parent,ART+"personui_light_bg5.png",Vector2(788.5,141.5),Vector2(1083,205))
	rail.name="ProfileBadgeReference"
	# Fit the 1083-wide v5 art into the offline default personal-info frame.
	rail.position=Vector2(246,39)
	rail.scale=Vector2(0.94,0.94)
	rail.set_meta("reference_layout",5)
	var rank: Label=host._label(rail,"官阶未同步",15,Vector2(76,175),Vector2(116,20))
	rank.name="ProfileBadgeRankUnknown"
	var status: Label=host._label(rail,"",20,Vector2(518,173),Vector2(690,36))
	status.name="ProfileBadgeSelection"
	status.add_theme_color_override("font_color",Color("#f4dbab"))
	for g in index.groups.size():
		var group: Variant=index.groups[g]
		for j in group.size():
			var id:=int(group[j])
			var row: Dictionary=index.entries[id]
			var action:=_select.bind(status,row,g)
			var b:=_tile(host,rail,row,"ProfileBadge_%d"%id,profile_point(g,j),0.55,action)
			b.set_meta("native_group",g+1)
	var id:=selected if index.entries.has(selected) else int(index.hall[0].id)
	for g in index.groups.size():
		if index.groups[g].any(func(candidate:Variant)->bool:return int(candidate)==id):
			_select(status,index.entries[id],g)
			break
	host._image_button(rail,"ProfileBadgeBack","返回个人资料","lobby/person_info/public-btn7-bg.png",
		Vector2(966,173),Vector2(148,43),back,"返回资料").grab_focus()
	return rail


static func profile_point(group: int, at: int) -> Vector2:
	var base_y:=87.0*0.55/2.0
	if group>=5:return Vector2(555.0+87.0*(at-3),100.0+base_y) # PersonInfoDlg:3379–3389
	var y:=3.0 if at<TOP_COUNTS[group] else 45.0
	return Vector2(float(GROUP_X[group][at])+85.0*0.55/2.0,y+base_y)


static func _select(label: Label,row: Dictionary,g: int) -> void:
	label.text="%s · %s　｜　仅为图鉴，未读取点亮状态" % [GROUP_NAMES[g],row.name]
	label.set_meta("badge_id",int(row.id))


static func _tile(host: Control,layer: Control,row: Dictionary,key: String,center: Vector2,scale: float,
		click: Callable,cue:="") -> Button:
	var b: Button=host._image_button(layer,key,"查阅武将包徽章 "+str(row.name),ART+str(row.frame),center,
		Vector2(85,87)*scale,click,"",cue)
	b.tooltip_text="%s · 原版徽章图鉴（非账号状态）"%row.name
	b.set_meta("badge_id",int(row.id))
	_mount_motion(b,int(row.id),scale)
	return b
