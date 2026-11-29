extends "res://tests/test_pc_shi_zhouyu.gd"
## 914 production DemoMatch: real view/event signals, rendered Spine, audio buses.

const Demo := preload("res://presentation/original_pc/front/demo_match.tscn")
const PCFx := preload("res://presentation/original_pc/table/shi_zhouyu_fx.gd")
const Media := preload("res://appearance/local_resources.gd")

var host: Control
var score: AudioEffectCapture
var sound: AudioEffectCapture
var entry_count := 0
var music_bus := -1
var sound_bus := -1


func _capture_bus(label: String) -> int:
	var at := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(at, label)
	return at


func _start_host(fast_mode := false) -> void:
	entry_count = 0
	score.clear_buffer()
	sound.clear_buffer()
	host = Demo.instantiate()
	root.add_child(host)
	host._rule_mode = Army.EIGHT
	host._new_table()
	game = host._session
	table = host._table
	audio = host._battle_audio
	audio.music.bus = &"ZhouScoreQA"
	audio.child_entered_tree.connect(func(child: Node) -> void:
		if child.name == &"ShiZhouYuEntryCue":
			(child as AudioStreamPlayer).bus = &"ZhouEffectQA")
	table.source_shi_zhouyu_entry.connect(func() -> void: entry_count += 1)
	if fast_mode:
		game.set_fast(true)
	game._begin_live(k, Army.EIGHT)
	game._timer.stop()
	await settle()


func _close_host() -> void:
	game.stop()
	host.queue_free()
	await settle()


func _clip(name: StringName, amount := 0.32, track := "") -> Dictionary:
	var expiry := Time.get_ticks_msec() + 3300
	while Time.get_ticks_msec() < expiry:
		for cue: Dictionary in table._zhou_fx._running:
			if cue.clip == name and (track.is_empty() or cue.track == track) and cue.elapsed >= amount and cue.rig._layers.any(
					func(n: Node2D) -> bool: return n.visible and not n.idx.is_empty()):
				return cue
		await process_frame
	return {}


func _track(index: int) -> bool:
	var ref := Media.get_local(PCFx.AUDIO + "Bgm_XiongZi_%d.mp3" % index) as AudioStreamMP3
	var track := audio.music.stream as AudioStreamMP3
	return ref != null and track != null and track.loop and track.data == ref.data \
		and audio._zhou_track == index and audio.music.playing and not audio.music.stream_paused


func _pcm(capture_bus: AudioEffectCapture) -> bool:
	var expiry := Time.get_ticks_msec() + 1300
	while Time.get_ticks_msec() < expiry:
		for sample in capture_bus.get_buffer(capture_bus.get_frames_available()):
			if sample.length_squared() > 0.00000002:
				return true
		await process_frame
	return false


func _photo_media(stem: String) -> bool:
	await RenderingServer.frame_post_draw
	return ck(root.get_texture().get_image().save_png(capture.path_join(stem + ".png")) == OK, stem)


func run() -> void:
	create_timer(55).timeout.connect(func() -> void: ck(false, "914 media test exceeded timeout"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750)
			and capture.is_absolute_path(), "914 media in production Windows DemoMatch"): return
	music_bus = _capture_bus("ZhouScoreQA")
	sound_bus = _capture_bus("ZhouEffectQA")
	score = AudioEffectCapture.new()
	sound = AudioEffectCapture.new()
	AudioServer.add_bus_effect(music_bus, score)
	AudioServer.add_bus_effect(sound_bus, sound)
	for branch in [0, 1, 2]:
		if not await branch_window(branch): return
	if not ck(fixture(0) and advance(0, ASK, "xiong_branch"), "fast-mode fixture"): return
	await _start_host(true)
	await create_timer(0.8).timeout
	if not ck(entry_count == 0 and table._zhou_fx._running.is_empty() and _track(0),
			"fast mode suppresses motion/entry cue, not the real background music"): return
	await _close_host()
	AudioServer.remove_bus(sound_bus)
	AudioServer.remove_bus(music_bus)
	print("PC_SHI_ZHOUYU_914_MEDIA_PASS")
	quit()


func branch_window(branch: int) -> bool:
	if not ck(fixture(0) and advance(0, ASK, "xiong_branch"), "prepare authentic 1646 choice"): return false
	await _start_host()
	var entry := await _clip(&"entry", 0.56)
	if not ck(not entry.is_empty() and entry_count == 1 and entry.rig._pages.size() == 4
			and entry.rig.position.is_equal_approx(table.size * 0.5)
			and entry.rig.duration > 1.8 and audio._zhou_entry.stream.resource_path.ends_with("/effect_ShiZhouYu.mp3"),
			"entry 54 at screen center, with four actual atlas pages and its source cue"): return false
	if branch == 0 and not await _photo_media("01-entry"): return false
	if not ck(_track(0) and await _pcm(score) and await _pcm(sound), "score 4 and entry SFX produce separate PCM"): return false
	var original := audio.music.stream
	score.clear_buffer()
	await press(b("XiongZi_%d" % branch if branch else "XiongZiCancel"))
	game._timer.stop()
	if not ck(int(k.view_for(0).players[0].get("xiongzi_branch", 0)) == branch, "real 1646 control commits only its intended branch"): return false
	if branch == 0:
		await create_timer(0.36).timeout
		if not ck(_track(0) and audio.music.stream == original and not table._zhou_fx._running.any(
				func(c: Dictionary) -> bool: return c.clip in [&"water",&"fire"]),
				"cancel neither replaces music nor starts a water/fire animation"): return false
	else:
		var kind := &"water" if branch == 1 else &"fire"
		var cut := await _clip(kind, 0.83)
		if not ck(not cut.is_empty() and cut.rig._pages.size() == (9 if branch == 1 else 12)
				and cut.rig.position.is_equal_approx(table.size * 0.5) and cut.track == "play"
				and _track(branch) and await _pcm(score),
				"animation 53 selects the corresponding full-frame rig and score"): return false
		if not await _photo_media("02-" + String(kind)): return false
		if not await localized_cast(branch): return false
		if branch == 1 and not await fentao_track():
			return false
		# Pause presentation in the real table and open again, without replaying any cue.
		table.set_settings_open(true)
		await settle()
		if not ck(table._zhou_fx._running.is_empty(), "opening settings stops current native motion"): return false
		table.set_settings_open(false)
		if not ck(_track(branch) and entry_count == 1 and table._zhou_fx._running.is_empty(),
				"layout/settings refresh neither replays the intro nor restarts the score"): return false
		# Paused replay view must keep the selected score silent until resumed.
		var replay := game.current_view().duplicate()
		replay.replay = true
		replay.replay_index = 1
		replay.replay_size = 2
		replay.playing = false
		host._session_changed(replay)
		if not ck(audio.music.stream_paused, "paused replay silences even a selected score"): return false
		replay.playing = true
		host._session_changed(replay)
		if not ck(_track(branch), "replay resume uses the exact branch recording"): return false
		host._toggle_sound()
		if not ck(not audio.music.playing, "room mute stops the score"): return false
		host._toggle_sound()
		if not ck(_track(branch), "room unmute resumes the selected score, not generic music"): return false
	await _close_host()
	return true


func localized_cast(branch: int) -> bool:
	if branch == 1:
		if not ck(decision().get("stage") == "chi_peer", "water branch offers 1643 after the new cards"): return false
		var card: int = int(k.view_for(0).hand[0].id)
		await press(hand(card))
		await press(peer(1))
		await press(b("ConfirmAction"))
	else:
		if not ck(advance(0,"play") and use_card("sha",0,1) and decision().get("stage") == "yan_peer"
				and apply(op("yan_reveal",1)), "legal fire-branch cast of 1644"): return false
		game._publish()
	await settle()
	game._timer.stop()
	var tint := &"blue" if branch == 1 else &"red"
	var cue := await _clip(tint, 0.40)
	if not ck(not cue.is_empty() and cue.seat == 0 and cue.track == ("play1" if branch == 1 else "play3")
			and cue.rig._pages.size() == 1 and cue.rig.position.is_equal_approx(table._seat_origins()[0]),
			"branch-specific skill effect appears at caster portrait, not at screen center"): return false
	return await _photo_media("03-" + String(tint))


func fentao_track() -> bool:
	if not ck(advance(0, "play"), "water branch finishes the 1643 reply"): return false
	var chain := face(0, "tiesuo")
	var links := {}
	for option: Dictionary in decision().options:
		var linked: Array = option.get("targets", [])
		if option.action == "use" and int(option.card) == int(chain.get("id", -1)) and linked.has(1) and linked.has(2):
			links = option
			break
	if not ck(not links.is_empty() and apply(links) and advance(0, "play") and k.view_for(0).players[1].linked and k.view_for(0).players[2].linked
			and use_card("huogong", 0, 2) and advance(2, "fire_show"),
			"1645 fixture: another real chained portrait receives Fire Attack during your turn"): return false
	var shown := face(2, "shan")
	var visible_card := int(shown.get("id", -1))
	var reveal: Array = decision().options.filter(func(o: Dictionary) -> bool: return int(o.card) >= 0 and int(o.card) == visible_card)
	if not ck(not reveal.is_empty() and apply(reveal.front()) and advance(0, "fire_pay"),
			"Fire Attack's matching-suit payment opens"): return false
	var legal: Array = decision().options.filter(func(o: Dictionary) -> bool: return int(o.card) >= 0)
	# 雄姿 already committed the option, so 焚涛 settles without another prompt.
	if not ck(not legal.is_empty() and apply(legal.front()) and not event("skill", FEN).is_empty()
			and decision().get("stage") != "fen_choice", "real fire chain auto-resolves the chosen 1645 option"): return false
	game._publish()
	game._timer.stop()
	var cue := await _clip(&"blue", 0.40, "play2")
	if not ck(not cue.is_empty() and cue.seat == 0 and cue.rig.position.is_equal_approx(table._seat_origins()[0]),
			"焚涛 runs the authored play2 on its caster's portrait"): return false
	return await _photo_media("04-fentao")
