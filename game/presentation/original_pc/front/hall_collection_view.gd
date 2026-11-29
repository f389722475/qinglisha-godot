extends Control
## Shared UiCltWarr route. It exposes the installed PC data, not online ownership.
const FullMotion := preload("res://appearance/motion_library.gd")
const FullMotionPlayer := preload("res://presentation/dynamic_portrait.gd")
const FullMotionLoads := preload("res://presentation/visual_loads.gd")
const FullSkinForms := preload("res://appearance/pc_skill_portraits.gd")
const FullSkillPlayer := preload("res://appearance/pc_skill_spine_portrait.gd")
const FullSkinCatalog := preload("res://appearance/pc_skin_catalog.gd")
const SkinPreview := preload("res://presentation/original_pc/table/skin_motion_preview.gd")

const SearchDialog := preload("res://presentation/original_pc/front/collection_search_dialog.gd")
const Book := preload("res://presentation/original_pc/front/collection_book_layout.gd")
const CatalogNav := preload("res://presentation/original_pc/front/collection_catalog_nav.gd")
const Header := preload("res://presentation/original_pc/front/collection_catalog_header.gd")
const HallRank := preload("res://presentation/original_pc/front/hall_rank_view.gd")
const WarrCard := preload("res://presentation/original_pc/front/collection_warr_card.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Skins := preload("res://appearance/pc_skin_catalog.gd")
const SkinShelf := preload("res://presentation/original_pc/front/collection_skin_shelf.gd")
const Relations := preload("res://presentation/original_pc/front/collection_relation_view.gd")
const Faces := preload("res://appearance/skin_library.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Spells := preload("res://content/pc_hero_skill_text.gd")
const Upgrade := preload("res://presentation/original_pc/front/collection_upgrade_view.gd")
const AdvanceFX := preload("res://presentation/original_pc/front/collection_advance_fx.gd")
const VoiceDialog := preload("res://presentation/original_pc/front/collection_voice_dialog.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ART := "lobby/collection/"
const DETAIL_ART := "lobby/collection_modes/"
const DETAIL_MODES := {
	"shenfen": ["身份", "biaozhun"],
	"arena": ["团战", "tuanzhan"],
	"happy1v2": ["斗地主", "happyfight"],
	"guozhan": ["国战", "guozhan"],
	"supreme1v1": ["至尊1V1", "jingji"],
}
const SKILL_PLATES := ["chr_detail_skill_button_normal.png", "chr_detail_skill_button_selected.png"]
const FACTIONS := ["魏", "蜀", "吴", "群", "神", "野", "魔"]
const QUALITIES := {5:"史诗",4:"精品",1:"普通"}
const COLS := 4 # UiCltWarr:L32,3126
const SKIN_CARD := Book.SKIN_CARD
const GAP := Vector2(45,15) # UiCltWarr:L3124–3125
# Local book reserves the side rails and existing search row; ItemWarrNew supplies the cell size.
const HERO_GRID := Rect2(238,138,930,582)
const TAB := ["技 能", "攻 略", "简 介"]
# Frame L5946–5957: RIGHT_CENTER (-60,-1) under the centered contentNode.
const DETAIL_FRAME := Rect2(35,5,572,742)
# Portrait L6546–6548, L6619–6621: RIGHT_CENTER (-104,0), not frame-scaled.
const DETAIL_FACE := Rect2(91,41,472,668)
const DETAIL_TOP := 65.0
const DETAILS_COMPACT := 354.0
const FOLD_DROP := 110.0
const FOLD_SECONDS := FOLD_DROP/600.0

var _relations: Dictionary
var _relation_view: Relations
var _relation_entry: Button
var _visible_area := Rect2(Vector2.ZERO,Vector2(1334,750))
var _grid_rect := HERO_GRID
var _app: Control
var _done: Callable
var _settings: Callable
var _is_skin := false
var _catalog: CatalogNav
var _header: Dictionary
var _nested_rank: HallRank
var _rank_opener: Control
var _condition_entry: Button
var _condition_panel: Control
var _skin_filter := 0
var _country_rows: Dictionary = {}
var _bands: Array[Dictionary] = []
var _band_nodes: Dictionary[int,Control] = {}
var _lane_scroll: Dictionary = {}
var _search_panel: SearchDialog
var _search_button: Button
var _search_result_opener: Control
var _search_keep := false
var _search_queries: Dictionary = {}
var _country_filter: Array[int] = []
var _quality_filter: Array[int] = []
var _condition_label: Label
var _condition_arrow: TextureRect
var _condition_toggles: Dictionary = {}
var _warr_index: Dictionary
var _skin_counts: Dictionary[int,int] = {}
var _all: Array[Dictionary] = []
var _matching: Array[Dictionary] = []
var _tiles: Dictionary[int,Button] = {}
var _paper: TextureRect
var _edge: Control
var _back_button: Button
var _list: Control
var _detail: Control
var _empty_book: TextureRect
var _scroll: ScrollContainer
var _inner: Control
var _tabs: Array[Button] = []
var _book_settings: Button
var _active := {}
const STAR_ART := "original_pc/five_star/"
var _full_portrait: ColorRect
var _full_face: TextureRect
var _full_back: Button
var _full_rig: Control
var _full_ticket := 0
var _portrait_opener: Button
var _preview: TextureRect
var _preview_motion: Control
var _preview_name: Label
var _skin_caption: Label
var _portrait_frame: NinePatchRect
var _hp_stack: Control
var _selection := ""
var _open_index := -1
var _tab := 0
var _skill := 0
var _detail_index: Dictionary
var _mode_rows: Array
var _mode_index := 0
var _mode_buttons: Array[Button] = []
var _mode_backing: TextureRect
var _mode_badge: TextureRect
var _spells: Array = []
var _skill_plates: Array[Texture2D] = []
var _spell_row: HBoxContainer
var _skill_controls: ScrollContainer
var _detail_panel: NinePatchRect
var _detail_bottom: TextureRect
var _shelf: SkinShelf
var _folded := true
var _fold_drop := FOLD_DROP
var _fold_motion: Tween
var _body_press := false
var _body: RichTextLabel
var _speaker: Button
var _voice := AudioStreamPlayer.new()
var _voice_dialog: VoiceDialog
var _upgrade_entry: Button
var _advance_fx: AdvanceFX
var _upgrade_view: Upgrade


static func available(is_skin: bool) -> bool:
	return not Skins.data().get("skins", {}).is_empty() if is_skin else not Heroes.ROWS.is_empty()


func build(app: Control, is_skin: bool, done: Callable, settings: Callable) -> void:
	_app = app
	var index_path: String = _app.BASE + DETAIL_ART + "detail-index.json"
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(index_path)) if FileAccess.file_exists(index_path) else null
	_detail_index = decoded if decoded is Dictionary else {}
	for file: String in SKILL_PLATES:
		var path: String = _app.BASE + DETAIL_ART + file
		_skill_plates.append(load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null)
	_relations = Relations.read_source(app.BASE)
	_warr_index = WarrCard.read_source(app.BASE)
	_done = done
	_settings = settings
	mouse_filter = MOUSE_FILTER_STOP
	size = app.DESIGN
	_paper = app._tex(self,ART+"bg_lobby.jpg",size/2,size)
	_paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_list = _mount(self,Rect2(Vector2.ZERO,size))
	_list.name = "CollectionList"
	_catalog = CatalogNav.new()
	_catalog.name = "CollectionCatalogNav"
	_list.add_child(_catalog)
	_catalog.build(app,_filter)
	_header = Header.build(app,_list,_open_rank,HallRank.available())
	_book_settings = app._image_button(_list,"CollectionSkinSettings","本机皮肤动效设置","lobby/person_info/public-btn7-bg.png",
		Vector2(665,64),Vector2(144,39),_settings,"动效设置")
	_search_button = app._image_button(_list,"CollectionSearchSubmit","搜索",ART+"warr_search_btn.png",
		Vector2(1135.5,32),Vector2(177,64),_open_search)
	_search_button.disabled = _catalog.book.is_empty()
	_condition_entry = app._image_button(_list,"CollectionConditions","条件筛选",CatalogNav.ART+"pub_background_s1.png",
		Vector2(947.5,32),Vector2(197,64),_open_conditions)
	_condition_label = app._label(_condition_entry,"条件筛选",24,Vector2(92,32),Vector2(142,42))
	_condition_arrow = app._tex(_condition_entry,CatalogNav.ART+"pub_arrow_down.png",Vector2(157,31),Vector2(31.2,28))
	_scroll = ScrollContainer.new()
	_scroll.name = "CollectionScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place_child(_list,_scroll,HERO_GRID)
	_inner = Control.new()
	_inner.name = "CollectionGrid"
	_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inner.mouse_filter = MOUSE_FILTER_IGNORE
	_scroll.add_child(_inner)
	_empty_book = app._tex(_list,"",Vector2.ZERO,Vector2(370,108))
	_empty_book.name = "CollectionEmpty"
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float)->void:_refresh_visible())
	_edge = _mount(self,Rect2())
	var corner: TextureRect = app._tex(_edge,"lobby/ui/pub_corner_bg.png",Vector2(-7,67),Vector2(214,134))
	corner.flip_v = true
	_back_button = app._image_button(_edge,"Close","返回","pubbtn_back.png",Vector2(-45,55),Vector2(44,44),back)
	_back_button.grab_focus()
	_voice.name = "CollectionVoice"
	add_child(_voice)
	Prefs.live().audio_changed.connect(_sync_voice)
	Prefs.live().motion_changed.connect(_sync_fold_motion)
	_sync_voice()
	_open_book(is_skin)
	relayout(Rect2(Vector2.ZERO,size))


func relayout(area: Rect2) -> void:
	# UiCltWarr:L671,831,852,878,1855,2890–2895. Only the center
	# viewport grows; the atlas labels, cards and rail art keep their units.
	var right_shift := area.end.x-size.x
	_header.banner.position = area.position
	_catalog.relayout(area)
	_book_settings.position = area.position+Vector2(665,64)-_book_settings.size/2
	_condition_entry.position = Vector2(947.5+right_shift,32+area.position.y)-_condition_entry.size/2
	_search_button.position = Vector2(1135.5+right_shift,32+area.position.y)-_search_button.size/2
	var grid := Rect2(area.position+HERO_GRID.position,HERO_GRID.size+area.size-size)
	if grid!=_grid_rect:
		var changed_width := grid.size.x!=_grid_rect.size.x
		_grid_rect = grid
		_scroll.position = grid.position
		_scroll.size = grid.size
		var focused := get_viewport().gui_get_focus_owner()
		var focus_index := -1
		if changed_width:
			for i: int in _tiles:
				if _tiles[i]==focused:
					focus_index = i
					break
			for i: int in _band_nodes.keys(): _drop_band(i)
		_refresh_visible()
		if _tiles.has(focus_index): _tiles[focus_index].grab_focus()
	_empty_book.position = grid.get_center()-_empty_book.size/2
	_paper.position = area.position
	_paper.size = area.size
	_edge.position = Vector2(area.end.x,area.position.y)
	_visible_area = area
	if is_instance_valid(_full_portrait): _fit_full_portrait(area)
	if is_instance_valid(_voice_dialog): _voice_dialog.relayout(area)
	if is_instance_valid(_upgrade_view): _upgrade_view.relayout(area)
	if is_instance_valid(_relation_view): _relation_view.relayout(area)
	if is_instance_valid(_nested_rank): _nested_rank.relayout(area)
	if is_instance_valid(_condition_panel):
		var shade := _condition_panel.get_node("ConditionShade") as ColorRect
		shade.position = area.position
		shade.size = area.size
		var skin_combo := _condition_panel.get_node_or_null("SkinFilterPaper") as Control
		if skin_combo:
			skin_combo.position = _condition_entry.position+Vector2(0,62)
		else:
			var paper := _condition_panel.get_node("CollectionFilterPaper") as Control
			paper.position = _condition_entry.position+Vector2(-221.5,74)
	if is_instance_valid(_search_panel): _search_panel.relayout(area)


func back() -> void:
	if is_instance_valid(_nested_rank):
		if not _nested_rank.back():
			remove_child(_nested_rank)
			_nested_rank.queue_free()
			_nested_rank = null
			_list.show()
			_edge.show()
			if is_instance_valid(_rank_opener): _rank_opener.grab_focus()
		return
	if is_instance_valid(_condition_panel):
		_close_conditions()
		return
	if is_instance_valid(_full_portrait):
		_close_full_portrait()
		return
	if is_instance_valid(_upgrade_view):
		if not _upgrade_view.back(): _close_upgrade()
		return
	if is_instance_valid(_voice_dialog):
		_close_voices()
		return
	if is_instance_valid(_relation_view):
		if _relation_view.back(): return
		remove_child(_relation_view)
		_relation_view.queue_free()
		_relation_view = null
		_detail.show()
		_relation_entry.grab_focus()
		return
	if not is_instance_valid(_detail):
		if is_instance_valid(_search_panel): _close_search()
		else: _done.call()
		return
	_voice.stop()
	if _fold_motion: _fold_motion.kill()
	_fold_motion = null
	_body_press = false
	_tabs.clear()
	_mode_buttons.clear()
	_mode_rows = []
	_spells = []
	remove_child(_detail)
	_detail.queue_free()
	_detail = null
	if is_instance_valid(_search_panel):
		_search_panel.show()
		_edge.hide()
		if is_instance_valid(_search_result_opener): _search_result_opener.grab_focus()
		return
	_list.show()
	_refresh_visible()
	var previous: Button = _tiles.get(_open_index)
	if is_instance_valid(previous): previous.grab_focus()
	elif _open_index==-1: _search_button.grab_focus()


func _open_book(skin_book: bool) -> void:
	_is_skin = skin_book
	var grid := _grid()
	_scroll.position = grid.position
	_scroll.size = grid.size
	_country_filter.clear()
	_quality_filter.clear()
	_skin_filter = 0
	_condition_entry.visible = not _is_skin or not _catalog.book.is_empty()
	_condition_label.text = "所有皮肤" if _is_skin else "条件筛选"
	Header.show_book(_app,_header,_is_skin)
	_all.clear()
	_list.get_node("CollectionSkinSettings").visible = _is_skin and _app._panels.hall_local_capabilities().get("skin_effects",false)
	if _is_skin:
		var entries: Dictionary = Skins.data().get("skins",{})
		var ids := entries.keys()
		ids.sort_custom(func(a: String,b: String)->bool:return int(a)<int(b))
		var meta: Dictionary = {}
		var grades: Dictionary = _catalog.book.get("skin_grades",{})
		for id: String in ids:
			if not grades.is_empty() and not grades.has(id): continue
			var item: Dictionary = entries[id]
			var path := _installed(item.get("picture",""))
			if path.is_empty(): continue # Do not silently use the hero's base art for an absent skin.
			var hero := Heroes.key(int(item.get("hero",0)))
			if not meta.has(hero): meta[hero] = Heroes.profile(hero)
			var row := _row(hero,id,str(item.get("name",id)),path,meta[hero])
			row["grade"] = int(grades.get(id,1))
			row["version"] = int(item.get("version",0))
			_all.append(row)
	else:
		for hero: String in Heroes.roster(Heroes.REVISION_B5_V1):
			var profile := Heroes.profile(hero)
			var path := Faces.portrait_path(hero,"")
			if not profile.is_empty() and not path.is_empty():
				_all.append(_row(hero,"",str(profile.name),path,profile))
		_all.sort_custom(func(a: Dictionary,b: Dictionary)->bool:return int(a.hero_id)<int(b.hero_id))
	_country_rows.clear()
	if not _is_skin:
		for id: String in _catalog.book.get("country",{}):
			var visual: Dictionary = _catalog.book.country[id]
			var path: String = _app.BASE+Book.ART+visual.path
			if not ResourceLoader.exists(path,"Texture2D"): continue
			var key := Heroes.key(int(id))
			var row := _row(key,"",visual.name,path,Heroes.profile(key))
			row["country_view"] = visual
			_country_rows[id] = row
	_catalog.open_book(_is_skin,_all,_country_rows)
	_filter()


static func _row(hero: String, skin: String, label: String, path: String, profile: Dictionary) -> Dictionary:
	return {"hero":hero,"hero_id":Skins.native_id(hero),"skin":skin,"name":label,"path":path,"profile":profile,
		"faction":String(profile.get("faction","")),"id":str(Skins.native_id(hero)) if skin.is_empty() else skin}


static func _installed(relative: String) -> String:
	var path := Assets.path_for(relative)
	return path if not path.is_empty() and ResourceLoader.exists(path,"Texture2D") else ""


func _book_texture(file: String) -> Texture2D:
	var path: String = _app.BASE+Book.ART+file
	return load(path) as Texture2D if ResourceLoader.exists(path,"Texture2D") else null


func _open_rank() -> void:
	if is_instance_valid(_nested_rank) or not HallRank.available(): return
	_rank_opener = get_viewport().gui_get_focus_owner()
	var rank := HallRank.new()
	rank.name = "CollectionRankPane"
	_nested_rank = rank
	_list.hide()
	_edge.hide()
	add_child(rank)
	rank.build(_app)
	rank.relayout(_visible_area)
	rank.find_child("RankBack",true,false).accessibility_name = "返回图鉴"


func _open_search() -> void:
	if is_instance_valid(_search_panel): return
	var rows: Array[Dictionary] = []
	for row: Dictionary in _all:
		var entry := row.duplicate()
		if not _is_skin:
			var names: Array[String] = []
			for mode: Dictionary in _detail_index.get(str(row.hero_id),{}).get("modes",[]):
				for spell: Dictionary in mode.get("spells",[]):
					if str(spell.name) not in names: names.append(str(spell.name))
			entry["search_skills"] = names
		rows.append(entry)
	_search_panel = SearchDialog.new()
	_search_panel.name = "CollectionSearchDialog"
	add_child(_search_panel)
	_list.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_edge.hide()
	_search_panel.build(_app,_is_skin,rows,_catalog.book.get("pinyin",{}),_search_keep,
		str(_search_queries.get(_is_skin,"")),_open_search_result,_close_search)
	_search_panel.relayout(_visible_area)


func _close_search(restore_focus := true) -> void:
	if not is_instance_valid(_search_panel): return
	_search_keep = _search_panel.keep
	_search_queries[_is_skin] = _search_panel.editor.text
	remove_child(_search_panel)
	_search_panel.queue_free()
	_search_panel = null
	_search_result_opener = null
	_list.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	_edge.show()
	if restore_focus: _search_button.grab_focus()


func _open_search_result(row: Dictionary, opener: Control) -> void:
	_search_result_opener = opener
	if _search_panel.keep: _search_panel.hide()
	else: _close_search(false)
	_open_index = -1
	_edge.show()
	_inspect_row(row)


func _open_skin_filters() -> void:
	if is_instance_valid(_condition_panel):
		_close_conditions()
		return
	var options: Array = _catalog.book.get("skin_filters",[])
	if options.is_empty(): return
	_condition_panel = _mount(self,Rect2(Vector2.ZERO,size))
	_condition_panel.name = "CollectionSkinFilters"
	move_child(_condition_panel,_edge.get_index())
	var shade := ColorRect.new()
	shade.name = "ConditionShade"
	shade.color = Color.TRANSPARENT
	shade.gui_input.connect(func(e: InputEvent)->void:
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT: _close_conditions())
	_condition_panel.add_child(shade)
	_list.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_list.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_condition_arrow.flip_v = true
	var rect := Rect2(849,62,197,options.size()*50)
	var paper := NinePatchRect.new()
	paper.name = "SkinFilterPaper"
	paper.texture = load(_app.BASE+CatalogNav.ART+"pub_background_s1.png")
	paper.patch_margin_top = 24
	paper.patch_margin_bottom = 24
	paper.patch_margin_left = 28
	paper.patch_margin_right = 28
	_place_child(_condition_panel,paper,rect)
	var selected: Button
	for i in options.size():
		var button: Button = _app._hit(paper,"SkinFilter%d"%i,options[i],Vector2(98.5,25+i*50),Vector2(180,50),
			_select_skin_filter.bind(i),"MidButton")
		button.disabled = i in [1,2,5]
		if i==_skin_filter:
			_app._tex(button,Book.ART+"pub_item_selected_s1.png",button.size/2,Vector2(177,39))
			selected = button
		var label: Label = _app._label(button,options[i],26,button.size/2,button.size)
		label.add_theme_color_override("font_color",Color("#8d7e68") if button.disabled else Color("#e3cdad"))
		if button.disabled: button.tooltip_text = "需要原服持有或合成数据"
	if is_instance_valid(selected): selected.grab_focus()
	relayout(_visible_area)


func _select_skin_filter(index: int) -> void:
	_skin_filter = index
	_condition_label.text = str(_catalog.book.skin_filters[index])
	_close_conditions()
	_filter()


func _open_conditions() -> void:
	if _is_skin:
		_open_skin_filters()
		return
	if _is_skin or is_instance_valid(_condition_panel): return
	_condition_toggles.clear()
	_list.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_list.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_condition_arrow.flip_v = true
	var modal := _mount(self,Rect2(Vector2.ZERO,size))
	modal.name = "CollectionFilterDialog"
	_condition_panel = modal
	var mask := ColorRect.new()
	mask.name = "ConditionShade"
	mask.color = Color.TRANSPARENT
	mask.mouse_filter = MOUSE_FILTER_STOP
	mask.gui_input.connect(func(event: InputEvent)->void:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			_close_conditions())
	modal.add_child(mask)
	# UiCltWarr:L988–994 and CollectFilterDlg:L56 – button bottom +10, center -104.
	var panel := NinePatchRect.new()
	panel.name = "CollectionFilterPaper"
	panel.texture = load(_app.BASE+HallRank.ART+"lobby_help_bg.png")
	for edge: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		panel.set_patch_margin(edge,64)
	panel.mouse_filter = MOUSE_FILTER_STOP
	_place_child(modal,panel,Rect2(627.5,74,432,558))
	var unavailable := "原版数据需同步，离线不可筛选"
	var groups: Array[Dictionary] = [
		{"title":"武将星级","labels":["0","1","2","3","4","5"],"prefix":"Star","values":[]},
		{"title":"武将品质","labels":QUALITIES.values(),"prefix":"Grade","values":QUALITIES.keys()},
		{"title":"势力","labels":FACTIONS,"prefix":"Faction_","values":[1,2,3,4,5,6,7]},
		{"title":"是否拥有","labels":["已拥有","未拥有","最近获得"],"prefix":"Owned","values":[]},
		{"title":"其它","labels":["将魂合成","排位赛将池"],"prefix":"Remote","values":[]},
	]
	var top := 30.0
	var font := load(_app.FONT) as Font
	for group in groups:
		var label: Label = _app._label(panel,group.title,24,Vector2(216,top+13),Vector2(372,28))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.add_theme_color_override("font_color",Color("#8c7652"))
		label.add_theme_constant_override("outline_size",0)
		var x := 30.0
		var y := top+29
		for i in group.labels.size():
			var caption: String = group.labels[i]
			var width := maxf(84.0,ceilf(font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x)+16)
			if x+width>402.0:
				y += 46
				x = 30.0
			var active: bool = not group.values.is_empty()
			var value: int = int(group.values[i]) if active else int(i)
			var key := str(group.prefix)+str(value)
			var b: Button = _app._hit(panel,"Collection"+key,caption,Vector2(x+width/2,y+20),
				Vector2(width,40),_toggle_condition.bind(group.prefix=="Grade",value),"MidButton",false)
			var art := NinePatchRect.new()
			art.name = "ConditionPlate"
			art.mouse_filter = MOUSE_FILTER_IGNORE
			b.add_child(art)
			art.size = b.size
			var text: Label = _app._label(b,caption,24,b.size/2,b.size)
			text.add_theme_color_override("font_color",Color("#d6bc95"))
			text.add_theme_constant_override("outline_size",0)
			b.toggle_mode = true
			b.disabled = not active
			b.tooltip_text = unavailable if b.disabled else caption
			_condition_toggles[key] = b
			x += width+10
		top = y+52
	panel.size.y = maxf(panel.size.y,top+28)
	var reset: Button = _app._image_button(panel,"CollectionFilterReset","重置",CatalogNav.ART+"sx_chongzhi.png",
		Vector2(337.9,50.6),Vector2(110,40),_reset_condition,"","MidButton")
	reset.grab_focus()
	_sync_conditions()
	relayout(_visible_area)


func _toggle_condition(grade: bool, value: int) -> void:
	var values := _quality_filter if grade else _country_filter
	if value in values: values.erase(value)
	else: values.append(value)
	_conditions_changed()


func _reset_condition() -> void:
	_country_filter.clear()
	_quality_filter.clear()
	_conditions_changed()


func _conditions_changed() -> void:
	_sync_conditions()
	_condition_label.text = "条件筛选" if _country_filter.is_empty() and _quality_filter.is_empty() else "已筛选"
	_filter()


func _sync_conditions() -> void:
	for key: String in _condition_toggles:
		var b: Button = _condition_toggles[key]
		var selected := not b.disabled and (int(key.trim_prefix("Grade")) in _quality_filter if key.begins_with("Grade") \
			else int(key.trim_prefix("Faction_")) in _country_filter)
		b.set_pressed_no_signal(selected)
		var plate := b.get_node("ConditionPlate") as NinePatchRect
		var asset := "sx_di_gaoliang.png" if selected else "sx_di_.png"
		plate.texture = load(_app.BASE+CatalogNav.ART+asset)
		plate.patch_margin_left = 22 if selected else 17
		plate.patch_margin_right = 30 if selected else 28
		plate.patch_margin_top = 15 if selected else 17
		plate.patch_margin_bottom = 11
		b.modulate = Color(0.63,0.60,0.55) if b.disabled else Color.WHITE


func _close_conditions() -> void:
	if not is_instance_valid(_condition_panel): return
	remove_child(_condition_panel)
	_condition_panel.queue_free()
	_condition_panel = null
	_condition_toggles.clear()
	_condition_arrow.flip_v = false
	_list.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	_list.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	_condition_entry.grab_focus()


func _matches_conditions(row: Dictionary) -> bool:
	if _is_skin:
		return (_skin_filter!=3 or row.grade==4) and (_skin_filter!=4 or row.version>0)
	if _country_filter.is_empty() and _quality_filter.is_empty(): return true
	var sources: Dictionary = _catalog.conditions.get(str(row.hero_id),{})
	if not _quality_filter.is_empty() and int(sources.get("grade",0)) not in _quality_filter: return false
	if _country_filter.is_empty(): return true
	var countries := PackedInt32Array(sources.get("countries",[]))
	for country in _country_filter:
		if country in countries: return true
	return false


func _clear_bands() -> void:
	for i: int in _band_nodes.keys(): _drop_band(i)
	_bands.clear()
	_tiles.clear()
	_lane_scroll.clear()


func _filter() -> void:
	_clear_bands()
	_matching.clear()
	var tag: Dictionary = _catalog.tags.get(_catalog.chosen,{})
	var sequence := _catalog.ordered_ids(_catalog.chosen)
	var order: Dictionary[String,int] = {}
	for i in sequence.size(): order[sequence[i]] = i
	var hot_skins := _is_skin and _catalog.family=="skinhot"
	var country := not _is_skin and _catalog.country_view(_catalog.chosen)
	var entries: Array = _country_rows.values() if country and not _catalog.book.is_empty() else _all
	for row: Dictionary in entries:
		var key := str(row.id if hot_skins else row.hero_id)
		if (_catalog.chosen=="all" or order.has(key)) and _matches_conditions(row):
			_matching.append(row)
	_matching.sort_custom(func(a: Dictionary,b: Dictionary)->bool:
		var idx_a: int = order.get(str(a.id if hot_skins else a.hero_id),1_000_000)
		var idx_b: int = order.get(str(b.id if hot_skins else b.hero_id),1_000_000)
		return int(a.id)<int(b.id) if idx_a==idx_b else idx_a<idx_b)

	var y := 5.0
	var groups: Array = tag.get("groups",[])
	if _is_skin and not hot_skins:
		var by_hero := {}
		for i in _matching.size():
			var key: String = str(_matching[i].hero_id)
			if not by_hero.has(key): by_hero[key] = []
			by_hero[key].append(i)
		var weights: Dictionary = _catalog.book.get("skin_weights",{})
		var orders: Dictionary = _catalog.book.get("skin_order",{})
		for id: String in by_hero:
			var indexes: Array = by_hero[id]
			var source: Array = orders.get(id,[])
			indexes.sort_custom(func(a: int,b: int)->bool:
				var left: String = _matching[a].id
				var right: String = _matching[b].id
				var w := int(weights.get(left,0))-int(weights.get(right,0))
				if w!=0: return w>0
				var first := source.find(left) if left in source else source.size()
				var second := source.find(right) if right in source else source.size()
				return int(left)<int(right) if first==second else first<second)
			_bands.append({"y":y,"height":SKIN_CARD.y,"indices":indexes,"lane":id})
			y += SKIN_CARD.y+GAP.y
	elif not _is_skin and not groups.is_empty():
		var present := {}
		for i in _matching.size(): present[_matching[i].id] = i
		for group: Dictionary in groups:
			var indexes: Array = []
			for id: String in group.ids:
				if present.has(id): indexes.append(present[id])
			if indexes.is_empty(): continue
			_bands.append({"y":y,"height":Book.GROUP_TITLE,"group":group,"indices":[]})
			y += Book.GROUP_TITLE
			for i in range(0,indexes.size(),COLS):
				_bands.append({"y":y,"height":Book.GROUP_ROW,"indices":indexes.slice(i,i+COLS)})
				y += Book.GROUP_ROW
	else:
		var extent := SKIN_CARD if _is_skin else WarrCard.CELL
		for i in range(0,_matching.size(),COLS):
			_bands.append({"y":y,"height":extent.y,"indices":range(i,mini(i+COLS,_matching.size()))})
			y += extent.y+GAP.y
	_inner.custom_minimum_size = Vector2(0,y)
	_scroll.scroll_vertical = 0
	_empty_book.visible = _matching.is_empty()
	_empty_book.texture = _book_texture("show_no_skin.png" if _is_skin else "show_no_chr.png")
	_empty_book.position = _grid().get_center()-_empty_book.size/2
	_refresh_visible()


func _grid() -> Rect2:
	return _grid_rect


func _drop_band(i: int) -> void:
	var band := _bands[i]
	var node := _band_nodes[i]
	if band.has("lane"):
		_lane_scroll[band.lane] = (node.get_node("SkinBookLane") as ScrollContainer).scroll_horizontal
	for index: int in band.indices: _tiles.erase(index)
	_inner.remove_child(node)
	node.queue_free()
	_band_nodes.erase(i)


func _refresh_visible() -> void:
	if not _list.visible: return
	var width := _grid().size.x
	var top := float(_scroll.scroll_vertical)-Book.GROUP_TITLE
	var bottom := top+_grid().size.y+Book.GROUP_TITLE*2
	for i: int in _band_nodes.keys():
		if _bands[i].y+_bands[i].height<top or _bands[i].y>bottom: _drop_band(i)
	for i in _bands.size():
		var band := _bands[i]
		if _band_nodes.has(i) or band.y+band.height<top: continue
		if band.y>bottom: break
		var node := _mount(_inner,Rect2(0,band.y,width,band.height))
		_band_nodes[i] = node
		if band.has("group"):
			node.name = "CollectionGroup_%d"%i
			node.set_meta("source_group",band.group)
			Book.group_title(_app,node,band.group.name,width)
		elif band.has("lane"):
			_mount_skin_lane(node,band,width)
		else:
			var cell := SKIN_CARD if _is_skin else WarrCard.CELL
			var pitch := maxf(cell.x+GAP.x,width/COLS)
			var left := floorf((width-(cell.x+(COLS-1)*pitch))/2.0)
			for column in band.indices.size():
				_mount_item(node,band.indices[column],Rect2(Vector2(left+roundf(column*pitch),(band.height-cell.y)/2),cell))


func _mount_skin_lane(node: Control, band: Dictionary, width: float) -> void:
	var first := _matching[band.indices[0]]
	var plate: TextureRect = _app._tex(node,Book.ART+"game_skill_name_bg.png",
		Vector2(Book.NAME_PLATE.x/2,SKIN_CARD.y/2),Book.NAME_PLATE)
	plate.name = "SkinBookHeroPlate"
	var label := str(first.profile.get("name",first.hero_id))
	var glyphs := label.replace("SP",";").split("",false)
	for i in glyphs.size():
		var at := Vector2(Book.NAME_PLATE.x/2,42+28*i)
		if glyphs[i]==";":
			_app._tex(plate,WarrCard.ART+"game_sp.png",at,Vector2(27,16))
		else:
			var glyph: Label = _app._label(plate,glyphs[i],28,at,Vector2(38,32))
			glyph.add_theme_color_override("font_color",Color("#d8c09a"))
			glyph.add_theme_constant_override("outline_size",0)
	var lane := Book.SkinLane.new()
	lane.name = "SkinBookLane"
	lane.clip_view = _scroll
	lane.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# Shipped list scrolls horizontally within each general's row; vertical
	# mouse wheel propagates to UiCltWarr rather than trapping it here.
	lane.mouse_force_pass_scroll_events = true
	_place_child(node,lane,Rect2(width*0.1,0,width*0.8,SKIN_CARD.y))
	var tiles := Control.new()
	tiles.mouse_filter = MOUSE_FILTER_IGNORE
	tiles.custom_minimum_size = Vector2(band.indices.size()*(SKIN_CARD.x+Book.SKIN_GAP)+Book.SKIN_GAP,SKIN_CARD.y)
	lane.add_child(tiles)
	for column in band.indices.size():
		_mount_item(tiles,band.indices[column],Rect2(Vector2(Book.SKIN_GAP+column*(SKIN_CARD.x+Book.SKIN_GAP),0),SKIN_CARD))
	lane.set_deferred("scroll_horizontal",int(_lane_scroll.get(band.lane,0)))


func _mount_item(parent: Control,index: int,rect: Rect2) -> void:
	var row := _matching[index]
	var lane := parent.get_parent() as Book.SkinLane
	var click := func()->void:
		if not is_instance_valid(lane) or not lane.card_blocked(): _inspect(index)
	_tiles[index] = _card(parent,row,rect,"CollectionItem_"+row.id,click)


func _card(parent: Control,row: Dictionary,rect: Rect2,id: String,clicked: Callable) -> Button:
	var b: Button = _app._hit(parent,id,row.name,rect.get_center(),rect.size,clicked)
	b.tooltip_text = "%s · %s" % [row.name,row.id]
	if _is_skin:
		Book.skin_card(_app,b,row,int(row.grade))
	else:
		var meta: Dictionary = _warr_index.get(str(row.hero_id),{})
		var skins: Array = meta.get("skins",[])
		if row.has("country_view"):
			meta = meta.merged(row.country_view,true)
			b.set_meta("variant_id",int(row.country_view.id))
			b.set_meta("face_id",int(row.country_view.face_id))
		if not _skin_counts.has(row.hero_id):
			var installed := 0
			for key: String in skins:
				var skin := Skins.lookup(row.hero,key)
				if not _installed(skin.get("picture","")).is_empty(): installed += 1
			_skin_counts[row.hero_id] = installed
		WarrCard.mount(_app,b,load(row.path) as Texture2D,row.name,meta,row.faction,row.hero_id,_skin_counts[row.hero_id],skins.size())
	return b


func _inspect(index: int) -> void:
	if is_instance_valid(_detail): return
	_open_index = index
	_inspect_row(_matching[index])


func _inspect_row(row: Dictionary) -> void:
	_active = row
	_selection = _active.skin
	_tab = 0
	_skill = 0
	_mode_index = 0
	_mode_rows = _detail_data().get("modes", []).duplicate()
	if _active.has("country_view"):
		var country: Dictionary = _active.country_view
		_mode_index = _mode_rows.find_custom(func(mode: Dictionary)->bool:
			return mode.group=="guozhan" and int(mode.character)==int(country.id))
		if _mode_index<0:
			_mode_rows.push_front(country.merged({"group":"guozhan","character":country.id,"hp":0,"shield":0}))
			_mode_index = 0
	_list.hide()
	_detail = _mount(self,Rect2(Vector2.ZERO,size))
	_detail.name = "CollectionDetail"
	move_child(_detail,_edge.get_index())
	_mount_portrait()
	_mount_relation_entry()
	_mount_upgrade_entry()
	var panel := NinePatchRect.new()
	_detail_panel = panel
	panel.name = "CollectionDetailPanel"
	panel.texture = load(_app.BASE+ART+"chr_detail_des_bg.png")
	panel.patch_margin_left = 207
	panel.patch_margin_right = 207
	panel.patch_margin_top = 116
	panel.patch_margin_bottom = 116
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	_place_child(_detail,panel,Rect2(638,DETAIL_TOP,629,DETAILS_COMPACT+FOLD_DROP))
	_detail_bottom = _app._tex(panel,ART+"chr_detail_des_bg_bottom.png",Vector2(314.5,456),Vector2(621,26))
	for i in TAB.size():
		var t: Button = _app._image_button(panel,"CollectionTab%d"%i,TAB[i],ART+"chr_detail_des_tab.png",
			Vector2(108+207*i,34),Vector2(207,58),_choose_tab.bind(i),TAB[i])
		(t.get_child(1) as Label).add_theme_font_size_override("font_size",36)
		_tabs.append(t)
	_build_modes()
	_mode_badge = _app._tex(panel, "", Vector2(58,115), Vector2(50,52))
	_mode_badge.name = "CollectionSkillModeBadge"
	_skill_controls = ScrollContainer.new()
	_skill_controls.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place_child(panel,_skill_controls,Rect2(89 if not _mode_rows.is_empty() else 24,84,430 if not _mode_rows.is_empty() else 497,57))
	_spell_row = HBoxContainer.new()
	_spell_row.add_theme_constant_override("separation",8)
	_skill_controls.add_child(_spell_row)
	_speaker = _app._image_button(panel,"CollectionVoicePreview","打开武将台词列表",VoiceDialog.ART+"chr_spell_list_btn.png",
		Vector2(573,115),Vector2(51,49),_open_voices,"","Pop")
	_body = RichTextLabel.new()
	_body.name = "CollectionDetailText"
	_body.context_menu_enabled = false
	_body.add_theme_font_override("normal_font",load(_app.FONT))
	_body.add_theme_font_size_override("normal_font_size",25)
	_body.add_theme_color_override("default_color",Color("#f4dfbb"))
	_place_child(panel,_body,Rect2(29,151,570,273))
	_skin_shelf()
	# The hall character route starts low; the skin book starts open.
	_set_shelf_folded(not _is_skin,true)
	_apply_mode(_mode_index)
	_choose_tab(0)
	_tabs[0].grab_focus()


func _mount_upgrade_entry() -> void:
	_upgrade_entry = null
	_advance_fx = null
	if _is_skin or not Upgrade.available(_app.BASE): return
	# L3023–3071,3105: a native untrimmed flower sprite and separate round hit.
	# The flower already contains the dark experience channel. No synchronized
	# account XP here, so do not draw the chr_bar.png fill or its values.
	var flower_extent := Vector2(197,383)
	var flower_rb := DETAIL_FRAME.end + Vector2(16,-18)
	var flower: TextureRect = _app._tex(_detail,Upgrade.ART+"chrfrm_flower1.png",flower_rb-flower_extent/2,flower_extent)
	flower.name = "CollectionAdvanceFrame"
	# L3449,3484–3495,3525: the star tray is aligned RIGHT_BOTTOM (+10,-50)
	# and laid out from bottom to top, 19 px overlap within 64×66 sprites.
	var star_extent := Vector2(64,66)
	var tray_rb := DETAIL_FRAME.end + Vector2(10,50)
	for i in 5:
		var center := tray_rb - Vector2(star_extent.x/2,452+23.5+(4-i)*(star_extent.y-19))
		var star: TextureRect = _app._tex(_detail,"",center,star_extent)
		star.texture = load("res://assets/local/"+STAR_ART+"chr_star_on.png")
		star.name = "CollectionStar%d" % (i+1)
	var center := flower_rb - Vector2(10,17) - Vector2(56,56)
	_upgrade_entry = _app._image_button(_detail,"CollectionUpgrade","武将进阶 · 五星特权",Upgrade.ART+"chr_advance_btn1.png",
		center,Vector2(112,112),_open_upgrade,"","MidButton")
	_upgrade_entry.tooltip_text = "本地五星，查看已解锁的武将表现"
	var fx := AdvanceFX.new()
	fx.name = "CollectionAdvanceTimeline"
	if fx.mount(_app.BASE):
		_upgrade_entry.add_child(fx)
		fx.position = _upgrade_entry.size/2
		_advance_fx = fx
		fx.set_motion(Prefs.live().motion == "full")
	else:
		fx.free()
		_app._tex(_upgrade_entry,Upgrade.ART+"chr_advance_btn_text.png",_upgrade_entry.size/2,Vector2(198,116))


func _open_upgrade() -> void:
	if is_instance_valid(_upgrade_view) or is_instance_valid(_voice_dialog): return
	_voice.stop()
	_set_detail_modal(true)
	_upgrade_view = Upgrade.new()
	_upgrade_view.name = "CollectionUpgradeView"
	add_child(_upgrade_view)
	move_child(_upgrade_view,_edge.get_index())
	var point := _upgrade_entry.position+_upgrade_entry.size/2+Vector2(40,10)
	var cid: Dictionary = _active.profile
	_upgrade_view.build(_app,point,str(cid.get("name",_active.name)),load(_active.path) as Texture2D,_close_upgrade,_spells)
	_upgrade_view.relayout(_visible_area)


func _close_upgrade() -> void:
	remove_child(_upgrade_view)
	_upgrade_view.queue_free()
	_upgrade_view = null
	_set_detail_modal(false)
	_upgrade_entry.grab_focus()


func _mount_relation_entry() -> void:
	var hero := str(_active.hero_id)
	var links: Dictionary = _relations.get("links",{})
	if not links.has(hero) or links[hero].is_empty(): return
	# Collect_Detail_ChrAndSkin:5466–5480, 5580–5587. Keep a distinct stock art hit area.
	# No account-dependent Share/Avatar action has been inserted before it.
	_relation_entry = _app._image_button(_detail,"CollectionRelations","武将关系图",
		Relations.ART+"pubtn_chr_relation.png",Vector2(54,680),Vector2(103,80),_open_relations.bind(hero),"","MidButton")


func _open_relations(hero: String) -> void:
	if is_instance_valid(_relation_view): return
	_voice.stop()
	_detail.hide()
	_relation_view = Relations.new()
	_relation_view.name = "CollectionRelationship"
	add_child(_relation_view)
	move_child(_relation_view,_edge.get_index())
	_relation_view.build(_app,_relations,hero)
	_relation_view.relayout(_visible_area)


func _mount_portrait() -> void:
	# Layer 1: local portrait fallback inside the stock detail slot. The
	# original getHighSprite prefers bface/char or bface/skin; this PC install
	# does not ship per-hero HD here. Never deform the available texture.
	_preview = _app._tex(_detail,"",DETAIL_FACE.get_center(),DETAIL_FACE.size)
	_preview.name = "CollectionDetailPortrait"
	_preview.texture = load(_active.path) as Texture2D
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_preview_motion = SkinPreview.attach(_preview)
	_preview_motion.present(str(_active.hero), _selection)
	_portrait_opener = Button.new()
	_portrait_opener.name = "ExpandCollectionPortrait"
	_portrait_opener.accessibility_name = "全屏查看当前立绘"
	_portrait_opener.flat = true
	_portrait_opener.pressed.connect(_open_full_portrait)
	_place_child(_detail,_portrait_opener,DETAIL_FACE)
	var art := _mount(_detail,DETAIL_FRAME)
	art.name = "CollectionPortraitChrome"
	_portrait_frame = NinePatchRect.new()
	_portrait_frame.name = "CollectionPortraitFrame"
	_portrait_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_portrait_frame.patch_margin_left = 120
	_portrait_frame.patch_margin_right = 102
	_portrait_frame.patch_margin_top = 370
	_portrait_frame.patch_margin_bottom = 370
	_place_child(art,_portrait_frame,Rect2(Vector2.ZERO,DETAIL_FRAME.size))
	_preview_name = _app._label(art,"",38,Vector2(75,DETAIL_FRAME.size.y-600+115),Vector2(50,230))
	_preview_name.name = "CollectionPortraitName"
	_preview_name.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_preview_name.add_theme_constant_override("outline_size",5)
	_preview_name.add_theme_constant_override("line_spacing",6)
	_skin_caption = _app._label(art,_active.name if not _selection.is_empty() else "",21,Vector2(314,724),Vector2(417,37))
	_hp_stack = _mount(art,Rect2(44,360,60,311))
	_hp_stack.name = "CollectionHealth"


func _open_full_portrait() -> void:
	if is_instance_valid(_full_portrait) or _preview.texture == null: return
	if is_instance_valid(_upgrade_view) or is_instance_valid(_voice_dialog): return
	_full_portrait = ColorRect.new()
	_full_portrait.name = "CollectionFullPortrait"
	_full_portrait.color = Color("#171216")
	_full_portrait.mouse_filter = MOUSE_FILTER_STOP
	add_child(_full_portrait)
	_set_detail_modal(true)
	_detail.hide()
	_edge.hide()
	_full_face = _app._tex(_full_portrait,"",Vector2.ZERO,Vector2.ZERO)
	_full_face.name = "FullPortraitArt"
	_full_face.texture = _preview.texture
	var path := _preview.texture.resource_path
	var id := path.get_file()
	var group := "skin" if not _selection.is_empty() else "char"
	var high := "res://assets/local/original_pc/bface/"+group+"/"+id
	if ResourceLoader.exists(high,"Texture2D"):
		_full_face.texture = load(high)
	_full_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_full_back = _app._image_button(_full_portrait,"CloseFullPortrait","返回武将详情","pubbtn_back.png",
		Vector2.ZERO,Vector2(85,85),_close_full_portrait)
	_fit_full_portrait(_visible_area)
	_full_back.grab_focus()
	_queue_full_motion()


func _queue_full_motion() -> void:
	# Explicit collection previews are read-only and stay on the selected skin.
	# Don't turn on a saved battle skin, even if it has the same hero.
	if _selection.is_empty() or Prefs.live().motion != "full": return
	var hero := FullSkinCatalog.canonical(str(_active.hero))
	var skin := _selection
	var preferred := FullSkinForms.motion_for(hero, skin)
	var ticket := _full_ticket
	if preferred != null:
		var parts: PackedStringArray = preferred.parts(0)
		if parts.is_empty(): return
		FullMotionLoads.live().prepare(parts, _open_full_form.bind(preferred, parts.size(), ticket))
		return
	var path := FullMotion.clip_path(hero, skin)
	if not path.is_empty():
		FullMotionLoads.live().prepare(PackedStringArray([path]), _open_full_clip.bind(path, hero, skin, ticket))
	elif not FullSkinCatalog.standard_pack_path(hero, skin).is_empty():
		# Installed ordinary PC packs are evaluated live; the fullscreen
		# surface still fits the portrait rather than stretching the art.
		var player := SkinPreview.Native.new()
		if not player.build(hero, skin, "", true):
			player.free()
			return
		_mount_full_rig(player)
		player.playback_failed.connect(func() -> void:
			if _full_rig == player: _full_face.show())


func _can_mount_full(ticket: int) -> bool:
	return is_inside_tree() and ticket == _full_ticket and is_instance_valid(_full_portrait) \
		and Prefs.live().motion == "full"


func _open_full_clip(art: Dictionary, path: String, hero: String, skin: String, ticket: int) -> void:
	if not _can_mount_full(ticket): return
	var clip := FullMotion.as_clip(art.get(path), hero, skin)
	if clip == null: return
	var player := FullMotionPlayer.new()
	player.full_art_view = true
	_mount_full_rig(player)
	player.set_motion(clip)


func _open_full_form(art: Dictionary, profile: GDScript, count: int, ticket: int) -> void:
	if not _can_mount_full(ticket) or art.size() != count: return
	var player: FullSkillPlayer = profile.new()
	_full_portrait.add_child(player)
	if not player.build(0):
		player.queue_free()
		return
	_mount_full_rig(player)


func _mount_full_rig(player: Control) -> void:
	player.name = "FullPortraitMotion"
	_full_rig = player
	if player.get_parent() == null: _full_portrait.add_child(player)
	_full_portrait.move_child(player,_full_back.get_index())
	_fit_full_portrait(_visible_area)
	_full_face.hide()


func _fit_full_portrait(area: Rect2) -> void:
	_place_child_rect(_full_portrait,area)
	_place_child_rect(_full_face,Rect2(Vector2.ZERO,area.size))
	_full_back.position = Vector2(area.size.x-_full_back.size.x,0)
	if is_instance_valid(_full_rig):
		var reference := Vector2(FullSkillPlayer.EXTENT)
		var height := minf(area.size.y, area.size.x * reference.y / reference.x)
		var screen := reference * (height / reference.y)
		_full_rig.position = (area.size-screen) * 0.5
		if _full_rig is FullSkillPlayer:
			_full_rig.scale = Vector2.ONE * (height / reference.y)
		elif _full_rig is SkinPreview.Native:
			_full_rig.size = screen
		else:
			_full_rig.size = area.size*0.94
			_full_rig.position = (area.size-_full_rig.size)*0.5


func _place_child_rect(node: Control, at: Rect2) -> void:
	node.position = at.position
	node.size = at.size


func _close_full_portrait() -> void:
	_full_ticket += 1
	_full_rig = null
	remove_child(_full_portrait)
	_full_portrait.queue_free()
	_full_portrait = null
	_detail.show()
	_edge.show()
	_set_detail_modal(false)
	_portrait_opener.grab_focus()


func _refresh_portrait_chrome() -> void:
	var mode := _mode()
	var country := clampi(int(mode.get("country", 0)),0,7)
	var second := int(mode.get("country2", 0))
	var purple := bool(mode.get("purple", false))
	var frame := "chr_detail_frame_%d%s.png" % [country, "_2" if country==4 and purple else ""]
	# Utils.getCountryChrDetailPic uses the ordered pair, not alphabetic order.
	if second>0 and second<5 and country>0 and country!=second:
		var dual := "dual_chr_detail_frame_%d_%d%s.png" % [country,second,"_2" if purple and 4 in [country,second] else ""]
		if ResourceLoader.exists(_app.BASE + DETAIL_ART + dual,"Texture2D"): frame = dual
	var path: String = _app.BASE + DETAIL_ART + frame
	_portrait_frame.texture = load(path) as Texture2D if ResourceLoader.exists(path,"Texture2D") else null
	var hero_name: String = mode.get("name",_active.profile.get("name",_active.name))
	_preview_name.text = "\n".join(hero_name.split("",false))
	for child in _hp_stack.get_children():
		_hp_stack.remove_child(child)
		child.queue_free()
	if mode.is_empty() or _is_skin: return # The original skin-mode detail hides the character HP rail.
	var hp := int(mode.hp)
	var shield := int(mode.shield)
	if hp<=0: return
	var color := second if second>0 and second<5 else country
	var point := Vector2(30,291)
	if mode.group=="guozhan":
		var n := ceili(hp/2.0)
		for i in n:
			var style := 2 if i==n-1 and hp%2==1 else 1
			_pip("chr_detail_guo_hp_%d_%d.png" % [maxi(1,color),style],point - Vector2(0,45*(n-1-i)))
	elif hp + int(shield>0) <= 5:
		for i in hp:
			var empty := "_none" if int(mode.initial_hp)>0 and i>=int(mode.initial_hp) else ""
			_pip("chr_detail_hp_%d%s.png" % [color,empty],point - Vector2(0,45*i))
		if shield>0:
			_pip("chr_detail_shield.png",point - Vector2(0,45*hp))
	else:
		# Compact readout mirrors the original high-HP branch without a live HP claim.
		_pip("chr_detail_hp_%d.png" % color,point - Vector2(0,51))
		var start := int(mode.initial_hp)
		var value := str(hp) if start<=0 or start==hp else "%d/%d" % [start,hp]
		_app._label(_hp_stack,value,19,point,Vector2(58,35))
		if shield>0:
			_pip("chr_detail_shield.png",point - Vector2(0,107))
			_app._label(_hp_stack,str(shield),17,point - Vector2(0,107),Vector2(40,42))


func _pip(file: String, center: Vector2) -> void:
	_app._tex(_hp_stack,DETAIL_ART+file,center,Vector2(35,39))


func _detail_data() -> Dictionary:
	return _detail_index.get(str(_active.get("hero_id", 0)), {})


func _mode() -> Dictionary:
	return _mode_rows[_mode_index] if not _mode_rows.is_empty() else {}


func _mode_art(group: String) -> String:
	return DETAIL_ART + "chr_detail_mode_%s.png" % DETAIL_MODES[group][1]


func _build_modes() -> void:
	# L5819,5883,5891,5928: mode row is attached to frameSpr (534,400),
	# first mode +200 Y-up. Both sprite and hit target keep the right anchor.
	var row := Vector2(DETAIL_FRAME.position.x+534,DETAIL_FRAME.end.y-600)
	_mode_backing = _app._tex(_detail,DETAIL_ART+"chr_detail_mode_bg.png",row-Vector2(24,0),Vector2(48,48))
	_mode_backing.name = "CollectionModeBacking"
	# The local skin preview also exposes the available rules references.
	for i in _mode_rows.size():
		var group: String = _mode_rows[i].group
		var title: String = DETAIL_MODES[group][0]
		var button: Button = _app._hit(_detail,"CollectionMode_"+group,title,row+Vector2(-5,60*i),
			Vector2(79,82),_apply_mode.bind(i),"",false)
		button.tooltip_text = title
		_app._tex(button,_mode_art(group),button.size/2,Vector2(79,82)).name = "ModeArt"
		_mode_buttons.append(button)


func _apply_mode(i: int) -> void:
	_voice.stop()
	_mode_index = i
	_skill = 0
	_mode_backing.visible = not _mode_buttons.is_empty()
	var first_y := DETAIL_FRAME.end.y-600
	_mode_backing.position.y = first_y + 60*i - _mode_backing.size.y/2
	for j in _mode_buttons.size():
		var button := _mode_buttons[j]
		var icon := button.get_node("ModeArt") as TextureRect
		var extent := Vector2(79,82)*(1.0 if i==j else 0.69)
		var right := DETAIL_FRAME.position.x+534-5-(15 if i==j else 0)
		button.size = extent
		button.position = Vector2(right-extent.x,first_y+60*j-extent.y/2)
		icon.size = extent
		icon.position = Vector2.ZERO
	if not _mode_rows.is_empty():
		_mode_badge.texture = load(_app.BASE + _mode_art(str(_mode().group))) as Texture2D
	if _active.has("country_view") and _selection.is_empty():
		var path: String = _active.path if _mode().get("group","")=="guozhan" else Faces.portrait_path(_active.hero,"")
		if not path.is_empty(): _preview.texture = load(path) as Texture2D
	_refresh_portrait_chrome()
	_rebuild_spells()
	_update_body()


func _rebuild_spells() -> void:
	var mode := _mode()
	_spells = mode.get("spells", [])
	if mode.is_empty():
		# Source-only copies retain the catalog they already had; don't invent room variants.
		var p: Dictionary = _active.profile
		var ids: Array = p.get("spell_ids", [])
		var names: Array = p.get("skill_names", [])
		_spells = []
		for i in mini(ids.size(), names.size()):
			_spells.append({"id": ids[i], "name": names[i], "text": Spells.DESCRIPTIONS.get(int(ids[i]), "")})
	for child in _spell_row.get_children():
		_spell_row.remove_child(child)
		child.queue_free()
	_skill_controls.scroll_horizontal = 0
	for i in _spells.size():
		var title: String = _spells[i].name
		var width := clampf(24.0 * title.length() + 36.0, 83.0, 174.0)
		var extent := Vector2(width,52)
		var button: Button = _app._image_button(_spell_row, "CollectionSpell%d" % i, title,
			ART + "chr_detail_skill_name_bg.png", extent/2, extent, _choose_skill.bind(i), title)
		button.custom_minimum_size = extent
		button.tooltip_text = title
		var caption := button.get_child(1) as Label
		caption.clip_text = true
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.size.x = width - 10
		caption.position.x = 5


func _skin_shelf() -> void:
	_shelf = SkinShelf.new()
	_shelf.name = "CollectionSkinShelf"
	_place_child(_detail,_shelf,SkinShelf.BACKDROP)
	_shelf.build(_app,_active.hero,_selection,Faces.portrait_path(_active.hero,""),_preview_skin)
	_shelf.surface_clicked.connect(_set_shelf_folded.bind(false))


func _set_shelf_folded(folded: bool, immediate := false) -> void:
	if not immediate and (folded==_folded or _fold_motion!=null): return
	_folded = folded
	var target := FOLD_DROP if _folded else 0.0
	if immediate or Prefs.live().motion!="full":
		_draw_shelf_fold(target)
		return
	_fold_motion = _detail.create_tween()
	_fold_motion.tween_method(_draw_shelf_fold,_fold_drop,target,FOLD_SECONDS)
	_fold_motion.finished.connect(func()->void:_fold_motion=null)


func _draw_shelf_fold(drop: float) -> void:
	_fold_drop = drop
	_shelf.set_fold_drop(drop)
	_detail_panel.size.y = DETAILS_COMPACT+drop
	_detail_bottom.position.y = _detail_panel.size.y-23.0
	# The native movable trim only exists in the expanded description.
	_detail_bottom.visible = drop<FOLD_DROP
	_body.size.y = _detail_panel.size.y-_body.position.y-31.0


func _sync_fold_motion() -> void:
	if is_instance_valid(_full_portrait):
		_full_ticket += 1
		if is_instance_valid(_full_rig):
			_full_portrait.remove_child(_full_rig)
			_full_rig.queue_free()
			_full_rig = null
		_full_face.show()
		_queue_full_motion()
	if is_instance_valid(_advance_fx):
		_advance_fx.set_motion(Prefs.live().motion=="full")
	if _fold_motion and Prefs.live().motion!="full":
		_fold_motion.kill()
		_fold_motion=null
		_draw_shelf_fold(FOLD_DROP if _folded else 0.0)


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_detail) or not is_visible_in_tree() or is_instance_valid(_voice_dialog) or is_instance_valid(_upgrade_view) or is_instance_valid(_full_portrait): return
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT: return
	var p: Vector2 = _body.get_global_transform_with_canvas().affine_inverse()*event.position
	var in_text := Rect2(Vector2.ZERO,_body.size).has_point(p)
	if event.pressed:
		_body_press = in_text
	else:
		# Observe release in the description without consuming it or hijacking its scroll.
		if _body_press and in_text and not event.canceled: _set_shelf_folded(true)
		_body_press = false


func _preview_skin(skin: String, path: String, title: String) -> void:
	_voice.stop()
	_selection = skin
	if skin.is_empty() and _active.has("country_view") and _mode().get("group","")=="guozhan":
		path = _active.path
	_preview.texture = load(path)
	_preview_motion.present(str(_active.hero), skin)
	_skin_caption.text = title if not skin.is_empty() else ""
	_update_body()


func _choose_tab(tab: int) -> void:
	_voice.stop()
	_tab = tab
	for i in _tabs.size():
		var active := i==tab
		(_tabs[i].get_child(0) as TextureRect).visible = active
		var label := _tabs[i].get_child(1) as Label
		label.add_theme_color_override("font_color",Color("#ffefe3") if active else Color("#a4978d"))
		label.add_theme_color_override("font_outline_color",Color("#783321") if active else Color("#443833"))
	_update_body()


func _choose_skill(skill: int) -> void:
	_voice.stop()
	_skill = skill
	_update_body()


func _update_body() -> void:
	var p: Dictionary = _active.profile
	var mode := _mode()
	var spell: Dictionary = _spells[_skill] if _skill < _spells.size() else {}
	_skill_controls.visible = _tab==0
	_mode_badge.visible = _tab==0 and not mode.is_empty()
	_speaker.visible = _tab==0 and VoiceDialog.available(_app.BASE)
	for i in _spell_row.get_child_count():
		var plate := _spell_row.get_child(i).get_child(0) as TextureRect
		var texture := _skill_plates[int(i==_skill)]
		if texture!=null: plate.texture = texture
	match _tab:
		0:
			var desc: String = spell.get("text", "")
			_body.text = "本机暂无此武将的技能条目。" if spell.is_empty() else (
				str(spell.name) + "\n\n" + (desc if not desc.is_empty() else "本机未收录此技能的说明。"))
		1:
			var guide: String = mode.get("guide", "")
			_body.text = guide if not guide.is_empty() else "本机未收录此武将的攻略。"
		2:
			var name := String(p.get("name", _active.name))
			var cid := int(mode.get("character", _active.hero_id))
			var heading := "%s\n\n武将编号：%d" % [name,cid]
			if not p.is_empty() and cid==int(_active.hero_id):
				heading = "%s\n\n势力：%s\n体力：%s\n武将编号：%d" % [name,p.faction,p.hp,cid]
			var intro: String = _detail_data().get("intro", "")
			_body.text = heading if intro.is_empty() else heading + "\n\n" + intro
	_body.scroll_to_line(0)


func _sync_voice() -> void:
	_voice.volume_linear = Prefs.live().audio_level("voice")/100.0
	if _voice.volume_linear <= 0.0:
		_voice.stop()
		if is_instance_valid(_voice_dialog): _voice_dialog._sync_playback()


func _open_voices() -> void:
	if is_instance_valid(_voice_dialog) or not VoiceDialog.available(_app.BASE): return
	var mode := _mode()
	var cid := int(mode.get("character",_active.hero_id))
	var skin := _selection if cid==int(_active.hero_id) else ""
	var caption := str(mode.get("name",_active.profile.get("name",_active.name)))
	if not skin.is_empty() and not _skin_caption.text.is_empty(): caption += " · " + _skin_caption.text
	_set_detail_modal(true)
	_voice_dialog = VoiceDialog.new()
	_voice_dialog.name = "CollectionVoiceDialog"
	add_child(_voice_dialog)
	move_child(_voice_dialog,_edge.get_index())
	_voice_dialog.setup(_app,_voice,cid,skin,caption,_close_voices)
	_voice_dialog.relayout(_visible_area)
	_back_button.grab_focus()


func _set_detail_modal(active: bool) -> void:
	_detail.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if active else MOUSE_BEHAVIOR_INHERITED
	_detail.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if active else FOCUS_BEHAVIOR_INHERITED
	_shelf.set_surface_enabled(not active) # Its drag observer runs before GUI mouse filtering.
	if is_instance_valid(_advance_fx): _advance_fx.suspend(active)
	_body_press = false


func _close_voices() -> void:
	_voice.stop()
	remove_child(_voice_dialog)
	_voice_dialog.queue_free()
	_voice_dialog = null
	_set_detail_modal(false)
	_speaker.grab_focus()


static func _place_child(parent: Control,item: Control, rect: Rect2) -> void:
	parent.add_child(item)
	item.position = rect.position
	item.size = rect.size


static func _mount(parent: Control,rect: Rect2) -> Control:
	var box := Control.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	_place_child(parent,box,rect)
	return box
