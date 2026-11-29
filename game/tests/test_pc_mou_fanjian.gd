extends SceneTree
## Real Windows Arena inputs, MatchSession and printed military cards at 1334×750.
const Kernel := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const AI := preload("res://rules/identity_ai.gd")
const Session := preload("res://application/match_session.gd")
const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Act := preload("res://presentation/original_pc/table/selected_act.gd")
const DECLARE := "pc_native_mou_fanjian_declare"
const SKILL := "mou_fanjian"
const FILL := ["spade", 5, "sha"]

var k: Kernel
var table: Control
var game: Session
var audio: Audio
var pcm: AudioEffectCapture
var bus := -1
var capture := ""
var sends := 0
var accepted := false


func _initialize() -> void: run.call_deferred()

func ck(ok: bool, note: String) -> bool:
	if not ok:
		push_error("MOU_FANJIAN_FAIL " + note)
		quit(1)
	else: print("PASS ", note)
	return ok


func settle(count := 3) -> void:
	for _i in count: await process_frame


func press(node: Control) -> void:
	assert(node != null and node.is_visible_in_tree())
	var at := node.get_global_transform_with_canvas() * (node.size * 0.5)
	var movement := InputEventMouseMotion.new()
	movement.position = at
	movement.global_position = at
	root.push_input(movement, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event, true)
	await settle()


func image_at(key: String) -> void:
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(capture.path_join(key + ".png")) == OK, key)


func fixture(receive: bool, hp := 2, revision := Kernel.MOU_DECLARATION_RULES) -> bool:
	k = Kernel.new()
	k._military_form_revision = revision
	var ids := [3, 662, 5, 9, 13, 7, 11, 16] if receive else [662, 3, 5, 9, 13, 7, 11, 16]
	var heroes := ids.map(func(id: int) -> String: return Heroes.key(id))
	var hand := [["club", 1, "zhuge"], ["heart", 7, "tao"], ["diamond", 7, "shan"], ["club", 2, "shan"]]
	var deck: Array = []
	deck.append_array(hand)
	deck.append_array(hand)
	for _i in range(8, 136): deck.append(FILL)
	var setup := {"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck}
	setup.hp = [hp, 3 if receive else 4, 4, 4, 4, 4, 4, 4]
	return k.start_military_hero_batch(278, heroes[0], Army.EIGHT, setup, Heroes.REVISION_B5_V1)


func options() -> Array:
	var d: Dictionary = k.view_for(k.waiting_seat()).decision
	return d.get("options", [])


func find_op(action: String, target := -1, id := -1, suit := "") -> Dictionary:
	for op: Dictionary in options():
		if op.action == action and (target < 0 or op.target == target) and (id < 0 or op.card == id) \
				and (suit.is_empty() or op.get("declared_suit", "") == suit): return op
	return {}


func apply(op: Dictionary) -> bool:
	var actor := k.waiting_seat()
	var d: Dictionary = k.view_for(actor).decision
	return not op.is_empty() and k.submit(actor, d.request_id, d.revision, op.id).ok


func play_at(peer: int, turn_after := -1) -> bool:
	for _i in 200:
		var actor := k.waiting_seat()
		if actor < 0: return false
		var view := k.view_for(actor)
		if view.decision.kind == "play":
			if actor == peer and int(view.turn) > turn_after: return true
			if not apply(find_op("end")): return false
		elif not apply(AI.pick(view)): return false
	return false


func events(kind: String, skill := SKILL) -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == kind and e.get("skill", e.get("reason", e.get("card", ""))) == skill)


func card_at(seat: int, suit: String) -> Dictionary:
	for c: Dictionary in k.view_for(seat).hand:
		if c.suit == suit: return c
	return {}


func in_hand(seat: int, id: int) -> bool:
	return k.view_for(seat).hand.any(func(c: Dictionary) -> bool: return int(c.id) == id)


func button(key: String) -> Button: return table.find_child(key, true, false) as Button


func open_board(seconds := Session.DEMO_PLAY_SECONDS) -> void:
	table = Arena.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game = Session.new()
	root.add_child(game)
	game.local_pc_play_seconds = seconds
	audio = Audio.new()
	audio.music = AudioStreamPlayer.new()
	audio.voice = AudioStreamPlayer.new()
	audio.add_child(audio.music)
	audio.add_child(audio.voice)
	bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, &"MouFanjianTestVoice")
	pcm = AudioEffectCapture.new()
	AudioServer.add_bus_effect(bus, pcm)
	audio.voice.bus = &"MouFanjianTestVoice"
	root.add_child(audio)
	game.presentation_events.connect(func(batch: Array[Dictionary], v: Dictionary) -> void: audio.present(batch, v, "", true))
	sends = 0
	accepted = false
	table.choice_requested.connect(func(req: int, rev: int, id: String) -> void:
		sends += 1
		accepted = game.local_choice(req, rev, id))
	game.changed.connect(table.apply_view)
	game._begin_live(k, Army.EIGHT)
	await settle(7)


func close_board() -> void:
	game.stop()
	game.queue_free()
	table.queue_free()
	audio.queue_free()
	await settle()
	AudioServer.remove_bus(bus)


func has_voice(prefix: String) -> bool:
	if not (audio.voice.playing and audio.voice.get_playback_position() > 0.0 and audio.voice.stream.resource_path.get_file().begins_with(prefix)):
		return false
	for sample in pcm.get_buffer(pcm.get_frames_available()):
		if sample.length_squared() > 0.000001: return true
	return false


func run() -> void:
	create_timer(50).timeout.connect(func() -> void: push_error("Mou Fanjian test timed out"); quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750) and capture.is_absolute_path(),
			"Windows native design resolution"): return
	if not ck(fixture(false) and play_at(0), "Mou Zhou Yu reaches real military play"): return
	await open_board()
	var first := k.view_for(0)
	if not ck(first.hand.size() == 8 and first.players[0].hand_limit == 4 and first.players[0].hp == 2
			and events("skill", "mou_yingzi").size() == 1 and events("skill", "mou_yingzi")[0].native_spell_id == 1103
			and button("NativeSkill0").text == "英姿" and not button("NativeSkill0").active_style
			and button("NativeSkill1").active_style and button("Action_invoke") == null,
			"locked 1103 triggers twice at HP 2 with 4 cards: draw four total, cap 2+2, own passive style"): return
	await create_timer(0.16).timeout
	if not ck(has_voice("SKILL_1103_662_"), "Mou Yingzi original voice produces nonzero PCM"): return
	var gift := card_at(0, "club")
	var id := int(gift.id)
	var seat: Control = table._layout_seats[1].face_hit
	var tile: Button = table._row.get_node("Hand_%d" % id)
	var request: Dictionary = first.decision
	var deadline: int = game.current_view().decision_clock.deadline_ms
	await press(button("NativeSkill1"))
	if not ck(table._prompt.text == table.MOU_FANJIAN_PROMPT and button("Action_end") == null
			and button("ConfirmAction").disabled and table._layout_seats[1]._target_swords.visible
			and table._layout_seats[1]._use_red.visible and find_op(DECLARE, 0, id).is_empty(),
			"eligible portrait and one hand card, exact spell prompt, no self target or end-turn plate"): return
	await press(seat)
	if not ck(table._skill_input.seat == 1 and button("ConfirmAction").disabled and sends == 0, "target-first still needs a card"): return
	await press(tile)
	if not ck(not button("ConfirmAction").disabled and table._skill_input.card == id and sends == 0, "pair is ready, not yet submitted"): return
	await image_at("01-source-pair")
	await press(button("ConfirmAction"))
	var picker: Control = table._fanjian
	if not ck(picker.visible and picker._declaring and picker._opts.size() == 4 and sends == 0
			and in_hand(0, id) and k.view_for(0).decision == request and events("skill").is_empty(),
			"confirm opens local suit declaration without moving a card or sending any command"): return
	if not ck(picker._title.texture.resource_path.ends_with("game_skill_tittle_1104.png") and not picker._clock.visible
			and not table._self_timebar.visible and picker._declare_tip.get_parsed_text() == "你可宣言此诸葛连弩的花色，并令目标猜测正误"
			and picker._declare_cancel.get_global_rect().get_center().is_equal_approx(Vector2(1067, 466)),
			"original 1104 title, card-specific hint, native cancel at right, no separate decision clock"): return
	for i in 4:
		if not ck(picker._buttons[i].texture_normal.resource_path.ends_with("/dialog_pokercolor%d.png" % i)
				and picker._buttons[i].get_global_rect().get_center().is_equal_approx(Vector2(397 + 180 * i, 404.5)),
				"native declare suit %s position and sprite" % picker.NAMES[i]): return
	await image_at("02-declare-color")
	await press(picker._declare_cancel)
	if not ck(not picker.visible and table._skill_input.seat == 1 and table._skill_input.card == id
			and not button("ConfirmAction").disabled and sends == 0 and game.current_view().decision_clock.deadline_ms == deadline,
			"declaration cancel returns to the same pair with no gift, state change or timer reset"): return
	await press(button("SkillCancel"))
	await press(button("NativeSkill1"))
	await press(tile)
	if not ck(table._skill_input.card == id and button("ConfirmAction").disabled, "card-first also waits for portrait"): return
	await press(seat)
	await press(button("ConfirmAction"))
	pcm.clear_buffer()
	await press(picker.get_node("SpellTitleBand/Suit_heart"))
	game._timer.stop()
	var receiver := k.view_for(1)
	var hidden: Dictionary = receiver.decision
	if not ck(accepted and sends == 1 and not picker.visible and Act.mou_fanjian(hidden)
			and hidden.declared_suit == "heart" and not hidden.has("shown") and not hidden.has("materials")
			and not hidden.options.any(func(o: Dictionary) -> bool: return int(o.card) >= 0)
			and not in_hand(0, id) and not in_hand(1, id) and k.audit_zones().is_empty() and events("skill_reveal").is_empty()
			and not receiver.players[0].has("mou_fanjian_spent") and k.view_for(2).decision.is_empty(),
			"one declaration: recipient sees only the claimed suit, not the card face or the actual suit"): return
	await create_timer(0.16).timeout
	if not ck(has_voice("SKILL_1104_662_"), "Mou Fanjian original voice produces nonzero PCM on declaration"): return
	if not ck(apply(find_op("guess_same")) and k.view_for(1).players[1].hp == receiver.players[1].hp - 1
			and in_hand(1, id) and events("hp_loss").size() == 1 and events("damage").is_empty(),
			"wrong guess gives the revealed card and loses HP without damage"): return
	game._publish()
	await settle(4)
	var public := k.view_for(0)
	var mark: TextureRect = table._layout_seats[0].divine_marks.get_node_or_null("FanjianSuit0")
	if not ck(public.players[0].mou_fanjian_spent == ["club"] and mark != null and mark.is_visible_in_tree()
			and mark.texture.resource_path.ends_with("cflag3.png") and not find_op(DECLARE, 1, int(card_at(0, "heart").id), "club").is_empty(),
			"after reveal only the used actual suit gets its native icon; declaration of that suit remains legal with a new material"): return
	# A second declaration may target the same opponent with a new material.
	await press(button("NativeSkill1"))
	var still_club := card_at(0, "club")
	if not ck(not still_club.is_empty() and not table._skill_input.has_card(int(still_club.id))
			and table._skill_input.has_card(int(card_at(0, "diamond").id)),
			"second selection rejects the actual used suit still held in hand, but accepts unused suits"): return
	await image_at("03-spent-suit-marker")
	if not ck(Replay.validate_replay(k.replay_record()).ok and k.replay_record().form_rules == Kernel.MOU_DECLARATION_RULES,
			"replay records one declaration and one response (forms-10)"): return
	await close_board()

	for route: String in ["guess_same", "guess_different", "fan_flip"]:
		if not ck(fixture(true) and play_at(1), "prepare recipient " + route): return
		var heart := card_at(1, "heart")
		var given := int(heart.id)
		if not ck(apply(find_op(DECLARE, 0, given, "heart")), "apply an authentic cast from another seat"): return
		await open_board()
		var prior := k.view_for(0)
		var cmds := [button("MouFanJian_guess_same"), button("MouFanJian_guess_different"), button("MouFanJian_fan_flip")]
		if not ck(cmds[0].text == "花色是红桃" and cmds[1].text == "花色不是红桃" and cmds[2].text == "你翻面,且反间失效"
				and cmds[0].get_theme_font_size("font_size") == 30 and cmds[0].get_theme_stylebox("normal").texture.resource_path.ends_with("pub_btn_a_001.png")
				and cmds[0].get_global_rect().is_equal_approx(Rect2(253, 458, 210, 70))
				and cmds[1].get_global_rect().is_equal_approx(Rect2(499, 458, 240, 70))
				and cmds[2].get_global_rect().is_equal_approx(Rect2(775, 458, 306, 70))
				and table._fanjian == null and table._self_timebar.visible and button("ConfirmAction") == null
				and table._selected_act_tip.get_parsed_text() == "谋周瑜发动了反间且扣置了一张牌，你须选择一项，然后获得此牌",
				"native recipient SelectedAct: three exact captions, right art/font/anchors and no extra confirm"): return
		if route == "guess_same": await image_at("04-recipient-before-reveal")
		await press(button("MouFanJian_" + route))
		game._timer.stop()
		var after := k.view_for(0)
		var wrong := route == "guess_different"
		var flipped := route == "fan_flip"
		if not ck(sends == 1 and accepted and button("MouFanJian_" + route) == null and after.players[0].hp == prior.players[0].hp - int(wrong)
				and after.players[0].get("face_down", false) == flipped and in_hand(0, given)
				and events("skill_reveal").size() == 1 and events("skill_reveal")[0].shown.id == given
				and events("hp_loss").size() == int(wrong) and events("damage").is_empty() and k.audit_zones().is_empty()
				and find_op(DECLARE).is_empty() == (not wrong), "single reply settlement and only correct/flip locks 1104"): return
		if flipped:
			var turn: Sprite2D = table._layout_seats[0]._turnover
			if not ck(turn.is_visible_in_tree() and turn.texture.resource_path.ends_with("/game_turnover.png")
					and turn.position == Vector2(26, 6) and turn.scale.is_equal_approx(Vector2.ONE * 1.04),
					"native turnover texture is actually shown on the receiver portrait"): return
			await create_timer(0.42).timeout
			await image_at("05-recipient-turnover")
		await close_board()
		if route in ["guess_same", "fan_flip"]:
			if not ck(play_at(1, int(after.turn)) and not find_op(DECLARE).is_empty() and not k.view_for(1).players[1].has("mou_fanjian_spent"),
					"lock and used suits clear by the next turn"): return
			if flipped and not ck(not k.view_for(0).players[0].get("face_down", false)
					and k.view_for(0).events.any(func(e: Dictionary) -> bool: return e.kind == "turn_skipped" and e.actor == 0),
					"target's next turn actually skips and turns the portrait back"): return

	if not ck(fixture(false, 2) and play_at(0), "prepare next-turn Yingzi equipment threshold"): return
	var eq := card_at(0, "club")
	var turn_before := int(k.view_for(0).turn)
	if not ck(apply(find_op("use", 0, int(eq.id))) and play_at(0, turn_before), "equipped and reached next legal draw phase"): return
	var last := k.view_for(0)
	if not ck(last.players[0].weapon.id == eq.id and last.players[0].hand_limit == 5 and last.hand.size() == 9
			and events("skill", "mou_yingzi").size() == 2, "with one equipment and >=2 hand/HP, all three thresholds apply (four saved plus five draws)"): return
	if not ck(fixture(false, 1) and play_at(0) and k.view_for(0).hand.size() == 7 and k.view_for(0).players[0].hand_limit == 2,
			"HP 1 doesn't count: draw three total, cap 1+1 when only the hand threshold holds"): return
	if not ck(await timeouts(), "both native surfaces leave a settled decision on timeout"): return
	print("PC_MOU_FANJIAN_1104_PASS")
	quit(0)


func timeouts() -> bool:
	if not ck(fixture(false) and play_at(0), "prepare active declaration timeout"): return false
	var id := int(card_at(0, "heart").id)
	await open_board(4)
	var deadline := int(game.current_view().decision_clock.deadline_ms)
	await press(button("NativeSkill1"))
	await press(table._row.get_node("Hand_%d" % id))
	await press(table._layout_seats[1].face_hit)
	await press(button("ConfirmAction"))
	if not ck(table._fanjian.visible and int(game.current_view().decision_clock.deadline_ms) == deadline,
			"declaration stays on the original play timer"): return false
	await game._timer.timeout
	game._timer.stop()
	await settle()
	var pass_record := k.replay_record()
	if not ck(not table._fanjian.visible and sends == 0 and events("skill").is_empty()
			and pass_record.commands.back().option.begins_with("end:") and k.audit_zones().is_empty(),
			"play expires safely without committing the selected pair"): return false
	await close_board()
	if not ck(fixture(true) and play_at(1) and apply(find_op(DECLARE, 0, int(card_at(1, "heart").id), "heart")),
			"prepare mandatory recipient timeout"): return false
	await open_board(2)
	var before: int = k.replay_record().commands.size()
	await game._timer.timeout
	game._timer.stop()
	await settle()
	var after := k.replay_record()
	if not ck(sends == 0 and after.commands.size() == before + 1 and events("skill_reveal").size() == 1
			and k.audit_zones().is_empty() and Replay.validate_replay(after).ok,
			"mandatory reply expires using exactly one legal answer and shows the card"): return false
	await close_board()
	return true
