extends Control
## Collect_Detail_Upgrade + UIGeneralPower, without an invented online inventory.
const Prefs := preload("res://application/client_preferences.gd")
const Equip := preload("res://presentation/original_pc/equipment/trigger.gd")
const Rays := preload("res://presentation/original_pc/tricks/target_rays.gd")
const StarFX := preload("res://presentation/original_pc/table/general_star_fx.gd")
const SkinArt := preload("res://appearance/local_resources.gd")
const STAR_ART := "original_pc/five_star/"
const DRAGON_NAMES := ["game_dragon1","game_dragon0","game_dragon3","game_dragon2"]
const ART := "lobby/collection_upgrade/"
const PAPER := "lobby/collection_voice/public-dialog-bg.png"
const GREEN := "lobby/person_info/public-btn7-bg.png"
const SHEET := Vector2(506,410)
const TABLE_ORIGIN := Vector2(383,122)
const Y_STEP := 74.0
const CELL := 136.0
var _app: Control
var _anchor: Vector2
var _shade: Control
var _materials: NinePatchRect
var _power: Control
var _power_paper: TextureRect
var _view: Rect2
var _name: String
var _portrait: Texture2D
var _source: Dictionary
var _dismiss: Callable
var _contents: ScrollContainer
var _power_button: Button
var _preview_layer: Control
var _preview_portrait: Control
var _frame_step := -1
var _skill_title: Texture2D


static func available(base: String) -> bool:
	return FileAccess.file_exists(base+ART+"upgrade-index.json") and ResourceLoader.exists(base+ART+"chr_advance_btn1.png","Texture2D")


func build(app: Control, anchor: Vector2, display_name: String, portrait: Texture2D, dismiss: Callable, spells: Array) -> void:
	_app = app
	_anchor = anchor
	_name = display_name
	_portrait = portrait
	for spell: Dictionary in spells:
		_skill_title = StarFX.skill_title(int(spell.get("id",0)))
		if _skill_title != null: break
	_dismiss = dismiss
	mouse_filter = MOUSE_FILTER_IGNORE
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(app.BASE+ART+"upgrade-index.json"))
	_source = data if data is Dictionary else {}
	# L9,48–50,628–643: no extra black veil, but swallow input outside.
	_shade = Control.new()
	_shade.mouse_filter = MOUSE_FILTER_STOP
	add_child(_shade)
	_shade.gui_input.connect(_outside)
	_materials = _patch(self,"CollectionUpgradeMaterials",PAPER,Rect2(Vector2.ZERO,SHEET),85)
	_materials.mouse_filter = MOUSE_FILTER_STOP
	# L529–530: local pointer attaches to the bottom-left corner of the paper.
	_app._tex(_materials,ART+"upgrade_arrow.png",Vector2(-5.5,SHEET.y-90.5),Vector2(43,61))
	var records: Array = _source.get("materials",[])
	for i in records.size(): _item(records[i],i)
	var hint := _app._label(_materials,"本地五星 · 无需消耗材料",19,Vector2(253,312),Vector2(424,34)) as Label
	hint.name = "UpgradeOfflineState"
	hint.add_theme_color_override("font_color",Color("#59412c"))
	hint.add_theme_constant_override("outline_size",0)
	_power_button = _app._image_button(_materials,"CollectionPower","查看武将星级特权",GREEN,
		Vector2(253,361),Vector2(154,57),_open_power,"查看特权","MidButton")
	_power_button.disabled = _source.get("rows",[]).is_empty()
	_power_button.grab_focus()


func _item(row: Dictionary, index: int) -> void:
	var item := _patch(_materials,"UpgradeItem_"+str(int(row.id)),ART+"upgrade_item_bg.png",
		Rect2(31,35+129*index,444,124),23)
	_app._tex(item,ART+"task_icon_bg.png",Vector2(65,62),Vector2(86,86))
	_app._tex(item,ART+row.icon,Vector2(65,59),Vector2(66,66))
	_app._label(item,"—",18,Vector2(88,89),Vector2(32,24))
	var name_label := _app._label(item,row.name,26,Vector2(207,40),Vector2(180,38)) as Label
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var desc := _app._label(item,row.description,17,Vector2(213,82),Vector2(192,49)) as Label
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var use := _app._image_button(item,"UpgradeUse_"+str(int(row.id)),"离线不可使用 "+str(row.name),ART+"public-btn10-bg.png",
		Vector2(366,62),Vector2(126,65),_no_action,"使用") as Button
	use.disabled = true
	use.modulate = Color(0.62,0.60,0.56)
	use.tooltip_text = "原版账号与材料库存未同步"


func relayout(area: Rect2) -> void:
	_view = area
	_shade.position = area.position
	_shade.size = area.size
	var corner := _anchor-Vector2(0,SHEET.y)
	var lo := area.position+Vector2(32,18)
	var hi := area.end-SHEET-Vector2(18,18)
	_materials.position = corner.clamp(lo,hi)
	if is_instance_valid(_power_paper):
		_power_paper.position = area.position
		_power_paper.size = area.size


func back() -> bool:
	if not is_instance_valid(_power): return false
	remove_child(_power)
	_power.queue_free()
	_power = null
	_power_paper = null
	_contents = null
	_materials.show()
	_power_button.grab_focus()
	return true


func _outside(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and not event.canceled:
		if not _materials.get_rect().has_point(_view.position+event.position):
			_shade.accept_event()
			_dismiss.call()


func _open_power() -> void:
	_materials.hide()
	_power = Control.new()
	_power.name = "CollectionStarPrivileges"
	_power.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_power)
	_power_paper = _app._tex(_power,"lobby/collection/bg_lobby.jpg",Vector2.ZERO,Vector2.ZERO)
	_power_paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_power_paper.mouse_filter = MOUSE_FILTER_STOP
	relayout(_view)
	_star_texture(_power,"StarTigerToken","privilege_item_hufu",Rect2(109,24,74,70))
	var portrait_frame := _patch(_power,"UpgradePortraitFrame",PAPER,Rect2(42,115,284,420),76)
	_app._tex(portrait_frame,"",Vector2(142,207),Vector2(246,374)).texture = _portrait
	var face := portrait_frame.get_child(0) as TextureRect
	_preview_portrait = face
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_app._label(_power,_name,33,Vector2(184,575),Vector2(284,43))
	_app._label(_power,"当前星级：五星",21,Vector2(184,627),Vector2(282,44))
	_app._label(_power,"武将星级特权",38,Vector2(814,61),Vector2(460,60)).name = "UpgradePrivilegesHeading"
	_app._label(_power,"本地默认解锁表现特权 · 不发放联机奖励",19,Vector2(815,102),Vector2(680,36))
	var paper := _patch(_power,"CollectionPrivilegesTable",ART+"public-rank_content-bg.png",Rect2(TABLE_ORIGIN,Vector2(897,584)),53)
	var current := _star_texture(paper,"CurrentFiveStarColumn","privilege_item_cur_bg",Rect2(696,17,131,543))
	current.modulate.a = 0.70
	var titles := ["一星","二星","三星","四星","五星"]
	for i in titles.size(): _app._label(paper,titles[i],28,Vector2(242+CELL*i,42),Vector2(121,55))
	_app._tex(paper,ART+"pubui_winsep.png",Vector2(448,72),Vector2(848,4))
	_contents = ScrollContainer.new()
	_contents.name = "UpgradePrivilegesScroll"
	_contents.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_contents.focus_mode = FOCUS_ALL
	_contents.position = Vector2(23,84)
	_contents.size = Vector2(848,476)
	paper.add_child(_contents)
	var list := Control.new()
	var rows: Array = _source.get("rows",[])
	list.custom_minimum_size = Vector2(828,rows.size()*Y_STEP)
	list.mouse_filter = MOUSE_FILTER_IGNORE
	_contents.add_child(list)
	for i in rows.size(): _privilege(list,rows[i],i)
	_contents.grab_focus()


func _privilege(parent: Control, row: Dictionary, index: int) -> void:
	var y := Y_STEP*index+Y_STEP/2
	_app._tex(parent,ART+"pubui_winsep.png",Vector2(414,y+Y_STEP/2-2),Vector2(828,3))
	var center := Vector2(84,y)
	if row.preview:
		var id := int(row.id)
		var plate := _app._image_button(parent,"UpgradePreviewPlate_"+str(id),row.name,
			ART+"privilege_item_bg.png",center,Vector2(165,54),_show_preview.bind(id)) as Button
		_star_texture(plate,"PlayMark","privilege_play_mark",Rect2(5,12,28,28))
		plate.disabled = id == 2 and _skill_title == null
		if plate.disabled: plate.tooltip_text = "本机未收录当前武将的技能名称贴图"
		elif id == 2: plate.tooltip_text = "演示普通五星技能特效；皮肤专属动画另行播放"
	var name_label := _app._label(parent,row.name,20,center+Vector2(15 if row.preview else 0,0),Vector2(135 if row.preview else 165,60)) as Label
	name_label.name = "PrivilegeRow_"+str(int(row.id))
	for col in 5:
		var p := Vector2(219+col*CELL,y)
		var entry: Variant = row.cells[col]
		var key := "PrivilegeCell_%d_%d" % [int(row.id),col+1]
		if entry is String:
			_app._label(parent,entry,22,p,Vector2(126,70)).name = key
		else:
			var icon := "public_had_get_reawred.png" if entry is bool and entry else "vip_btn_wu.png"
			_app._tex(parent,ART+icon,p,Vector2(37,31)).name = key


func _star_texture(parent: Control, id: String, art: String, box: Rect2) -> TextureRect:
	var tex := _app._tex(parent,"",box.get_center(),box.size) as TextureRect
	tex.name = id
	tex.texture = SkinArt.get_local(STAR_ART+art+".png") as Texture2D
	return tex


func _show_preview(id: int) -> void:
	if not is_instance_valid(_preview_portrait): return
	if is_instance_valid(_preview_layer):
		_preview_layer.hide()
		_preview_layer.queue_free()
	_preview_layer = Control.new()
	_preview_layer.name = "NativePrivilegeDemo"
	_preview_layer.mouse_filter = MOUSE_FILTER_IGNORE
	_preview_layer.position = _preview_portrait.position
	_preview_layer.size = _preview_portrait.size
	_preview_portrait.get_parent().add_child(_preview_layer)
	var center := _preview_layer.size/2
	match id:
		1:
			StarFX.sweep(_preview_layer,Rect2(Vector2.ZERO,_preview_layer.size))
		2:
			StarFX.skill(_preview_layer,center,_skill_title)
		3:
			var clip := Equip.sprite("qinglong")
			if clip:
				_preview_layer.add_child(clip)
				clip.position = center
				clip.play()
			var voice := AudioStreamPlayer.new()
			voice.stream = SkinArt.get_local(Equip.sound_path("qinglong")) as AudioStream
			if voice.stream:
				_preview_layer.add_child(voice)
				voice.volume_linear = Prefs.live().audio_level("effects")/100.0
				voice.finished.connect(voice.queue_free, CONNECT_ONE_SHOT)
				voice.play()
			else:
				voice.free()
		4:
			var ray := Rays.new()
			ray.preview_gold = true
			_preview_layer.add_child(ray)
			ray.relayout({0:Vector2(34,center.y+55),1:Vector2(_preview_layer.size.x-28,center.y-55)},0.65)
			ray.offer({"kind":"use","seq":1,"actor":0,"target":1,"card":"sha"})
		5:
			_frame_step = (_frame_step+1)%DRAGON_NAMES.size()
			# Match the live portrait plate before stretching its source frame
			# and its authored animation together to the preview dimensions.
			var unit := _preview_layer.size / Vector2(175,233)
			var frame := _star_texture(_preview_layer,"PreviewDragonFrame",DRAGON_NAMES[_frame_step],
				Rect2(Vector2(-7,-40)*unit,Vector2(227,290)*unit))
			if frame.texture != null and _frame_step in [2,3]:
				var origin := frame.position+frame.size/2
				if _frame_step == 3: StarFX.lava(_preview_layer,origin,unit)
				StarFX.dragon_particles(_preview_layer,origin,unit,"jade" if _frame_step == 2 else "lava")


func _patch(parent: Control, id: String, file: String, rect: Rect2, margin: int) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.name = id
	n.texture = load(_app.BASE+file)
	n.patch_margin_left = margin
	n.patch_margin_right = margin
	n.patch_margin_top = margin
	n.patch_margin_bottom = margin
	n.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(n)
	n.position = rect.position
	n.size = rect.size
	return n


func _no_action() -> void:
	pass
