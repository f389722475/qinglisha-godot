extends "res://tests/test_pc_zerong_portraits.gd"
## Three seat-owned rigs, two overlapping authored attacks, one legal command per use.
const WeiSkin := preload("res://appearance/pc_weiyan_motion.gd")
const TaiSkin := preload("res://appearance/pc_taishici_motion.gd")
const NativeMotion := preload("res://appearance/pc_skill_spine_portrait.gd")
const CUE := [&"effect_dynamicSkin_85102", &"effect_dynamicSkin_83502"]
const PEER := 1
const THIRD := 2
var seen: Array[Array] = []
var canceled: Array[int] = []
var captures: Array[AudioEffectCapture] = []
var _first_bus := -1


func _setup_table() -> bool:
	k = Kernel.new()
	var heroes := [851, 835, 817, 9, 10, 4, 7, 11].map(func(id: int) -> String: return Roster.key(id))
	var deck := []
	for id in 150:
		deck.append(["heart", 7, "sha"] if id in [0, 4] else ["club", 8, "tao"])
	return k.start_military_hero_batch(85166, heroes[0], Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck,
	}, Roster.REVISION_B5_V1) and _play()


func _next_player() -> bool:
	for _i in 70:
		var d := decision()
		if d.get("kind") == "play" and int(d.actor) == PEER:
			return not option("use", 4, 0).is_empty()
		if d.is_empty(): return false
		var op := option("end" if d.kind == "play" else "pass")
		if int(d.actor) == PEER and d.get("stage", "") == "hao_offer":
			# A pass is a true mission failure; pay one HP to exercise the
			# unchanged 83502 rather than replacing it with its failed rig.
			for pay: Dictionary in d.options:
				if pay.action == "hao_pay" and int(pay.get("amount", 0)) == 1:
					op = pay
					break
		if op.is_empty(): op = AI.pick(k.view_for(int(d.actor)))
		if not submit(op): return false
	return false


func _rigs() -> Array[NativeMotion]:
	var out: Array[NativeMotion] = []
	for i in range(3):
		out.append(table._layout_seats[i]._form_motion as NativeMotion)
	return out


func _primed(rigs: Array[NativeMotion]) -> bool:
	return rigs.all(func(m: NativeMotion) -> bool:
		return is_instance_valid(m) and m.is_visible_in_tree() and m.elapsed > 0.18)


func _draws_world(m: NativeMotion) -> bool:
	return m._attack != null and m._attack.visible and m._attack._layers.any(func(layer: Node2D) -> bool:
		return layer.is_visible_in_tree() and not layer.idx.is_empty() and layer.atlas != null)


func _both_pcm() -> bool:
	var heard := [false, false]
	for _i in range(60):
		for seat in range(2):
			for sample in captures[seat].get_buffer(captures[seat].get_frames_available()):
				if sample.length_squared() > 0.00000002:
					heard[seat] = true
					break
		if heard[0] and heard[1]: return true
		await process_frame
	return false


func run() -> void:
	create_timer(40).timeout.connect(func() -> void: ck(false, "concurrent fixture timed out"))
	var args := OS.get_cmdline_user_args()
	if not ck("--isolated-prefs" in args and DisplayServer.get_name() == "Windows", "isolated Windows run"): return
	for arg: String in args:
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	DisplayServer.window_set_size(Vector2i(1334, 750))
	Engine.max_fps = 60
	await settle()
	if not ck(root.size == Vector2i(1334, 750), "exact 1334x750"): return
	var prefs := Pref.live()
	prefs.choose_skin(Hero.ZERONG, Motion.SKIN)
	prefs.choose_skin(Hero.WEIYAN, WeiSkin.SKIN)
	prefs.choose_skin(Hero.TAISHICI, TaiSkin.SKIN)
	prefs.choose_motion("full")
	if not ck(_setup_table(), "actual military8 deals two deterministic Sha"): return
	await begin()
	session._timer.stop()
	_first_bus = AudioServer.bus_count
	for i in range(2):
		AudioServer.add_bus()
		AudioServer.set_bus_name(_first_bus + i, "PCMultiSkinQA%d" % i)
		var meter := AudioEffectCapture.new()
		captures.append(meter)
		AudioServer.add_bus_effect(_first_bus + i, meter)
	table.source_dynamic_skin_cue.connect(func(cue: StringName, seat: int) -> void:
		seen.append([seat, cue])
		audio.play_dynamic_skin_effect(cue, seat)
		var channel := audio.dynamic_skin_channel(seat)
		if channel != null and seat < captures.size():
			channel.bus = AudioServer.get_bus_name(_first_bus + seat))
	table.source_dynamic_skin_canceled.connect(func(seat: int) -> void:
		canceled.append(seat)
		audio.stop_dynamic_skin_effect(seat))

	var rigs: Array[NativeMotion] = []
	for _i in 240:
		rigs = _rigs()
		if _primed(rigs): break
		await process_frame
	if not ck(_primed(rigs) and seen.is_empty(), "three seats animate independently before any committed card"): return
	if not ck(rigs[0].surface != rigs[1].surface and rigs[1].surface != rigs[THIRD].surface,
			"three distinct clipped surfaces, no remounting on active-seat changes"): return
	if not ck(await _actual_pixels(rigs[0]) and await _actual_pixels(rigs[PEER]) and await _actual_pixels(rigs[THIRD]),
			"each actual GPU portrait changes pixels while all three remain mounted"): return
	var layer: Control = table._skin_attack_world
	var clip_order := layer.get_children()
	if not ck(clip_order.size() == 3 and rigs.all(func(m: NativeMotion) -> bool:
		return m._attack == null and m._attack_clip in clip_order),
			"each face allocates its own world clip before any attack"): return
	await photo("three-native-portraits")

	await click(hand(0))
	await click(table._layout_seats[PEER].face_hit)
	if not ck(seen.is_empty(), "target pick does not announce a rig attack"): return
	await click(b("ConfirmAction"))
	session._timer.stop()
	if not ck(accepted and rigs[0]._attack_active and not rigs[PEER]._attack_active,
			"local pointer commit attacks without stopping peer idle"): return
	if not ck(_next_player() and int(decision().actor) == PEER, "legal pass/end reaches actual peer play"): return
	session._publish()
	session._timer.stop()
	if not ck(submit(option("use", 4, 0)), "commit peer physical Sha during remaining local animation"): return
	session._publish()
	session._timer.stop()
	if not ck(_rigs() == rigs and rigs[0]._attack_active and rigs[PEER]._attack_active and seen == [[0,CUE[0]],[PEER,CUE[1]]],
			"same instance per seat: overlapping authored attack tracks and ordered seat cues"): return
	if not ck(_draws_world(rigs[0]) and _draws_world(rigs[PEER]) and rigs[THIRD].is_visible_in_tree(),
			"both textured attack rigs live while third portrait keeps animating"): return
	if not ck(rigs[0]._attack.get_parent() == rigs[0]._attack_clip
			and rigs[PEER]._attack.get_parent() == rigs[PEER]._attack_clip and layer.get_children() == clip_order
			and layer.z_index > table._played.z_index + table._played.TRAVEL_Z
			and layer.z_index > table._prompt.z_index and layer.z_index < table._help.z_index,
			"authored attack pane above flying cards and prompt, below outer popup"): return
	if not ck(await _both_pcm(), "separate effect buses both carry nonzero samples"): return
	await photo("overlapping-attacks")

	var own_channel := audio.dynamic_skin_channel(0)
	var peer_channel := audio.dynamic_skin_channel(PEER)
	if not ck(is_instance_valid(own_channel) and is_instance_valid(peer_channel) and own_channel != peer_channel
			and own_channel.playing and peer_channel.playing, "two battle-effect players overlap on the same render timeline"): return
	prefs.choose_skin(Hero.WEIYAN, "83501")
	if not ck(not peer_channel.playing and own_channel.playing and rigs[0]._attack_active
			and is_instance_valid(rigs[THIRD]) and canceled.has(PEER) and not canceled.has(0),
			"switching peer to static cancels that rig/cue only"): return
	table.set_settings_open(true)
	if not ck(not own_channel.playing and not peer_channel.playing and canceled.has(-1)
			and _rigs().all(func(m: NativeMotion) -> bool: return not is_instance_valid(m)),
			"match-wide settings suspension clears all actors' active cues and views"): return
	await end_board()
	for i in range(2): AudioServer.remove_bus(_first_bus - 1)
	print("PC_MULTI_DYNAMIC_SEATS_PASS")
	quit()
