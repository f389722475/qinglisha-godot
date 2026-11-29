extends "res://tests/test_pc_shi_taishici.gd"
## Original 1351 at 1334×750. Charge fixtures use real play and discard zones.
const Dialog := preload("res://presentation/original_pc/table/shi_zhanlie_dialog.gd")
const NEW := Kernel.SHI_ZHANLIE_FORM_RULES
const OLD := Kernel.SHI_TAISHICI_FORM_RULES


func _start_817(owner: int, track: String, right_mount: bool) -> bool:
	k = Kernel.new()
	k._military_form_revision = track
	var ids := [817, 9, 11, 10, 14, 3, 4, 7] if owner == 0 else [9, 817, 11, 10, 14, 3, 4, 7]
	var heroes: Array = ids.map(func(id: int) -> String: return Roster.key(id))
	var deck: Array = []
	for seat in 8:
		var third := ["heart",8,"shan"]
		if seat == 0 and owner == 1: third = ["club",3,"bagua"]
		if seat == 7 and right_mount: third = ["club",5,"dilu"]
		deck.append_array([["club",1,"sha"], ["heart",7,"shan"], third, ["heart",9,"shan"]])
	for i in 100: deck.append(["heart", i % 13 + 1, "shan"])
	return k.start_military_hero_batch(135157, heroes[0], Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck,
		"hp": [5 if owner == 0 else 4, 4, 4, 4, 4, 4, 4, 4],
	}, Roster.REVISION_B5_V1)


func _prime(count: int, owner := 0, track := NEW, right_mount := false) -> bool:
	if not _start_817(owner, track, right_mount): return false
	var fired := 0
	var fired_turn := -1
	var equipped := false
	for _n in 280:
		var d := decision()
		if d.is_empty(): return false
		var op := {}
		var current: Dictionary = k.view_for(int(d.actor))
		if d.kind == "play":
			if d.actor == owner and int(current.turn) > 8:
				print("charged via real cards: requested=", count, " actual=", current.players[owner].zhanlie.marks, " actual Sha actions=", fired)
				return int(current.players[owner].zhanlie.marks) == count and fired == count
			if owner == 1 and d.actor == 0 and not equipped:
				op = option("use", 2)
				if not op.is_empty(): equipped = true
			if right_mount and d.actor == 7 and current.players[7].defensive_mount.is_empty():
				op = option("use", 30)
			if op.is_empty() and fired < count and int(current.turn) != fired_turn:
				var peer := (int(d.actor) + 1) % 8
				op = option("use", 4 * int(d.actor), peer)
				if not op.is_empty():
					fired += 1
					fired_turn = int(current.turn)
			if op.is_empty(): op = option("end")
		elif d.kind == "dodge":
			op = option("respond")
		elif d.kind == "discard":
			for drop: Dictionary in d.options:
				if int(drop.card) >= 0 and k._cards[int(drop.card)].type == "shan":
					op = drop
					break
		else:
			op = option("pass")
		if op.is_empty(): op = AI.pick(current)
		if not submit(op): return false
	return false


func _effects(wanted: Array) -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == Attack.ZHANLIE_CONFIRM and op.effects == wanted:
			return op
	return {}


func _recent(last_seq: int, kind: String) -> Array:
	return k.view_for(0).events.filter(func(ev: Dictionary) -> bool:
		return int(ev.seq) > last_seq and ev.kind == kind)


func _win_attack() -> bool:
	# Both targets are free to respond; the fixture declines to check real damage.
	for _i in 24:
		if k.waiting_seat() <= 0: break
		var d := decision()
		if d.kind == "play": break
		var op := option("pass")
		if op.is_empty(): op = AI.pick(k.view_for(int(d.actor)))
		if not submit(op): return false
	session._publish()
	await settle()
	return true


func _two_effects() -> bool:
	if not ck(_prime(6), "six charges reached by six physical Sha in an actual prior round"): return false
	await begin()
	# Attaching a viewer to a live fixture first plays its previous round's
	# queued announcements. This test measures the new command only.
	audio.stop_battle()
	pcm.clear_buffer()
	var num_cards: int = k.view_for(0).hand.size()
	var hand_before: int = int(own().hand_count)
	var seq := int(k.view_for(0).events.back().seq)
	await click(b("Action_end"))
	var virtual := hand(Dialog.SHA_VIRTUAL_ID)
	if not ck(Dialog.stage(decision()) == "zhan_first" and virtual is Dialog.VirtualHand
			and virtual.selected and virtual.disabled and virtual._virtual_mark != null
			and hand_before == int(own().hand_count) and num_cards == k.view_for(0).hand.size()
			and b("ConfirmAction").disabled, "native virtual Sha already selected and not an owned hand card"): return false
	await photo("00-virtual-sha")
	var sent := replies.size()
	await click(table._layout_seats[1])
	if not ck(replies.size() == sent and not b("ConfirmAction").disabled, "portrait chooses locally, not a direct response button"): return false
	await click(b("ConfirmAction"))
	var panel: Dialog = table._zhan_dialog
	var live := decision()
	if not ck(Dialog.stage(live) == "zhan_enhance" and panel.visible and panel._clock.visible
			and panel._confirm.disabled and not table._flow.visible and hand(Dialog.SHA_VIRTUAL_ID) == null
			and int(own().zhanlie.marks) == 0 and panel._limit == 2 and _recent(seq, "use").is_empty(),
			"first confirm pays six marks, then one dedicated dialog before resolving Sha"): return false
	if not ck(panel._band.size == Vector2(1334,435) and panel._title.texture.resource_path.ends_with("game_skill_tittle_1351.png")
			and panel._buttons[0].size == Vector2(350,72) and panel._buttons[1].position.x - panel._buttons[0].position.x == 370
			and panel._buttons[2].position.y - panel._buttons[0].position.y == 72,
			"original heading, 2×2 plate dimensions and origin"): return false
	await photo("01-awaiting-effects")
	var deadline := int(table._view.decision_clock.deadline_ms)
	var before := replies.size()
	await click(panel._buttons[1])
	await click(panel._buttons[0])
	await click(panel._buttons[3])
	if not ck(panel._selected == [1,4] and not panel._lights[1].visible and panel._lights[0].visible and panel._lights[3].visible
			and replies.size() == before and int(decision().request_id) == int(live.request_id),
			"click beyond cap removes oldest pick; no early command"): return false
	await click(panel._buttons[3])
	if not ck(panel._selected == [1] and not panel._lights[3].visible, "click selected item again toggles it off"): return false
	await click(panel._buttons[3])
	session._publish()
	await settle()
	if not ck(panel._selected == [1,4] and not panel._confirm.disabled
			and int(table._view.decision_clock.deadline_ms) == deadline
			and int(panel._clock.deadline_ms) == deadline, "view refresh retains ordered picks and the live countdown"): return false
	if not ck(not k.submit(0, int(live.request_id), int(live.revision), _effects([1]).id + ":1").ok,
			"duplicate effect is rejected by kernel"): return false
	var chosen := String(_effects([1,4]).id)
	await photo("02-effects-lit")
	await click(panel._confirm)
	if not ck(not panel.visible and replies.size() == before + 1 and replies.back() == chosen
			and Dialog.stage(decision()) == "zhan_second" and table._layout_seats[1].disabled
			and not table._layout_seats[7].disabled and b("ConfirmAction").disabled,
			"one reply selects both effects; second portrait prompt excludes first seat"): return false
	await photo("03-extra-target")
	await click(table._layout_seats[7])
	await click(b("ConfirmAction"))
	session._timer.stop()
	if not await _win_attack(): return false
	var uses := _recent(seq, "use")
	var damage := _recent(seq, "damage")
	var skill := _recent(seq, "skill").filter(func(e: Dictionary) -> bool: return e.get("native_spell_id") == 1351)
	if not ck(uses.size() == 1 and uses[0].virtual and uses[0].materials.is_empty()
			and uses[0].targets == [1,7] and damage.size() == 2 and skill.size() == 1
			and skill[0].native_sound_time == 2 and k.view_for(0).hand.size() == num_cards + 2,
			"ordinary Sha resolves both targets then draws exactly two, with a single cast cue"): return false
	if not ck(Replay.validate_replay(k.replay_record()).ok and k.audit_zones().is_empty()
			and k.replay_record().form_rules == NEW, "ordered packet in real army fixture replays from initial deck"): return false
	if not ck(await _cue("SKILL_81702_zhanlie", [2,3]), "81702 hands-to-speaker attack cue from pool 2"): return false
	await photo("04-two-targets-resolved")
	await end_board()
	return true


func _one_effect_pay() -> bool:
	if not ck(_prime(3, 1), "remote owner earns three charges by physical cards"): return false
	if not ck(submit(option("end")) and submit(option("choose_peer", -1, 0))
			and _effects([3,4]).is_empty() and submit(_effects([3]))
			and Dialog.stage(decision()) == "zhan_pay" and k.waiting_seat() == 0,
			"one-effect packet bound; extra discard precedes human Shan window"): return false
	await begin()
	var armor: Button = table._layout_seats[0].equipment._buttons[1]
	if not ck(armor.visible and not armor.disabled and b("ConfirmAction").disabled
			and table._prompt.text == "请先弃置一张牌，否则你无法响应此杀"
			and hand(2) == null, "legal equipment is picked on its real slot, never copied into hand"): return false
	await click(armor)
	if not ck(table._selected_id == 2 and not b("ConfirmAction").disabled and replies.is_empty(),
			"equipment portrait slot selects without sending"): return false
	await photo("05-pay-from-equipment")
	await click(b("ConfirmAction"))
	if not ck(accepted and k._discard.has(2) and own().armor.is_empty() and decision().kind == "dodge",
			"discard paid exactly once, real Shan remains as a separate response"): return false
	var actual := option("respond")
	if not ck(int(actual.get("card",-1)) >= 0, "hand has a legal physical Shan after paying"): return false
	await click(hand(int(actual.card)))
	await click(b("ConfirmAction"))
	if not ck(accepted and int(own().hp) == 4 and k.audit_zones().is_empty()
			and Replay.validate_replay(k.replay_record()).ok, "equipment cost plus Shan avoids damage and stays replay-safe"): return false
	await end_board()
	return true


func _passes() -> bool:
	if not ck(_prime(3) and submit(option("end")) and submit(option("pass"))
			and int(own().zhanlie.marks) == 3, "cancel at initial Sha declaration keeps all marks"): return false
	if not ck(_prime(3), "three-charge cancel fixture"): return false
	await begin()
	await click(b("Action_end"))
	await click(table._layout_seats[1])
	await click(b("ConfirmAction"))
	var panel: Dialog = table._zhan_dialog
	if not ck(panel.visible and panel._limit == 1, "three marks set single-selection limit"): return false
	await click(panel._buttons[3])
	await click(panel._buttons[1])
	if not ck(panel._selected == [2], "one-slot dialog switches its selected option"): return false
	var seq := int(k.view_for(0).events.back().seq)
	await click(panel._cancel)
	session._timer.stop()
	if not await _win_attack(): return false
	var uses := _recent(seq, "use")
	var hits := _recent(seq, "damage")
	if not ck(uses.size() == 1 and hits.size() == 1 and hits[0].amount == 1 and not panel.visible,
			"cancel after declaration keeps the already committed unenhanced attack"): return false
	await end_board()
	if not ck(_prime(6) and submit(option("end")) and submit(option("choose_peer", -1, 1))
			and submit(_effects([1,2])) and submit(option("pass")) and _recent(0,"use").back().target == 1
			and not _recent(0,"use").back().has("targets"), "passing extra target does not return to enhancement screen"): return false
	return true


func _timeout() -> bool:
	if not ck(_prime(3), "three-charge expiry fixture"): return false
	await begin()
	await click(b("Action_end"))
	await click(table._layout_seats[1])
	session.local_pc_play_seconds = 1
	var seq := int(k.view_for(0).events.back().seq)
	await click(b("ConfirmAction"))
	var panel: Dialog = table._zhan_dialog
	if not ck(panel.visible and panel._clock.visible and int(table._view.decision_clock.duration_ms) == 1000,
			"enhancement has its own local reply window"): return false
	await click(panel._buttons[1])
	var before := replies.size()
	var skip := String(option("pass").id)
	for _i in 60:
		if not panel.visible: break
		await create_timer(0.04).timeout
	session._timer.stop()
	var uses := _recent(seq, "use")
	var cmds: Array = k.replay_record().commands
	if not ck(not panel.visible and replies.size() == before and cmds.back().option == skip
			and uses.size() == 1 and uses[0].virtual and Replay.validate_replay(k.replay_record()).ok,
			"natural timeout serializes pass and does not commit the unconfirmed effect"): return false
	await end_board()
	return true


func _one_reachable() -> bool:
	if not ck(_prime(3, 0, NEW, true) and not k.view_for(0).players[7].defensive_mount.is_empty(),
			"played a real +1 mount outside the local Sha range"): return false
	await begin()
	await click(b("Action_end"))
	if not ck(table._layout_seats[7].disabled and not table._layout_seats[1].disabled,
			"only the reachable portrait is selectable"): return false
	await click(table._layout_seats[1])
	await click(b("ConfirmAction"))
	var panel: Dialog = table._zhan_dialog
	if not ck(panel.visible and not panel._buttons[0].visible and _effects([1]).is_empty()
			and panel._buttons[1].visible and panel._buttons[2].visible and panel._buttons[3].visible,
			"enabled list omits an impossible extra target"): return false
	var seq := int(k.view_for(0).events.back().seq)
	await click(panel._buttons[1])
	await click(panel._confirm)
	session._timer.stop()
	if not await _win_attack(): return false
	var hits := _recent(seq, "damage")
	if not ck(hits.size() == 1 and hits[0].amount == 2 and Replay.validate_replay(k.replay_record()).ok,
			"the damage effect deals exactly one additional point"): return false
	await end_board()
	return true


func _earn_and_cast(themed: bool) -> bool:
	var prefs := Prefs.live()
	prefs.choose_skin(HERO, "81702" if themed else "")
	if not ck(_fixture(5, NEW), "first turn for natural single mark test"): return false
	await begin()
	if not ck(take("use", 0, 1) and decision().kind == "dodge" and submit(option("respond")),
			"played physical Sha enters discard after real response"): return false
	session._publish()
	await settle()
	var stem := "SKILL_81702_zhanlie" if themed else "SKILL_1351_817"
	if not ck(int(own().zhanlie.marks) == 1 and await _cue(stem, [1]), "gain plays its distinct voice pool"): return false
	await click(b("Action_end"))
	await click(table._layout_seats[1])
	await click(b("ConfirmAction"))
	session._timer.stop()
	if not ck(table._zhan_dialog == null and await _cue(stem, [2,3]), "one mark casts directly, no zero-slot panel, uses cast voice"): return false
	await end_board()
	return true


func _hanzhan_skin() -> bool:
	if not ck(_fixture(5, NEW), "81702 skill voice fixture"): return false
	await begin()
	var seq := int(k.view_for(0).events.back().seq)
	await click(_rail("酣战"))
	await click(table._layout_seats[1])
	await click(b("ConfirmAction"))
	session._timer.stop()
	var uses := _recent(seq, "use")
	if not ck(uses.size() == 1 and uses[0].virtual and uses[0].card == "juedou"
			and await _cue("SKILL_81702_hanzhan", [1,2]),
			"81702 Han plays the original take over its actual virtual Duel"): return false
	await end_board()
	return true


func _legacy_cast() -> bool:
	if not ck(_prime(3,0,OLD) and submit(option("end")) and not decision().has("zhanlie_form")
			and submit(option("choose_peer", -1, 1)) and submit(option("enhance"))
			and submit(option("commit")), "forms-13 still uses its earlier sequential replies"): return false
	return ck(Replay.validate_replay(k.replay_record()).ok, "forms-13 marker avoids rewriting older recordings")


func run() -> void:
	create_timer(150).timeout.connect(func() -> void: ck(false, "1351 timeout"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750), "fixed PC 1334×750 viewport"): return
	var prefs := Prefs.live()
	prefs.choose_skin(HERO, "81702")
	prefs.choose_motion("off")
	prefs.link_skin_voices(true)
	if not await _two_effects(): return
	if not await _one_effect_pay(): return
	if not await _passes(): return
	if not await _timeout(): return
	if not await _one_reachable(): return
	if not await _earn_and_cast(false): return
	if not await _earn_and_cast(true): return
	if not await _hanzhan_skin(): return
	if not _legacy_cast(): return
	print("PC_SHI_ZHANLIE_PASS")
	quit()
