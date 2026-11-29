extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Legal military-8 + real private widget. No state injection or direct tile marking.
const Fu := preload("res://rules/pc_native_shi_yuji_rules.gd")
const Prefs := preload("res://application/client_preferences.gd")
const WATER_NODE := ^"NativeFuJiWater"


func tagged(viewer: int, subject: int) -> Array:
	return k.view_for(viewer).players[subject].get("fuji_cards", [])


func boot() -> bool:
	var generals := [3, 825, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 140:
		var kind: String = "sha" if i in [4, 6] else "shan"
		var suit: String = "heart" if i == 4 else "club" if i % 2 else "spade"
		deck.append([suit, i % 13 + 1, kind])
	k = K.new()
	return check(k.start_military_hero_batch(81, generals[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "deck": deck, "heroes": generals}, H.REVISION_B5_V1)
		and reach(1, "play"), "natural military eight, local Zhang Fei is the remote FuJi recipient")


func begin_gift() -> bool:
	return (play(Fu.GIFT) and play("select", 4) and play("select", 5) and play("commit")
		and check(decision().kind == Fu.ASK and decision().stage == "fu_assign"
			and tagged(0, 0).is_empty() and tagged(2, 2).is_empty(), "revealed only, no gift tags")
		and play("fu_recipient", 4, 0) and check(tagged(0, 0).is_empty() and tagged(2, 2).is_empty(),
			"first assignment still waiting for the complete legal group"))


func resolve_gift() -> bool:
	return (play("fu_recipient", 5, 2)
		and check(tagged(0, 0) == [4] and tagged(2, 2) == [5]
			and tagged(0, 2).is_empty() and tagged(2, 0).is_empty()
			and tagged(1, 0).is_empty() and tagged(1, 1).is_empty()
			and k.view_for(1).players[1].get("fuji_next") == ["sha", "shan"],
			"exact private IDs on actual recipients; source waiting triggers are not hand WATER"))


func enter_local_play() -> bool:
	return (play("use", 6, 2) and reach(2, "dodge") and play("respond", 5)
		and check(tagged(0, 0) == [4] and tagged(2, 2).is_empty() and k._discard.has(5),
			"actual Dodge expires only the remote recipient's mark")
		and reach(0, "play")
		and check(tagged(0, 0) == [4], "local effect persists across requests and into a later turn"))


func used_real_card() -> bool:
	var events: Array = k.view_for(0).events.filter(func(ev: Dictionary) -> bool:
		return ev.kind == "use" and int(ev.actor) == 0)
	return check(not k._players[0].hand.has(4) and tagged(0, 0).is_empty() and not events.is_empty()
		and events.back().get("card") == "sha" and not events.back().get("virtual", true)
		and int(events.back().get("shown", {}).get("id", -1)) == 4
		and REPLAY.validate_replay(k.replay_record(), true).ok and k.audit_zones().is_empty(),
		"committed actual use clears the ID; strict replay and zone audit pass")


func rules() -> bool:
	return (boot() and begin_gift() and resolve_gift() and enter_local_play()
		and play("use", 4, 1) and used_real_card())


func attached(tile: Tile) -> Node2D:
	return tile.get_node_or_null(WATER_NODE) as Node2D if is_instance_valid(tile) else null


func local_water_count() -> int:
	return table._row.get_children().filter(func(node: Node) -> bool:
		return attached(node as Tile) != null).size()


func distinct_pixels(a: Image, b: Image, rect: Rect2i, minimum_delta := 0.045) -> int:
	var change := 0
	if a == null or b == null or a.get_size() != b.get_size():
		return 0
	var roi := rect.intersection(Rect2i(Vector2i.ZERO, a.get_size()))
	for y: int in range(roi.position.y, roi.end.y):
		for x: int in range(roi.position.x, roi.end.x):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			change += int(absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > minimum_delta)
	return change


func water_pixels(tile: Tile, water: Node2D) -> bool:
	var t := tile.get_global_transform_with_canvas()
	var extent := Tile.FACE * tile._unit
	# Inner face ignores adjacent-card overdraw. The FX can extend outside this
	# ROI; the source is not hard-masked to the tile's exposed hit strip.
	var roi := Rect2i(Vector2i(t * (extent * 0.12)), Vector2i(extent * Vector2(0.48, 0.76)))
	var a := await take_photo("03-water-on-phase-a")
	await create_timer(0.47).timeout
	var b := await take_photo("04-water-on-phase-b")
	if not check(distinct_pixels(a, b, roi) >= 120,
		"real framebuffer pixels changed under the live loop, not merely a visible node"):
		return false
	var without := host.current_view().duplicate(true)
	without.players[0].erase("fuji_cards")
	table.apply_view(without)
	for _i in 3: await process_frame
	var control := await take_photo("05-pixels-no-tag-control")
	if not check(tile == hand(4) and attached(tile) == null and local_water_count() == 0
		and distinct_pixels(b, control, roi) >= 100,
		"same rendered card without tag has no water; framebuffer A/B"):
		return false
	await publish()
	var restored := attached(tile)
	return check(restored != null and restored != water and tile == hand(4) and local_water_count() == 1,
		"turning only the private snapshot mark off/on cannot duplicate an effect")


func window_path() -> bool:
	if not boot(): return false
	await begin_table()
	if not begin_gift(): return false
	await publish()
	if not check(hand(4) == null and local_water_count() == 0, "pre-grant UI has no artificial card or water"):
		return false
	await take_photo("01-before-gift")
	if not resolve_gift(): return false
	await publish()
	var tile := hand(4)
	var water := attached(tile)
	if not check(water != null and local_water_count() == 1 and attached(hand(0)) == null
		and water.position.is_equal_approx(Tile.FACE * tile._unit * 0.5)
		and water.scale.is_equal_approx(Vector2.ONE * tile._unit) and water.z_index == 0
		and not tile.clip_contents,
		"one rendered WATER, on full-card center, inherited z, neighboring physical tile has none"):
		return false
	await take_photo("02-after-gift-waiting")
	await publish()
	if not check(tile == hand(4) and attached(tile) == water, "shared render refresh keeps exact tile and live evaluator"):
		return false
	var was_sorted: bool = table._sorted
	if not await click(table.get_node(^"SortHand") as Control): return false
	if not check(table._sorted != was_sorted and tile == hand(4) and attached(tile) == water,
		"real sort button redisplays the same card/evaluator without restarting it"):
		return false
	Prefs.live().choose_motion("off")
	if not check(attached(tile) == water and not water.is_processing(),
		"live preference pauses the same rig immediately, without a new view"):
		return false
	Prefs.live().choose_motion("full")
	if not check(attached(tile) == water and water.is_processing(),
		"live preference resumes the same rig"):
		return false
	if not await water_pixels(tile, water): return false
	water = attached(tile)
	if not enter_local_play(): return false
	await publish()
	if not check(tile == hand(4) and attached(tile) == water and local_water_count() == 1,
		"same mark/tile/evaluator survive opponent response and next normal player turn"):
		return false
	var sent := sends
	if not await click(tile): return false
	if not await click(table._layout_seats[1].face_hit): return false
	var confirm := button("ConfirmAction")
	if not check(sends == sent and confirm != null and not confirm.disabled
		and attached(tile) == water and tile.selected, "drafting exact real card and target emits nothing and retains water"):
		return false
	await take_photo("06-selected-real-sha")
	if not await click(confirm): return false
	return (check(accepted and sends == sent + 1 and hand(4) == null and local_water_count() == 0,
		"one confirmed production receipt removes hand tile and water") and used_real_card()
		and await after_use_photo())


func after_use_photo() -> bool:
	await take_photo("07-after-real-use")
	return true


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty()
		or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750))),
		"isolated native window or headless rule check"):
		quit(2)
		return
	var ok: bool
	if capture.is_empty():
		ok = rules()
	else:
		DirAccess.make_dir_recursive_absolute(capture)
		Prefs.live().choose_motion("full")
		ok = await window_path()
		if is_instance_valid(host): await end_table()
	print("PC_FUJI_1374_WATER_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures != 0))
