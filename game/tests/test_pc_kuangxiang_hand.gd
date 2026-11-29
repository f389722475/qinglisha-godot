extends "res://tests/test_pc_yanxiang_hand.gd"
## Military-eight seed 81 with deterministic prints; no post-deal state edits.
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const SWAP := "shi_kuangxiang"
const TAG := 1391
const ARMOR := 4

func ck(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else:
		push_error("PC_KUANGXIANG_HAND_FAIL " + note)
		quit(1)
	return ok


func start_swap(owner: int) -> bool:
	var heroes := [26,3,9,10,14,19,25,28]
	heroes[owner] = 832
	var keys := heroes.map(func(id: int) -> String: return Heroes.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(["heart", id % 13 + 1, "bagua" if id == ARMOR else "shan"])
	k = Kernel.new()
	return k.start_military_hero_batch(81, keys[0], Army.EIGHT,
		{"roles": Army.roles(Army.EIGHT), "heroes": keys, "deck": deck}, Heroes.REVISION_B5_V1)


func fallback() -> bool:
	for act: String in ["end", "pass"]:
		var entry := op(act)
		if not entry.is_empty(): return apply(entry)
	var discards: Array = decision().get("options", []).filter(func(o: Dictionary) -> bool: return o.action == "discard")
	discards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.card) > int(b.card))
	return not discards.is_empty() and apply(discards[0])


func cards_of(seat: int) -> Array:
	return k.view_for(seat).hand.map(func(card: Dictionary) -> int: return int(card.id))


func tags_of(seat: int) -> Array:
	return k.view_for(seat).hand.filter(func(card: Dictionary) -> bool: return TAG in card.get("native_red_tags", [])
	).map(func(card: Dictionary) -> int: return int(card.id))


func has_red(id: int) -> bool:
	var tile := hand(id) as Tiles
	return tile != null and TAG in tile._hand_red_tags


func use_swap(owner: int, peer_seat: int) -> bool:
	var from_owner := cards_of(owner)
	var from_peer := cards_of(peer_seat)
	if not ck(not from_owner.is_empty() and not from_peer.is_empty(), "both real hands have an exchange packet"): return false
	if live_window:
		await begin(60)
		game._timer.stop()
		if not ck(await await_opening(), "initial cue fully releases window input"): return false
	var cmd := op(Shi.PLAY, peer_seat)
	if not ck(cmd.get("skill") == SWAP, "existing legal Kuangxiang command"): return false
	if live_window and owner == 0:
		var skills: Array = game.current_view().players[0].native_skill_buttons
		var slot := skills.find_custom(func(s: Dictionary) -> bool: return int(s.spell) == TAG)
		if not ck(slot >= 0, "1391 native rail entry is present"): return false
		await press(table._standard_skills[slot])
		if not ck(sends == 0 and b("ConfirmAction").disabled, "rail opens target selection without a command"): return false
		await press(peer(peer_seat))
		if not ck(sends == 0 and not b("ConfirmAction").disabled, "physical portrait click arms normal confirmation"): return false
		await press(b("ConfirmAction"))
		game._timer.stop()
		if not ck(sends == 1 and accepted, "real rail/portrait/confirm submits swap exactly once"): return false
	else:
		if not ck(apply(cmd), "submit the same normal swap command through the kernel"): return false
		refresh_board()
	var receipt := event("hand_swap", SWAP)
	if not ck(cards_of(owner) == from_peer and cards_of(peer_seat) == from_owner
			and tags_of(owner) == from_peer and tags_of(peer_seat) == from_owner and tags_of(2).is_empty()
			and not Shi.kuangxiang_marked(k, 2, int(from_owner[0]))
			and not Shi.kuangxiang_marked(k, owner, int(from_owner[0]))
			and receipt.size() == 1 and receipt[0].give == from_owner.size() and receipt[0].take == from_peer.size()
			and not receipt[0].has("cards") and not receipt[0].has("materials"),
			"each private view receives only its new physical IDs; third seat and public swap no faces"): return false
	return true if not live_window else ck(tags_of(0).all(has_red), "actual local row displays precisely its received packet")


func compare_pixels() -> bool:
	var tile := hand(ARMOR) as Tiles
	var art := Tiles._red_tag_textures.get(TAG) as Texture2D
	if not ck(tile != null and has_red(ARMOR) and art != null and art.get_size() == Vector2(67,29)
			and art.resource_path.ends_with("/card_tag_1391.png"), "original 67x29 Kuangxiang art is in the shared RED slot"): return false
	var with_tag := await capture_frame("01-caster-received-1391")
	var current := game.current_view()
	var control := current.duplicate(true)
	for card: Dictionary in control.hand:
		if int(card.id) == ARMOR: card.erase("native_red_tags")
	table.apply_view(control)
	var without := await capture_frame("02-caster-one-tag-removed-same-tile")
	var pos := tile.get_global_transform_with_canvas() * (Vector2(0, Tiles.FACE.y * 0.5 + 25.0 - 14.5) * tile._unit)
	var extent := Vector2i((art.get_size() * tile._unit).ceil())
	var delta := 0
	for y in extent.y:
		for x in extent.x:
			var p := Vector2i(pos) + Vector2i(x,y)
			if Rect2i(Vector2i.ZERO, with_tag.get_size()).has_point(p):
				delta += int(with_tag.get_pixelv(p) != without.get_pixelv(p))
	print("PC_KUANGXIANG_RED_PIXELS ", delta, " origin=", pos, " extent=", extent)
	if not ck(delta > 25 and hand(ARMOR) == tile and not has_red(ARMOR) and has_red(5),
			"real pixels change only at the changed physical tile; neighboring red tag stays"): return false
	table.apply_view(current)
	return ck(hand(ARMOR) == tile and has_red(ARMOR), "the same tile can accept the updated authoritative packet again")


func caster_case() -> bool:
	if not ck(start_swap(0) and until_choice(0,"play") and cards_of(1).has(ARMOR), "seed 81: local Pang Xi prepares real legal swap and the other side holds armor"): return false
	if not await use_swap(0,1): return false
	if live_window and not await compare_pixels(): return false
	var before := tags_of(0)
	var other := tags_of(1)
	if not ck(await click_material(op("use",0,ARMOR)), "actually equip the received physical armor"): return false
	var armor: Dictionary = k.view_for(0).players[0].armor
	before.erase(ARMOR)
	if not ck(armor.id == ARMOR and not armor.has("native_red_tags") and tags_of(0) == before and tags_of(1) == other
			and not Shi.kuangxiang_marked(k,0,ARMOR), "using one tagged physical card clears only its holder's entry; armor never tags"): return false
	var retained_id := int(before[0])
	var tile_before: Control = null
	if live_window:
		tile_before = hand(retained_id)
		if not ck(hand(ARMOR) == null and has_red(retained_id), "equipped card leaves the actual row and the other tags remain"): return false
		await capture_frame("03-caster-equips-only-one-clears")
	if not ck(apply(op("end")) and until_choice(0,"play") and held(0,retained_id) and tags_of(0).is_empty() and tags_of(1).is_empty()
			and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(), true).ok,
			"at the caster's next natural play both old packets clear without removing retained cards"): return false
	if live_window:
		refresh_board()
		if not ck(hand(retained_id) == tile_before and not has_red(retained_id), "natural expiry removes the tag without rebuilding the retained tile"): return false
		await capture_frame("04-both-packets-expired")
		await end_board()
	return true


func recipient_case() -> bool:
	if not ck(start_swap(1) and until_choice(1,"play") and ARMOR in cards_of(1), "seed 81: a nonlocal Pang Xi can exchange his physical armor with us"): return false
	if not await use_swap(1,0): return false
	if live_window:
		if not ck(has_red(ARMOR), "actual local receiver gets the RED tag from another caster without a perspective override"): return false
		await capture_frame("05-recipient-received-1391")
	if not ck(until_choice(0,"play") and ARMOR in tags_of(0), "received tag survives to the recipient's turn, before the caster's next play"): return false
	var source_left := tags_of(1)
	if not ck(not source_left.is_empty() and await click_material(op("use",0,ARMOR)) and ARMOR not in tags_of(0) and tags_of(1) == source_left
			and Replay.validate_replay(k.replay_record(), true).ok and k.audit_zones().is_empty(),
			"recipient likewise spends only its entry; the caster's remaining packet is untouched"): return false
	if live_window:
		await capture_frame("06-recipient-equips-no-tag")
		await end_board()
	return true


func run() -> void:
	create_timer(70).timeout.connect(func() -> void: ck(false, "timeout"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	live_window = not capture.is_empty()
	if not ck("--isolated-prefs" in OS.get_cmdline_user_args() and (not live_window
			or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750))),
			"isolated prefs and optional native Windows canvas"): return
	if not await caster_case() or not await recipient_case(): return
	print("PC_KUANGXIANG_HAND_", "WINDOW_PASS" if live_window else "RULES_PASS")
	quit(0)
