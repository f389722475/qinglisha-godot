extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Native-size input test: two real paid activations with the same suit.
const Bureau := preload("res://rules/pc_native_sp4_bureau_rules.gd")
const SuitPicker := preload("res://presentation/original_pc/table/fanjian_picker.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in OS.get_cmdline_user_args() and capture.is_absolute_path()
		and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750),
		"isolated 1334x750 Windows viewport"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	var good := await _walk()
	if is_instance_valid(host): await end_table()
	print("PC_BINGDE_088_WINDOW_", "PASS" if good and failures == 0 else "FAIL")
	quit(int(not good or failures > 0))


func _walk() -> bool:
	var heroes := [908, 3, 9, 10, 14, 19, 25, 26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 136:
		deck.append(["club" if id in [0, 1] else "heart", id % 13 + 1, "qinggang" if id == 0 else "shan"])
	k = K.new()
	if not (check(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {"roles": M.roles(M.EIGHT),
		"heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "real BingDe military fixture")
		and reach(0, "play") and play("use", 0) and reach(0, "play")): return false
	await begin_table()
	if not await _arm_cost(): return false
	var starting_hand: int = k.view_for(0).hand.size()
	var frozen := k.fingerprint()
	if not (await click(hand(1)) and check(hand(1).selected and not button("ConfirmAction").disabled
		and frozen == k.fingerprint() and not table._fanjian_open() and sends == 1,
		"physical hand draft neither discards nor opens the suit dialog")
		and await click(hand(1)) and check(button("ConfirmAction").disabled, "hand pick can be undone locally")
		and await click(hand(1))): return false
	await take_photo("01-bingde-real-discard-draft")
	if not await click(button("ConfirmAction")): return false
	var dlg: SuitPicker = table._fanjian
	if not check(sends == 2 and accepted and 1 in k._discard and k.view_for(0).hand.size() == starting_hand - 1
		and k.view_for(1).decision.is_empty() and dlg != null and dlg.visible and dlg.name == "PCBingDe1631"
		and dlg._title.texture.resource_path.ends_with("game_skill_tittle_1631.png")
		and dlg._tip.text == "请选择1种花色" and dlg._clock.visible and not table._self_timebar.visible
		and not dlg._declare_cancel.visible and not table._flow.visible and _suits(dlg) == SuitPicker.SUITS,
		"only confirmed cost opens the original mandatory four-suit art and its sole timer"): return false
	await take_photo("02-bingde-native-four-suits")
	if not (await click(dlg.get_node("SpellTitleBand/Suit_club")) and check(sends == 3 and accepted and not dlg.visible
		and k.view_for(0).hand.size() == starting_hand,
		"one image click draws the counted club and matching cost permits the next activation")): return false
	if not await _arm_cost(): return false
	var gear: Button = table._layout_seats[0].equipment.get_node_or_null("Weapon") as Button
	if not check(gear != null and not gear.disabled and hand(0) == null,
		"the second cost is selected in the real equipment slot, with no duplicate hand tile"): return false
	frozen = k.fingerprint()
	if not (await click(gear) and check(sends == 4 and frozen == k.fingerprint()
		and int(k._players[0].weapon) == 0 and not button("ConfirmAction").disabled,
		"equipped material is also only a draft until confirm")
		and await click(button("ConfirmAction"))): return false
	if not check(sends == 5 and accepted and int(k._players[0].weapon) == -1 and 0 in k._discard
		and dlg.visible and _suits(dlg) == ["heart", "diamond", "spade"]
		and dlg._buttons[1].get_global_rect().get_center().x == root.size.x * 0.5,
		"spent club is removed, original three remaining images re-center"): return false
	await take_photo("03-bingde-used-suit-removed")
	if not (await click(dlg.get_node("SpellTitleBand/Suit_heart")) and check(sends == 6 and accepted and not dlg.visible
			and offer(Bureau.PLAY).is_empty() and k.audit_zones().is_empty()
			and REPLAY.validate_replay(k.replay_record(), true).ok,
		"single second suit receipt ends BingDe on mismatch; physical zones and strict replay pass")): return false
	return true


func _arm_cost() -> bool:
	var rail := table.get_node("SkillArea")
	for child: Node in rail.get_children():
		if child is Button and child.text == "秉德" and not child.disabled:
			if not await click(child): return false
			var confirm := button("ConfirmAction")
			return check(SuitPicker.is_bing_de(decision(), "bing_cost") and _skill_announcements() == (0 if sends == 1 else 1)
				and not table._fanjian_open() and confirm != null and confirm.disabled,
				"skill reaches unpaid stock discard choice, no suit or committed skill")
	return check(false, "active 1631 skill rail")


func _skill_announcements() -> int:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "skill" and e.get("skill") == Bureau.BING).size()


func _suits(dlg: SuitPicker) -> Array[String]:
	var result: Array[String] = []
	for b: TextureButton in dlg._buttons:
		if b.is_visible_in_tree(): result.append(String(b.name).trim_prefix("Suit_"))
	return result
