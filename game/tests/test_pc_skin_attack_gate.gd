extends "res://tests/test_pc_zerong_live_attack.gd"
## The allow/deny gate is read at committed use time, not a rig/audio visibility toggle.


func _return_to_play() -> bool:
	for _i in range(28):
		var d := decision()
		if d.get("kind") == "play" and d.actor == 0:
			return true
		if d.is_empty(): return false
		var opt := option("pass")
		if opt.is_empty(): opt = AI.pick(k.view_for(int(d.actor)))
		if not submit(opt): return false
		session._publish()
		session._timer.stop()
	return false


func run() -> void:
	create_timer(28).timeout.connect(func() -> void: ck(false, "skin gate timed out"))
	var args := OS.get_cmdline_user_args()
	if not ck("--isolated-prefs" in args and DisplayServer.get_name() == "Windows", "isolated Windows gate"): return
	DisplayServer.window_set_size(Vector2i(1334, 750))
	Engine.max_fps = 60
	var prefs := Pref.live()
	prefs.choose_skin(Hero.ZERONG, Motion.SKIN)
	prefs.choose_motion("full")
	if not ck(_fixture(), "real military8 Sha and Duel in hand"): return
	await begin()
	session._timer.stop()
	table.source_dynamic_skin_cue.connect(func(cue: StringName, actor: int) -> void:
		_cues.append(cue)
		audio.play_dynamic_skin_effect(cue, actor))
	var m := await _motion(0)
	if not ck(m != null and m.figure_track == "ChuChang", "source portrait mounts"): return
	await click(hand(1))
	await click(table._layout_seats[1].face_hit)
	await click(b("ConfirmAction"))
	session._timer.stop()
	var channel := audio.dynamic_skin_channel(0)
	if not ck(accepted and m._attack_active and channel != null and channel.playing and _cues.size() == 1,
			"enabled physical Sha launches authored track and cue"): return
	if not ck(prefs.choose_skin_attack(Motion.SKIN, false) and m._attack_active and channel.playing and m.is_visible_in_tree(),
			"switch only affects later attacks; current timeline and sound continue"): return
	for _i in 175:
		if not m._attack_active: break
		await process_frame
	if not ck(not m._attack_active and m.figure_track == "DaiJi" and await _actual_pixels(m),
			"idle still renders and advances when the attack option is off"): return
	if not ck(_return_to_play(), "remaining normal response decisions complete"): return
	var before: int = k.view_for(0).events.size()
	await click(hand(2))
	await click(table._layout_seats[1].face_hit)
	await click(b("ConfirmAction"))
	session._timer.stop()
	var published: Array = k.view_for(0).events.slice(before)
	if not ck(accepted and published.any(func(e: Dictionary) -> bool: return e.kind == "use" and e.card == "juedou")
			and not m._attack_active and m.figure.visible and _cues.size() == 1,
			"later Duel really commits but does not play this skin's world attack or cue"): return
	await end_board()
	print("PC_SKIN_ATTACK_GATE_PASS")
	quit()
