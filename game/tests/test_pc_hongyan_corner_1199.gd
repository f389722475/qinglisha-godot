extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Actual private hand projection and real Use/Discard/Show decisions, not edited suit flags.
const Corner := preload("res://presentation/original_pc/hand/hongyan_corner.gd")
const Prefs := preload("res://application/client_preferences.gd")


func boot(hero: int) -> bool:
	var ids := [hero, 3, 9, 10, 14, 19, 25, 28].map(func(n: int) -> String: return H.key(n))
	var deck: Array = []
	for i in 150:
		var kind := "sha" if i == 0 else "huogong" if i == 4 else "shan"
		var suit := "spade" if i in [0,2] else "heart"
		deck.append([suit, i % 13 + 1, kind])
	k = K.new()
	return check(k.start_military_hero_batch(81, ids[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": ids, "deck": deck}, H.REVISION_B5_V1),
		"actual role carrying spell 1199: %d" % hero)


func first_card(view: Dictionary) -> Dictionary:
	for card: Dictionary in view.hand:
		if int(card.id) == 0: return card
	return {}


func rule_view(permit_heart: bool, label: String) -> bool:
	var view := k.view_for(0)
	var real := first_card(view)
	if not check(not real.is_empty() and real.get("pc_hongyan_hand") == true and real.suit == "heart"
			and real.printed_suit == "spade" and not k._cards[0].has("pc_hongyan_hand")
			and not k.view_for(1).hand.any(func(card: Dictionary) -> bool: return card.has("pc_hongyan_hand")),
			"held-spade tag is private and effective rule suit remains heart: " + label): return false
	var owned := {}
	for face: Dictionary in view.hand: owned[int(face.id)] = true
	var permitted := Corner.allow_heart(view.decision, 0, owned)
	var painted := Corner.paint(real, permitted)
	return check(permitted == permit_heart and painted.pc_corner.ink_suit == "spade"
		and painted.pc_corner.suit == ("heart" if permit_heart else "spade") and not real.has("pc_corner"),
		"original action-gated corner, separate black point ink: " + label)


func to_show() -> bool:
	return reach(1,"play") and play("use",4,0) and reach(0,"fire_show")


func tile_corner(tile: Tile, permit_heart: bool) -> bool:
	if tile == null: return false
	var key := "pokercolor%d" % int(Tile.SUITS["heart" if permit_heart else "spade"])
	return tile._layers.any(func(layer: Dictionary) -> bool: return layer.frame == key and layer.at == Vector2(5,30)) \
		and tile._layers.any(func(layer: Dictionary) -> bool: return layer.frame == &"num_b_1" and layer.at == Vector2(7,7)) \
		and not tile._layers.any(func(layer: Dictionary) -> bool: return layer.frame == &"num_r_1")


func rule_case(hero: int) -> void:
	if not (boot(hero) and reach(0,"play") and rule_view(true,"own use")): return
	if not (play("end") and reach(0,"discard") and rule_view(true,"real discard")
			and reach(1,"play") and rule_view(false,"other player uses")): return
	if to_show() and rule_view(false,"Fire Attack asks to show, not use, give or discard"):
		check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
			"no new rule or replay state for the hand corner")


func window_case(hero: int) -> void:
	if not (boot(hero) and reach(0,"play")): return
	await begin_table()
	var tile := hand(0)
	check(tile_corner(tile,true), "actual use window: red heart icon, black printed A")
	await take_photo("01-%d-use-heart-black-rank" % hero)
	await click(button("Action_end"))
	check(accepted and decision().kind == "discard" and hand(0) == tile and tile_corner(tile,true),
		"real End Play opens discard, same physical tile remains heart plus black ink")
	await take_photo("02-%d-discard-heart-black-rank" % hero)
	if to_show():
		await publish()
		check(hand(0) == tile and tile_corner(tile,false), "Show returns that same card's original black Spade corner")
		await take_photo("03-%d-show-printed-spade" % hero)
	await end_table()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty()
		or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750))),
		"isolated native window or rules check"):
		quit(2)
		return
	for hero: int in [715,30012]:
		if capture.is_empty(): rule_case(hero)
		else:
			Prefs.live().choose_motion("off")
			await window_case(hero)
	print("PC_HONGYAN_CORNER_1199_PASS" if failures == 0 else "PC_HONGYAN_CORNER_1199_FAIL")
	quit(int(failures > 0))
