extends SceneTree
## Render/audio contract for the published 1009 mission, using the real Windows
## seat widget and captured PCM. Rule transitions are tested separately.

const Seat := preload("res://presentation/original_pc/table/seat.tscn")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Hero := preload("res://content/pc_hero_batch01.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Backdrop := preload("res://assets/local/original_pc/board_surface/table_19_1.jpg")
const BUS := &"PoWeiMissionCapture"

class ObservedAudio extends Audio:
	var starts := 0

	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		super._play(player, stream)
		if player == _powei_voice and stream is AudioStreamMP3 and player.playing:
			starts += 1

var out := ""
var seat
var audio: ObservedAudio
var meter: AudioEffectCapture


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and out.is_absolute_path() and DisplayServer.get_name() == "Windows"
			and root.size == Vector2i(1334, 750), "isolated native-size Windows window and output"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	Prefs.live().set_audio_enabled("voice", true)
	Prefs.live().choose_audio_level("voice", 100)
	Prefs.live().link_skin_voices(true)
	var bg := TextureRect.new()
	bg.texture = Backdrop
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = Vector2(root.size)
	root.add_child(bg)
	seat = Seat.instantiate()
	seat.position = Vector2(545, 216)
	root.add_child(seat)
	seat.show()
	meter = AudioEffectCapture.new()
	meter.buffer_length = 5.0
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, BUS)
	AudioServer.add_bus_effect(index, meter)
	audio = ObservedAudio.new()
	audio.voice = AudioStreamPlayer.new()
	audio.music = AudioStreamPlayer.new()
	audio.add_child(audio.voice)
	audio.add_child(audio.music)
	root.add_child(audio)
	audio._powei_voice.bus = BUS
	var ok := await verify_success()
	if ok: ok = await verify_failure()
	audio.stop_battle()
	print("PC_POWEI_100_AV_" + ("PASS" if ok else "FAIL"))
	quit(int(not ok))


func pack(outcome: int, replay := false) -> Dictionary:
	var player := {"seat": 0, "hero": "pc_hero_221", "alive": true, "role": "zhu", "hp": 4, "max_hp": 4,
		"hand_count": 4, "weapon": {}, "armor": {}, "profile": Hero.profile("pc_hero_221")}
	if outcome > 0: player.powei_mission = outcome
	return {"players": [player], "replay": replay, "playing": true}


func publish(state: Dictionary, fresh: Array[Dictionary]) -> void:
	seat.show_player(state.players[0], false, false, false, true, "")
	audio.sync_hit_transport(state)
	for ev in fresh:
		if not state.replay and ev.kind == "mission" and ev.get("skill") == "shen_powei" and ev.get("success") == false:
			seat.play_powei_failure(int(ev.seq))
	audio.present(fresh, state, "", true)


func event(done: bool, seq: int) -> Dictionary:
	return {"kind": "mission", "seq": seq, "actor": 0, "skill": "shen_powei", "success": done}


func verify_success() -> bool:
	publish(pack(1), [event(true, 1)])

	if not check(not audio._powei_voice.playing and seat._powei_sign.is_visible_in_tree(),
			"settled sync restores a persistent badge silently even with historical event"): return false
	publish(pack(0), [])
	if not check(not seat._powei_sign.visible, "pending mission hides the outcome sign"):
		return false
	meter.clear_buffer()
	publish(pack(1), [event(true, 2)])
	var badge: Sprite2D = seat._powei_sign
	var cross := badge.get_node("Used") as Sprite2D
	if not check(badge.texture.resource_path.ends_with("state_1009.png") and badge.position == Vector2(132.0, 45.0)
			and badge.texture.get_size() == Vector2(55,34) and badge.visible and not cross.visible
			and not badge.material.get_shader_parameter("defeated") and seat._powei_failure == null,
			"55x34 original success sign positioned on 175x233 portrait; no invented success cut-in"):
		return false
	await photo("01-powei-success")
	if not await hear("SKILL_842_221_1.mp3", 1, "01-powei-success"):
		return false
	publish(pack(1), [event(true, 2), event(true, 3)])
	if not check(audio.starts == 1, "duplicate sequence and repeated already-settled success do not restart voice"):
		return false
	publish(pack(1, true), [event(true, 4)])
	return check(audio.starts == 1 and not audio._powei_voice.playing and badge.visible,
		"replay retains the public success badge without replaying cue")


func verify_failure() -> bool:
	seat.show_empty()
	audio.stop_battle()
	publish(pack(2), [event(false, 5)])
	if not check(seat._powei_failure == null and audio.starts == 1 and seat._powei_sign.get_node("Used").visible,
			"settled failure sync restores its gray/crossed badge but not animation or sound"):
		return false
	publish(pack(0), [])
	meter.clear_buffer()
	publish(pack(2), [event(false, 6)])
	publish(pack(2), [event(false, 6), event(false, 7)])
	var shot = seat._powei_failure
	if not check(shot != null and shot.name == "SourcePoWeiFailure" and shot.position == Vector2(87.5, 116.5)
			and audio.starts == 2, "fresh failure creates exactly one sound and a portrait-local rig"):
		return false
	for _i in 45:
		if not is_instance_valid(shot) or is_instance_valid(shot._rig): break
		await process_frame
	if not check(is_instance_valid(shot) and is_instance_valid(shot._rig) and shot._rig.state != null
			and is_equal_approx(shot._rig.duration, 1.5), "live original 3.6.38 track is present for 1.5 seconds"):
		return false
	shot.set_process(false)
	var rig = shot._rig
	var poses: Array[Array] = []
	rig.pose_sampled.connect(func(packet: Array, paged: bool) -> void:
		if paged: poses.append(packet))
	shot.hide()
	var before := await photo("02-powei-failure-badge")
	shot.show()
	rig.advance(0.18)
	var on := await photo("03-powei-failure-title")
	rig.advance(0.61)
	var later := await photo("04-powei-failure-changing-pose")
	if not check(poses.size() == 2 and title_spans(poses[0]).size() == 2 and title_spans(poses[1]).size() == 2, "both native title slots render the substituted external page"):
		return false
	var initial := title_spans(poses[0])
	var after := title_spans(poses[1])
	if not check(absf(initial[0].y - 174.0) < 2.0 and absf(initial[1].x - 73.0) < 2.0
			and after[1].y > initial[1].y + 8.0 and diff(before, on) > 1500 and diff(on, later) > 900,
			"retail portrait/title geometry, second bone scaling and changing rendered pixels"):
		return false
	if not await hear("SKILL_842_221_2.mp3", 2, "02-powei-failure"):
		return false
	shot.set_process(true)
	await create_timer(1.6).timeout
	publish(pack(2), [event(false, 8)])
	return check(not is_instance_valid(shot) and not is_instance_valid(seat._powei_failure) and audio.starts == 2,
		"authored Spine completes, frees, and is not replayed by a duplicate result")


func title_spans(packet: Array) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for i in int(packet[0]):
		var k := 1 + 6 * i
		if packet[k+1] != 1: continue
		var verts: PackedVector2Array = packet[k+3]
		for j in range(0, verts.size(), 4):
			if j + 3 >= verts.size(): return []
			var bounds := Rect2(verts[j], Vector2.ZERO)
			for a in range(j+1, j+4): bounds = bounds.expand(verts[a])
			found.append(bounds.size)
	return found


func photo(stem: String) -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.get_size() == Vector2i(1334,750)
			and img.save_png(out.path_join(stem + ".png")) == OK, "rendered native viewport " + stem)
	return img


func diff(a: Image, b: Image) -> int:
	if a == null or b == null: return 0
	var hits := 0
	for y in range(216, 500):
		for x in range(530, 780):
			if absf(a.get_pixel(x,y).r - b.get_pixel(x,y).r) > 0.04: hits += 1
	return hits


func hear(filename: String, count: int, stem: String) -> bool:
	var stream := audio._powei_voice.stream as AudioStreamMP3
	if stream == null or stream.resource_path.get_file() != filename:
		return check(false, "exact pinned original voice take " + filename)
	var length := stream.get_length()
	await create_timer(minf(length + 0.05, 4.7)).timeout
	var frames := meter.get_frames_available()
	var samples := meter.get_buffer(frames)
	var packed := PackedByteArray()
	packed.resize(samples.size() * 4)
	var peak := 0.0
	for j in samples.size():
		var v := samples[j]
		peak = maxf(peak, maxf(absf(v.x), absf(v.y)))
		packed.encode_s16(j*4, roundi(clampf(v.x,-1.0,1.0) * 32767.0))
		packed.encode_s16(j*4+2, roundi(clampf(v.y,-1.0,1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.stereo = true
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(AudioServer.get_mix_rate())
	wav.data = packed
	print("PC_POWEI_PCM ", filename, " frames=", samples.size(), " peak=", peak, " rate=", wav.mix_rate)
	return check(frames > 256 and peak > 0.001 and audio.starts == count and wav.save_to_wav(out.path_join(stem + ".wav")) == OK,
		"recorded non-silent PCM from exact original mission line")


func check(ok: bool, description: String) -> bool:
	if ok: print("PASS ", description)
	else: push_error("PC_POWEI 100 AV: " + description)
	return ok
