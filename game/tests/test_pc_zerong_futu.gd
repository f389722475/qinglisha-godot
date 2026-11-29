extends "res://tests/test_pc_zerong_portraits.gd"
## Real eight-player commands, original two-page Spine poses and mixed audio.
const Pick := preload("res://presentation/original_pc/hand/card_tile.gd")
const SeatCues := preload("res://presentation/original_pc/table/seat_spine_cues.gd")


func end_board() -> void:
	# Some cases end on an audible committed cue. Stop and drain the
	# audio thread before the shared fixture removes its temporary bus.
	session.stop()
	audio.stop_battle()
	audio.voice.stream = null
	await create_timer(0.10).timeout
	await super.end_board()


func _start_ze() -> bool:
	k = Kernel.new()
	var ids := [851, 9, 3, 10, 14, 4, 7, 11].map(func(id: int) -> String: return Roster.key(id))
	var deck := [["club", 5, "sha"], ["heart", 7, "tao"], ["club", 6, "shan"], ["club", 11, "shan"],
		["heart", 6, "jiu"], ["spade", 8, "sha"], ["heart", 7, "shan"], ["club", 9, "shan"]]
	for i in range(8, 150): deck.append(["club" if i % 2 == 0 else "diamond", 7, "shan"])
	return k.start_military_hero_batch(85161, Hero.ZERONG, Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": ids, "deck": deck, "hp": [2,4,4,4,4,4,4,4],
	}, Roster.REVISION_B5_V1) and _play()


func _past(seq: int, kind: String) -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool: return int(e.seq) > seq and e.kind == kind)


func _publish() -> void:
	session._publish()
	session._timer.stop()
	await settle()


func _finish_turn() -> bool:
	if not submit(option("end")): return false
	for _i in 24:
		var d := decision()
		if d.get("kind") == "play" and int(d.actor) == 1: return true
		if d.is_empty(): return false
		var op := option("pass")
		if d.kind == "discard" and int(d.actor) == 0:
			for offered: Dictionary in d.options:
				if offered.action == "discard" and int(offered.card) >= 32:
					op = offered
					break
		if op.is_empty(): op = AI.pick(k.view_for(int(d.actor)))
		if not submit(op): return false
	return false


func _open_award(index: int, themed: bool, stop_motion := false) -> bool:
	var prefs := Pref.live()
	prefs.choose_motion("full")
	prefs.choose_skin(Hero.ZERONG, Motion.SKIN if themed else "")
	prefs.link_skin_voices(themed)
	if not ck(_start_ze(), "live opening for award %d" % index): return false
	await begin()
	session._timer.stop()
	var serial := int(k.view_for(0).events.back().seq)
	if index & 2:
		if not ck(submit(option("use",0,1)), "real Sha deals damage before black Ye"): return false
		if decision().get("kind") == "dodge" and not submit(option("pass")): return false
	if index & 1:
		if not ck(submit(option("use",1,0)), "real Peach heals before red Ye"): return false
	if not ck(_finish_turn(), "actual end-of-turn store, not an injected cue"): return false
	audio.stop_battle()
	pcm.clear_buffer()
	await _publish()
	var stores := _past(serial, "general_store")
	var joined := stores.filter(func(e: Dictionary) -> bool: return e.get("native_skill_cue", false))
	if not ck(stores.size() == (2 if index == 3 else 1) and joined.size() == 1
			and int(joined[0].native_spell_index) == index and int(joined[0].native_sound_time) == index
			and Stupa.colour_ids(k, 0, "red").size() == (index & 1)
			and Stupa.colour_ids(k, 0, "black").size() == (1 if index & 2 else 0),
			"one %d announcement for actually stored colours, no duplicate activation" % index): return false
	# Start listening before the very short publication window can expire.
	var raw: Array = [[1,2], [3,4], [6,9]][index-1]
	var pool: Array = [2*index-1, 2*index] if themed else raw
	var family := "SKILL_85102_futu" if themed else "SKILL_1440_851"
	if not ck(await _cue(pool.map(func(n: int) -> String: return "%s_%d.mp3" % [family,n])),
			"actual mixed PCM from the %s FuTu award group %d" % [family,index]): return false
	var cue: SeatCues = table._seat_spine
	var shot: SeatCues.Shot = cue._shots.get(0)
	if not ck(shot != null, "seat cue dispatched from the actual store"): return false
	var deadline := Time.get_ticks_msec() + 1800
	while (not is_instance_valid(shot.rig) or shot.elapsed < 1.08) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not ck(is_instance_valid(shot.rig) and shot.track == "play%d" % index and shot.rig.duration > 2.1
			and shot.rig.position.is_equal_approx(table._seat_origins()[0])
			and not shot.rig._layers.is_empty() and shot.rig._pages.size() == 2,
			"original two-page track plays at the owning portrait, not screen centre"): return false
	await photo("0%d-futu-play%d" % [index,index])
	if stop_motion:
		prefs.choose_motion("off")
		await settle()
		if not ck(cue._shots.is_empty(), "turning motion off stops existing seat effects"): return false
		prefs.choose_motion("full")
		return true
	var wait_end := Time.get_ticks_msec() + 2100
	while cue._shots.has(0) and Time.get_ticks_msec() < wait_end:
		await process_frame
	return ck(not cue._shots.has(0) and k.audit_zones().is_empty(), "authored one-shot is removed at its end")


func _shield(spend: bool, on_timeout := false) -> bool:
	# Both colours were earned, actor 1 has his actual dealt Wine + Sha.
	var serial := int(k.view_for(0).events.back().seq)
	if not ck(submit(option("use",4,1)) and submit(option("use",5,0))
			and decision().get("kind") == "dodge" and submit(option("pass")),
			"real boosted incoming Sha; decline Shan before the prevention offer"): return false
	if on_timeout:
		session.local_pc_play_seconds = 2
		session._publish()
		await settle()
	else:
		await _publish()
	var ye: Array = Stupa.L.pile(k, 0, Stupa.YE).duplicate()
	var material := int(ye[0])
	var other := int(ye[1])
	var h: int = own().hp
	var good: Pick = hand(material)
	var second: Pick = hand(other)
	var confirm := b("ConfirmAction") as Button
	if not ck(decision().get("effect") == Stupa.FU and decision().get("stage") == "shield"
			and int(decision().options.front().card) == material and good != null and second != null
			and table._row.get_child_count() == 2 and good._pile_tag != null and not good.disabled
			and not good._equipment and hand(2) == null and confirm.disabled
			and table._prompt.text == "你可以发动浮图，将1张“业”置入弃牌堆，防止此伤害",
			"before selection: switched to the real Ye-only page and native prompt"):
		return false
	var deadline := int(table._view.get("decision_clock", {}).get("deadline_ms", 0))
	if not ck(table._self_timebar.visible and deadline > Time.get_ticks_msec(),
			"native reply countdown is tied to this request"): return false
	var before := replies.size()
	await click(second)
	await click(good)
	if not ck(replies.size() == before and good.selected and not second.selected
			and not b("ConfirmAction").disabled and Stupa.L.pile(k, 0, Stupa.YE) == ye,
			"actual clicks replace selection without consuming or sending"): return false
	await click(good)
	if not ck(not good.selected and b("ConfirmAction").disabled, "re-click clears selection"): return false
	await click(good)
	if not ck(int(table._view.decision_clock.deadline_ms) == deadline, "switching the highlighted card never resets the clock"): return false
	if spend: await photo("04-ye-selected-for-prevention")
	audio.stop_battle()
	pcm.clear_buffer()
	if on_timeout:
		var cap := deadline + 1500
		while decision().get("stage") == "shield" and Time.get_ticks_msec() < cap:
			await process_frame
	else:
		await click(b("ConfirmAction" if spend else "PilePageCancel"))
	session._timer.stop()
	var prevented := _past(serial, "damage_prevented")
	var hits := _past(serial, "damage")
	await settle()
	if not ck((on_timeout or accepted) and replies.size() == before + (0 if on_timeout else 1) and hand(2) != null and hand(material) == null
			and not decision().has("pc_hand_page"), "one response, then restore the real hand page"): return false
	if spend:
		if not ck(prevented.size() == 1 and prevented[0].preventer == 0 and hits.is_empty()
				and table._event_text(prevented[0]).contains("笮融发动【浮图】")
				and own().hp == h and material in k._discard and Stupa.L.pile(k, 0, Stupa.YE) == [other]
				and table._seat_spine._shots.is_empty(), "pay only one Ye; no damage, no invented play4, correct actor"): return false
		if not ck(await _cue(["SKILL_85102_futu_7.mp3","SKILL_85102_futu_8.mp3"]),
				"skin uses its actual prevention-only voice group"): return false
	else:
		if not ck(prevented.is_empty() and hits.size() == 1 and int(hits[0].amount) == 2
				and own().hp == h - 2 and Stupa.L.pile(k, 0, Stupa.YE) == ye
				and _past(serial, "skill").all(func(e: Dictionary) -> bool: return e.skill != Stupa.FU),
				("timeout" if on_timeout else "cancel") + " keeps both Ye, takes both damage and never announces FuTu"): return false
	if spend: await photo("05-returned-hand")
	return ck(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record()).ok,
		"real moves and choice IDs replay without card duplication")


func _challenge_voice() -> bool:
	# The actual declaration proves the untimed 85102 sound mapping. The
	# multi-card reward dialog is explicitly not part of this test.
	Pref.live().choose_skin(Hero.ZERONG, Motion.SKIN)
	Pref.live().link_skin_voices(true)
	if not submit(option("end")): return false
	for _i in 24:
		if decision().get("effect") == Stupa.JIE and decision().get("stage") == "challenge": break
		var op := option("pass")
		if op.is_empty(): op = AI.pick(k.view_for(k.waiting_seat()))
		if not submit(op): return false
	if not ck(not option("stupa_compare", -1, 1).is_empty(), "actual out-of-turn JieBian offer"): return false
	audio.stop_battle()
	pcm.clear_buffer()
	await _publish()
	if not ck(take("stupa_compare", -1, 1) and decision().get("stage") == "first",
			"accepted real challenge leads to private comparison"): return false
	session._timer.stop()
	return ck(await _cue(["SKILL_85102_jiebian_1.mp3","SKILL_85102_jiebian_2.mp3"]), "actual mixed 85102 JieBian declaration PCM")


func _jing_and_fozong_voice() -> bool:
	Pref.live().choose_skin(Hero.ZERONG, Motion.SKIN)
	Pref.live().link_skin_voices(true)
	if not ck(_gather(1), "genuine Ye earned for skin-specific JingTu and FoZong"): return false
	await begin()
	session._timer.stop()
	audio.stop_battle()
	pcm.clear_buffer()
	await click(_rail())
	await click(b("JingTu_stupa_black"))
	if not ck(await _cue(["SKILL_85102_jingtu_1.mp3","SKILL_85102_jingtu_2.mp3"]), "actual mixed 85102 JingTu PCM"): return false
	await _target(3)
	if not ck(accepted and own().stupa_spine == 2 and not option("use", 2, 1).is_empty(), "black FoZong acquired after JingTu settles"): return false
	var serial := int(k.view_for(0).events.back().seq)
	audio.stop_battle()
	pcm.clear_buffer()
	if not submit(option("use", 2, 1)): return false
	if decision().get("kind") == "dodge" and not submit(option("pass")): return false
	await _publish()
	var hits := _past(serial, "damage")
	if not ck(hits.size() == 1 and int(hits[0].amount) == 2, "actual FoZong extra damage triggers the black group"): return false
	if not ck(await _cue(["SKILL_85102_fozong_1.mp3","SKILL_85102_fozong_2.mp3"]), "actual mixed 85102 FoZong PCM"): return false
	await end_board()
	return true


func run() -> void:
	create_timer(60.0).timeout.connect(func() -> void: ck(false, "futu test timeout"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750), "PC 1334x750"): return
	if not await _open_award(1, false) or not await _challenge_voice(): return
	await end_board()
	if not await _open_award(2, false): return
	await end_board()
	if not await _open_award(3, true) or not await _shield(true): return
	await end_board()
	if not await _open_award(3, true, true) or not await _shield(false): return
	await end_board()
	if not await _open_award(3, true, true) or not await _shield(false, true): return
	await end_board()
	if not await _jing_and_fozong_voice(): return
	print("PC_ZERONG_FUTU_PASS")
	quit()
