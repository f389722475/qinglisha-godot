extends "res://tests/test_native_demo_front.gd"
## Use the hall header in a real Windows window, with no official account service.
const Badges := preload("res://presentation/original_pc/front/hall_badge_reference.gd")


func _run()->void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows client"):return
	create_timer(65.0).timeout.connect(func()->void:printerr("PC_HALL_HEADER timeout");quit(1))
	root.size=Vector2i(1334,750)
	var scene:=load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app=scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") 			or not await signin("local-hall-header",PASS_A):return
	AudioServer.set_bus_mute(0,true)
	var before: Dictionary=app.accounts.current.duplicate(true)
	var header: Control=app._hall.find_child("HallBadgeReference",true,false)
	var index:=Badges.read()
	if not ck(index.hall.size()==35 and header.get_child_count()==36
			and header.get_node("HallBadgeScope").text.contains("图鉴预览"),"35 source badges with an explicit reference mark"):return
	if not ck(index.hall[0].id==15 and index.hall[1].id==1 and index.hall[34].id==63
			and btn("HallBadge_22")==null,"source order; no duplicate evolved badge or implied unlock"):return
	var first: Button=header.get_node("HallBadge_15")
	var item16: Button=header.get_node("HallBadge_%d"%int(index.hall[15].id))
	var item17: Button=header.get_node("HallBadge_%d"%int(index.hall[16].id))
	var last: Button=header.get_node("HallBadge_63")
	if not ck(item16.position.y==first.position.y and is_equal_approx(item16.position.x-first.position.x,510.0)
			and item17.position.x==first.position.x and item17.position.y-first.position.y==34.0
			and last.position.y-first.position.y==68.0,"native 16-column wrap and 34 pixel pitch"):return
	if not ck(btn("Task").get_global_rect().end.x<first.get_global_rect().position.x,
			"local records hit area is separate from the three-row preview"):return
	await _draw("01-hall-profile-header.png")

	if not await tap("HallBadge_63") or not ck(app._overlay.name=="NativePersonInfo",
			"clicking a hall badge opens the same personal information route"):return
	await create_timer(0.35).timeout
	var preview: TextureRect=app._overlay.find_child("ProfileBadgeReference",true,false)
	var mark: Label=preview.get_node("ProfileBadgeSelection")
	if not ck(preview.texture.get_size()==Vector2(1083,205) and preview.get_meta("reference_layout")==5
			and mark.get_meta("badge_id")==63 and "兵势篇 · 节" in mark.text and "未读取点亮状态" in mark.text,
			"v5 artwork, group and selected badge use installed data without claiming account layout"):return
	var counts: Array[int]=[0,0,0,0,0,0]
	for b: Node in preview.find_children("ProfileBadge_*","Button",true,false):counts[int(b.get_meta("native_group"))-1]+=1
	if not ck(counts==[7,5,4,5,7,7],"original six personal-info groups are distinct"):return
	root.size=Vector2i(1600,1200)
	await frames(6)
	if not await tap("ProfileBadge_15") or not ck("神话再临 · 标" in mark.text,"grouped artwork selection works at 4:3"):return
	await _draw("02-profile-badge-reference-4x3.png")
	if not await tap("ProfileBadgeBack") or not ck(app._overlay.find_child("ProfileBadgeReference",true,false)==null
			and root.gui_get_focus_owner()==btn("ProfileOpenBadges"),"one back reveals actual personal info"):return
	if not await tap("Close") or not ck(app._overlay==null and root.gui_get_focus_owner()==last,
			"second back restores original hall badge focus"):return

	if not await tap("ProfileRankStatus") or not ck(app._overlay.name=="NativePersonInfo"
			and app._overlay.find_child("ProfileBadgeReference",true,false)==null,
			"small rank status goes to personal info, not the independent rank map"):return
	await create_timer(0.35).timeout
	if not await tap("ProfileOpenBadges"):return
	mark=app._overlay.find_child("ProfileBadgeSelection",true,false)
	if not ck(is_instance_valid(mark) and mark.get_meta("badge_id")==15,"personal info can open the same reference directly"):return
	var escape:=InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	root.push_input(escape,true)
	await frames()
	if not ck(app._overlay.name=="NativePersonInfo" and app._overlay.find_child("ProfileBadgeReference",true,false)==null,
			"Escape closes only the badge reference"):return
	if not await tap("Close"):return
	for val: Array in [["HeaderMembershipStatus","会员"],["HeaderWalletStatus","元宝"],["HeaderXPStatus","双倍经验"]]:
		var id: String=val[0]
		if not await tap(id) or not ck(app._overlay.name=="HallUnavailable"
				and app._overlay.get_meta("header_return")==id and _contains_text(app._overlay,val[1]),
				"separate offline header boundary for "+str(val[1])):return
		if not await tap("Close") or not ck(root.gui_get_focus_owner()==btn(id),"returns focus to "+id):return
	if not ck(before==app.accounts.current and app.state=="lobby","preview and offline cards cannot mutate account"):return
	_write()
	print("PC_HALL_HEADER PASS ",proofs.filter(func(t:Dictionary)->bool:return t.get("ok",false)).size())
	quit()


func _contains_text(where:Control,word:String)->bool:
	return where.find_children("*","Label",true,false).any(func(n:Node)->bool:return word in n.text)
