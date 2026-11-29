extends "res://tests/test_pc_cuifu_caiqiu.gd"
## Real military-8 seed 2 reaches both the discard and show variants of 1479.

const Magic := preload("res://presentation/original_pc/table/magic_basic_dialog.gd")
const SAMPLE_MATERIAL := 95 # spade 5 Qinglong, naturally drawn from the deck.
const NORMAL_SHA := "use:95:1:sha:sp_weizhuang_xiuge:xiu"


func _reach_xiuge(reveal: bool, legacy := false) -> K:
	var s := K.new()
	if legacy: s._military_form_revision = K.STUPA_JIEBIAN_FORM_RULES
	var heroes := [860, 9, 10, 5, 13, 7, 11, 16].map(func(id: int) -> String: return R.key(id))
	if not s.start_military_hero_batch(2, heroes[0], Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": heroes,
	}, R.REVISION_B5_V1): return null
	var d: Dictionary = s.view_for(0).decision
	if not s.submit(0, d.request_id, d.revision, "cx_dress:-1:-1:sp_weizhuang_xiuge:sp_xishang").ok: return null
	d = s.view_for(0).decision
	var edit: Array[int] = [109, 127, 5, 144, 62, 31, 44, 41]
	if not s.submit(0, d.request_id, d.revision, MaterialEdit.option_id(edit, -1) if reveal
			else "cx_done:-1:-1:sp_caiqiu:sp_caiqiu").ok: return null
	if not reveal:
		d = s.view_for(0).decision
		if not s.submit(0, d.request_id, d.revision, "use:95:0:qinglong:").ok: return null
	return s


func _mount_xiuge() -> Control:
	if not ck(kernel != null, "actual seed and legal play reach 绣阁"): return null
	submitted = 0
	table = Hud.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game = Session.new()
	root.add_child(game)
	game.local_pc_play_seconds = 60
	table.choice_requested.connect(submit)
	game.changed.connect(table.apply_view)
	game._begin_live(kernel, Army.EIGHT)
	await create_timer(0.7).timeout # Allow legitimate prefix equipment/deal cue to finish before art checks.
	var rail: Array = table._view.players[0].native_skill_buttons
	for i in rail.size():
		if rail[i].spell == 1479 and rail[i].enabled:
			return table._standard_skills[i]
	ck(false, "no authorised 1479 rail button")
	return null


func _material_button(reveal: bool) -> Control:
	if reveal:
		return table._row.get_node("Hand_95")
	return table._layout_seats[0].equipment.get_node("Weapon")


func _full_branch(reveal: bool, form: String) -> bool:
	kernel = _reach_xiuge(reveal)
	var rail := await _mount_xiuge()
	if rail == null: return false
	var before := kernel.fingerprint()
	var sha_before: int = kernel._sha_used
	var deadline: int = table._self_timebar.deadline_ms
	await click(rail)
	if not ck(table._skill_input.mode == "virtual_basic" and table._self_timebar.visible
			and table._flow.get_node("ConfirmAction").disabled
			and table._prompt.text.contains("展示" if reveal else "弃置")
			and table._row.has_node("Hand_95") == reveal and kernel.fingerprint() == before
			and submitted == 0, "rail opens native material stage with real equipped-zone tile or hand"):
		return false
	var material := _material_button(reveal)
	if not reveal: await shot("01-xiuge-equipped-material")
	await click(material)
	var panel: Magic = table._magic_basic
	if not ck(panel != null and panel.visible and panel._clock.visible and not table._self_timebar.visible
			and table._flow.get_child_count() == 0
			and panel._clock.deadline_ms == deadline and panel._buttons.size() == 6
			and panel._buttons.values().all(func(button: TextureButton) -> bool: return button.texture_normal != null and button.size == Vector2(146, 71))
			and panel._buttons["sha:fire"].position - panel._buttons["sha"].position == Vector2(170, 0)
			and panel._buttons["shan"].position - panel._buttons["sha"].position == Vector2(0, 82)
			and not panel._buttons["sha"].disabled and panel._buttons["shan"].disabled
			and not panel._buttons["sha:fire"].disabled and not panel._buttons["sha:thunder"].disabled
			and panel._buttons["tao"].disabled and panel._buttons["jiu"].disabled
			and kernel.fingerprint() == before and submitted == 0,
			"native six-art, indexed two-column selector; one original deadline and no game command"):
		return false
	await shot("05-xiuge-reveal-choice" if reveal else "02-xiuge-equipped-choice")
	await click(panel._buttons["shan"])
	if not ck(panel.visible and kernel.fingerprint() == before and submitted == 0, "disabled non-offered basic cannot run"): return false
	if not reveal:
		await click(panel._cancel)
		if not ck(not panel.visible and table._skill_input.mode.is_empty() and table._self_timebar.visible
				and table._self_timebar.deadline_ms == deadline and kernel.fingerprint() == before and submitted == 0,
				"Cancel returns to the same play decision and clock without paying"): return false
		await click(rail)
		await click(_material_button(false))
	await click(panel._buttons[form])
	var ghost = table._row.get_node_or_null("Hand_1073741820")
	if not ck(not panel.visible and table._skill_input.virtual_choice == form
			and ghost != null and ghost._layers.any(func(layer: Dictionary) -> bool: return layer.frame == &"card_texture_1")
			and not ghost._layers.any(func(layer: Dictionary) -> bool: return String(layer.frame).begins_with("pokercolor"))
			and table._self_timebar.deadline_ms == deadline
			and table._self_timebar.visible and table._flow.get_node("ConfirmAction").disabled
			and table._skill_input.can_target(1) and not table._skill_input.can_target(0)
			and (not reveal or table._row.get_node("Hand_95")._card_tip == "已褽装")
			and kernel.fingerprint() == before and submitted == 0,
			"choice creates only a local Sha face; correct portrait eligibility"): return false
	await click(table._layout_seats[1].face_hit)
	if not ck(not table._flow.get_node("ConfirmAction").disabled and kernel.fingerprint() == before and submitted == 0,
			"actual portrait selection still does not pay or submit"): return false
	await shot("06-xiuge-reveal-target" if reveal else "03-xiuge-equipped-target")
	await click(table._flow.get_node("ConfirmAction"))
	var cmds: Array = kernel.replay_record().commands
	var nature := form.trim_prefix("sha:")
	var option := NORMAL_SHA + ":" + nature
	if not ck(accepted and submitted == 1 and String(cmds.back().option) == option
			and not table._row.has_node("Hand_1073741820") and not panel.visible,
			"one original legal command after Confirm; no virtual id in replay"): return false
	var shown: bool = kernel._events.any(func(ev: Dictionary) -> bool:
		return ev.kind == "show_card" and ev.get("skill") == Rules.XIU and int(ev.get("shown", {}).get("id", -1)) == SAMPLE_MATERIAL)
	var voiced: bool = kernel._events.any(func(ev: Dictionary) -> bool:
		return ev.kind == "skill" and ev.get("skill") == Rules.XIU and int(ev.get("native_sound_time", -1)) == (5 if reveal else 1))
	var legacy := _reach_xiuge(reveal)
	var old_d: Dictionary = legacy.view_for(0).decision
	var correct_element: bool = kernel._events.any(func(ev: Dictionary) -> bool:
		return ev.kind == "use" and ev.get("skill_form") == Rules.XIU and ev.get("card") == "sha" and ev.get("nature") == nature)
	if not ck(legacy.submit(0, old_d.request_id, old_d.revision, option).ok
			and legacy._players == kernel._players and legacy._events == kernel._events
			and Replay.validate_replay(kernel.replay_record()).ok and voiced and shown == reveal
			and correct_element and kernel._sha_used == sha_before and int(kernel._players[0].b88_xiu_sha) == kernel._turn
			and (SAMPLE_MATERIAL in kernel._players[0].hand if reveal else int(kernel._players[0].weapon) == -1),
			"retain elemental subtype through discharge, one shared SHA bank, no ordinary quota, replay round-trip"): return false
	await _finish_window()
	return true


func _reach_other_rescue() -> K:
	# Seat 1 actually loses HP through five accepted 黄盖 苦肉 commands.
	var s := K.new()
	var lineup := [860,11,3,5,13,7,9,16].map(func(id: int) -> String: return R.key(id))
	var roles := Army.roles(Army.EIGHT)
	roles[0] = "zhong"
	roles[1] = "zhu"
	if not s.start_military_hero_batch(5, lineup[0], Army.EIGHT, {"roles":roles,"heroes":lineup}, R.REVISION_B5_V1): return null
	var steps := [
		[0, "cx_dress:-1:-1:sp_weizhuang_xiuge:sp_xishang"], [0, "cx_done:-1:-1:sp_caiqiu:sp_caiqiu"],
		[1, "pc_use_hero_skill:-1:1:kurou:kurou"], [1, "pc_use_hero_skill:-1:1:kurou:kurou"],
		[1, "pc_use_hero_skill:-1:1:kurou:kurou"], [1, "pc_use_hero_skill:-1:1:kurou:kurou"],
		[1, "pc_use_hero_skill:-1:1:kurou:kurou"], [1, "pass:-1:-1::"], [4, "pass:-1:-1::"], [6, "pass:-1:-1::"],
	]
	for step: Array in steps:
		var d := s.view_for(step[0]).get("decision", {}) as Dictionary
		if d.is_empty() or not s.submit(step[0], d.request_id, d.revision, step[1]).ok: return null
	return s


func _other_rescue() -> bool:
	kernel = _reach_other_rescue()
	var rail := await _mount_xiuge()
	if rail == null: return false
	var before := kernel.fingerprint()
	var d: Dictionary = kernel.view_for(0).decision
	var deadline: int = table._self_timebar.deadline_ms
	var material = table._row.get_node("Hand_69")
	if not ck(d.kind == "rescue" and d.target == 1 and int(kernel._players[1].hp) == 0 and material.disabled,
			"different dying seat; equipment cannot be cast by ordinary response UI"): return false
	await click(rail)
	await click(material)
	var panel: Magic = table._magic_basic
	if not ck(panel != null and panel.visible and panel._clock.visible and deadline > 0 and panel._clock.deadline_ms == deadline and not table._self_timebar.visible
			and not table._prompt.visible and not table._detail.visible
			and not panel._buttons["tao"].disabled and panel._buttons["jiu"].disabled and table._flow.get_child_count() == 0
			and material._card_tip == "已褽装" and submitted == 0 and before == kernel.fingerprint(),
			"other rescue opens the shared modal, only Peach lights, untouched decision"): return false
	await shot("07-xiuge-other-rescue-choice")
	await click(panel._buttons["tao"])
	if not ck(not panel.visible and table._self_timebar.deadline_ms == deadline and not table._flow.get_node("ConfirmAction").disabled
			and not table._skill_input.can_target(1) and before == kernel.fingerprint() and submitted == 0,
			"rescue has a fixed dying character; no separate portrait step"): return false
	await shot("08-xiuge-other-rescue-draft")
	await click(table._flow.get_node("ConfirmAction"))
	var effect: bool = kernel._events.any(func(e: Dictionary) -> bool:
		return (e.kind == "respond" and e.get("skill_form") == Rules.XIU and e.get("card") == "tao" and e.get("target") == 1))
	if not ck(accepted and submitted == 1 and effect and int(kernel._players[1].hp) == 1
			and kernel.replay_record().commands.back().option == "respond:69:-1:tao:sp_weizhuang_xiuge"
			and Replay.validate_replay(kernel.replay_record()).ok, "one virtual Peach visibly saved the other character"):
		return false
	await _finish_window()
	return true


func _legacy_no_element() -> bool:
	var s := _reach_xiuge(false, true)
	var d: Dictionary = s.view_for(0).decision
	var old := s.replay_record()
	return ck(old.form_rules == K.STUPA_JIEBIAN_FORM_RULES and Replay.validate_replay(old).ok
		and old.hash == "8647fb471b9cb15b8dedc0132b0512dee5f8d5cb80376fefce0a794c0f90686d"
		and not d.options.any(func(op: Dictionary) -> bool: return op.skill == Rules.XIU and not op.get("nature", "").is_empty())
		and not s.submit(0, d.request_id, d.revision, NORMAL_SHA + ":fire").ok
		and s.submit(0, d.request_id, d.revision, NORMAL_SHA).ok
		and s.fingerprint() == "7cd28911f95a23fbe21398eae8eb50364d52aa10fa2c69e88f4f5ad7a351e692"
		and Replay.validate_replay(s.replay_record()).ok,
		"old form revision never gains the new receipt")


func _reach_arrows(legacy: bool) -> K:
	var s := K.new()
	if legacy: s._military_form_revision = K.STUPA_JIEBIAN_FORM_RULES
	var lineup := [860,9,3,5,13,7,11,16].map(func(id: int) -> String: return R.key(id))
	var roles := Army.roles(Army.EIGHT)
	roles[0] = "zhong"
	roles[1] = "zhu"
	if not s.start_military_hero_batch(91, lineup[0], Army.EIGHT, {"roles":roles,"heroes":lineup}, R.REVISION_B5_V1): return null
	var steps := [[0, "cx_dress:-1:-1:sp_weizhuang_xiuge:sp_xishang"], [0, "cx_done:-1:-1:sp_caiqiu:sp_caiqiu"],
		[1, "use:26:1:wanjian:"]]
	for seat: int in [5,5,3,5,5,5,5,6,5,7,7,5]:
		steps.append([seat, "pass:-1:-1::"])
	for step: Array in steps:
		var d: Dictionary = s.view_for(step[0]).decision
		if d.is_empty() or not s.submit(step[0], d.request_id, d.revision, step[1]).ok: return null
	return s


func _deny_play_only_shan() -> bool:
	var old := _reach_arrows(true)
	var live := _reach_arrows(false)
	if not ck(old != null and live != null, "real 万箭齐发 and 12 accepted passes"): return false
	var old_d: Dictionary = old.view_for(0).decision
	var live_d: Dictionary = live.view_for(0).decision
	return ck(old_d.kind == "dodge" and old_d.effect == "wanjian" and int(old._players[0].hp) == 3
		and old_d.options.any(func(op: Dictionary) -> bool: return op.id == "respond:106:-1:shan:sp_weizhuang_xiuge")
		and live_d.get("kind", "") != "dodge" and int(live._players[0].hp) == 2
		and 106 in live._players[0].hand and not live._players[0].has("b88_xiu_shan")
		and Replay.validate_replay(old.replay_record()).ok and Replay.validate_replay(live.replay_record()).ok,
		"new replay only allows USE: PLAY-only arrows do not light armor/kill old replay")


func _reach_self_reply(seed_value: int, card: String, material: int) -> K:
	var s := K.new()
	var lineup := [860,9,3,5,13,7,11,16].map(func(id: int) -> String: return R.key(id))
	var roles := Army.roles(Army.EIGHT)
	roles[0] = "zhong"
	roles[1] = "zhu"
	if not s.start_military_hero_batch(seed_value, lineup[0], Army.EIGHT, {"roles":roles,"heroes":lineup}, R.REVISION_B5_V1): return null
	for _step in 65:
		var seat := s.waiting_seat()
		if seat < 0: return null
		var v := s.view_for(seat)
		var d: Dictionary = v.decision
		var picked: Dictionary
		if seat == 0 and d.kind == Rules.ASK:
			for op: Dictionary in d.options:
				if op.effective == Rules.XIU or op.action == "cx_done":
					picked = op
					break
		elif seat == 0 and d.kind == ("dodge" if card == "shan" else "rescue") and d.target == 0:
			if d.options.any(func(op: Dictionary) -> bool: return op.skill == Rules.XIU and op.effective == card and op.card == material):
				return s
		elif seat > 0 and d.kind == "play":
			for op: Dictionary in d.options:
				if op.action == "use" and op.effective == "sha" and op.target == 0:
					picked = op
					break
		if picked.is_empty():
			for op: Dictionary in d.options:
				if op.action in ["end", "pass", "discard"]:
					picked = op
					break
		if picked.is_empty(): picked = Ai.pick(v)
		if picked.is_empty() or not s.submit(seat, d.request_id, d.revision, picked.id).ok: return null
	return null


func _self_reply(seed_value: int, card: String, material_id: int) -> bool:
	kernel = _reach_self_reply(seed_value, card, material_id)
	var rail := await _mount_xiuge()
	if rail == null: return false
	var hp_before := int(kernel._players[0].hp)
	var before := kernel.fingerprint()
	var deadline: int = table._self_timebar.deadline_ms
	var d: Dictionary = kernel.view_for(0).decision
	if not ck(d.target == 0 and (d.effect == "sha" if card == "shan" else hp_before == 0),
			"real Sha dodge or dying self wine request"): return false
	await click(rail)
	await click(table._row.get_node("Hand_%d" % material_id))
	var panel: Magic = table._magic_basic
	if not ck(panel != null and panel.visible and not panel._buttons[card].disabled
			and panel._clock.visible and deadline > 0 and panel._clock.deadline_ms == deadline and not table._self_timebar.visible
			and not table._prompt.visible and not table._detail.visible
			and panel._buttons["tao" if card == "jiu" else "jiu"].disabled
			and table._flow.get_child_count() == 0 and kernel.fingerprint() == before and submitted == 0,
			"response uses the same modal and only legal option lights"): return false
	await shot("09-xiuge-sha-dodge" if card == "shan" else "10-xiuge-self-wine")
	await click(panel._buttons[card])
	if not ck(not panel.visible and submitted == 0 and not table._flow.get_node("ConfirmAction").disabled,
			"local basic selection without an extra target selector"): return false
	await click(table._flow.get_node("ConfirmAction"))
	var effect: bool = kernel._events.any(func(e: Dictionary) -> bool:
		return (e.kind == ("respond" if card == "shan" else "use") and e.get("skill_form") == Rules.XIU
			and e.get("actor") == 0 and e.get("card") == card))
	if not ck(accepted and submitted == 1 and effect and int(kernel._players[0].hp) == (hp_before if card == "shan" else 1)
			and kernel.replay_record().commands.back().option == "respond:%d:-1:%s:sp_weizhuang_xiuge" % [material_id, card]
			and Replay.validate_replay(kernel.replay_record()).ok, "Sha prevented or own dying HP healed"):
		return false
	await _finish_window()
	return true


func run() -> void:
	create_timer(45).timeout.connect(func() -> void: ck(false, "1479 suite timeout"))
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture_dir = arg.trim_prefix("--capture-dir=")
	if not ck("--isolated-prefs" in args and capture_dir.is_absolute_path()
			and DisplayServer.get_name() == "Windows", "isolated Windows window and capture path"): return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	DisplayServer.window_set_size(Vector2i(1334, 750))
	Engine.max_fps = 60
	Pref.live().choose_motion("full")
	await frames()
	if not ck(root.size == Vector2i(1334, 750), "1334×750 viewport"): return
	if not _legacy_no_element(): return
	if not _deny_play_only_shan(): return
	if not await _full_branch(false, "sha:fire"): return
	if not await _full_branch(true, "sha:thunder"): return
	if not await _other_rescue(): return
	if not await _self_reply(7, "shan", 92): return
	if not await _self_reply(18, "jiu", 103): return
	print("PC_CUIFU_XIUGE_1479_PASS")
	quit()
