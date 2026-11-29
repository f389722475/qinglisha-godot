extends "res://tests/test_native_demo_front.gd"
const Collection := preload("res://presentation/original_pc/front/hall_collection_view.gd")
const Native := preload("res://presentation/original_pc/table/standard_skin_portrait.gd")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and DirAccess.dir_exists_absolute(out), "isolated native collection"):return
	create_timer(45.0).timeout.connect(func() -> void: push_error("skin collection timed out"); quit(1))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") \
		or not await signin("native-skin-collection",PASS_A):return
	AudioServer.set_bus_mute(0,true)
	Prefs.live().choose_motion("full")
	if not await tap("Skins") or not await collection_query("#502") or not await tap("SearchResult_502"):return
	var pane: Collection = app._overlay.get_node("CollectionPane")
	await frames(8)
	var rig := pane._preview_motion._rig as Native
	if not ck(rig != null and rig.elapsed > 0.0 and pane._preview.self_modulate.a == 0.0
		and pane._preview.texture.resource_path.ends_with("/502.png"),"active selected hall art is native motion, not the thumbnail"):return
	await _skin_frame("01-hall-502")
	if not await tap("ExpandCollectionPortrait") or not ck(pane._full_rig is Native and pane._full_rig.size.y > 500.0
		and not pane._full_face.visible,"fullscreen opens the same animated skin"):return
	await _skin_frame("02-fullscreen-502")
	if not await tap("CloseFullPortrait"):return
	Prefs.live().choose_motion("off")
	await frames(4)
	if not ck(pane._preview_motion._rig == null and pane._preview.self_modulate.a == 1.0, "global motion off exposes the selected still"):return
	Prefs.live().choose_motion("full")
	await frames(6)
	if not ck(pane._preview_motion._rig is Native and Prefs.live().skin_for("pc_hero_5") == "",
		"motion resumes, collection preview never silently changes the equipped skin"):return
	if not await tap("Close"):return
	if not await collection_query("#501") or not await tap("SearchResult_501"):return
	pane=app._overlay.get_node("CollectionPane")
	await frames(5)
	if not ck(pane._preview_motion._rig == null and pane._preview.texture.resource_path.ends_with("/501.png"),
		"actual static skin remains selectable and never gets the previous rig"):return
	await _skin_frame("03-hall-501-static")
	print("NATIVE_PC_SKIN_COLLECTION_LIVE_PASS")
	quit()

func _skin_frame(file: String) -> void:
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(out.path_join(file + ".png")) == OK, file)
