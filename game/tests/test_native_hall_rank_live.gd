extends "res://tests/test_native_demo_front.gd"
## Drive the independent hall route and installed promotion criteria over the live framebuffer.
const Rank := preload("res://presentation/original_pc/front/hall_rank_view.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows client"):return
	create_timer(65.0).timeout.connect(func()->void:printerr("PC_HALL_RANK timeout");quit(1))
	root.size=Vector2i(1334,750)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app=scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") 			or not await signin("local-hall-rank-check",PASS_A):return
	AudioServer.set_bus_mute(0,true)
	var before: Dictionary=app.accounts.current.duplicate(true)
	var source: BaseButton=btn("OfficialRank")
	if not ck(source.get_meta("local_available") and source.get_meta("source_route")=="OfficalUI"
			and source.tooltip_text.contains("不读取账号官阶"),"hall shortcut announces actual read-only scope"):return
	if not await tap("OfficialRank") or not ck(app._overlay.name=="NativeHallRank","launches independent original route"):return
	var page: Rank=app._overlay.get_node("HallRankPane")
	if not ck(page._map.modulate.a<1.0 and page._map.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED,
			"rank map fades in before its hotspots become active"):return
	await create_timer(0.34).timeout
	if not ck(is_equal_approx(page._map.modulate.a,1.0) and page._tiers.size()==10 and page._rows.size()==22,
			"live map with ten physical badges and 22 source rows"):return
	var first: Control=page._tiers[0]
	var fifth: Control=page._tiers[4]
	var sixth: Control=page._tiers[5]
	var ninth: Control=page._tiers[8]
	var last: Control=page._tiers[9]
	if not ck(first.get_rect().get_center().is_equal_approx(Vector2(80,444))
			and is_equal_approx(fifth.position.x-first.position.x,4*176.2)
			and is_equal_approx(sixth.position.y-first.position.y,-191.0)
			and is_equal_approx(sixth.position.x-ninth.position.x,3*176.2)
			and last.get_rect().get_center().is_equal_approx(Vector2(418,62)),
			"native 5+4+1 route and converted Cocos local positions"):return
	var account: Label=page.find_child("OfficialRankAccount",true,false)
	var board: Label=page.find_child("OfficialRankLeaderboard",true,false)
	if not ck("未同步" in account.text and "未连接" in board.text,
			"account and leaderboard stay unknown, no pseudo-rank on the player"):return
	await _draw("01-hall-rank.png")

	if not await tap("OfficialRankTier0") or not ck(page._selected==0 and page._detail!=null,
			"Soldier is a browsable definition, not the account rank"):return
	var line: Label=page.find_child("RankCriterion_0",true,false)
	if not ck(line.get_meta("condition").power==0 and line.text=="—"
			and page.find_child("RankCriterion_10",true,false)==null,"single tier displays one authentic criterion"):return
	if not await tap("RankDetailClose") or not ck(page._detail==null and root.gui_get_focus_owner()==first,
			"returns to same map hotspot"):return

	root.size=Vector2i(1700,750)
	await frames(6)
	if not await tap("OfficialRankTier9") or not ck(page._selected==9 and page._detail!=null,
			"wide layout still opens highest regular tier"):return
	var highest: Label=page.find_child("RankCriterion_92",true,false)
	if not ck(highest.text=="一等" and highest.get_meta("condition").power==166300
			and highest.get_meta("condition").generals==265 and page.find_child("RankCriterion_90",true,false).text=="三等",
			"rank detail uses actual config thresholds and three subdivisions"):return
	var values: Array[Node]=page._detail.find_children("*","Label",true,false)
	if not ck(values.any(func(n:Node)->bool:return n.text=="166300") and values.any(func(n:Node)->bool:return n.text=="265"),
			"actual conditions are formatted for the visible detail UI"):return
	await _draw("02-hall-rank-criteria-wide.png")

	await _escape()
	if not ck(app._overlay.name=="NativeHallRank" and page._detail==null and root.gui_get_focus_owner()==last,
			"Escape from details returns to the map instead of dropping to lobby"):return
	root.size=Vector2i(1024,768)
	await frames(6)
	var c: BaseButton=btn("RankBack")
	var hit: Vector2=root.get_final_transform()*c.get_global_rect().get_center()
	var unit: float=1024.0/1334.0
	if not ck(root.size==Vector2i(1024,768) and hit.distance_to(Vector2(1024.0-45.0*unit,55.0*unit))<1.1,
			"4:3 back follows actual top-right edge"):return
	if not await tap("RankBack") or not ck(app.state=="lobby" and app._overlay==null
			and root.gui_get_focus_owner()==source and before==app.accounts.current,
			"inspect-only route restores hall focus and does not mutate the account"):return
	_write()
	print("PC_HALL_RANK PASS ",proofs.filter(func(t:Dictionary)->bool:return t.get("ok",false)).size())
	quit()


func _escape() -> void:
	var event:=InputEventKey.new()
	event.keycode=KEY_ESCAPE
	event.pressed=true
	root.push_input(event,true)
	await frames()
