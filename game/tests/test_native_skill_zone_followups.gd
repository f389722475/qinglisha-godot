extends "res://tests/test_native_skill_zone.gd"

const Rulers := preload("res://rules/pc_native_yijiang_rulers.gd")
const Household := preload("res://rules/pc_native_jie5_household.gd")
const FOLLOWUPS := {
	621: [1023, Strategy.TIE, "strategy_take", Zone.HAND | Zone.EQUIP],
	680: [991, Household.YAN, "take", Zone.HAND | Zone.EQUIP | Zone.JUDGE],
}
const PEER := 7


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	var live := not _out.is_empty()
	if not _check("--isolated-prefs" in args and (not live or (_out.is_absolute_path()
			and DisplayServer.get_name() == "Windows")), "isolated prefs and absolute Windows capture path"):
		quit(2)
		return
	var good := 0
	for hero: int in FOLLOWUPS:
		var total := _errors.size()
		if live:
			await _followup_window(hero)
		else:
			_followup_rules(hero)
		good += int(_errors.size() == total)
	print("NATIVE_SKILL_ZONE_FOLLOWUPS ", "PASS" if _errors.is_empty() else "FAIL",
		" ", good, "/", FOLLOWUPS.size(), " ", "Windows actual clicks" if live else "full military rules and replay")
	quit(int(not _errors.is_empty()))


func _followup_option(k: K, actor: int, action: String, wanted := {}) -> Dictionary:
	var d: Dictionary = k.view_for(actor).decision
	for o: Dictionary in d.get("options", []):
		if o.action == action and wanted.keys().all(func(key: String) -> bool: return o.get(key) == wanted[key]):
			return o
	_check(false, "missing %s for seat %d in %s (%s)" % [action, actor, d.get("stage", d.get("kind", "")), wanted])
	return {}


func _followup_submit(k: K, actor: int, action: String, wanted := {}) -> bool:
	var o := _followup_option(k, actor, action, wanted)
	if o.is_empty():
		return false
	var d: Dictionary = k.view_for(actor).decision
	return _check(k.submit(actor, d.request_id, d.revision, o.id).ok, "accepted seat %d %s" % [actor, o.id])


func _followup_wait_play(k: K, who: int) -> bool:
	for _step in 80:
		var seat := k.waiting_seat()
		if seat < 0:
			break
		var v := k.view_for(seat)
		var d: Dictionary = v.decision
		if d.get("kind") == "play":
			return _check(who == seat, "expected seat %d to play, got %d" % [who, seat])
		var o := AI.pick(v)
		if o.is_empty() or not k.submit(seat, d.request_id, d.revision, o.id).ok:
			break
	return _check(false, "never reached seat %d play" % who)


func _followup_hand_card(k: K, name: String, who: int) -> int:
	for id: int in k._players[who].hand:
		if k._cards[id].type == name:
			return id
	_check(false, "fixture seat %d missing %s" % [who, name])
	return -1


func _followup_start(hero: int, alternate := false) -> K:
	# The lord at seat 7 legally equips a weapon before the local seat's turn.
	# Seat 0 places 乐不思蜀 on the same target before activating the skill. Neither
	# the frame nor any private/public card zone is injected or mutated by the test.
	var k := K.new()
	var hs := [hero, 4, 5, 7, 8, 9, 10, 3].map(func(n: int) -> String: return R.key(n))
	var roles := A.roles(A.EIGHT)
	roles[PEER] = "zhu"
	roles[0] = "nei"
	var deck := []
	var faces := [["club", 1, "zhuge"], ["spade", 5, "sha"], ["heart", 6, "lebu"], ["heart", 3, "tao"]]
	for i in 96:
		deck.append(faces[i % faces.size()].duplicate())
	if not _check(k.start_military_hero_batch(SEED, hs[0], A.EIGHT, {"heroes": hs, "roles": roles, "deck": deck},
			R.REVISION_B5_V1), "real military seed %d for %d" % [SEED, hero]) or not _followup_wait_play(k, PEER):
		return null
	var weapon := _followup_hand_card(k, "zhuge", PEER)
	if (weapon < 0 or not _followup_submit(k, PEER, "use", {"card": weapon, "target": PEER})
			or not _followup_submit(k, PEER, "end") or not _followup_wait_play(k, 0)):
		return null
	var lebu := _followup_hand_card(k, "lebu", 0)
	if lebu < 0 or not _followup_submit(k, 0, "use", {"card": lebu, "target": PEER}):
		return null
	if not _check(int(k._players[PEER].weapon) == weapon and k._players[PEER].judgment.size() == 1
			and int(k._players[PEER].judgment[0].id) == lebu, "weapon/judgment are real and present at the same time"):
		return null
	if hero == 621:
		var sha := _followup_hand_card(k, "sha", 0)
		if (sha < 0 or not _followup_submit(k, 0, "use", {"card": sha, "target": PEER})
				or not _check(k.view_for(0).decision.get("stage") == "strategy_attack", "谋铁骑 appears on actual 杀")
				or not _followup_submit(k, 0, "plan", {"plan_index": 0})
				or not _check(k.view_for(PEER).decision.get("stage") == "strategy_defend", "target receives separate defense decision")
				or not _followup_submit(k, PEER, "plan", {"plan_index": 0 if alternate else 1})):
			return null
	else:
		if (not _followup_submit(k, 0, Rulers.PLAY, {"skill": Household.YAN, "target": PEER})
				or not _check(k.view_for(PEER).decision.get("stage") == "yan", "target receives 宴诛 branch choice")
				or not _followup_submit(k, PEER, "j19_equips" if alternate else "j19_allow")):
			return null
	return k


func _followup_context(k: K, hero: int) -> Dictionary:
	var v := k.view_for(0)
	var d: Dictionary = v.decision
	var row: Array = FOLLOWUPS[hero]
	var zone: Dictionary = d.get("pc_skill_zone", {})
	if not _check(d.get("effect") == row[1] and d.get("stage") == row[2] and not zone.is_empty()
			and zone.spell == row[0] and zone.flags == row[3] and zone.target == PEER
			and zone.get("clock", false) and zone.pass.is_empty()
			and k.view_for(PEER).decision.is_empty() and not k._choice.has("pc_skill_zone"),
			"%d original phase, required private zone, separate clock and untouched kernel receipt" % hero):
		return {}
	var options: Array = d.options
	var by_id := {}
	for o: Dictionary in options:
		by_id[o.id] = o
	var opaque: bool = not zone.hand.is_empty() and zone.hand.size() == v.players[PEER].hand_count
	for back: Dictionary in zone.hand:
		opaque = (opaque and back.keys().size() == 2 and back.has("back")
				and by_id.has(back.id) and int(by_id[back.id].card) == -1)
	_check(opaque, "%d opaque hand backs only" % hero)
	if not _check(zone.equip.has("weapon") and int(zone.equip.weapon.face.id) == k._players[PEER].weapon
			and zone.judge.size() == int(hero == 680) and (hero == 680
				or not options.any(func(o: Dictionary) -> bool: return o.action == "remove_judgment")),
			"%d native public equipment and skill-specific judgment scope" % hero):
		return {}
	var picked: Dictionary = zone.equip.weapon if hero == 621 else zone.judge[0]
	if not _check(by_id.has(picked.id), "%d projection preserves a real engine receipt" % hero):
		return {}
	var old: Dictionary = by_id[picked.id]
	_check(old.target == PEER and (old.action == "remove_weapon" if hero == 621 else
			old.action == "j19_zone" and old.zone_action == "remove_judgment"),
			"%d exact existing engine option, no replacement receipt" % hero)
	var bad := d.duplicate(true)
	bad.options[bad.options.size() - 1].target = 6
	_check(Zone.project(bad, v.players).is_empty(), "%d mixed target fails closed" % hero)
	return {"d": d, "zone": zone, "picked": picked}


func _followup_rules(hero: int) -> void:
	var k := _followup_start(hero)
	if k == null:
		return
	var c := _followup_context(k, hero)
	if c.is_empty():
		return
	var d: Dictionary = c.d
	var picked: Dictionary = c.picked
	var snapshot := k.fingerprint()
	_check(not k.submit(PEER, d.request_id, d.revision, picked.id).ok
			and not k.submit(0, d.request_id, d.revision, "pass:-1:-1::").ok
			and not k.submit(0, d.request_id, d.revision, picked.id + ":6").ok
			and k.fingerprint() == snapshot, "%d reject wrong seat, forbidden pass and forged receipt without state mutation" % hero)
	if _check(k.submit(0, d.request_id, d.revision, picked.id).ok, "%d old receipt settles" % hero):
		_followup_result(k, hero, int(picked.face.id), picked.id)
	var alternate := _followup_start(hero, true)
	if alternate != null:
		var alt := alternate.view_for(0)
		_check(not alt.decision.has("pc_skill_zone"), "%d alternate branch never opens a region chooser" % hero)
		if hero == 621:
			var tied := false
			for e: Dictionary in alt.events:
				tied = tied or (e.kind == "skill_duel" and e.skill == Strategy.TIE and not e.success)
			_check(tied, "tied choices keep the real loss route")
		else:
			_check(alternate._players[0].get("j19_yan_lost", false) and int(alternate._players[PEER].weapon) == -1
					and alternate._players[PEER].judgment.size() == 1, "equipment surrender upgrades the correct skill and leaves judgment")
		_check(Replay.validate_replay(alternate.replay_record(), true).ok, "%d alternate replay" % hero)


func _followup_result(k: K, hero: int, physical_id: int, receipt: String) -> void:
	var v := k.view_for(0)
	_check(physical_id in k._players[0].hand and not v.decision.has("pc_skill_zone")
			and k.audit_zones().is_empty(), "%d real region card goes to hand and no new chooser is queued" % hero)
	_check((int(k._players[PEER].weapon) == -1 and k._players[PEER].judgment.size() == 1) if hero == 621 else
			(int(k._players[PEER].weapon) >= 0 and k._players[PEER].judgment.is_empty()),
			"%d only the selected physical zone changes" % hero)
	_check(Replay.validate_replay(k.replay_record(), true).ok, "%d exact natural command history reproduces" % hero)
	print("NATIVE_ZONE_FOLLOWUP hero=", hero, " spell=", FOLLOWUPS[hero][0], " target=", PEER, " flags=",
		FOLLOWUPS[hero][3], " receipt=", receipt, " gained=", physical_id)


func _followup_window(hero: int) -> void:
	var k := _followup_start(hero)
	if k == null:
		return
	var c := _followup_context(k, hero)
	if c.is_empty():
		return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds = 25
	root.add_child(host)
	var replied: Array[String] = []
	_rejected = 0
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(request: int, revision: int, key: String) -> void:
		replied.append(key)
		if not host.local_choice(request, revision, key):
			_rejected += 1)
	host._begin_live(k, A.EIGHT)
	for _i in 10:
		await process_frame
	var picker = table._zone_picker
	if _check(picker != null and picker.visible and picker.name == "SourceZonePicker", "%d visible real region picker" % hero):
		var title: Texture2D = picker._title.texture
		_check(title != null and title.resource_path.ends_with("game_skill_tittle_%d.png" % c.zone.spell),
				"%d original skill title texture" % hero)
		_check(picker._groups.size() == (2 if hero == 621 else 3), "%d native visible zones" % hero)
		_check(picker._skill_cancel == null and picker._multi_confirm == null and table._flow.get_child_count() == 0,
				"%d no cancel/confirm/old list buttons" % hero)
		var clock: Dictionary = host.current_view().get("decision_clock", {})
		_check(picker._yin_clock != null and picker._yin_clock.visible and clock.get("duration_ms") == 25000,
				"%d visible dedicated zone clock consumes the room's real deadline" % hero)
		var picked: Dictionary = c.picked
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(_out.path_join("%d-zone.png" % c.zone.spell)) == OK,
				"%d screenshot of actual region picker" % hero)
		var row := "EquipmentZone" if hero == 621 else "JudgmentZone"
		await _press(picker.get_node_or_null("%s/ZoneFace_%d" % [row, int(picked.face.id)]))
		_check(replied == [picked.id] and _rejected == 0 and not picker.visible,
				"%d one actual window click submits the exact old receipt" % hero)
		_followup_result(k, hero, int(picked.face.id), picked.id)
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame
