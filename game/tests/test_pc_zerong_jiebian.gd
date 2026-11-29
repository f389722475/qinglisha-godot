extends "res://tests/test_pc_zerong_futu.gd"
## All supply and phase changes enter via real game decisions. Input is sent
## through the actual 1334x750 Godot viewport; no mocked table submissions.

const JIE := "sp4_jiebian"
var before_challenge := -1
var material := -1
var echo_checked := false


func _start_case(revision: String, match_kind: String) -> bool:
	k = Kernel.new()
	k._military_form_revision = revision
	var ids := [851, 9, 3, 10, 14, 4, 7, 11].map(func(id: int) -> String: return Roster.key(id))
	var deck := [["club", 5, "sha"], ["heart", 7, "shan"], ["club", 6, "shan"], ["diamond", 13, "shan"],
		["club", 5, "zhuge"], ["heart", 2 if match_kind == "win" else (13 if match_kind == "loss" else 12), "shan"], ["club", 3, "shan"], ["diamond", 1, "shan"]]
	for i in range(8, 150):
		deck.append(["club" if i % 2 == 0 else "diamond", 12 if i >= 34 and i % 2 == 0 else 7, "shan"])
	if not k.start_military_hero_batch(85162, Hero.ZERONG, Army.EIGHT, {
			"roles": Army.roles(Army.EIGHT), "heroes": ids, "deck": deck,
			"hp": [4, 4, 4, 4, 4, 4, 4, 4]}, Roster.REVISION_B5_V1) or not _play(): return false
	if not submit(option("use", 0, 1)): return false
	if decision().get("kind") == "dodge" and not submit(option("pass")): return false
	if not _finish_turn(): return false
	var pile := Stupa.colour_ids(k, 0, "black")
	if pile.size() != 1: return false
	material = int(pile[0])
	if not submit(option("use", 4)): return false
	if not submit(option("end")): return false
	before_challenge = int(k.view_for(0).events.back().seq)
	return decision().get("effect") == JIE and decision().get("stage") == "challenge" and int(decision().actor) == 0


func _open_challenge(cancel := false, by_hand := false) -> bool:
	await begin()
	session._timer.stop()
	var before := replies.size()
	var clock := int(table._view.decision_clock.deadline_ms)
	if not ck(table._skill_input.mode == "forced_portrait" and b("ConfirmAction").disabled
		and table._layout_seats[2].disabled and not table._layout_seats[1].disabled,
		"only eligible portraits accept a challenge; initial OK disabled"): return false
	await click(table._layout_seats[1].face_hit)
	if not ck(not b("ConfirmAction").disabled and replies.size() == before and table._self_timebar.visible
		and int(table._view.decision_clock.deadline_ms) == clock
		and table._prompt.text == "你可以发动劫辨，与满足条件的其他角色拼点",
		"native prompt, valid portrait cue, no command until confirm"): return false
	await photo("01-jiebian-target" if not cancel else "06-jiebian-cancel-target")
	if cancel:
		await click(b("SkillCancel"))
		session._timer.stop()
		return ck(accepted and not decision().get("stage") == "first" and _past(before_challenge,"skill").all(func(e: Dictionary) -> bool: return e.skill != JIE),
			"cancellation doesn't fire voice or enter compare")
	audio.stop_battle()
	pcm.clear_buffer()
	await click(b("ConfirmAction"))
	session._timer.stop()
	if not ck(accepted and replies.size() == before + 1 and decision().stage == "first" and table._wei_compare._pending
		and b("CompareTitleArt").visible and not b("CompareFace0").visible and not b("CompareFace1").visible
		and hand(material) != null and hand(material)._pile_tag != null and hand(3) != null and hand(3)._pile_tag == null
		and b("CompareConfirm").disabled and b("CompareClock").visible and b("ConfirmAction") == null, "compare is secret; tagged real Ye attaches beside the real hand"): return false
	if not ck(await _cue(["SKILL_1442_851_2.mp3","SKILL_1442_851_3.mp3"]), "original declaration audio reached PCM"): return false
	await click(hand(3))
	await click(hand(material))
	if by_hand: await click(hand(3))
	if not ck(replies.size() == before + 1 and not b("CompareConfirm").disabled and hand(material).selected != by_hand,
		"select either one hand or one Ye; click replaces without committing"): return false
	if not echo_checked: await photo("02-jiebian-material")
	await click(b("CompareConfirm"))
	session._timer.stop()
	var foe_view: Dictionary = k.view_for(1)
	if not ck(accepted and replies.size() == before + 2 and foe_view.decision.stage == "second" and table._view.decision.is_empty()
			and hand(material) == null and material in Stupa.L.pile(k, 0, Stupa.YE)
			and not foe_view.decision.pc_hand_page.has("pile")
			and foe_view.decision.options.all(func(o: Dictionary) -> bool: return int(o.card) in k._players[1].hand)
			and not foe_view.pc_compare.has("cards") and foe_view.pc_compare.locked
			and table._wei_compare._pending and not b("CompareConfirm").visible and b("CompareFace0").visible
			and _past(before_challenge, "pindian").is_empty(),
		"lock is private, selected material disappears from extra row without moving until reveal"): return false
	return true


func _reveal(expected_winner: int) -> bool:
	if not ck(submit(option("stupa_face", 5)), "other seat replies with its own actual card"): return false
	await _publish()
	var results := _past(before_challenge, "pindian")
	if not ck(results.size() == 1 and results[0].cards.size() == 2 and int(results[0].winner) == expected_winner
		and int(results[0].cards[1].id) == 5 and table._wei_compare.visible and not table._wei_compare._pending
		and b("CompareFace0").visible and b("CompareFace1").visible and b("CompareTitleArt").visible,
		"both actual cards reveal atomically with one original result caption; tie is not a win"): return false
	if expected_winner == 0 and not echo_checked:
		var face := b("CompareFace0")
		var win_stamp := b("CompareStamp0") as TextureRect
		var win_echo := b("CompareWinEcho0") as TextureRect
		var lose_stamp := b("CompareStamp1") as TextureRect
		if not ck(is_equal_approx(face.size.x, 136.0) and is_equal_approx(face.size.y, 182.0)
				and win_stamp.texture == win_echo.texture and win_echo.visible
				and lose_stamp.texture.resource_path.ends_with("pd_result_lose00.png"),
				"authored 136x182 compare faces, win atlas alias and actual lose overlay"): return false
		var cap := Time.get_ticks_msec() + 1700
		while win_echo.modulate.a < 0.55 and Time.get_ticks_msec() < cap:
			await process_frame
		if not ck(win_echo.modulate.a >= 0.55 and lose_stamp.modulate.a > 0.3
				and table._wei_compare.get_global_rect().end.y < b("NativeOption_stupa_hit").get_global_rect().position.y,
				"tested the two-stage winning flash and fading loss without covering the reward buttons"): return false
		await photo("03-jiebian-compare")
		echo_checked = true
	elif expected_winner != 0:
		await photo("07-jiebian-tie" if expected_winner < 0 else "08-jiebian-loss")
	return true


func _reward(multi_count: int, expire := false) -> bool:
	var before := replies.size()
	var health := int(k.view_for(0).players[1].hp)
	var hand_before: Array = k._players[1].hand.duplicate()
	var strike := b("NativeOption_stupa_hit") as Button
	var help := b("NativeOption_stupa_help") as Button
	if not ck(decision().stage == "reward" and strike != null and help != null and strike.get_index() == 0
		and strike.text == "对甘宁造成伤害" and help.text == "令甘宁回复体力并获得其牌",
		"original ordered SelectedAct rewards, no extra confirm"): return false
	if multi_count == 0:
		await click(strike)
		session._timer.stop()
		return ck(accepted and replies.size() == before + 1 and _past(before_challenge, "damage").any(func(e: Dictionary) -> bool: return e.card == JIE and e.target == 1)
			and k._players[1].hp == health - 1 and _past(before_challenge, "skill_taken").is_empty(),
			"damage choice settles once without opening picker")
	await photo("04-jiebian-reward")
	if expire: session.local_pc_play_seconds = 3
	await click(help)
	if not expire: session._timer.stop()
	var d := decision()
	if not ck(accepted and replies.size() == before + 1 and d.stage == "take" and k._players[1].hp == health + 1
		and k._players[1].hand.size() == hand_before.size() + 1 and d.options.all(func(o: Dictionary) -> bool: return int(o.card) == -1 and not o.has("shown"))
		and k.view_for(2).decision.is_empty(),
		"native reward option launches private, anonymized zone selection"): return false
	var picker: Control = table._zone_picker
	var zone_btn := b("ZoneSelectionConfirm") as Button
	var weapon := b("ZoneFace_4") as Pick
	var blank := b("EquipWell_armor")
	var back := b("ZoneBack_0") as Pick
	var other := b("ZoneBack_1") as Pick
	var deadline: int = picker._yin_clock.deadline_ms
	if not ck(picker.visible and picker._caption.text == "请选择获得至多2张牌" and picker._title.texture.resource_path.ends_with("/1442.png")
		and not table._self_timebar.visible and picker._yin_clock.visible and zone_btn.disabled
		and not table._wei_compare.visible and is_equal_approx(picker._yin_clock.scale.x, 0.8)
		and zone_btn.position.y < picker._yin_clock.position.y
		and picker._yin_clock.position.y < picker._caption.position.y
		and weapon != null and blank != null and back != null and other != null and b("JudgmentZone") == null
		and b("SkillCancel") == null and b("ConfirmAction") == null
		and is_equal_approx(weapon.size.x, 136.0), "source fixed-canvas dialog, real equipment wells, original title and single dialog clock"): return false
	if not ck(k.submit(0, int(d.request_id), int(d.revision), d.options[0].id + ":fake").reason == "not_offered"
			and k.submit(1, int(d.request_id), int(d.revision), d.options[0].id).reason == "wrong_actor",
			"not-offered / wrong-seat replies rejected without touching cards"): return false
	if multi_count == 1:
		await click(weapon)
		await click(weapon)
		if not ck(zone_btn.disabled and picker._picks.is_empty(), "unselecting the only card disables confirm"): return false
		await click(back)
	elif multi_count == 2:
		await click(back)
		await click(other)
		await click(weapon)
		if not ck(not back.selected and other.selected and weapon.selected, "third click replaces oldest of the two picks"): return false
	else:
		await click(back)
		await click(other)
	if not ck(zone_btn != null and not zone_btn.disabled and picker._yin_clock.deadline_ms == deadline and k._players[1].weapon == 4
			and replies.size() == before + 1 and _past(before_challenge, "skill_taken").is_empty(), "clicks don't move cards or reset the single clock"): return false
	if not expire: await photo("05-jiebian-picked-%d" % multi_count)
	var recorded: int = k.replay_record().commands.size()
	if expire:
		while decision().get("stage") == "take" and Time.get_ticks_msec() <= deadline + 1250: await process_frame
	else: await click(zone_btn)
	session._timer.stop()
	var takes := _past(before_challenge, "skill_taken")
	if not ck((expire or accepted) and k.replay_record().commands.size() == recorded + 1
		and replies.size() == before + (1 if expire else 2) and takes.size() == mini(multi_count, 2)
		and takes.all(func(e: Dictionary) -> bool: return e.skill == JIE and (e.zone != "hand" or not e.has("shown")))
		and (expire or (k._players[1].weapon == -1) == (multi_count == 2)) and not picker.visible,
		"one authoritative confirm/timeout, no hidden leak, no second picker"): return false
	if not ck(k.submit(0, int(d.request_id), int(d.revision), d.options[0].id).reason == "stale_request",
		"stale reply cannot charge again"): return false
	return true


func _play_trial(match_kind: String, count: int, expire := false, by_hand := false) -> bool:
	if not ck(_start_case(Kernel.STUPA_JIEBIAN_FORM_RULES, match_kind), "earned a real Ye and reached eligible out-of-turn challenge"): return false
	if not await _open_challenge(match_kind == "cancel", by_hand): return false
	if match_kind != "cancel":
		if not await _reveal({"win":0, "tie":-1, "loss":1}[match_kind]): return false
		if not ck((material in Stupa.L.pile(k,0,Stupa.YE)) == by_hand
				and (3 in k._players[0].hand) != by_hand, "only the chosen material leaves its proper zone"): return false
		if match_kind in ["tie", "loss"]:
			if not ck(decision().get("stage") != "reward" and _past(before_challenge, "skill_taken").is_empty(), "tie and loss never get a reward"): return false
		elif not await _reward(count, expire): return false
	if not ck(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record()).ok,
			"valid replay and unique physical ownership"): return false
	await end_board()
	return true


func _legacy_record(path: String) -> void:
	if not ck(_start_case(Kernel.SHI_ZHANLIE_FORM_RULES, "win"), "legacy 14 enters old match"): return
	if not ck(submit(option("stupa_compare", -1, 1)) and submit(option("stupa_face", material))
		and submit(option("stupa_face", 5)) and submit(option("stupa_help"))
		and submit(option("hidden")) and submit(option("remove_weapon")), "v14 keeps its historical two-step answers"): return
	var record := k.replay_record()
	if not ck(Replay.validate_replay(record).ok, "v14 replay still validates"): return
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(record, "", true, true))
	f.close()
	print("PC_JIEBIAN_V14_PASS")
	quit()


func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
		if arg.begins_with("--legacy-record="):
			_legacy_record(arg.trim_prefix("--legacy-record="))
			return
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	root.size = Vector2i(1334, 750)
	create_timer(70.0).timeout.connect(func() -> void: ck(false, "test timeout"))
	Pref.live().choose_motion("full")
	Pref.live().choose_skin(Hero.ZERONG, "")
	Pref.live().link_skin_voices(false)
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750), "Windows native canvas 1334x750"): return
	for args: Array in [["win", 2], ["win", 1], ["win", 3], ["win", 0, false, true], ["tie", 0], ["loss", 0], ["cancel", 0], ["win", 2, true]]:
		if not await _play_trial.callv(args): return
	print("PC_ZERONG_JIEBIAN_PASS")
	quit()
