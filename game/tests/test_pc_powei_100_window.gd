extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Actual native-size Military-8 mouse paths and natural mission events.
const Court := preload("res://rules/pc_native_divine_court_rules.gd")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Prefs := preload("res://application/client_preferences.gd")
const BRANCH := "powei_branches"
const GAIN := "powei_get_card"
const SIGN := "SourceLimitedSpellSign_1009"


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and capture.is_absolute_path() and DisplayServer.get_name() == "Windows"
			and root.size == Vector2i(1334,750), "isolated actual 1334x750 Windows viewport"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	Prefs.live().choose_motion("full")
	Prefs.live().set_audio_enabled("voice", true)
	Prefs.live().choose_audio_level("voice", 100)
	Prefs.live().link_skin_voices(false)
	var ok := await damage_draft()
	if is_instance_valid(host): await end_table()
	if ok: ok = await gain_from_back(0)
	if is_instance_valid(host): await end_table()
	if ok: ok = await gain_from_back(2)
	if is_instance_valid(host): await end_table()
	if ok and not "--interactions-only" in args: ok = await mission_success()
	if is_instance_valid(host): await end_table()
	if ok and not "--interactions-only" in args: ok = await mission_failure()
	if is_instance_valid(host): await end_table()
	print("PC_POWEI_100_WINDOW_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func ui(key: String) -> Control:
	return table.find_child(key,true,false) as Control


func visible_ui(key: String) -> bool:
	var control := ui(key)
	return control != null and control.is_visible_in_tree()


func clock_stop() -> int:
	return int(host.current_view().get("decision_clock", {}).get("deadline_ms", -1))


func seq() -> int:
	return k.replay_record().commands.size()


func strict() -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and REPLAY.validate_replay(tape,true).ok and k.audit_zones().is_empty(),
		"strict independent replay and physical zone conservation")


func boot_choice() -> bool:
	return start(221) and reach(0,Court.ASK,BRANCH) and check(decision().target == 1
		and k.view_for(1).decision.is_empty() and k.view_for(1).hand.size() >= 3, "natural marked opponent, private choice")


func damage_draft() -> bool:
	if not boot_choice(): return false
	await begin_table()
	var count := seq()
	var deadline := clock_stop()
	var request := int(decision().request_id)
	var cost := int(k._players[0].hand[0])
	var backup := int(k._players[0].hand[1])
	var prior_hp := int(k._players[1].hp)
	if not check(deadline > 0 and visible_ui("PoweiDamageChoice") and visible_ui("PoweiTakeChoice")
			and visible_ui("PoweiDeclineChoice"), "three fixed choices and real clock"):
		return false
	await take_photo("01-powei-three-choices")
	if not await click(ui("PoweiDamageChoice")): return false
	if not check(button("ConfirmAction") != null and button("ConfirmAction").disabled and seq() == count,
			"damage choice opens a local hand draft, not a first receipt"):
		return false
	if not await click(hand(cost)) or not await click(button("SkillCancel")): return false
	if not check(visible_ui("PoweiDamageChoice") and seq() == count and sends == 0 and not hand(cost).selected
			and clock_stop() == deadline and int(decision().request_id) == request and int(k._players[1].hp) == prior_hp,
			"cancel returns to three choices, clears highlight and keeps request/time and cards"):
		return false
	if not (await click(ui("PoweiDamageChoice")) and await click(hand(cost)) and await click(hand(backup))): return false
	if not check(hand(backup).selected and not hand(cost).selected and not button("ConfirmAction").disabled and sends == 0,
			"replacement selects only one physical hand card"):
		return false
	await take_photo("02-powei-own-hand-draft")
	if not await click(button("ConfirmAction")): return false
	return check(sends == 1 and accepted and seq() == count + 1
		and k.replay_record().commands.back().option == "pc_powei_damage:%d" % backup
		and backup in k._discard and cost in k._players[0].hand and int(k._players[1].hp) == prior_hp - 1
		and Court.reaches(k,1,0) and not Court.reaches(k,0,1),
		"one paid receipt and one damage; only the target sees Taishi Ci in range this turn") and strict()


func gain_from_back(index: int) -> bool:
	if not boot_choice(): return false
	await begin_table()
	var count := seq()
	var id := int(decision().request_id)
	var own: Array = k._players[0].hand.duplicate()
	var target: Array = k._players[1].hand.duplicate()
	if not await click(ui("PoweiTakeChoice")): return false
	var pick := decision()
	var opaque := offer("hidden", -1, 1)
	if not check(sends == 1 and accepted and seq() == count + 1 and pick.stage == GAIN and int(pick.request_id) != id
			and k._players[0].hand == own and k._players[1].hand == target and not opaque.is_empty(),
			"activating gain opens a second request without moving a card"):
		return false
	if not check(visible_ui("SourceZonePicker") and visible_ui("HandZone") and visible_ui("ZoneBack_%d" % index)
			and not visible_ui("JudgmentZone") and not visible_ui("EquipmentZone")
			and not visible_ui("SourceZoneConfirm") and not visible_ui("SourceZoneCancel")
			and target.all(func(card: int) -> bool: return not visible_ui("ZoneFace_%d" % card)),
			"hand-only backs, no IDs/faces or extra step to confirm/cancel"):
		return false
	if index == 0: await take_photo("03-powei-anonymous-hand-picker")
	if not await click(ui("ZoneBack_%d" % index)): return false
	var added: Array = k._players[0].hand.filter(func(card: int) -> bool: return card not in own)
	var receipt: Dictionary = k.replay_record().commands.back()
	return check(sends == 2 and accepted and seq() == count + 2 and receipt.option == opaque.id
		and added.size() == 1 and added[0] in target and added[0] not in k._players[1].hand
		and not visible_ui("SourceZonePicker") and Court.reaches(k,1,0) and not Court.reaches(k,0,1),
		"either back token takes exactly one anonymous card, closes picker and applies correct range") and strict()


func boot_mission(deck_overrides: Dictionary) -> bool:
	var heroes := [221,3,9,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 120:
		deck.append(["heart", i % 13 + 1, deck_overrides.get(i,"shan")])
	k = K.new()
	return k.start_military_hero_batch(622, heroes[0], M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck}, H.REVISION_B5_V1) and reach(0,"play")


func observe_mission() -> Audio:
	var audio := Audio.new()
	audio.voice = AudioStreamPlayer.new()
	audio.music = AudioStreamPlayer.new()
	audio.add_child(audio.voice)
	audio.add_child(audio.music)
	host.add_child(audio)
	audio.sync_hit_transport(host.current_view())
	host.changed.connect(audio.sync_hit_transport)
	host.presentation_events.connect(func(events: Array[Dictionary], view: Dictionary) -> void:
		table.show_battle_events(events, bool(view.fast))
		audio.present(events,view,"",true))
	return audio


func mission_voice_is(audio: Audio, filename: String) -> bool:
	var player := audio.find_child("PoWeiMissionVoice",true,false) as AudioStreamPlayer
	return player != null and player.playing and player.stream is AudioStreamMP3 \
		and player.stream.resource_path.get_file() == filename


func mission_success() -> bool:
	if not boot_mission({0:"nanman"}): return false
	await begin_table()
	var audio := observe_mission()
	if not check(table.find_child(SIGN,true,false) == null and k._players[0].get("b40_mission") == "pending",
		"no resolved badge while the mission is pending"): return false
	if not (play("use",0) and reach(0,"play") and play("end") and reach(0,"play")): return false
	await publish()
	var sign := table.find_child(SIGN,true,false) as Sprite2D
	var cross := sign.get_node_or_null(^"Used") as Sprite2D if sign != null else null
	var ok := check(k._players[0].get("b40_mission") == "success" and k._has_skill(0,Court.ZHU),
		"natural AOE removed all 围; the next own turn earns success and 神著")
	ok = check(sign != null and sign.is_visible_in_tree() and cross != null and not cross.visible,
		"resolved success uses the visible badge without the failure cross") and ok
	ok = check(mission_voice_is(audio,"SKILL_842_221_1.mp3"), "the 201 success voice is actually playing") and ok and strict()
	if ok: await take_photo("04-powei-natural-success")
	audio.stop_battle()
	return ok


func mission_failure() -> bool:
	if not (boot_mission({4:"juedou",5:"juedou",6:"juedou",7:"juedou",34:"juedou",35:"juedou"}) and reach(1,"play")): return false
	await begin_table()
	var audio := observe_mission()
	for id: int in [4,5,6,7,34,35]:
		if not play("use",id,0): return false
		if k._players[0].get("b40_mission") == "failure": break
		if not reach(1,"play"): return false
	await publish()
	var sign := table.find_child(SIGN,true,false) as Sprite2D
	var cross := sign.get_node_or_null(^"Used") as Sprite2D if sign != null else null
	var fail := table.find_child("SourcePoWeiFailure",true,false)
	var ok := check(k._players[0].get("b40_mission") == "failure" and sign != null and cross != null and cross.is_visible_in_tree(),
		"natural dying resolves failure and displays the failure cross")
	ok = check(fail != null, "the native slot-bound failure Spine plays on the actor portrait") and ok
	ok = check(mission_voice_is(audio,"SKILL_842_221_2.mp3"), "the distinct 202 failure voice is actually playing") and ok and strict()
	if ok:
		await create_timer(0.42).timeout
		await take_photo("05-powei-natural-failure-spine")
		await create_timer(1.24).timeout
		await publish()
		ok = check(table.find_child("SourcePoWeiFailure",true,false) == null and table.find_child(SIGN,true,false) != null,
			"failure animation clears; binding the same settled state does not replay it")
	audio.stop_battle()
	return ok
