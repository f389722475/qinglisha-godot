extends "res://tests/test_pc_fuji_library.gd"
## Real room and renderer. White-box reading of snapshots is only for assertions.
const SYMBOLS := preload("res://presentation/original_pc/hud/divine_mark_area.gd")


func form_boot() -> bool:
	var roster := [825, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 140:
		deck.append(["club", id % 13 + 1, "sha" if id == 4 else "shan"])
	k = K.new()
	return check(k.start_military_hero_batch(81, roster[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": roster, "deck": deck}, H.REVISION_B5_V1),
		"real military-8, 825 is viewer 0")


func dao() -> Dictionary:
	return own().get("pc_dao_status", {})


func dodge_via_dao(active_payer: bool) -> bool:
	var key := "1:h" if active_payer else "0:c0"
	for source: Dictionary in decision().get("pc_daozhuan", {}).get("sources", []):
		if source.key != key: continue
		for entry: Dictionary in source.offers:
			if entry.form == "shan" and int(entry.target) == 0:
				return check(submit(entry.id).ok, "legal real response with material " + key)
	return check(false, "natural usable Dao receipt " + key)


func status_is(mode: String, names: Array = []) -> bool:
	var expected := {"mode": mode}
	if mode == "remaining": expected.names = names
	return check(dao() == expected and k.view_for(2).players[0].get("pc_dao_status") == expected,
		"same public Dao status from holder and another seat: " + mode + " " + str(names))


func symbols() -> Control:
	return table._layout_seats[0].divine_marks


func natural_symbols(active_payer: bool) -> bool:
	if not (form_boot() and reach(1, "play") and play("use", 4, 0) and reach(0, "dodge")
		and check(dao().is_empty(), "no status item before any authoritative Dao state")):
		return false
	if not capture.is_empty(): await begin_table()
	if not (dodge_via_dao(active_payer) and status_is("invalid" if active_payer else "unavailable")):
		return false
	if not capture.is_empty():
		await publish()
		var mark := symbols()
		var expected := "道转 技能失效" if active_payer else "道转 无法使用"
		if not check(mark.is_visible_in_tree() and mark._values == PackedStringArray([expected])
			and not mark._library_enabled, "retail caption mounts as a status item, not card library or skill button"):
			return false
		await take_photo("06-dao-round-locked" if active_payer else "04-dao-turn-spent")
		if not await click(mark): return false
		if not check(sends == 0 and table._card_library == null
			and (table._face_actions == null or not table._face_actions.visible), "pure status hit does not cast or fall through to portrait"):
			return false
	if active_payer:
		if not (reach(2, "play") and status_is("invalid")): return false
	else:
		if not (reach(2, "play") and status_is("remaining", ["sha", "tao", "jiu"])): return false
		if not capture.is_empty():
			await publish()
			if not check(symbols()._values == PackedStringArray(["道转 杀桃酒"]),
				"next actor clears the per-turn gate but does not restore the spent Shan name"):
				return false
			await take_photo("05-dao-remaining-names")
	if not (reach(0, "play") and status_is("remaining", ["sha", "shan", "tao", "jiu"])):
		return false
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"strict playback and zones with each Dao status branch")


func copied_spell_status() -> bool:
	var roster := [825, 915, 3, 9, 10, 14, 19, 25].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 140:
		deck.append(["club", id % 13 + 1, "shan"])
	k = K.new()
	if not (check(k.start_military_hero_batch(81, roster[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": roster, "deck": deck}, H.REVISION_B5_V1),
		"natural military room with distinct copied-skill owner")
		and reach(1, Qiao.ASK, "yin_peer") and play("choose_peer", -1, 0)):
		return false
	var learn := ""
	for row: Dictionary in decision().options:
		if row.action == "learn_spell" and int(row.get("spell_id", -1)) == 1375: learn = row.id
	if not (check(not learn.is_empty() and submit(learn).ok and k._has_skill(1, Yu.DAOSKILL),
			"Xiaoqiao actually acquires DaoZhuan") and reach(1, "play")):
		return false
	var fire := ""
	for source: Dictionary in decision().pc_daozhuan.sources:
		if source.key != "1:c4": continue
		for entry: Dictionary in source.offers:
			if entry.form == "sha" and entry.nature == "fire" and int(entry.target) == 2:
				fire = entry.id
	if not check(not fire.is_empty() and submit(fire).ok, "copied Dao resolves legal Fire Sha with real local price"):
		return false
	if not check(k.view_for(0).players[1].get("pc_dao_status") == {"mode": "invalid"}
			and dao().is_empty(), "state belongs to actual copied skill owner, not the printed source seat"):
		return false
	if not (reach(1, Qiao.ASK, "yin_peer") and play("choose_peer", -1, 0)): return false
	return check(not k._has_skill(1, Yu.DAOSKILL, true) and k._players[1].has("b5_dao_names")
		and not k.view_for(0).players[1].has("pc_dao_status"),
		"real skill loss removes the sign even with historical usage state remaining") \
		and check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
			"copied display state does not change replay or physical zones")


func before_gifts() -> bool:
	return boot() and reach(1, "play") and gift(4) and reach(2, Qiao.ASK, "yin_peer") \
		and play("choose_peer", -1, 1) and gain_1374() and reach(2, "play") and gift(8) and reach(0, "play")


func library_privacy() -> bool:
	for viewer: int in [1, 2, 3, 7]:
		var p: Dictionary = k.view_for(viewer).players[0]
		if not check(not p.has("pc_fuji_counts") and not p.has("pc_fuji_library") and not p.has("fuji_cards")
			and Library.rows(p).is_empty(), "nonholder %d has no concealed source row, count or face" % viewer):
			return false
	return true


func library_window() -> bool:
	if not (before_gifts() and library_privacy()): return false
	await begin_table()
	var mark := symbols()
	var counts: Array = own().pc_fuji_counts
	if not check(mark.is_visible_in_tree() and counts == [{"source": 1, "count": 1}, {"source": 2, "count": 1}]
		and mark._values == PackedStringArray(["符济 1", "符济 1"]), "two native per-source BuffArea labels; no aggregated or doubled label"):
		return false
	await take_photo("01-fuji-source-buffs")
	var hash_before := k.fingerprint()
	if not await click(mark): return false
	var lib: Control = table._card_library
	if not check(lib != null and lib.visible and lib.seat == 0
		and lib.find_child("LibraryCard_1374_1_4", true, false) != null
		and lib.find_child("LibraryCard_1374_2_8", true, false) != null
		and sends == 0 and k.fingerprint() == hash_before, "click the actual BuffArea to open two private read-only rows"):
		return false
	var tile := lib.find_child("LibraryCard_1374_1_4", true, false) as Tile
	var rig := tile.get_node_or_null("NativeFuJiWater") as Node2D
	if not check(rig != null and rig.is_visible_in_tree() and rig.is_processing(),
		"retail read-only physical card runs the existing FuJi WATER tile renderer"):
		return false
	var a := await take_photo("02-fuji-private-two-rows")
	await create_timer(0.47).timeout
	var b := await take_photo("02b-fuji-library-water-second-pose")
	var at := Vector2i(rig.get_global_transform_with_canvas().origin)
	var changed := 0
	for y in range(at.y - 38, at.y + 40):
		for x in range(at.x - 35, at.x + 36):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.045: changed += 1
	if not check(changed > 100, "two actual camera frames differ inside the private card face"):
		return false
	# Exercise actual authority refresh while the read-only inspection window
	# is open: each legal use comes through the real published view.
	if not play("use", 4, 1): return false
	await publish()
	if not check(lib.visible and lib.find_child("LibraryRow_1374_1", true, false) == null
		and lib.find_child("LibraryCard_1374_2_8", true, false) != null
		and mark._values == PackedStringArray(["符济 1"]), "live receipt drops only the depleted holder/source row"):
		return false
	await take_photo("03-fuji-source-two-remains")
	if not (reach(0, "play") and play("use", 8, 1)): return false
	await publish()
	return check(not lib.visible and not mark.visible and mark._values.is_empty() and library_privacy(),
		"last legal use closes the empty library; no stale count, face or watermark") \
		and check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok, "legal Fujis replay strictly")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty() or (capture.is_absolute_path()
		and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750))),
		"isolated headless rules or true Windows window, 1334x750"):
		quit(2)
		return
	var ok: bool
	if capture.is_empty():
		ok = await natural_symbols(false) and await natural_symbols(true)
		ok = (ok and copied_spell_status() and before_gifts() and library_privacy() and SYMBOLS._daozhuan_caption({"mode": "remaining", "names": []}) == "道转 ")
	else:
		DirAccess.make_dir_recursive_absolute(capture)
		ok = await library_window()
		if is_instance_valid(host): await end_table()
		if ok: ok = await natural_symbols(false)
		if is_instance_valid(host): await end_table()
		if ok: ok = await natural_symbols(true)
		if is_instance_valid(host): await end_table()
	print("PC_085_YUJI_STATUS_WINDOW_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures != 0))
