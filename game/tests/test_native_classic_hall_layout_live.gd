extends "res://tests/test_native_demo_front.gd"
## Presses the actual hall/setting routes and validates five composed native tiles.

func _run() -> void:
	create_timer(36).timeout.connect(func() -> void: ck(false,"Classic tile layout timed out"))
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args and
		DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"Windows isolated capture"):return
	root.size = Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("旧版大厅原版版式",PASS_A):return
	Prefs.live().choose_motion("off")
	if not await tap("HallPlus") or not await tap("LobbySettings") or not await tap("TabPersonal") or not await tap("Choice_hall_layout"):return
	if not ck(app._hall._mode_layout=="classic","settings has switched to the classic mode set"):return
	if not await tap("Close") or not await tap("DrawerClose"):return
	if not ck(root.size==Vector2i(1334,750),"Windows 1334x750") or not _geometry("1334x750",0.0):return
	await _draw("01-native-classic-1334x750.png")
	var landlord := btn("Landlord")
	var art := landlord.get_node_or_null("ModeArt") as Control
	if not ck(art != null, "classic Landlord has a centered press-art layer"):return
	if not _landlord_label(landlord):return
	var hit := landlord.get_global_rect()
	await mouse(hit.get_center(),true)
	await create_timer(0.16).timeout
	if not ck(art.scale==Vector2.ONE and art.modulate==Color.WHITE,
		"motion off keeps unscaled untinted classic art"):return
	await mouse(btn("Ranked").get_global_rect().get_center(),false)
	if not ck(app.state=="lobby" and not is_instance_valid(app._overlay),"release on Ranked cannot navigate"):return
	Prefs.live().choose_motion("full")
	if not await _pulse_proof(landlord,art,btn("Ranked").get_global_rect().get_center()):return
	if not await tap("Landlord") or not ck(is_instance_valid(app._overlay) and app._overlay.name=="LocalLandlordRoom",
		"same-tile mouse release opens the actual landlord room"):return
	if not ck(btn("LandlordStart").disabled and btn("LandlordStart").tooltip_text.contains("未连接原服")
		and not btn("LandlordOpening").disabled and not btn("LandlordPractice").disabled,
		"room distinguishes hosted Start from local prep and bid practice"):return
	if not await tap("Close"):return
	Prefs.live().choose_motion("off")
	root.size=Vector2i(1728,720)
	await frames(8)
	# 1728/(720/750)=1800 design px. Root width has hit the original
	# A/1334*60 clamp (=80.95952); see independent native-source transcript.
	if not ck(root.size==Vector2i(1728,720),"Windows 1728x720") or not _geometry("ultrawide",40.47976):return
	await _draw("02-native-classic-ultrawide.png")
	root.size=Vector2i(1024,768)
	await frames(8)
	if not ck(root.size==Vector2i(1024,768),"Windows 1024x768") or not _geometry("4:3",0.0):return
	await _draw("03-native-classic-4x3.png")
	if not await tap("Classic") or not await wait_for("classic") or not ck(is_instance_valid(btn("StartGame")),"original left tile still opens the local Classic modes page"):return
	_write()
	print("PC_CLASSIC_HALL_LAYOUT_PASS ",proofs.size())
	app.queue_free()
	await frames(20)
	quit()

func _geometry(context: String, half_expand: float) -> bool:
	var k: float = app._stage.scale.x
	var origin: Vector2 = app._stage.position
	var rows := [
		["Classic","jindian",Rect2(103,128,404,494),Rect2(10.5,398,383,76),Vector2(404,494),-1.0],
		["Ranked","paiwei",Rect2(506,128,310,494),Rect2(11.5,398,287,76),Vector2(310,494),0.0],
		["Landlord","doudizhu",Rect2(813,126,402,250),Rect2(7,155,388,83),Vector2(402,250),1.0],
		["Event","huodong",Rect2(812.5,369,149,252),Rect2(0.5,156,148,84),Vector2(148,250),1.0],
		["Legend","legend",Rect2(952.5,370,269,250),Rect2(0,154,269,76),Vector2(256,250),1.0],
	]
	var rects := {}
	for row: Array in rows:
		var b := btn(row[0])
		var r: Rect2 = row[2]
		r.position.x += float(row[5])*half_expand
		var p := origin + r.position*k
		if not ck(is_instance_valid(b) and _near(b.get_global_rect(),Rect2(p,r.size*k)),
			context+" source extent and anchor "+row[0]):return false
		var face := b.get_node_or_null("ModeArt/ModeFace") as TextureRect
		var border := b.get_node_or_null("ModeArt/ModeFrame") as TextureRect
		var dist: Vector2 = row[4]
		if not ck(_stock(face,"lobby_mode_"+row[1]+"_01.png",Rect2(Vector2.ZERO,r.size)) and
			_stock(border,"lobby_mode_"+row[1]+"_02.png",Rect2((r.size-dist)/2,dist)),
			context+" dedicated stock art and border "+row[0]):return false
		var variant: String = "03_1.png" if row[0]=="Ranked" else "03.png"
		var title := b.get_node_or_null("ModeArt/RankTitle" if row[0]=="Ranked" else "ModeArt/ModeTitle") as TextureRect
		if not ck(_stock(title,"lobby_mode_"+row[1]+"_"+variant,row[3]),context+" authored bottom title "+row[0]):return false
		rects[row[0]]=str(b.get_global_rect())
	proofs.append({"context":context,"window":str(root.size),"tile_rects":rects})
	return true

func _stock(tex: TextureRect, suffix: String, r: Rect2) -> bool:
	return is_instance_valid(tex) and is_instance_valid(tex.texture) and tex.texture.resource_path.ends_with(suffix) 		and _near(Rect2(tex.position,tex.size),r) and tex.mouse_filter==Control.MOUSE_FILTER_IGNORE

func _near(r1: Rect2, r2: Rect2) -> bool:
	return r1.position.distance_to(r2.position)<0.075 and r1.size.distance_to(r2.size)<0.075

func _landlord_label(b: BaseButton) -> bool:
	var art := b.get_node("ModeArt") as Control
	return ck(b.tooltip_text.contains("本地开局准备") and b.accessibility_description==b.tooltip_text
		and art.get_children().all(func(node: Node) -> bool: return not node is Label),
		"landlord stock art has no obsolete rules-only badge")

func _pulse_proof(b: BaseButton, art: Control, release: Vector2) -> bool:
	var hit := b.get_global_rect()
	var start := Time.get_ticks_usec()
	mouse(hit.get_center(),true)
	var samples := []
	while Time.get_ticks_usec()-start<450000:
		await process_frame
		samples.append([(Time.get_ticks_usec()-start)/1000000.0,art.scale.x])
	var shrink := false
	var hold_at_95 := false
	var rebound := false
	for sample in samples:
		var at: float = sample[0]
		var x: float = sample[1]
		shrink = shrink or (at>0.012 and at<0.119 and x<0.996 and x>0.951)
		hold_at_95 = hold_at_95 or (at>0.108 and at<0.209 and is_equal_approx(x,0.95))
		rebound = rebound or (at>0.199 and at<0.355 and x<0.996 and x>0.951)
	proofs.append({"classic_landlord_press_samples":samples})
	if not ck(shrink and hold_at_95 and rebound and art.scale==Vector2.ONE
		and b.modulate==Color.WHITE and art.modulate==Color.WHITE and b.get_global_rect()==hit,
		"classic mouse-down follows .1/.1/.1 scale track about a stable hit rect"):return false
	await mouse(release,false)
	return ck(app.state=="lobby" and not is_instance_valid(app._overlay),"cross-tile mouse release cancels instead of navigating")
