extends "res://tests/test_native_skill_zone.gd"

const Huang := preload("res://rules/pc_native_shi_huangzu_rules.gd")
const Lu := preload("res://rules/pc_native_mougong_strike_rules.gd")
const ZoneTile := preload("res://presentation/original_pc/hand/card_tile.gd")
const DUAN := 842
const LI := 831
const CASE_IDS := [DUAN, LI]


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	var live := not _out.is_empty()
	if not _check("--isolated-prefs" in OS.get_cmdline_user_args() and (not live or
		(_out.is_absolute_path() and DisplayServer.get_name() == "Windows")), "group fixture isolation and Windows capture"):
		quit(2)
		return
	for id: int in CASE_IDS:
		if live:
			await _group_window(id)
		else:
			_group_rule(id)
	print("NATIVE_SKILL_ZONE_GROUP ", "PASS" if _errors.is_empty() else "FAIL",
		" ", "2 trigger flows / real Windows confirm, cancel and timeout" if live else "2 actual trigger flows / new and legacy receipts")
	quit(int(not _errors.is_empty()))


func _trigger(id: int) -> K:
	var deck := [["club", 1, "sha"], ["diamond", 4, "sha", "fire"]]
	for i in range(2, 120):
		deck.append(["heart", 3, "tao"])
	var heroes := [id, 9, 11, 10, 14, 19, 25, 26].map(func(n: int) -> String: return R.key(n))
	var k := K.new()
	if not _check(k.start_military_hero_batch(SEED, heroes[0], A.EIGHT,
		{"roles": A.roles(A.EIGHT), "heroes": heroes, "deck": deck}, R.REVISION_B5_V1), "known grouped deck"):
		return null
	for _n in 120:
		var seat := k.waiting_seat()
		if seat < 0:
			break
		var d: Dictionary = k.view_for(seat).decision
		if seat == 0 and d.kind == "play":
			break
		var p := AI.pick(k.view_for(seat))
		if p.is_empty() or not k.submit(seat, d.request_id, d.revision, p.id).ok:
			break
	if not _engine_pick(k, "use", 0, 1):
		return null
	if id == DUAN:
		if not (_engine_pick(k, "select", 1) and _engine_pick(k, "commit") and _engine_pick(k, "invoke", -1, -1, Huang.DUAN)
				and _engine_pick(k, "end") and _engine_pick(k, "use", 1, 1)):
			return null
	if not _check(k.view_for(0).decision.get("stage") == ("duan_recast" if id == DUAN else "li_pick"),
		"%d actual damage resolves to group decision" % id):
		return null
	return k


func _install_public(k: K) -> Array:
	# Only for Windows mixed-zone / controlled rule tests: the base trigger
	# above and replay-equivalence tests never modify physical fixture state.
	var fixture: Array = k._players[1].hand.slice(0, 2)
	k._players[1].hand.erase(fixture[0])
	k._players[1].hand.erase(fixture[1])
	k._players[1].weapon = fixture[0]
	k._players[1].judgment = [{"id": fixture[1], "source": 2, "effect": "lebu"}]
	k._cards[int(fixture[0])].type = "zhuge"
	k._cards[int(fixture[1])].type = "lebu"
	k._choice = {}
	k._pump()
	return fixture


func _group_rule(id: int) -> void:
	var grouped := _trigger(id)
	var legacy := _trigger(id)
	if grouped == null or legacy == null:
		return
	var d: Dictionary = grouped.view_for(0).decision
	if not _check(d.has("pc_skill_zone") and d.pc_skill_zone.has("group"), "%d group projected" % id):
		return
	var zone: Dictionary = d.pc_skill_zone
	var max_count := int(zone.group.max)
	_check(max_count == 2 and int(zone.group.min) == 1 and zone.pass == "pass:-1:-1::", "1–2 selection is optional")
	_check(grouped.view_for(1).decision.is_empty() and not grouped._choice.has("pc_skill_zone"), "projection is actor-only")
	for back: Dictionary in zone.hand:
		_check(back.keys().size() == 2 and back.id == "h%d" % int(back.back), "back has ordinal/token but no card identity")
	var fingerprint := grouped.fingerprint()
	for token: String in ["", "h0,h0", "h0,h1,h2", "c4", "h-1", "h00", "h0,"]:
		_check(not grouped.submit(0, d.request_id, d.revision, Zone.GROUP + token).ok and grouped.fingerprint() == fingerprint,
			"forged %s causes no state change" % token)
	_check(not grouped.submit(0, int(d.request_id) - 1, d.revision, Zone.GROUP + "h0").ok
		and not grouped.submit(1, d.request_id, d.revision, Zone.GROUP + "h0").ok
		and grouped.fingerprint() == fingerprint, "reject stale stamp and wrong actor")
	var before := int(grouped._players[0].hand.size())
	var victim := int(grouped._players[1].hand.size())
	_check(grouped.submit(0, d.request_id, d.revision, Zone.GROUP + "h0,h1").ok, "group opaque pair then confirm")
	var skill := Huang.DUAN if id == DUAN else ""
	if _engine_pick(legacy, "hidden", -1, 1, skill) and _engine_pick(legacy, "hidden", -1, 1, skill):
		if id == LI:
			_engine_pick(legacy, "commit")
		_check(_physical(grouped) == _physical(legacy), "existing phased receipts have identical physical results")
	_check(int(grouped._players[0].hand.size()) == before + (4 if id == DUAN else 2)
		and int(grouped._players[1].hand.size()) == victim and grouped.audit_zones().is_empty(),
		"confirmed physical take/recast and exact draw counts with no duplication")
	_check(Replay.validate_replay(grouped.replay_record(), true).ok and Replay.validate_replay(legacy.replay_record(), true).ok,
		"new and old receipt replays validate")
	var mixed := _trigger(id)
	if mixed == null:
		return
	var faces := _install_public(mixed)
	d = mixed.view_for(0).decision
	_check(d.pc_skill_zone.equip.weapon.face.id == faces[0] and d.pc_skill_zone.judge[0].face.id == faces[1],
		"equipment and judgment use real public faces")
	var key := Zone.group_id(PackedStringArray(["c%d" % faces[0], "c%d" % faces[1]]))
	_check(mixed.submit(0, d.request_id, d.revision, key).ok and int(mixed._players[1].weapon) == -1
		and mixed._players[1].judgment.is_empty() and mixed.audit_zones().is_empty(), "one confirmation consumes two distinct visible zone cards")
	if id == LI:
		var one := _trigger(id)
		if one == null:
			return
		one._frames.back().amount = 1 # controlled server damage-count context
		one._choice = {}
		one._pump()
		d = one.view_for(0).decision
		_check(d.pc_skill_zone.group.max == 1 and not one.submit(0, d.request_id, d.revision, Zone.GROUP + "h0,h1").ok
			and one.submit(0, d.request_id, d.revision, Zone.GROUP + "h0").ok, "利驭 1 点伤害只接受一张")
	print("NATIVE_ZONE_GROUP_RULE ", id, " max=", max_count, " public picks and legacy replay")


func _group_window(id: int) -> void:
	for mode: String in ["confirm", "cancel", "timeout"]:
		var k := _trigger(id)
		if k == null:
			return
		var faces := _install_public(k)
		var table = Board.instantiate()
		table.assemble(8)
		root.add_child(table)
		table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var host := Session.new()
		host.local_pc_play_seconds = 25
		root.add_child(host)
		_submitted = 0
		_rejected = 0
		host.changed.connect(table.apply_view)
		host.changed.connect(func(v: Dictionary) -> void:
			# Check the single room reply before the next AI turn can
			# resolve the fixture's judgment card on the following frame.
			if not v.decision.has("pc_skill_zone"):
				host._timer.stop.call_deferred())
		table.choice_requested.connect(func(stamp: int, revision: int, key: String) -> void:
			_submitted += 1
			_rejected += int(not host.local_choice(stamp, revision, key)))
		host._begin_live(k, A.EIGHT)
		for _i in 10:
			await process_frame
		var picker = table._zone_picker
		if _check(picker != null and picker.visible and picker._multi_confirm.disabled and picker._skill_cancel.visible
				and picker._title.texture != null and not table._self_timebar.visible and host._timed_request >= 0,
				"%d/%s native modal starts disabled, timed while no bar shown" % [id, mode]):
			var hash_before := k.fingerprint()
			var end := host._clock_end
			var n: int = k.replay_record().commands.size()
			var previous_events: int = k.view_for(0).events.size()
			var hand: ZoneTile = picker.get_node("HandZone/ZoneBack_0")
			var equip: ZoneTile = picker.get_node("EquipmentZone/ZoneFace_%d" % faces[0])
			var judge: ZoneTile = picker.get_node("JudgmentZone/ZoneFace_%d" % faces[1])
			await _press(hand)
			await _press(equip)
			await _press(judge)
			_check(picker._picks == [equip, judge] and not picker._multi_confirm.disabled and _submitted == 0
				and k.fingerprint() == hash_before and host._clock_end == end,
				"%d/%s overflow replaces oldest, picks do not commit or renew deadline" % [id, mode])
			await _press(judge)
			_check(picker._picks == [equip] and not picker._multi_confirm.disabled, "deselect visible card with one pick remaining")
			await _press(equip)
			_check(picker._picks.is_empty() and picker._multi_confirm.disabled, "back to zero with confirm disabled")
			await _press(equip)
			await _press(judge)
			if mode == "confirm":
				await RenderingServer.frame_post_draw
				_check(root.get_texture().get_image().save_png(_out.path_join("%d-group.png" % id)) == OK, "capture selected zone group")
				await _press(picker._multi_confirm)
				_check(_submitted == 1 and _rejected == 0 and int(k._players[1].weapon) == -1
					and k._players[1].judgment.is_empty(), "confirm commits both selected public cards")
			elif mode == "cancel":
				await _press(picker._skill_cancel)
				_check(_submitted == 1 and _rejected == 0, "one valid cancel input")
			else:
				host._clock_end = Time.get_ticks_msec() - 50
				host._timer.start(0.01)
				await create_timer(0.05).timeout
				_check(_submitted == 0, "timed local choice no synthetic UI click")
			if mode != "confirm":
				# Cancel on the play-phase tail can legitimately advance to
				# the next player's judgment. Only the skill must not move it.
				var new_events: Array = k.view_for(0).events.slice(previous_events)
				_check(k.replay_record().commands.back().option == "pass:-1:-1::" and k._players[1].weapon == faces[0]
					and not new_events.any(func(event: Dictionary) -> bool: return event.kind in ["skill_recast", "skill_taken"]),
					"cancel/timeout sends pass with no skill settlement")
			_check(k.replay_record().commands.size() == n + 1 and not picker.visible, "one accepted command and modal clears")
			print("NATIVE_ZONE_GROUP_LIVE ", id, " ", mode)
		host.stop()
		host.queue_free()
		table.queue_free()
		await process_frame
