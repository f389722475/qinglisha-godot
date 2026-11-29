extends "res://tests/test_pc_wuyi_card_faces.gd"
## Real military decisions, presentation batches, GPU window and isolated voice-bus samples.
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Preferences := preload("res://application/client_preferences.gd")
const TRACKS := {"1_0":"SS_szy_sha","1_6":"SS_szy_huosha","1_7":"SS_szy_leisha","2_0":"SS_szy_shan"}
const CARD_TAKES := {"1_0":"card_1_1.mp3","1_6":"card_1_6_1.mp3","1_7":"card_1_7_1.mp3","2_0":"card_2_1.mp3"}
const CLIP := "SKILL_1673_925_"
const VOICE_BUS := &"WuYiLiveVoiceQA"
const CARD_BUS := "WuYiLiveCardQA%d"

var audio: Audio
var pcm: AudioEffectCapture
var card_pcm: Array[AudioEffectCapture] = []
var started: Array[String] = []


func begin_table() -> void:
	started.clear()
	pcm.clear_buffer()
	clear_card_pcm()
	await super.begin_table()
	audio = Audio.new()
	audio.music = AudioStreamPlayer.new()
	audio.voice = AudioStreamPlayer.new()
	audio.add_child(audio.music)
	audio.add_child(audio.voice)
	audio.voice.bus = VOICE_BUS
	root.add_child(audio)
	for i in audio._card_call_players.size():
		audio._card_call_players[i].bus = CARD_BUS % i
	table._wuyi_card_fx.effect_started.connect(func(effect: String, nature: String) -> void:
		started.append(nature if not nature.is_empty() else effect))
	host.presentation_events.connect(func(batch: Array[Dictionary], view: Dictionary) -> void:
		table.show_battle_events(batch, view.fast)
		if batch.any(func(event: Dictionary) -> bool: return Cues.is_wuyi_cast(event, view.players)):
			# Clear accumulated pre-confirm silence before the card is mixed.
			clear_card_pcm()
		audio.present(batch, view, "", true))


func end_table() -> void:
	audio.stop_battle()
	audio.queue_free()
	await super.end_table()


func hear(choices: Array[int]) -> bool:
	var names := choices.map(func(n: int) -> String: return CLIP + str(n) + ".mp3")
	for _i in 28:
		var stream := audio.voice.stream
		if stream != null and audio.voice.playing and audio.voice.get_playback_position() > 0.0 \
				and stream.resource_path.get_file() in names and pcm.get_frames_available() > 0:
			var peak := 0.0
			var samples := pcm.get_buffer(pcm.get_frames_available())
			for sample: Vector2 in samples:
				peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
			if samples.size() > 128 and peak > 0.0001:
				print("PC_WUYI_VOICE_PCM ", stream.resource_path.get_file(), " frames=", samples.size(), " peak=", peak)
				return true
		await create_timer(0.04).timeout
	return false


func hear_card(path: String) -> bool:
	for _i in 20:
		for i in audio._card_call_players.size():
			var stream := audio._card_call_players[i].stream
			var meter := card_pcm[i]
			if stream == null or stream.resource_path.get_file() != path or meter.get_frames_available() <= 128:
				continue
			var samples := meter.get_buffer(meter.get_frames_available())
			var peak := 0.0
			for sample: Vector2 in samples:
				peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
			if peak > 0.0001:
				print("PC_WUYI_INDEPENDENT_CARD_PCM ", path, " lane=", i, " frames=", samples.size(), " peak=", peak)
				return true
		await create_timer(0.035).timeout
	var actual: Array[String] = []
	for player in audio._card_call_players:
		if player.stream != null:
			actual.append(player.stream.resource_path)
	print("PC_WUYI_CARD_PCM_MISS target=", path, " actual=", actual)
	return false


func clear_card_pcm() -> void:
	for meter in card_pcm:
		meter.clear_buffer()


func take_photo(stem: String) -> Image:
	if stem.ends_with("-private"):
		check(started.is_empty() and not audio.voice.playing, "private choice produces neither authored attack FX nor skill voice")
		pcm.clear_buffer()
		clear_card_pcm()
		return await super.take_photo(stem)
	if not stem.ends_with("-public"):
		return await super.take_photo(stem)
	var fx = table._wuyi_card_fx
	for _i in 45:
		if not fx._running.is_empty(): break
		await process_frame
	var base := await super.take_photo(stem)
	var face := stem.split("-")[1]
	if not check(fx._running.size() == 1 and started.size() == 1 and fx.position == Vector2(667,375)
			and fx.scale == Vector2.ONE and String(fx._running[0].name).begins_with(TRACKS[face])
			and fx._running[0].z_index == 10 and is_equal_approx(fx._running[0].duration, 35.0 / 30.0),
			"one accepted card mounted the correct native center track for " + face): return base
	var rig = fx._running[0]
	fx.set_process(false)
	rig.hide()
	var control := await super.take_photo(stem + "-without-spine")
	rig.show()
	var a := await super.take_photo(stem + "-with-spine")
	rig.advance(0.11)
	var b := await super.take_photo(stem + "-next-pose")
	var different := changed_pixels(control, a)
	var animated := changed_pixels(a, b)
	print("PC_WUYI_CENTER_PIXELS ", face, " A/B=", different, " step=", animated)
	check(different > 1000 and animated > 500, "visible original Spine and an actual changed pose for " + face)
	check(await hear([5,6]), "confirmed card played real PCM from the native skill index-5 pool")
	check(await hear_card(CARD_TAKES[face]), "normal effective card call also has its own real PCM for " + face)
	if face == "1_0":
		Preferences.live().choose_motion("off")
		await publish()
		check(fx._running.is_empty() and started.size() == 1, "motion-off clears the actual rig; publishing the same request does not restart it")
		Preferences.live().choose_motion("full")
	else:
		fx.set_process(true)
		for _i in 22:
			if fx._running.is_empty(): break
			await create_timer(0.05).timeout
		check(fx._running.is_empty(), "native timeline completion evicts the rig")
	return base


func changed_pixels(a: Image, b: Image) -> int:
	if a == null or b == null or a.get_size() != b.get_size(): return 0
	# Center effect spans much farther than the card lane. Sample every other pixel.
	var amount := 0
	for y in range(112, 635, 2):
		for x in range(215, 1120, 2):
			if a.get_pixel(x,y) != b.get_pixel(x,y): amount += 1
	return amount


func local_op(action: String, id: int, target := -1) -> bool:
	var d := decision()
	var o := offer(action,id,target)
	if o.is_empty(): return false
	var result := host.local_choice(int(d.request_id), int(d.revision), o.id)
	host._timer.stop()
	return result


func progress_window() -> void:
	if not check(boot() and reach(0,"play"), "physical-name audio fixture enters the real play window"): return
	await begin_table()
	check(local_op("use",1,0) and await hear([1]), "first distinct physical name: live voice index 1")
	check(await hear_card("card_82_1.mp3"), "ordinary physical Wine still has a card call independent of WuYi")
	pcm.clear_buffer()
	clear_card_pcm()
	check(local_op("use",0,1) and await hear([3]), "second distinct physical name: quota voice index 3")
	check(await hear_card("card_1_1.mp3"), "ordinary physical Sha still has its original card call")
	if not (reach(1,"play") and play("use",4,0) and reach(0,"dodge")):
		await end_table()
		return
	await publish()
	pcm.clear_buffer()
	clear_card_pcm()
	check(local_op("respond",3) and await hear([2]), "third distinct physical name: range voice index 2")
	check(await hear_card("card_2_1.mp3"), "ordinary physical Dodge response still has its original card call")
	if not (reach(7,"play") and play("use",28,0) and play("pass") and reach(0,"play")):
		await end_table()
		return
	await publish()
	pcm.clear_buffer()
	check(local_op("use",2,0) and await hear([4]), "fourth distinct physical name: original voice index 4")
	check(started.is_empty() and table._wuyi_card_fx._running.is_empty(), "four physical basic records never play the skill cast's center clips")
	await end_table()


func fan_window() -> void:
	if not check(boot({3:"zhuque"}) and reach(0,"play") and play("use",3,0) and play("use",1,0),
			"real Zhuque equipped before the material-free declaration"):
		return
	await begin_table()
	if not (await click(rail()) and await click(chooser("sha"))
			and await click(table._layout_seats[1].face_hit) and await click(button("ConfirmAction"))):
		await end_table()
		return
	check(sends == 1 and accepted and decision().kind == "fan_change" and confirm_event().is_empty(),
		"normal virtual Sha was confirmed, but no public card until the real fan decision")
	for _i in 40:
		if not started.is_empty(): break
		await process_frame
	check(started == ["sha"] and await hear([5,6]),
		"the earlier committed declaration plays ordinary Sha's Spine and skill voice during fan choice")
	await take_photo("09-fan-pending-original-sha")
	if await click(button("Action_invoke")):
		var used := confirm_event()
		check(sends == 2 and accepted and used.get("nature", "") == "fire" and started == ["sha"],
			"fan legitimately changes the resulting card to fire without replaying a second center effect")
		await create_timer(0.6).timeout
		var tile := table._played.get_node_or_null("Played_%d" % int(used.get("seq",-1))) as Tile
		check(expected(illustration(tile), "1_6", 61) and started.size() == 1
			and REPLAY.validate_replay(k.replay_record(), true).ok,
			"the flash and the settled public Fire Sha independently use original subtype art")
		await take_photo("10-fan-settled-fire-no-repeat")
	await end_table()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and capture.is_absolute_path() and DisplayServer.get_name() == "Windows"
			and root.size == Vector2i(1334,750), "actual native-size Windows audio/render test"):
		quit(2)
		return
	Preferences.live().choose_motion("full")
	Preferences.live().link_skin_voices(false)
	Preferences.live().choose_audio_level("voice",100)
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, VOICE_BUS)
	pcm = AudioEffectCapture.new()
	AudioServer.add_bus_effect(index, pcm)
	var card_index := AudioServer.bus_count
	for i in Audio.MAX_CARD_CALLS:
		AudioServer.add_bus()
		AudioServer.set_bus_name(card_index + i, CARD_BUS % i)
		var meter := AudioEffectCapture.new()
		meter.buffer_length = 2.0 # Include the full card call before inspecting the settled frame.
		AudioServer.add_bus_effect(card_index + i, meter)
		card_pcm.append(meter)
	var case := 1
	for style: String in FACES:
		await presented_window(style,case)
		case += 2
	await fan_window()
	await progress_window()
	for i in range(card_pcm.size() - 1, -1, -1):
		AudioServer.remove_bus(card_index + i)
	AudioServer.remove_bus(index)
	print("PC_WUYI_LIVE_AV_PASS" if failures == 0 else "PC_WUYI_LIVE_AV_FAIL")
	quit(int(failures > 0))
