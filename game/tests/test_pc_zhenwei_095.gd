extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Native-model tests using an initialized Military-8 match, not injected skills or public faces.
const Bonds := preload("res://rules/pc_native_mougong_commitment_rules.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Prefs := preload("res://application/client_preferences.gd")
const REVEAL := "PCZhenWeiDiscardReveal"
const EFFECTS := "PCZhenWeiEffects"
var _legacy := ""

class ObservedVoice extends Audio:
	var lines := 0
	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		super._play(player, stream)
		if player == voice and stream is AudioStreamMP3 and voice.playing and stream.get_length() > 0.0 \
				and stream.resource_path.get_file() in ["SKILL_1540_880_1.mp3", "SKILL_1540_880_2.mp3"]:
			lines += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--legacy="): _legacy = arg.trim_prefix("--legacy=")
	if not check("--isolated-prefs" in args, "isolated preferences"):
		quit(2)
		return
	var ok := false
	if capture.is_empty():
		ok = legacy() and atomic_discard_and_effect() and count_branches()
	else:
		if not check(capture.is_absolute_path() and DisplayServer.get_name() == "Windows"
				and root.size == Vector2i(1334, 750), "actual 1334x750 Windows viewport"):
			quit(2)
			return
		DirAccess.make_dir_recursive_absolute(capture)
		Prefs.live().set_audio_enabled("voice", true)
		Prefs.live().choose_audio_level("voice", 100)
		Prefs.live().link_skin_voices(false)
		ok = await native_window(false)
		if is_instance_valid(host): await end_table()
		if ok: ok = await native_window(true)
		if is_instance_valid(host): await end_table()
		if ok: ok = await no_effect_window()
		if is_instance_valid(host): await end_table()
	print("PC_ZHENWEI_095_%s_%s" % ["RULES" if capture.is_empty() else "WINDOW",
		"PASS" if ok and failures == 0 else "FAIL"])
	quit(int(not ok or failures > 0))


func boot() -> bool:
	var heroes := [880,3,9,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 120:
		deck.append(["heart" if i % 2 == 0 else "spade", i % 13 + 1, "shan"])
	k = K.new()
	return check(k.start_military_hero_batch(981, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT),"heroes": heroes,"deck": deck}, H.REVISION_B5_V1),
		"natural local Military-8 with native hero 880") and reach(0, "play")


func legacy() -> bool:
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(_legacy))
	return check(row is Dictionary and row.get("form_rules") == "native-military-forms-32"
		and row.get("commands", []).size() == 10 and REPLAY.validate_replay(row, true).ok,
		"unchanged historical forms32 trace retains per-item commands")


func strict() -> bool:
	var serialized: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(serialized is Dictionary and k.audit_zones().is_empty()
		and REPLAY.validate_replay(serialized, true).ok, "strict independent JSON replay and physical card conservation")


func seq() -> int:
	return k.replay_record().commands.size()


func seal(ids: Array[int]) -> bool:
	return check(submit(EDIT.option_id(ids, -1)).ok, "one atomic sealed material receipt " + str(ids))


func effect(ids: Array) -> String:
	return "pc_zhenwei_effects:" + ",".join(ids)


func show_cards(viewer: int) -> Dictionary:
	return k.view_for(viewer).get("pc_zhenwei_show", {})


func show_ids(viewer: int, row: int) -> Array:
	var data := show_cards(viewer)
	return [] if data.is_empty() else data.rows[row].cards.map(func(card: Dictionary) -> int: return int(card.id))


func aim() -> bool:
	var d := decision()
	var draft: Dictionary = d.get("pc_target_play", {}).get(Bonds.ZW, {})
	if not check(draft.get("min") == 1 and draft.get("max") == 1 and 1 in draft.get("seats", [])
			and 0 not in draft.get("seats", [])
			and k.view_for(1).decision.is_empty(), "private native one-portrait skill draft"): return false
	var old := offer(Bonds.PLAY, -1, 1)
	if not check(not old.is_empty() and not submit(old.id).ok and decision().request_id == d.request_id,
			"modern window rejects the old raw per-seat button token"):
		return false
	return check(submit(Draft.option_id([1])).ok and decision().get("stage") == "zw_seal",
		"one confirmed portrait enters private material selection")


func atomic_discard_and_effect() -> bool:
	if not (boot() and aim()): return false
	var spec: Dictionary = decision().get("pc_material_edit", {})
	var n := seq()
	if not check(decision().get("pc_zhenwei_seal", false) and spec.get("min") == 1
			and 0 in spec.get("cards", []) and 4 not in spec.get("cards", [])
			and not submit(EDIT.option_id([0,0], -1)).ok and not submit(EDIT.option_id([4], -1)).ok
			and k.view_for(1).decision.is_empty() and show_cards(0).is_empty()
			and show_cards(2).is_empty() and seq() == n,
			"private draft offers only owned cards and rejects duplicate/foreign cost"): return false
	if not seal([1,0]): return false
	if not check(seq() == n + 1 and k.waiting_seat() == 1 and 1 in k._players[0].hand and 0 in k._players[0].hand
			and show_cards(0).is_empty() and show_cards(2).is_empty()
			and k.view_for(0).get("pc_zhenwei_wait", false) and k.view_for(0).decision.is_empty(),
			"first receipt seals chosen IDs without disclosing or physically discarding"): return false
	if not seal([4,5]): return false
	if not check([0,1,4,5].all(func(id: int) -> bool: return id in k._discard)
			and show_ids(0,0) == [4,5] and show_ids(0,1) == [0,1]
			and decision().get("pc_zhenwei_effects", {}).get("max") == 2
			and not k.view_for(0).get("pc_zhenwei_wait", false) and k.view_for(1).decision.is_empty(),
			"after both commits comparison is target-first and built only from actual discards"): return false
	var d := decision()
	n = seq()
	if not check(not submit(effect([])).ok and not submit(effect([2,2])).ok and not submit(effect([3])).ok
			and not k.submit(1,d.request_id,d.revision,effect([2])).ok
			and not k.submit(0,d.request_id,int(d.revision)-1,effect([2])).ok and seq() == n,
			"empty, duplicate, unoffered, stale and wrong-seat effect receipts cannot mutate"): return false
	var before: int = k._players[0].hand.size()
	var hp := int(k._players[1].hp)
	var e := k._events.size()
	if not check(submit(effect([2,1])).ok and seq() == n + 1 and k._players[0].hand.size() == before + 3
			and int(k._players[1].hp) == hp - 1 and k._players[0].get("b35_zw_last") == "damage",
			"one ordered commit draws then deals damage; last effect goes to HeYuan"): return false
	var events := k._events.slice(e)
	var draw := events.find_custom(func(item: Dictionary) -> bool: return item.kind == "draw" and int(item.actor) == 0)
	var damage := events.find_custom(func(item: Dictionary) -> bool: return item.kind == "damage" and int(item.target) == 1)
	return check(draw >= 0 and damage > draw, "public effects run in the order selected") and strict()


func count_branches() -> bool:
	if not (boot() and aim() and seal([0,2]) and seal([4,5])): return false
	if not check(decision().get("pc_zhenwei_effects", {}).get("max") == 1 and not submit(effect([1,2])).ok
			and submit(effect([2])).ok, "equal card count but fewer distinct suits buys exactly one effect"): return false
	if not strict(): return false
	if not (boot() and aim() and seal([0]) and seal([4,5])): return false
	return check(not decision().has("pc_zhenwei_effects") and show_ids(0,0).size() == 2 and show_ids(0,1).size() == 1,
		"losing both comparisons still exposes actual public discards without inventing an effect stage") and strict()


func native_skill() -> Control:
	var buttons: Array = k.view_for(0).players[0].get("native_skill_buttons", [])
	for i in buttons.size():
		if int(buttons[i].spell) == 1540:
			return table._standard_skills[i]
	return null


func node_by_name(key: String) -> Control:
	return table.find_child(key, true, false) as Control


func deadline() -> int:
	return int(host.current_view().get("decision_clock", {}).get("deadline_ms", -1))


func live_visible(key: String) -> bool:
	var control := node_by_name(key)
	return control != null and control.is_visible_in_tree()


func native_window(single: bool) -> bool:
	if not boot(): return false
	await begin_table()
	var audio := ObservedVoice.new()
	audio.voice = AudioStreamPlayer.new()
	audio.music = AudioStreamPlayer.new()
	audio.add_child(audio.voice)
	audio.add_child(audio.music)
	host.add_child(audio)
	host.presentation_events.connect(func(events: Array[Dictionary], view: Dictionary) -> void:
		audio.present(events, view, "", true))
	var n := seq()
	if not (await click(native_skill()) and await click(table._layout_seats[1].face_hit)): return false
	if not check(sends == 0 and seq() == n and audio.lines == 0 and not button("ConfirmAction").disabled,
			"avatar tap is an uncommitted draft"): return false
	await take_photo("01-zhenwei-target" + ("-single" if single else ""))
	if not await click(button("ConfirmAction")): return false
	if not check(sends == 1 and decision().get("stage") == "zw_seal"
			and button("ConfirmAction").disabled and audio.lines == 1,
			"only the cast plays one original 1540 MP3; empty material draft is unconfirmed"): return false
	var second := 2 if single else 1
	if not (await click(hand(0)) and await click(hand(second)) and await click(hand(0))): return false
	if not check(not hand(0).selected and hand(second).selected and sends == 1
			and k._discard.is_empty(), "hand toggles do not commit one item at a time"): return false
	if not await click(hand(0)): return false
	await take_photo("02-zhenwei-sealed-cost" + ("-single" if single else ""))
	if not await click(button("ConfirmAction")): return false
	if not check(sends == 2 and accepted and k.waiting_seat() == 1 and not live_visible(REVEAL)
			and table._prompt.text.contains("请等待其他玩家选择弃置的牌") and 0 in k._players[0].hand,
			"own grouped receipt waits without publishing or removing a selected face"): return false
	if not seal([4,5]): return false
	await publish()
	var cutoff := deadline()
	var request := int(decision().request_id)
	if not check(live_visible(REVEAL) and not live_visible(EFFECTS)
			and live_visible("ZhenWeiTargetRow") and live_visible("ZhenWeiOwnRow") and sends == 2,
			"two public comparison rows are visible before effects, no extra user reply"): return false
	await take_photo("03-zhenwei-public-comparison" + ("-single" if single else ""))
	var stop := Time.get_ticks_msec() + 7500
	while not live_visible(EFFECTS) and Time.get_ticks_msec() < stop:
		await process_frame
	if not check(not live_visible(REVEAL) and live_visible(EFFECTS) and button("ZhenWeiConfirm").disabled
			and cutoff == deadline() and request == int(decision().request_id) and sends == 2,
			"read-only comparison closes by presentation; effect window uses the same request/deadline"): return false
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc, true)
	await process_frame
	if not check(live_visible(EFFECTS) and sends == 2 and request == int(decision().request_id),
			"mandatory effect confirmation cannot be skipped by Escape"): return false
	if not (await click(node_by_name("ZhenWeiEffect_2")) and await click(node_by_name("ZhenWeiEffect_2"))): return false
	if not check(button("ZhenWeiConfirm").disabled and sends == 2, "tapping a selected effect again only clears the draft"):
		return false
	if not (await click(node_by_name("ZhenWeiEffect_2")) and await click(node_by_name("ZhenWeiEffect_1"))): return false
	if not check(not button("ZhenWeiConfirm").disabled and sends == 2, "select effects without settling them"): return false
	await take_photo("04-zhenwei-ordered-effects" + ("-single" if single else ""))
	n = seq()
	if not await click(button("ZhenWeiConfirm")): return false
	var ok := check(sends == 3 and accepted and not live_visible(EFFECTS) and seq() == n + 1 and audio.lines == 1
		and k.replay_record().commands.back().option == effect([1] if single else [2,1]),
		"one real confirmation; a full selection replaces the oldest effect") and strict()
	audio.stop_battle()
	return ok


func no_effect_window() -> bool:
	if not (boot() and aim() and seal([0])): return false
	await begin_table()
	if not seal([4,5]): return false
	await publish()
	var n := seq()
	if not check(live_visible(REVEAL) and not live_visible(EFFECTS) and decision().get("kind") == "play",
			"result showing no extra effect also displays the two public discard rows"): return false
	await take_photo("05-zhenwei-no-effect-comparison")
	var stop := Time.get_ticks_msec() + 7500
	while live_visible(REVEAL) and Time.get_ticks_msec() < stop:
		await process_frame
	return check(not live_visible(REVEAL) and not live_visible(EFFECTS) and sends == 0 and seq() == n,
		"read-only no-effect result self-dismisses without changing the current play receipt") and strict()
