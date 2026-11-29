extends "res://tests/test_native_demo_front.gd"
## Actual hall -> both UiCltWarr routes -> detail -> restore, Windows framebuffer.
const Collection := preload("res://presentation/original_pc/front/hall_collection_view.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows client"):return
	create_timer(90.0).timeout.connect(func()->void:printerr("PC_HALL_COLLECTION timeout");quit(1))
	root.size=Vector2i(1334,750)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app=scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") \
			or not await signin("local-collection-check",PASS_A):return
	AudioServer.set_bus_mute(0,true)
	var initial_prefs: String = app.accounts.current.prefs
	if not await tap("Characters"):return
	if not ck(app._overlay.name=="NativeCollection","hall Characters opens collection, not unavailable"):return
	var pane: Collection = app._overlay.get_node("CollectionPane")
	if not ck(not pane._is_skin and pane._all.size()>120 and pane._matching.size()==pane._all.size(),
			"local character book with its native ordered package list"):return
	if not ck(_check_warr(btn("CollectionItem_1")),"Liu Bei uses original unscaled faction frame, art breakout, vertical name and neutral skin count"):return
	if not ck(pane._matching.slice(0,8).map(func(row: Dictionary)->String:return row.id) \
			== ["1","2","11","9","6","3","5","15"],"first two rows follow the original standard pack sequence"):return
	if not ck(btn("CollectionToHeroes")==null and btn("CollectionToSkins")==null
			and pane.find_child("CollectionTitle",true,false)==null and pane.find_child("CollectionCount",true,false)==null,
			"native album has no extra book switches or debug captions"):return
	var pos0 := pane._matching[0]
	var first := btn("CollectionItem_"+pos0.id)
	var fourth := btn("CollectionItem_"+pane._matching[3].id)
	var fifth := btn("CollectionItem_"+pane._matching[4].id)
	if not ck(first!=null and fourth!=null and fifth!=null and first.position.y==fourth.position.y
			and first.position.x==fifth.position.x and fifth.get_global_rect().position.y-first.get_global_rect().position.y==281.0 and first.size==Vector2(176,266)
			and fourth.position.x-first.position.x >= 3*(176+45),
			"four-column native item extent and 15/45 spacing floors"):return
	if not ck(pane._tiles.size()<25 and pane._tiles.size()<pane._all.size(),"native-sized visible row mount, not all textures live"):return
	pane._scroll.scroll_vertical=1700
	await frames()
	if not ck(not pane._tiles.has(0) and pane._tiles.size()<25,"scroll drops distant texture buttons"):return
	var restored_scroll := pane._scroll.scroll_vertical
	if not await tap("CollectionRankArrow") or not ck(pane._nested_rank!=null,"rank arrow shares the source route"):return
	if not await tap("RankBack") or not ck(pane._nested_rank==null and pane._scroll.scroll_vertical==restored_scroll
			and root.gui_get_focus_owner()==btn("CollectionRankArrow"),"nested rank retains the scrolled book and previous focus"):return
	pane._scroll.scroll_vertical=0
	await frames()
	await _draw("01-hall-hero-collection.png")
	for extent: Vector2i in [Vector2i(1024,768),Vector2i(3840,2160),Vector2i(1600,720)]:
		root.size = extent
		await frames(6)
		if not ck(root.size==extent and _check_warr(btn("CollectionItem_1")) and _uniform_item(btn("CollectionItem_1"))
				and _book_edges_follow_view(pane),
				"actual resized window keeps item transforms and native artwork ratio: "+str(extent)):return
		await _draw("01-hall-hero-collection-%dx%d.png"%[extent.x,extent.y])
	var area := pane._visible_area
	var wide_extent: Vector2 = pane._grid().size
	if not ck(wide_extent.x==930+area.size.x-1334 and wide_extent.x>1100,
			"wide list uses added logical width, not a centered 930pt rectangle"):return
	if not await tap("CollectionTag2_5") or not ck(pane._catalog.chosen=="51" and pane._matching.size()==27,
			"神话再临 opens the shipped standard group, not a renamed faction filter"):return
	if not await tap("CollectionTag3_52") or not ck(pane._catalog.chosen=="52" and pane._matching[0].id=="26",
			"right-side 风 tab uses source ordering and exact membership"):return
	var wind_button: Button = btn("CollectionTag3_52")
	if not ck(wind_button.button_pressed and wind_button.get_node("TagPlate").texture.resource_path.ends_with("/clt_lvl3_btn_fg.png"),
			"selected subgroup uses dedicated original art"):return
	if not await tap("CollectionPower") or not ck(pane._nested_rank!=null and app._overlay.name=="NativeCollection",
			"native power ribbon opens the actual officer map above the current book"):return
	await create_timer(0.4).timeout
	if not await tap("OfficialRankTier0") or not ck(pane._nested_rank._selected==0,"nested rank can inspect genuine tier criteria"):return
	if not await tap("RankDetailClose") or not ck(pane._nested_rank!=null and pane._nested_rank._selected==-1,
			"first rank back dismisses only criteria"):return
	if not await tap("RankBack") or not ck(pane._nested_rank==null and pane._catalog.chosen=="52"
			and root.gui_get_focus_owner()==btn("CollectionPower"),"rank back restores subgroup and exact opener focus"):return
	if not await tap("CollectionTag1_hot") or not ck(pane._catalog.chosen=="132" and btn("CollectionTag3_131").disabled
			and pane._matching[0].id=="925","hot page selects static new items without pretending to know player recommendations"):return
	var rail := pane._catalog.get_node("CollectionPackages") as ScrollContainer
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.position = rail.get_global_transform_with_canvas()*Vector2(120,115)
	wheel.global_position = wheel.position
	for i in 22:
		wheel.pressed = true
		root.push_input(wheel,true)
		var release := wheel.duplicate() as InputEventMouseButton
		release.pressed = false
		root.push_input(release,true)
	await frames()
	if not ck(rail.scroll_vertical>0,"left package rail handles its own wheel and reveals late categories"):return
	rail.ensure_control_visible(btn("CollectionTag2_11"))
	await frames()
	if not await tap("CollectionTag2_11") or not ck(pane._catalog.chosen=="101" and pane._matching.size()>100
			and pane._catalog.ordered_ids("101").size()>=pane._matching.size(),
			"country membership comes from installed original country portraits: %s / %d / %d / %d" % [pane._catalog.chosen,pane._matching.size(),pane._country_rows.size(),pane._catalog.book.size()]):return
	var titles := pane._bands.filter(func(b: Dictionary)->bool: return b.has("group"))
	if not ck(titles[0].group.name=="国战君主武将组" and titles[1].group.name=="国战武将组1"
			and titles[0].height==40 and titles[1].y-titles[0].y==600,
			"first group draws a 40pt heading and two 280pt rows"):return
	await _draw("01c-country-lords.png")
	pane._scroll.scroll_vertical = int(titles[1].y)-6
	await frames()
	var guan := btn("CollectionItem_2")
	var jia := btn("CollectionItem_24")
	if not ck(guan!=null and int(guan.get_meta("variant_id"))==32016 and int(guan.get_meta("face_id"))==2
			and jia!=null and jia.find_child("WarrPortrait",true,false).texture.resource_path.ends_with("/country/char/32047.png"),
			"alias resolves variant identity and AvtId while native variant art is not replaced by identity art"):return
	var country_y := pane._scroll.scroll_vertical
	if not await tap("CollectionItem_2") or not ck(pane._mode().group=="guozhan" and int(pane._mode().character)==32016
			and pane._active.hero=="pc_hero_2" and "武圣" in pane._body.text,"country card opens native mode without rewriting hero key"):return
	if not await tap("Close") or not ck(pane._scroll.scroll_vertical==country_y and root.gui_get_focus_owner()==guan,
			"country card restores position and focus"):return
	pane._scroll.scroll_vertical = int(titles[7].y)+100
	await frames()
	var dual := btn("CollectionItem_32092")
	if not ck(dual!=null and dual.get_node("WarrFrame").texture.resource_path.ends_with("chara_face_frame_1_3.png")
			and dual.get_node("WarrFrame").size==Vector2(176,234) and dual.find_child("WarrCountry",true,false)==null,
			"direct country ID 32092 gets ordered dual-faction card and no single mark"):return
	await _draw("01d-country-dual.png")
	rail.ensure_control_visible(btn("CollectionTag2_9"))
	await frames()
	if not await tap("CollectionTag2_9") or not ck(pane._catalog.chosen=="81"
			and pane._bands.any(func(b: Dictionary)->bool:return b.has("group") and b.group.name.begins_with("SP武将组")),
			"SP uses original headings instead of the ungrouped grid"):return
	if not await tap("CollectionTag1_all"):return
	if not await tap("CollectionConditions") or not await tap("CollectionFaction_1") or not await tap("CollectionGrade1"):return
	var paper := pane._condition_panel.get_node("CollectionFilterPaper") as NinePatchRect
	if not ck(paper.position==btn("CollectionConditions").position+Vector2(-221.5,74) and paper.size.x==432 and paper.size.y>=558
			and paper.texture.resource_path.ends_with("/lobby_help_bg.png") and pane._condition_arrow.flip_v
			and btn("CollectionStar0").disabled and btn("CollectionOwned0").disabled,
			"stock under-button popup, nine-patch paper and unavailable server filters"):return
	await _draw("01b-conditions.png")
	if not ck(pane._matching.size()>10 and pane._matching.all(func(row: Dictionary)->bool:
		var metadata: Dictionary = pane._catalog.conditions[row.id]
		return 1 in PackedInt32Array(metadata.countries) and int(metadata.grade)==1
	) and pane._condition_label.text=="已筛选","immediate updates intersect quality and country"):return
	if not await tap("CollectionFilterReset") or not ck(pane._matching.size()==pane._all.size() and pane._condition_label.text=="条件筛选",
			"original reset clears selections immediately without closing"):return
	if not await tap("CollectionFaction_1") or not await tap("CollectionGrade1"):return
	var filter_button := btn("CollectionConditions")
	await click_here(filter_button.get_global_transform_with_canvas()*(filter_button.size/2))
	if not ck(pane._condition_panel==null and not pane._condition_arrow.flip_v and root.gui_get_focus_owner()==filter_button,
			"clicking the outside mask dismisses and restores filter focus"):return
	var count_with_filter := pane._matching.size()
	if not await collection_query("liubei") or not ck(btn("SearchResult_1")!=null and pane._matching.size()==count_with_filter
			and btn("SearchResult_1").get_node("ResultName").text=="刘备"
			and btn("SearchResult_1").position.x==0,
			"independent full-book native pinyin search leaves the active page filter intact"):return
	if not await tap("SearchKeep"):return
	var dialog := pane._search_panel
	if not ck(dialog._panel.size.is_equal_approx(pane._visible_area.size*Vector2(0.54,0.70))
			and dialog._shade.get_rect()==pane._visible_area,"search stays centered at original proportions and mask covers all edges"):return
	if not ck(btn("SearchResult_1").get_node_or_null("ResultState")==null,
			"unknown inventory leaves stock search status blank instead of adding a substitute caption"):return
	await _draw("01e-independent-search.png")
	if not await tap("SearchResult_1") or not ck(pane._detail!=null and pane._active.hero=="pc_hero_1",
			"search row opens actual Liu Bei detail"):return
	if not ck("仁德" in pane._body.text and pane._skill_controls.visible,"skill tab uses installed spell description"):return
	if not await tap("CollectionVoicePreview") or not await tap("CollectionTake_31_1") or not ck(pane._voice.playing and pane._voice.stream.resource_path.ends_with("/SKILL_31_1_1.mp3"),
			"voice preview starts installed Liu Bei spell audio"):return
	if not await tap("Close") or not await tap("CollectionSpell1") or not ck("激将" in pane._body.text and not pane._voice.playing,
			"second skill is selectable and cancels previous voice"):return
	if not await tap("CollectionTab1") or not ck("手牌分配给队友" in pane._body.text and not pane._speaker.visible,
			"local CharacterData guide without contacting the remote article"):return
	if not await tap("CollectionTab2") or not ck("势力：蜀" in pane._body.text and "体力：4" in pane._body.text,
			"local profile data on intro tab"):return
	if not await tap("CollectionTab0"):return
	await _draw("02-hero-detail.png")
	if not await tap("Close") or not ck(pane._detail==null and pane._search_panel.editor.text=="liubei"
			and pane._country_filter==[1] and root.gui_get_focus_owner()==btn("SearchResult_1"),
			"detail back restores retained results and the exact opener"):return
	if not await tap("SearchClose") or not ck(pane._matching.size()==count_with_filter and root.gui_get_focus_owner()==btn("CollectionSearchSubmit"),
			"search closes to intact book and restores search focus"):return
	if not await tap("Close") or not ck(app._overlay==null and root.gui_get_focus_owner()==btn("Characters"),
			"book back restores actual hall shortcut"):return
	root.size=Vector2i(1024,768)
	await frames(6)
	if not await tap("Skins") or not ck(app._overlay.name=="NativeCollection","hall Skins opens same shared UI in skin mode"):return
	pane=app._overlay.get_node("CollectionPane")
	if not ck(pane._is_skin and pane._all.size()>500 and pane._all.all(func(row:Dictionary)->bool:
			return row.path.ends_with("/"+str(row.skin)+".png")),"skin results require actual installed skin art"):return
	var currency := pane.find_child("CollectionCurrency",true,false) as TextureRect
	if not ck(currency.texture.resource_path.ends_with("/store_big300_620038.png") and btn("CollectionConditions").visible
			and pane._bands[0].has("lane"),"skin book has native currency and own horizontal rows"):return
	if not await tap("CollectionConditions") or not ck(btn("SkinFilter1").disabled and btn("SkinFilter2").disabled
			and btn("SkinFilter5").disabled and pane._condition_panel.get_node_or_null("CollectionFilterPaper")==null,
			"skin uses its own combo; online ownership and synthesis are not guessed"):return
	if not await tap("SkinFilter3") or not ck(pane._matching.size()>30 and pane._matching.all(func(r:Dictionary)->bool:return r.grade==4),
			"original epic filter uses config grade 4"):return
	if not await tap("CollectionConditions") or not await tap("SkinFilter4") or not ck(pane._matching.size()>10
			and pane._matching.all(func(r:Dictionary)->bool:return r.version>0),
			"original dynamic filter uses configured motionPicver, not ownership"):return
	if not await tap("CollectionConditions") or not await tap("SkinFilter0"):return
	var lane := pane._band_nodes[0].get_node("SkinBookLane") as ScrollContainer
	var at := lane.get_global_transform_with_canvas()*Vector2(415,145)
	await mouse(at,true)
	var drag := InputEventMouseMotion.new()
	drag.position = lane.get_global_transform_with_canvas()*Vector2(220,145)
	drag.global_position = drag.position
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag,true)
	await frames()
	await mouse(drag.position,false)
	if not ck(lane.scroll_horizontal>100 and pane._detail==null,"desktop drag scrolls only the lane, not a skin detail"):return
	lane.scroll_horizontal = 0
	await frames()
	await _draw("01f-skin-book-4x3.png")
	if not await collection_query("104") or not ck(not pane._search_panel.keep,"skin re-entry starts with unchecked result retention") or not await tap("SearchResult_104") 			or not ck(pane._selection=="104" and pane._preview.texture.resource_path.ends_with("/skin/104.png"),
			"skin search opens selected installed art, not base fallback"):return
	var shelf: Control = app.find_child("CollectionSkinShelf",true,false)
	wheel = InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.pressed=true
	wheel.position=shelf.get_global_transform_with_canvas()*(shelf.size/2)
	root.push_input(wheel,true)
	await frames()
	if not await tap("CollectionSwatch_base") or not ck(pane._selection=="" and not pane._preview.texture.resource_path.ends_with("/skin/104.png"),
			"skin rail can switch to base portrait"):return
	if not await tap("CollectionSwatch_104") or not ck(pane._selection=="104" and app.accounts.current.prefs==initial_prefs,
			"previewing does not equip or write account preferences"):return
	var caption: Label = btn("CollectionSwatch_104").find_child("CardCaption",true,false)
	var name_plate := caption.get_parent() as TextureRect
	if not ck(name_plate.size==Vector2(62,56) and name_plate.clip_contents and caption.clip_text
			and caption.text.length()<=5 and not caption.text.contains("*"),"skin names are confined to their own thumbnail"):return
	await _draw("03-skin-preview-4x3.png")
	if not await tap("Close") or not ck(pane._search_panel==null and root.gui_get_focus_owner()==btn("CollectionSearchSubmit"),
			"unchecked keep returns directly to the album"):return
	if not await tap("Close") or not ck(app._overlay==null and root.gui_get_focus_owner()==btn("Skins"),
			"the separate skin route returns to its own hall shortcut"):return
	if not await tap("Characters"):return
	pane=app._overlay.get_node("CollectionPane")
	if not ck(not pane._is_skin,"hero album is a separate hall route"):return
	if not await collection_query("未收录ABC") or not ck(pane._search_panel._hint.visible,"no-result feedback stays in dialog"):return
	var esc:=InputEventKey.new()
	esc.keycode=KEY_ESCAPE;esc.pressed=true
	root.push_input(esc,true)
	await frames()
	if not ck(pane._search_panel==null and root.gui_get_focus_owner()==btn("CollectionSearchSubmit"),
			"first Escape dismisses focused search only"):return
	if not await tap("Close") or not ck(app._overlay==null and root.gui_get_focus_owner()==btn("Characters"),
			"second close restores hero shortcut"):return
	_write()
	print("PC_HALL_COLLECTION PASS ",proofs.filter(func(t:Dictionary)->bool:return t.get("ok",false)).size())
	quit()


func _check_warr(tile: Button) -> bool:
	if tile == null: return false
	var frame := tile.get_node_or_null("WarrFrame") as TextureRect
	if frame == null or frame.texture == null: return false
	var portrait := frame.get_node("WarrPortrait") as TextureRect
	var country := frame.get_node("WarrCountry") as TextureRect
	var strip := frame.get_node("WarrNameStrip")
	var first := strip.get_child(0) as Label
	var second := strip.get_child(1) as Label
	var bottom := tile.get_node("WarrStar_0") as TextureRect
	var top := tile.get_node("WarrStar_3") as TextureRect
	var count := tile.get_node("WarrSkinCount") as Label
	var bg := tile.get_node("WarrSkinCountBG") as TextureRect
	var icon := tile.get_node("WarrSkinCountIcon") as TextureRect
	return frame.texture.resource_path.ends_with("/chara_face_frame_gz_shu.png") \
		and frame.size==Vector2(175,233) and frame.position==Vector2(0,33) \
		and portrait.size==Vector2(138,253) and portrait.position==Vector2(31,-25) \
		and country.texture.resource_path.ends_with("/country_shu.png") \
		and first.text=="刘" and second.text=="备" and second.position-first.position==Vector2(0,20) \
		and bottom.texture.resource_path.ends_with("/pub_star01.png") and bottom.size==Vector2(28,28) and _gray_sprite(bottom.texture) \
		and top.position-bottom.position==Vector2(0,-60) and tile.get_node_or_null("WarrStar_4")==null \
		and icon.texture.resource_path.ends_with("/warr_skin_ic0.png") and bg.flip_h and count.text.ends_with("/15") \
		and int(count.text.get_slice("/",0))>0 and "非账号持有" in tile.tooltip_text


func _uniform_item(tile: Button) -> bool:
	var matrix := root.get_final_transform() * tile.get_global_transform_with_canvas()
	return absf(matrix.x.length()-matrix.y.length()) < 0.002


func _gray_sprite(texture: Texture2D) -> bool:
	var pixels := texture.get_image()
	if pixels == null or pixels.is_empty(): return false
	for y in pixels.get_height():
		for x in pixels.get_width():
			var c := pixels.get_pixel(x,y)
			if c.a>0.6 and c.s>0.12: return false
	return true


func _book_edges_follow_view(pane: Collection) -> bool:
	var area := pane._visible_area
	var left := pane._catalog.get_node("CollectionPackages") as Control
	var right := pane._catalog.get_node("CollectionSubgroups") as Control
	var banner := pane.find_child("CollectionBanner",true,false) as Control
	var search := btn("CollectionSearchSubmit")
	var grid := pane._grid()
	return left.position.x==area.position.x and right.position.x+right.size.x==area.end.x \
		and banner.position==area.position and search.position.x+search.size.x==area.end.x-110 \
		and grid.position.x-left.position.x==238 and is_equal_approx(right.position.x-grid.end.x,1)
