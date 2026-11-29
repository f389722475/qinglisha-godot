extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Native-size viewport input against real forms29 military-8 decisions.
const Sun := preload("res://rules/pc_native_zhi_ordinances.gd")
var _sent: Array[String] = []


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in OS.get_cmdline_user_args() and capture.is_absolute_path()
		and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750),
		"isolated real 1334x750 Windows viewport"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	var ok := await _pick_grant_and_clear()
	if is_instance_valid(host): await end_table()
	if ok: ok = await _pick_double()
	if is_instance_valid(host): await end_table()
	print("PC_SUN_SHAO_089_WINDOW_", "PASS" if ok and failures == 0 else "FAIL")
	quit(int(not ok or failures > 0))


func _boot() -> bool:
	var roster := [546, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 136:
		var kind: String = {4: "sha", 5: "sha", 120: "wuzhong", 121: "guohe", 122: "wuxie"}.get(id, "shan")
		deck.append(["heart" if id % 2 == 0 else "club", id % 13 + 1, kind])
	k = K.new()
	return (check(k.start_military_hero_batch(81, roster[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": roster, "deck": deck}, H.REVISION_B5_V1)
		and k._native_089_skill_cast_rules(), "real seeded Sun Shao game with native Sun rule gate")
		and reach(0, Sun.ASK, "setup_mode"))


func _start_window() -> void:
	_sent.clear()
	await begin_table()
	table.choice_requested.connect(func(_request: int, _rev: int, wire: String) -> void: _sent.append(wire))


func _stamp() -> Vector2i:
	return Vector2i(int(decision().get("request_id", -1)), int(decision().get("revision", -1)))


func _still(at: Vector2i, hash_before: String, count: int, note: String) -> bool:
	return check(at == _stamp() and hash_before == k.fingerprint() and sends == count, note)


func _option(id: int) -> Control:
	return table.find_child("DaoShuOption_%d" % id, true, false) as Control


func _face(seat_index: int) -> Control:
	return table._layout_seats[seat_index].face_hit


func _dialog_open(panel: Control) -> bool:
	return panel != null and panel.is_visible_in_tree()


func _controls() -> Array[Button]:
	return [button("NativeOption_SunFubi_grant"), button("NativeOption_SunFubi_double"),
		button("NativeOption_SunFubi_pass")]


func _choose_start() -> bool:
	var stamp := _stamp()
	var hash_before := k.fingerprint()
	var d: Control = table._sun_effects
	if not check(_dialog_open(d) and d._title.texture.resource_path.ends_with("_1675.png")
		and d._buttons.size() == 4 and not d._cancel.visible and d._clock.visible
		and not table._self_timebar.visible and k.view_for(1).decision.is_empty(),
		"stock DingYi four effect words, original dialog clock, no option leaked to a peer"):
		return false
	await take_photo("01-dingyi-effects")
	if not (await click(_option(2)) and check(not _dialog_open(d) and button("ConfirmAction").disabled
		and table._layout_seats[0]._targetable and table._prompt.text.contains("手牌上限+2"),
		"clicking a word locally enters target aiming, including self")): return false
	if not (await click(_face(0)) and await click(_face(2)) and not button("ConfirmAction").disabled
		and _still(stamp, hash_before, 0, "two real portraits keep the same authority request and no effects until confirm")):
		return false
	await take_photo("02-dingyi-multi-portrait-draft")
	if not (await click(button("SunTargetCancel")) and check(_dialog_open(d) and table._sun.picked.is_empty()
		and d._stamp == stamp, "back reopens the original four effects on the same request")
		and _still(stamp, hash_before, 0, "back must not consume the starting effect")
		and await click(_option(2)) and await click(_face(2)) and await click(_face(0))): return false
	var expected := Sun.dingyi_id(1, [2, 0])
	return (await click(button("ConfirmAction")) and check(accepted and sends == 1 and _sent == [expected]
		and Sun.bonus(k, 0, 1) == 1 and Sun.bonus(k, 2, 1) == 1 and Sun.bonus(k, 1, 1) == 0
		and not _dialog_open(d), "exactly one combined effect+target receipt, only actual selected seats receive it"))


func _open_fubi() -> bool:
	if not reach(0, "play"): return false
	await publish()
	for child: Node in table.get_node("SkillArea").get_children():
		if child is Button and child.text == "辅弼" and not child.disabled:
			var before := sends
			return await click(child) and check(sends == before + 1 and accepted
				and decision().get("pc_sun_shao", {}).get("stage") == "fubi",
				"short rail click enters the original branch prompt without adding an extra confirm")
	return check(false, "real enabled FuBi rail button")


func _pick_grant_and_clear() -> bool:
	if not _boot(): return false
	await _start_window()
	if not (await _choose_start() and await _open_fubi()): return false
	var row := _controls()
	var stamp := _stamp()
	var hash_before := k.fingerprint()
	if not check(row.all(func(b: Button) -> bool: return b != null and b.visible)
		and row[0].disabled and row[1].disabled and not row[2].disabled
		and not _dialog_open(table._sun_effects), "before selecting a portrait both actual branch buttons stay grey"):
		return false
	if not (await click(row[0]) and await click(row[1])
		and _still(stamp, hash_before, 2, "disabled branch buttons do not submit")
		and await click(_face(1))): return false
	row = _controls()
	if not check(not row[0].disabled and row[1].disabled,
		"recipient with no existing effect unlocks only grant"): return false
	if not await click(_face(2)): return false
	row = _controls()
	if not (check(not row[0].disabled and not row[1].disabled,
		"recipient with the caster's existing effect offers both stock branches")
		and _still(stamp, hash_before, 2, "switching the painted target changes only the local branch row")): return false
	await take_photo("03-fubi-branches")
	if not (await click(row[0]) and check(accepted and sends == 3 and _sent.back() == "pc_sun_fubi:2:grant"
		and _dialog_open(table._sun_effects) and table._sun_effects._title.texture.resource_path.ends_with("_1677.png")
		and table._sun_effects._buttons.size() == 4 and not table._sun_effects._cancel.visible,
		"only the authorized grant receipt opens the stock original effect chooser")): return false
	stamp = _stamp()
	hash_before = k.fingerprint()
	var owned := _option(2) as TextureButton
	if not check(owned != null and owned.disabled and owned.material is ShaderMaterial, "already-owned item stays in its gray slot"):
		return false
	await take_photo("04-fubi-owned-disabled")
	if not (await click(owned) and _still(stamp, hash_before, 3, "owned gray slot does not duplicate the bonus")
		and await click(_option(3)) and check(accepted and sends == 4 and not _dialog_open(table._sun_effects)
		and Sun.bonus(k, 2, 1) == 1 and Sun.bonus(k, 2, 2) == 1,
		"single effect click grants only attack range and leaves other statuses alone")): return false
	var sign: Control = table._layout_seats[2].divine_marks
	var pointer := sign.get_global_transform_with_canvas() * (sign.size * 0.5)
	if not (check(sign.visible and sign._values == PackedStringArray(["定仪"]), "multiple effects share one public status sign")
		and await click(sign) and check(table._dingyi_tip != null and table._dingyi_tip.visible
		and not table._pc_modal_open() and table._card_library == null
		and table._dingyi_tip.status_lines.get_parsed_text() == "孙邵\n手牌上限+2\n攻击范围+1"
		and is_equal_approx(table._dingyi_tip.get_global_rect().end.x, pointer.x)
		and is_equal_approx(table._dingyi_tip.get_global_rect().position.y, pointer.y)
		and Rect2(Vector2.ZERO, table.size).encloses(table._dingyi_tip.get_global_rect()) and sends == 4,
		"real status click opens bounded nonmodal tooltip with actual source and effects")): return false
	await take_photo("07-dingyi-source-status-tip")
	if not (reach(0, "play") and play("end") and reach(1, "play") and play("use", 4, 0)
		and reach(0, "dodge") and play("pass") and reach(0, Sun.ASK, "zuici_peer")): return false
	await publish()
	return await _clear_with_counsel()


func _clear_with_counsel() -> bool:
	var stamp := _stamp()
	var hash_before := k.fingerprint()
	var remote_hand: Array = k._players[2].hand
	if not check(not table._layout_seats[1]._targetable and table._layout_seats[2]._targetable
		and button("ConfirmAction").disabled and k.view_for(2).decision.is_empty() and 120 not in remote_hand,
		"real post-damage Zuici starts from eligible visible recipients only"): return false
	if not (await click(_face(2)) and await click(button("ConfirmAction"))
		and _still(stamp, hash_before, 4, "portrait confirmation opens counsel locally without removing any effect")): return false
	var dialog: Control = table._sun_counsel
	var name_card := dialog.find_child("ZhiNangCard_7_0", true, false) as Tile if dialog != null else null
	if not check(_dialog_open(dialog) and name_card != null and name_card.size == Vector2(136, 182)
		and dialog._cards.size() == 3 and dialog._title.texture.resource_path.ends_with("_1676.png")
		and name_card._skill_virtual_mark == null and name_card._hand_red_tags.is_empty()
		and not table._flow.visible, "three full-size counsel names, no material or duplicate confirm lane"): return false
	await take_photo("05-zuici-counsel-names")
	if not (await click(dialog._cancel) and check(not _dialog_open(dialog) and table._sun.peer() == 2
		and not button("ConfirmAction").disabled and Sun.bonus(k, 2, 1) == 1 and Sun.bonus(k, 2, 2) == 1,
		"cancel returns to the same selected portrait with both bonuses intact")
		and _still(stamp, hash_before, 4, "local cancel emits no authority command")
		and await click(button("ConfirmAction")) and _dialog_open(dialog)): return false
	return (await click(dialog.find_child("ZhiNangCard_7_0", true, false) as Control)
		and check(accepted and sends == 5 and _sent.back() == Sun.zuici_id(2, "wuzhong")
			and not _dialog_open(dialog) and Sun.bonus(k, 2, 1) == 0 and Sun.bonus(k, 2, 2) == 0
			and "定仪" not in table._layout_seats[2].divine_marks._values and "定仪" in table._layout_seats[0].divine_marks._values
			and Sun.bonus(k, 0, 1) == 1 and 120 in remote_hand and 120 not in k._deck,
			"one name click atomically clears only the recipient and moves the matching actual deck card")
		and _strict())


func _pick_double() -> bool:
	if not (_boot() and submit(Sun.dingyi_id(1, [0, 2])).ok and reach(0, "play")): return false
	await _start_window()
	if not (await _open_fubi() and await click(_face(2))): return false
	var row := _controls()
	if not (await click(row[1]) and check(accepted and sends == 2 and _sent.back() == "pc_sun_fubi:2:double"
		and Sun.bonus(k, 2, 1) == 2 and Sun.bonus(k, 0, 1) == 1 and decision().get("kind") == "play"
		and not _dialog_open(table._sun_counsel) and not _dialog_open(table._sun_effects)
		and button("NativeOption_SunFubi_double") == null,
		"stock double resolves once directly, with no erroneous single-effect picker")): return false
	await take_photo("06-fubi-double-no-popup")
	var mark: Control = table._layout_seats[2].divine_marks
	if not check("定仪" in mark._values and "定仪 翻倍" in mark._values,
		"temporary double appears beside the real recipient's ordinary status"): return false
	return _strict()


func _strict() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"physical card conservation and independently replayable receipts")
