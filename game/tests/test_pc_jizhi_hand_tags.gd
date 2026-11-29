extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Military-8 real use of Wuzhong and separate LuoShen shared-exemption branch.
const Disclose := preload("res://rules/pc_native_mougong_disclose_rules.gd")
const JIZHI := 1214
const PRIOR_TWO_USES := "74b8e0cd5952932993ed90ae5bc9f965a62b6b041e64892e051f02131054d080"
const PRIOR_EXPIRY := "cc397a00dcd74e003e3861262d63372777703b72c05bba048568aa6fe27b4985"


func open_hand_game(hero: int, extra_trick := false) -> bool:
	var names := [hero, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		var trick := id in [0, 1] or (extra_trick and id == 34)
		deck.append(["spade" if hero == 663 else "heart", id % 13 + 1, "wuzhong" if trick else "shan"])
	k = K.new()
	return check(k.start_military_hero_batch(81, names[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": names, "deck": deck}, H.REVISION_B5_V1), "natural military-8: %d" % hero)


func named_ids() -> Array[int]:
	var out: Array[int] = []
	for face: Dictionary in k.view_for(0).hand:
		if JIZHI in face.get("native_red_tags", []):
			out.append(int(face.id))
	return out


func expiry() -> bool:
	return reach(1, "play") and check(34 in k._players[0].hand and projected(0, 34).is_empty(),
		"exact card stays in the hand across the natural turn boundary without the old tag")


func uncounted_other_source() -> void:
	if not (open_hand_game(663) and reach(0, Disclose.ASK, "luo_anchor") and play("choose_peer", -1, 1)):
		return
	# All four participating characters reveal a real black card.
	for _i in 4:
		if decision().get("stage") != "luo_reveal": break
		if not play("select"): return
	if not reach(0, "play"): return
	var exempted: Array = k._hero_turn.get("b13_uncounted", [])
	var separate := not exempted.is_empty()
	for id: int in exempted:
		separate = separate and Disclose.uncounted(k, 0, id) and id in k._players[0].hand and projected(0, id) == [1113]
	check(separate and REPLAY.validate_replay(k.replay_record(), true).ok,
		"LuoShen receipts use their own tag despite sharing the Jizhi hand-limit exemption")


func verify_jizhi_rules() -> void:
	if not (open_hand_game(647) and reach(0, "play") and play("use", 0, 0) and reach(0, "play")):
		return
	check(named_ids() == [34] and projected(0, 35).is_empty() and projected(0, 36).is_empty(),
		"the first Jizhi receipt is distinct from Wuzhong's two ordinary draws")
	if not (play("use", 1, 0) and reach(0, "play")): return
	check(named_ids() == [34, 37] and projected(0, 38).is_empty() and projected(0, 39).is_empty()
		and projected(1, 34).is_empty() and projected(2, 37).is_empty()
		and not k._public_card(34).has("native_red_tags"),
		"repeated draws append just the actual skill receipt; no public physical-card decoration")
	check(k.fingerprint() == PRIOR_TWO_USES, "same 073 gameplay fingerprint after two Jizhi draws")
	if not (play("end") and expiry()): return
	check(k.fingerprint() == PRIOR_EXPIRY, "same 073 gameplay fingerprint after natural expiry")
	check(named_ids().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok and k.audit_zones().is_empty(),
		"replay and physical zone validation after expiry")

	if not (open_hand_game(647, true) and reach(0, "play") and play("use", 0, 0) and reach(0, "play")
			and check(named_ids() == [34], "first real tagged receipt can itself be used")
			and play("use", 34, 0) and reach(0, "play")):
		return
	check(34 not in k._players[0].hand and 34 in k._discard and not k._public_card(34).has("native_red_tags")
		and named_ids() == [37], "actual use removes the old tag while its new skill draw is independently marked")
	uncounted_other_source()


func click_use(id: int) -> bool:
	var n := sends
	if not await click(hand(id)): return false
	var confirm := button("ConfirmAction")
	return (check(sends == n and confirm != null and not confirm.disabled, "card click only selects the legal Wuzhong")
		and await click(confirm) and check(sends == n + 1 and accepted, "one real confirm commits the Wuzhong"))


func compare_red_pixels(tile: Tile, id: int) -> void:
	await create_timer(0.6).timeout
	var real := await take_photo("01-jizhi-two-receipts")
	var control_view := host.current_view().duplicate(true)
	for face: Dictionary in control_view.hand:
		if int(face.id) == id: face.erase("native_red_tags")
	table.apply_view(control_view)
	var control := await take_photo("02-jizhi-pixel-control")
	if real == null or control == null: return
	var origin := tile.get_global_transform_with_canvas() * (Vector2(0, Tile.FACE.y * 0.5 + 25.0 - 14.5) * tile._unit)
	var span := Vector2i(Vector2(67, 29) * tile._unit)
	var count := 0
	for y in span.y:
		for x in span.x:
			var at := Vector2i(origin) + Vector2i(x, y)
			if at.x >= 0 and at.y >= 0 and at.x < real.get_width() and at.y < real.get_height():
				count += int(real.get_pixelv(at) != control.get_pixelv(at))
	print("PC_JIZHI_RED_PIXELS ", count, " at=", origin, " extent=", span)
	check(count > 50 and hand(id) == tile and tile._hand_red_tags.is_empty(),
		"native RED area changes on the same tile; the rest of the state was untouched")
	await publish()


func verify_jizhi_window() -> void:
	if not (open_hand_game(647) and reach(0, "play")): return
	await begin_table()
	await create_timer(1.35).timeout
	if await click_use(0) and await click_use(1):
		await publish()
		var tile := hand(34)
		if check(tile != null and tile._hand_red_tags == [JIZHI] and hand(37)._hand_red_tags == [JIZHI]
				and hand(35)._hand_red_tags.is_empty() and hand(36)._hand_red_tags.is_empty()
				and hand(38)._hand_red_tags.is_empty() and hand(39)._hand_red_tags.is_empty(),
				"only two genuine Jizhi draws receive the original tag"):
			# For the pixel diff, take the last unobscured tagged face.
			await compare_red_pixels(hand(37), 37)
			if play("end") and expiry():
				await publish()
				check(hand(34) == tile and tile._hand_red_tags.is_empty(), "a real turn transition strips the tag without recreating the kept card")
				await take_photo("03-jizhi-expired-same-card")
	await end_table()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in OS.get_cmdline_user_args() and (capture.is_empty()
			or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750))),
			"isolated fixture; absolute 1334x750 capture if graphical"):
		quit(2)
		return
	if capture.is_empty():
		verify_jizhi_rules()
	else:
		await verify_jizhi_window()
	print("PC_JIZHI_1214_HAND_TAG_PASS" if failures == 0 else "PC_JIZHI_1214_HAND_TAG_FAIL")
	quit(int(failures != 0))
