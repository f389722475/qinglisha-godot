extends "res://tests/test_pc_shi_weiyan.gd"
## State projection comes from the running match; changing motion never writes a form ID to prefs.
const Prefs := preload("res://application/client_preferences.gd")
const Forms := preload("res://appearance/pc_skill_portraits.gd")
const Live := preload("res://appearance/pc_weiyan_motion.gd")


func run() -> void:
	create_timer(85).timeout.connect(func() -> void: ck(false, "skill portraits timeout"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750),
			"real 1334×750 portrait window"): return
	if not await change_835(true): return
	if not await change_835(false): return
	for branch in [0, 1, 2]:
		if not await zhouyu_form(branch): return
	print("PC_SKILL_PORTRAITS_PASS")
	quit()


func eye() -> Node2D:
	return table._layout_seats[0]._yin_eye


func source_face(suffix: String) -> bool:
	var texture: Texture2D = table._layout_seats[0]._portrait.texture
	return texture != null and texture.resource_path.ends_with(suffix)


func rendered_track(form: int) -> bool:
	var motion: Live
	for _i in 90:
		motion = table._layout_seats[0]._form_motion
		if is_instance_valid(motion) and motion.form == form and motion.is_visible_in_tree() and motion.elapsed > 0.15:
			# The sampled viewport must contain actual artwork and changing pixels.
			var picture := motion.surface.get_texture().get_image()
			if picture != null and picture.get_used_rect().get_area() > 3000:
				await create_timer(0.14).timeout
				if not is_instance_valid(motion) or not motion.visible: return false
				return picture.get_data() != motion.surface.get_texture().get_image().get_data() \
						and motion.figure.duration > 0 and motion.backdrop.duration > 0
		await create_timer(0.05).timeout
	return false


func change_835(success: bool) -> bool:
	var pref := Prefs.live()
	pref.choose_motion("full")
	pref.choose_skin(Forms.WEIYAN, Live.SKIN)
	if not ck(fixture(5 if success else 1, 1 if success else 4), "military 8 can stage mission state"): return false
	await begin()
	if not ck(await rendered_track(0), "83502 initial DaiJi and BeiJing render live, not a frozen stand-in"): return false
	if not ck(table._layout_seats[0]._skill_motion_switch == null, "initial portrait does not trigger a transform"): return false
	if success: await photo("01-83502-initial")
	if success:
		await click(hand(1))
		await click(b("HaoConfirm"))
		for _i in 3: await click(b("IncreaseHp"))
		await click(b("HaoConfirm"))
		if not ck(await await_cutin(&"SourceHaoKuaWorld") and
				String(table._weiyan_fx._rig.get_meta("source_stem")).ends_with("SS_SWY_zhuangshi1"),
				"actual high-cost HaoKua uses the equipped skin's authored track"): return false
		table._weiyan_fx.stop()
		if not ck(take("use", 0, 1) and decision().kind == "rescue" and take("pass"),
				"credited kill advances mission after actual Sha"): return false
	else:
		await click(b("HaoCancel"))
		await click(b("HaoCancel"))
	var branch := 1 if success else 2
	var switcher: Node2D = table._layout_seats[0]._skill_motion_switch
	if not ck(is_instance_valid(switcher) and switcher.get_node("AnimationPlayer").is_playing(),
			"actual skill state change starts the authored small dynamic switch"): return false
	if not ck(await await_cutin() and String(table._weiyan_fx._rig.get_meta("source_stem")).ends_with("SS_ShiWeiYanSkill2026"),
			"83502 uses its authored mission cut-in"): return false
	if not ck(await rendered_track(branch) and source_face("83502#%d.png" % branch) and eye() == null,
			"real mission result loads state %d motion/chapters; off-skin eye never applied" % branch): return false
	table._weiyan_fx.stop()
	if success and is_instance_valid(switcher): await photo("10-83502-switching")
	for _i in 60:
		if not is_instance_valid(switcher): break
		await create_timer(0.035).timeout
	if not ck(table._layout_seats[0]._skill_motion_switch == null, "the one-shot transition is removed at its last frame"): return false
	await photo("0%d-83502-dynamic" % (branch + 1))
	pref.choose_motion("off")
	await settle()
	if not ck(not is_instance_valid(table._layout_seats[0]._form_motion) and source_face("83502#%d.png" % branch) and pref.skin_for(Forms.WEIYAN) == Live.SKIN,
			"motion off shows the same transformed still and leaves base skin selected"): return false
	await photo("0%d-83502-static" % (branch + 3))
	pref.choose_skin(Forms.WEIYAN, "")
	pref.choose_motion("full")
	await settle()
	if not ck(source_face("83501#%d.png" % branch), "switching to stock art preserves gameplay form %d" % branch): return false
	if not success:
		if not ck(is_instance_valid(eye()) and table._layout_seats[0]._yin_eye_form == 2,
				"stock failure state uses the distinct authored third-form eye"): return false
		await photo("06-83501-failed")
	await end_board()
	return true


func zhouyu_form(branch: int) -> bool:
	k = Kernel.new()
	var deck := [["spade",5,"sha"], ["club",1,"zhuge"], ["heart",7,"shan"], ["heart",4,"tao"]]
	for _i in 106: deck.append(["heart",7,"shan"])
	var heroes := [914, 9, 11, 10, 14, 3, 4, 7].map(func(id: int) -> String: return Roster.key(id))
	var roles := Army.roles(Army.EIGHT)
	# Exercise a seat death, not the separate match-settlement scene.
	if branch == 2:
		roles[0] = roles[1]
		roles[1] = "zhu"
	if not ck(k.start_military_hero_batch(91455, Forms.ZHOUYU, Army.EIGHT,
			{"roles": roles, "heroes": heroes, "deck": deck}, Roster.REVISION_B5_V1),
			"load genuine default-revision 914"): return false
	for _i in 45:
		var q := decision()
		if q.get("stage") == "xiong_branch" and q.get("actor") == 0: break
		var opt := option("pass")
		if opt.is_empty() and not q.is_empty(): opt = AI.pick(k.view_for(int(q.actor)))
		if opt.is_empty() or not submit(opt): return false
	await begin()
	if not ck(decision().get("stage") == "xiong_branch" and not source_face("91401#1.png"),
			"Zhou Yu does not change before an actual XiongZi reply"): return false
	await click(b("XiongZi_%d" % branch if branch else "XiongZiCancel"))
	if not ck(accepted and own().zhouyu_limited == branch and source_face("91401#1.png") == (branch > 0),
			"actual XiongZi button %d changes the face exactly when committed" % branch):
		return false
	table._zhou_fx.stop()
	await photo("0%d-91401-xiongzi-%d" % [7 + branch, branch])
	if branch == 2:
		k._kill(2, 0)
		session._publish()
		await settle()
		if not ck(not own().alive and source_face("91401#1.png") and not table._layout_seats[0]._xiongzi_sign.visible,
				"a dead Zhou Yu retains his transformed face, not the used badge"): return false
	await end_board()
	return true
