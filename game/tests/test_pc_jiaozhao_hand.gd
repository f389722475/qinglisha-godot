extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Natural initial deal, damage/upgrade, declared physical entity, and real PC controls.
const Design := preload("res://rules/pc_native_yj4_designations.gd")


func setup(upgrades := 0, legacy := false) -> bool:
	k = K.new()
	if legacy: k._military_form_revision = K.MOU_LUOSHEN_ANCHOR_RULES
	var heroes := [380, 2, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	if upgrades > 0:
		var old_lord: String = roles[0]
		roles[0] = roles[1]
		roles[1] = old_lord
	var deck: Array = []
	for i in 150:
		var kind := "juedou" if upgrades > 0 and i in [0, 2] else "shan"
		deck.append(["heart", 2, kind])
	if not check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
			{"roles": roles, "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "natural Guo in military-8"):
		return false
	if upgrades > 0:
		if not reach(1, "play"): return false
		for damage in upgrades:
			var attack := {}
			for op: Dictionary in decision().get("options", []):
				if op.action == "use" and op.card == damage * 2 and op.target == 0 and op.effective == "juedou": attack = op
			if not check(attack.get("effective") == "juedou" and submit(attack.id).ok
					and reach(0, Design.ASK, "upgrade") and play("yj4_des_upgrade")
					and k.view_for(0).players[0].jiaozhao_level == 2 + damage,
					"real Duel damage allows one Danxin upgrade"):
				return false
		if not play("end"): return false
	return reach(0, "play")


func name_option(kind: String, nature := "") -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == "yj4_des_name" and op.get("card_name") == kind and op.get("declared_nature", "") == nature:
			return op
	return {}


func clean_replay() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"physical zone invariant and deterministic replay")


func rank_case(upgrades: int) -> void:
	if not (setup(upgrades) and play(Design.PLAY)): return
	var d := decision()
	var spec: Dictionary = d.get("pc_material_edit", {})
	var peers: Array = spec.get("targets", [])
	var lv := upgrades + 1
	var id := 1 if upgrades == 0 else 29
	var sibling := id - 1
	if not check(id in spec.get("cards", []) and spec.get("min") == 1 and spec.get("max") == 1
			and spec.get("targets_after_material") == (lv < 3)
			and ((peers.is_empty() and not spec.get("need_target", false)) if lv == 3 else (1 in peers and 0 not in peers and 4 not in peers))
			and spec.get("hint", "").contains("普通锦囊牌") == (lv > 1),
			"rank %d exact hand/nearest-seat boundary and prompt" % lv):
		return
	if lv < 3:
		check(submit(EDIT.option_id([id], 4)).get("reason") == "not_offered", "distant portrait rejected")
		check(submit(EDIT.option_id([id], -1)).get("reason") == "not_offered", "Lv1/Lv2 cannot reveal before portrait")
	else:
		check(submit(EDIT.option_id([id], 1)).get("reason") == "not_offered", "Lv3 cannot send another portrait")
	var speaker := 0 if lv == 3 else 1
	if not check(submit(EDIT.option_id([id], -1 if lv == 3 else speaker)).ok
			and decision().get("stage") == "declare" and k.waiting_seat() == speaker
			and projected(0, id).is_empty(), "one confirm reveals and waits for its legal declarer, no RED yet"):
		return
	check(not name_option("sha").is_empty() and (lv != 1 or name_option("juedou").is_empty()),
		"declaration names restricted by genuine skill rank")
	var response := name_option("juedou" if lv > 1 else "sha")
	if not check(not response.is_empty() and submit(response.id).ok and reach(0, "play")
			and projected(0, id) == [762] and projected(0, sibling).is_empty()
			and projected(1, id).is_empty() and not k._public_card(id).has("native_red_tags")
			and k._cards[id].type == "shan",
			"only the declared private physical flash receives RED; no change to printed identity"):
		return
	var effect := "juedou" if lv > 1 else "sha"
	check(submit("use:%d:1:%s:%s" % [id, effect, Design.ZHAO]).ok and id not in k._players[0].hand
		and projected(0, id).is_empty(), "legally use the physical entity under its declaration")
	clean_replay()


func legacy_case() -> void:
	if not (setup(0, true) and play(Design.PLAY) and play("yj4_des_show", 1)
			and play("yj4_des_peer", -1, 1)):
		return
	check(decision().options.size() == 4 and not decision().has("pc_magic_declare")
		and name_option("sha", "fire").is_empty(), "frozen forms17 names and route remain intact")
	var option := name_option("sha")
	check(not option.is_empty() and submit(option.id).ok and projected(0, 1) == [762],
		"old split receipts retained, same finish state")
	clean_replay()


func expire_without_spending() -> bool:
	if not play("end"): return false
	for _i in 12:
		if k.waiting_seat() == 1 and decision().get("kind") == "play":
			return check(1 in k._players[0].hand and projected(0, 1).is_empty(),
				"unspent physical card survives into other turn without its RED")
		var next := offer("pass")
		for op: Dictionary in decision().get("options", []):
			if op.action == "discard" and op.card != 1:
				next = op
				break
		if next.is_empty() or not submit(next.id).ok: break
	return check(false, "reach next turn retaining exact physical card")


func skill_node() -> Control:
	for i in host.current_view().players[0].native_skill_buttons.size():
		if host.current_view().players[0].native_skill_buttons[i].key == Design.ZHAO:
			return table._standard_skills[i]
	return null


func declaration_window(upgraded: bool) -> void:
	var id := 29 if upgraded else 6
	if upgraded:
		if not (setup(2) and play(Design.PLAY) and submit(EDIT.option_id([id], -1)).ok): return
	else:
		k = K.new()
		var heroes := [2, 380, 9, 10, 14, 19, 25, 28].map(func(hero: int) -> String: return H.key(hero))
		var deck: Array = []
		for _i in 150: deck.append(["heart", 2, "shan"])
		if not (check(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {"roles": M.roles(M.EIGHT),
				"heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "local neighbor declares for seat 1")
				and reach(1, "play") and play(Design.PLAY) and submit(EDIT.option_id([id], 0)).ok): return
	if not check(k.waiting_seat() == 0 and decision().has("pc_magic_declare")
			and bool(decision().pc_magic_declare.basic_only) != upgraded
			and not k.view_for(2).decision.has("pc_magic_declare"),
			"only the authorized local declarer gets the native chooser"): return
	await begin_table()
	var dialog = table._magic_basic
	if check(dialog != null and dialog.visible and not dialog._cancel.visible and dialog._title.texture != null
			and dialog._hint.text.contains("展示手牌【闪】") and dialog._hint.text.contains("普通锦囊牌") == upgraded
			and dialog._clock.deadline_ms > 0 and not table._self_timebar.visible and button("ConfirmAction") == null,
			"MagicSkillDlg title, exact declared card in hint, live clock, no extra control"):
		var before := decision()
		dialog.cancel()
		check(dialog.visible and sends == 0 and before.request_id == decision().request_id,
			"mandatory dialog cannot cancel")
		check(dialog._left == ["sha", "shan", "sha:fire", "sha:thunder", "tao", "jiu"]
			and dialog._right.size() == (12 if upgraded else 0) and dialog._buttons.values().all(
				func(b: TextureButton) -> bool: return not b.visible or b.texture_normal != null),
			"native basic order and complete ordinary trick art only after upgrade")
		if upgraded:
			check(dialog._buttons.sha.position.x + 73.0 == 224.0 and dialog._buttons.shunshou.position.x + 73.0 == 600.0,
				"rank 3: 60px group gap and independent centered columns")
		else:
			check(dialog._buttons.sha.position.x + 73.0 == 594.0,
				"rank 1: left-only uses the native 12px group inset")
		check(dialog._band.size == Vector2(1334, 432) and dialog._band.position.y == 159.0
			and dialog._title.position.y == 159.0 and dialog._buttons.sha.position.y == 233.5
			and dialog._clock.position == Vector2(353, 489) and dialog._hint.position == Vector2(0, 516)
			and dialog._hint.get_theme_color(&"font_color") == Color8(221, 187, 78),
			"mandatory palette: native grid, shared clock, gold tip, no cancel-layer space")
		await take_photo("05-jiaozhao-magic-tricks" if upgraded else "04-jiaozhao-magic-basic")
		await click(dialog._buttons["juedou" if upgraded else "sha:fire"])
		var owner := 0 if upgraded else 1
		check(sends == 1 and accepted and not dialog.visible and projected(owner, id) == [762],
			"one original-style image click declares immediately and closes")
		check(Design._decree(k, owner, id) == ("juedou" if upgraded else "sha"),
			"clicked form matches the effective name of the retained material")
		if not upgraded:
			check(Design.decree_nature(k, owner, id) == "fire" and k._cards[id].type == "shan",
				"printed card is unchanged, fire subtype belongs to its declaration only")
			if reach(owner, "play"):
				var attack := {}
				for op: Dictionary in decision().options:
					if op.action == "use" and op.card == id and op.target == 0 and op.skill == Design.ZHAO: attack = op
				check(attack.get("nature") == "fire" and submit(attack.id).ok
					and k._events.any(func(e: Dictionary) -> bool: return (e.kind == "use"
						and e.get("skill_form") == Design.ZHAO and e.get("nature") == "fire")),
					"real declared fire Sha propagates to combat event")
		clean_replay()
	await end_table()


func window_case() -> void:
	if not setup(): return
	await begin_table()
	await click(skill_node())
	var tile := hand(1)
	if not check(sends == 1 and accepted and tile != null and table._skill_input.mode == "material_edit"
			and button("ConfirmAction").disabled and table._prompt.text.contains("令其声明1种基本牌"),
			"production skill button enters native one-card selection"):
		await end_table()
		return
	var before := decision()
	await click(table._layout_seats[1].face_hit)
	check(sends == 1 and table._skill_input.seat < 0, "portrait cannot be selected before any material")
	await click(tile)
	check(sends == 1 and tile.selected and button("ConfirmAction").disabled
		and decision().request_id == before.request_id, "hand click raises card, does not reveal or submit")
	await click(table._layout_seats[4].face_hit)
	check(button("ConfirmAction").disabled and table._skill_input.seat < 0, "distant seat stays unavailable")
	await click(table._layout_seats[1].face_hit)
	check(not button("ConfirmAction").disabled and sends == 1 and tile._hand_red_tags.is_empty(),
		"nearest portrait enables confirm without affecting private hand")
	await take_photo("01-jiaozhao-draft")
	await click(button("SkillCancel"))
	check(sends == 2 and accepted and decision().kind == "play" and not tile.selected and tile._hand_red_tags.is_empty(),
		"cancel returns to Play without consuming a cast or leaving selection/tag")
	await click(skill_node())
	await click(tile)
	await click(table._layout_seats[1].face_hit)
	await click(button("ConfirmAction"))
	check(sends == 4 and accepted and k.waiting_seat() == 1 and decision().stage == "declare"
		and tile._hand_red_tags.is_empty(), "one confirm serializes hand plus speaker, no extra peer prompt")
	var op := name_option("sha")
	if check(not op.is_empty() and submit(op.id).ok and reach(0, "play"), "other seat legally names Sha"):
		await publish()
		check(hand(1) == tile and tile._hand_red_tags == [762] and hand(0)._hand_red_tags.is_empty(),
			"RED appears on the same physical production hand tile only after name receipt")
		await create_timer(0.35).timeout
		var tagged := await take_photo("02-jiaozhao-declared")
		var plain := host.current_view().duplicate(true)
		for face: Dictionary in plain.hand:
			if face.id == 1: face.erase("native_red_tags")
		table.apply_view(plain)
		await create_timer(0.12).timeout
		var control := await take_photo("02-jiaozhao-control")
		if tagged != null and control != null:
			var base := Vector2i(tile.get_global_transform_with_canvas() * (Vector2(0.0, Tile.FACE.y / 2.0 + 10.5) * tile._unit))
			var span := Vector2i(Vector2(67, 29) * tile._unit)
			var pixels := 0
			for y in span.y:
				for x in span.x:
					var at := base + Vector2i(x, y)
					if Rect2i(Vector2i.ZERO, tagged.get_size()).has_point(at):
						pixels += int(tagged.get_pixelv(at) != control.get_pixelv(at))
			check(pixels >= 100, "source RED anchor changed %d pixels" % pixels)
		await publish()
		if expire_without_spending():
			await publish()
			check(hand(1) == tile and tile._hand_red_tags.is_empty(), "same live tile clears when the current turn ends")
			await take_photo("03-jiaozhao-expired")
		clean_replay()
	await end_table()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):
			capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty()
			or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750))),
			"isolated native-size run"):
		quit(2)
		return
	if capture.is_empty():
		for upgrades in 3:
			rank_case(upgrades)
		legacy_case()
	else:
		await window_case()
		await declaration_window(false)
		await declaration_window(true)
	print("PC_JIAOZHAO_HAND_PASS" if failures == 0 and capture.is_empty() else
		("PC_JIAOZHAO_HAND_WINDOW_PASS" if failures == 0 else "PC_JIAOZHAO_HAND_FAIL"))
	quit(int(failures != 0))
