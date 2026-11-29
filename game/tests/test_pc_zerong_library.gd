extends "res://tests/test_pc_zerong_futu.gd"
## Exercise the native BuffArea, then the read-only library of a real military seat.
const Library := preload("res://presentation/original_pc/hud/card_library.gd")


func click_at(pt: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pt
	move.global_position = pt
	root.push_input(move, true)
	for down in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.position = pt
		tap.global_position = pt
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = down
		tap.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(tap, true)
	await settle()


func _verify(at: int, count: int) -> bool:
	var lib: Library = table._card_library
	var p: Dictionary = k.view_for(0).players[at]
	var cards: Array[Node] = lib._cards.get_children().filter(func(n: Node) -> bool: return n is Pick)
	var ids: Array = Stupa.L.pile(k, at, Stupa.YE)
	if not ck(lib.visible and lib.seat == at and lib._rows.size() == 1 and cards.size() == count
			and p.general_piles[Stupa.YE].faces.map(func(c: Dictionary) -> int: return int(c.id)) == ids,
			"peer=%s the view exposes exactly the real public Ye (no hand contents)" % (at != 0)): return false
	var title := b("LibraryTitle") as TextureRect
	var label := b("LibraryKind") as Label
	if not ck(lib._plate.size.is_equal_approx(Vector2(1334,322))
			and lib._crop.size.is_equal_approx(Vector2(1334,222))
			and title.texture.resource_path.ends_with("/game_skill_tittle_pk.png")
			and label.text == "业" and label.get_theme_font_size(&"font_size") == 28,
			"native 1334x322 card library, exact title, and wenq vertical row name"): return false
	for i in cards.size():
		var tile: Pick = cards[i]
		if not ck(tile.size.is_equal_approx(Pick.FACE) and tile._bright and tile.disabled
				and tile._pile_tag != null and tile.name == "Hand_%d" % ids[i]
				and tile.position.is_equal_approx(Vector2(67+136*i,19)),
				"red 1440 tag, immutable full-size card %d in its native slot" % i): return false
	return true


func _own_case() -> bool:
	if not ck(_gather(1), "two Ye earned through real damage and healing"): return false
	await begin()
	session._timer.stop()
	var mark: Control = table._layout_seats[0].divine_marks
	if not ck(mark.visible and mark._values.has("业 2") and mark._library_enabled
			and mark.size.is_equal_approx(Vector2(148,40)) and mark.position.x == 26,
			"shared native 148x40 BuffArea shows 业 2 on the local portrait"): return false
	await photo("01-library-buff")
	var rev := int(table._view.revision)
	var saved := JSON.stringify(k.replay_record(), "", true, true)
	await click(mark)
	if not _verify(0, 2): return false
	await photo("02-library-expanded")
	var lib: Library = table._card_library
	await click(lib._cards.find_child("Hand_%d" % Stupa.L.pile(k,0,Stupa.YE)[0], true, false))
	if not ck(replies.is_empty() and lib.visible and int(table._view.revision) == rev, "clicking a displayed card cannot use it"): return false
	await click(b("ExpandLibrary"))
	await create_timer(0.65).timeout
	if not ck(lib.visible and not lib._expanded and not lib._crop.visible
			and lib._band_clip.size.is_equal_approx(Vector2(1334, 40))
			and is_equal_approx(lib._arrow.rotation, PI),
			"original fold arrow collapses the card content, not the selection state"): return false
	await photo("03-library-collapsed")
	await click(b("ExpandLibrary"))
	await create_timer(0.45).timeout
	if not _verify(0, 2): return false
	await click_at(Vector2(666, 665))
	if not ck(not lib.visible and not table._pc_modal_open() and lib._cards.get_child_count() == 0 and replies.is_empty()
			and saved == JSON.stringify(k.replay_record(), "", true, true), "outside tap is swallowed and closes; viewing never changes the replay"): return false
	# Keep the read-only library open while the current material is consumed in the
	# kernel. The first colour branch leaves one card, then the turn proceeds.
	await click(mark)
	if not ck(submit(option(Stupa.PLAY)) and decision().get("effect") == Stupa.JING,
			"begin JingTu by an actual command"): return false
	if not ck(submit(option("stupa_black")), "take the black colour via the real JingTu command"): return false
	await _publish()
	if not ck(lib.visible and mark._values.has("业 1"), "live removal updates the open library and its marker"): return false
	if not _verify(0, 1): return false
	await end_board()
	return true


func _peer_case() -> bool:
	k = Kernel.new()
	var ids := [3, 851, 9, 10, 14, 4, 7, 11].map(func(id: int) -> String: return Roster.key(id))
	var deck := [["club", 5, "sha"], ["club", 7, "shan"], ["club", 6, "shan"], ["club", 11, "shan"],
		["heart", 6, "sha"], ["spade", 8, "shan"], ["heart", 7, "shan"], ["club", 9, "shan"]]
	for i in range(8,150): deck.append(["club" if i%2 == 0 else "diamond", 7, "shan"])
	if not ck(k.start_military_hero_batch(85163, ids[0], Army.EIGHT, {
			"roles": Army.roles(Army.EIGHT), "heroes": ids, "deck": deck, "hp": [4,4,4,4,4,4,4,4],
		}, Roster.REVISION_B5_V1) and _play() and _finish_turn(),
		"military peer 851 begins his real turn"): return false
	if not ck(submit(option("use",4,2)), "peer damage earns a public Ye"): return false
	if decision().get("kind") == "dodge" and not submit(option("pass")): return false
	if not ck(submit(option("end")) and _play(), "remote Ye persists through the next player turn"): return false
	await begin()
	session._timer.stop()
	var seat: Control = table._layout_seats[1]
	if not ck(seat.divine_marks._values.has("业 1") and not (4 in k._players[1].hand)
			and k.view_for(0).players[1].get("hand", []).is_empty()
			and k.view_for(2).players[1].general_piles[Stupa.YE].faces.size() == 1,
			"public only for Ye; other hand identities remain private"): return false
	await click(seat.divine_marks)
	if not _verify(1, 1): return false
	await photo("04-library-remote")
	table.set_settings_open(true)
	if not ck(not table._card_library.visible, "leaving for settings clears the modal"): return false
	table.set_settings_open(false)
	await settle()
	await click(hand(0))
	if not ck(seat._targetable and not seat.divine_marks._library_enabled,
			"when a card selects seats, the buff hit never overrides character targeting"): return false
	await click(seat.divine_marks)
	if not ck(not table._card_library.visible and b("ConfirmAction") != null and not (b("ConfirmAction") as Button).disabled,
			"click on the same location selects that legal target rather than inspecting"): return false
	await click(b("ConfirmAction"))
	session._timer.stop()
	if decision().get("kind") == "dodge" and not submit(option("pass")): return false
	await _publish()
	var shield := option("stupa_shield")
	if not ck(int(decision().actor) == 1 and not shield.is_empty(),
			"the attack reaches the peer's real FuTu prevention request"): return false
	await click(seat.divine_marks)
	if not ck(table._card_library.visible and table._card_library.seat == 1, "read the peer's last Ye while they respond"): return false
	if not ck(submit(shield), "peer spends that Ye to prevent damage"): return false
	await _publish()
	if not ck(not seat.divine_marks.visible and not table._card_library.visible
			and not k.view_for(0).players[1].get("general_piles", {}).has(Stupa.YE),
			"spending the last Ye removes the native marker and closes a stale library"): return false
	if not ck(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record()).ok, "physical cards are unique, replay still valid"): return false
	await end_board()
	return true


func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	root.size = Vector2i(1334, 750)
	create_timer(45).timeout.connect(func() -> void: ck(false, "library test timeout"))
	Pref.live().choose_motion("reduced")
	Pref.live().choose_skin(Hero.ZERONG, "")
	Pref.live().link_skin_voices(false)
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750), "Windows 1334x750 session"): return
	if await _own_case() and await _peer_case():
		print("PC_ZERONG_LIBRARY_PASS")
		quit()
