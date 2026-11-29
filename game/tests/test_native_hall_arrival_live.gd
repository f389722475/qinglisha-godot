extends "res://tests/test_native_demo_front.gd"
## Native Windows input + framebuffer, independent login and viewport variants.
const PLAYER := "本地大厅入场-038"

func _run() -> void:
	create_timer(30).timeout.connect(func() -> void: ck(false,"hall arrival timed out"))
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"Windows isolated and fresh capture"):return
	root.size=Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await _login(): return
	var hall: Control=app._hall
	var classic := btn("Classic")
	var event := btn("Event")
	var landlord := btn("Landlord")
	var medal := btn("RankMedal")
	var ranked := btn("Ranked")
	if not ck(hall._arrival!=null and hall._top.position.y==-136 and hall._bottom_left.position.y==136
			and not hall.left.visible and classic.modulate.a==0 and medal.modulate.a==0
			and _delta(classic).is_equal_approx(Vector2(19,0))
			and _delta(medal).is_equal_approx(Vector2(0,-8.7)),
			"anniversary applies all first values before the next frame"):return
	_click(classic.get_global_rect().get_center())
	if not ck(app.state=="lobby" and not is_instance_valid(app._overlay) and not hall.switch_layout("classic"),
			"moving/transparent controls and blank layout switch cannot race login motion"):return
	var window := [false,false,false]
	while hall._arrival!=null:
		var t: float=hall._arrival_time
		if t>0.02 and t<0.15:
			if not ck(is_equal_approx(hall._top.position.y,-136*(1.0-t/0.2)) and not hall.left.visible,
					"chrome rises/slides on its independent native path"):return
			window[0]=true
		if t>0.23 and t<0.295 and not window[1]:
			if not ck(hall._top.position.y==0 and not hall.left.visible
					and ranked.modulate.a>landlord.modulate.a and event.modulate.a>0 and event.modulate.a<1.0,
					"right/left group timings differ; still no left rail"):return
			window[1]=true
			await _draw("01-anniversary-arrival.png")
		if t>0.315 and t<0.43:
			if not ck(hall.left.visible and hall.center.get_child(0).mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED,
					"left rail revealed at 0.30 without unlocking middle early"):return
			window[2]=true
		await process_frame
	if not ck(window.all(func(seen: bool) -> bool: return seen) and _delta(classic)==Vector2.ZERO
			and classic.modulate.a==1 and hall._arrival_time>=0.449 and hall._arrival_time<0.47,
			"anniversary arrived on the authored 25-frame timeline plus callback"):return
	await _draw("02-anniversary-rest.png")
	if not await tap("Classic") or not await wait_for("classic"):return
	app._lobby()
	if not ck(app._hall._arrival==null,"back from a local subpage does not fake a fresh login"):return
	if not ck(app.accounts.set_lobby_choice("hall_layout","classic"),"change isolated account template"):return
	app._logout()
	if not await _login():return
	hall=app._hall
	classic=btn("Classic")
	event=btn("Event")
	if not ck(hall._mode_layout=="classic" and hall._arrival!=null and _delta(classic).x==hall._frame.x
			and _delta(event).x==hall._frame.x and classic.modulate.a==1,
			"classic starts one whole viewport to the right with no alpha tween"):return
	var changed_size := false
	var landed := false
	root.size=Vector2i(1700,720)
	while hall._arrival!=null:
		var t: float=hall._arrival_time
		if t>0.05 and t<0.30 and hall._frame.x>1500.0 and not changed_size:
			var native_shift: float=hall._frame.x*pow(2.0,-10.0*t/0.5)
			if not ck(is_equal_approx(_delta(classic).x,native_shift) and is_equal_approx(_delta(event).x,native_shift)
					and _delta(classic).y==0,"actual wide resize reanchors parallel native exponential tracks"):return
			changed_size=true
			await _draw("03-classic-wide-arrival.png")
		if t>0.505 and t<0.545 and _delta(classic).is_zero_approx(): landed=true
		await process_frame
	if not ck(changed_size and landed and hall._arrival_time>=0.549 and _delta(event)==Vector2.ZERO,
			"classic remains input-locked through MoveBy plus native 50ms tail"):return
	await _draw("04-classic-wide-rest.png")
	Prefs.live().choose_motion("off")
	app._logout()
	if not await _login():return
	if not ck(app._hall._arrival==null and app._hall.left.visible and _delta(btn("Classic"))==Vector2.ZERO,
			"saved reduced motion yields settled controls in the first frame"):return
	if not await tap("Classic") or not await wait_for("classic"):return
	_write()
	print("PC_HALL_ARRIVAL_PASS ",proofs.size())
	app.queue_free()
	await frames(8)
	quit()

func _delta(tile: Control) -> Vector2:
	return tile.position-Vector2(tile.get_meta("switch_rest"))

func _login() -> bool:
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login"):return false
	await fill("Account",PLAYER)
	await fill("Password",PASS_A)
	var submit := btn("LoginSubmit")
	_click(submit.get_global_transform_with_canvas()*(submit.size/2))
	return ck(app.state=="lobby","real submit enters local lobby before first animation tick")

func _click(p: Vector2) -> void:
	for down: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		click.position=p
		click.global_position=p
		click.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(click,true)
