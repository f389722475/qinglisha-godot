extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Keep the natural-rules receipt independent from the optional live Windows viewport.
const Adviser := preload("res://rules/pc_native_zhi_counsel.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const Dialog := preload("res://presentation/original_pc/table/zhinang_dialog.gd")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Prefs := preload("res://application/client_preferences.gd")
const AI := preload("res://rules/identity_ai.gd")
const WEI_ID := 845
const SIEGE_ID := 848
const MARK_KEY := "pc_weipo_badges"
const SUIT_KEY := "pc_moushi_suit"
var heard: WeiAudio
var legacy_file := ""


class WeiAudio extends Audio:
	var declarations := 0
	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		super._play(player, stream)
		if player == voice and stream is AudioStreamMP3 and voice.playing and stream.get_length() > 0.0 \
				and stream.resource_path.get_file() in ["SKILL_845_547_1.mp3", "SKILL_845_547_2.mp3"]:
			declarations += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--legacy="): legacy_file = arg.trim_prefix("--legacy=")
	if not check("--isolated-prefs" in args, "isolated profile"):
		quit(2)
		return
	var ok := false
	if capture.is_empty():
		ok = legacy_rules() and declaration_rules() and damage_rules() and chen_gifts()
	else:
		if not check(capture.is_absolute_path() and DisplayServer.get_name() == "Windows"
				and root.size == Vector2i(1334, 750), "real 1334x750 Windows viewport"):
			quit(2)
			return
		DirAccess.make_dir_recursive_absolute(capture)
		Prefs.live().set_audio_enabled("voice", true)
		Prefs.live().choose_audio_level("voice", 100)
		Prefs.live().link_skin_voices(false)
		ok = await declaration_window()
		if is_instance_valid(host):
			if is_instance_valid(heard): heard.stop_battle()
			await end_table()
		if ok: ok = await payment_window()
		if is_instance_valid(host): await end_table()
		if ok: ok = await damage_window()
		if is_instance_valid(host): await end_table()
	var mode := "RULES" if capture.is_empty() else "WINDOW"
	print("PC_XUN_CHEN_092_%s_%s" % [mode, "PASS" if ok and failures == 0 else "FAIL"])
	quit(int(not ok or failures > 0))


func xun_round(source: int) -> bool:
	var ids := [3, 5, 9, 10, 14, 19, 25, 26]
	ids[source] = 547
	var heroes: Array = ids.map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 120:
		var kind := "sha" if i in [0, 4, 28] else "shan"
		if source == 1 and i == 2: kind = "qinggang"
		if i == 60: kind = "wuzhong"
		deck.append(["heart", i % 13 + 1, kind])
	k = K.new()
	return check(k.start_military_hero_batch(196, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1),
		"natural Military-8 opening with Xun Chen in seat %d" % source)


func receipt_count() -> int:
	return k.replay_record().commands.size()


func strict() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"strict independent replay and physical card conservation")


func legacy_rules() -> bool:
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(legacy_file))
	return check(row is Dictionary and row.get("form_rules") == "native-military-forms-31"
		and row.get("commands", []).size() == 9 and REPLAY.validate_replay(row, true).ok,
		"original immutable forms31 replay preserves the historical two-stage route")


func cast_spec() -> Dictionary:
	return decision().get("pc_target_play", {}).get(Adviser.WEI, {})


func pay_spec(source: int) -> Dictionary:
	return decision().get("pc_material_play", {}).get("zhi_weipo_redeem:%d" % source, {})


func declaration_rules() -> bool:
	if not (xun_round(0) and reach(0, "play")): return false
	var d := decision()
	var spec := cast_spec()
	var before := k.fingerprint()
	var wire := Adviser.weipo_declare_id(1, SIEGE_ID, 0)
	if not check(spec.get("min") == 1 and spec.get("max") == 1 and 0 in spec.get("seats", [])
			and spec.get("names", []).size() > 1 and int(spec.names.back().spell) == SIEGE_ID
			and k.view_for(1).decision.is_empty(),
			"private portrait draft may select self; 848 is appended to the name list"): return false
	if not check(k.submit(1, d.request_id, d.revision, wire).get("reason") == "wrong_actor"
			and k.submit(0, d.request_id, int(d.revision) - 1, wire).get("reason") == "stale_request"
			and not submit(Draft.option_id([1])).ok and not submit(Adviser.weipo_declare_id(8, SIEGE_ID, 0)).ok
			and not submit(Adviser.weipo_declare_id(1, SIEGE_ID, 99)).ok and k.fingerprint() == before,
			"only final authorized target plus card name reaches the rule"): return false
	var n := receipt_count()
	if not check(submit(wire).ok and receipt_count() == n + 1 and cast_spec().is_empty()
			and k.view_for(1).players[1].get(MARK_KEY, []).size() == 1
			and k.view_for(2).players[1].get(MARK_KEY, []).is_empty(),
			"one atomic declaration creates a recipient sign and consumes once"): return false
	if not reach(1, "play"): return false
	var pay := pay_spec(0)
	n = receipt_count()
	var args := Adviser.weipo_pay_id(0, 4)
	if not check(4 in pay.get("cards", []) and not 5 in pay.get("cards", [])
			and not submit(Adviser.weipo_pay_id(7, 4)).ok and not submit(Adviser.weipo_pay_id(0, 5)).ok
			and n == receipt_count() and not pay_spec(0).is_empty(), "only that source and a legal actual Sha can be paid"): return false
	return check(submit(args).ok and k.view_for(1).players[1].get(MARK_KEY, []).is_empty()
			and k.view_for(1).hand.any(func(card: Dictionary) -> bool: return card.type == Adviser.Stock.SIEGE)
			and 4 in k._discard and n + 1 == receipt_count(),
			"pay exactly one physical Sha and obtain the named stock card") and strict()


func damage_rules() -> bool:
	if not (xun_round(0) and reach(1, "play")): return false
	if not check(not k.view_for(0).players[0].has(SUIT_KEY), "no invented suit before the first hit"): return false
	var hp := int(k.view_for(0).players[0].hp)
	if not (play("use", 4, 0) and reach(1, "play")): return false
	if not check(int(k.view_for(0).players[0].hp) == hp - 1
			and k.view_for(1).players[0].get(SUIT_KEY) == "heart",
			"first real heart-Sha damage projects an avatar suit sign, not a hand tag"): return false
	if not (reach(7, "play") and play("use", 28, 0) and reach(7, "play")): return false
	return check(int(k.view_for(0).players[0].hp) == hp - 1
		and k.view_for(0).players[0].get(SUIT_KEY) == "heart",
		"matching suit hit is prevented without replacing the sign") and strict()


func chen_gifts() -> bool:
	if not (xun_round(0) and reach(0, "play") and submit(Adviser.weipo_declare_id(1, SIEGE_ID, 0)).ok
			and reach(1, "play") and submit(Adviser.weipo_pay_id(0, 4)).ok): return false
	var siege: Array = k.view_for(1).hand.filter(func(card: Dictionary) -> bool: return card.type == Adviser.Stock.SIEGE)
	if not check(siege.size() == 1, "real previously gained Siege card starts Chen Shi"): return false
	if not (play("use", int(siege[0].id), 2) and reach(1, Adviser.ASK, "chen_gift")): return false
	if not chen_choice(1, "提高") or not play("b5_zhi_gift", 5): return false
	if not reach(2, Adviser.ASK, "chen_gift") or not chen_choice(2, "减少") or not play("b5_zhi_gift", 8): return false
	return check(5 in k._players[0].hand and 8 in k._players[0].hand,
		"each donor gives exactly one real card to the ability owner") and strict()


func chen_choice(actor: int, verb: String) -> bool:
	var d := decision()
	var spec: Dictionary = d.get("pc_material_edit", {})
	return check(d.get("actor") == actor and d.get("pc_chenshi_gift", false)
		and spec.get("min") == 1 and spec.get("max") == 1 and spec.get("targets", []) == []
		and spec.get("hint") == "你可将1张牌给予荀谌，可能%s杀的数量" % verb
		and k.view_for(4).decision.is_empty(), "native donor-one-card prompt (" + verb + ") stays actor-private")


func skill(binding: String) -> Button:
	var buttons: Array = k.view_for(0).players[0].get("native_skill_buttons", [])
	for i in buttons.size():
		var b: Dictionary = buttons[i]
		if String(b.get("ui_key", b.key)) == binding and int(b.spell) == WEI_ID:
			return table._standard_skills[i]
	return null


func chooser() -> Dialog:
	return table.find_child("WeipoCounsel", true, false) as Dialog


func deadline() -> int:
	return int(host.current_view().get("decision_clock", {}).get("deadline_ms", -1))


func key_escape() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key, true)
	for _i in 4: await process_frame


func declaration_window() -> bool:
	if not (xun_round(0) and reach(0, "play")): return false
	await begin_table()
	heard = WeiAudio.new()
	heard.voice = AudioStreamPlayer.new()
	heard.music = AudioStreamPlayer.new()
	heard.add_child(heard.voice)
	heard.add_child(heard.music)
	host.add_child(heard)
	host.presentation_events.connect(func(events: Array[Dictionary], view: Dictionary) -> void:
		heard.present(events, view, "", true))
	var start_d := decision()
	var n := receipt_count()
	var cutoff := deadline()
	var faces: Array = table._layout_seats
	if not await click(skill(Adviser.WEI)): return false
	var end := button("Action_end")
	if not check(button("ConfirmAction").disabled and (end == null or not end.visible) and sends == 0
			and table._prompt.text.contains("令1名角色弃置"), "touch skill shows native portrait-only draft"): return false
	if not (await click(faces[0].face_hit) and await click(faces[0].face_hit)):
		return false
	if not check(button("ConfirmAction").disabled, "same portrait toggles out without a command"): return false
	if not (await click(faces[1].face_hit) and not button("ConfirmAction").disabled): return false
	await take_photo("01-weipo-portrait")
	if not await click(button("ConfirmAction")): return false
	var dlg := chooser()
	if not check(dlg != null and dlg.visible and dlg._title.texture.resource_path.ends_with("/game_skill_tittle_845.png")
			and dlg._hint.visible and dlg._hint.text == start_d.pc_target_play[Adviser.WEI].chooser_hint
			and not table._prompt.visible
			and not dlg._clock.visible and cutoff == deadline() and decision().request_id == start_d.request_id
			and receipt_count() == n and sends == 0 and heard.declarations == 0,
			"QiCe pane owns the visible original hint; same underlying timer, no duplicate tip or provisional voice"): return false
	var stock := dlg.find_child("ZhiNangCard_848_0", true, false) as Tile
	if not check(stock != null and dlg._cards.back() == stock, "full-size 848 card face is last"): return false
	if not check(counsel_well_insets(dlg), "visible card faces share the original 10px well margins on all sides"):
		return false
	await take_photo("02-weipo-name-picker")
	if not (await click(hand(0)) and await click(faces[1].face_hit)): return false
	if not check(dlg.visible and sends == 0 and n == receipt_count(), "modal intercepts real hand and portrait clicks"): return false
	await key_escape()
	if not check(not dlg.visible and sends == 0 and n == receipt_count() and heard.declarations == 0
			and button("Action_end") != null and button("Action_end").visible and cutoff == deadline(),
			"Escape exits whole draft, restores normal actions and does not reset timer"): return false
	await take_photo("03-weipo-escape-restores")
	if not (await click(skill(Adviser.WEI)) and await click(faces[0].face_hit)
			and await click(button("ConfirmAction")) and await click(dlg.find_child("ZhiNangCard_848_0", true, false) as Control)): return false
	var marks = table._layout_seats[0].divine_marks
	if not check(not dlg.visible and accepted and sends == 1 and n + 1 == receipt_count() and heard.declarations == 1
			and marks.visible and "危迫 兵临城下" in marks._values,
			"one confirmed name stores the self sign and plays one actual original MP3"): return false
	await take_photo("04-weipo-self-sign")
	return strict()


func counsel_well_insets(dlg: Dialog) -> bool:
	var g := Dialog.GAP
	var span := Vector2(dlg._cards.size() * (Tile.FACE.x + g) + g, Tile.FACE.y + 2.0 * g)
	if not dlg._well.size.is_equal_approx(span):
		return false
	for i in dlg._cards.size():
		var tile := dlg._cards[i]
		var edge := Vector2(g + i * (Tile.FACE.x + g), g)
		if tile.get_parent() != dlg._well or not tile.position.is_equal_approx(edge) or not tile.size.is_equal_approx(Tile.FACE):
			return false
	return true


func payment_window() -> bool:
	if not (xun_round(1) and reach(1, "play")
			and submit(Adviser.weipo_declare_id(0, SIEGE_ID, 0)).ok and reach(0, "play")): return false
	await begin_table()
	const BIND := "zhi_weipo_redeem:1"
	var n := receipt_count()
	if not await click(skill(BIND)): return false
	if not check(table._prompt.text.contains("兵临城下") and button("ConfirmAction").disabled and sends == 0,
			"source-bound button goes straight to a one-Sha material draft"): return false
	if not await click(hand(1)): return false
	if not check(button("ConfirmAction").disabled, "a non-Sha is not an eligible payment"): return false
	if not await click(hand(0)): return false
	if not check(not button("ConfirmAction").disabled and sends == 0, "real Sha arms pay without sending"): return false
	await take_photo("05-weipo-pay")
	await key_escape()
	if not check(sends == 0 and n == receipt_count() and skill(BIND) != null, "cancel does not discard or remove attached button"): return false
	if not (await click(skill(BIND)) and await click(hand(0)) and await click(button("ConfirmAction"))): return false
	if not check(sends == 1 and accepted and n + 1 == receipt_count() and skill(BIND) == null
			and k.view_for(0).hand.any(func(card: Dictionary) -> bool: return card.type == Adviser.Stock.SIEGE),
			"one real confirm spends only its source and updates hand and rail"): return false
	await take_photo("06-weipo-paid-clears")
	return strict() and await chen_window()


func chen_window() -> bool:
	var cards: Array = k.view_for(0).hand.filter(func(card: Dictionary) -> bool: return card.type == Adviser.Stock.SIEGE)
	if not (cards.size() == 1 and play("use", 2) and reach(0, "play")
			and play("use", int(cards[0].id), 7) and reach(0, Adviser.ASK, "chen_gift")
			and chen_choice(0, "提高")): return false
	await publish()
	var confirm := button("ConfirmAction")
	var gear := table._layout_seats[0].equipment.get_node_or_null("Weapon") as Button
	if not check(confirm != null and confirm.disabled and gear != null and not gear.disabled
			and table._selected_act_tip != null and table._selected_act_tip.visible,
			"actual Chen Shi reply has original owner hint and an enabled equipment slot"): return false
	if not await click(gear): return false
	if not check(not button("ConfirmAction").disabled and sends == 1, "click real equipped weapon without submitting"):
		return false
	await take_photo("08-chenshi-equipment-gift")
	if not await click(button("ConfirmAction")): return false
	return check(sends == 2 and accepted and k._players[0].weapon == -1 and 2 in k._players[1].hand,
		"ordinary confirm transfers exactly the equipped physical card") and strict()


func damage_window() -> bool:
	if not (xun_round(0) and reach(1, "play") and play("use", 4, 0) and reach(1, "play")): return false
	await begin_table()
	var status = table._layout_seats[0].divine_marks
	var heart := status.get_node_or_null("MoushiSuit0") as TextureRect
	if not check(status.is_visible_in_tree() and "谋识 " in status._values and heart != null
			and heart.is_visible_in_tree() and heart.texture.resource_path.ends_with("/cflag0.png"),
			"real post-damage portrait uses original cflag0, not a hand highlight"): return false
	await take_photo("07-moushi-portrait-suit")
	return strict()
