extends "res://tests/test_native_demo_front.gd"
## Drive original hall chat by the actual hall and visible tab hit regions.
const Chat := preload("res://presentation/original_pc/front/hall_chat_view.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows client"):return
	create_timer(60.0).timeout.connect(func()->void:printerr("PC_HALL_CHAT timeout");quit(1))
	root.size=Vector2i(1334,750)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app=scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") 			or not await signin("local-hall-chat-check",PASS_A):return
	AudioServer.set_bus_mute(0,true)
	var before: String = app.accounts.current.prefs
	if not await tap("HallChat"):return
	if not ck(app.state=="lobby" and is_instance_valid(app._overlay) and app._overlay.name=="NativeHallChat",
			"hall corner opens actual chat drawer, not Friends or unavailable dialog"):return
	var pane: Chat=app._overlay.get_node("HallChatPane")
	var shade: ColorRect=app._overlay.get_node("Shade")
	if not ck(pane._reveal<1.0 and pane._drawer.position.x<0.0 and not pane._ready_to_close,
			"source slide begins to the left with close guard"):return
	var outside: Vector2=btn("Landlord").get_global_transform_with_canvas()*(btn("Landlord").size/2)
	await click_here(outside)
	if not ck(is_instance_valid(pane) and app._overlay.name=="NativeHallChat","click is swallowed during the reveal"):return
	await _settle(pane)
	if not ck(pane._drawer.position==Vector2.ZERO and pane._drawer.size==Vector2(735,750)
			and is_equal_approx(shade.color.a,180.0/255.0) and pane._paper.size==Vector2(683,594),
			"native panel width, body bounds and blackout at 16:9"):return
	if not ck(root.gui_get_focus_owner()==btn("HallChatTabLobby") and pane._selected==0 and pane._selections[0].visible,
			"opens on lobby channel with visible selected tab and focus"):return
	var input: LineEdit = pane.find_child("HallChatInput",true,false)
	if not ck(not input.editable and input.focus_mode==Control.FOCUS_NONE and btn("HallChatEmoji").disabled
			and btn("HallChatSend").disabled and pane._empty.text.contains("不会接收或发送"),
			"offline lobby cannot compose, send, show emoji or fabricate messages"):return
	await _draw("01-hall-chat-lobby.png")

	if not await tap("HallChatTabUnion") or not ck(pane._selected==1 and pane._selections[1].visible
			and not pane._selections[0].visible and pane._empty.text.contains("公会服务"),"real union tab opens offline status"):return
	if not await tap("HallChatTabScrect") or not ck(pane._selected==2 and pane._selections[2].visible
			and not pane._compose.visible and pane._empty.text.contains("私聊会话"),"private tab has no composer without peer"):return
	root.size=Vector2i(1024,768)
	await frames(6)
	if not ck(pane._drawer.position.is_equal_approx(pane._area.position)
			and is_equal_approx(pane._drawer.size.y,pane._area.size.y) and pane._selected==2,
			"4:3 resizes from the true left edge without resetting the channel"):return
	await _draw("02-hall-chat-private-4x3.png")
	root.size=Vector2i(1700,750)
	await frames(6)
	if not ck(pane._area.position.x<0 and pane._drawer.position.is_equal_approx(pane._area.position)
			and absf(pane._drawer.get_global_transform_with_canvas().origin.x)<0.01,
			"ultrawide uses window edge rather than the design canvas edge"):return
	outside=btn("Landlord").get_global_transform_with_canvas()*(btn("Landlord").size/2)
	await click_here(outside)
	if not ck(app._overlay==null and app.state=="lobby" and root.gui_get_focus_owner()==btn("HallChat"),
			"outside dismiss does not enter underlying mode and restores chat shortcut focus"):return
	if not await tap("HallChat"):return
	pane=app._overlay.get_node("HallChatPane")
	await _settle(pane)
	if not ck(pane._selected==0,"reopening from hall starts on explicit lobby index again"):return
	var esc := InputEventKey.new()
	esc.keycode=KEY_ESCAPE;esc.pressed=true
	root.push_input(esc,true)
	await frames()
	if not ck(app._overlay==null and root.gui_get_focus_owner()==btn("HallChat") and before==app.accounts.current.prefs,
			"Escape restores the entry without mutating the local account"):return
	if not await tap("Friends") or not ck(app._overlay.name=="HallUnavailable","separate Friends entry is not redirected"):return
	_write()
	print("PC_HALL_CHAT PASS ",proofs.filter(func(t:Dictionary)->bool:return t.get("ok",false)).size())
	quit()


func _settle(pane: Chat) -> void:
	var until:=Time.get_ticks_msec()+1500
	while is_instance_valid(pane) and not pane._ready_to_close and Time.get_ticks_msec()<until:
		await process_frame
