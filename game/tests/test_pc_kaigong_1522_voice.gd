extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Real 1522 activation → native-timed MP3 resolver → BattleAudio voice channel.
## No desktop, audible output/loudness measurement, or assumed server sequence.
const Audio := preload("res://presentation/battle/battle_audio.gd")
const VoiceRoutes := preload("res://appearance/pc_hero_voice.gd")
const Pref := preload("res://application/client_preferences.gd")
const Ji := preload("res://rules/pc_native_ji_trio_rules.gd")
const TAKE_FILES := ["SKILL_1522_874_1.mp3", "SKILL_1522_874_2.mp3", "SKILL_1522_874_3.mp3", "SKILL_1522_874_4.mp3"]


class ObservedAudio extends Audio:
	var takes: Array[String] = []
	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		if player == voice and stream != null:
			takes.append(stream.resource_path.get_file())
		super._play(player, stream)


func _boot() -> bool:
	var names := [3, 874, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var special := {
		0:["club", 1, "sha"], 4:["heart", 2, "tao"], 5:["heart", 3, "sha"],
		134:["diamond", 2, "shan"], 135:["spade", 3, "sha"],
	}
	var cards: Array = []
	for id: int in range(136):
		cards.append(special.get(id, ["club", id % 13 + 1, "chitu"]))
	k = K.new()
	return check(k.start_military_hero_batch(81, names[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": names, "deck": cards}, H.REVISION_B5_V1),
		"real skirmish with Ji Li Dian") and reach(0, "play")


func _view() -> Dictionary:
	var view := k.view_for(1)
	view.replay = false
	view.playing = false
	return view


func _with_commit(audio: ObservedAudio) -> bool:
	if not (_boot() and play("use", 0, 1) and reach(1, Ji.ASK, "kai_peer")):
		return false
	var before := int(_view().events.back().seq)
	if not play("sp_ji_peer", -1, 1):
		return false
	var draft: Array = _view().events.filter(func(e: Dictionary) -> bool:
		return int(e.seq) > before and int(e.get("native_spell_id", -1)) == 1522)
	if not check(draft.is_empty() and audio.takes.is_empty(), "draft targeting does not voice KaiGong"):
		return false
	var self_edit: Dictionary = decision().get("pc_kaigong", {})
	if not check(self_edit.get("stage") == "self", "native own hand exchange editor"):
		return false
	var chosen: Array[int] = [4, 5]
	if not check(submit(Ji.kaigong_self_id(chosen)).ok and decision().get("stage") == "kai_use", "actual exchange, three suits"):
		return false
	var view := _view()
	var events: Array[Dictionary] = []
	events.assign(view.events.filter(func(e: Dictionary) -> bool: return int(e.seq) > before))
	var skill := events.filter(func(e: Dictionary) -> bool: return e.kind == "skill" and e.get("native_spell_id") == 1522)
	if not check(skill.size() == 1 and not skill[0].has("native_sound_time"), "one authoritative default group event"):
		return false
	audio.present(events, view, "", true)
	var stream := audio.voice.stream as AudioStreamMP3
	print("PC_KAIGONG_1522_VOICE_TAKE ", audio.takes, " duration=", stream.get_length() if stream != null else 0.0)
	if not check(audio.takes.size() == 1 and audio.takes[0] in TAKE_FILES and stream != null
			and stream.resource_path.get_file() == audio.takes[0] and audio.voice.playing,
			"actual BattleAudio voice player selected and started one source MP3"):
		return false
	var rows := VoiceRoutes.for_event(H.key(874), skill[0])
	if not check(rows.size() == 4 and rows.map(func(row: Array) -> String: return String(row[0])) == TAKE_FILES
			and VoiceRoutes.at_moment(H.key(874), 1522, 1).is_empty()
			and VoiceRoutes.at_moment(H.key(874), 1522, 2).is_empty(), "all four native effective group0 takes, not old groups1/2"):
		return false
	for n: int in rows.size():
		var actual := VoiceRoutes.stream_for(rows, n) as AudioStreamMP3
		if not check(actual != null and actual.resource_path.get_file() == TAKE_FILES[n]
				and actual.get_length() > 0.0, "real nonempty imported clip " + String(TAKE_FILES[n])):
			return false
	audio.stop_battle()
	audio.takes.clear()
	view.replay = true
	view.playing = false
	audio.present(events, view, "", true)
	if not check(audio.takes.is_empty(), "paused replay does not emit new skill voice"):
		return false
	view.replay = false
	Pref.live().choose_audio_level("voice", 0)
	audio.present(events, view, "", true)
	if not check(audio.takes.is_empty() and not audio.voice.playing, "mute still suppresses actual playback"):
		return false
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"voice-only pin leaves physical accounting and independent replay intact")


func _run() -> void:
	if not check(DisplayServer.get_name() == "headless" and "--isolated-prefs" in OS.get_cmdline_user_args(),
			"headless with external isolated test preferences"):
		quit(2)
		return
	Pref.live().choose_audio_level("music", 0)
	Pref.live().choose_audio_level("effects", 0)
	Pref.live().choose_audio_level("voice", 100)
	var audio := ObservedAudio.new()
	audio.music = AudioStreamPlayer.new()
	audio.voice = AudioStreamPlayer.new()
	audio.add_child(audio.music)
	audio.add_child(audio.voice)
	root.add_child(audio)
	await process_frame
	var ok := _with_commit(audio)
	audio.queue_free()
	await process_frame
	print("PC_KAIGONG_1522_VOICE ", "PASS" if ok and failures == 0 else "FAIL")
	quit(int(not ok or failures != 0))
