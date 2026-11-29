extends "res://tests/test_pc_wuyi_input.gd"
## Test the actual BattleAudio voice player with isolated preferences and real MP3
## resources. The headless audio driver is not a WAV/PCM or loudness acceptance.
const Cues := preload("res://presentation/public_battle_cues.gd")
const Pref := preload("res://application/client_preferences.gd")
const Audio := preload("res://presentation/battle/battle_audio.gd")


class ObservedAudio extends Audio:
	var played: Array[String] = []
	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		if player == voice and stream != null:
			played.append(stream.resource_path.get_file())
		super._play(player, stream)


var audio: ObservedAudio


func current_batch(after: int) -> Array[Dictionary]:
	var batch: Array[Dictionary] = []
	batch.assign(k.view_for(0).events.filter(func(e: Dictionary) -> bool: return int(e.seq) > after))
	return batch


func _tail() -> int:
	return int(k.view_for(0).events.back().seq)


func _audio_view() -> Dictionary:
	# MatchSession adds the replay fields that BattleAudio consumes.
	var view := k.view_for(0)
	view.replay = false
	view.playing = false
	return view


func _played_take(slots: Array, label: String) -> bool:
	var encoded := audio.voice.stream as AudioStreamMP3
	print("PC_WUYI_VOICE_TAKE ", label, " ", audio.played, " stream=",
		encoded.resource_path if encoded != null else "<none>")
	return check(audio.played.size() == 1 and audio.played[0] in slots
		and encoded != null and encoded.resource_path.get_file() == audio.played[0] and encoded.get_length() > 0.0,
		"one actual authored non-empty source MP3 is played: " + label)


func _send_and_audit_cast(action: String, card: String, nature: String, target := -1) -> bool:
	var before := _tail()
	var op := form_op(action, nature, target)
	if not check(not op.is_empty() and submit(op.id).ok, "actual commit of " + action + "/" + card + "/" + nature): return false
	var ev := current_batch(before)
	var v := _audio_view()
	var plain := ev.duplicate(true)
	var projected := Cues.wuyi_voice_cues(ev, v.players)
	var casts := ev.filter(func(e: Dictionary) -> bool: return Cues.is_wuyi_cast(e, v.players))
	var voice_cues := projected.filter(func(e: Dictionary) -> bool: return e.get("native_sound_time", -1) == 5 and e.get("native_spell_id") == 1673)
	var announced := ev.filter(func(e: Dictionary) -> bool: return not Cues.wuyi_declaration(e, v.players).is_empty())
	if not check(casts.size() == 1 and casts[0].card == card and casts[0].get("nature", "") == nature
		and announced.size() == 1 and announced[0].pc_wuyi_cast == {"effect": card, "nature": nature}
		and voice_cues.size() == 1 and voice_cues[0].seq == announced[0].seq and voice_cues[0].seq < casts[0].seq
		and projected.size() == ev.size() and ev == plain and not ev.any(func(e: Dictionary) -> bool: return e.has("native_sound_time"))
		and REPLAY.validate_replay(k.replay_record(), true).ok,
		"sound projection does not add commands, activations, or alter authoritative events"): return false
	audio.stop_battle()
	audio.played.clear()
	audio.present(ev, v, "", true)
	if not _played_take(["SKILL_1673_925_5.mp3", "SKILL_1673_925_6.mp3"], action + "/" + card + "/" + nature):
		return false
	check(audio._card_fx.stream != null, "ordinary card voice is independent of its 1673 skill voice")
	var muted_view := v.duplicate()
	muted_view.replay = true
	muted_view.playing = false
	audio.played.clear()
	audio.present(ev, muted_view, "", true)
	if not check(audio.played.is_empty(), "paused history uses no new skill voice"): return false
	var foreign: Array = v.players.duplicate(true)
	foreign[0].hero = H.key(3)
	check(Cues.is_wuyi_virtual(casts[0], foreign.size()) and not Cues.is_wuyi_cast(casts[0], foreign)
		and Cues.wuyi_voice_cues(ev, foreign) == ev, "a borrowed skill may still use a normal virtual card but not actor 925 exclusive cue")
	Pref.live().choose_audio_level("voice", 0)
	audio.present(ev, v, "", true)
	check(audio.played.is_empty(), "voice mute respects preference independently of motion")
	Pref.live().choose_audio_level("voice", 100)
	return true


func _progress_since(before: int, rank: int) -> bool:
	var ev := current_batch(before)
	var v := _audio_view()
	var expected: int = [1, 3, 2, 4][rank - 1]
	var payload := Cues.wuyi_voice_cues(ev, v.players).filter(func(e: Dictionary) -> bool:
		return e.get("native_spell_id") == 1673 and e.get("native_sound_time") == expected)
	if not check(payload.size() == 1 and payload[0].kind == "skill" and payload[0].amount == rank,
		"true first acquisition publishes expected WuYi index %d" % expected): return false
	audio.stop_battle()
	audio.played.clear()
	audio.present(ev, v, "", true)
	return _played_take(["SKILL_1673_925_%d.mp3" % expected], "first-acquisition rank=%d" % rank)


func _progress() -> bool:
	if not (boot() and reach(0, "play")): return false
	var before := _tail()
	if not (play("use", 1, 0) and _progress_since(before, 1)): return false
	before = _tail()
	if not (play("use", 0, 1) and _progress_since(before, 2) and reach(1, "play") and play("use", 4, 0)): return false
	before = _tail()
	if not (play("respond", 3) and _progress_since(before, 3) and reach(7, "play")
		and play("use", 28, 0) and play("pass") and reach(0, "play")): return false
	before = _tail()
	return play("use", 2, 0) and _progress_since(before, 4) and REPLAY.validate_replay(k.replay_record(), true).ok


func _negative_branches() -> bool:
	if not (boot({3:"sha"}) and reach(0, "play") and play("use", 0, 1) and reach(1, "play") and reach(0, "play")): return false
	var before := _tail()
	if not play("use", 3, 1): return false
	var repeated := current_batch(before)
	audio.stop_battle()
	audio.played.clear()
	audio.present(repeated, _audio_view(), "", true)
	if not check(audio.played.is_empty() and Cues.wuyi_voice_cues(repeated, k.view_for(0).players) == repeated,
		"second real use of an already recorded name is not another voice"): return false
	if not (boot({5:"juedou"}, K.NATIVE_078_CAST_RULES) and reach(0, "play") and play("use", 1, 0)
		and reach(1, "play") and play("use", 5, 0) and reach(0, "duel")): return false
	before = _tail()
	if not submit(form_op("respond", "").id).ok: return false
	var old := current_batch(before)
	audio.played.clear()
	audio.present(old, _audio_view(), "", true)
	return check(audio.played.is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"legacy pure-PLAY response Sha remains replayable without a modern cast cue")


func _fan() -> bool:
	if not (boot({3: "zhuque"}) and reach(0, "play") and play("use", 3, 0) and play("use", 1, 0)): return false
	var before := _tail()
	var cast := form_op("use", "", 1)
	if not (not cast.is_empty() and submit(cast.id).ok and decision().get("kind") == "fan_change"): return false
	var batch := current_batch(before)
	var view := _audio_view()
	var announced := batch.filter(func(e: Dictionary) -> bool: return not Cues.wuyi_declaration(e, view.players).is_empty())
	if not check(batch.all(func(e: Dictionary) -> bool: return not Cues.is_wuyi_cast(e, view.players))
		and announced.size() == 1 and announced[0].pc_wuyi_cast == {"effect": "sha", "nature": ""},
		"accepted native ordinary Sha carries its own declaration before delayed use at Zhuque"):
		return false
	audio.stop_battle()
	audio.played.clear()
	audio.present(batch, view, "", true)
	if not _played_take(["SKILL_1673_925_5.mp3", "SKILL_1673_925_6.mp3"], "fan-pending"):
		return false
	before = _tail()
	if not play("invoke"): return false
	batch = current_batch(before)
	view = _audio_view()
	audio.played.clear()
	audio.present(batch, view, "", true)
	return check(batch.any(func(e: Dictionary) -> bool: return Cues.is_wuyi_cast(e, view.players) and e.get("nature") == "fire")
		and audio.played.all(func(t: String) -> bool: return not t.begins_with("SKILL_1673_925_"))
		and REPLAY.validate_replay(k.replay_record(), true).ok,
		"later fan choice changes the actual Fire Sha, not the earlier declaration and no repeated WuYi voice")


func _previous_records(path: String) -> bool:
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not check(saved is Dictionary and saved.size() == 6, "six immutable 079 records"): return false
	for name: String in saved.keys():
		var summary := REPLAY.validate_replay(saved[name], true)
		if not check(summary.ok and summary.hash == saved[name].hash, "old " + name + " digest unchanged"):
			return false
	return true


func _fresh_session() -> bool:
	if not (boot() and reach(0, "play") and play("use", 1, 0)): return false
	var session := Session.new()
	root.add_child(session)
	session.presentation_events.connect(func(batch: Array[Dictionary], view: Dictionary) -> void:
		audio.present(batch, view, "", true))
	session._begin_live(k, M.EIGHT)
	session._timer.stop() # The fixture, not an asynchronous AI, drives this decision.
	audio.stop_battle()
	audio.played.clear()
	var op := form_op("use", "fire", 1)
	var d := decision()
	var accepted_cast := not op.is_empty() and session.local_choice(d.request_id, d.revision, op.id)
	var once := check(accepted_cast and audio.played.size() == 1, "live publish routes one and only one skill voice")
	session._publish()
	session._timer.stop()
	once = check(audio.played.size() == 1, "publishing exactly the same authoritative snapshot does not replay the skill") and once
	session.stop()
	session.queue_free()
	return once


func _run() -> void:
	if not check("--isolated-prefs" in OS.get_cmdline_user_args(), "isolated audio preferences"):
		quit(2)
		return
	Pref.live().choose_audio_level("music", 0)
	Pref.live().choose_audio_level("effects", 0)
	Pref.live().choose_audio_level("voice", 100)
	audio = ObservedAudio.new()
	audio.music = AudioStreamPlayer.new()
	audio.voice = AudioStreamPlayer.new()
	audio.add_child(audio.music)
	audio.add_child(audio.voice)
	root.add_child(audio)
	await process_frame
	var all: bool = _progress() and _negative_branches() and _fan() and _fresh_session()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--baseline=") and not _previous_records(arg.trim_prefix("--baseline=")): all = false
	for nature: String in ["", "fire", "thunder"]:
		if not (boot() and reach(0, "play") and play("use", 1, 0) and _send_and_audit_cast("use", "sha", nature, 1)):
			all = false
	if not (borrowed_start() and _send_and_audit_cast("use_sha", "sha", "thunder", 7)): all = false
	if not (boot() and reach(0, "play") and play("use", 1, 0) and reach(1, "play")
		and play("use", 4, 0) and reach(0, "dodge") and _send_and_audit_cast("respond", "shan", "")): all = false
	audio.stop_battle()
	audio.queue_free()
	await process_frame
	print("PC_WUYI_AUDIO_1673_PASS" if all and failures == 0 else "PC_WUYI_AUDIO_1673_FAIL")
	quit(int(not all or failures != 0))
