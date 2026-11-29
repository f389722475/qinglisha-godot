extends "res://tests/test_native_skill_zone_followups.gd"

const Frontier := preload("res://rules/pc_native_star_frontiers.gd")
const Tian := preload("res://rules/pc_native_shi_tianfeng_rules.gd")
const TILE := preload("res://presentation/original_pc/hand/card_tile.gd")
const VARIANTS := {610: [983, Frontier.YI, "gear", Zone.EQUIP], 841: [1410, Tian.GENG, "geng_strip", 7]}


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
	var passed := 0
	for hero: int in VARIANTS:
		var count := _errors.size()
		if live:
			await _variant_window(hero)
		else:
			_variant_rules(hero)
		passed += int(count == _errors.size())
	print("NATIVE_SKILL_ZONE_VARIANTS ", "PASS" if _errors.is_empty() else "FAIL", " ", passed, "/", VARIANTS.size(),
		" ", "Windows actual clicks" if live else "military rules and old replay receipts")
	quit(int(not _errors.is_empty()))


func _variant_start(hero: int, richest := false) -> K:
	var k := K.new()
	var hs := [hero, 4, 5, 7, 8, 9, 10, 3].map(func(n: int) -> String: return R.key(n))
	var roles := A.roles(A.EIGHT)
	roles[PEER] = "zhu"
	roles[0] = "nei"
	var deck := []
	var opening := [["club", 1, "zhuge"], ["club", 1, "baiyin"], ["heart", 3, "tao"], ["heart", 3, "tao"],
		["club", 3, "guohe"], ["club", 4, "guohe"], ["heart", 6, "lebu"],
		["spade", 5, "sha"] if hero == 610 else ["spade", 6, "guohe"]]
	for i in 96:
		deck.append(opening[i].duplicate() if i < opening.size() else ["heart", 3, "tao"])
	if not _check(k.start_military_hero_batch(SEED, hs[0], A.EIGHT, {"heroes": hs, "roles": roles, "deck": deck},
			R.REVISION_B5_V1), "real military seed %d for %d" % [SEED, hero]) or not _followup_wait_play(k, PEER):
		return null
	for equipment: int in [0, 1]:
		if not _followup_submit(k, PEER, "use", {"card": equipment, "target": PEER}):
			return null
	if (not _followup_submit(k, PEER, "end") or not _followup_wait_play(k, 0)
			or not _followup_submit(k, 0, "use", {"card": 6, "target": PEER})):
		return null
	if not _check(k._players[PEER].weapon == 0 and k._players[PEER].armor == 1
			and k._players[PEER].judgment.size() == 1, "both equipment cards and real judgment are public before the trigger"):
		return null
	if hero == 610:
		if not _followup_submit(k, 0, "use", {"card": 7, "target": PEER}):
			return null
	else:
		if not _followup_submit(k, 0, Tian.PLAY):
			return null
		var gifts := []
		for id: int in k._players[0].hand:
			if k._cards[id].type == "tao":
				gifts.append(id)
		if (not _check(gifts.size() == 2, "two real hand cards for the gift")
				or not _followup_submit(k, 0, "select", {"card": gifts[0]})
				or not _followup_submit(k, 0, "select", {"card": gifts[1]}) or not _followup_submit(k, 0, "commit")
				or not _followup_submit(k, 0, "choose_peer", {"target": PEER})):
			return null
		if not richest:
			for id: int in [4, 5, 7]:
				if not _followup_submit(k, 0, "use", {"card": id, "target": PEER}):
					return null
				if k.view_for(0).decision.get("stage") == "si_options" and not _followup_submit(k, 0, "pass"):
					return null
				if not _followup_submit(k, 0, "hidden", {"target": PEER}):
					return null
		if not _followup_submit(k, 0, "end"):
			return null
	return k


func _variant_context(k: K, hero: int) -> Dictionary:
	var v := k.view_for(0)
	var d: Dictionary = v.decision
	var row: Array = VARIANTS[hero]
	var zone: Dictionary = d.get("pc_skill_zone", {})
	var yishi := hero == 610
	if not _check(d.get("effect") == row[1] and d.get("stage") == row[2] and not zone.is_empty()
			and zone.spell == row[0] and zone.target == PEER and zone.flags == row[3] and zone.get("clock", false)
			and zone.has("invoke_pass") == yishi and zone.get("equip_center", false) == yishi and zone.pass.is_empty()
			and k.view_for(PEER).decision.is_empty() and not k._choice.has("pc_skill_zone"),
			"%d only the owning decision uses this private exact-scope variant" % hero):
		return {}
	if not _check(zone.equip.has("weapon") and zone.equip.has("armor") and zone.equip_order == [0, 1, 3, 2, 4],
			"%d public native equipment wells include both face IDs and source mount ordering" % hero):
		return {}
	var picked: Dictionary = zone.equip.weapon if yishi else zone.judge[0]
	var by_id := {}
	for o: Dictionary in d.options:
		by_id[o.id] = o
	if not _check(by_id.has(picked.id), "%d projection preserves existing replay receipt" % hero):
		return {}
	var o: Dictionary = by_id[picked.id]
	if yishi:
		_check(zone.hand.is_empty() and zone.judge.is_empty() and o.action == "b11_yi_take" and o.target == -1
				and o.card == 0 and by_id[zone.invoke_pass].action == "pass", "983: equipment-only, id 0 is valid, old targetless receipt")
	else:
		var opaque: bool = not zone.hand.is_empty() and zone.hand.size() == v.players[PEER].hand_count
		for back: Dictionary in zone.hand:
			opaque = (opaque and back.keys().size() == 2 and back.has("back") and by_id.has(back.id)
					and by_id[back.id].card == -1 and by_id[back.id].action == "hidden")
		_check(opaque and o.action == "remove_judgment" and o.target == PEER and o.skill == Tian.GENG
				and String(o.id).ends_with(":shi_ganggeng"), "1410: opaque hand and exact skill-specific judgment receipt")
	var bad := d.duplicate(true)
	for forged: Dictionary in bad.options:
		if forged.id == picked.id:
			forged.card = 6 if yishi else 0
			break
	_check(Zone.project(bad, v.players).is_empty(), "%d a visible card in the wrong zone cannot become selectable" % hero)
	return {"d": d, "zone": zone, "picked": picked}


func _variant_result(k: K, hero: int, receipt: String, start_hp: int, cancel := false) -> void:
	var zone_closed: bool = not k.view_for(0).decision.has("pc_skill_zone")
	var p: Dictionary = k._players[PEER]
	_check(zone_closed and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(), true).ok,
			"%d exact natural command history reproduces with no repeated chooser" % hero)
	if hero == 610:
		_check((int(p.hp) == start_hp - 1 and int(p.weapon) == 0 and 0 not in k._players[0].hand) if cancel else
			(int(p.hp) == start_hp and int(p.weapon) == -1 and 0 in k._players[0].hand),
			"义释: decline lets one damage through; choosing weapon prevents one damage and transfers only selected equipment")
	else:
		_check(int(p.weapon) == 0 and int(p.armor) == 1 and p.judgment.is_empty() and 6 in k._discard
				and 6 not in k._players[0].hand, "刚鲠: selected judgment is discarded, not acquired by actor")
	print("NATIVE_ZONE_VARIANT hero=", hero, " spell=", VARIANTS[hero][0], " target=", PEER,
		" receipt=", receipt, " hp=", p.hp, " cancel=", cancel)


func _variant_rules(hero: int) -> void:
	var k := _variant_start(hero)
	if k == null:
		return
	var context := _variant_context(k, hero)
	if context.is_empty():
		return
	var d: Dictionary = context.d
	var picked: Dictionary = context.picked
	var initial := k.fingerprint()
	_check(not k.submit(PEER, d.request_id, d.revision, picked.id).ok
			and not k.submit(0, d.request_id, d.revision, picked.id + ":forged").ok
			and k.fingerprint() == initial, "%d wrong seat and forged tokens cannot mutate state" % hero)
	var hp := int(k._players[PEER].hp)
	if _check(k.submit(0, d.request_id, d.revision, picked.id).ok, "%d old receipt settles" % hero):
		_variant_result(k, hero, picked.id, hp)
	var other := _variant_start(hero, hero == 841)
	if other == null:
		return
	if hero == 610:
		var at := _variant_context(other, hero)
		if not at.is_empty() and _check(other.submit(0, at.d.request_id, at.d.revision, at.zone.invoke_pass).ok, "old decline accepted"):
			_variant_result(other, hero, at.zone.invoke_pass, hp, true)
	else:
		_check(not other.view_for(0).decision.has("pc_skill_zone") and other._players[PEER].judgment.size() == 1
				and other._players[0].hand.size() == 4 and Replay.validate_replay(other.replay_record(), true).ok,
				"刚鲠 only draws on the separate most-hand branch")


func _variant_window(hero: int) -> void:
	await _variant_click(hero, false)
	if hero == 610:
		await _variant_click(hero, true)


func _variant_click(hero: int, cancel: bool) -> void:
	var k := _variant_start(hero)
	if k == null:
		return
	var context := _variant_context(k, hero)
	if context.is_empty():
		return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds = 25
	root.add_child(host)
	var receipts: Array[String] = []
	_rejected = 0
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(request: int, revision: int, key: String) -> void:
		receipts.append(key)
		if not host.local_choice(request, revision, key):
			_rejected += 1)
	host._begin_live(k, A.EIGHT)
	for _i in 10:
		await process_frame
	var hp := int(k._players[PEER].hp)
	if hero == 610:
		_check((table._zone_picker == null or not table._zone_picker.visible)
				and table._prompt.text.begins_with("你可发动义释，令本次伤害-1"), "983: native invoke question before showing any equipment")
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(_out.path_join("983-invoke.png")) == OK, "capture the 义释 invocation")
		if cancel:
			await _press(table._flow.get_node_or_null("ZoneInvokeDecline"))
			_check(receipts == [context.zone.invoke_pass] and _rejected == 0, "real decline uses the original pass receipt")
			_variant_result(k, hero, context.zone.invoke_pass, hp, true)
		else:
			var before := k.fingerprint()
			await _press(table._flow.get_node_or_null("ConfirmAction"))
			_check(k.fingerprint() == before and receipts.is_empty(), "first confirm only opens the picker: equipment and damage still pending")
	if not cancel:
		var picker = table._zone_picker
		if _check(picker != null and picker.visible and picker.name == "SourceZonePicker", "%d actual zone picker" % hero):
			var title: Texture2D = picker._title.texture
			_check(title != null and title.resource_path.ends_with("game_skill_tittle_%d.png" % context.zone.spell)
					and picker._skill_cancel == null and picker._multi_confirm == null
					and picker._yin_clock != null and picker._yin_clock.visible and table._flow.get_child_count() == 0,
					"%d source title, countdown, no cancel/confirm/buttons" % hero)
			var group := "EquipmentZone" if hero == 610 else "JudgmentZone"
			var wanted: Dictionary = context.picked
			if hero == 610:
				var equipment: Control = picker.get_node("EquipmentZone")
				var x: float = picker.size.x * 0.5 - 4.0 * (TILE.FACE.x + 2.0) + 2.0
				_check(picker._groups.size() == 1 and is_equal_approx(equipment.position.x, x),
						"983 equip-only, exact native isEquipCenter anchor")
			else:
				var equipment: Control = picker.get_node("EquipmentZone")
				var judgment: Control = picker.get_node("JudgmentZone")
				_check(picker._groups.size() == 3 and equipment.position.y == judgment.position.y
						and is_equal_approx(judgment.position.x - equipment.position.x, 5.0 * TILE.FACE.x + 83.0),
						"1410 source same-row spacing and no label overlap")
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png(_out.path_join("%d-zone.png" % context.zone.spell)) == OK,
					"capture %d actual zone picker" % hero)
			await _press(picker.get_node_or_null("%s/ZoneFace_%d" % [group, wanted.face.id]))
			_check(receipts == [wanted.id] and _rejected == 0 and not picker.visible,
					"%d one actual card click emits only the old receipt" % hero)
			_variant_result(k, hero, wanted.id, hp)
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame
