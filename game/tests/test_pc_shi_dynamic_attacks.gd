extends "res://tests/test_pc_shi_taishici.gd"
## Windows 1334×750, native input → committed rule action → world Spine and effect PCM.
## Run with --isolated-prefs; --hero=817 or --hero=835 narrows an investigation.
const BaseMotion := preload("res://appearance/pc_skill_spine_portrait.gd")
const WeiMotion := preload("res://appearance/pc_weiyan_motion.gd")
const EFFECT_BUS := &"PCShiDynamicEffectQA"
const TAI_ENTRY := 8.0
const WEI_ENTRY := 7.0
const TAI_ATTACK := [2.0, 50.0 / 30.0, 43.0 / 30.0, 50.0 / 30.0, 47.0 / 30.0]
const WEI_ATTACK := [50.0 / 30.0, 52.0 / 30.0, 51.0 / 30.0]
var _effect_pcm: AudioEffectCapture
var _authored_cues: Array[StringName] = []
var _events: Array[Dictionary] = []


func ck(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else:
		push_error("PC_SHI_DYNAMIC_ATTACKS_FAIL " + note + " :: " + str(decision().get("stage", decision().get("kind", ""))))
		quit(1)
	return ok


func run() -> void:
	create_timer(115).timeout.connect(func() -> void: ck(false, "attack fixtures timed out"))
	var args := OS.get_cmdline_user_args()
	if not ck("--isolated-prefs" in args and DisplayServer.get_name() == "Windows",
			"Windows test with isolated preferences"): return
	var hero := ""
	for arg: String in args:
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
		if arg.begins_with("--hero="): hero = arg.trim_prefix("--hero=")
	if not ck(hero in ["", "817", "835"], "known fixture selection"): return
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	DisplayServer.window_set_size(Vector2i(1334, 750))
	Engine.max_fps = 60
	await settle()
	if not ck(root.size == Vector2i(1334, 750), "actual 1334×750 viewport"): return
	Prefs.live().choose_motion("full")
	Prefs.live().choose_skin_attack_shake(true)
	var effect_bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(effect_bus, EFFECT_BUS)
	_effect_pcm = AudioEffectCapture.new()
	AudioServer.add_bus_effect(effect_bus, _effect_pcm)
	if hero != "817":
		for form in 3:
			if not await _wei_attack(form): return
	if hero != "835":
		for form in 5:
			if not await _tai_attack(form): return
	if hero != "817":
		Prefs.live().choose_skin_attack_shake(false)
		if not await _wei_attack(0, "-shake-off"): return
	AudioServer.remove_bus(effect_bus)
	print("PC_SHI_DYNAMIC_ATTACKS_PASS ", "all eight forms" if hero.is_empty() else hero)
	quit()


func _begin_motion_board() -> void:
	await begin()
	session._timer.stop()
	_authored_cues.clear()
	_events.clear()
	_effect_pcm.clear_buffer()
	table.source_dynamic_skin_cue.connect(func(cue: StringName, actor: int) -> void:
		_authored_cues.append(cue)
		audio.play_dynamic_skin_effect(cue, actor)
		if audio.dynamic_skin_channel(0) != null:
			audio.dynamic_skin_channel(0).bus = EFFECT_BUS)
	table.source_dynamic_skin_canceled.connect(audio.stop_dynamic_skin_effect)
	session.presentation_events.connect(func(events: Array[Dictionary], _view: Dictionary) -> void:
		_events.append_array(events))


func _find_motion(form: int) -> BaseMotion:
	for _i in 100:
		var motion: BaseMotion = table._layout_seats[0]._form_motion
		if is_instance_valid(motion) and motion.form == form and motion.is_visible_in_tree():
			return motion
		await process_frame
	return null


func _entry(motion: BaseMotion, seconds: float, label: String) -> bool:
	return ck(is_instance_valid(motion) and motion.figure_track == "ChuChang" and
			is_equal_approx(motion.figure.duration, seconds) and motion.backdrop.duration > 0.0 and
			motion._attack == null and _authored_cues.is_empty(), label + " initial body entry, independent backdrop, no attack cue")


func _cue_pcm(cue: StringName) -> bool:
	for _i in 45:
		var player := audio.dynamic_skin_channel(0)
		if player != null and player.playing and player.stream.resource_path.get_file() == String(cue) + ".mp3":
			for sample: Vector2 in _effect_pcm.get_buffer(_effect_pcm.get_frames_available()):
				if sample.length_squared() > 0.00000002:
					print("PCM ", player.stream.resource_path)
					return true
		await process_frame
	return false


func _commit_and_watch(motion: BaseMotion, label: String, duration: float, card: int, target: int,
		should_shake: bool, capture_tag := "") -> bool:
	var before := _authored_cues.size()
	var cue := StringName("effect_dynamicSkin_" + label)
	var resting_position := table.position
	_events.clear()
	_effect_pcm.clear_buffer()
	if not ck(not option("use", card, target).is_empty(), label + " actual Sha target is legal"): return false
	await click(hand(card))
	await click(table._layout_seats[target].face_hit)
	if not ck(not motion._attack_active and _authored_cues.size() == before,
			label + " selection alone plays no attack or sound"): return false
	await click(b("ConfirmAction"))
	var used := _events.any(func(e: Dictionary) -> bool:
		return (e.kind == "use" and e.get("card") == "sha" and not e.get("virtual", false)
			and int(e.get("actor", -1)) == 0 and int(e.get("target", -1)) == target))
	if not ck(accepted and used and motion._attack_active and motion._attack.is_visible_in_tree()
			and not motion.figure.visible and motion.figure_track == "DaiJi" and
			is_equal_approx(motion._attack.duration, duration), label + " real Sha starts authored world track and resets body to idle"): return false
	if not ck(_authored_cues.size() == before + 1 and _authored_cues.back() == cue and await _cue_pcm(cue),
			label + " exact authored effect reaches isolated PCM once"): return false
	await create_timer(0.25).timeout
	if not ck(motion._attack_active and motion._attack._layers.any(func(r: Node2D) -> bool:
			return r.is_visible_in_tree() and r.atlas != null and not r.idx.is_empty()),
			label + " world renderer has visible authored textured triangles"): return false
	await photo(label + capture_tag + "-attack")
	var returned := false
	var covered := false
	var shook := false
	var moved := false
	for _i in 200:
		if not motion._attack_active: break
		returned = returned or motion._attack_return != null
		covered = covered or (not motion._attack.visible and motion.figure.visible)
		shook = shook or table._skin_screen_shake.active()
		moved = moved or not table.position.is_equal_approx(resting_position)
		await process_frame
	if not ck(returned and covered and not motion._attack_active and not motion._attack.visible
			and motion.figure.visible and motion.figure_track == "DaiJi" and _authored_cues.size() == before + 1,
			label + " authored cover and return execute before completion, no duplicate cue"): return false
	return ck(shook == should_shake and moved == should_shake, label + capture_tag +
			(" actual authored screen shake" if should_shake else " screen stays still"))


func _skip_to_play() -> bool:
	# Advance only real post-damage prompts; the initial attacks still use actual UI input.
	for _i in 14:
		if decision().get("kind") == "play":
			return int(decision().actor) == 0
		var skip := option("pass")
		if not submit(skip): return false
		session._publish()
		await settle()
	return false


func _wei_attack(form: int, capture_tag := "") -> bool:
	Prefs.live().choose_skin(Faces.WEIYAN, WeiMotion.SKIN)
	if not ck(fixture(5, 1 if form == 1 else 4), "835 real military-eight mission fixture"): return false
	await _begin_motion_board()
	var initial := await _find_motion(0)
	if not _entry(initial, WEI_ENTRY, "83502"): return false
	var card := 0
	var target := 1
	if form == 1:
		await click(hand(1))
		await click(b("HaoConfirm"))
		for _i in 3: await click(b("IncreaseHp"))
		await click(b("HaoConfirm"))
		table._weiyan_fx.stop()
		if not ck(accepted and take("use", 0, 1) and decision().get("kind") == "rescue"
				and await _skip_to_play() and own().zhongao.status == "success",
				"835 credited Sha kill really enters mission success"): return false
		card = 32
		target = 7
	else:
		await click(b("HaoCancel"))
		if form == 0:
			await click(b("IncreaseHp"))
			await click(b("HaoConfirm"))
			if not ck(initial.figure_track == "TeShu" and is_equal_approx(initial.figure.duration, 4.0)
					and initial._attack == null and _authored_cues.is_empty(),
					"835 authored body TeShu follows a real 壮誓 notice, not an attack"): return false
		else:
			await click(b("HaoCancel"))
	if not ck(accepted and own().zhongao.status == ["pending", "success", "failed"][form],
			"835 actual mission state " + ["pending", "success", "failed"][form]): return false
	table._weiyan_fx.stop()
	var motion := await _find_motion(form)
	var label := "83502" + ("#%d" % form if form > 0 else "")
	if not ck(is_instance_valid(motion) and _still(label + ".png"), label + " mounts the matching live form and static fallback"): return false
	if form > 0 and not ck(not is_instance_valid(initial), "835 replacement removes old portrait evaluator"):
		return false
	if not await _commit_and_watch(motion, label, WEI_ATTACK[form], card, target,
			Prefs.live().skin_attack_shake, capture_tag): return false
	await end_board()
	return true


func _tai_attack(form: int) -> bool:
	Prefs.live().choose_skin(HERO, Motion.SKIN)
	if not ck(_fixture(5), "817 real military-eight 振锋 fixture"): return false
	await _begin_motion_board()
	var initial := await _find_motion(0)
	if not _entry(initial, TAI_ENTRY, "81702"): return false
	if form > 0:
		# The exact real selections are the same mapping independently covered in test_pc_shi_taishici.
		var han: int = [0, 0, 2, 1, 3][form]
		var lie: int = [0, 2, 0, 3, 1][form]
		await click(_rail())
		await click(b("ZhenFengStart_Modify"))
		if han > 0: await click(b("ZhenFeng_0_%d" % (han - 1)))
		if lie > 0: await click(b("ZhenFeng_1_%d" % (lie - 1)))
		await click(b("ZhenFengConfirm"))
		if not ck(accepted and int(own().zhenfeng.form) == form and _authored_cues.is_empty(),
				"817 actual 振锋 selects form %d without playing a GongJi cue" % form): return false
		table._taishici_fx.stop()
	var motion := await _find_motion(form)
	var label := "81702" + ("#%d" % form if form > 0 else "")
	if not ck(is_instance_valid(motion) and _still(label + ".png"), label + " mounts the matching live form and static fallback"): return false
	if form > 0 and not ck(not is_instance_valid(initial), "817 replacement removes old portrait evaluator"):
		return false
	if not await _commit_and_watch(motion, label, TAI_ATTACK[form], 0, 1, form == 1): return false
	await end_board()
	return true
