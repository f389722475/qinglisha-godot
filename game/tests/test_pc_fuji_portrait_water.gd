extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## The printed hand, public seat state and real viewport are separate proofs.
const Fu := preload("res://rules/pc_native_shi_yuji_rules.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Water := preload("res://presentation/original_pc/table/fuji_portrait_water.gd")


func boot() -> bool:
	var roster := [825, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 140:
		deck.append(["spade" if id % 2 == 0 else "club", id % 13 + 1, "sha" if id in [2, 4] else "shan"])
	k = K.new()
	return check(k.start_military_hero_batch(81, roster[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "deck": deck, "heroes": roster}, H.REVISION_B5_V1),
		"natural military-8 seed 81")


func flags(seat := 0, viewer := 0) -> Array:
	return k.view_for(viewer).players[seat].get("fuji_next", [])


func stage_gift() -> bool:
	return reach(0, "play") and play(Fu.GIFT) and play("select", 0) and play("select", 1) \
		and play("commit") and play("fu_recipient", 0, 1) \
		and check(flags().is_empty(), "selecting a gift and a partial assignment do not create portrait WATER")


func give_last() -> bool:
	return play("fu_recipient", 1, 2) and check(flags() == ["sha", "shan"]
		and flags(0, 1) == flags() and flags(0, 2) == flags()
		and flags(1, 1).is_empty() and flags(2, 2).is_empty(),
		"only the caster has the two public portrait flags, from all viewers")


func spend_sha() -> bool:
	return play("use", 2, 1) and reach(1, "dodge") and check(flags() == ["shan"]
		and flags(0, 1) == flags(), "a physical Sha leaves only the waiting Shan flag")


func spend_shan() -> bool:
	return play("pass") and reach(1, "play") and play("use", 4, 0) and reach(0, "dodge") \
		and play("respond", 3) and check(flags().is_empty() and flags(0, 1).is_empty(),
			"a physical Shan response clears the last flag for all viewers")


func ledger() -> bool:
	return check(REPLAY.validate_replay(k.replay_record(), true).ok and k.audit_zones().is_empty(),
		"strict replay and physical zones")


func rules() -> bool:
	return boot() and stage_gift() and give_last() and spend_sha() and spend_shan() and ledger() \
		and boot() and stage_gift() and give_last() and play("end") and reach(0, "play") \
		and check(flags().is_empty(), "unused buffs expire at the caster's next play") and ledger() \
		and boot() and reach(0, "play") and play(Fu.GIFT) and play("select", 0) and play("commit") \
		and play("fu_recipient", 0, 1) and check(flags().is_empty() and k.view_for(1).players[1].get("fuji_cards") == [0],
			"a gift alone marks its recipient card but does not qualify caster portrait") and ledger()


func portrait(index := 0) -> Water:
	return table._layout_seats[index]._fuji_portrait_water as Water


func changed_pixels(a: Image, b: Image, at: Vector2i) -> int:
	if a == null or b == null or a.get_size() != b.get_size():
		return 0
	var region := Rect2i(at - Vector2i(45, 65), Vector2i(90, 130))
	var roi := region.intersection(Rect2i(Vector2i.ZERO, a.get_size()))
	var changed := 0
	for y in range(roi.position.y, roi.end.y):
		for x in range(roi.position.x, roi.end.x):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			changed += int(absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.04)
	return changed


func check_pixels(fx: Water) -> bool:
	var origin := Vector2i(fx.get_global_transform_with_canvas().origin)
	var a := await take_photo("02-portrait-water-phase-a")
	await create_timer(0.51).timeout
	var b := await take_photo("03-portrait-water-phase-b")
	if not check(changed_pixels(a, b, origin) > 180, "Spine loop changes actual portrait-region framebuffer pixels"):
		return false
	# A visual control only: identical rules/viewport; remove this one public
	# display key in the test snapshot, then restore the unchanged real view.
	var control := host.current_view().duplicate(true)
	control.players[0].erase("fuji_next")
	table.apply_view(control)
	for _i in 4: await process_frame
	var c := await take_photo("04-same-portrait-without-water-control")
	if not check(not fx.visible and portrait() == fx and changed_pixels(b, c, origin) > 180,
		"same seat pixels lose WATER when only the display key is absent"):
		return false
	await publish()
	return check(fx.visible and portrait() == fx, "public-state refresh reuses the portrait rig")


func window_path() -> bool:
	if not boot(): return false
	await begin_table()
	if not stage_gift(): return false
	await publish()
	if not check(portrait() == null, "no portrait rig during partial assignment"): return false
	await take_photo("01-portrait-before-complete-gift")
	if not give_last(): return false
	await publish()
	var fx := portrait()
	if not check(fx != null and fx.is_visible_in_tree() and fx.is_processing() and portrait(1) == null
		and portrait(2) == null and fx.get_parent() == table._layout_seats[0]._origin
		and fx.position.is_equal_approx(Vector2(87.5, 104.5))
		and fx.scale == Vector2.ONE and is_equal_approx(fx.duration, 4.0),
		"real four-second portrait rig on caster plate center minus 12, none on recipients"):
		return false
	Prefs.live().choose_motion("off")
	if not check(fx.visible and not fx.is_processing(), "motion setting retains static WATER and pauses the rig"): return false
	Prefs.live().choose_motion("full")
	if not check(fx.visible and fx.is_processing() and portrait() == fx, "motion resumes the same rig"): return false
	if not await check_pixels(fx) or not spend_sha(): return false
	await publish()
	if not check(fx.visible and portrait() == fx, "one remaining flag retains the same rig"): return false
	await take_photo("05-portrait-water-after-sha")
	if not spend_shan(): return false
	await publish()
	if not check(not fx.visible and not fx.is_processing(), "last flag hides the rig and stops its frame updates"): return false
	await take_photo("06-portrait-after-last-shan")
	return ledger()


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
	print("PC_FUJI_1374_PORTRAIT_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures != 0))
