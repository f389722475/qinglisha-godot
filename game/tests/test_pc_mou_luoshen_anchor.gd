extends SceneTree
## True batch-five originals: seed 81, actual prepared reveal demands, physical deck IDs.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const D := preload("res://rules/pc_native_mougong_disclose_rules.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Session := preload("res://application/match_session.gd")
const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const SPELL := 1113
const LEGACY_SELF := "choose_peer:-1:0:mou_luoshen:mou_luoshen"
const LEGACY_INITIAL := "2d5ba34fa2602be1925196d2c512dccb6c6da235c5229c1240195030fc719818"
const LEGACY_TERMINAL := "9813fa3cbc8f2b9773b25506da257e72fea406d95719553a5ac41fcabc375112"
const REVEALS := [[1, 4], [2, 8], [3, 12], [4, 16]]
const CUSTOM_FACES := {
	4: ["spade", 6, "sha"], 8: ["heart", 4, "shan"],
	12: ["club", 6, "shan"], 16: ["diamond", 4, "shan"],
}

var kernel: K
var host: Session
var table: Control
var capture := ""
var sent: Array[String] = []
var accepted := false
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> bool:
	if ok:
		print("PASS ", message)
	else:
		failures += 1
		push_error("PC_MOU_LUOSHEN_1113: " + message)
	return ok


func start(token := K.MOU_LUOSHEN_ANCHOR_RULES, mode := M.EIGHT) -> bool:
	var ids := [663, 3, 9, 10, 14, 19, 25, 28].slice(0, M.seat_count(mode))
	var lineup := ids.map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(CUSTOM_FACES.get(id, ["heart", id % 13 + 1, "shan"]))
	kernel = K.new()
	kernel._military_form_revision = token
	return check(kernel.start_military_hero_batch(81, lineup[0], mode,
		{"roles": M.roles(mode), "heroes": lineup, "deck": deck}, H.REVISION_B5_V1),
		"actual match opens in %s, rules=%s" % [mode, token])


func decision() -> Dictionary:
	var seat := kernel.waiting_seat()
	return kernel.view_for(seat).decision if seat >= 0 else {}


func option(action: String, card := -1, peer := -1) -> Dictionary:
	for opt: Dictionary in decision().get("options", []):
		if opt.action == action and (card < 0 or opt.card == card) and (peer < 0 or opt.target == peer):
			return opt
	return {}


func submit(opt: Dictionary) -> bool:
	var d := decision()
	return not opt.is_empty() and kernel.submit(d.actor, d.request_id, d.revision, opt.id).ok


func reach(seat: int, kind: String, stage := "") -> bool:
	for _i in 100:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind and (stage.is_empty() or d.get("stage") == stage):
			return true
		var opt := option("end")
		if opt.is_empty(): opt = option("pass")
		if opt.is_empty():
			var discards: Array = d.get("options", []).filter(func(o: Dictionary) -> bool: return o.action == "discard")
			discards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.card) > int(b.card))
			if discards.is_empty(): break
			opt = discards[0]
		if not submit(opt): break
	return check(false, "reach seat=%d kind=%s stage=%s" % [seat, kind, stage])


func release_reveals() -> bool:
	for pair: Array in REVEALS:
		var d := decision()
		if not check(d.get("stage") == "luo_reveal" and d.get("actor") == pair[0]
				and not d.has("pc_portrait_action") and option("pass").is_empty()
				and kernel.view_for(0).decision.is_empty() and submit(option("select", pair[1])),
				"seat %d alone legally shows one physical card without cancel" % pair[0]):
			return false
	return reach(0, "play")


func tags(seat: int) -> Array[int]:
	var ids: Array[int] = []
	for f: Dictionary in kernel.view_for(seat).hand:
		if SPELL in f.get("native_red_tags", []): ids.append(int(f.id))
	ids.sort()
	return ids


func is_tagged(face: Dictionary) -> bool:
	return face.get("native_red_tags", []) == [SPELL]


func test_new() -> void:
	for mode: String in [M.EIGHT, M.FIVE]:
		if not (start(K.MOU_LUOSHEN_ANCHOR_RULES, mode) and reach(0, D.ASK, "luo_anchor")): return
		var d := decision()
		var before := kernel.fingerprint()
		var targets: Array = d.options.filter(func(o: Dictionary) -> bool: return o.action == "choose_peer").map(func(o: Dictionary) -> int: return o.target)
		check(targets == range(1, M.seat_count(mode)) and d.pc_portrait_action == "choose_peer"
			and targets.all(func(seat: int) -> bool: return kernel.view_for(seat).decision.is_empty())
			and kernel.submit(0, d.request_id, d.revision, LEGACY_SELF).get("reason") == "not_offered"
			and kernel.fingerprint() == before and not option("pass").is_empty(),
			"only other portraits are offered, self is rejected, prompt is private and optional")
		if mode == M.FIVE: continue
		if not (check(submit(option("choose_peer", -1, 1)), "select a genuine other seat") and release_reveals()): return
		check(tags(0) == [4, 12] and tags(1).is_empty() and tags(2).is_empty()
			and kernel.view_for(0).hand.filter(is_tagged).size() == 2
			and not kernel._public_card(4).has("native_red_tags") and 8 in kernel._discard and 16 in kernel._discard,
			"received black cards only; discarded reds and public faces have no private tag")
		var record := kernel.replay_record()
		check(record.form_rules == K.MOU_LUOSHEN_ANCHOR_RULES and Replay.validate_replay(record).ok,
			"new one-seat reply is faithfully replayable")
		if not (check(submit(option("use", 4, 1)), "use only the first black physical gain") and reach(0, "play")): return
		check(tags(0) == [12], "consuming one gain removes only its tag")
		if not (submit(option("end")) and reach(1, "play")): return
		check(tags(0).is_empty() and 12 in kernel._players[0].hand and kernel.audit_zones().is_empty()
			and Replay.validate_replay(kernel.replay_record()).ok, "end of this turn expires the other held tag without moving the card")


func test_legacy() -> void:
	for token: String in [K.CUIFU_XIUGE_FORM_RULES, ""]:
		if not (start(token) and check(kernel.fingerprint() == LEGACY_INITIAL, "frozen 074 opening hash")
				and reach(0, D.ASK, "luo_anchor")): return
		var self_pick := option("choose_peer", -1, 0)
		if not (check(self_pick.get("id") == LEGACY_SELF and not decision().has("pc_portrait_action")
				and submit(self_pick), "old self reply remains in legacy offer and validates") and release_reveals()): return
		var record := kernel.replay_record()
		check(record.hash == LEGACY_TERMINAL and record.get("form_rules", "") == token
			and record.has("form_rules") == not token.is_empty() and Replay.validate_replay(record).ok,
			"frozen 074 terminal hash matches with and without explicit form_rules")


func button(name: String) -> Button:
	return table._flow.get_node_or_null(name) as Button


func hand(id: int) -> Tile:
	return table._row.get_node_or_null("Hand_%d" % id) as Tile


func mount() -> void:
	sent.clear()
	accepted = false
	table = Arena.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host = Session.new()
	root.add_child(host)
	host.local_pc_play_seconds = 60
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(req: int, rev: int, wire: String) -> void:
		sent.append(wire)
		accepted = host.local_choice(req, rev, wire)
		host._timer.stop())
	host._begin_live(kernel, M.EIGHT)
	host._timer.stop()
	await create_timer(0.6).timeout


func press(control: Control) -> bool:
	if not check(control != null and control.is_visible_in_tree(), "real mouse hit target"):
		return false
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.position = at
		ev.global_position = at
		ev.pressed = down
		root.push_input(ev, true)
	for _i in 4: await process_frame
	return true


func shot(stem: String) -> Image:
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image()
	check(result != null and result.save_png(capture.path_join(stem + ".png")) == OK, "save live frame " + stem)
	return result


func publish() -> void:
	host._publish()
	host._timer.stop()
	for _i in 4: await process_frame


func unmount() -> void:
	host.stop()
	host.queue_free()
	table.queue_free()
	for _i in 3: await process_frame


func window_branch(cancel: bool) -> void:
	if not (start() and reach(0, D.ASK, "luo_anchor")): return
	await mount()
	var before := kernel.fingerprint()
	var deadline := int(host.current_view().get("decision_clock", {}).get("deadline_ms", 0))
	if not check(table._skill_input.mode == "forced_portrait" and table._skill_input.spell == SPELL
			and table._prompt.visible and table._prompt.text == "你可选择一名角色和其下家3名角色展示牌，为黑你获得，否则弃置"
			and button("ConfirmAction") != null and button("ConfirmAction").disabled
			and button("SkillCancel") != null and not button("SkillCancel").disabled
			and table._flow.get_child_count() == 2
			and deadline > 0 and table._self_timebar.visible and table._self_timebar.deadline_ms == deadline,
			"one portrait / native prompt and clock / Confirm disabled / Cancel offered, no character-name action menu"):
		await unmount()
		return
	await press(table._layout_seats[0].face_hit)
	check(table._skill_input.seat == -1 and button("ConfirmAction").disabled
		and (table._face_actions == null or not table._face_actions.visible),
		"self portrait is ineligible and does not pop an unrelated menu")
	await press(table._layout_seats[2].face_hit)
	check(table._skill_input.seat == 2 and not button("ConfirmAction").disabled, "other portrait lights the native confirmation")
	await press(table._layout_seats[2].face_hit)
	check(table._skill_input.seat == -1 and button("ConfirmAction").disabled, "retap retracts only the selection")
	await press(table._layout_seats[1].face_hit)
	check(table._skill_input.seat == 1 and sent.is_empty() and kernel.fingerprint() == before
		and host.current_view().decision_clock.deadline_ms == deadline, "target tap leaves the original decision and clock, no submission")
	if cancel:
		var expected: String = option("pass").id
		await press(button("SkillCancel"))
		check(sent == [expected] and accepted and tags(0).is_empty()
			and decision().get("stage", "") != "luo_reveal"
			and not kernel._events.any(func(e: Dictionary) -> bool: return e.kind == "skill" and e.get("skill") == D.LUO),
			"Cancel makes one legal pass, no reveal, no card transfer, no tag")
		await unmount()
		return
	await shot("01-mou-luoshen-target")
	var expected: String = option("choose_peer", -1, 1).id
	await press(button("ConfirmAction"))
	if check(accepted and sent == [expected] and kernel.waiting_seat() == 1,
			"one Confirm dispatches the selected other seat; never auto-submits on portrait") and release_reveals():
		await publish()
		var survivor := hand(12)
		if check(survivor != null and survivor._hand_red_tags == [SPELL] and hand(4) != null and hand(4)._hand_red_tags == [SPELL],
				"production hand tiles update to actual 1113 tags from real gains"):
			await create_timer(0.35).timeout
			var visible := await shot("02-mou-luoshen-black-gains")
			var ctrl := host.current_view().duplicate(true)
			for face: Dictionary in ctrl.hand:
				if face.id == 12: face.erase("native_red_tags")
			table.apply_view(ctrl)
			await create_timer(0.12).timeout
			var blank := await shot("02-mou-luoshen-control")
			if visible != null and blank != null:
				var origin := Vector2i(survivor.get_global_transform_with_canvas() *
					(Vector2(0, Tile.FACE.y * 0.5 + 25.0 - 14.5) * survivor._unit))
				var extents := Vector2i(Vector2(67, 29) * survivor._unit)
				var changed := 0
				for y in extents.y:
					for x in extents.x:
						var pixel := origin + Vector2i(x, y)
						if Rect2i(Vector2i.ZERO, visible.get_size()).has_point(pixel):
							changed += int(visible.get_pixelv(pixel) != blank.get_pixelv(pixel))
				check(changed > 30 and hand(12) == survivor, "native badge pixels in the physical hand slot: %d" % changed)
			await publish()
			await press(hand(4))
			await press(table._layout_seats[1].face_hit)
			await press(button("ConfirmAction"))
			if reach(0, "play"):
				await publish()
				check(sent.size() == 2 and accepted and hand(4) == null and hand(12) == survivor and survivor._hand_red_tags == [SPELL],
					"normal card/portrait/Confirm removes spent badge only")
				if submit(option("end")) and reach(1, "play"):
					await publish()
					check(hand(12) == survivor and survivor._hand_red_tags.is_empty(), "same still-held tile clears its expired Luo Shen badge")
					await shot("03-mou-luoshen-expired")
	await unmount()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty() or (capture.is_absolute_path()
			and root.size == Vector2i(1334, 750) and DisplayServer.get_name() == "Windows")), "isolated 1334x750 PC window or rules-only"):
		quit(2)
		return
	if capture.is_empty():
		test_new()
		test_legacy()
	else:
		DirAccess.make_dir_recursive_absolute(capture)
		await window_branch(true)
		await window_branch(false)
	print("PC_MOU_LUOSHEN_1113_PASS" if failures == 0 else "PC_MOU_LUOSHEN_1113_FAIL")
	quit(int(failures != 0))
