extends Control
## Read-only projection of OfficalLevelPrizeItem and OfficalSalaryPrizeDlg.
const ART := "lobby/rank_rewards/"
const PANEL_ART := "lobby/rank/lobby_help_bg.png"
const BUTTON_ART := "lobby/person_info/public-btn7-bg.png"
const SEPARATOR := "lobby/rank/pubui_winsep.png"
const TILE := Vector2(86,86)

var _app: Control
var _shade: ColorRect
var _backing: ColorRect
var _panel: NinePatchRect
var _entries: Array[Dictionary]
var _catalogue: Dictionary
var _atlas: Texture2D
var _panel_size := Vector2.ZERO
var _body: Control
var _tabs: Array[Button] = []
var _heading: Label
var _close: Button
var _grade := 0


static func read_source(base: String) -> Dictionary:
	for f in ["task_icon_bg.png","rank-reward-icons.png"]:
		if not ResourceLoader.exists(base+ART+f,"Texture2D"): return {}
	var index := base+ART+"rank-reward-data.json"
	if not FileAccess.file_exists(index): return {}
	var result: Variant = JSON.parse_string(FileAccess.get_file_as_string(index))
	if result is Dictionary and result.get("levels") is Dictionary and result.get("goods") is Dictionary:
		return result
	return {}


func build(app: Control, rows: Array[Dictionary], data: Dictionary, weekly: bool, close: Callable) -> void:
	_app = app
	_catalogue = data.goods
	_atlas = load(_app.BASE+ART+"rank-reward-icons.png")
	_entries = rows
	name = "RankWeeklyPreview" if weekly else "RankPrizePreview"
	mouse_filter = MOUSE_FILTER_IGNORE
	_shade = ColorRect.new()
	_shade.color = Color(0,0,0,0.63)
	_shade.mouse_filter = MOUSE_FILTER_STOP
	add_child(_shade)
	var max_items := 0
	var has_salary := false
	for entry: Dictionary in _entries:
		max_items = maxi(max_items,entry.salary.size() if weekly else maxi(entry.prize.size(),entry.salary.size()))
		has_salary = has_salary or not entry.salary.is_empty()
	if weekly:
		# OfficalLevelItem:324–334 selects only configured rows (I to III).
		_panel_size = Vector2(maxi(480,150+110*max_items),182+105*_entries.size())
	else:
		# OfficalLevelItem:382–394 uses a 480 minimum and expands with the longest row.
		_panel_size = Vector2(maxi(480,400+98*maxi(0,max_items-2)),570 if has_salary else 436)
	_backing = ColorRect.new()
	_backing.mouse_filter = MOUSE_FILTER_IGNORE
	_backing.color = Color("#292118")
	_backing.size = _panel_size-Vector2(48,68)
	add_child(_backing)
	_panel = NinePatchRect.new()
	_panel.name = "RankRewardPanel"
	_panel.texture = load(_app.BASE+PANEL_ART)
	_panel.patch_margin_left = 40
	_panel.patch_margin_right = 40
	_panel.patch_margin_top = 40
	_panel.patch_margin_bottom = 40
	_panel.mouse_filter = MOUSE_FILTER_STOP
	_panel.size = _panel_size
	add_child(_panel)
	_heading = _text(_panel,"",31,Vector2(_panel_size.x/2,40),Vector2(_panel_size.x-60,46))
	_heading.name = "RankRewardHeading"
	_app._tex(_panel,SEPARATOR,Vector2(_panel_size.x/2,65),Vector2(_panel_size.x-74,3))
	_text(_panel,"原包配置预览 · 不读取个人资格，不提供领取",18,
		Vector2(_panel_size.x/2,_panel_size.y-91),Vector2(_panel_size.x-56,32))
	_close = _app._image_button(_panel,"RankRewardClose","返回官阶条件",BUTTON_ART,
		Vector2(_panel_size.x/2,_panel_size.y-52),Vector2(132,44),close,"返回","MidButton")
	if weekly:
		# Render in the descending sub-id order used by the client, not by the account.
		var rank_name: String = rows[0].name
		_heading.text = rank_name.trim_suffix(rows[0].sub)+" · 周薪奖励"
		for i in rows.size():
			var row := rows[rows.size()-1-i]
			var y := 118.0+105*i
			_text(_panel,row.sub if not row.sub.is_empty() else row.name,24,Vector2(69,y),Vector2(114,48))
			_add_items(_panel,row.salary,"salary",int(row.id),y,110.0,175.0)
	else:
		if rows.size()>1:
			var from_x := _panel_size.x/2.0 - 132.0
			for i in rows.size():
				var b: Button = _app._image_button(_panel,"RankPrizeGrade_%d"%int(rows[i].id),"查看"+str(rows[i].sub)+"奖励",BUTTON_ART,
					Vector2(from_x+132*i,100),Vector2(118,42),_render_grade.bind(i),str(rows[i].sub),"MidButton")
				_tabs.append(b)
		_render_grade(0)
	_close.grab_focus()


func relayout(area: Rect2) -> void:
	_shade.position = area.position
	_shade.size = area.size
	_panel.position = area.get_center()-_panel_size/2
	_backing.position = _panel.position+Vector2(24,29)


func _render_grade(index: int) -> void:
	_grade = index
	for i in _tabs.size():
		_tabs[i].modulate = Color.WHITE if i==index else Color("#a19c83")
	if is_instance_valid(_body):
		_panel.remove_child(_body)
		_body.queue_free()
	_body = Control.new()
	_body.name = "RankPrizeContents"
	_body.mouse_filter = MOUSE_FILTER_IGNORE
	_body.size = _panel_size
	_panel.add_child(_body)
	var row := _entries[index]
	_heading.text = row.name + " · 官阶奖励"
	var rail_y := 158 if not _tabs.is_empty() else 122
	_text(_body,"官阶奖励",24,Vector2(83,rail_y),Vector2(119,41))
	_add_items(_body,row.prize,"prize",int(row.id),rail_y+73,98.0)
	if not row.salary.is_empty():
		_app._tex(_body,SEPARATOR,Vector2(_panel_size.x/2,rail_y+143),Vector2(_panel_size.x-74,3))
		_text(_body,"周薪奖励",24,Vector2(83,rail_y+165),Vector2(119,41))
		_add_items(_body,row.salary,"salary",int(row.id),rail_y+229,98.0)


func _add_items(parent: Control, list: Array, section: String, rank: int, y: float, pitch: float, left := -1.0) -> void:
	if list.is_empty():
		_text(parent,"原包未配置此档奖励",20,Vector2(_panel_size.x/2,y),Vector2(340,36))
		return
	var x := left if left>=0.0 else _panel_size.x/2.0-pitch*float(list.size()-1)/2
	for item: Dictionary in list:
		var id := int(item.id)
		var entry: Dictionary = _catalogue.get(str(id),{})
		var item_name := str(entry.get("name","道具 #"+str(id)))
		var slot := _app._tex(parent,ART+"task_icon_bg.png",Vector2(x,y),TILE) as TextureRect
		slot.name = "RankItem_%s_%d_%d"%[section,rank,id]
		slot.set_meta("item",{"id":id,"name":item_name,"count":int(item.count)})
		slot.mouse_filter = MOUSE_FILTER_PASS
		slot.tooltip_text = "%s ×%d · 编号 %d"%[item_name,int(item.count),id]
		slot.accessibility_name = slot.tooltip_text
		var rect: Array = entry.get("region",[])
		if rect.size()==4:
			var icon := _app._tex(slot,"",Vector2(43,38),Vector2(60,60)) as TextureRect
			icon.name = "NativeRewardIcon"
			var uv := AtlasTexture.new()
			uv.atlas = _atlas
			uv.region = Rect2(float(rect[0]),float(rect[1]),float(rect[2]),float(rect[3]))
			uv.filter_clip = true
			icon.texture = uv
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var name_text := _text(parent,item_name,15,Vector2(x,y+53),Vector2(pitch-4,24))
			name_text.name = "InstalledRewardName"
			name_text.clip_text = true
			name_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			name_text.size = Vector2(pitch-4,24)
			name_text.position = Vector2(x,y+53)-name_text.size/2
		else:
			# Cloud art missing in the install: print the source name, not a guessed icon.
			var name_text := RichTextLabel.new()
			name_text.name = "RankRewardNameFallback"
			name_text.text = item_name
			name_text.scroll_active = false
			name_text.position = Vector2(4,4)
			name_text.size = Vector2(78,55)
			name_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			name_text.mouse_filter = MOUSE_FILTER_IGNORE
			name_text.add_theme_font_override("normal_font",load(_app.FONT))
			name_text.add_theme_font_size_override("normal_font_size",15)
			name_text.add_theme_color_override("default_color",Color("#f3dfc3"))
			slot.add_child(name_text)
		var count := _text(slot,"×%d"%int(item.count),19,Vector2(43,71),Vector2(72,25))
		count.name = "RankRewardCount"
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		x+=pitch


func _text(parent: Control, value: String, font_size: int, at: Vector2, span: Vector2) -> Label:
	var label: Label = _app._label(parent,value,font_size,at,span)
	label.add_theme_constant_override("outline_size",2)
	return label
