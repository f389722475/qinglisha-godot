extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Natural military-8, two legal sources of the same skill, exact private library.
const Qiao := preload("res://rules/pc_native_shi_xiaoqiao_rules.gd")
const Yu := preload("res://rules/pc_native_shi_yuji_rules.gd")
const Library := preload("res://presentation/original_pc/hud/card_library.gd")
const Prefs := preload("res://application/client_preferences.gd")


func boot() -> bool:
	var heroes := [3, 825, 915, 9, 10, 14, 19, 25].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 140:
		deck.append(["heart" if i in [4, 8] else "club", i % 13 + 1, "sha" if i in [4, 8] else "shan"])
	k = K.new()
	return check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1),
		"real military-8, source seat 1 is 825 and source seat 2 will legally borrow")


func gain_1374() -> bool:
	for row: Dictionary in decision().options:
		if row.action == "learn_spell" and int(row.get("spell_id", 0)) == 1374 and int(row.target) == 1:
			return check(submit(row.id).ok and k._has_skill(2, Yu.FUJI) and k._has_skill(1, Yu.FUJI),
				"native 1374 legally borrowed; both source seats keep the skill")
	return check(false, "natural exact 1374 learn option")


func gift(id: int) -> bool:
	return play(Yu.GIFT) and play("select", id) and play("commit") and play("fu_recipient", id, 0)


func own() -> Dictionary:
	return k.view_for(0).players[0]


func match_rows(rows: Array[Dictionary], keys: Array, ids: Array) -> bool:
	if rows.size() != keys.size() or keys.size() != ids.size():
		return false
	for i: int in rows.size():
		var row := rows[i]
		if (row.get("key") != keys[i] or row.get("label") != "符济" or not row.get("separate_count", false)
				or row.get("faces", []).map(func(face: Dictionary) -> int: return int(face.id)) != ids[i]):
			return false
	return true


func collapse_and_resume(lib: Library, tile: Tile, water: Node2D) -> bool:
	var pulses := [0]
	water.connect(&"pose_sampled", func(_packet: Array, _paged: bool) -> void: pulses[0] += 1)
	await process_frame
	await process_frame
	if not check(pulses[0] > 0, "visible full-motion library advances its animator"):
		return false
	lib._toggle()
	await lib._expand.finished
	var paused := int(pulses[0])
	for _i in 4: await process_frame
	if not check(not lib._crop.visible and pulses[0] == paused,
		"fully collapsed library has no continuing WATER evaluation"):
		return false
	lib._toggle()
	await lib._expand.finished
	for _i in 4: await process_frame
	return check(lib._crop.visible and tile.get_node_or_null(^"NativeFuJiWater") == water and pulses[0] > paused,
		"expanding resumes the same live animator")


func _run() -> void:
	var ok: bool = boot() and reach(1, "play") and gift(4) and reach(2, Qiao.ASK, "yin_peer")
	if ok:
		ok = play("choose_peer", -1, 1) and gain_1374() and reach(2, "play") and gift(8) and reach(0, "play")
	if ok:
		ok = check(match_rows(Library.rows(own()), ["1374_1", "1374_2"], [[4], [8]])
			and own().get("fuji_cards", []) == [4, 8], "two separately keyed 「符济」 rows; consumer WATER keeps original ID array")
	for viewer: int in [1, 2, 3]:
		if not ok:
			break
		var observer: Dictionary = k.view_for(viewer).players[0]
		ok = check(not observer.has("pc_fuji_library") and not observer.has("fuji_cards") and Library.rows(observer).is_empty(),
			"nonholder seat %d cannot obtain other player's entity rows" % viewer)
	if ok:
		var lib := Library.new()
		root.add_child(lib)
		var before := k.fingerprint()
		Prefs.live().choose_motion("off")
		lib.show_player(0, own())
		var first := lib.find_child("LibraryCard_1374_1_4", true, false) as Tile
		var second := lib.find_child("LibraryCard_1374_2_8", true, false) as Tile
		ok = check(lib.visible and lib.seat == 0 and first != null and second != null
			and first.mouse_filter == Control.MOUSE_FILTER_IGNORE and second.disabled and before == k.fingerprint(),
			"one existing card library shows two readonly cards, with no state mutation")
		if ok:
			var water := first.get_node_or_null(^"NativeFuJiWater") as Node2D
			ok = check(water != null and second.has_node(^"NativeFuJiWater") and not water.is_processing(),
				"real private library faces use shared WATER and respect reduced motion")
			if ok:
				Prefs.live().choose_motion("full")
				ok = check(first.get_node_or_null(^"NativeFuJiWater") == water and water.is_processing(),
					"motion toggle resumes the same per-card library WATER rig")
			if ok:
				ok = await collapse_and_resume(lib, first, water)
		if ok:
			ok = play("use", 4, 1) and check(match_rows(Library.rows(own()), ["1374_2"], [[8]]),
				"real cast consumes only the first source's physical card")
		if ok:
			lib.sync_player(own())
			ok = check(lib.visible and lib.find_child("LibraryRow_1374_1", true, false) == null
				and lib.find_child("LibraryCard_1374_2_8", true, false) != null
				and (not is_instance_valid(first) or not first.is_inside_tree()),
				"view refresh removes only depleted row and detaches its animator")
		if ok:
			ok = reach(0, "play") and play("use", 8, 1)
		if ok:
			lib.sync_player(own())
			ok = check(Library.rows(own()).is_empty() and not lib.visible and lib.seat < 0,
				"final consumed source dismisses empty library")
			if ok:
				ok = check(lib._fuji_tiles.is_empty() and lib._cards.get_child_count() == 0, "closed library retains no WATER child")
		lib.queue_free()
		await process_frame
	if ok:
		ok = check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
			"strict replay and physical zone conservation")
	print("PC_FUJI_1374_SOURCE_LIBRARY_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures != 0))
