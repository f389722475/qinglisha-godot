extends "res://tests/test_native_demo_front.gd"
## Exercise original skin-table input and selection through both hall entrances.
const Shelf := preload("res://presentation/original_pc/front/collection_skin_shelf.gd")
const Badge := preload("res://presentation/original_pc/front/collection_shelf_badge.gd")
const Collection := preload("res://presentation/original_pc/front/hall_collection_view.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows client"):return
	create_timer(90.0).timeout.connect(func()->void:printerr("PC_HALL_SKIN_SHELF timeout");quit(1))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") \
			or not await signin("local-skin-shelf",PASS_A):return
	AudioServer.set_bus_mute(0,true)
	Prefs.live().choose_motion("full")
	var initial_prefs: String = app.accounts.current.prefs
	var initial_rev: int = app.accounts.current.rev
	if not await tap("Characters"):return
	if not await collection_query("刘备"):return
	if not await tap("SearchResult_1"):return
	var pane: Collection = app._overlay.get_node("CollectionPane")
	var shelf: Shelf = app.find_child("CollectionSkinShelf",true,false)
	if not ck(shelf.size.x==630 and shelf._entries.size()==16 and shelf._entries[1].skin=="104"
			and shelf._entries[2].skin=="107" and shelf._entries.back().skin=="105",
			"PC 630-wide table and grade-ordered native list"):return
	var bx := shelf.get_node("SkinShelfFade") as TextureRect
	var native_portrait := shelf._buttons[0].get_node("SwatchArt/SwatchPortrait") as TextureRect
	if not ck(shelf.get_rect()==Rect2(647,415,630,272)
			and shelf._viewport.get_rect()==Rect2(25,-8,540,280) and shelf._viewport.clip_contents
			and bx.get_rect()==Rect2(0.5,239.5,629,33) and bx.get_parent()==shelf
			and shelf._buttons[0].size==Vector2(180,280)
			and native_portrait.size==native_portrait.texture.get_size()
			and native_portrait.get_rect().end.y==235.0
			and shelf._buttons[0].get_node("SwatchArt/SwatchFrame").size==Vector2(164,247),
			"original backdrop, 3-card clipping width, bottom fade and unscaled texture geometry"):return
	var epic := shelf._buttons[1].get_node("SwatchArt/SwatchGrade") as Badge
	if not ck(epic!=null and epic.position==Vector2(130,39) and epic.scale.is_equal_approx(Vector2(0.65,0.65))
			and shelf._buttons[1].get_node_or_null("SwatchArt/SwatchDynamicMark")==null,
			"installed Liu Bei skin 104 has the native epic clip and no invented motion flag"):return
	if not ck(shelf.clip_contents and not shelf._back_hint.visible and shelf._forward_hint.visible
			and shelf._buttons[0].get_node("SwatchArt").scale.x>shelf._buttons[1].get_node("SwatchArt").scale.x,
			"base cell starts selected at left edge with only right overflow hint"):return
	if not ck(pane._folded and shelf.size.y==272 and shelf._lane.position.y==110
			and pane._detail_panel.size.y==464 and not pane._detail_bottom.visible,
			"character book opens with the original lower shelf and full text panel"):return
	var body_height: float = pane._body.size.y
	var tab_top: float = btn("CollectionTab0").position.y
	await _draw("00-character-shelf-lowered.png")
	var arrow := shelf._forward_hint.get_global_transform_with_canvas()*(shelf._forward_hint.size/2)
	await click_here(arrow)
	if not ck(shelf._offset==0 and pane._selection.is_empty(),"original overflow arrow is not a page button"):return
	await create_timer(0.26).timeout
	if not ck(not pane._folded and shelf._lane.position.y==0 and pane._detail_panel.size.y==354
			and pane._detail_bottom.visible and pane._body.size.y==body_height-110
			and btn("CollectionTab0").position.y==tab_top,
			"clicking shelf expands it, brings up the trim and frees 110 px with stable tabs"):return
	if not await tap("CollectionVoicePreview") or not await tap("CollectionTake_31_1") or not ck(pane._voice.playing,"base voice preview is active"):return
	if not await tap("Close") or not await tap("CollectionSwatch_104") or not ck(pane._selection=="104" and not pane._voice.playing
			and pane._preview.texture.resource_path.ends_with("/skin/104.png")
			and shelf._buttons[1].get_node("SwatchArt/SelectionMask").visible
			and shelf._buttons[1].get_node("SwatchArt/SwatchFrame").texture.resource_path.ends_with("skinFrm4.png"),
			"click updates skin picture, original frame/mask and stops old voice"):return
	await _draw("01-shelf-selected.png")
	var tick: float = epic._tick
	await frames(4)
	if not ck(epic._active and epic._tick!=tick and epic._clip.duration==180
			and (epic._nodes[0] as Sprite2D).texture.resource_path.ends_with("/shishi.png"),
			"epic clip clock runs in the visible actual shelf"):return
	var text_point := pane._body.get_global_transform_with_canvas() * (pane._body.size*Vector2(0.83,0.45))
	await click_here(text_point)
	await create_timer(0.26).timeout
	if not ck(pane._folded and pane._detail_panel.size.y==464 and shelf._lane.position.y==110
			and pane._selection=="104" and shelf._offset==0,
			"click text to lower shelf without changing selection or offset"):return
	if not await tap("CollectionTab1") or not ck(pane._tab==1 and pane._folded,
			"tab buttons remain reachable while folded"):return
	var gap := shelf.get_global_transform_with_canvas()*Vector2(2,180)
	await click_here(gap)
	await create_timer(0.26).timeout
	if not ck(not pane._folded and shelf._lane.position.y==0 and pane._selection=="104"
			and pane._tab==1,"click exposed background to reopen without switching tab or portrait"):return
	var art := shelf._buttons[1].get_node("SwatchArt/SwatchPortrait") as TextureRect
	var point := art.get_global_transform_with_canvas()*(art.size*Vector2(0.48,0.40))
	var region := Rect2i(Vector2i(point)-Vector2i(6,6),Vector2i(12,12))
	await RenderingServer.frame_post_draw
	var painted := root.get_texture().get_image().get_region(region)
	art.hide()
	await RenderingServer.frame_post_draw
	var bare := root.get_texture().get_image().get_region(region)
	art.show()
	if not ck(painted.get_data()!=bare.get_data(),
			"actual rendered portrait changes this interior pixel region above the opaque frame well"):return

	await _drag(shelf,Vector2(430,73),Vector2(115,73))
	if not ck(shelf._offset>280 and shelf._back_hint.visible and shelf._forward_hint.visible
			and pane._selection=="104","horizontal drag scrolls without choosing a crossed cell"):return
	for i in 5:
		await _drag(shelf,Vector2(527,77),Vector2(71,77))
	if not ck(is_equal_approx(shelf._offset,shelf._limit()) and shelf._back_hint.visible and not shelf._forward_hint.visible
			and pane._selection=="104","scroll clamps to the final entry, hides only right hint"):return
	if not await tap("CollectionSwatch_105") or not ck(shelf._buttons.back().has_node("SwatchArt/SwatchGrade")
			and pane._selection=="105" and not shelf._buttons[1].get_node("SwatchArt/SelectionMask").visible,
			"end-of-list static badge and single selection"):return
	await _draw("02-shelf-last.png")
	if not ck(not epic._active,"scrolled-out badge clocks stop instead of playing every skin"):return
	if not await tap("Close"):return
	if not await collection_query("31"):return
	if not await tap("SearchResult_31"):return
	shelf=app.find_child("CollectionSkinShelf",true,false)
	if not ck(shelf._limit()==0 and not shelf._back_hint.visible and not shelf._forward_hint.visible,
			"both hints hidden when all native entries fit"):return
	if not await tap("Close") or not await tap("Close"):return
	root.size=Vector2i(1024,768)
	await frames(6)
	if not await tap("Skins"):return
	if not await collection_query("104"):return
	if not await tap("SearchKeep") or not await tap("SearchResult_104"):return
	pane=app._overlay.get_node("CollectionPane")
	shelf=app.find_child("CollectionSkinShelf",true,false)
	if not ck(shelf._offset==Shelf.CELL and not pane._folded and shelf._lane.position.y==0
			and shelf._buttons[1].get_node("SwatchArt/SelectionMask").visible,
			"entry from skin book reveals the selected skin at the first visible cell"):return
	await _draw("03-skin-book-4x3.png")
	Prefs.live().motion = "off"
	Prefs.live().motion_changed.emit()
	text_point=pane._body.get_global_transform_with_canvas()*(pane._body.size*Vector2(0.83,0.45))
	await click_here(text_point)
	if not ck(pane._folded and pane._fold_motion==null and shelf._lane.position.y==110
			and shelf._offset==Shelf.CELL,"motion off instantly folds at 4:3 without resetting scroll"):return
	gap=shelf.get_global_transform_with_canvas()*Vector2(2,180)
	await click_here(gap)
	if not ck(not pane._folded and pane._fold_motion==null and shelf._lane.position.y==0
			and pane._selection=="104","motion off reopens instantly and retains selection"):return
	await _drag(shelf,Vector2(210,63),Vector2(531,63))
	if not await tap("CollectionSwatch_base") or not ck(pane._selection.is_empty() and app.accounts.current.prefs==initial_prefs
			and int(app.accounts.current.rev)==initial_rev,"drag back and view base without mutating account"):return
	if not await tap("Close") or not ck(root.gui_get_focus_owner()==btn("SearchResult_104"),"book retains opener focus"):return
	if not await collection_query("#303"):return
	if not await tap("SearchResult_303"):return
	shelf=app.find_child("CollectionSkinShelf",true,false)
	var swatch := btn("CollectionSwatch_303")
	var marker := swatch.get_node_or_null("SwatchArt/SwatchDynamicMark") as Badge
	if not ck(marker!=null and marker.position==Vector2(144,103.5) and not marker._active
			and swatch.has_node("SwatchArt/SwatchFestivalGrade") and not marker._loop,
			"real 303 catalogue row has the original festival and motion-available badges, static when off"):return
	Prefs.live().motion = "full"
	Prefs.live().motion_changed.emit()
	await create_timer(0.3).timeout
	if not ck(marker._tick>5 and marker._active and not marker._emitters[0]._items.is_empty()
			and marker._nodes[0].texture.resource_path.ends_with("/dongtai.png"),
			"motion mark shows its original glyph, one-shot flash and stock particle stream"):return
	root.borderless = true
	root.size=Vector2i(3840,2160)
	await frames(8)
	var image := root.get_texture().get_image()
	if not ck(root.size==Vector2i(3840,2160) and image.get_size()==root.size and marker._active,
			"4K native framebuffer after resizing real skin-detail view"):return
	if not await tap("Close") or not ck(pane._detail==null and root.gui_get_focus_owner()==btn("SearchResult_303"),
			"4K detail return remains aligned with rendered hit area"):return
	if not await tap("SearchResult_303"):return
	await _draw("04-festival-motion-4k.png")
	_write()
	print("PC_HALL_SKIN_SHELF PASS ",proofs.size())
	quit()


func _drag(shelf: Shelf, start: Vector2, finish: Vector2) -> void:
	var xform := shelf.get_global_transform_with_canvas()
	await mouse(xform*start,true)
	var motion := InputEventMouseMotion.new()
	motion.position=xform*finish
	motion.global_position=motion.position
	motion.relative=motion.position-xform*start
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	await frames()
	await mouse(xform*finish,false)
