extends SceneTree
## Windows, the production 1334×750 Arena and Session; fixed fixtures only choose legal faces and HP.
const Kernel := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const AI := preload("res://rules/identity_ai.gd")
const Session := preload("res://application/match_session.gd")
const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const SelectedAct := preload("res://presentation/original_pc/table/selected_act.gd")
const GIVE := "jie_fanjian_give"
const SKILL := "jie_fanjian"
const FILL := ["spade", 5, "sha"]

var k: Kernel
var table: Control
var game: Session
var audio: Audio
var capture := ""
var submissions := 0
var accepted := false
var voice_capture: AudioEffectCapture
var voice_bus := -1


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, note: String) -> bool:
	if not ok:
		push_error("PC_JIE_FANJIAN_FAIL " + note)
		quit(1)
	else: print("PASS ", note)
	return ok


func frame(count := 3) -> void:
	for _i in count: await process_frame


func press(node: Control) -> void:
	assert(node != null and node.is_visible_in_tree())
	var at := node.get_global_transform_with_canvas() * (node.size / 2.0)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = at
		click.global_position = at
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.pressed = down
		root.push_input(click, true)
	await frame()


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(capture.path_join(file + ".png")) == OK, file)


func fixture(as_receiver: bool, revision := Kernel.MOU_DECLARATION_RULES, hurt := false) -> bool:
	k = Kernel.new()
	k._military_form_revision = revision
	var heroes := ([3, 308, 5, 9, 13, 7, 11, 16] if as_receiver else [308, 3, 5, 9, 13, 7, 11, 16]).map(
		func(id: int) -> String: return Heroes.key(id))
	var deck: Array = []
	# Target owns a club weapon plus both matching and nonmatching hand cards.
	var hand0 := [["club", 1, "zhuge"], ["club", 2, "shan"], ["heart", 4, "tao"], FILL]
	var hand1 := [["club", 8, "sha"], ["diamond", 7, "shan"], ["heart", 7, "tao"], FILL]
	deck.append_array(hand0)
	deck.append_array(hand1)
	for _i in range(2 * 4, 72): deck.append(FILL)
	var setup := {"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck}
	if hurt: setup.hp = [2, 4, 4, 4, 4, 4, 4, 4]
	return k.start_military_hero_batch(278, heroes[0], Army.EIGHT, setup, Heroes.REVISION_B5_V1)


func offer(action: String, seat := -1, material := -1, skill := "") -> Dictionary:
	var actor := k.waiting_seat()
	var d := k.view_for(actor).decision as Dictionary
	for op: Dictionary in d.options:
		if op.action == action and (seat < 0 or op.target == seat) and (material < 0 or op.card == material) \
				and (skill.is_empty() or op.skill == skill): return op
	return {}


func submit(op: Dictionary) -> bool:
	var actor := k.waiting_seat()
	var d := k.view_for(actor).decision as Dictionary
	return not op.is_empty() and k.submit(actor, d.request_id, d.revision, op.id).ok


func advance_to_play(seat: int) -> bool:
	for _i in 100:
		var actor := k.waiting_seat()
		if actor < 0: return false
		var view := k.view_for(actor)
		if view.decision.kind == "play":
			if actor == seat: return true
			if not submit(offer("end")): return false
		elif not submit(AI.pick(view)): return false
	return false


func receiver_reply() -> bool:
	if not fixture(true) or not advance_to_play(0): return false
	var weapon: Array = k.view_for(0).hand.filter(func(f: Dictionary) -> bool: return f.type == "zhuge")
	if weapon.size() != 1 or not submit(offer("use", 0, int(weapon[0].id))) or not advance_to_play(1): return false
	var gift: Array = k.view_for(1).hand.filter(func(f: Dictionary) -> bool: return f.suit == "club")
	return gift.size() == 1 and submit(offer(GIVE, 0, int(gift[0].id))) and SelectedAct.matches(k.view_for(0).decision)


func open_table(seconds := Session.DEMO_PLAY_SECONDS) -> void:
	table = Arena.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game = Session.new()
	root.add_child(game)
	game.local_pc_play_seconds = seconds
	audio = Audio.new()
	audio.music = AudioStreamPlayer.new()
	audio.add_child(audio.music)
	audio.voice = AudioStreamPlayer.new()
	audio.add_child(audio.voice)
	voice_bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(voice_bus, &"JieFanjianTestVoice")
	voice_capture = AudioEffectCapture.new()
	AudioServer.add_bus_effect(voice_bus, voice_capture)
	audio.voice.bus = &"JieFanjianTestVoice"
	root.add_child(audio)
	game.presentation_events.connect(func(batch: Array[Dictionary], view: Dictionary) -> void: audio.present(batch, view, "", true))
	submissions = 0
	accepted = false
	table.choice_requested.connect(func(req: int, rev: int, id: String) -> void:
		submissions += 1
		accepted = game.local_choice(req, rev, id))
	game.changed.connect(table.apply_view)
	game._begin_live(k, Army.EIGHT)
	await frame(7)


func close_table() -> void:
	game.stop()
	game.queue_free()
	table.queue_free()
	audio.queue_free()
	await frame()
	AudioServer.remove_bus(voice_bus)


func skill_events(kind: String, key := SKILL) -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == kind and e.get("skill", e.get("card", "")) == key)


func has_card(seat: int, card: int) -> bool:
	return k.view_for(seat).hand.any(func(f: Dictionary) -> bool: return int(f.id) == card)


func command(name_at: String) -> Button:
	return table.find_child(name_at, true, false) as Button


func real_voice(prefix: String) -> bool:
	if not (audio.voice.playing and audio.voice.get_playback_position() > 0.0 and audio.voice.stream.resource_path.get_file().begins_with(prefix)):
		return false
	var samples := voice_capture.get_buffer(voice_capture.get_frames_available())
	for sample in samples:
		if sample.length_squared() > 0.000001: return true
	return false


func run() -> void:
	create_timer(40.0).timeout.connect(func() -> void: push_error("Jie Fanjian timeout"); quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750) and capture.is_absolute_path(), "real 1334×750 Windows viewport"): return
	if not check(fixture(false, Kernel.MOU_DECLARATION_RULES, true) and advance_to_play(0), "Jie Zhou Yu starts real military play with a legal wounded fixture"): return
	await open_table()
	var v := k.view_for(0)
	var self_seat: Dictionary = v.players[0]
	var ask: Dictionary = v.decision
	var drawn := skill_events("skill", "jie_yingzi")
	var rail: Array = self_seat.native_skill_buttons
	var names := rail.map(func(b: Dictionary) -> int: return int(b.spell))
	var skill_button: Button
	for i in rail.size():
		if rail[i].spell == 713: skill_button = command("NativeSkill%d" % i)
	print("opening: hand=",v.hand.size()," hp=",self_seat.hp,"/",self_seat.max_hp," limit=",self_seat.hand_limit," rail=",names," event=",drawn)
	if not check(v.hand.size() == 7 and drawn.size() == 1 and drawn[0].native_spell_id == 712
			and self_seat.hp < self_seat.max_hp and self_seat.hand_limit == self_seat.max_hp
			and names == [712, 713] and skill_button != null and skill_button.active_style and not skill_button.disabled
			and not command("NativeSkill0").active_style
			and command("Action_invoke") == null, "locked YingZi: three draws, HP-cap limit, correct 712/713 rail and no optional dialogue"): return
	await create_timer(0.16).timeout
	if not check(real_voice("SKILL_712_308_"), "YingZi uses the right native voice and the voice bus has nonzero PCM"): return
	var id := int(v.hand[0].id)
	var another := int(v.hand[1].id)
	var tile := table._row.get_node("Hand_%d" % id) as Button
	var target: Control = table._layout_seats[1].face_hit
	var clock: int = game.current_view().decision_clock.deadline_ms
	var paired := offer(GIVE, 1, id)
	if not check(not paired.is_empty() and offer(GIVE, 0, id).is_empty()
			and not k.submit(0, ask.request_id, ask.revision + 1, paired.id).ok, "no self target; stale revisions cannot transfer"): return
	await press(skill_button)
	if not check(table._skill_input.mode == "card_target" and command("ConfirmAction").disabled
			and command("Action_end") == null and table._flow.get_child_count() == 2
			and table._prompt.text == table.JIE_FANJIAN_PROMPT and table._layout_seats[1]._target_swords.visible
			and table._layout_seats[1]._use_red.visible and not table._layout_seats[0]._target_swords.visible,
			"armed in one window: source prompt, other generals' swords and mask, empty confirm disabled"): return
	await press(target)
	if not check(table._skill_input.seat == 1 and command("ConfirmAction").disabled and submissions == 0, "portrait first: still no cost and no submission"): return
	await press(tile)
	if not check(not command("ConfirmAction").disabled and table._skill_input.selected().id == paired.id and submissions == 0, "card selected after portrait without losing target"): return
	await shot("01-caster-both-selected")
	await press(table._row.get_node("Hand_%d" % another))
	if not check(table._skill_input.seat == 1 and table._skill_input.card == another and not command("ConfirmAction").disabled, "switching the hand card preserves the seat"): return
	await press(command("SkillCancel"))
	if not check(table._skill_input.mode.is_empty() and command("Action_end") != null and submissions == 0 and k.view_for(0).decision == ask
			and game.current_view().decision_clock.deadline_ms == clock and skill_events("skill").is_empty(), "cancel is local: no gift, turn command or timer reset"): return
	await press(skill_button)
	await press(tile)
	if not check(command("ConfirmAction").disabled and table._skill_input.card == id, "card first also waits for the portrait"): return
	await press(target)
	voice_capture.clear_buffer()
	await press(command("ConfirmAction"))
	var reply: Dictionary = k.view_for(1).decision
	if not check(submissions == 1 and accepted and reply.native_selected_act and int(reply.shown.id) == id
			and not has_card(0, id) and has_card(1, id) and skill_events("skill_given").size() == 1 and k.view_for(2).decision.is_empty(),
			"confirm submits one legal declaration; only recipient chooses, transfer is face up"): return
	await create_timer(0.16).timeout
	if not check(real_voice("SKILL_713_308_"), "FanJian native voice starts after confirmation with nonzero PCM"): return
	game._timer.stop()
	if not check(submit(offer("lose_hp")) and offer(GIVE).is_empty(), "only one activation per play phase"): return
	if not check(Replay.validate_replay(k.replay_record()).ok and k.replay_record().form_rules == Kernel.MOU_DECLARATION_RULES,
			"current replay reproduces the confirmed Jie pair and settlement"): return
	await close_table()

	for action in ["reveal", "lose_hp"]:
		if not check(receiver_reply(), "real role opt from another seat: " + action): return
		await open_table()
		var d := k.view_for(0).decision as Dictionary
		var prior := k.view_for(0)
		var weapon: Dictionary = prior.players[0].weapon
		var shown := int(d.shown.id)
		var reveal := command("JieFanJian_reveal")
		var lose := command("JieFanJian_lose_hp")
		var a := reveal.get_global_rect()
		var b := lose.get_global_rect()
		print("SelectedAct bounds: ", a, " ", b)
		var art := reveal.get_theme_stylebox("normal") as StyleBoxTexture
		if not check(reveal.text == "展示手牌并弃置所有梅花牌" and lose.text == "失去1点体力" and command("ConfirmAction") == null
				and command("SkillCancel") == null and table._fanjian == null and table._flow.get_child_count() == 2
				and art.texture.resource_path.ends_with("pub_btn_a_001.png") and reveal.get_theme_font_size("font_size") == 30
				and a.is_equal_approx(Rect2(328.5, 458.0, 420.0, 70.0)) and b.is_equal_approx(Rect2(784.5, 458.0, 221.0, 70.0)),
				"native 713 SelectedAct art, font, exact Cocos-measured bounds and one-click controls"): return
		if not check(table._selected_act_tip.get_parsed_text() == "界周瑜发动反间，请选择1项"
				and table._self_timebar.visible and table._played._entries.any(func(e) -> bool: return e.id == shown),
				"native prompt at hand lane, real response clock and public gift face"): return
		if action == "reveal": await shot("02-recipient-selected-act")
		await press(reveal if action == "reveal" else lose)
		if not check(submissions == 1 and accepted and command("JieFanJian_reveal") == null and k.audit_zones().is_empty(), "one click closes and settles " + action): return
		if action == "reveal":
			var faces := skill_events("hand_reveal")
			if not check(k.view_for(0).players[0].hp == prior.players[0].hp and faces.size() == 1 and faces[0].faces.size() == prior.hand.size()
					and not weapon.is_empty() and k.view_for(0).players[0].weapon.is_empty() and not has_card(0, shown)
					and k.view_for(0).hand == prior.hand.filter(func(f: Dictionary) -> bool: return f.suit != "club")
					and table._played._entries.any(func(e) -> bool: return e.kind == &"fanjian_show"),
					"reveal: all hand faces published and shown, only same-suit hand/gear lost, no HP loss"): return
			game._timer.stop() # capture the completed flight before the next bot action
			await create_timer(0.48).timeout
			await shot("03-reveal-and-discard")
		else:
			if not check(k.view_for(0).players[0].hp == prior.players[0].hp - 1 and k.view_for(0).hand == prior.hand
					and k.view_for(0).players[0].weapon == weapon and skill_events("hp_loss").size() == 1
					and skill_events("damage").is_empty() and skill_events("hand_reveal").is_empty(),
					"lose HP: keep cards and equipment, no damage or reveal"): return
		await close_table()

	if not check(receiver_reply(), "prepare mandatory response for genuine local expiry"): return
	await open_table(1)
	var expiry: int = game.current_view().decision_clock.deadline_ms
	await create_timer(0.15).timeout
	if not check(game.current_view().decision_clock.deadline_ms == expiry, "republishing the recipient request cannot extend it"): return
	var wait_to := Time.get_ticks_msec() + 1400
	while SelectedAct.matches(k.view_for(0).decision) and Time.get_ticks_msec() < wait_to: await process_frame
	if not check(not SelectedAct.matches(k.view_for(0).decision) and submissions == 0
			and skill_events("hand_reveal").size() + skill_events("hp_loss").size() == 1,
			"local expiry resolves one legal option via MatchSession without a UI click"): return
	await close_table()

	if not check(fixture(false, Kernel.FORM_RULES) and advance_to_play(0) and submit(offer("pc_use_hero_skill", -1, -1, SKILL))
			and submit(offer("select")) and submit(offer("select_target", 1)) and submit(offer("reveal"))
			and Replay.validate_replay(k.replay_record()).ok and k.replay_record().form_rules == Kernel.FORM_RULES,
			"existing form-8 record keeps the legacy command sequence and validates"): return
	print("PC_JIE_FANJIAN_713_PASS")
	quit(0)
