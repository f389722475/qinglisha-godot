extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## 使用真实牌把武翊从 3 种推到 4 种；不在夹具内写武翊状态。
const Wu := preload("res://rules/pc_native_shi_zhaoyun_rules.gd")
const Prefs := preload("res://application/client_preferences.gd")
const FIELD := "pc_wuyi_hand_longlin"


func through_three() -> bool:
	k = K.new()
	var heroes := [925, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 150:
		var kind := "sha" if i in [0, 4, 28] else "jiu" if i == 1 else "tao" if i == 2 else "shan"
		deck.append(["heart", i % 13 + 1, kind])
	if not check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
			{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1),
			"native-role ID 925 in military-8"):
		return false
	if not (reach(0, "play") and play("use", 1, 0) and play("use", 0, 1) and reach(1, "play")): return false
	if not check(Wu.names(k, 0) == 2 and k._players[0].b9_wu_names == ["jiu", "sha"],
			"two actual played basic types, no qualified four-name receipt yet"): return false
	if not (play("use", 4, 0) and play("respond", 3) and reach(7, "play")): return false
	if not check(Wu.names(k, 0) == 3 and k._players[0].b9_wu_names == ["jiu", "sha", "shan"],
			"normal Dodge from physical hand adds a third, not from virtual WuYi"): return false
	var hp: int = k._players[0].hp
	if not (play("use", 28, 0) and play("pass") and reach(0, "play")): return false
	return check(k._players[0].hp == hp - 1 and 2 in k._players[0].hand and not k.view_for(0).players[0].has(FIELD),
		"real damage enables a Peach; visible holder did not cross fourth threshold yet")


func qualified() -> bool:
	return check(Wu.names(k, 0) == 4 and k._players[0].b9_wu_names == ["jiu","sha","shan","tao"]
		and k.view_for(0).players[0].get(FIELD, false) and not k.view_for(1).players[0].has(FIELD),
		"exact four-name proof, overlay projected only to owner")


func diff_pixels(before: Image, after: Image, band: Rect2i) -> int:
	if before == null or after == null or before.get_size() != Vector2i(1334, 750) or after.get_size() != before.get_size(): return 0
	var result := 0
	for y in range(band.position.y, band.end.y):
		for x in range(band.position.x, band.end.x):
			result += int(before.get_pixel(x, y) != after.get_pixel(x, y))
	return result


func run_window() -> void:
	if not through_three(): return
	await begin_table()
	await create_timer(0.45).timeout
	check(table._wuyi_hand == null, "three forms do not open the native Spine layer")
	await take_photo("01-wuyi-three-types")
	if not play("use", 2, 0):
		await end_table()
		return
	await publish()
	if not qualified():
		await end_table()
		return
	var rig = table._wuyi_hand
	if not check(is_instance_valid(rig) and rig.position == Vector2(667, 635) and rig.scale == Vector2.ONE
			and rig.get_index() < table._scroll.get_index() and rig._pages.size() == 6
			and is_equal_approx(rig.duration, 49.0 / 30.0),
			"the exact six-page original track at native anchor and below real hand strip"):
		await end_table()
		return
	# Wait until the actual played card flight finishes, rather than
	# letting unrelated transitioning cards count as animated hand pixels.
	await create_timer(1.05).timeout
	rig.set_process(false)
	var a := await take_photo("02-wuyi-four-active")
	check(rig.advance(0.27), "next native Spine pose")
	var b := await take_photo("03-wuyi-next-pose")
	rig.hide()
	var control := await take_photo("04-wuyi-same-view-no-layer")
	rig.show()
	var band := Rect2i(5, 516, 1324, 228)
	var changed := diff_pixels(a, b, band)
	var genuine := diff_pixels(b, control, band)
	check(changed > 1000 and genuine > 2000,
		"rendered native timeline changes %d hand-area pixels, visible effect contributes %d" % [changed, genuine])
	var pos: Vector2 = rig.position
	var regular := host.current_view()
	table.apply_view(regular)
	check(table._wuyi_hand == rig and rig.position == pos, "same active view reuses one animation")
	# A separate actual rule view demonstrates no leakage, including a
	# new delivery to the same Table without relying on room teardown.
	var stripped := regular.duplicate(true)
	stripped.players[0].erase(FIELD)
	table.apply_view(stripped)
	check(table._wuyi_hand == null and not rig.visible, "inactive owner view clears the effect immediately")
	await take_photo("05-wuyi-cleared")
	table.apply_view(regular)
	var next = table._wuyi_hand
	check(is_instance_valid(next) and next != rig, "later genuine owner view can recreate the exact track")
	table.prepare_picker("zhu")
	check(table._wuyi_hand == null and not next.visible, "choice-room entry removes old hand layer")
	Prefs.live().choose_motion("off")
	Prefs.live().choose_motion("full")
	check(table._wuyi_hand == null, "settings in the choice room cannot resurrect a previous match's effect")
	await end_table()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty()
			or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750))),
			"isolated native-size test"):
		quit(2)
		return
	if capture.is_empty():
		if through_three() and play("use", 2, 0) and qualified():
			check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
				"real rule zones and strict replay")
	else:
		Prefs.live().choose_motion("full")
		await run_window()
	print("PC_WUYI_HAND_1673_PASS" if failures == 0 else "PC_WUYI_HAND_1673_FAIL")
	quit(int(failures != 0))
