extends SceneTree
## Test the production voice channel with timed event fixtures, not original
## server index assignment. Profile writes are forbidden outside isolation.
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Form := preload("res://appearance/pc_zhuji_voice.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Hero := preload("res://content/pc_hero_batch01.gd")
const BUFFER_SECONDS := 0.07 # Let the dummy audio mixer retire each MP3 playback.

var failures := 0

class Seen extends Audio:
	var heard: Array[String] = []
	var valid_plays := true

	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		super._play(player, stream)
		if player == voice and stream != null:
			valid_plays = valid_plays and stream is AudioStreamMP3 and voice.stream == stream 				and voice.playing and stream.get_length() > 0.0
			heard.append(stream.resource_path)


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)


func cue(spell: int, form: int, moment: int, seq := 10) -> Dictionary:
	return {"kind":"skill", "actor":0, "seq":seq, "native_spell_id":spell,
		"native_voice_form":form, "native_sound_time":moment, "skill":"sp_test_form"}


func path(leaf: String) -> String:
	return "res://assets/local/original_pc/zhuji_voice/" + leaf


func _run() -> void:
	if not "--isolated-prefs" in OS.get_cmdline_user_args():
		push_error("test_pc_zhuji_090_voice requires -- --isolated-prefs")
		quit(2)
		return
	Prefs.live().set_audio_enabled("voice", true)
	Prefs.live().choose_audio_level("voice", 100)
	Prefs.live().link_skin_voices(false)
	var audio := Seen.new()
	audio.music = AudioStreamPlayer.new()
	audio.voice = AudioStreamPlayer.new()
	audio.add_child(audio.music)
	audio.add_child(audio.voice)
	root.add_child(audio)
	var view := {"players":[{"hero":Form.HERO, "pc_huanshi_form":1}], "replay":false,
		"playing":true, "native_hero_batch":Hero.REVISION_B5_V1}
	for row: Array in [
		[1570,0,1,10,"SKILL_89001_jiezhu_1.mp3"],
		[1570,0,2,10,"SKILL_89001_jiezhu_2.mp3"],
		[1570,1,1,10,"SKILL_89001_jiezhu_3.mp3"],
		[1570,1,2,10,"SKILL_89001_jiezhu_4.mp3"],
		[1571,0,1,10,"SKILL_89001_huanshi_1.mp3"],
		[1571,0,2,10,"SKILL_89001_huanshi_2.mp3"],
		[1571,0,3,10,"SKILL_89001_huanshi_3.mp3"],
		[1572,1,1,10,"SKILL_89001_jianlv_1.mp3"],
		[1572,1,1,11,"SKILL_89001_jianlv_2.mp3"],
		[1572,1,2,10,"SKILL_89001_jianlv_3.mp3"]]:
		audio.heard.clear()
		audio.present([cue(row[0], row[1], row[2], row[3])], view, "", true)
		check(audio.heard == [path(row[4])], "wrong timed take: " + str(row, audio.heard))
		await create_timer(BUFFER_SECONDS).timeout
	var old_end := {"kind":"death", "actor":0, "seq":9, "native_voice_form":0}
	var new_end := {"kind":"death", "actor":0, "seq":11, "native_voice_form":1}
	audio.heard.clear()
	audio.present([old_end], view, "", true)
	await create_timer(BUFFER_SECONDS).timeout
	audio.present([new_end], view, "", true)
	await create_timer(BUFFER_SECONDS).timeout
	check(audio.heard == [path("dieskin_89001.mp3"), path("dieskin_89001#1.mp3")],
		"each death uses the event's own form")
	audio.heard.clear()
	audio.present([cue(1570,0,2), new_end], view, "", true)
	check(audio.heard == [path("SKILL_89001_jiezhu_2.mp3")] and audio._dx_pending.size() == 1,
		"same batch retains pre-transition skill and queues post-transition death")
	await create_timer(BUFFER_SECONDS).timeout
	audio._next_dx_voice()
	await create_timer(BUFFER_SECONDS).timeout
	check(audio.heard == [path("SKILL_89001_jiezhu_2.mp3"), path("dieskin_89001#1.mp3")],
		"one old skill and one new death in publication order")
	audio.stop_battle()
	audio.heard.clear()
	var old := cue(1570,1,1)
	old.erase("native_voice_form")
	audio.present([old], view, "", true)
	check(audio.heard == ["res://assets/local/original_pc/hero_voices/SKILL_89001_jiezhu_1.mp3"],
		"legacy event uses the old base voice path, not the final view's new form")
	await create_timer(BUFFER_SECONDS).timeout
	audio.stop_battle()
	audio.heard.clear()
	var unknown := cue(1570,1,1)
	unknown.erase("native_sound_time")
	var dubious := cue(1570,1,1)
	dubious.native_sound_time = "1"
	for negative: Dictionary in [unknown,dubious,cue(1571,1,201),cue(1572,0,1),cue(1572,1,3),cue(1570,3,1)]:
		audio.present([negative], view, "", true)
		check(audio.heard.is_empty(), "unmapped voice must be silent: " + str(negative))
	view.replay = true
	view.playing = false
	audio.present([new_end], view, "", true)
	await create_timer(BUFFER_SECONDS).timeout
	check(audio.heard.is_empty(), "replay scrub is silent")
	view.replay = false
	view.playing = true
	Prefs.live().set_audio_enabled("voice", false)
	audio.present([cue(1572,1,1), new_end], view, "", true)
	check(audio.heard.is_empty() and not audio.voice.playing, "muted voices do not play")
	check(audio.valid_plays, "expected a real AudioStreamMP3 playing on production voice player")
	audio.stop_battle()
	audio.voice.stream = null
	audio.queue_free()
	await create_timer(0.15).timeout
	if failures == 0:
		print("PC_ZHUJI_VOICE_ROUTES_PASS: 12 real AudioStreamMP3 clips, same-batch forms, legacy path, absent/201 moments, scrub/mute.")
	quit(0 if failures == 0 else 1)
