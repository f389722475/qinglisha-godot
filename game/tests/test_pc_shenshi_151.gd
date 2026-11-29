extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## 078 proposed integration fixture. See PARITY-PLAN.md for private adapter contracts.
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const TAG := 151
const ATTACK := 4
const YANG := 0
const ARMOR := 32
const OLD_PRINT := 6


func make_table(legacy := false) -> bool:
	k = K.new()
	if legacy: k._military_form_revision = K.NATIVE_077_CAST_RULES
	var roster := [420, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 150:
		var kind := "sha" if id == ATTACK else "zhuge" if id == 3 else "bagua" if id in [ARMOR, OLD_PRINT] else "shan"
		deck.append(["club" if kind in ["bagua", "zhuge"] else "heart", 1 if kind == "zhuge" else 2, kind])
	return k.start_military_hero_batch(81, roster[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": roster, "deck": deck}, H.REVISION_B5_V1) and reach(0, "play")


func wait_input() -> bool:
	for _i in 60:
		if table._opening == null and table._auto_input_clear(): return true
		await create_timer(0.06).timeout
	return false


func skill_button() -> Control:
	var row: Array = host.current_view().players[0].native_skill_buttons
	for i in row.size():
		if int(row[i].spell) == TAG: return table._standard_skills[i]
	return null


func unchanged(before: Dictionary, count: int) -> bool:
	return int(decision().get("request_id", -1)) == int(before.request_id) 		and int(decision().get("revision", -1)) == int(before.revision) 		and k.replay_record().commands.size() == count


func committed(wire: String, count: int) -> bool:
	var commands: Array = k.replay_record().commands
	return commands.size() == count + 1 and commands.back().option == wire


func advance_turn(retained: bool) -> bool:
	if not (reach(1, "play") and play("end")): return false
	while decision().get("kind") == "discard" and k.waiting_seat() == 1:
		var choices: Array = decision().options.filter(func(o: Dictionary) -> bool:
			return o.action == "discard" and int(o.card) != ARMOR)
		if choices.is_empty() or not submit(choices.front().id).ok: return false
	return reach(2, "play") and ((ARMOR in k._players[1].hand) == retained)


func same_canvas() -> bool:
	return DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750) and capture.is_absolute_path()


func active_and_gift(consume: bool, live: bool) -> bool:
	if not check(make_table(), "native table starts in seat 0 at initial play"): return false
	var before := decision()
	if not check(k._players[0].hand.size() == 6 and k._players[1].hand.size() == 4
			and before.get("pc_material_play", {}).get("shenshi", {}).is_empty()
			and submit(EDIT.option_id([YANG], 1)).get("reason") == "not_offered",
			"self being uniquely max disables the Yang entry and rejects direct material wire"): return false
	if not (play("use", 3, 0) and reach(0,"play") and play("use", ARMOR, 0) and reach(0, "play")): return false
	before = decision()
	var spec: Dictionary = before.get("pc_material_play", {}).get("shenshi", {})
	if not check(k._players[0].hand.size()==4 and k._players[0].armor==ARMOR and k._players[1].hand.size()==4
			and spec.get("min")==1 and spec.get("max")==1 and not spec.get("targets_after_material", false)
			and 1 in spec.get("targets", []) and 0 not in spec.get("targets", [])
			and YANG in spec.get("cards", []) and ARMOR in spec.get("cards", []) and ATTACK not in spec.get("cards", []),
			"actual equip makes maximum hand-count tie; spec contains legal cardboard and target independently"): return false
	var count: int = k.replay_record().commands.size()
	if not check(submit(EDIT.option_id([ATTACK], 1)).get("reason")=="not_offered"
			and submit(EDIT.option_id([YANG], 0)).get("reason")=="not_offered"
			and unchanged(before,count), "reject arbitrary other hand IDs and self before any transfer"): return false
	var wire := EDIT.option_id([YANG],1)
	if live:
		await begin_table()
		if not await wait_input(): return false
		await click(skill_button())
		if not check(sends == 0 and unchanged(before,count) and table._skill_input.mode == "material_edit" and button("ConfirmAction").disabled,
				"tap skill enters ordinary shared material+portrait draft without room receipt"): return false
		await click(table._layout_seats[1].face_hit)
		if not check(table._skill_input.seat==1 and button("ConfirmAction").disabled,
				"legal recipient can be tapped before a physical card"): return false
		await click(table._layout_seats[0].equipment.get_node("Armor"))
		if not check(not button("ConfirmAction").disabled and ARMOR in table._skill_input.picked
				and button("Action_end")==null and unchanged(before,count),
				"actual equipped Armor is legal as Yang draft material"): return false
		await take_photo("01-shenshi-yang-private-equipment-draft")
		await click(button("SkillCancel"))
		if not check(unchanged(before,count) and table._skill_input.mode.is_empty() and k._players[0].armor==ARMOR
				and not k._players[0].get("v5_shenshi_yin",false), "local cancel drops entire draft cleanly"): return false
		await click(skill_button())
		await click(hand(YANG))
		await click(table._layout_seats[1].face_hit)
		await take_photo("02-shenshi-yang-hand-confirm")
		await click(button("ConfirmAction"))
		if not check(sends==1 and accepted and committed(wire,count), "one mouse confirmation issues precisely the combined wire"): return false
	elif not submit(wire).ok:
		return false
	if not check(reach(0,"play") and YANG in k._players[1].hand and ARMOR==k._players[0].armor
			and k._players[0].v5_shenshi_yin and k._v5_state.get("shenshi_gifts",[]).is_empty(),
			"one combined command gives physical Yang, flips to Yin, no watch membership"): return false
	if not (reach(1,"play") and play("use",ATTACK,0) and reach(0,Ledger.ASK,"review")): return false
	before = decision()
	count = k.replay_record().commands.size()
	if not check(not before.has("private_read") and k.view_for(2).decision.is_empty()
			and offer("invoke",-1,1).get("card") == -1 and not offer("pass").is_empty(),
			"source authorization has no secret read face, allows decline"): return false
	wire = String(offer("invoke",-1,1).id)
	if live:
		await publish()
		if not await wait_input(): return false
		await take_photo("03-shenshi-yin-authorization")
		await click(button("ConfirmAction"))
		if not check(committed(wire,count),"Yin authorization commits one invoke, does not choose any owned card"): return false
	elif not submit(wire).ok:
		return false
	before = decision()
	var read_ids: Array = before.get("private_read", []).map(func(c: Dictionary) -> int: return int(c.id))
	if not check(before.get("stage")=="inspect" and before.get("private_read_owner")==1
			and YANG in read_ids and OLD_PRINT in read_ids and ARMOR not in read_ids
			and not before.has("private_card_action") and k.view_for(2).decision.is_empty(),
			"separate read-only request contains actual opponent hand only, never own equipment or bystander"): return false
	var done := offer("shen_read_done")
	if not check(not done.is_empty() and before.options.size()==1, "private inspection has one room-driven continuation, not a selectable card"): return false
	if live:
		await publish()
		var zone: Control = table._zone_picker
		if not check(zone != null and zone.visible and int(zone._skill_zone.get("spell",0))==TAG
				and zone._title.texture != null and zone._title.texture.get_size()==Vector2(105,45)
				and zone._title.texture.resource_path.ends_with("game_skill_tittle_151.png")
				and zone._groups.size()==1 and zone._groups[0].tiles.size()==read_ids.size()
				and zone._yin_clock != null and zone._yin_clock.visible and not table._self_timebar.visible
				and button("ConfirmAction")==null, "actual title, one hand-only read strip and its own clock; no fabricated confirmation"): return false
		count = k.replay_record().commands.size()
		await click(zone._groups[0].tiles[0])
		if not check(unchanged(before,count), "clicking a private read face does not issue a choice"): return false
		await take_photo("04-shenshi-yin-private-read-only")
		# Exercise the real room timer handler after capturing the timed view.
		# No wall-clock claim about the official FLAG2->FLAG1 transition.
		host._tick()
		host._timer.stop()
		if not check(committed(done.id,count),"local timeout handler advances exactly the designated read-stage request"): return false
	elif not submit(done.id).ok: return false
	before = decision()
	count = k.replay_record().commands.size()
	if not check(before.get("stage")=="gift" and not before.has("private_read")
			and offer("pass").is_empty() and offer("select",ARMOR).get("card")==ARMOR,
			"gift is a separate mandatory request, and an actual equipped sleeve is legal"): return false
	wire = String(offer("select",ARMOR).id)
	if live:
		await publish()
		if not await wait_input(): return false
		if not check((table._zone_picker==null or not table._zone_picker.visible)
				and button("SkillCancel")==null and button("ConfirmAction").disabled,
				"FLAG1 owns separate confirm with no Cancel and no read overlay"): return false
		await click(table._layout_seats[0].equipment.get_node("Armor"))
		if not check(not button("ConfirmAction").disabled and unchanged(before,count)
				and k._players[0].armor==ARMOR, "selected equipment still stays in its real slot until confirm"): return false
		await take_photo("05-shenshi-yin-equipped-gift-confirm")
		await click(button("ConfirmAction"))
		if not check(committed(wire,count), "actual Yin confirm emits a unique physical gift receipt"): return false
		await end_table()
	elif not submit(wire).ok:
		return false
	if not check(k._players[0].armor == -1 and ARMOR in k._players[1].hand and projected(1,ARMOR)==[TAG]
			and projected(1,OLD_PRINT).is_empty() and projected(1,YANG).is_empty()
			and projected(0,ARMOR).is_empty() and not k._public_card(ARMOR).has("native_red_tags"),
			"only receiver's actual Yin armor gets private red tag, not twin, Yang or public face"): return false
	var before_count: int = k._players[0].hand.size()
	if consume:
		if not (reach(1,"play") and play("use",ARMOR,1)): return false
		if not check(k._players[1].armor==ARMOR and projected(1,ARMOR).is_empty(),"receiver really installs armor and cleans mark instead of keeping it"): return false
	if not advance_turn(not consume): return false
	return check(projected(1,ARMOR).is_empty() and k._v5_state.get("shenshi_gifts",[]).is_empty()
		and k._players[0].hand.size() == (before_count if consume else maxi(before_count,4))
		and k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(),true).ok,
		"end-of-turn cleans exact retained ID or spent armor and regular replay preserves both outcomes")


func recipient_fixture() -> bool:
	k = K.new()
	var roster := [3, 420, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 150:
		var kind := "sha" if id == 0 else "zhuge" if id == 7 else "bagua" if id in [2,34] else "shan"
		deck.append(["club" if kind in ["bagua", "zhuge"] else "heart", 1 if kind == "zhuge" else 2, kind])
	if not (k.start_military_hero_batch(81, roster[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": roster, "deck": deck}, H.REVISION_B5_V1)
		and reach(1,"play") and play("use",7,1) and reach(1,"play") and play("use",34,1)
		and reach(1,"play") and submit(EDIT.option_id([4],0)).ok and reach(0,"play")
		and play("use",0,1) and reach(1,Ledger.ASK,"review") and play("invoke",-1,0)
		and reach(1,Ledger.ASK,"inspect") and play("shen_read_done")
		and reach(1,Ledger.ASK,"gift") and play("select",34) and reach(0,"play")):
		return false
	return check(projected(0,34)==[TAG] and projected(0,2).is_empty() and projected(0,4).is_empty() and projected(1,34).is_empty()
		and 2 in k._players[0].hand and 34 in k._players[0].hand and k._cards[2].type==k._cards[34].type
		and k._cards[2].suit==k._cards[34].suit and k._cards[2].rank==k._cards[34].rank,
		"mirrored natural fixture: real local receiver has a marked Armor and an identical unmarked Armor")


func recipient_pixels() -> bool:
	if not recipient_fixture(): return false
	await begin_table()
	if not await wait_input(): return false
	var tile := hand(34)
	var twin := hand(2)
	var art := Tile._red_tag_textures.get(TAG) as Texture2D
	if not check(tile != null and twin != null and tile._hand_red_tags==[TAG] and twin._hand_red_tags.is_empty()
			and tile!=twin and art!=null and art.get_size()==Vector2(67,29) and art.resource_path.ends_with("card_tag_151.png"),
			"actual own row paints original RED on one physical card and not its identical twin"): return false
	var view := host.current_view()
	var natural := await take_photo("06-shenshi-recipient-red-natural")
	var plain_view := view.duplicate(true)
	for face: Dictionary in plain_view.hand:
		if int(face.id)==34: face.erase("native_red_tags")
	table.apply_view(plain_view)
	await create_timer(0.10).timeout
	var plain := await take_photo("07-shenshi-recipient-same-node-control")
	var origin := Vector2i(tile.get_global_transform_with_canvas() * (Vector2(0,Tile.FACE.y * 0.5 + 25.0 - 14.5) * tile._unit))
	var span := Vector2i((art.get_size() * tile._unit).ceil())
	var changed := 0
	for y in span.y:
		for x in span.x:
			var at := origin + Vector2i(x,y)
			if Rect2i(Vector2i.ZERO,natural.get_size()).has_point(at):
				changed += int(natural.get_pixelv(at)!=plain.get_pixelv(at))
	print("PC_SHENSHI_151_RED_PIXELS ",changed," origin=",origin," extent=",span)
	if not check(changed>=30 and hand(34)==tile and hand(2)==twin and tile._hand_red_tags.is_empty()
			and twin._hand_red_tags.is_empty(),"native RED differs at original slot with both physical nodes retained"): return false
	await publish()
	if not check(hand(34)==tile and tile._hand_red_tags==[TAG] and twin._hand_red_tags.is_empty(),
			"restoring actual kernel view restores only the authorized mark"): return false
	var count: int = k.replay_record().commands.size()
	var use := offer("use",34,0)
	if not check(not use.is_empty(), "local receiver is legally able to equip the tracked Armor"): return false
	await click(tile)
	if k.replay_record().commands.size()==count:
		await click(button("ConfirmAction"))
	if not check(committed(use.id,count) and k._players[0].armor==34 and projected(0,34).is_empty() and hand(34)==null,
			"actual local receipt moves armor out of hand and removes only the watched Tile"): return false
	await take_photo("08-shenshi-recipient-equipped-no-tag")
	await end_table()
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(),true).ok,"recipient-side true sequence is replayable")


func legacy_path() -> bool:
	return check(make_table(true) and play(Ledger.PLAY,-1,1) and reach(0,Ledger.ASK,"strike")
		and play("select",YANG) and YANG in k._players[1].hand
		and REPLAY.validate_replay(k.replay_record(),true).ok,
		"077 legacy replay still accepts the prior split sequence even when self was uniquely max")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	var live := not capture.is_empty()
	if not check("--isolated-prefs" in OS.get_cmdline_user_args() and (not live or same_canvas()),
			"separate prefs and optional Windows 1334x750"): quit(1); return
	if not legacy_path() or not await active_and_gift(false,live) or not await active_and_gift(true,false) \
			or (not await recipient_pixels() if live else not recipient_fixture()):
		quit(1); return
	print("PC_SHENSHI_151_", "WINDOW_PASS" if live else "RULES_PASS")
	quit(0)
