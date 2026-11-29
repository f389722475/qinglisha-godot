extends SceneTree
## Natural army-8: open the native skill, spend a legal own hand card,
## and re-obtain the same physical Wuzhong from discard on the second cast.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const S := preload("res://rules/pc_native_shi_rules.gd")
const Session := preload("res://application/match_session.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const InputPlan := preload("res://presentation/original_pc/table/native_skill_input.gd")
const KEY := "shi_jiyu"
const SPELL := 1387
const SHA := 70
const WUZHONG := 40
const HINT := "是否发动【计御】，弃置1张手牌，获得与此牌不同类型的牌各1张"

var k: K
var table: Control
var host: Session
var capture := ""
var failures := 0
var sends := 0
var accepted := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, description: String) -> bool:
	if ok:
		print("PASS ", description)
	else:
		failures += 1
		push_error("PC_SHI_JIYU_HAND_TAGS: " + description)
	return ok


func start() -> bool:
	var heroes := [830, 3, 9, 10, 14, 19, 25, 28].map(func(n: int) -> String: return H.key(n))
	var deck: Array = []
	for id in 120:
		deck.append(["heart", id % 13 + 1, "bagua" if id == 0 else ("wuzhong" if id == WUZHONG else "sha")])
	k = K.new()
	return (check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "real military-8")
		and reach(0, "play"))


func decision() -> Dictionary:
	var seat := k.waiting_seat()
	return k.view_for(seat).decision if seat >= 0 else {}


func option(action: String, card := -1, target := -1, skill := "") -> Dictionary:
	for o: Dictionary in decision().get("options", []):
		if o.action == action and (card < 0 or int(o.card) == card) and (target < 0 or int(o.target) == target) and (skill.is_empty() or o.skill == skill):
			return o
	return {}


func submit(o: Dictionary) -> bool:
	var d := decision()
	return not o.is_empty() and k.submit(int(d.actor), int(d.request_id), int(d.revision), o.id).ok


func play(action: String, card := -1, target := -1, skill := "") -> bool:
	return check(submit(option(action, card, target, skill)), "legal %s / %d / %d / %s" % [action, card, target, skill])


func reach(seat: int, kind: String) -> bool:
	for _i in 140:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind:
			return true
		var opt := option("end")
		if opt.is_empty():
			opt = option("pass")
		if opt.is_empty():
			var discards: Array = d.get("options", []).filter(func(o: Dictionary) -> bool: return o.action == "discard")
			discards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.card) > int(b.card))
			if discards.is_empty():
				break
			opt = discards.front()
		if not submit(opt): break
	return check(false, "reach seat=%d kind=%s" % [seat, kind])


func tagged(seat: int) -> Array[int]:
	var ids: Array[int] = []
	for face: Dictionary in k.view_for(seat).hand:
		if SPELL in face.get("native_red_tags", []):
			ids.append(int(face.id))
	ids.sort()
	return ids


func binding() -> Dictionary:
	for b: Dictionary in k.view_for(0).players[0].native_skill_buttons:
		if b.key == KEY:
			return b
	return {}


func test_rules() -> void:
	if not start(): return
	var actor := k.view_for(0)
	var b := binding()
	check(InputPlan.classify(b, actor.decision, actor.hand).get("mode") == "material",
		"actual Shi action classifies as the shared single-hand draft")
	var unsupported: Dictionary = actor.decision.duplicate(true)
	for o: Dictionary in unsupported.options:
		if o.skill == KEY: o.target = 1
	check(InputPlan.classify(b, unsupported, actor.hand).is_empty(), "no widened classification for peer targets")
	if not (play(S.PLAY, 0, 0, KEY) and reach(0, "play")): return
	check(tagged(0) == [WUZHONG, SHA] and tagged(1).is_empty() and tagged(2).is_empty()
		and not k._public_card(SHA).has("native_red_tags") and 0 in k._discard,
		"only actual skill gains are tagged, not cost or opponent/public card views")
	if not (play("use", SHA, 1) and reach(0, "play")): return
	check(tagged(0) == [WUZHONG] and option(S.PLAY, -1, 0, KEY).is_empty(), "using only one gain removes its tag, but not the retry lock")
	if not (play("use", WUZHONG, 0) and reach(0, "play")): return
	check(tagged(0).is_empty() and not option(S.PLAY, 1, 0, KEY).is_empty() and not S.jiyu_marked(k, 0, WUZHONG),
		"both used removes the latest marks and allows the one legal reactivation")
	if not (play(S.PLAY, 1, 0, KEY) and reach(0, "play")): return
	check(tagged(0) == [0, WUZHONG] and 1 in k._discard and option(S.PLAY, -1, 0, KEY).is_empty(),
		"second cast correctly tags re-obtained physical cards, never a third cast")
	if not (play("end") and reach(1, "play")): return
	check(tagged(0).is_empty() and 0 in k._players[0].hand and k.audit_zones().is_empty()
		and Replay.validate_replay(k.replay_record(), true).ok, "staying in hand across phase does not retain the tag; actual commands reproduce")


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
		host._timer.stop())
	host._begin_live(k, M.EIGHT)
	host._timer.stop()
	for _i in 8: await process_frame


func skill() -> Control:
	var skills: Array = host.current_view().players[0].native_skill_buttons
	var i := skills.find_custom(func(b: Dictionary) -> bool: return b.key == KEY)
	return table._standard_skills[i] if i >= 0 else null


func hand(id: int) -> Tile:
	return table._row.get_node_or_null("Hand_%d" % id) as Tile


func button(name: String) -> Button:
	return table.find_child(name, true, false) as Button


func press(control: Control) -> bool:
	if not check(control != null and control.is_visible_in_tree(), "real production click target"):
		return false
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.position = at
		ev.global_position = at
		ev.pressed = down
		root.push_input(ev, true)
	for _i in 4: await process_frame
	return true


func publish() -> void:
	host._publish()
	host._timer.stop()
	for _i in 4: await process_frame


func shot(stem: String) -> Image:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.save_png(capture.path_join(stem + ".png")) == OK, "capture " + stem)
	return frame


func compare_tag(tile: Tile) -> void:
	await create_timer(0.32).timeout
	var visible := await shot("02-counted-gains")
	var no_tag := host.current_view().duplicate(true)
	for face: Dictionary in no_tag.hand:
		if int(face.id) == WUZHONG: face.erase("native_red_tags")
	table.apply_view(no_tag)
	await create_timer(0.12).timeout
	var control := await shot("02-counted-gains-control")
	if visible != null and control != null:
		var origin := Vector2i(tile.get_global_transform_with_canvas() *
			(Vector2(0, Tile.FACE.y * 0.5 + 25.0 - 14.5) * tile._unit))
		var size_at := Vector2i(Vector2(67, 29) * tile._unit)
		var diff := 0
		for y in size_at.y:
			for x in size_at.x:
				var at := origin + Vector2i(x, y)
				if at.x >= 0 and at.y >= 0 and at.x < visible.get_width() and at.y < visible.get_height():
					diff += int(visible.get_pixelv(at) != control.get_pixelv(at))
		check(diff >= 30 and tile == hand(WUZHONG) and tile._hand_red_tags.is_empty(),
			"same node updates actual red-tag pixels in source slot: %d" % diff)
	await publish()


func test_window() -> void:
	if not start(): return
	await begin_table()
	var initial := host.current_view()
	var initial_deadline := int(initial.decision_clock.deadline_ms)
	if await press(skill()):
		check(table._skill_input.mode == "material" and sends == 0 and button("ConfirmAction").disabled
			and table._prompt.is_visible_in_tree() and table._prompt.text == HINT,
			"active skill opens the authentic visible own-hand prompt, without submitting")
		await press(hand(0))
		check(hand(0).selected and not button("ConfirmAction").disabled and sends == 0 and table._skill_input.seat < 0,
			"one cost card enables confirmation without an invented target")
		await press(hand(0))
		check(not hand(0).selected and button("ConfirmAction").disabled, "retapping the real hand card retracts only the draft")
		await press(hand(0))
		await press(button("SkillCancel"))
		check(sends == 0 and table._skill_input.mode.is_empty() and 0 in k._players[0].hand
			and host.current_view().decision.request_id == initial.decision.request_id
			and int(host.current_view().decision_clock.deadline_ms) == initial_deadline,
			"cancel spends no card and neither changes the request nor refreshes the phase clock")
		await press(skill())
		await press(hand(0))
		await create_timer(0.28).timeout
		await shot("01-own-hand-draft")
		await press(button("ConfirmAction"))
		if check(sends == 1 and accepted and tagged(0) == [WUZHONG, SHA] and hand(0) == null
				and SPELL in hand(SHA)._hand_red_tags and SPELL in hand(WUZHONG)._hand_red_tags,
				"native confirm submits one legal cost and draws both real red tags"):
			await compare_tag(hand(WUZHONG))
			await press(hand(SHA))
			await press(table._layout_seats[1].face_hit)
			await press(button("ConfirmAction"))
			if reach(0, "play"):
				await publish()
				check(sends == 2 and accepted and hand(SHA) == null and tagged(0) == [WUZHONG],
					"using a tagged Sha with normal cursor/target removes only its tag")
				await press(hand(WUZHONG))
				await press(button("ConfirmAction"))
				if reach(0, "play"):
					await publish()
					check(sends == 3 and accepted and hand(WUZHONG) == null and tagged(0).is_empty()
						and table._play_plans.has(KEY) and skill().get("plate") == &"skill_2", "using the second receipt through the window opens retry")
					await press(skill())
					await press(hand(1))
					await press(button("ConfirmAction"))
					if check(sends == 4 and accepted and tagged(0) == [0,WUZHONG] and SPELL in hand(WUZHONG)._hand_red_tags
							and SPELL in hand(0)._hand_red_tags and not table._play_plans.has(KEY)
							and skill().get("plate") == &"skill_1",
							"two legitimately reacquired physical cards receive fresh tags and same button locks"):
						await create_timer(0.24).timeout
						await shot("03-reentry")
						var survivor := hand(0)
						if play("end") and reach(1,"play"):
							await publish()
							check(hand(0) == survivor and survivor._hand_red_tags.is_empty() and tagged(0).is_empty(),
								"phase-end removes stale tag from the still-held physical tile")
							await shot("04-phase-expiry")
	host.stop()
	host.queue_free()
	table.queue_free()
	for _i in 3: await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty() or (capture.is_absolute_path()
			and root.size == Vector2i(1334,750) and DisplayServer.get_name() == "Windows")), "isolated real PC viewport"):
		quit(2)
		return
	if capture.is_empty(): test_rules()
	else: await test_window()
	print("PC_SHI_JIYU_HAND_TAGS_PASS" if failures == 0 else "PC_SHI_JIYU_HAND_TAGS_FAIL")
	quit(int(failures != 0))
