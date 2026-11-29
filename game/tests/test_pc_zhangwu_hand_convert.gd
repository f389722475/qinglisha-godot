extends "res://tests/test_pc_mou_luoshen_anchor.gd"
## Real 1679 progression: give a card with RenDe, then kill its recipient.
const LB := preload("res://rules/pc_native_mougong_liubei_rules.gd")
const NORMAL_SHA := 0
const GIFT := 1
const RED_PHYSICAL := 2
const BLACK_PHYSICAL := 3
const PEER_DUEL := 8

func check(ok: bool, message: String) -> bool:
	if ok: print("PASS ", message)
	else:
		failures += 1
		push_error("PC_ZHANGWU_1679: " + message)
	return ok

func make_game() -> bool:
	var heroes := [664, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var fixed := {NORMAL_SHA: ["spade", 7, "sha"], GIFT: ["heart", 5, "shan"],
		RED_PHYSICAL: ["heart", 2, "shan"], BLACK_PHYSICAL: ["club", 2, "shan"],
		PEER_DUEL: ["club", 1, "juedou"]}
	var deck: Array = []
	for i in 150:
		deck.append(fixed.get(i, ["heart" if i % 2 == 0 else "club", i % 13 + 1, "shan"]))
	kernel = K.new()
	return check(kernel.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"heroes": heroes, "roles": ["zhu","fan","zhong","fan","zhong","fan","fan","nei"], "hp": [4,1,4,4,4,4,4,4], "deck": deck}, H.REVISION_B5_V1),
		"native military-eights with Mou Liu Bei #664") and reach(0, "play")

func act(action: String, card := -1, peer := -1, effective := "") -> bool:
	var d := decision()
	for o: Dictionary in d.get("options", []):
		if o.action == action and (card < 0 or o.card == card) and (peer < 0 or o.target == peer) 				and (effective.is_empty() or o.effective == effective):
			return check(submit(o), "accepted 1679 path %s/%d/%d/%s" % [action, card, peer, effective])
	return check(false, "missing 1679 action %s/%d/%d/%s in %s" % [action, card, peer, effective, str(d)])

func for_color(color: String) -> int:
	return RED_PHYSICAL if color == "red" else BLACK_PHYSICAL

func private_face(id: int, seat := 0) -> Dictionary:
	for face: Dictionary in kernel.view_for(seat).hand:
		if int(face.id) == id:
			return face
	return {}

func overlay(id: int, seat := 0) -> String:
	return String(private_face(id, seat).get("native_convert_nature", ""))

func enter_color(color: String) -> bool:
	if not (make_game() and overlay(RED_PHYSICAL).is_empty() and overlay(BLACK_PHYSICAL).is_empty()
			and act(LB.GIVE) and reach(0, LB.ASK, "rd_cards") and act("select", GIFT)
			and act("commit") and reach(0, LB.ASK, "rd_peer") and act("choose_peer",-1,1) and reach(0,"play")):
		return false
	if not check(GIFT in kernel._players[1].hand and kernel._players[0].b18_ren_lifetime == [1],
		"natural gift records a separate living recipient before cause"):
		return false
	if not (act("use", NORMAL_SHA, 1) and reach(1,"dodge") and act("pass") and reach(0,LB.ASK,"zw_color")):
		return false
	if not check(overlay(for_color(color)).is_empty() and not kernel._present(1),
		"recipient death opens private color choice, not a hand preview until selection"):
		return false
	return act("choose_color", -1, -1, color) and reach(0,"play")

func verify_mark(color: String, request: String) -> bool:
	var id := for_color(color)
	var other := for_color("black" if color == "red" else "red")
	var face := private_face(id)
	var nature := "fire" if color == "red" else "thunder"
	var hash_before := kernel.fingerprint()
	var peer := kernel.view_for(2)
	return check(not face.is_empty() and face.type == "shan" and face.suit == ("heart" if color == "red" else "club")
		and int(face.rank) == 2 and overlay(id) == nature and overlay(other).is_empty()
		and LB.hand_convert_nature(kernel, 0, id) == nature and LB.hand_convert_nature(kernel, 0, -1).is_empty()
		and LB.hand_convert_nature(kernel, -1, id).is_empty()
		and LB.hand_convert_nature(kernel, 2, id).is_empty()
		and not kernel._public_card(id).has("native_convert_nature")
		and not str(peer.events).contains("native_convert_nature")
		and not str(peer.players).contains("native_convert_nature")
		and not str(peer.hand).contains("native_convert_nature")
		and kernel.fingerprint() == hash_before,
		"%s %s real hand keeps printed rank/suit/type; private nickname only, no replay or public projection mutation" % [color,request])

func path(color: String) -> void:
	if not (enter_color(color) and verify_mark(color, "play")): return
	var id := for_color(color)
	if not (act(LB.GIVE) and reach(0,LB.ASK,"rd_cards")
			and check(overlay(id).is_empty(), "give request immediately hides the preview")
			and act("pass") and reach(0,"play") and verify_mark(color, "returned play")): return
	if not (act("end") and reach(0,"discard")
			and check(overlay(id).is_empty() and id in kernel._players[0].hand,
				"discard request keeps original card with no preview")
			and reach(2,"play") and check(overlay(id).is_empty(), "another seat's play cannot project this owner hand preview")
			and act("use", PEER_DUEL, 0) and reach(0,"duel") and verify_mark(color, "duel Sha reply")): return
	var reply := option("respond", id)
	if not check(reply.get("skill") == LB.ZHANG and reply.get("nature") == overlay(id),
			"authoritative legal reply agrees with appearance nature"): return
	if not act("respond", id): return
	check(id not in kernel._players[0].hand and private_face(id).is_empty()
		and not kernel._public_card(id).has("native_convert_nature")
		and kernel.audit_zones().is_empty() and Replay.validate_replay(kernel.replay_record()).ok,
		"responsive use consumes physical material, public face remains unmarked, local replay validates")
	var previous: Array = kernel._players[0].hand.duplicate()
	if not reach(0, "play"): return
	var gained: Array = kernel.view_for(0).hand.filter(func(face: Dictionary) -> bool: return int(face.id) not in previous)
	var actual: Array[Dictionary] = []
	for face: Dictionary in gained:
		if String(face.get("native_convert_nature", "")) == ("fire" if color == "red" else "thunder"):
			actual.append(face)
	check(gained.size() >= 2 and not actual.is_empty() and Replay.validate_replay(kernel.replay_record()).ok,
		"new physical draws next round receive the same valid %s preview; replay remains deterministic" % color)

func compare_name(tile: Tile, color: String, id: int, nature: String) -> void:
	await create_timer(0.32).timeout
	var painted := await shot("01-zhangwu-%s-play" % color)
	var clean := host.current_view().duplicate(true)
	for face: Dictionary in clean.hand:
		if int(face.id) == id: face.erase("native_convert_nature")
	table.apply_view(clean)
	await create_timer(0.12).timeout
	var blank := await shot("01-zhangwu-%s-control" % color)
	if painted == null or blank == null: return
	var changed := 0
	var origin := Vector2i(tile.get_global_transform_with_canvas() *
		((Tile.FACE - Tile.CONVERT_SIZE) * 0.5 * tile._unit))
	var extent := Vector2i((Tile.CONVERT_SIZE * tile._unit).ceil())
	for y in extent.y:
		for x in extent.x:
			var pixel := origin + Vector2i(x, y)
			if Rect2i(Vector2i.ZERO, painted.get_size()).has_point(pixel):
				changed += int(painted.get_pixelv(pixel) != blank.get_pixelv(pixel))
	check(changed > 40 and hand(id) == tile, "%s original conversion name visible on same tile, changed pixels %d" % [nature, changed])
	await publish()

func live_color(color: String) -> void:
	if not enter_color(color): return
	var id := for_color(color)
	var other := for_color("black" if color == "red" else "red")
	var nature := "fire" if color == "red" else "thunder"
	await mount()
	var physical := hand(id)
	if not check(physical != null and physical._native_convert_nature == nature and hand(other) != null
			and hand(other)._native_convert_nature.is_empty(), "live hand draws only selected color %s" % color):
		await unmount()
		return
	await compare_name(physical, color, id, nature)
	if not (act(LB.GIVE) and reach(0,LB.ASK,"rd_cards")):
		await unmount()
		return
	await publish()
	check(hand(id) == physical and physical._native_convert_nature.is_empty(), "give temporarily clears the same card preview")
	await shot("02-zhangwu-%s-give" % color)
	if not (act("pass") and reach(0,"play") and act("end") and reach(0,"discard")):
		await unmount()
		return
	await publish()
	check(hand(id) == physical and physical._native_convert_nature.is_empty(), "discard cannot display the conversion preview")
	await shot("03-zhangwu-%s-discard" % color)
	if not (reach(2,"play") and act("use",PEER_DUEL,0) and reach(0,"duel")):
		await unmount()
		return
	await publish()
	check(hand(id) == physical and physical._native_convert_nature == nature, "same live physical card gets conversion back in duel response")
	await shot("04-zhangwu-%s-reply" % color)
	var expected: String = option("respond", id).get("id", "")
	await press(physical)
	if sent.is_empty() and button("ConfirmAction") != null:
		await press(button("ConfirmAction"))
	check(not expected.is_empty() and sent == [expected] and accepted and hand(id) == null
		and LB.hand_convert_nature(kernel,0,id).is_empty(), "live converted response submits once and consumes physical tile %s" % color)
	await shot("05-zhangwu-%s-consumed" % color)
	await unmount()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty() or (capture.is_absolute_path()
			and root.size == Vector2i(1334, 750) and DisplayServer.get_name() == "Windows")),
			"isolated rules script or actual 1334x750 PC window"):
		quit(2)
		return
	if capture.is_empty():
		path("red")
		path("black")
	else:
		DirAccess.make_dir_recursive_absolute(capture)
		await live_color("red")
		await live_color("black")
	print("PC_ZHANGWU_1679_PASS" if failures == 0 else "PC_ZHANGWU_1679_FAIL")
	quit(int(failures != 0))
