extends "res://tests/test_native_demo_front.gd"
## Exercise the same PC detail from both hall books, with real Windows input.
const Collection := preload("res://presentation/original_pc/front/hall_collection_view.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows client"):return
	create_timer(90.0).timeout.connect(func()->void:printerr("PC_HALL_COLLECTION_MODES timeout");quit(1))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") \
			or not await signin("local-collection-modes",PASS_A):return
	AudioServer.set_bus_mute(0,true)
	var initial_prefs: String = app.accounts.current.prefs
	if not await tap("Characters"):return
	var pane: Collection = app._overlay.get_node("CollectionPane")
	if not await collection_query("刘备"):return
	if not await tap("SearchResult_1") or not ck(pane._mode_rows.size()==2 and btn("CollectionMode_guozhan")==null
			and btn("CollectionMode_happy1v2")==null and "仁德" in pane._body.text,
			"installed Liu Bei has identity and 1v1 only"):return
	if not ck(pane._portrait_frame.texture.resource_path.ends_with("chr_detail_frame_2.png")
			and pane._preview_name.text=="刘\n备" and pane._hp_stack.get_child_count()==4,
			"real faction frame, vertical name and four original health pips"):return
	if not ck(pane._tabs[0].get_child(0).visible and not pane._tabs[1].get_child(0).visible,
			"only selected tab gets the native highlighted plate"):return
	var mode_badge: TextureRect = pane._mode_badge
	if not ck(mode_badge.texture.resource_path.ends_with("mode_biaozhun.png"),"skill panel mirrors identity art"):return
	var selected_icon := btn("CollectionMode_shenfen").get_node("ModeArt") as TextureRect
	var idle_icon := btn("CollectionMode_supreme1v1").get_node("ModeArt") as TextureRect
	if not ck(selected_icon.size.is_equal_approx(Vector2(79,82)) and idle_icon.size.x < selected_icon.size.x
			and btn("CollectionMode_shenfen").position.x < btn("CollectionMode_supreme1v1").position.x,
			"selected native edge plate shifts left and enlarges"):return
	if not await tap("CollectionVoicePreview") or not await tap("CollectionTake_31_1") or not ck(pane._voice.playing,"identity voice started"):return
	if not await tap("Close") or not await tap("CollectionMode_supreme1v1") or not ck("仁望" in pane._body.text and not pane._voice.playing
			and btn("CollectionSpell1")==null and int(pane._mode().character)==3012
			and mode_badge.texture.resource_path.ends_with("mode_jingji.png"),
			"1v1 swaps to original character 3012, resets old skills and stops voice"):return
	await _draw("01-liubei-1v1.png")
	if not await tap("CollectionTab2") or not ck("武将编号：3012" in pane._body.text and "玄德" in pane._body.text,
			"native intro text and version number"):return
	if not await tap("CollectionMode_shenfen") or not ck(pane._tab==2 and "体力：4" in pane._body.text and not mode_badge.visible,
			"mode switch preserves Intro tab and restores base projection"):return
	if not await tap("CollectionTab1") or not ck("手牌分配给队友" in pane._body.text and not pane._speaker.visible,
			"local Strategy data is actually displayed"):return
	if not await tap("Close"):return
	if not await collection_query("关羽"):return
	if not await tap("SearchResult_2") or not ck(btn("CollectionMode_guozhan")!=null
			and int(pane._spells[0].id)==33,"Guan Yu identity filters the PC hidden skill"):return
	if not await tap("CollectionMode_guozhan") or not ck(int(pane._mode().character)==32016
			and int(pane._spells[0].id)==685 and "武圣" in pane._body.text,
			"guozhan selects PC character 32016 and spell 685"):return
	if not ck(pane._hp_stack.get_child_count()==3 and pane._hp_stack.get_child(2).texture.resource_path.ends_with("_2_2.png"),
			"5 native national HP units draw two full and a half fish"):return
	await _draw("02-guanyu-guozhan.png")
	if not await tap("Close"):return
	if not await collection_query("座次"):return
	if not ck(pane._search_panel._hint.visible,"filter prevents stale selection from previous view"):return
	if not await collection_query("226"):return
	if not await tap("SearchResult_226") or not ck(btn("CollectionMode_arena")!=null and btn("CollectionMode_happy1v2")!=null,
			"same PC character can have both Team and Landlord overrides"):return
	if not await tap("CollectionMode_happy1v2") or not ck("三号位以外" in pane._body.text
			and pane._mode_badge.texture.resource_path.ends_with("mode_happyfight.png"),
			"Landlord-specific 榻谟 text is not the identity text"):return
	await _draw("03-tamo-landlord.png")
	if not await tap("CollectionMode_arena") or not ck(not "三号位以外" in pane._body.text and "每名角色" in pane._body.text,
			"Team mode reads its own default description"):return
	if not await tap("Close") or not await tap("Close"):return
	root.size=Vector2i(1024,768)
	await frames(6)
	if not await tap("Skins"):return
	pane=app._overlay.get_node("CollectionPane")
	if not await collection_query("104"):return
	if not await tap("SearchKeep") or not await tap("SearchResult_104") or not await tap("CollectionMode_supreme1v1") \
			or not ck(pane._selection=="104" and pane._preview.texture.resource_path.ends_with("/skin/104.png")
			and "仁望" in pane._body.text and pane._hp_stack.get_child_count()==0 and app.accounts.current.prefs==initial_prefs,
			"4:3 skin entry shares mode details and retains preview without equipping"):return
	await _draw("04-skin-liubei-4x3.png")
	if not await tap("Close") or not ck(root.gui_get_focus_owner()==btn("SearchResult_104"),
			"return restores the selected skin grid card"):return
	_write()
	print("PC_HALL_COLLECTION_MODES PASS ",proofs.size())
	quit()
