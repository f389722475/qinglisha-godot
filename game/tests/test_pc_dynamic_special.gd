extends "res://tests/test_pc_zerong_portraits.gd"
## Real 净土 activation drives the source's body-only skill notice track.
var attack_cues := 0


func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	DisplayServer.window_set_size(Vector2i(1334, 750))
	Engine.max_fps = 60
	var p := Pref.live()
	p.choose_skin(Hero.ZERONG, Motion.SKIN)
	if not ck(p.choose_skin_attack(Motion.SKIN, false), "attack option off on the selected base skin"): return
	p.choose_motion("full")
	if not ck(_gather(1), "earn both colours of Ye through real military gameplay"): return
	await begin()
	session._timer.stop()
	table.source_dynamic_skin_cue.connect(func(_cue: StringName, _actor: int) -> void: attack_cues += 1)
	var m := await _motion(0)
	if not ck(m != null and m.figure_track == "ChuChang", "initial body runs authored ChuChang"): return
	var bg: RefCounted = m.backdrop.state
	var rail := _rail()
	await click(rail)
	if not ck(m.figure_track != "TeShu" and m._attack == null, "opening the selector is not a spell notice"): return
	await click(b("JingTu_pass"))
	if not ck(m.figure_track != "TeShu" and m._attack == null, "cancel is not a spell notice"): return
	await click(_rail())
	await click(b("JingTu_stupa_red"))
	if not ck(accepted and m.figure_track == "TeShu" and absf(m.figure.duration - 130.0 / 30.0) < 0.001,
			"commit 净土 uses authored TeShu, not GongJi or entry"): return
	if not ck(m.backdrop.state == bg and m.figure.visible and not m._attack_active and attack_cues == 0,
			"special retains background and does not borrow attack sound"): return
	if not ck(await _actual_pixels(m), "TeShu changes the captured portrait pixels"): return
	await photo("85102-jingtu-teshu")
	await _target(0)
	if not ck(m.form == 1 and m.figure_track == "TeShu", "the same evaluator changes to skin_1 without restarting the cue"): return
	for _i in 365:
		if m.figure_track == "DaiJi": break
		await process_frame
	if not ck(m.figure_track == "DaiJi" and m.backdrop.state == bg and attack_cues == 0
			and not table._skin_screen_shake.active(),
			"completed TeShu returns to DaiJi; no attack cue and no shake"): return
	await photo("85102-return")
	await end_board()
	print("PC_DYNAMIC_SPECIAL_PASS")
	quit()
