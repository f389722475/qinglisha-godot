extends "res://tests/test_pc_pojiang_zhangming_hand.gd"
## Fixed legal prints before deal; actual military-eight request/receipt/hand flow.
const Van18 := preload("res://rules/pc_native_jie5_vanguard.gd")
const Wild7 := preload("res://rules/pc_native_zhi_flower.gd")
const ZHONG := 855
const ZAO := 1005


func ck(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else:
		push_error("PC_ZHONGYONG_ZAOLI_HAND_FAIL " + note + " decision=" + str(decision()))
		quit(1)
	return ok


func wait_offer(action: String, actor := 0, target := -1, card := -1) -> bool:
	for _i in 120:
		if decision().get("actor",-1) == actor and not op(action,target,card).is_empty(): return true
		if not fallback(): return false
	return false


func clean_replay() -> bool:
	return k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok


func press_commit(node: String, action: String, target := -1) -> bool:
	var expected := op(action,target)
	if not live_window: return apply(expected)
	if expected.is_empty(): return false
	refresh_board()
	# Reapplying a snapshot rebuilds this dynamic row and defers its layout.
	# Click the rendered lane, not the overlapping unarranged defaults.
	await settle()
	if not await stable_input(): return false
	var count := sends
	await press(b(node))
	game._timer.stop()
	if not ck(sends == count + 1 and accepted, node + " commits once"): return false
	return ck(k.replay_record().commands.back().option == expected.id, node + " commits exactly " + expected.id)


func play_sha() -> bool:
	var attack := op("use",1,0)
	if not live_window: return apply(attack)
	if not await stable_input(): return false
	var count := sends
	await press(hand(0))
	await press(peer(1))
	var confirm := b("ConfirmAction") as Button
	if not ck(sends == count and confirm != null and not confirm.disabled and held(0,0),
			"actual Sha hand + portrait selection does not commit before Confirm"): return false
	await press(confirm)
	game._timer.stop()
	return sends == count + 1 and accepted


func one_tile_pixels(spell: int, id: int, old_twin: int, stem: String) -> bool:
	var texture := Tiles._red_tag_textures.get(spell) as Texture2D
	var tile := hand(id) as Tiles
	if not ck(texture != null and texture.get_size() == Vector2(67,29)
			and texture.resource_path.ends_with("/card_tag_%d.png" % spell)
			and tile_tag(id,spell) and not tile_tag(old_twin,spell), "exact RED asset and only qualifying same-print tile %d" % spell): return false
	var current := game.current_view()
	var shot := await capture_frame(stem + "-natural")
	var control := current.duplicate(true)
	for card: Dictionary in control.hand:
		if int(card.id) == id: card.erase("native_red_tags")
	table.apply_view(control)
	var plain := await capture_frame(stem + "-same-tile-tag-hidden")
	if shot == null or plain == null: return false
	var origin := tile.get_global_transform_with_canvas() * (Vector2(0,Tiles.FACE.y * 0.5 + 25.0 - 14.5) * tile._unit)
	var extent := Vector2i((texture.get_size() * tile._unit).ceil())
	var pixels := 0
	for y in extent.y:
		for x in extent.x:
			var point := Vector2i(origin) + Vector2i(x,y)
			if Rect2i(Vector2i.ZERO, shot.get_size()).has_point(point):
				pixels += int(shot.get_pixelv(point) != plain.get_pixelv(point))
	print("PC_ZHONG_ZAO_RED_PIXELS spell=",spell," changed=",pixels," origin=",origin," extent=",extent)
	if not ck(pixels > 30 and hand(id) == tile and not tile_tag(id,spell) and not tile_tag(old_twin,spell),
			"native slot A/B changes only the selected physical tile"): return false
	table.apply_view(current)
	return ck(hand(id) == tile and tile_tag(id,spell), "restore real DTO to same tile")


func zhong_fixture() -> bool:
	return make_game(564,{0:["spade",7,"sha"],1:["spade",7,"sha"]}) and until_choice(0,"play")


func zhongyong() -> bool:
	if not ck(zhong_fixture(), "seed 81 real Zhou Cang, no receipt before use"): return false
	if live_window and not await prepare_window(): return false
	if not ck(tags(0,ZHONG).is_empty() and await play_sha() and wait_offer("j18_claim_sha"),
			"real Sha is settled and asks permission to take back"): return false
	if not ck(await press_commit("ZhongYongDecline","pass") and until_choice(0,"play") and not held(0,0)
			and tags(0,ZHONG).is_empty() and Van18.allowed(k,0,0) and clean_replay(),
			"cancel leaves the exact used Sha out of hand and creates no phantom mark"): return false
	if live_window:
		refresh_board()
		if not ck(hand(0) == null and not tile_tag(1,ZHONG), "actual cancel leaves no signed tile"): return false
		await capture_frame("01-zhongyong-cancel")
		await end_board()

	if not ck(zhong_fixture(), "fresh unchanged replay for accepting the same Sha"): return false
	if live_window and not await prepare_window(): return false
	if not ck(await play_sha() and wait_offer("j18_claim_sha") and await press_commit("ConfirmAction","j18_claim_sha") and until_choice(0,"play"),
			"one real optional action awards the played Sha only after the claim"): return false
	if not ck(tags(0,ZHONG) == [0] and tags(1,ZHONG).is_empty() and tags(2,ZHONG).is_empty()
			and held(0,0) and held(0,1) and Van18.zhongyong_marked(k,0,0) and not Van18.zhongyong_marked(k,1,0)
			and not Van18.allowed(k,0,0) and Van18.allowed(k,0,1), "only the confirmed physical Sha is tagged and restricted"): return false
	if live_window:
		refresh_board()
		if not await one_tile_pixels(ZHONG,0,1,"02-zhongyong-claimed-sha"): return false
	if not await finish_turn(ZHONG,0,"03-zhongyong"): return false
	if not ck(Van18.allowed(k,0,0) and not Van18.zhongyong_marked(k,0,0), "retained Sha is unrestricted after transition"): return false

	return await zhongyong_receipt(false) and await zhongyong_receipt(true)


func zhongyong_receipt(give: bool) -> bool:
	if not ck(zhong_fixture(), "fixed prints for the real Sha with a Dodge response"): return false
	if live_window and not await prepare_window(): return false
	if not ck(await play_sha() and wait_offer("respond",1,-1,4) and apply(op("respond",-1,4))
			and wait_offer("j18_claim_shan") and decision().get("pc_zhongyong_choice", {}).get("can_give", false)
			and not held(1,4) and not held(0,4) and not held(2,4), "real spent Dodge opens the 855 three-choice request"): return false
	if live_window:
		refresh_board()
		await settle()
		if not await stable_input(): return false
		if not ck(b("NativeOption_ZhongYong_j18_claim_shan") != null and b("NativeOption_ZhongYong_j18_share_shan") != null
				and b("NativeOption_ZhongYong_pass") != null and b("Action_j18_share_shan") == null,
				"initial choice really uses three labels, not a row of per-seat buttons"): return false
		if not ck(table._selected_act_tip != null and table._selected_act_tip.visible
				and table._selected_act_tip.get_parsed_text() == "你可获得或交出【闪】，并获得其他效果",
				"rendered label comes from Zhong Yong, not a borrowed option drawer title"): return false
	if give:
		if live_window:
			for _i in 20:
				if not table._played._entries.any(func(row) -> bool: return row.move != null and row.move.is_running()): break
				await create_timer(0.04).timeout
			await capture_frame("08-zhongyong-three-source-choices")
			var revision := int(decision().revision)
			var request := int(decision().request_id)
			var count := sends
			await press(b("NativeOption_ZhongYong_j18_share_shan"))
			if not ck(table._skill_input.mode == "forced_portrait" and table._skill_input.key == Van18.ZHONG
					and sends == count and int(decision().request_id) == request and int(decision().revision) == revision,
					"share Dodge opens shared portrait draft locally, with no receipt or new request"): return false
			if not ck(b("ConfirmAction").disabled and not table._skill_input.can_target(0)
					and not table._skill_input.can_target(1) and table._skill_input.can_target(2),
					"self and original single target excluded; one other portrait can be selected"): return false
			await press(peer(1))
			if not ck(b("ConfirmAction").disabled and (table._face_actions == null or not table._face_actions.visible),
					"invalid original-target short tap does not choose it or open inspection"): return false
			await press(peer(2))
			if not ck(sends == count and not b("ConfirmAction").disabled and not held(2,4), "portrait selection previews only"): return false
			await capture_frame("09-zhongyong-local-portrait")
			await press(b("SkillCancel"))
			if not ck(sends == count and int(decision().request_id) == request and int(decision().revision) == revision
					and table._skill_input.mode.is_empty() and b("NativeOption_ZhongYong_j18_share_shan") != null
					and not held(2,4), "stage 4 cancel returns to same three choices without a command or card movement"): return false
			if not ck(table._selected_act_tip.visible
					and table._selected_act_tip.get_parsed_text() == "你可获得或交出【闪】，并获得其他效果",
					"back restores the original visible three-option skill prompt"): return false
			await capture_frame("10-zhongyong-local-back")
			await press(b("NativeOption_ZhongYong_j18_share_shan"))
			if not ck(b("ConfirmAction").disabled, "new draft starts with empty portrait selection"): return false
			await press(peer(2))
		if not ck(await press_commit("ConfirmAction","j18_share_shan",2) and until_choice(0,"play")
				and held(2,4) and not held(0,4) and tags(0,ZHONG).is_empty() and tags(2,ZHONG).is_empty()
				and Van18.extra_uses(k,0) == 1 and clean_replay(),
				"one real confirm gifts the Dodge to seat 2, without fabricating a private claim"): return false
		if live_window:
			refresh_board()
			await capture_frame("11-zhongyong-real-gift-dodge")
			await end_board()
		return true
	if not ck(await press_commit("NativeOption_ZhongYong_j18_claim_shan","j18_claim_shan")
			and wait_offer("j18_share_sha",0,2) and decision().get("pc_portrait_action") == "j18_share_sha"
			and held(0,4) and tags(0,ZHONG) == [4] and not Van18.allowed(k,0,4),
			"actual acquire Dodge takes its exact physical card and opens independent share-Sha request"): return false
	if live_window:
		refresh_board()
		if not await stable_input(): return false
		var count := sends
		if not ck(b("ConfirmAction").disabled and not table._skill_input.can_target(1)
				and table._skill_input.can_target(2) and tile_tag(4,ZHONG), "share Sha uses shared portrait flow and only own claimed Dodge has RED"): return false
		await press(peer(2))
		if not ck(sends == count and not b("ConfirmAction").disabled, "confirmed target is still explicitly pending"): return false
		await capture_frame("12-zhongyong-share-sha-portrait")
	if not ck(await press_commit("ConfirmAction","j18_share_sha",2) and until_choice(0,"play")
			and held(0,4) and tags(0,ZHONG) == [4] and held(2,0) and tags(2,ZHONG).is_empty()
			and Van18.allowed(k,2,0) and clean_replay(),
			"one real confirm sends the different Sha without transferring the Dodge receipt"): return false
	if live_window:
		refresh_board()
		await capture_frame("13-zhongyong-sha-gift-confirmed")
		await end_board()
	return true


func zaoli() -> bool:
	if not ck(make_game(586,{0:["club",2,"bagua"],32:["club",2,"bagua"],33:["heart",7,"wuzhong"]})
			and until_choice(0,"play") and tags(0,ZAO) == [32,33] and tags(1,ZAO).is_empty()
			and Wild7.zaoli_marked(k,0,32) and not Wild7.zaoli_marked(k,1,32) and not Wild7.zaoli_marked(k,0,0),
			"only actual draw qualifies; same-print initial armor is not tagged or usable"): return false
	if live_window:
		if not await prepare_window(): return false
		if not ck(hand(0).disabled and not hand(32).disabled and tile_tag(33,ZAO),
				"live normal play limits selection to received armor, not old print"): return false
		if not await one_tile_pixels(ZAO,32,0,"04-zaoli-drawn-twin"): return false
	if not ck(op("use",0,0).is_empty() and await click_material(op("use",0,32)) and until_choice(0,"play")
			and tags(0,ZAO) == [33] and not Wild7.zaoli_marked(k,0,32) and int(k._players[0].get("b7_li",0)) == 1,
			"actual equip exits only this hand mark and counts one Li"): return false
	var armor: Dictionary = k.view_for(1).players[0].armor
	if not ck(armor.get("id",-1) == 32 and not armor.has("native_red_tags"), "opponent public equipment face has no private signature"): return false
	if live_window:
		refresh_board()
		if not ck(hand(32) == null and tile_tag(33,ZAO), "equipment no longer has a hand tile"): return false
		await capture_frame("05-zaoli-equipped")
		if not await stable_input(): return false
	if not ck(await click_material(op("use",0,33)) and until_choice(0,"play") and tags(0,ZAO) == [34,35]
			and not held(0,33) and int(k._players[0].get("b7_li",0)) == 2 and tags(1,ZAO).is_empty(),
			"actual Wuzhong yields exactly two new qualifying IDs independent of the Li count"): return false
	if live_window:
		refresh_board()
		if not await compare_tag_pixels(ZAO,34,35,"06-zaoli-wuzhong"): return false
	if not await finish_turn(ZAO,34,"07-zaoli"): return false
	return ck(not Wild7.zaoli_marked(k,0,34) and not Wild7.fresh(k,0,34), "held card loses only previous-turn eligibility")


func run() -> void:
	create_timer(110).timeout.connect(func() -> void: ck(false, "timeout"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	live_window = not capture.is_empty()
	if not ck("--isolated-prefs" in OS.get_cmdline_user_args() and (not live_window
			or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750))),
			"isolated prefs and optional native Windows canvas"): return
	if not await zhongyong() or not await zaoli(): return
	print("PC_ZHONGYONG_ZAOLI_HAND_", "WINDOW_PASS" if live_window else "RULES_PASS")
	quit(0)
