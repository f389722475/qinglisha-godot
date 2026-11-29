extends "res://tests/test_native_demo_front.gd"
## Windows front-shell proof: existing local paths and safe nonlocal navigation.
const Nav := preload("res://presentation/original_pc/front/hall_navigation.gd")
const EPS := 1.5

func _run() -> void:
	create_timer(48).timeout.connect(func() -> void: ck(false,"hall navigation timed out"))
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args
		and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"Windows isolated fresh capture folder"):return
	root.size=Vector2i(1360,768)
	AudioServer.set_bus_mute(0,true)
	var sc:=load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app=sc.instantiate();root.add_child(app)
	if not await wait_for("welcome",12):return
	if not await tap("EnterGame") or not await wait_for("login") or not await signin("hall-nav-020",PASS_A):return
	await frames(8)
	if not ck(root.size==Vector2i(1360,768) and app.accounts.current.hall_layout=="anniversary",
		"actual 1360x768 anniversary workspace"):return
	if not _geometry("anniversary"):return
	await _draw("01-anniversary-1360.png")
	if not await tap("HallNotice") or not _overlay("HallLocalNotice","local notice is not official mail or events"):return
	await _draw("02-local-notice.png")
	if not await tap("NoticeRecords") or not _overlay("HallRecords","notice reaches actual local records") or not await tap("Close"):return
	if (not await tap("DockReplays") or not _overlay("HallReplays","lower dock reaches actual local archive")
		or not ck(app._overlay.has_node("ReplayEmpty"),"no replay content invented for new account") or not await tap("Close")):return
	if not await tap("DockRecords") or not _overlay("HallRecords","lower dock reaches actual local records") or not await tap("Close"):return
	if not await tap("ProfileAvatar") or not _overlay("NativePersonInfo","native profile still works"):return
	await create_timer(0.35).timeout
	if not await tap("Close"):return
	if not await tap("Skins") or not _overlay("NativeCollection","skin launches native collection and local catalog"):return
	var skin_installed: bool=app._hall._capabilities.get("skin_effects",false)
	if skin_installed:
		if not await tap("CollectionSkinSettings") or not _overlay("HallSettingsPanel","catalog preserves existing personalization route"):return
		await frames(4)
		var pane: Control=app._overlay.get_node_or_null("NativeSettingPane")
		var effect:=app._overlay.find_child("SkinAttack_*",true,false) as Control
		var scroller:=pane.get_node_or_null("NativeSettingsScroll") as ScrollContainer if pane else null
		if not ck(is_instance_valid(scroller) and is_instance_valid(effect) and effect.is_visible_in_tree()
			and scroller.get_global_rect().has_point(effect.get_global_rect().get_center()),
			"existing installed skin-effect controls are brought into view"):return
		await _draw("03-existing-skin-settings.png")
		if not await tap(effect.name) or not ck(app._overlay.has_node("PCDynamicSkinAttackDialog"),
			"actual existing dynamic skin-effect dialog opens"):return
		var esc:=InputEventKey.new()
		esc.keycode=KEY_ESCAPE;esc.pressed=true;Input.parse_input_event(esc)
		esc=InputEventKey.new();esc.keycode=KEY_ESCAPE;Input.parse_input_event(esc)
		await frames(4)
		if not ck(not app._overlay.has_node("PCDynamicSkinAttackDialog"),"skin-effect dialog returns to settings"):return
	if not await tap("Close") or not await _mode_routes():return
	if not await tap("HallPlus") or not await tap("LobbySettings") or not _overlay("HallSettingsPanel","existing drawer settings remain live"):return
	if not await tap("TabPersonal") or not await tap("Choice_hall_layout"):return
	if not ck(app.accounts.current.hall_layout=="classic","changed real per-account hallway configuration"):return
	root.size=Vector2i(1024,768);await frames(8)
	if not await tap("Close") or not await tap("DrawerClose"):return
	var switch_deadline := Time.get_ticks_msec() + 1700
	while app._hall._mode_switch != null and Time.get_ticks_msec() < switch_deadline: await process_frame
	if not ck(app._hall._mode_switch == null,"settings style switch is settled before clicking the new mode"):return
	if not ck(root.size==Vector2i(1024,768),"actual 4:3 workspace") or not _geometry("classic 4:3"):return
	var rank_title:=btn("Ranked").get_node_or_null("ModeArt/RankTitle") as TextureRect
	if not ck(rank_title!=null and rank_title.texture.resource_path.ends_with("lobby_mode_paiwei_03_1.png"),
		"classic rank uses stock normal title, not a fabricated beginner rank"):return
	await _draw("04-classic-4x3.png")
	if not await tap("HallNotice") or not _overlay("HallLocalNotice","same native notice slot in classic") or not await tap("Close"):return
	if not await _mode_routes():return
	if not await tap("Classic") or not await wait_for("classic"):return
	if not ck(app._classic_view.active_entry==2 and is_instance_valid(btn("StartGame")),"classic still opens the independent native route"):return
	if not await tap("StartGame") or not await wait_for("match"):return
	var picker_deadline:=Time.get_ticks_msec()+14000
	while is_instance_valid(app._board) and app._board._page=="prepare" and Time.get_ticks_msec()<picker_deadline:
		await process_frame
	if not ck(app._board._page=="picker" and app._board._rule_mode==Army.EIGHT,
		"only Classic opens the actual existing Army8 picker"):return
	await _draw("05-real-army-picker.png")
	if not await tap("PickerBack") or not await wait_for("classic") or not await tap("ModeBack") or not await wait_for("lobby"):return
	if not _geometry("after real picker Back") or not await tap("DockReplays") or not _overlay("HallReplays","dock remains actionable after round trip"):return
	if not await tap("Close"):return
	_write();print("ORIGINAL_PC_HALL_NAV PASS ",proofs.size())
	# Let AudioServer process detached UI one-shots before the test process exits.
	app.queue_free()
	await frames(20)
	quit()

func _overlay(id: String,label: String) -> bool:
	return ck(app.state=="lobby" and is_instance_valid(app._overlay) and app._overlay.name==id
		and not is_instance_valid(app._board),label)

func _mode_routes() -> bool:
	var unavailable_ids := ["Ranked","Legend","Shop","Discount","Growth","Union","Video"]
	if app._hall._capabilities.get("official_rank_reference",false):
		if (not await tap("OfficialRank") or not _overlay("NativeHallRank","rank has its own read-only route")
				or not await tap("RankBack")):return false
	else:unavailable_ids.append("OfficialRank")
	if app._hall._capabilities.get("hulao_practice",false):
		if not await tap("Event") or not await wait_for("activity"):return false
		if not ck(btn("HulaoActivity")!=null,"Event now opens only the implemented local activity"):return false
		if app._activity_view._list_tween!=null: await create_timer(0.65).timeout
		if not await tap("ActivityBack") or not await wait_for("lobby"):return false
	else:unavailable_ids.append("Event")
	for id: String in unavailable_ids:
		if not await tap(id) or not _overlay("HallUnavailable",id+" stays on its own unavailable route") or not await tap("Close"):return false
	var landlord := btn("Landlord")
	if not ck(landlord.tooltip_text.contains("本地开局准备") and landlord.accessibility_description==landlord.tooltip_text,
		"hall explains the actual local landlord entry and not a rules-only placeholder"):return false
	if not await tap("Landlord") or not _overlay("LocalLandlordRoom","landlord opens the actual room preview and practice"):return false
	var preview := app._overlay.get_node_or_null("NativeLandlordRoom") as Control
	if not ck(is_instance_valid(preview) and preview.selected_section==3 and preview.get_meta("mode_id",0)==58
			and preview.get_meta("rule_id",0)==55 and btn("LandlordStart").disabled,
		"offline preview opens the PC default section and Rule55 without enabling hosted matches"):return false
	return await tap("Close")

func _geometry(label: String) -> bool:
	var hall: Control=app._hall
	var k: float=app._stage.scale.x
	var canvas: Vector2=app.size
	var top: Control=hall.get_node("HallTopRight")
	var note:=btn("HallNotice")
	proofs.append({"geometry":label,"pixel_window":str(root.size),"content_scale_size":str(root.content_scale_size),
		"rendered":str(app.size),"stage":str(app._stage.size),"stage_origin":str(app._stage.position),
		"k":k,"frame":str(hall._frame),"top_children":top.get_child_count(),"top_origin":str(top.position),
		"actual_notice":str(note.get_global_rect()) if note else "absent",
		"expected_notice":str(Vector2(canvas.x-80*k,82*k))})
	if not ck(top.get_child_count()==1 and note!=null and note.get_meta("slot",-1)==0
		and note.get_global_rect().size.is_equal_approx(Nav.TOP_SIZE*k)
		and _near(note.get_global_rect().get_center(),Vector2(canvas.x-80*k,82*k)),
		label+" uses precise local top slot and no absent service slots"):return false
	for id in ["MailTop","Phone","Pass","ChatTop","EventAd","Order","SeasonOrder","Banner0","SideMode1"]:
		if not ck(app.find_child(id,true,false)==null,label+" no unsupported promotional "+id):return false
	var expect_order:=["Characters","Skins","OfficialRank","Discount","Shop","Growth"]
	var last_x:=canvas.x
	for i in expect_order.size():
		var b:=btn(expect_order[i])
		if not ck(b!=null,label+" bottom item "+str(expect_order[i])):return false
		var at:=b.get_global_rect().get_center()
		var p:=Nav.bottom_center(canvas.x/k,canvas.y/k,i)*k
		if not ck(_near(at,p) and at.x<last_x,label+" bottom order/anchor "+str(expect_order[i])):return false
		last_x=at.x
	return ck(hall.find_child("ProfileAvatar",true,false).is_visible_in_tree()
		and btn("DockReplays").get_global_rect().end.x < btn("Growth").get_global_rect().position.x,
		label+" local dock avoids bottom rail and retains identity chrome")

func _near(a: Vector2,b: Vector2)->bool:
	return a.distance_to(b)<=EPS
