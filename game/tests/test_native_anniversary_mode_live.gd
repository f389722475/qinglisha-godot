extends "res://tests/test_native_demo_front.gd"
## Windows framebuffer/viewport proof for anniversary mode geometry and same-button release.

func _run() -> void:
	create_timer(26).timeout.connect(func() -> void: ck(false,"anniversary mode timed out"))
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"Windows isolated captures"):return
	root.size = Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("anniversary-layout-029",PASS_A):return
	await frames(8)
	Prefs.live().choose_motion("off")
	await frames(5)
	if not ck(root.size==Vector2i(1334,750),"actual 1334x750 window") or not geometry("reference canvas"):return
	await _draw("01-anniversary-1334x750.png")
	root.size = Vector2i(1728,720)
	await frames(7)
	if not ck(root.size==Vector2i(1728,720),"actual 1728x720 window") or not geometry("actual ultrawide viewport"):return
	await _draw("02-anniversary-ultrawide.png")
	var face: Control = btn("Classic").get_node("ModeArt")
	var hit_rect := btn("Classic").get_global_rect()
	var where := hit_rect.get_center()
	mouse(where,true)
	await create_timer(0.16).timeout
	if not ck(face.scale.is_equal_approx(Vector2.ONE) and face.modulate==Color.WHITE,"motion off keeps original color and frame"):return
	mouse(Vector2(700,310),false)
	await frames(2)
	if not ck(app.state=="lobby" and not is_instance_valid(app._overlay),"outside release doesn't navigate"):return
	Prefs.live().choose_motion("full")
	await frames(8)
	if not await _pulse_proof("Classic",btn("Ranked").get_global_rect().get_center()):return
	if not await _pulse_proof("RankMedal",Vector2(700,310)):return
	# Framebuffer readback/PNG can stall the renderer; capture on a separate press.
	mouse(where,true)
	await create_timer(0.135).timeout
	if not ck(absf(face.scale.x-0.95)<0.007,"framebuffer capture in the press hold"):return
	await _draw("03-classic-pressed.png")
	await mouse(Vector2(700,310),false)
	await create_timer(0.24).timeout
	if not await tap("Classic") or not await wait_for("classic"):return
	if not ck(is_instance_valid(btn("StartGame")),"same-button release still opens actual Classic"):return
	_write()
	print("PC_ANNIVERSARY_MODE_PASS ",proofs.size())
	app.queue_free()
	await frames(20)
	quit()

func geometry(context: String) -> bool:
	var k: float = app._stage.scale.x
	var origin: Vector2 = app._stage.position
	# Reference independently transcribed from PC bounds / bottom anchors.
	var rows := [
		["Classic",Rect2(145,507.6,250,112),Rect2(80.7,35,108,34),"jdc","dt_btn_moshi04.png"],
		["Ranked",Rect2(380.4,503.5,250,112),Rect2(66.3,39.6,110,34),"pws","dt_btn_moshi03.png"],
		["Landlord",Rect2(713.3,503.5,250,112),Rect2(79.6,39.8,108,34),"ddz","dt_btn_moshi01.png"],
		["Event",Rect2(944.8,507.6,255,112),Rect2(69.4,36,108,32),"hdc","dt_btn_moshi02.png"],
		["RankMedal",Rect2(595.5,486.2,152,145),Rect2(),"","dt_btn_duanweidi.png"],
		["Legend",Rect2(940,298.1,250,120),Rect2(),"","dt_zztx_pic_25.png"],
	]
	for row: Array in rows:
		var b := btn(row[0])
		var expected_hit: Rect2 = row[1]
		if not ck(is_instance_valid(b) and b.has_node("ModeArt"),context+" Godot native art layer "+row[0]):return false
		if not ck(_rect_near(b.get_global_rect(),Rect2(origin+expected_hit.position*k,expected_hit.size*k)),
				context+" native face/hit origin and extent "+row[0]):return false
		var face := b.get_node_or_null("ModeArt/ModeFace") as TextureRect
		if not ck(is_instance_valid(face) and is_instance_valid(face.texture)
				and face.texture.resource_path.ends_with(row[4])
				and _rect_near(Rect2(face.position,face.size),Rect2(Vector2.ZERO,expected_hit.size)),
				context+" native texture/face dimensions "+row[0]):return false
		if not str(row[3]).is_empty():
			var title := b.get_node_or_null("ModeArt/ModeTitle") as TextureRect
			var expected_title: Rect2 = row[2]
			if not ck(is_instance_valid(title) and is_instance_valid(title.texture)
					and title.texture.resource_path.ends_with("dt_img_moshi_"+str(row[3])+".png")
					and _rect_near(Rect2(title.position,title.size),expected_title),
					context+" stock title source/anchor/size "+row[0]):return false
	return true

func _rect_near(actual: Rect2, expected: Rect2) -> bool:
	return actual.position.distance_to(expected.position)<0.06 and actual.size.distance_to(expected.size)<0.06

func _pulse_proof(id: String, release: Vector2) -> bool:
	var b := btn(id)
	var art := b.get_node("ModeArt") as Control
	var fixed := b.get_global_rect()
	var start := Time.get_ticks_usec()
	mouse(fixed.get_center(),true)
	var points := []
	while Time.get_ticks_usec()-start<440000:
		await process_frame
		var at := (Time.get_ticks_usec()-start)/1000000.0
		var s := art.scale.x
		points.append([at,s])
	var saw_shrink := false
	var saw_dwell := false
	var saw_rebound := false
	for sample in points:
		var t: float = sample[0]
		var s: float = sample[1]
		saw_shrink = saw_shrink or (t>0.02 and t<0.11 and s<0.997 and s>0.951)
		saw_dwell = saw_dwell or (t>0.106 and t<0.198 and absf(s-0.95)<0.006)
		saw_rebound = saw_rebound or (t>0.198 and t<0.35 and s>0.951 and s<0.997)
	proofs.append({"id":id,"press_samples":points})
	if not ck(saw_shrink and saw_dwell and saw_rebound
			and art.scale.is_equal_approx(Vector2.ONE) and b.get_global_rect()==fixed
			and art.modulate==Color.WHITE and b.modulate==Color.WHITE,
			id+" real button_down: shrink/hold/recover around fixed interactive bounds without tint"):return false
	mouse(release,false)
	await frames(4)
	return ck(app.state=="lobby" and not is_instance_valid(app._overlay),id+" drag-away release never routes to neighbour")
