extends "res://tests/test_native_demo_front.gd"
## Exercise both authored switch directions through actual window input; independent local profiles.

const ACCOUNT_FIRST := "前端版式A-030"
const ACCOUNT_SECOND := "前端版式B-030"

func _run() -> void:
	create_timer(40).timeout.connect(func() -> void: ck(false,"hall layout switch timed out"))
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and
			DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"Windows and fresh isolated prefs"): return
	root.size = Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await _enter_account(ACCOUNT_FIRST): return
	var hall: Control = app._hall
	var modes: Control = hall.center
	var corner := btn("HallPlus")
	var profile := btn("ProfileAvatar")
	var anniversary := modes.get_node("AnniversaryModes") as Control
	var blank := Vector2(689,107)
	var second_blank := Vector2(645,118)
	if not ck(root.size == Vector2i(1334,750) and hall._blank_switch_enabled and hall._mode_layout == "anniversary"
			and hall._is_hall_blank(blank) and hall._is_hall_blank(second_blank),"default on, known blank coordinates and anniversary"):return
	await click_here(blank)
	if not ck(hall._mode_switch == null and app.accounts.current.hall_layout == "anniversary","one blank release only arms gesture"):return
	await create_timer(0.37).timeout
	await click_here(second_blank)
	if not ck(hall._mode_switch == null and app.accounts.current.hall_layout == "anniversary","blank releases more than 350ms apart never switch"):return
	await mouse(blank,true)
	await mouse(profile.get_global_rect().get_center(),false)
	await click_here(second_blank)
	if not ck(hall._mode_switch == null and not is_instance_valid(app._overlay),"release over an occupied area clears prior gesture without routing"):return
	# Start next eligible release immediately after the previous standalone blank.
	_press_release(blank)
	if not ck(hall._mode_switch != null and hall._mode_layout == "classic" and app.accounts.current.hall_layout == "classic",
			"two scene-blank releases within threshold commit the current account layout"):return
	var classic := modes.get_node("ClassicModes") as Control
	var classic_sample := classic.get_node("Classic") as BaseButton
	if not ck(modes.get_child_count() == 2 and anniversary.visible and not classic.visible
			and classic_sample.modulate.a == 0.0 and _input_locked(anniversary) and _input_locked(classic),
			"old layer above; incoming first frame applied and both modes disabled"):return
	if not await _observe(hall,anniversary,classic,0.53):return
	if not ck(app._hall == hall and btn("HallPlus") == corner and btn("ProfileAvatar") == profile
			and modes.get_child_count() == 1 and classic.get_parent()==modes and anniversary.get_parent()==null
			and classic_sample.modulate.a==1.0 and not _input_locked(classic),"settled middle only; corner/profile unchanged; old layer cached"):return
	await _draw("01-classic-after-switch.png")
	if not await _personal(): return
	var layout := btn("Choice_hall_layout")
	var settings_name: String = app._overlay.name
	var current_drawer: Control = hall.sheet
	if not await tap("Choice_hall_layout"):return
	if not ck(app._hall == hall and hall.sheet == current_drawer and app._overlay.name == settings_name and
			hall._mode_switch != null and modes.get_node("AnniversaryModes") == anniversary,
			"personal settings trigger the same switch using the cached layer; no drawer rebuild"):return
	if not await _observe(hall,classic,anniversary,0.63):return
	if not ck(not is_instance_valid(layout) or layout.is_queued_for_deletion()
			or layout != btn("Choice_hall_layout"),"settings view reflects new layout"):return

	var toggle := await _reveal_setting("HallBlankLayoutSwitch")
	if not ck(is_instance_valid(toggle),"global switch exposed in actual settings scroller") or not await tap("HallBlankLayoutSwitch"):return
	if not ck(not hall._blank_switch_enabled and not app.accounts.hall_blank_switch_enabled(),
			"settings disables global double-click preference"):return
	if not await tap("Close") or not await tap("DrawerClose"):return
	_press_release(blank);_press_release(second_blank)
	await frames(6)
	if not ck(hall._mode_layout == "anniversary" and hall._mode_switch == null,"off blocks gesture but not the explicit choice"):return
	if not await _personal() or not await tap("Choice_hall_layout") or not await _wait_settled(hall):return
	if not ck(hall._mode_layout=="classic","settings still selects layout while gesture disabled"):return
	if not await tap("Close") or not await tap("DrawerClose"):return

	if not await _switch_account(ACCOUNT_SECOND):return
	hall = app._hall
	if not ck(hall._mode_layout=="anniversary" and not hall._blank_switch_enabled,
			"fresh second profile keeps own default layout and shares the machine switch"):return
	if not await _personal():return
	toggle = await _reveal_setting("HallBlankLayoutSwitch")
	if not ck(is_instance_valid(toggle),"global switch shown in second profile") or not await tap("HallBlankLayoutSwitch"):return
	if not await tap("Close") or not await tap("DrawerClose"):return
	if not await _switch_account(ACCOUNT_FIRST):return
	hall = app._hall
	if not ck(hall._mode_layout=="classic" and hall._blank_switch_enabled,
			"first profile reloads its own saved layout; global switch follows setting from second profile"):return
	Prefs.live().choose_motion("off")
	_press_release(blank);_press_release(second_blank)
	if not ck(hall._mode_layout=="anniversary" and hall._mode_switch==null and hall.center.get_child_count()==1,
			"motion-off switches immediately to only one active layer"):return
	await _draw("02-anniversary-motion-off.png")
	if not await tap("Classic") or not await wait_for("classic") or not ck(is_instance_valid(btn("StartGame")),"settled Classic route still opens real match preparation entry"):return
	_write()
	print("PC_HALL_LAYOUT_SWITCH_PASS ",proofs.size())
	app.queue_free()
	await frames(20)
	quit()

func _enter_account(user: String) -> bool:
	return await wait_for("welcome",12) and await tap("EnterGame") and await wait_for("login") and await signin(user,PASS_A)

func _switch_account(user: String) -> bool:
	return await tap("HallPlus") and await tap("Logout") and await tap("Accept") and await _enter_account(user)

func _personal() -> bool:
	return await tap("HallPlus") and await tap("LobbySettings") and await tap("TabPersonal")

func _press_release(p: Vector2) -> void:
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(e,true)

func _input_locked(layer: Control) -> bool:
	return layer.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED and layer.focus_behavior_recursive==Control.FOCUS_BEHAVIOR_DISABLED

func _observe(hall: Control, old: Control, next: Control, expected: float) -> bool:
	var timer: Tween = hall._mode_switch
	var old_tile := old.get_node("Classic") as Control
	var new_tile := next.get_node("Classic") as Control
	var starts := [false,false,false]
	var rows := []
	var until := Time.get_ticks_msec()+2000
	var injected := false
	while hall._mode_switch != null and Time.get_ticks_msec()<until:
		var t := timer.get_total_elapsed_time()
		rows.append([t,old.visible,next.visible,old_tile.modulate.a,new_tile.modulate.a,str(old_tile.position),str(new_tile.position)])
		if not ck(_input_locked(old) and _input_locked(next),"both mode sets remain inert until callback"):return false
		if t>0.08 and t<0.21 and not next.visible and old.visible and old_tile.position!=old_tile.get_meta("switch_rest"):starts[0]=true
		if t>0.233 and t<0.294 and old.visible and next.visible:starts[1]=true
		if t>0.31 and t<expected-0.02 and not old.visible and next.visible:starts[2]=true
		if t>0.12 and not injected and not is_instance_valid(app._overlay):
			var p := old_tile.get_global_rect().get_center()
			_press_release(p)
			injected = true
			if not ck(app.state=="lobby" and not is_instance_valid(app._overlay),"click during overlap cannot route"):return false
		await process_frame
	proofs.append({"duration":timer.get_total_elapsed_time(),"expected":expected,"frames":rows})
	return ck(hall._mode_switch==null and timer.get_total_elapsed_time()>=expected-0.01 and timer.get_total_elapsed_time()<expected+0.085
		and starts[0] and starts[1] and starts[2],"authored delayed entry, overlap, hide callback, settle duration")

func _wait_settled(hall: Control) -> bool:
	var until := Time.get_ticks_msec()+2000
	while hall._mode_switch!=null and Time.get_ticks_msec()<until: await process_frame
	return ck(hall._mode_switch==null,"settle before closing settings")
