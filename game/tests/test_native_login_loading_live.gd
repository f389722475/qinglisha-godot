extends "res://tests/test_native_demo_front.gd"
const Tips := preload("res://presentation/original_pc/front/waiting_tips.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const Brands := preload("res://appearance/pc_seat_brands.gd")
const SeatScene := preload("res://presentation/original_pc/table/seat.tscn")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out), "isolated Windows account entry"):return
	create_timer(38).timeout.connect(func() -> void: ck(false, "login visual test deadline"))
	root.size = Vector2i(1334,750)
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome", 12) or not await tap("EnterGame") or not await wait_for("login"):return
	await fill("Account", "loading-visual-qa")
	if not await tap("LoginSubmit"):return
	if not ck(app.state == "login" and not is_instance_valid(app._boot), "invalid credentials keep the editable form, not the loader"):return
	await fill("Password", PASS_A)
	var loader := Loads.live()
	loader.process_mode = Node.PROCESS_MODE_DISABLED
	if not await tap("LoginSubmit") or not await wait_for("login_loading"):return
	var boot: Control = app._boot
	var logo = boot.get_node_or_null("LoadingLogo")
	var tip: Label = boot.get_node("LoadingTipPlate/LoadingStatus")
	var first := tip.text
	if not ck(boot.is_visible_in_tree() and not app._background.visible and not app._hall_back.visible
			and btn("LoginSubmit") == null and logo != null and logo.duration > 0.0
			and first in Tips.LOBBY_TIPS, "validated submit mounts the stock fullscreen loader before lobby construction"):return
	var poses: Array[int] = []
	logo.pose_sampled.connect(func(packet: Array, _paged: bool) -> void:
		var h := hash(packet)
		if not h in poses: poses.append(h))
	await _draw("01-login-loader-initial.png")
	var limit := Time.get_ticks_msec() + Tips.PERIOD_MS + 900
	while tip.text == first and Time.get_ticks_msec() < limit: await process_frame
	if not ck(app.state == "login_loading" and tip.text != first and tip.text in Tips.LOBBY_TIPS and poses.size() >= 2,
			"authored logo/status pose advances while the bottom tip really changes at three seconds"):return
	proofs.append({"login_tips":[first,tip.text],"different_pose_packets":poses.size()})
	await _draw("02-login-loader-rotated.png")
	loader.process_mode = Node.PROCESS_MODE_INHERIT
	if not await wait_for("lobby", 8):return
	if not ck(not is_instance_valid(app._boot) and app._hall_back.texture != null and app._hall.visible,
			"real resource completion dismisses loader and opens the live lobby"):return
	await _draw("03-lobby-loaded.png")

	var known := {"pc_hero_490": "sp", "pc_hero_162": "jiang", "pc_hero_790": "xuan", "pc_hero_595": "ji", "pc_hero_684": "jie"}
	for id in known:
		var tex := Brands.texture(id)
		if not ck(tex != null and tex.resource_path.get_file() == known[id] + ".png",
				"CharacterData brand/art pin " + id):return
	if not ck(Brands.texture("guanyu") == null and Brands.texture("pc_hero_6") == null and Brands.texture("not-a-native-id") == null,
			"no fabricated icon for the standard pack or a missing native mapping"):return
	var seat: Control = SeatScene.instantiate()
	root.add_child(seat)
	var row := {"hero":"pc_hero_490","hp":4,"max_hp":4,"alive":true,"role":"","hand_count":4,"weapon":{},"armor":{},"profile":{"native_id":490,"name":"贾逵","faction":"魏","skill_name":"挽澜"}}
	seat.show_player(row,false,false,false,false,"")
	if not ck(seat._brand.visible and seat._brand.texture == Brands.texture("pc_hero_490") and
			is_equal_approx(seat._brand.texture.get_width() * seat._brand.scale.x, 24.0)
			and seat._brand.position == Vector2(159.5,214.0) and seat.equipment._buttons[2].position.x == 58.0
			and seat._brand.get_index() > seat._star_dragon.get_index(),
			"bottom-right SP and equipment spacing share the native seat origin"):return
	row.alive = false
	seat.show_player(row,false,false,false,false,"")
	if not ck(seat._brand.visible and seat._brand.use_parent_material and seat._origin.material.get_shader_parameter("defeated"),
			"dead frame grays the original icon without changing hero brand"):return
	row.alive = true
	row.hero = "pc_hero_6"
	row.profile = {"native_id":6,"name":"马超","faction":"蜀","skill_name":"铁骑"}
	seat.show_player(row,false,false,false,false,"")
	if not ck(not seat._brand.visible and seat._brand.texture == null and seat.equipment._buttons[2].position.x == 72.0,
			"seat reuse clears the previous brand and resets equipment"):return
	row.gz_revealed = 2
	row.gz_main = "pc_hero_490"
	row.gz_vice = ""
	seat.show_player(row,false,false,false,false,"")
	if not ck(not seat._brand.visible and seat._brand.texture == null, "a revealed deputy cannot disclose the hidden peer main brand"):return
	row.gz_revealed = 3
	seat.show_player(row,false,false,false,false,"")
	if not ck(seat._brand.visible and seat._brand.texture == Brands.texture("pc_hero_490"),"public main general may publish its configured brand"):return
	seat.show_empty()
	if not ck(not seat._brand.visible and seat._brand.texture == null,"empty seat retains no stale package identity"):return
	seat.queue_free()
	_write()
	print("LOGIN AND BRAND OK: ", proofs.size(), " observations")
	quit()

