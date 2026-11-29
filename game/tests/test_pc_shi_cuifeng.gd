extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Fixed natural military-8 actions; no forced trigger, identity, round, or skill count.
const Zhao := preload("res://rules/pc_native_shi_zhaoyun_rules.gd")
const ButtonArt := preload("res://presentation/original_pc/hud/skill_button.gd")
const HeroVoice := preload("res://appearance/pc_hero_voice.gd")


func remaining(seat := 0) -> int:
	for row: Dictionary in k.view_for(seat).players[seat].get("native_skill_buttons", []):
		if int(row.spell) == 1674:
			return int(row.get("remaining_uses", -1))
	return -1


func cuifeng_offer(target: int, bonus: int) -> bool:
	if not reach(0, Zhao.ASK, "cui_offer"):
		return false
	var d := decision()
	var invoke := offer("invoke", -1, target)
	print("CUI_OFFER ", {"phase": k._phase, "active": k._active, "turn": k._turn,
		"round": k._round, "hint": d.get("hint"), "options": d.options,
		"skills": k.view_for(0).players[0].native_skill_buttons})
	return check(not invoke.is_empty() and int(invoke.amount) == bonus and int(d.target) == target
		and d.effect == Zhao.CUI and k._active == target and k._phase == "end"
		and d.get("pc_reply_clock", false), "turn-end offer targets active seat and freezes only Sha responses at +%d" % bonus)


func decline_is_inert() -> bool:
	var record_size: int = k.replay_record().commands.size()
	var hp: int = k._players[1].hp
	return check(play("pass") and k.replay_record().commands.size() == record_size + 1
		and k._players[1].hp == hp and remaining() == 2, "decline leaves two uses and no damage")


func resolve_failed_duel(peer: int, amount: int) -> bool:
	var hp: int = k._players[peer].hp
	if not play("invoke", -1, peer): return false
	if not check(decision().actor == peer and decision().kind == "duel", "virtual duel asks the fixed active peer, not another target"): return false
	if not play("pass"): return false
	var events: Array = k.view_for(peer).events
	var damage: Array = events.filter(func(ev: Dictionary) -> bool: return ev.kind == "damage" and ev.actor == 0 and ev.target == peer)
	print("CUI_DAMAGE ", damage)
	return check(k._players[peer].hp == hp - amount, "real damage is %d" % amount)


func ready_offer() -> bool:
	k = K.new()
	var heroes := [925, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 150:
		var kind := "jiu" if i == 0 else "sha" if i in [2, 4, 6, 7, 8, 12, 32] else "juedou" if i == 5 else "shan"
		deck.append(["heart", i % 13 + 1, kind])
	if not check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
			{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "natural military 8"):
		return false
	if not reach(0, "play"): return false
	if not check(remaining() == 2 and remaining(1) == -1
		and not k.view_for(1).players[0].has("native_skill_buttons"),
		"two charges private to existing 1674 holder, not world status"):
		return false
	if not play("use", 0, 0): return false
	var vu: Array = decision().options.filter(func(o: Dictionary) -> bool:
		return o.action == "use" and o.skill == Zhao.WU and int(o.target) == 7 and not o.has("nature"))
	if not check(vu.size() == 1 and submit(vu[0].id).ok and play("respond", 28)
		and int(k._hero_turn.get("b9_sha_plays", 0)) == 0, "a real proactive WuYi virtual Sha is '使用', not '打出'"):
		return false
	if not reach(1, "play"): return false
	if not (play("use", 4, 0) and play("respond", 1)): return false
	if not check(int(k._hero_turn.get("b9_sha_plays", 0)) == 0, "actively used Sha and Dodge response do not count"): return false
	if not play("use", 5, 0): return false
	if not check(decision().options.all(func(o: Dictionary) -> bool: return o.skill != Zhao.WU),
		"normal Duel requires '打出'; native 1673 does not offer virtual Sha for it"): return false
	if not (play("respond", 2) and play("respond", 6) and play("pass") and cuifeng_offer(1, 2)): return false
	return true


func proof(cancel_first: bool) -> bool:
	if not ready_offer(): return false
	if cancel_first:
		if not decline_is_inert(): return false
	else:
		if not (resolve_failed_duel(1, 3) and check(remaining() == 1, "first cast spends one")): return false
	if not (reach(2, "play") and cuifeng_offer(2, 0) and resolve_failed_duel(2, 1)): return false
	if not check(remaining() == (1 if cancel_first else 0), "second successful cast and declined branch remain distinct"): return false
	if not reach(3, "play"): return false
	if cancel_first:
		if not (cuifeng_offer(3, 0) and resolve_failed_duel(3, 1)): return false
	else:
		if not play("end"): return false
		while decision().get("kind") == "discard" and decision().get("actor") == 3:
			if not play("discard"): return false
		if not check(decision().get("kind") != Zhao.ASK, "round cap suppresses the next real turn end"): return false
	if not check(remaining() == 0, "exactly two cast receipts at round cap"): return false
	if not reach(1, "play"): return false
	if not (check(k._round == 2 and remaining() == 2, "next normal round restores uses") and cuifeng_offer(1, 0)): return false
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok, "strict replay and zones")


func old_record(path: String) -> void:
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var replayed := REPLAY.validate_replay(saved, true) if saved is Dictionary else {"ok": false, "reason": "not a record"}
	check(replayed.ok, "pre-079 untouched capture replay: %s %s" % [path.get_file(), replayed.get("reason", "")])


func cuifeng_button() -> ButtonArt:
	for control: ButtonArt in table._standard_skills:
		if control.text == "摧锋": return control
	return null


func real_badge_delta(label: String, count: int) -> void:
	var control := cuifeng_button()
	if not check(control != null and control.is_visible_in_tree() and not control.active_style
		and control._passive_uses == count and ButtonArt._passive_use_badge != null
		and ButtonArt._passive_use_badge.resource_path.ends_with("/skill_numbg1.png"),
		"visible passive 1674 authored badge count=%d" % count): return
	var pixels := await take_photo(label)
	if count == 2 and pixels != null:
		var bounds := Rect2i(table._selected_act_tip.get_global_rect()).intersection(Rect2i(Vector2i.ZERO, pixels.get_size()))
		var cyan := 0
		for x in range(bounds.position.x, bounds.end.x):
			for y in range(bounds.position.y, bounds.end.y):
				var color := pixels.get_pixel(x, y)
				cyan += int(color.g > 0.86 and color.b > 0.80 and color.g - color.r > 0.20 and color.b - color.r > 0.18)
		print("PC_CUIFENG_RICH_TIP_CYAN_PIXELS ", cyan)
		check(cyan > 30, "source cyan actually painted into the prompt strip")
	var without := host.current_view().duplicate(true)
	for skill: Dictionary in without.players[0].native_skill_buttons:
		if skill.spell == 1674: skill.erase("remaining_uses")
	table.apply_view(without)
	var baseline := await take_photo(label + "-same-button-control")
	if pixels != null and baseline != null:
		var source := control.source_size()
		var factor := minf(control.size.x / source.x, control.size.y / source.y)
		var tf := control.get_global_transform_with_canvas()
		var anchor := control.size * 0.5 + Vector2(source.x * 0.5 - 6, 6 - source.y * 0.5) * factor
		var region := Rect2i(Vector2i(tf * (anchor - Vector2.ONE * 12.0 * factor)),
			Vector2i(tf * (anchor + Vector2.ONE * 12.0 * factor)) - Vector2i(tf * (anchor - Vector2.ONE * 12.0 * factor)))
		var diff := 0
		for x in range(region.position.x, region.end.x):
			for y in range(region.position.y, region.end.y):
				var at := Vector2i(x, y)
				if Rect2i(Vector2i.ZERO, pixels.get_size()).has_point(at):
					diff += int(pixels.get_pixelv(at) != baseline.get_pixelv(at))
		print("PC_CUIFENG_BADGE_PIXELS remaining=", count, " changed=", diff, " region=", region)
		check((diff >= 30 if count > 0 else diff == 0) and cuifeng_button() == control
			and control._passive_uses == 0, "only the same-slot badge changes and truly disappears at 0")
	await publish()


func skill_events() -> Array:
	return k.view_for(0).events.filter(func(event: Dictionary) -> bool:
		return event.kind == "skill" and event.get("skill") == Zhao.CUI)


func window(cancel: bool) -> void:
	if not ready_offer(): return
	await begin_table()
	var request := decision()
	var deadline := int(host.current_view().get("decision_clock", {}).get("deadline_ms", -1))
	var hp: int = k._players[1].hp
	var invokes: int = skill_events().size()
	var button_names: Array = table._flow.get_children().map(func(child: Node) -> StringName: return child.name)
	if not check(button_names == [&"ConfirmAction", &"CuiFengDecline"] and button("ConfirmAction").is_visible_in_tree()
		and not button("ConfirmAction").disabled and table._prompt.is_visible_in_tree()
		and table._prompt.text == "你可发动摧锋，视为对%s使用增加伤害的决斗" % table._name(1)
		and table._prompt.self_modulate.a == 0.0 and table._selected_act_tip.is_visible_in_tree()
		and table._selected_act_tip.get_parsed_text() == table._prompt.text
		and table._self_timebar.visible and deadline > Time.get_ticks_msec(),
		"rendered source tip, one live clock and the stock enabled confirm/cancel only"):
		await end_table()
		return
	await click(hand(3))
	check(sends == 0 and decision().request_id == request.request_id and decision().revision == request.revision
		and host.current_view().decision_clock.deadline_ms == deadline and not hand(3).selected
		and table._target == -1 and not table._is_selectable_seat(1, [], false),
		"hand click doesn't select anything; no target selection, revision or clock renewal")
	if cancel:
		await take_photo("04-1674-decline-offer")
		await click(button("CuiFengDecline"))
		check(sends == 1 and accepted and remaining() == 2 and k._players[1].hp == hp and skill_events().size() == invokes
			and button("CuiFengDecline") == null and not table._selected_act_tip.is_visible_in_tree(),
			"actual Cancel submits only pass, no voice/cast/damage or decrement; rich prompt clears")
		await take_photo("05-1674-decline")
	else:
		await real_badge_delta("01-1674-offer-2", 2)
		var cast := offer("invoke", -1, 1)
		await click(button("ConfirmAction"))
		var last_use: Array = k.view_for(0).events.filter(func(e: Dictionary) -> bool:
			return e.kind == "use" and e.get("skill_form") == Zhao.CUI)
		var voice_group_ok := false
		if skill_events().size() == invokes + 1:
			var cue: Dictionary = skill_events().back()
			var takes := HeroVoice.for_event(H.key(925), cue)
			voice_group_ok = cue.get("native_spell_id") == 1674 and takes.size() == 2 \
				and String(takes[0][0]).ends_with("_925_1.mp3") and String(takes[1][0]).ends_with("_925_2.mp3")
		check(sends == 1 and accepted and not cast.is_empty() and last_use.size() == 1 and last_use[0].virtual
			and last_use[0].target == 1 and last_use[0].card == "juedou" and remaining() == 1 and voice_group_ok
			and decision().kind == "duel" and decision().actor == 1, "one confirm at fixed target creates one real virtual Duel and one default native 1674 voice event")
		await real_badge_delta("02-1674-duel-1", 1)
		if check(play("pass") and k._players[1].hp == hp - 3 and reach(2, "play") and cuifeng_offer(2, 0),
			"queued +2 resolves to three damage; next real offer has no old bonus"):
			await publish()
			await click(button("ConfirmAction"))
			check(sends == 2 and accepted and remaining() == 0 and decision().actor == 2 and decision().kind == "duel",
				"second actual confirm consumes last use")
			await real_badge_delta("03-1674-duel-0", 0)
		check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok, "real window choices retain strict replay and zones")
	await end_table()


func _run() -> void:
	var old := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--old-inputs="): old = arg.trim_prefix("--old-inputs=")
	if not old.is_empty():
		old_record(old.path_join("078-cuifeng-accept.json"))
		old_record(old.path_join("078-cuifeng-decline.json"))
	if not proof(false) or not proof(true):
		quit(1)
		return
	if not capture.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(capture)
		await window(false)
		await window(true)
	print("PC_SHI_CUIFENG_1674_", "PASS" if failures == 0 else "FAIL")
	quit(int(failures > 0))
