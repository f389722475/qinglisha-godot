extends "res://tests/test_pc_shi_weiyan.gd"
## Start real military games with a fixed deck. Every Ye is earned and every
## FoZong form follows a committed JingTu; no forged state/events in the match.
const Pref := preload("res://application/client_preferences.gd")
const Hero := preload("res://appearance/pc_skill_portraits.gd")
const Motion := preload("res://appearance/pc_zerong_motion.gd")
const SharedPortraitMotion := preload("res://appearance/pc_skill_spine_portrait.gd")
const Stupa := preload("res://rules/pc_native_sp4_stupa.gd")
var _shown: Array[PackedByteArray] = []


func ck(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else:
		push_error("PC_851_FAIL " + note + " :: " + str(decision().get("kind", "")) + " " + str(decision().get("hint", "")))
		quit(1)
	return ok


func _play() -> bool:
	for _tick in 150:
		var d := decision()
		if d.get("kind") == "play" and int(d.actor) == 0: return true
		if d.is_empty(): return false
		var opt := option("end" if d.kind == "play" else "pass")
		if opt.is_empty():
			for o: Dictionary in d.options:
				if o.action == "discard" and (int(d.actor) != 0 or int(o.card) >= 32):
					opt = o
					break
		if opt.is_empty(): opt = AI.pick(k.view_for(int(d.actor)))
		if not submit(opt): return false
	return false


func _gather(epochs: int, heal := true) -> bool:
	k = Kernel.new()
	var ids := [851, 3, 9, 10, 14, 4, 7, 11].map(func(id: int) -> String: return Roster.key(id))
	var deck := [["heart", 5, "sha"], ["heart", 7, "tao"], ["heart", 9, "sha"], ["heart", 8, "tao"]]
	for i in range(4, 150): deck.append(["club" if i % 2 == 0 else "diamond", 7, "shan"])
	if not k.start_military_hero_batch(85159, Hero.ZERONG, Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": ids, "deck": deck, "hp": [2, 4, 4, 4, 4, 4, 4, 4],
	}, Roster.REVISION_B5_V1): return false
	for i in epochs:
		if not (_play() and submit(option("use", 2 * i, 1)) and _play()): return false
		if heal and not (submit(option("use", 2 * i + 1, 0)) and _play()): return false
		if not submit(option("end")): return false
	return _play() and Stupa.colour_ids(k, 0, "black").size() == epochs and Stupa.colour_ids(k, 0, "red").size() == (epochs if heal else 0)


func _motion(at: int) -> Motion:
	for _i in 120:
		var m: Motion = table._layout_seats[0]._form_motion
		if is_instance_valid(m) and m.is_visible_in_tree() and m.form == at and m.elapsed > 0.15:
			return m
		await create_timer(0.04).timeout
	return null


func _actual_pixels(m: SharedPortraitMotion) -> bool:
	await RenderingServer.frame_post_draw
	var start := m.surface.get_texture().get_image()
	if start == null or start.get_used_rect().get_area() < 3000: return false
	await create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
	var pixels := m.surface.get_texture().get_image().get_data()
	if pixels == start.get_data() or _shown.has(pixels): return false
	_shown.append(pixels)
	return true


func _target(seat: int) -> void:
	await click(table._layout_seats[seat].face_hit)
	await click(b("ConfirmAction"))


func _rail() -> Button:
	for skill: Button in table._standard_skills:
		if skill.text == "净土": return skill
	return null


func _cue(expected: Array) -> bool:
	for i in 30:
		if (audio.voice.stream != null and audio.voice.playing
				and audio.voice.stream.resource_path.get_file() in expected):
			for sample in pcm.get_buffer(pcm.get_frames_available()):
				if sample.length_squared() > 0.00000002:
					print("PCM ", audio.voice.stream.resource_path)
					return true
		await create_timer(0.035).timeout
	return false


func _check(caption: String, action: String, active_form: int, rig_form: int) -> bool:
	var p := Pref.live()
	p.choose_skin(Hero.ZERONG, Motion.SKIN)
	p.choose_motion("full")
	p.link_skin_voices(false)
	if not ck(_gather(2 if action == "stupa_both" else 1), caption + ": actual military damage/recovery earns both piles"): return false
	await begin()
	session._timer.stop()
	var m := await _motion(0)
	if not ck(m != null and p.skin_for(Hero.ZERONG) == Motion.SKIN, "original authored idle mounted at skin_0"): return false
	if not ck(await _actual_pixels(m), "moving initial figure/background pixels"): return false
	if action == "stupa_black": await photo("00-85102-base")
	var original_state: RefCounted = m.figure.state
	var original_bg: RefCounted = m.backdrop.state
	var start_time := m.elapsed
	var rail := _rail()
	if not ck(rail != null and not rail.disabled, "净土 available on the actual rail"): return false
	await click(rail)
	if not ck(accepted and decision().get("effect") == Stupa.JING and own().stupa_face == 0 and m.form == 0,
			"opening 净土 is not 授技 and does not change the portrait"): return false
	if not ck(b("ConfirmAction") == null and b("JingTu_stupa_red") != null
			and b("JingTu_stupa_black") != null and (b("JingTu_stupa_both") != null) == (action == "stupa_both"),
			"native colour choices, no extra confirm; 背水 follows the offer"): return false
	var ye: Array = Stupa.L.pile(k, 0, Stupa.YE)
	if not ck(table._row.get_child_count() == ye.size()
			and ye.all(func(id:int) -> bool: return hand(id) != null and hand(id)._pile_tag != null and hand(id).disabled),
			"real Ye cards replace the hand and carry the original 1440 tag"): return false
	if action == "stupa_both": await photo("10-jingtu-colours")
	await click(b("JingTu_pass"))
	if not ck(accepted and decision().kind == "play" and b("JingTu_pass") == null and (hand(0) != null) == (0 in k._players[0].hand)
			and own().stupa_face == 0 and m.form == 0, "cancel restores the hand without spending the limit"): return false
	await click(_rail())
	pcm.clear_buffer()
	await click(b("JingTu_" + action))
	if not ck(accepted and own().stupa_face == 0 and m.form == 0 and table._skill_input.mode == "forced_portrait"
			and b("ConfirmAction").disabled and b("SkillCancel") == null,
			"accepted option but still awaiting target: no premature form or cancel"): return false
	var group := {1:[1,2], 2:[3,4], 3:[6,7]}
	var names: Array = group[active_form].map(func(take_at: int) -> String: return "SKILL_1441_851_%d.mp3" % take_at)
	if not ck(await _cue(names), "original choice's voice group reached audible PCM"): return false
	if action == "stupa_both": await photo("11-jingtu-damage")
	await _target(3)
	if not ck(accepted, "first portrait plus confirm resolves"): return false
	if action == "stupa_both":
		if not ck(own().stupa_face == 0 and m.form == 0 and decision().get("stage") == "restore",
				"背水 grants only after the second target resolves"): return false
		await photo("12-jingtu-heal")
		await _target(4)
		if not ck(accepted, "second portrait plus confirm resolves"): return false
	await settle()
	var public: Dictionary = k.view_for(2).players[0]
	if not ck(own().stupa_face == active_form and own().stupa_spine == rig_form
			and public.stupa_face == active_form and public.stupa_spine == rig_form,
			"self/other original form ids for " + caption): return false
	var after := await _motion(rig_form)
	if not ck(after == m and after != null and after.figure.state == original_state
			and after.backdrop.state == original_bg and after.elapsed > start_time,
			"exact same two live evaluators; no re-mount or clock reset"): return false
	if not ck(await _actual_pixels(m), "changed attachments render and continue animating"): return false
	await photo("%d-85102-skin_%d" % [active_form, rig_form])
	p.choose_motion("off")
	await settle()
	if not ck(not is_instance_valid(m) and table._layout_seats[0]._portrait.texture.resource_path.ends_with("/85102.png"),
			"85102 off uses the authored still, no fabricated #N variant"): return false
	p.choose_skin(Hero.ZERONG, "")
	await settle()
	if not ck(table._layout_seats[0]._portrait.texture.resource_path.ends_with("/85101#%d.png" % active_form),
			"original static 85101 has its exact different form id"): return false
	await photo("%d-85101-original" % active_form)
	if not ck(Replay.validate_replay(k.replay_record()).ok, "replay preserves exactly the same choices"): return false
	await end_board()
	return true


func _missing_colour() -> bool:
	Pref.live().choose_motion("off")
	if not ck(_gather(1, false), "only dealt black Ye in another real match"): return false
	await begin()
	session._timer.stop()
	await click(_rail())
	var red := b("JingTu_stupa_red") as Button
	var black := b("JingTu_stupa_black") as Button
	if not ck(red != null and red.disabled and black != null and not black.disabled and b("JingTu_stupa_both") == null,
			"empty colour remains in its original disabled slot"): return false
	var pending := int(decision().request_id)
	await click(red)
	if not ck(replies.size()==1 and decision().request_id == pending and Replay.validate_replay(k.replay_record()).ok,
			"disabled colour cannot emit; replay is valid even stopped at this choice"): return false
	await photo("13-jingtu-one-colour")
	await click(b("JingTu_pass"))
	if not ck(accepted and decision().kind=="play" and not own().get("stupa_face", 0), "cancel of one-colour row is still reversible"): return false
	await end_board()
	return true


func run() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("PC_851_FAIL time limit")
		quit(1), CONNECT_ONE_SHOT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="): capture = a.trim_prefix("--capture=")
	if not await _check("黑色业", "stupa_black", 1, 2): return
	if not await _check("红色业", "stupa_red", 2, 1): return
	if not await _check("背水", "stupa_both", 3, 3): return
	if not await _missing_colour(): return
	print("PC_ZERONG_PORTRAITS_PASS")
	quit()
