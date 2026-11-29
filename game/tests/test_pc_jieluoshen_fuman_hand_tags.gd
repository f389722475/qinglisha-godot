extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Ordinary military-8 fixtures; all skill triggers are real game commands.
const E := preload("res://rules/pc_native_sp_exchange_rules.gd")


func open_tag_match(hero: int, prints: Dictionary, giver_on_right := false) -> bool:
	var roster := [hero, 3, 9, 10, 14, 19, 25, 28]
	var roles := M.roles(M.EIGHT)
	if giver_on_right:
		roster[0] = 3
		roster[1] = hero
		var state: String = roles[0]
		roles[0] = roles[1]
		roles[1] = state
	var names := roster.map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(prints.get(id, ["heart", id % 13 + 1, "sha" if giver_on_right else "shan"]))
	k = K.new()
	return check(k.start_military_hero_batch(81, names[0], M.EIGHT,
		{"roles": roles, "heroes": names, "deck": deck}, H.REVISION_B5_V1), "natural military-8 fixture %d" % hero)


func open_jie() -> bool:
	return open_tag_match(404, {32: ["spade", 6, "sha"], 33: ["club", 4, "shan"], 34: ["heart", 5, "shan"]})


func check_jie() -> bool:
	return check(projected(0, 32) == [692] and projected(0, 33) == [692] and projected(0, 0).is_empty()
		and projected(1, 32).is_empty() and projected(2, 33).is_empty() and 34 in k._discard
		and not k._public_card(32).has("native_red_tags"), "only black judgment receipts in holder's current hand, not red/ordinary/public/Mou")


func completed_jie() -> void:
	if play("use", 32, 1) and reach(0, "play"):
		check(projected(0, 32).is_empty() and projected(0, 33) == [692], "using one black receipt clears only that physical card")
		if play("end") and reach(1, "play"):
			check(33 in k._players[0].hand and projected(0, 33).is_empty() and k.audit_zones().is_empty()
				and REPLAY.validate_replay(k.replay_record(), true).ok, "same card remains; qualification expires and replay validates")


func offer_fuman(giver: int, receiver: int, id: int) -> bool:
	if not (reach(giver, "play") and play(E.PLAY) and reach(giver, E.ASK, "pay_single")):
		return false
	return check(submit(EDIT.option_id([id], receiver)).ok and reach(giver, "play"), "shared real FuMan gift commits one physical card")


func fuman_giver_events() -> int:
	var n := 0
	for event: Dictionary in k.view_for(0).events:
		if event.kind == "skill" and event.get("skill") == E.FU: n += 1
	return n


func verify_hand_rules() -> void:
	if open_jie():
		var invoked := true
		for _i in 3:
			if not play("invoke"):
				invoked = false
				break
		if invoked and reach(0, "play") and check_jie(): completed_jie()

	if open_tag_match(370, {0: ["spade", 6, "sha"]}) and offer_fuman(0, 1, 0):
		check(projected(1, 0) == [360] and projected(0, 0).is_empty() and projected(2, 0).is_empty()
			and not k._public_card(0).has("native_red_tags"), "only present physical ID 0 in the true recipient private view")
		if play("end") and reach(1, "play"):
			var n: int = k._players[0].hand.size()
			check(projected(1, 0) == [360], "starting recipient turn keeps the gift's marker")
			if play("use", 0, 2) and reach(1, "play"):
				check(projected(1, 0).is_empty() and not E.fuman_marked(k, 1, 0) and k._players[0].hand.size() == n + 1
					and k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
					"real use removes tag, gives original donor exactly one draw, replay valid")

	if open_tag_match(370, {0: ["spade", 6, "sha"], 1: ["heart", 1, "juedou"]}) and offer_fuman(0, 1, 0):
		var n := fuman_giver_events()
		if play("use", 1, 1) and reach(1, "duel") and play("respond", 0) and reach(0, "play"):
			check(projected(1, 0).is_empty() and not E.fuman_marked(k, 1, 0) and fuman_giver_events() == n
				and k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
				"Duel response is a true departure, not a use, so giver has no extra draw")


func red_pixels(id: int, label: String, spell: int) -> void:
	var tile := hand(id)
	if not check(tile != null and tile._hand_red_tags == [spell], "real tag on intended hand tile"): return
	await create_timer(0.4).timeout
	var with_tag := await take_photo(label)
	var other := host.current_view().duplicate(true)
	for face: Dictionary in other.hand:
		if face.id == id: face.erase("native_red_tags")
	table.apply_view(other)
	var control := await take_photo(label + "-control")
	if with_tag == null or control == null: return
	var origin := tile.get_global_transform_with_canvas() * (Vector2(0, Tile.FACE.y * 0.5 + 25.0 - 14.5) * tile._unit)
	var span := Vector2i(Vector2(67, 29) * tile._unit)
	var changed := 0
	for y in span.y:
		for x in span.x:
			var at := Vector2i(origin) + Vector2i(x, y)
			if at.x >= 0 and at.y >= 0 and at.x < with_tag.get_width() and at.y < with_tag.get_height():
				changed += int(with_tag.get_pixelv(at) != control.get_pixelv(at))
	print("PC_075_RED_PIXELS ", spell, " ", changed, " at ", origin, " span ", span)
	check(changed > 50 and tile == hand(id) and tile._hand_red_tags.is_empty(), "same reused tile changes actual pixels at the PC slot")
	await publish()


func click_sha(id: int, target: int) -> bool:
	var start_sends := sends
	if not (await click(hand(id)) and await click(table._layout_seats[target].face_hit)):
		return false
	var confirm := button("ConfirmAction")
	return (check(sends == start_sends and confirm != null and not confirm.disabled, "play has a valid portrait; draft has not sent")
		and await click(confirm) and check(sends == start_sends + 1 and accepted, "actual hand and portrait click submit one real card use"))


func verify_jie_window() -> void:
	if not open_jie(): return
	await begin_table()
	await create_timer(1.35).timeout
	var invoked := true
	for _i in 3:
		var old := sends
		var op := offer("invoke")
		var action := button("Action_invoke")
		if action == null and not op.is_empty(): action = button("Action_invoke_%d" % op.id.hash())
		if not (await click(action) and check(sends == old + 1 and accepted, "real optional black/red judgment invoke")):
			invoked = false
			break
	if invoked and check_jie():
		var keep := hand(33)
		await red_pixels(33, "01-jie-two-black-receipts", 692)
		if await click_sha(32, 1) and reach(0, "play"):
			await publish()
			check(hand(32) == null and hand(33) == keep and keep._hand_red_tags == [692], "clicked use removes one while second tile retains its tag")
			if play("end") and reach(1, "play"):
				await publish()
				check(hand(33) == keep and keep._hand_red_tags.is_empty(), "same node clears via natural turn transition")
				await take_photo("02-jie-expired-same-card")
	await end_table()


func verify_fuman_window() -> void:
	if not (open_tag_match(370, {}, true) and reach(1, "play")): return
	var id := int(k._players[1].hand[0])
	if not (offer_fuman(1, 0, id) and play("end") and reach(0, "play")): return
	await begin_table()
	await create_timer(1.35).timeout
	await red_pixels(id, "03-fuman-real-recipient", 360)
	var count: int = k._players[1].hand.size()
	if await click_sha(id, 1) and reach(0, "play"):
		await publish()
		check(hand(id) == null and k._players[1].hand.size() == count + 1 and not k._public_card(id).has("native_red_tags"),
			"actual recipient consumption clears tag and rewards donor once")
		await take_photo("04-fuman-used-no-tag")
	await end_table()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in OS.get_cmdline_user_args() and (capture.is_empty()
		or (capture.is_absolute_path() and root.size == Vector2i(1334, 750) and DisplayServer.get_name() == "Windows")),
		"isolated rule or real Windows 1334x750 fixture"):
		quit(2)
		return
	if capture.is_empty():
		verify_hand_rules()
	else:
		await verify_jie_window()
		await verify_fuman_window()
	print("PC_JIELUOSHEN_FUMAN_HAND_TAGS_PASS" if failures == 0 else "PC_JIELUOSHEN_FUMAN_HAND_TAGS_FAIL")
	quit(int(failures != 0))
