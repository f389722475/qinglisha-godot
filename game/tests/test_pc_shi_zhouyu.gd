extends SceneTree
## 914 through the production Windows table and live kernel on the native 1334×750 canvas.
const Kernel := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const AI := preload("res://rules/identity_ai.gd")
const Session := preload("res://application/match_session.gd")
const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const FILL := ["heart", 7, "shan"]
const ASK := "pc_native_shi_zhouyu_choice"
const CHI := "shi_chiyun"
const YAN := "shi_yanhui"
const FEN := "shi_fentao"
const XIONG := "shi_xiongzi"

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
	if ok:
		print("PASS ", note)
	else:
		push_error("SHI_ZHOUYU_914_FAIL " + note + " :: " + str(decision()))
		quit(1)
	return ok


func settle(count := 3) -> void:
	for _i in count: await process_frame


func press(n: Control) -> void:
	if n == null or not n.is_visible_in_tree():
		ck(false, "input target is not visible")
		return
	var at := n.get_global_transform_with_canvas() * (n.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(e, true)
	await settle()


func photo(stem: String) -> void:
	for _i in 36:
		if table._opening == null: break
		await create_timer(0.08).timeout
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(capture.path_join(stem + ".png")) == OK, stem)


func fixture(owner: int, version := Kernel.SHI_ZHOUYU_FORM_RULES) -> bool:
	k = Kernel.new()
	k._military_form_revision = version
	var ids := [914, 3, 5, 7, 9, 11, 13, 16] if owner == 0 else [3, 914, 5, 7, 9, 11, 13, 16]
	var heroes := ids.map(func(id: int) -> String: return Heroes.key(id))
	var hands := [["club", 1, "zhuge"], ["club", 12, "tiesuo"], ["heart", 2, "huogong"], ["spade", 5, "sha"]]
	var deck: Array = hands.duplicate(true)
	deck.append_array(hands.duplicate(true))
	for i in range(8, 96):
		deck.append(FILL if i % 4 != 0 else ["heart", 10, "sha"])
	var setup := {"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck}
	return k.start_military_hero_batch(9842, heroes[0], Army.EIGHT, setup, Heroes.REVISION_B5_V1)


func decision() -> Dictionary:
	if k == null or k.waiting_seat() < 0: return {}
	return k.view_for(k.waiting_seat()).decision


func op(action: String, target := -1, card := -1, branch := -1) -> Dictionary:
	for row: Dictionary in decision().get("options", []):
		if row.action == action and (target < 0 or int(row.target) == target) and (card < 0 or int(row.card) == card) and (branch < 0 or int(row.get("branch", -1)) == branch):
			return row
	return {}


func apply(offer: Dictionary) -> bool:
	var d := decision()
	return not offer.is_empty() and k.submit(int(d.actor), int(d.request_id), int(d.revision), offer.id).ok


func advance(seat: int, kind: String, stage := "") -> bool:
	for _i in 150:
		var d := decision()
		if d.is_empty(): return false
		if int(d.actor) == seat and d.kind == kind and (stage.is_empty() or d.get("stage") == stage): return true
		var wait_pass := op("pass")
		var end := op("end")
		var next := end if not end.is_empty() else (wait_pass if not wait_pass.is_empty() else AI.pick(k.view_for(int(d.actor))))
		if not apply(next): return false
	return false


func face(seat: int, kind: String) -> Dictionary:
	for c: Dictionary in k.view_for(seat).hand:
		if c.type == kind: return c
	return {}


func event(kind: String, skill: String = "") -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == kind and (skill.is_empty() or e.get("skill", e.get("reason", e.get("card", ""))) == skill))


func held(seat: int, id: int) -> bool:
	return k.view_for(seat).hand.any(func(c: Dictionary) -> bool: return int(c.id) == id)


func use_card(kind: String, actor: int, target: int) -> bool:
	var card := face(actor, kind)
	return not card.is_empty() and apply(op("use", target, int(card.id)))


func b(node: String) -> Control: return table.find_child(node, true, false) as Control
func hand(id: int) -> Control: return table._row.get_node_or_null("Hand_%d" % id) as Control
func peer(index: int) -> Control: return table._layout_seats[index].face_hit


func begin(seconds := 30) -> void:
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
	AudioServer.set_bus_name(bus, &"ShiZhouYuTestVoice")
	pcm = AudioEffectCapture.new()
	AudioServer.add_bus_effect(bus, pcm)
	audio.voice.bus = &"ShiZhouYuTestVoice"
	root.add_child(audio)
	game.presentation_events.connect(func(batch: Array[Dictionary], v: Dictionary) -> void:
		audio.present(batch, v, "", true)
		table.show_battle_events(batch, false))
	sends = 0
	accepted = false
	table.choice_requested.connect(func(req: int, rev: int, id: String) -> void:
		sends += 1
		accepted = game.local_choice(req, rev, id))
	game.changed.connect(table.apply_view)
	game._begin_live(k, Army.EIGHT)
	await settle(8)


func end_board() -> void:
	game.stop()
	game.queue_free()
	table.queue_free()
	audio.queue_free()
	await settle()
	AudioServer.remove_bus(bus)


func voice(spell: int, suffixes: Array = []) -> bool:
	for _i in 16:
		if audio.voice.playing and audio.voice.stream.resource_path.get_file().begins_with("SKILL_%d_914_" % spell) and (
				suffixes.is_empty() or suffixes.any(func(i: int) -> bool: return audio.voice.stream.resource_path.ends_with("_%d.mp3" % i))):
			for sample in pcm.get_buffer(pcm.get_frames_available()):
				if sample.length_squared() > 0.00000004: return true
		await create_timer(0.06).timeout
	return false


func run() -> void:
	create_timer(80).timeout.connect(func() -> void: ck(false, "test timed out"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750) and capture.is_absolute_path(), "native PC design canvas"): return
	if not await xiongzi(): return
	if not await chiyun(): return
	if not await yanhui(): return
	if not await fentao(): return
	print("PC_SHI_ZHOUYU_914_PASS")
	quit(0)


func xiongzi() -> bool:
	for branch in [0, 1, 2]:
		if not ck(fixture(0) and advance(0, ASK, "xiong_branch"), "live preparation offers the limited skill"): return false
		await begin()
		var standard: Array = table._standard_skills
		if not ck(rail_aligned(0) and limit_mark(0, false) and table._layout_seats[1]._xiongzi_sign == null
				and not standard[0].active_style and b("XiongZiBackground").texture.resource_path.ends_with("_huang.png")
				and b("XiongZi_1").get_global_rect().size == Vector2(258,86)
				and b("XiongZi_1").get_global_rect().get_center() == Vector2(147,493)
				and b("XiongZi_2").get_global_rect().get_center() == Vector2(441,493)
				and b("XiongZiCancel").get_global_rect().get_center() == Vector2(686,495),
				"yellow rail uses the large 1646 art, native anchors and its live limited mark"): return false
		if branch == 0: await photo("01-xiongzi-native-menu")
		var before: int = k.view_for(0).hand.size()
		await press(b("XiongZi_%d" % branch if branch > 0 else "XiongZiCancel"))
		game._timer.stop()
		if not ck(sends == 1 and accepted and k._players[0].get("b9_xiong_branch",0) == branch
				and k.view_for(0).hand.size() == before + 2 and b("XiongZi_1") == null,
				"one click chooses a branch or passes without leaving a limited overlay"): return false
		if branch > 0:
			await create_timer(0.22).timeout
			var color := "_lan.png" if branch == 1 else "_hong.png"
			var level := 3 - int(branch)
			if not ck(b("XiongZiBackground").texture.resource_path.ends_with(color)
					and rail_aligned(level) and limit_mark(0, true),
					"selected variant redraws all four titles from the blue/red native group"): return false
			if not ck(await voice(1646, [1,2] if branch == 1 else [3,4]), "1646 original branch voice produces nonzero PCM"): return false
			await photo("02-xiongzi-branch-%d" % branch)
		else:
			if not ck(event("skill", XIONG).is_empty() and b("XiongZiBackground").texture.resource_path.ends_with("_huang.png")
					and rail_aligned(0) and limit_mark(0, false),
					"cancel does not consume the limited skill"): return false
			await photo("08-xiongzi-hud")
		await end_board()
	return true


func rail_aligned(level: int) -> bool:
	var background := b("XiongZiBackground")
	if background == null or not background.visible: return false
	var art := background.get_global_rect()
	var count: Rect2 = table._pc_count.get_global_rect()
	var seat: Control = table._layout_seats[0]
	var factor: float = seat.get_global_transform().get_scale().x
	var frame: Rect2 = seat.native_frame_rect()
	var origin: Vector2 = seat.get_global_transform() * Vector2(frame.position.x, frame.end.y - 25.0)
	origin.y = minf(origin.y, count.position.y)
	var center_x := origin.x - 46.0 * factor
	if not art.size.is_equal_approx(Vector2(148, 216) * factor) \
			or not art.get_center().is_equal_approx(Vector2(center_x, origin.y - 100.0 * factor)):
		return false
	var boxes := {}
	for n: Control in table._standard_skills:
		if n.has_meta("xiongzi_spell"):
			var id := int(n.get_meta("xiongzi_spell"))
			var expected := "%d%s.png" % [id, "_%d" % level if level > 0 else ""]
			if not n.visible or n.xiongzi_level != level or n.caption_texture.resource_path.get_file() != expected:
				return false
			boxes[id] = n.get_global_rect()
	if boxes.size() != 4: return false
	var baselines := {1643: 122.0, 1644: 88.0, 1645: 54.0, 1646: 0.0}
	for id in [1643, 1644, 1645, 1646]:
		var box: Rect2 = boxes[id]
		var extent := Vector2(122, 64) if id == 1646 else (Vector2(68, 30) if id == 1643 and level == 2 else Vector2(70, 34))
		if not box.size.is_equal_approx(extent * factor) or box.end.y > count.position.y + 0.01 \
				or not is_equal_approx(box.get_center().x, center_x) \
				or not is_equal_approx(box.end.y, origin.y - baselines[id] * factor):
			return false
	return true


func limit_mark(seat: int, used: bool) -> bool:
	var p: Control = table._layout_seats[seat]
	var mark: Sprite2D = p._xiongzi_sign
	return mark != null and mark.visible and mark.position == Vector2(132, 45) \
		and mark.texture.get_size() == Vector2(55, 34) and mark.texture.resource_path.ends_with("/state_1646.png") \
		and p._xiongzi_used.visible == used and mark.material.get_shader_parameter("defeated") == used


func chiyun() -> bool:
	if not ck(fixture(0) and advance(0, ASK, "chi_peer"), "first acquisition during the draw phase triggers 1643"): return false
	await begin()
	var ids: Array = k.view_for(0).hand.map(func(c: Dictionary) -> int: return int(c.id))
	var deadline: int = game.current_view().decision_clock.deadline_ms
	await press(hand(ids[0]))
	await press(peer(1))
	await press(hand(ids[1]))
	if not ck(sends == 0 and _same_deadline(deadline) and table._gift.cards.size() == 2 and not b("ConfirmAction").disabled
			and table._layout_seats[1]._target_swords.visible, "1643 uses one private hand-and-seat confirmation"): return false
	var offer := decision()
	if not ck(not k.submit(0, int(offer.request_id), int(offer.revision), "zhou914:chi:1:%d,%d" % [ids[0],ids[0]]).ok
			and decision() == offer and held(0,ids[0]), "a duplicate grouped material is refused atomically"): return false
	await photo("03-chiyun-gift")
	await press(b("ConfirmAction"))
	await settle(10)
	game._timer.stop()
	if not ck(sends == 1 and accepted and decision().stage == "chi_result" and not held(0,ids[0]) and not held(0,ids[1])
			and held(1,ids[0]) and held(1,ids[1]) and event("skill_given",CHI).back().amount == 2 and k.audit_zones().is_empty(),
			"one confirmed gift delivers both original cards, no duplicate/early transfer"): return false
	await create_timer(0.18).timeout
	if not ck(await voice(1643), "1643 original voice has nonzero audio output"): return false
	if not ck(Replay.validate_replay(k.replay_record()).ok, "atomic grouped gift replays from its single receipt"): return false
	await end_board()

	for route in ["show_and_burn", "draw_and_chain"]:
		if not ck(fixture(1) and advance(1, ASK, "chi_peer") and apply(op("choose_peer",0))
				and apply(op("select")) and apply(op("commit")) and decision().stage == "chi_result", "real recipient response to 1643: " + route): return false
		await begin()
		var hp: int = k.view_for(0).players[0].hp
		var count: int = k.view_for(1).hand.size()
		if not ck(b("ShiZhouAct_show_and_burn").text == "展示同颜色手牌，受到火焰伤害"
				and b("ShiZhouAct_draw_and_chain").text == "势周瑜摸牌，你进入连环状态" and b("ConfirmAction") == null,
				"native 1643 response labels, direct click without a confirm stage"): return false
		if route == "draw_and_chain": await photo("04-chiyun-recipient")
		await press(b("ShiZhouAct_" + route))
		game._timer.stop()
		var after := k.view_for(0)
		if not ck(sends == 1 and accepted and (after.players[0].linked and k.view_for(1).hand.size() == count + 2 if route == "draw_and_chain"
				else after.players[0].hp == hp - 1 and event("damage", CHI).back().nature == "fire" and event("cards_revealed", CHI).size() == 1)
				and k.audit_zones().is_empty(), "1643 branch grants two draws/link OR reveal/fire, not both"): return false
		await end_board()
	return true


func _same_deadline(deadline: int) -> bool:
	return int(game.current_view().get("decision_clock", {}).get("deadline_ms", -1)) == deadline


func yanhui() -> bool:
	if not ck(fixture(0) and advance(0,"play") and use_card("zhuge",0,0) and advance(0,"play") and use_card("sha",0,1)
			and decision().get("stage") == "yan_peer", "1644 begins on a real targeted card"): return false
	await begin()
	var d := decision()
	var deadline: int = game.current_view().decision_clock.deadline_ms
	var hidden_count: int = k.view_for(0).players[1].hand_count
	if not ck(d.options.size() == hidden_count + 1 and d.options.all(func(o: Dictionary) -> bool:
			return int(o.card) == -1 and not o.has("shown") and (o.action == "pass" or (int(o.target) == 1 and o.has("slot")))),
			"sealed slot receipts contain no target card ID"): return false
	await press(peer(1))
	await press(b("ConfirmAction"))
	if not ck(sends == 0 and b("YanHuiCardBack_0").is_visible_in_tree() and not table._self_timebar.visible
			and table._yan_picker._tip.get_parsed_text() == "请展示张飞的1张手牌" and _same_deadline(deadline),
			"local hand dialog uses a target-specific prompt and the same clock; no premature command"): return false
	await photo("05-yanhui-opaque-cardbacks")
	await press(b("YanHuiBack"))
	if not ck(sends == 0 and not table._yan_picker.visible and table._zhou.peer == 1 and _same_deadline(deadline), "dialog cancel restores the selected portrait without a rule command"): return false
	await press(b("ConfirmAction"))
	await press(b("YanHuiCardBack_0"))
	game._timer.stop()
	if not ck(sends == 1 and accepted and event("cards_revealed", YAN).size() == 1 and k.audit_zones().is_empty(), "one click publishes exactly one real card"): return false
	if not ck(await voice(1644, [1, 2]), "first 1644 voice produces nonzero PCM"): return false
	var id := int(event("cards_revealed", YAN).back().cards[0].id)
	await end_board()
	if not ck(advance(0, "play") and use_card("sha", 0, 1) and decision().get("stage") == "yan_peer", "second use of a card hits the same target in this phase"): return false
	var slot: int = k._frames.back().sealed_rows[1].find(id)
	var repeated: Dictionary = {}
	for o: Dictionary in decision().options:
		if o.get("slot", -1) == slot and o.action == "yan_reveal": repeated = o
	if not ck(slot >= 0 and apply(repeated) and not held(1,id) and k._discard.has(id)
			and advance(0, "play") and apply(op("end")) and decision().get("stage") == "yan_tail",
			"second exhibition discards the same card and arms the phase-tail option"): return false
	await begin()
	var hp: int = k.view_for(0).players[1].hp
	await press(b("ShiZhouAct_burn_peer"))
	if not ck(sends == 0 and b("ConfirmAction").disabled and table._layout_seats[1]._target_swords.visible
			and not table._layout_seats[2]._target_swords.visible, "phase-end burn targets only seats whose card was discarded"): return false
	await press(b("ShiZhouCancel"))
	if not ck(sends == 0 and b("ShiZhouAct_draw").text == "摸1张牌", "phase-end cancel restores the two native choices"): return false
	await press(b("ShiZhouAct_burn_peer"))
	await press(peer(1))
	await press(b("ConfirmAction"))
	game._timer.stop()
	if not ck(sends == 1 and accepted and k.view_for(0).players[1].hp == hp - 1 and event("damage",YAN).back().nature == "fire",
			"phase-end burn is ordinary fire damage settled once"): return false
	await end_board()

	if not ck(fixture(1) and advance(1,"play") and use_card("sha",1,0) and decision().stage == "yan_peer"
			and apply(op("yan_reveal",0)), "other seat reveals a card owned by the local player"): return false
	await begin()
	game._timer.stop()
	if not ck(limit_mark(1, false) and table._layout_seats[0]._xiongzi_sign == null,
			"the unused 1646 mark is public on the other player's portrait, not on the viewer"): return false
	var shown: int = int(event("cards_revealed",YAN).back().cards[0].id)
	var glow = hand(shown).get_node_or_null("NativeYanHuiGlow")
	if not ck(glow != null and glow.duration > 0 and glow.state != null and k.view_for(0).hand.any(func(c: Dictionary) -> bool:
			return int(c.id) == shown and c.get("yanhui",false)), "original 1644 hand effect runs a real 3.6.38 Spine track"): return false
	await create_timer(0.22).timeout
	if not ck(glow._layers.any(func(n: Node2D) -> bool: return n.visible and not n.idx.is_empty()), "1644 hand mark has rendered mesh data"): return false
	await photo("06-yanhui-hand-spine")
	if not ck(Replay.validate_replay(k.replay_record()).ok, "form-11 replay validates a sealed-card command"): return false
	await end_board()
	return true


func fentao() -> bool:
	for action in ["retain_chain","more_fire"]:
		if not ck(fixture(1) and advance(0,"play") and use_card("zhuge",0,0), "equip a legal discard material"): return false
		if not ck(link_and_burn() and decision().get("stage") == "fen_choice", "1645 offered when another chained character takes fire"): return false
		await begin()
		var d := decision()
		var hp: int = k.view_for(0).players[0].hp
		if not ck(b("ShiZhouAct_more_fire").text == "此次传导中伤害+1" and b("ShiZhouAct_retain_chain").text == "弃置%d张牌并维持连环状态" % d.amount,
				"native 1645 branch copy and rounding"): return false
		if action == "retain_chain":
			var gear: int = k.view_for(0).players[0].weapon.id
			await press(b("ShiZhouAct_retain_chain"))
			await press(table._layout_seats[0].equipment.get_node("Weapon"))
			if not ck(sends == 0 and gear in table._zhou.paid and b("ConfirmAction").disabled == (int(d.amount) > 1),
					"discard uses the actual equipment row without discarding on selection"): return false
			await press(b("FenTaoBack"))
			if not ck(sends == 0 and b("ShiZhouAct_retain_chain") != null and k.view_for(0).players[0].weapon.id == gear,
					"1645 second-branch cancel refunds local selection before any commit"): return false
			await press(b("ShiZhouAct_retain_chain"))
			await press(table._layout_seats[0].equipment.get_node("Weapon"))
			for c: Dictionary in k.view_for(0).hand:
				if table._zhou.paid.size() >= int(d.amount): break
				await press(hand(int(c.id)))
			if not ck(not b("ConfirmAction").disabled and sends == 0, "payment requires the exact combined count"): return false
			await photo("07-fentao-exact-discard")
			await press(b("ConfirmAction"))
			await settle(13)
			game._timer.stop()
			if not ck(sends == 1 and accepted and k._discard.has(gear) and k.view_for(0).players[0].linked and k.view_for(0).players[0].hp == hp - 1
					and k.audit_zones().is_empty(), "paid fire resolution deducts one HP and re-enters the chain"): return false
		else:
			await press(b("ShiZhouAct_more_fire"))
			game._timer.stop()
			if not ck(sends == 1 and accepted and not k.view_for(0).players[0].linked and k.view_for(0).players[0].hp == hp - 2
					and k.audit_zones().is_empty(), "first branch increases current fire without a payment"): return false
		await create_timer(0.18).timeout
		if not ck(await voice(1645), "1645 original voice has nonzero output"): return false
		await end_board()
	return true


func link_and_burn() -> bool:
	var chain := face(0,"tiesuo")
	for o: Dictionary in decision().options:
		if int(o.card) == int(chain.id) and o.action == "use" and o.get("targets", []).has(0) and o.targets.has(2):
			if not apply(o): return false
			break
	if not advance(0,"play") or not k.view_for(0).players[0].linked or not use_card("huogong",0,0): return false
	if not advance(0, "fire_show"): return false
	var shown := face(0,"shan")
	if shown.is_empty(): return false
	for o: Dictionary in decision().options:
		if int(o.card) == int(shown.id):
			if not apply(o): return false
			break
	if not advance(0, "fire_pay"): return false
	for o: Dictionary in decision().options:
		if int(o.card) >= 0: return apply(o)
	return false
