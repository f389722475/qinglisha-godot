extends "res://tests/test_native_skill_material_edit.gd"
const Zone := preload("res://content/pc_skill_zone.gd")
const YJField := preload("res://rules/pc_native_yijiang_field_rules.gd")
const JieGong := preload("res://rules/pc_native_jie_yj_martial.gd")
const MouMartial := preload("res://rules/pc_native_mougong_martial_rules.gd")
const Strategy := preload("res://rules/pc_native_mougong_strategy_rules.gd")
const Campaign := preload("res://rules/pc_native_divine_campaign_rules.gd")
# Non-弓骑 rows inject only the triggering frame with an equipped peer
# and a real physical judgment card; the rule still builds/pays all offers.
const ZONE_CASES := {
	170: ["yj_gongqi", YJField.FRAME, "gong_zone"],
	510: ["jie_yj_gongqi", JieGong.FRAME, "gong_drop"],
	339: ["yj_anguo", YJField.FRAME, "anguo_zone"],
	320: ["yj_qiaomeng", YJField.FRAME, "qiao"],
	529: ["yj_qiaomeng", YJField.FRAME, "qiao"],
	699: ["mou_qiaomeng", MouMartial.FRAME, "qiao_pick"],
	620: ["mou_duanliang_1059", Strategy.FRAME, "strategy_take"],
	440: ["shen_cuike", Campaign.FRAME, "cuike_strip"],
}
const LIVE_ZONES := [170, 510, 339, 699]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	var live := not _out.is_empty()
	if not _check("--isolated-prefs" in args and (not live or (_out.is_absolute_path() and DisplayServer.get_name() == "Windows")),
			"isolated mode and absolute window capture path"):
		quit(2)
		return
	var good := 0
	for id: int in LIVE_ZONES if live else ZONE_CASES.keys():
		var count := _errors.size()
		if live:
			await _zone_window(id)
		else:
			_zone_rules(id)
		good += int(count == _errors.size())
	print("NATIVE_SKILL_ZONE ", "PASS" if _errors.is_empty() else "FAIL", " ", good, "/",
		LIVE_ZONES.size() if live else ZONE_CASES.size(), " ", "Windows real clicks" if live else "two rule-triggered + six controlled rule frames")
	quit(int(not _errors.is_empty()))


func _make_zone(id: int) -> K:
	var equipment := id in [170, 510]
	var k := _kernel(id, equipment)
	if k == null:
		return null
	if id == 170:
		if not _open_skill(k, id):
			return null
		var d: Dictionary = k.view_for(0).decision
		var cards: Array[int] = [0]
		if not _check(k.submit(0, d.request_id, d.revision, Edit.option_id(cards, -1)).ok, "韩当正常支付装备") or not _engine_pick(k, "yj4_field_peer", -1, 1):
			return null
	elif id == 510:
		if not _engine_pick(k, JieGong.PLAY, -1, -1, JieGong.GONG) or not _engine_pick(k, "b513_gong_cost", 0) or not _engine_pick(k, "b513_gong_peer", -1, 1):
			return null
	else:
		var selected: Array = k._players[1].hand.slice(0, 2)
		if not _check(selected.size() == 2, "%d controlled opponent fixture cards" % id):
			return null
		var equip := int(selected[0])
		var delay := int(selected[1])
		k._players[1].hand.erase(equip)
		k._players[1].hand.erase(delay)
		k._players[1].weapon = equip
		k._cards[equip].type = "zhuge"
		k._players[1].judgment.append({"id": delay, "source": 2, "effect": "lebu"})
		k._cards[delay].type = "lebu"
		k._choice = {}
		var row: Array = ZONE_CASES[id]
		k._new_frame(row[1], {"step": row[2], "source": 0, "target": 1, "effect": row[0]})
		k._pump()
	return k


func _zone_rules(id: int) -> void:
	var k := _make_zone(id)
	if k == null:
		return
	var d: Dictionary = k.view_for(0).decision
	if not _check(d.has("pc_skill_zone") and k.view_for(1).decision.is_empty() and not k._choice.has("pc_skill_zone"),
		"%d actual zone view and no change to replay state" % id):
		return
	var zone: Dictionary = d.pc_skill_zone
	var public_peer: Dictionary = k.view_for(0).players[1]
	var profile: Array = Zone.PROFILES[ZONE_CASES[id][0]]
	_check(zone.spell == profile[0] and zone.flags == profile[4] and zone.target == 1, "%d source spell and zones" % id)
	var can_hand := (int(zone.flags) & Zone.HAND) != 0
	var opaque := true
	for back: Dictionary in zone.hand:
		opaque = opaque and back.keys().size() == 2 and back.has("back")
		opaque = opaque and d.options.any(func(op: Dictionary) -> bool: return op.id == back.id and int(op.card) == -1)
	_check(zone.hand.size() == (int(public_peer.hand_count) if can_hand else 0) and opaque,
		"%d only anonymous backs; no hidden ID or face" % id)
	var forged := d.duplicate(true)
	for op: Dictionary in forged.options:
		if op.action != "pass":
			op.target = 2
			break
	_check(Zone.project(forged, k.view_for(0).players).is_empty(), "%d mismatched target fails closed" % id)
	if id == 170:
		_check(not zone.pass.is_empty() and _engine_pick(k, "pass") and k.view_for(0).decision.get("kind") == "play",
			"韩当的后续选区可取消")
		_check(Replay.validate_replay(k.replay_record(), true).ok, "韩当取消分支回放")
		print("NATIVE_ZONE_RULE ", id, " spell=", zone.spell, " flags=", zone.flags)
		return
	var pick: Dictionary = {}
	var discard: int
	if id == 510:
		pick = zone.hand[0]
		discard = -1
	elif id in [699, 440]:
		_check(zone.judge.size() == 1 and zone.equip.has("weapon"), "%d public equipment and judge both offered" % id)
		pick = zone.judge[0]
		discard = int(pick.face.id)
	else:
		_check(zone.judge.is_empty() and zone.equip.has("weapon"), "%d forbidden judgment not offered" % id)
		pick = zone.equip.weapon
		discard = int(pick.face.id)
	var before := int(k._players[1].hand.size())
	var hash_before := k.fingerprint()
	if zone.pass.is_empty():
		_check(not k.submit(0, d.request_id, d.revision, "pass:-1:-1::").ok and k.fingerprint() == hash_before,
			"%d mandatory picker cannot pass" % id)
	if not _check(k.submit(0, d.request_id, d.revision, pick.id).ok and k.audit_zones().is_empty(), "%d unchanged legal receipt settles" % id):
		return
	if id == 510:
		_check(k._players[1].hand.size() == before - 1, "界韩当实际弃对方一张暗手牌")
		_check(Replay.validate_replay(k.replay_record(), true).ok, "界韩当匿名回执分支回放")
	elif id == 339:
		_check(discard in k._players[1].hand and int(k._players[1].weapon) < 0, "安国返还装备而不是弃置")
	elif id == 620:
		_check(discard in k._players[0].hand and int(k._players[1].weapon) < 0, "谋断粮获得装备而不是弃置")
	else:
		_check(discard in k._discard, "%d actually discards selected public card" % id)
	print("NATIVE_ZONE_RULE ", id, " spell=", zone.spell, " flags=", zone.flags)


func _zone_window(id: int) -> void:
	var k := _make_zone(id)
	if k == null:
		return
	var d: Dictionary = k.view_for(0).decision
	if not _check(d.has("pc_skill_zone"), "%d true zone request available" % id):
		return
	var zone: Dictionary = d.pc_skill_zone
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	root.add_child(host)
	_submitted = 0
	_rejected = 0
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(request: int, revision: int, key: String) -> void:
		_submitted += 1
		if not host.local_choice(request, revision, key):
			_rejected += 1)
	host._begin_live(k, A.EIGHT)
	for _i in 10:
		await process_frame
	var picker = table._zone_picker
	var title := "game_skill_tittle_%d.png" % int(zone.spell)
	if _check(picker != null and picker.visible and picker.name == "SourceZonePicker" and picker._title.texture != null
			and picker._title.texture.resource_path.ends_with(title) and table._flow.get_child_count() == 0,
			"%d real dialog, native title, no label buttons" % id):
		var expected := int((int(zone.flags) & Zone.HAND) != 0) + int((int(zone.flags) & Zone.EQUIP) != 0) + int((int(zone.flags) & Zone.JUDGE) != 0)
		_check(picker._groups.size() == expected and (picker._skill_cancel != null) == (not String(zone.pass).is_empty()),
			"%d native zones and only offered cancel" % id)
		if id == 699:
			_check(picker.get_node("EquipmentZone").position.y == picker.get_node("JudgmentZone").position.y,
				"装备和判定同一行")
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(_out.path_join("%d-region.png" % id)) == OK,
			"%d capture native dialog" % id)
		var before := _physical(k)
		if id == 170:
			await _press(picker._skill_cancel)
			_check(before == _physical(k), "实际取消不动一张区域牌")
		elif id == 510:
			await _press(picker.get_node("HandZone/ZoneBack_0"))
			_check(before != _physical(k), "实际点击匿名牌背立即结算")
		else:
			var pick: Dictionary = zone.equip.weapon if id == 339 else zone.judge[0]
			var path: String = "EquipmentZone" if id == 339 else "JudgmentZone"
			await _press(picker.get_node("%s/ZoneFace_%d" % [path, int(pick.face.id)]))
			_check(before != _physical(k), "真实装备／判定牌点击即结算")
		_check(_submitted == 1 and _rejected == 0 and not picker.visible and not k.view_for(0).decision.has("pc_skill_zone"),
			"%d one accepted input closes the dialog" % id)
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame
