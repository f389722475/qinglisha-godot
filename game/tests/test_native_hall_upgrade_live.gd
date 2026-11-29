extends "res://tests/test_native_demo_front.gd"
const Collection := preload("res://presentation/original_pc/front/hall_collection_view.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"Windows isolated client"): return
	create_timer(70).timeout.connect(func()->void:printerr("PC_HALL_UPGRADE deadline");quit(1))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") 			or not await signin("native-upgrade-079",PASS_A): return
	Prefs.live().choose_motion("off")
	var before: Dictionary=app.accounts.current.duplicate(true)
	if not await tap("Characters"): return
	var pane: Collection=app._overlay.get_node("CollectionPane")
	if not await collection_query("#1"):return
	if not await tap("SearchResult_1"): return
	if not ck(btn("CollectionUpgrade").get_child(0).texture.resource_path.ends_with("/chr_advance_btn1.png")
			and pane.find_child("CollectionStar1",true,false).texture.resource_path.ends_with("/chr_star_on.png")
			and pane.find_child("CollectionAdvanceFrame",true,false).texture.resource_path.ends_with("/chrfrm_flower1.png"),
			"native advance button and five-star row use real frames"): return
	await _draw("01-detail-entry.png")
	if not await tap("ExpandCollectionPortrait"):return
	if not ck(pane._full_portrait != null and pane._full_face.size == pane._visible_area.size
			and not pane._full_face.texture.resource_path.is_empty() and not pane._detail.visible,
			"portrait consumes the full safe area and replaces detail until back"):return
	await _draw("01a-full-portrait.png")
	if not await tap("CloseFullPortrait") or not ck(pane._full_portrait==null and pane._detail.visible and pane._shelf.is_processing_input()
			and btn("ExpandCollectionPortrait").has_focus(), "back returns to the same collection entry and restores focus"):return
	if not await tap("CollectionUpgrade") or not ck(is_instance_valid(pane._upgrade_view),"advance opens a new material pane"): return
	var view := pane._upgrade_view
	var shelf_fold := pane._folded
	var shelf_at := pane._shelf._offset
	if not ck(view._materials.size==Vector2(506,410) and view._materials.position.x>btn("CollectionUpgrade").position.x
			and pane._detail.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED
			and not pane._shelf.is_processing_input(),
			"source size, right-hand anchor and modal input separation"): return
	if not ck(btn("UpgradeUse_9010001").disabled and btn("UpgradeUse_112201").disabled and btn("UpgradeUse_112401")==null
			and view.find_child("UpgradeOfflineState",true,false).text.contains("五星"),
			"two stock materials, optional Auto row excluded and no fabricated inventory"): return
	await _draw("02-anchored-materials.png")
	var power_button := view.find_child("CollectionPower",true,false) as Button
	if not ck(power_button!=null and power_button.is_visible_in_tree(),"visible privilege entry in the material pane"):return
	await click_here(power_button.get_global_transform_with_canvas()*(power_button.size/2))
	if not ck(view._source.rows.size()==17 and is_instance_valid(view._power)
			and not view._materials.visible,"native privilege subpage, 17 configured groups"): return
	var cell: Label = view.find_child("PrivilegeCell_5_4",true,false)
	var yes: TextureRect = view.find_child("PrivilegeCell_1_1",true,false)
	var no: TextureRect = view.find_child("PrivilegeCell_5_1",true,false)
	if not ck(cell.text=="玉龙" and yes.texture.resource_path.ends_with("/public_had_get_reawred.png")
			and no.texture.resource_path.ends_with("/vip_btn_wu.png")
			and view.find_child("UpgradePreviewPlate_5",true,false)!=null
			and view.find_child("UpgradePreviewPlate_18",true,false)==null,
			"literal configured text, radio and unavailable styles in their correct cells"):return
	await _draw("03-privileges.png")
	if not await tap("UpgradePreviewPlate_1") or not ck(view._preview_layer.find_child("StarSweep",true,false)!=null,"real Cocos sweep texture mounted"):return
	if not await tap("UpgradePreviewPlate_2") or not ck(view._preview_layer.find_child("NativeStarSkillLight",true,false)!=null,
			"ordinary high-star skill preview uses stock title and light"):return
	if not await tap("UpgradePreviewPlate_3") or not ck(view._preview_layer.get_child_count()>0,"native equipment animation mounts"):return
	if not await tap("UpgradePreviewPlate_4") or not ck(view._preview_layer.find_child("NativeDragonLineOrigin",true,false)!=null,"gold dragon origin timeline mounts"):return
	await _draw("03a-native-dragon-line.png")
	if not await tap("UpgradePreviewPlate_5"):return
	var have_frame1: bool = view._preview_layer.get_node_or_null("PreviewDragonFrame") != null
	if not await tap("UpgradePreviewPlate_5"):return
	var frame2: TextureRect = view._preview_layer.get_node_or_null("PreviewDragonFrame")
	if not ck(have_frame1 and frame2 != null and view._frame_step==1,
			"special frame preview advances to the next source texture"):return
	await _draw("03b-native-dragon-frame.png")
	if not await tap("UpgradePreviewPlate_5"):return
	var jade := view._preview_layer.get_node_or_null("NativeDragonParticles")
	if not ck(jade != null and jade.get_node_or_null("NativeJadeBase")!=null
			and jade.get_child(1)._emitters.size()==10,"jade mounts all ten original CSB emitters"):return
	await create_timer(0.9).timeout
	if not ck(jade.get_child(1)._emitters.any(func(e): return not e.particles.is_empty()),"jade emits real particle poses"):return
	await _draw("03b2-jade-particles.png")
	if not await tap("UpgradePreviewPlate_5"):return
	var roar := view._preview_layer.get_node_or_null("SourceLavaRoar")
	if not ck(roar != null and roar.get_node("AnimationPlayer").is_playing(),
			"lava upgrade plays the source mouth timeline"):return
	await create_timer(0.22).timeout
	await _draw("03c-native-lava-roar.png")
	var fire := view._preview_layer.get_node_or_null("NativeDragonParticles")
	if not ck(fire!=null and fire.get_child(0)._emitters.size()==5,"lava mounts all five source emitters"):return
	await create_timer(0.68).timeout
	if not ck(fire.get_child(0)._emitters.any(func(e):return not e.particles.is_empty())
			and view._preview_layer.get_node_or_null("SourceLavaRoar")==null,
			"mouth one-shot ends while the original steady lava emitters keep painting"):return
	await _draw("03d-lava-particles.png")
	root.size=Vector2i(1024,768)
	await frames(8)
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_WHEEL_DOWN
	e.pressed=true
	e.position=view._contents.get_global_transform_with_canvas()*(view._contents.size/2)
	e.global_position=e.position
	e.factor=3.0
	root.push_input(e,true)
	var release:=e.duplicate() as InputEventMouseButton
	release.pressed=false
	root.push_input(release,true)
	await frames(4)
	if not ck(view._contents.scroll_vertical>0 and view._power_paper.size==pane._visible_area.size,
			"pointer wheel scrolls real group rows and background keeps expanded 4:3"):return
	await _draw("04-privileges-4x3.png")
	if not await tap("Close") or not ck(view._power==null and view._materials.visible and power_button.has_focus(),
			"back returns only to the anchored pane and restores the privilege button focus"):return
	await click_here(view._shade.get_global_transform_with_canvas()*Vector2(18,430))
	if not ck(pane._upgrade_view==null and btn("CollectionUpgrade").has_focus() and pane._tab==0
			and pane._shelf.is_processing_input() and pane._folded==shelf_fold and pane._shelf._offset==shelf_at,
			"outside dismissal leaves the character intact and restores its entry focus"):return
	if not await tap("Close") or not await tap("Close") or not await tap("Skins"):return
	pane=app._overlay.get_node("CollectionPane")
	if not await collection_query("#104"):return
	if not await tap("SearchResult_104") or not ck(btn("CollectionUpgrade")==null and btn("CollectionVoicePreview")!=null,
			"skin book hides character progress but preserves skin voice tools"):return
	if not await tap("Close"):return
	if not await collection_query("#303") or not await tap("SearchResult_303"):return
	var picked: String = pane._selection
	if not ck(picked=="303","find exact installed Zhang Fei dynamic skin by original ID"):return
	if not ck(app.accounts.current==before,"clicking portraits and privilege previews does not write account data"):return
	Prefs.live().choose_motion("full")
	var motion_before: Dictionary = app.accounts.current.duplicate(true)
	if not await tap("ExpandCollectionPortrait"):return
	var stop_at := Time.get_ticks_msec()+6000
	while pane._full_rig==null and Time.get_ticks_msec()<stop_at: await process_frame
	if not ck(pane._full_rig!=null and pane._full_rig._clip.variant=="303" and not pane._full_face.visible,
			"fullscreen prefers the selected native motion, not the saved match skin"):return
	await RenderingServer.frame_post_draw
	var region := Rect2i(root.size.x/2-110,root.size.y/2-125,220,250)
	var im := root.get_texture().get_image().get_region(region)
	await create_timer(0.32).timeout
	await RenderingServer.frame_post_draw
	if not ck(im.get_data()!=root.get_texture().get_image().get_region(region).get_data(),"dynamic pose changes window framebuffer"):return
	await _draw("05-native-fullscreen-motion.png")
	if not await tap("CloseFullPortrait") or not ck(pane._full_rig==null and pane._selection==picked
			and Prefs.live().skin_for("pc_hero_3").is_empty()
			and Prefs.live().dynamic_skin_for("pc_hero_3").is_empty(),"leaving releases only the read-only preview"):return
	if not ck(app.accounts.current==motion_before,"read-only dynamic preview leaves account data unchanged"):return
	_write()
	print("PC_HALL_UPGRADE PASS ",proofs.size())
	quit()
