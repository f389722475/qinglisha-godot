extends SceneTree
## Real playable military-8 rules and PC hand widgets, not injected skill state.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const W := preload("res://rules/pc_native_shi_attack_rules.gd")
const P := preload("res://rules/pc_native_sp_grant_rules.gd")
const EDIT := preload("res://content/pc_material_edit.gd")
const REPLAY := preload("res://rules/replay_codec.gd")
const Session := preload("res://application/match_session.gd")
const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")

var k: K
var table: Control
var host: Session
var capture := ""
var sends := 0
var accepted := false
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, description: String) -> bool:
	if ok:
		print("PASS ", description)
	else:
		failures += 1
		push_error("PC_BIJING_WANGLIE_HAND_TAGS: " + description)
	return ok


func start(hero: int) -> bool:
	var heroes := [hero, 3, 9, 10, 14, 19, 25, 26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		var attack := (hero == 487 and id == 4) or (hero == 833 and id in [0, 1])
		deck.append(["heart", id % 13 + 1, "sha" if attack else "shan"])
	k = K.new()
	return check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "natural military-8: %d" % hero)


func decision() -> Dictionary:
	var seat := k.waiting_seat()
	return k.view_for(seat).decision if seat >= 0 else {}


func offer(action: String, card := -1, target := -1) -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == action and (card < 0 or int(op.card) == card) and (target < 0 or int(op.target) == target):
			return op
	return {}


func submit(wire: String) -> Dictionary:
	var d := decision()
	return k.submit(int(d.actor), int(d.request_id), int(d.revision), wire)


func play(action: String, card := -1, target := -1) -> bool:
	var op := offer(action, card, target)
	return check(not op.is_empty() and submit(op.id).ok, "legal %s on %d / %d" % [action, card, target])


func reach(seat: int, kind: String, stage := "") -> bool:
	for _i in 130:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind and (stage.is_empty() or d.get("stage") == stage):
			return true
		var next := offer("end")
		if next.is_empty():
			next = offer("pass")
		if next.is_empty():
			var discards: Array = d.get("options", []).filter(func(o: Dictionary) -> bool: return o.action == "discard")
			discards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.card) > int(b.card))
			if discards.is_empty():
				break
			next = discards.front()
		if not submit(next.id).ok:
			break
	return check(false, "reach seat %d %s/%s" % [seat, kind, stage])


func open_wanglie() -> bool:
	return (reach(0, "pc_native_shi_choice", "hong_prepare") and play("draw", -1, 0)
		and reach(0, W.ASK, "mark"))


func projected(seat: int, card_id: int) -> Array:
	for face: Dictionary in k.view_for(seat).hand:
		if int(face.id) == card_id:
			return face.get("native_red_tags", [])
	return []


func rule_paths() -> void:
	if not (start(487) and reach(0, P.ASK, "bi_mark")):
		return
	var d := decision()
	var spec: Dictionary = d.get("pc_material_edit", {})
	check(spec.get("min") == 1 and spec.get("max") == 1 and spec.get("targets") == []
		and 0 in spec.get("cards", []), "only one private source-hand ID can be committed")
	check(k.view_for(1).decision.is_empty(), "observer gets no closed hand picker or candidate IDs")
	var forged := EDIT.option_id([4], -1) # another seat has this physical card
	check(submit(forged).get("reason") == "not_offered" and decision().request_id == d.request_id
		and P._bi_marks(k, 0).is_empty(), "unauthorized ID neither casts skill nor disturbs its live request")
	if not check(submit(EDIT.option_id([0], -1)).ok and P._bi_marks(k, 0) == [0],
			"one valid native confirm marks the actual hand card"):
		return
	check(projected(0, 0) == [1315] and projected(0, 1).is_empty() and projected(1, 0).is_empty()
		and not k._public_card(0).has("native_red_tags"), "closed sign only on its private physical copy")
	if not (reach(0, "play") and check(P._bi_marks(k, 0).is_empty() and 0 in k._discard,
			"next normal preparation discards a still-marked card and removes its status")):
		return
	check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"shared input command advances the normal replay without corrupting physical zones")

	if not (start(833) and open_wanglie() and play("select", 0) and reach(0, "play")):
		return
	check(projected(0, 0) == [1392] and projected(0, 1).is_empty() and projected(2, 0).is_empty()
		and not k._public_card(0).has("native_red_tags"), "WangLie only decorates the chosen physical copy")
	if not (play("use", 0, 2) and reach(0, "play")):
		return
	check(W.marked(k, 0, 0) and projected(0, 0).is_empty() and 8 in k._players[2].hand
		and not k._public_card(0).has("native_red_tags"), "after use, a same-phase rule flag cannot leak a hand tag onto the table")


func begin_table() -> void:
	table = Arena.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host = Session.new()
	root.add_child(host)
	host.local_pc_play_seconds = 60
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(req: int, rev: int, wire: String) -> void:
		sends += 1
		accepted = host.local_choice(req, rev, wire)
		host._timer.stop())  # Scripted peer moves, not a second AI driver.
	host._begin_live(k, M.EIGHT)
	host._timer.stop()
	for _i in 8:
		await process_frame


func publish() -> void:
	host._publish()
	host._timer.stop()
	for _i in 4:
		await process_frame


func hand(id: int) -> Tile:
	return table._row.get_node_or_null("Hand_%d" % id) as Tile


func button(key: String) -> Button:
	return table.find_child(key, true, false) as Button


func click(control: Control) -> bool:
	if not check(control != null and control.is_visible_in_tree(), "visible production click control"):
		return false
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
	for _i in 4:
		await process_frame
	return true


func take_photo(stem: String) -> Image:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.save_png(capture.path_join(stem + ".png")) == OK, "saved " + stem)
	return frame


func badge_pixels(tile: Tile, width: int, name: String) -> void:
	await create_timer(0.35).timeout
	var real := await take_photo(name)
	var without := host.current_view().duplicate(true)
	for face: Dictionary in without.hand:
		if int(face.id) == 0:
			face.erase("native_red_tags")
	table.apply_view(without)
	await create_timer(0.12).timeout
	var control := await take_photo(name + "-control")
	check(tile == hand(0) and tile._hand_red_tags.is_empty(), "same hand node reconciled when only the tag flag changed")
	if real != null and control != null:
		var start_at := tile.get_global_transform_with_canvas() * (Vector2(0, Tile.FACE.y * 0.5 + 25.0 - 14.5) * tile._unit)
		var size_at := Vector2i(Vector2(width, 29) * tile._unit)
		var diff := 0
		for y in size_at.y:
			for x in size_at.x:
				var at := Vector2i(start_at) + Vector2i(x, y)
				if at.x >= 0 and at.y >= 0 and at.x < real.get_width() and at.y < real.get_height():
					diff += int(real.get_pixelv(at) != control.get_pixelv(at))
		check(diff >= 30, "native red-slot changed pixels: %s: %d" % [name, diff])
	await publish()


func end_table() -> void:
	host.stop()
	host.queue_free()
	table.queue_free()
	sends = 0
	accepted = false
	for _i in 3:
		await process_frame


func bijing_window(cancel: bool) -> void:
	if not (start(487) and reach(0, P.ASK, "bi_mark")):
		return
	await begin_table()
	var tile := hand(0)
	var confirm := button("ConfirmAction")
	var initial := decision()
	if check(tile != null and confirm != null and confirm.disabled, "no choice until a real hand tile is selected"):
		await click(tile)
		check(sends == 0 and tile.selected and not button("ConfirmAction").disabled and P._bi_marks(k, 0).is_empty()
			and decision().request_id == initial.request_id and decision().revision == initial.revision,
			"hand click edits only the draft, preserving the request and revision")
		await click(tile)
		check(sends == 0 and not tile.selected and button("ConfirmAction").disabled,
			"retapping deselects without submission")
		await click(tile)
		if cancel:
			await click(button("SkillCancel"))
			check(sends == 1 and accepted and P._bi_marks(k, 0).is_empty() and hand(0) == tile
				and tile._hand_red_tags.is_empty(), "native cancel clears the draft and never draws a mark")
		else:
			await click(button("ConfirmAction"))
			check(sends == 1 and accepted and P._bi_marks(k, 0) == [0] and hand(0) == tile
				and 1315 in tile._hand_red_tags and hand(1)._hand_red_tags.is_empty(),
				"one native confirm pins 1315 onto precisely the same physical hand tile")
			await badge_pixels(tile, 67, "01-bijing")
			if reach(1, "play") and play("use", 4, 0):
				await publish()
				await click(hand(0))
				await click(button("ConfirmAction"))
				check(sends == 2 and accepted and 0 in k._discard and hand(0) == null and P._bi_marks(k, 0).is_empty(),
					"marked card legally responds, leaves the hand, and does not leak its status onto the table")
	await end_table()


func wanglie_window() -> void:
	if not (start(833) and open_wanglie()):
		return
	await begin_table()
	var tile := hand(0)
	if await click(tile):
		check(sends == 0 and not W.marked(k, 0, 0), "WangLie draft does not submit")
		await click(button("ConfirmAction"))
		check(sends == 1 and accepted and hand(0) == tile and 1392 in tile._hand_red_tags
			and hand(1)._hand_red_tags.is_empty(), "WangLie paints only the selected physical copy")
		await badge_pixels(tile, 67, "02-wanglie")
		if play("end") and reach(1, "play"):
			await publish()
			check(hand(0) == tile and tile._hand_red_tags.is_empty() and not W.marked(k, 0, 0),
				"leaving the phase clears the label without removing or recreating the physical hand tile")
			await take_photo("03-wanglie-expired")
	await end_table()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):
			capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty()
			or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750))),
			"isolated run, real window at native resolution when requested"):
		quit(2)
		return
	if capture.is_empty():
		rule_paths()
	else:
		await bijing_window(true)
		await bijing_window(false)
		await wanglie_window()
	print("PC_BIJING_WANGLIE_HAND_TAGS_PASS" if failures == 0 else "PC_BIJING_WANGLIE_HAND_TAGS_FAIL")
	quit(int(failures != 0))
