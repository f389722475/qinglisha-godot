extends "res://tests/test_native_demo_front.gd"
const Collection := preload("res://presentation/original_pc/front/hall_collection_view.gd")
const Effect := preload("res://presentation/original_pc/front/collection_advance_fx.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated native Windows client"):return
	create_timer(40).timeout.connect(func()->void:push_error("PC_DETAIL_CHROME deadline");quit(1))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") 			or not await signin("detail-chrome-qa",PASS_A):return
	Prefs.live().choose_motion("off")
	if not await tap("Characters"):return
	var pane: Collection=app._overlay.get_node("CollectionPane")
	if not await collection_query("#1"):return
	if not await tap("SearchResult_1") or not ck(pane._detail!=null,"real Liu Bei detail"):return
	var fx := app.find_child("CollectionAdvanceTimeline",true,false) as Effect
	var frame := pane.get_node("CollectionDetail/CollectionPortraitChrome/CollectionPortraitFrame") as NinePatchRect
	var flower := pane.get_node("CollectionDetail/CollectionAdvanceFrame") as TextureRect
	var hit := btn("CollectionUpgrade")
	if not ck(frame.get_global_rect()==Rect2(35,5,572,742) and frame.get_parent().scale==Vector2.ONE
			and pane._preview.get_global_rect()==Rect2(91,41,472,668)
			and flower.get_global_rect()==Rect2(426,346,197,383)
			and hit.get_global_rect()==Rect2(501,600,112,112),
			"native centered portrait and advancement chrome rects"):return
	for i in 5:
		var star := pane.find_child("CollectionStar%d"%(i+1),true,false) as TextureRect
		if not ck(star.size==Vector2(64,66) and star.get_global_rect().get_center()==Vector2(585,133.5+47*i)
				and star.texture.resource_path.ends_with("chr_star_on.png"),
				"native five-star rail spacing %d for local presentation" % i):return
	if not ck(fx!=null and not fx.is_processing() and not fx._rings[0].visible
			and fx._word.texture.resource_path.ends_with("jinjiezi21_00006.png"),
			"motion off gives the original resting lettering, no particle loop"):return
	if not ck(pane._mode_backing.get_global_rect()==Rect2(521,123,48,48)
			and btn("CollectionMode_shenfen").get_global_rect()==Rect2(470,106,79,82),
			"selected mode uses native right anchor, sleeve and hit box"):return
	await _draw("01-static-native-geometry.png")
	Prefs.live().choose_motion("full")
	if not await _between(fx,12,24):return
	await RenderingServer.frame_post_draw
	var before := root.get_texture().get_image().get_region(Rect2i(497,608,126,98))
	await _draw("02-native-timeline-flash.png")
	if not await _between(fx,40,90):return
	await RenderingServer.frame_post_draw
	var after := root.get_texture().get_image().get_region(Rect2i(497,608,126,98))
	if not ck(fx._rings[0].rotation_degrees<0.0 and fx._rings[1].rotation_degrees>0.0 and not fx._orbit.sparks.is_empty()
			and fx._word.texture.resource_path.ends_with("jinjiezi21_00006.png")
			and before.get_data()!=after.get_data(),
			"opposite rotations, live orbit, stepped lettering and actual pixels change"):return
	await _draw("03-native-timeline-rest.png")
	if not await _between(fx,124,148) or not await _between(fx,264,288):return
	if not await _between(fx,340,359):return
	if not await _between(fx,3,29):
		return
	if not ck(fx._end==360.0 and fx._hz==60.0,"original six second loop, including the next pass"):return
	root.size=Vector2i(1024,768)
	await frames(8)
	var k := 1024.0/1334.0
	var o := (Vector2(1024,768)-Vector2(1334,750)*k)/2.0
	if not ck(frame.get_global_rect().position.distance_to(o+Vector2(35,5)*k)<0.001
			and frame.get_global_rect().size.distance_to(Vector2(572,742)*k)<0.001,
			"portrait stays at the same native logical anchor after 4:3 resize"):return
	if not await tap("CollectionUpgrade") or not ck(pane._upgrade_view!=null and not fx.is_processing(),
			"actual circle remains clickable at 4:3, loop stops behind modal"):return
	var paused := fx._tick
	await frames(4)
	if not ck(paused==fx._tick,"modal does not advance hidden effects"):return
	if not await tap("Close") or not ck(pane._upgrade_view==null and fx.is_processing(),"closing modal restores the actual animation"):return
	if not await tap("Close") or not await tap("Close") or not await tap("Skins"):return
	if not await collection_query("#104"):return
	if not await tap("SearchResult_104") or not ck(app.find_child("CollectionAdvanceTimeline",true,false)==null
			and btn("CollectionUpgrade")==null,"skin book does not leak a character progress effect"):return
	_write()
	print("PC_DETAIL_CHROME PASS ",proofs.size())
	quit()


func _between(fx: Effect, first: float, last: float) -> bool:
	var stop := Time.get_ticks_msec()+7000
	while not (first<=fx._tick and fx._tick<=last) and Time.get_ticks_msec()<stop:
		await process_frame
	return ck(first<=fx._tick and fx._tick<=last,"mounted animation reaches original key range %.0f–%.0f"%[first,last])
