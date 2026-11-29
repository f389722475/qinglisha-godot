extends "res://tests/test_pc_yanxiang_hand.gd"
## Military eight with legal fixed prints only. No mutation of live state.
const Fu := preload("res://rules/pc_native_sp4_fuqian.gd")
const Hunt := preload("res://rules/pc_native_zhi_huntsman.gd")
const FU_TAG := 890
const ZHANG_TAG := 924


func ck(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else:
		push_error("PC_POJIANG_ZHANGMING_HAND_FAIL " + note + " decision=" + str(decision()))
		quit(1)
	return ok


func make_game(hero: int, fixed: Dictionary) -> bool:
	k = Kernel.new()
	var keys := [hero,3,9,10,14,19,25,28].map(func(id: int) -> String: return Heroes.key(id))
	var deck: Array = []
	for i in 150:
		deck.append(fixed.get(i, ["heart", 2, "shan"]))
	return k.start_military_hero_batch(81, keys[0], Army.EIGHT,
		{"heroes": keys, "roles": Army.roles(Army.EIGHT), "deck": deck}, Heroes.REVISION_B5_V1)


func owned(seat: int) -> Array:
	return k.view_for(seat).hand.map(func(card: Dictionary) -> int: return int(card.id))


func tags(seat: int, spell: int) -> Array:
	return k.view_for(seat).hand.filter(func(card: Dictionary) -> bool: return spell in card.get("native_red_tags", [])
	).map(func(card: Dictionary) -> int: return int(card.id))


func tile_tag(id: int, spell: int) -> bool:
	var tile := hand(id) as Tiles
	return tile != null and spell in tile._hand_red_tags


func prepare_window() -> bool:
	await begin(60)
	game._timer.stop()
	return ck(await await_opening(), "initial scene animation has released UI input")


func stable_input() -> bool:
	for _i in 70:
		if table._auto_input_clear(): return true
		await create_timer(0.06).timeout
	return false


func capture_frame(name: String) -> Image:
	# Let the normal moving card finish before comparing card-face pixels.
	await settle(3)
	for _i in 45:
		if table._played._flights.is_empty(): break
		await create_timer(0.06).timeout
	if not ck(table._played._flights.is_empty(), "no moving cards obstruct the hand evidence"): return null
	return await super.capture_frame(name)


func cast_pojiang() -> bool:
	if not live_window:
		return apply(op(Fu.PLAY)) and apply(op("sp4_po_give", -1, 0)) and apply(op("sp4_po_peer", 1))
	if not await prepare_window(): return false
	var skills: Array = game.current_view().players[0].native_skill_buttons
	var slot := skills.find_custom(func(s: Dictionary) -> bool: return int(s.spell) == FU_TAG)
	if not ck(slot >= 0, "890 active skill is present in the actual rail"): return false
	await press(table._standard_skills[slot])
	if not ck(sends == 1 and accepted and decision().kind == Fu.ASK, "skill opens the 890 input without moving a card"): return false
	game._timer.stop()
	await press(hand(0))
	await press(peer(1))
	var confirm := b("ConfirmAction") as Button
	if not ck(sends == 1 and confirm != null and not confirm.disabled and held(0,0),
			"selecting a physical card and portrait costs nothing before final confirmation"): return false
	await press(confirm)
	game._timer.stop()
	return ck(sends == 2 and accepted, "one final confirm commits the actual 890 receipt")


func click_duel(id: int, target: int) -> bool:
	if not live_window: return apply(op("use",target,id))
	if not ck(await stable_input(), "actual Duel input is enabled after animation"): return false
	var count := sends
	await press(hand(id))
	await press(peer(target))
	var confirm := b("ConfirmAction") as Button
	if not ck(sends == count and confirm != null and not confirm.disabled, "Duel targets the second opponent before it is committed"): return false
	await press(confirm)
	game._timer.stop()
	return ck(sends == count + 1 and accepted, "Duel submits once via actual hand/portrait/confirm clicks")


func compare_tag_pixels(spell: int, tested: int, twin: int, stem: String) -> bool:
	var texture := Tiles._red_tag_textures.get(spell) as Texture2D
	if not ck(texture != null and texture.get_size() == Vector2(67,29)
			and texture.resource_path.ends_with("/card_tag_%d.png" % spell)
			and tile_tag(tested,spell) and tile_tag(twin,spell), "native 67x29 RED texture %d on both exact physical cards" % spell): return false
	var tile := hand(tested) as Tiles
	var current := game.current_view()
	var shot := await capture_frame(stem + "-natural-red-tags")
	var control := current.duplicate(true)
	for card: Dictionary in control.hand:
		if int(card.id) == tested: card.erase("native_red_tags")
	table.apply_view(control)
	var plain := await capture_frame(stem + "-same-tile-tag-hidden")
	var origin := tile.get_global_transform_with_canvas() * (Vector2(0,Tiles.FACE.y * 0.5 + 25.0 - 14.5) * tile._unit)
	var extent := Vector2i((texture.get_size() * tile._unit).ceil())
	var depth := 0
	for y in extent.y:
		for x in extent.x:
			var point := Vector2i(origin) + Vector2i(x,y)
			if Rect2i(Vector2i.ZERO, shot.get_size()).has_point(point):
				depth += int(shot.get_pixelv(point) != plain.get_pixelv(point))
	print("PC_GAIN_RED_PIXELS spell=", spell, " changed=", depth, " origin=", origin, " extent=", extent)
	if not ck(depth > 30 and hand(tested) == tile and not tile_tag(tested,spell) and tile_tag(twin,spell),
			"RGB effect at original RED slot; same tile and neighboring tag remain independent"): return false
	table.apply_view(current)
	return ck(hand(tested) == tile and tile_tag(tested,spell), "same physical tile accepts the real projected mark again")


func finish_turn(spell: int, stable_id: int, stem: String) -> bool:
	var tile: Control = hand(stable_id) if live_window else null
	if not ck(apply(op("end")) and until_choice(1, "play") and held(0,stable_id) and tags(0,spell).is_empty()
			and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok,
			"natural next turn invalidates the remaining signature without removing the retained card; strict replay valid"): return false
	if live_window:
		refresh_board()
		if not ck(hand(stable_id) == tile and not tile_tag(stable_id,spell), "end-of-turn clearance keeps the same rendered instance"): return false
		await capture_frame(stem + "-turn-expiry")
		await end_board()
	return true


func pojiang() -> bool:
	if not ck(make_game(578,{34:["club",2,"bagua"],35:["heart",3,"tao"],36:["spade",4,"sha"]})
			and until_choice(0,"play"), "natural Fu Qian start with a legal skill"): return false
	var initial := owned(0)
	var hp: int = k.view_for(0).players[0].hp
	if not ck(await cast_pojiang() and until_choice(0,"play"), "successful Pojiang commit resolves normally"): return false
	if not ck(tags(0,FU_TAG) == [34,35,36] and tags(1,FU_TAG).is_empty() and tags(2,FU_TAG).is_empty()
			and held(1,0) and k.view_for(0).players[0].hp == hp-1 and not Fu.ignore_limit(k,0,int(initial[1])),
			"only the three actual receipt cards are stamped, not the gifted cost or another player's view"): return false
	if live_window:
		refresh_board()
		if not await compare_tag_pixels(FU_TAG,35,34,"01-pojiang"): return false
	if not ck(await click_material(op("use",0,35)) and until_choice(0,"play") and k.view_for(0).players[0].hp == hp and tags(0,FU_TAG) == [34,36],
			"actually use the drawn Tao; the two other 890 receipts remain tagged"): return false
	if live_window:
		refresh_board()
		if not ck(hand(35) == null and tile_tag(34,FU_TAG) and tile_tag(36,FU_TAG), "the played card leaves only its own red-tag tile"): return false
		await capture_frame("02-pojiang-spent-tao")
	return await finish_turn(FU_TAG,34,"03-pojiang")


func zhangming() -> bool:
	if not ck(make_game(560,{
		0:["heart",13,"shan"],1:["heart",11,"sha"],2:["heart",1,"juedou"],3:["heart",12,"juedou"],
		32:["heart",11,"tao"],33:["heart",1,"juedou"],
		40:["heart",7,"wuzhong"],43:["club",1,"zhuge"],44:["club",2,"bagua"],45:["spade",5,"dilu"],46:["diamond",13,"zixin"]
	}) and until_choice(0,"play") and apply(op(Hunt.PLAY,1)), "naturally begin Zhou Chu's mission against a real opponent"): return false
	for _i in 35:
		var d := decision()
		if d.get("actor",-1) == 0 and d.get("kind") == "play": break
		var best: Dictionary = {}
		if int(d.get("actor",-1)) == 0:
			for option: Dictionary in d.get("options",[]):
				if int(option.card) == 0:
					best = option
					break
		if not (fallback() if best.is_empty() else apply(best)): return false
	if not ck(k._players[0].get("b8_chu_peers",[]) == [1] and not k._has_skill(0,Hunt.ZHANG) and tags(0,ZHANG_TAG).is_empty(),
			"the winning compare and actual Chu Hai gains do not count as Zhangming"): return false
	for id: int in [1,2,3]:
		if not ck(apply(op("use",1,id)) and until_choice(0,"play"), "settle regular damage on the mission's opponent from physical card %d" % id): return false
	if not ck(k._players[0].get("b8_chu_terminal") == "success" and k._has_skill(0,Hunt.ZHANG)
			and not event("skill_lost",Hunt.XIANG).is_empty() and tags(0,ZHANG_TAG).is_empty(),
			"three legal hits install three pieces; the awakening hit does not award retroactive tags"): return false
	if live_window and not await prepare_window(): return false
	if not ck(await click_duel(33,2) and until_choice(0,"play"), "real subsequent damage triggers already-acquired Zhangming"): return false
	if not ck(tags(0,ZHANG_TAG) == [40,45] and tags(1,ZHANG_TAG).is_empty() and tags(2,ZHANG_TAG).is_empty()
			and not Hunt.exempt(k,0,32) and not Hunt.exempt(k,2,40), "only two real gain IDs qualify privately, not old hand or damage target"): return false
	if live_window:
		refresh_board()
		if not await compare_tag_pixels(ZHANG_TAG,40,45,"04-zhangming"): return false
		if not ck(await stable_input(), "Duel display has released the next input"): return false
	if not ck(await click_material(op("use",0,40)) and until_choice(0,"play") and tags(0,ZHANG_TAG) == [45],
			"actual use removes the tagged Wuzhong; an ordinary draw gains no new tag"): return false
	if live_window:
		refresh_board()
		if not ck(hand(40) == null and tile_tag(45,ZHANG_TAG), "the second tag remains on the exact held Dilu"): return false
		await capture_frame("05-zhangming-spent-wuzhong")
	return await finish_turn(ZHANG_TAG,45,"06-zhangming")


func run() -> void:
	create_timer(75).timeout.connect(func() -> void: ck(false, "timeout"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	live_window = not capture.is_empty()
	if not ck("--isolated-prefs" in OS.get_cmdline_user_args() and (not live_window
			or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750))),
			"isolated prefs and optional native Windows canvas"): return
	if not await pojiang() or not await zhangming(): return
	print("PC_POJIANG_ZHANGMING_HAND_", "WINDOW_PASS" if live_window else "RULES_PASS")
	quit(0)
