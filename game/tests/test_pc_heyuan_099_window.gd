extends "res://tests/test_pc_zhenwei_095.gd"
## Real Military-8 path through prior damage, Zhenwei and end phase; genuine mouse input.

class HeyuanVoice extends Audio:
	var lines := 0
	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		super._play(player, stream)
		if player == voice and stream is AudioStreamMP3 and voice.playing and stream.get_length() > 0.0 \
				and stream.resource_path.get_file() in ["SKILL_1541_880_1.mp3", "SKILL_1541_880_2.mp3"]:
			lines += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and capture.is_absolute_path() and DisplayServer.get_name() == "Windows"
		and root.size == Vector2i(1334, 750), "isolated Windows viewport at native 1334x750"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	Prefs.live().set_audio_enabled("voice", true)
	Prefs.live().choose_audio_level("voice", 100)
	Prefs.live().link_skin_voices(false)
	var ok := await pay_and_retarget()
	if is_instance_valid(host): await end_table()
	if ok: ok = await zero_and_confirm()
	if is_instance_valid(host): await end_table()
	if ok: ok = await cancel_draft()
	if is_instance_valid(host): await end_table()
	print("PC_HEYUAN_099_WINDOW_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func open_heyuan(free_cost: bool) -> bool:
	var heroes := [880,3,9,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 120:
		var kind: String = {0:"qinggang",1:"juedou"}.get(i, "shan")
		deck.append(["heart" if i % 2 == 0 else "spade", i % 13 + 1, kind])
	k = K.new()
	if not check(k.start_military_hero_batch(981, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT),"heroes": heroes,"deck": deck}, H.REVISION_B5_V1), "natural Military-8 with 880, weapon and Duel"):
		return false
	if not (reach(0, "play") and play("use",0,0) and play("use",1,2) and reach(0,"play") and aim()): return false
	if not (play("pass") if free_cost else seal([2,3])): return false
	if not (play("pass") and submit(effect([1,2])).ok and reach(0,Bonds.ASK,"hy_joint")): return false
	var d := decision()
	var edit: Dictionary = d.get("pc_material_edit", {})
	var cost := 0 if free_cost else 2
	return check(d.get("pc_heyuan_edit", false) and edit.get("min") == cost and edit.get("max") == cost
		and 1 in edit.get("targets", []) and 2 in edit.targets and 3 not in edit.targets and k.view_for(1).decision.is_empty(),
		"earned draw branch; both wounded seats are legal, healthy seat and other view are not")


func observe_heyuan() -> HeyuanVoice:
	var audio := HeyuanVoice.new()
	audio.voice = AudioStreamPlayer.new()
	audio.music = AudioStreamPlayer.new()
	audio.add_child(audio.voice)
	audio.add_child(audio.music)
	host.add_child(audio)
	host.presentation_events.connect(func(events: Array[Dictionary], view: Dictionary) -> void:
		audio.present(events, view, "", true))
	return audio


func pay_and_retarget() -> bool:
	if not open_heyuan(false): return false
	await begin_table()
	var audio := observe_heyuan()
	var n := seq()
	var req := int(decision().request_id)
	var cutoff := deadline()
	var chosen := int(k._players[0].hand[0])
	var prior_discard := k._discard.duplicate()
	var arms := table._layout_seats[0].equipment.get_node_or_null(^"Weapon") as Control
	if not check(button("ConfirmAction") != null and button("ConfirmAction").disabled and cutoff > 0,
		"same-layer draft begins with disabled confirm and live room clock"): return false
	if not (await click(hand(chosen)) and await click(arms)): return false
	if not check(button("ConfirmAction").disabled and hand(chosen).selected and table._skill_input.picked == [chosen,0],
		"both a real hand card and real equipment are selected while target is still unset"): return false
	if not await click(table._layout_seats[1].face_hit): return false
	if not check(not button("ConfirmAction").disabled and table._skill_input.seat == 1,
		"legal wounded portrait enables confirmation after the two selections"): return false
	if not await click(table._layout_seats[2].face_hit): return false
	if not check(table._skill_input.seat == 2 and not button("ConfirmAction").disabled, "switch to another allowed portrait"): return false
	if not await click(hand(chosen)): return false
	if not check(button("ConfirmAction").disabled and table._skill_input.seat == 2, "reversing one payment keeps the portrait and disables confirm"):
		return false
	if not await click(hand(chosen)): return false
	if not check(button("ConfirmAction").disabled == false and req == int(decision().request_id) and cutoff == deadline()
		and n == seq() and sends == 0 and k._discard == prior_discard and audio.lines == 0,
		"all draft clicks are local: no payment, voice, extra receipt or time reset"): return false
	# The fixture boots straight into the ending phase. Let cached travel art clear
	# before recording the visible draft rather than freezing an in-flight weapon.
	await create_timer(1.0).timeout
	await take_photo("01-heyuan-weapon-and-hand")
	var before: int = k._players[2].hand.size()
	if not await click(button("ConfirmAction")): return false
	var receipt: Array[int] = [0, chosen]
	var ok := check(sends == 1 and accepted and seq() == n + 1 and k.replay_record().commands.back().option == EDIT.option_id(receipt,2)
		and k._players[2].hand.size() == before + 3 and k._players[0].get("b35_helpers") == [2]
		and 0 in k._discard and chosen in k._discard and audio.lines == 1,
		"one confirm pays both physical cards, grants the chosen partner three cards and plays 1541 once") and strict()
	audio.stop_battle()
	return ok


func zero_and_confirm() -> bool:
	if not open_heyuan(true): return false
	await begin_table()
	var n := seq()
	var chosen := int(k._players[0].hand[0])
	if not check(button("ConfirmAction").disabled and hand(chosen).disabled,
		"zero cost disables hand selection, not the explicit portrait requirement"): return false
	if not await click(table._layout_seats[1].face_hit): return false
	if not check(not button("ConfirmAction").disabled and n == seq() and sends == 0,
		"zero-cost portrait click alone does not resolve"): return false
	await take_photo("02-heyuan-zero-explicit-confirm")
	var prior := k._discard.duplicate()
	if not await click(button("ConfirmAction")): return false
	return check(sends == 1 and accepted and seq() == n + 1 and k.replay_record().commands.back().option == "pc_material_commit:1:"
		and k._discard == prior and k._players[0].get("b35_helpers") == [1], "zero cost still commits exactly once with no card movement") and strict()


func cancel_draft() -> bool:
	if not open_heyuan(false): return false
	await begin_table()
	var n := seq()
	var chosen := int(k._players[0].hand[0])
	if not (await click(table._layout_seats[1].face_hit) and await click(hand(chosen))): return false
	if not check(table._skill_input.seat == 1 and hand(chosen).selected and button("ConfirmAction").disabled and sends == 0,
		"portrait-first order also accepts a card locally; insufficient cost stays disabled"): return false
	await take_photo("03-heyuan-incomplete-draft")
	var prior := k._discard.duplicate()
	if not await click(button("SkillCancel")): return false
	return check(sends == 1 and accepted and seq() == n + 1 and not decision().get("pc_heyuan_edit", false)
		and k._discard == prior and k._players[0].get("b35_helpers", []).is_empty(), "cancel pays nothing and leaves the target unused") and strict()
