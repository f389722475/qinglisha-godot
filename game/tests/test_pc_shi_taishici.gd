extends "res://tests/test_pc_shi_weiyan.gd"
## Native 817, deliberately entering through the rail, not by injecting a skill event.
const Prefs := preload("res://application/client_preferences.gd")
const Faces := preload("res://appearance/pc_skill_portraits.gd")
const Motion := preload("res://appearance/pc_taishici_motion.gd")
const Attack := preload("res://rules/pc_native_shi_attack_rules.gd")
const HERO := Faces.TAISHICI
var fx_bus := -1
var fx_pcm: AudioEffectCapture


func ck(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else:
		push_error("PC_817_FAIL " + note + " :: " + str(decision()))
		quit(1)
	return ok


func _fixture(health: int, track := Kernel.SHI_TAISHICI_FORM_RULES, neighbor_hp := 4) -> bool:
	k = Kernel.new()
	k._military_form_revision = track
	var heroes := [817, 9, 11, 10, 14, 3, 4, 7].map(func(id: int) -> String: return Roster.key(id))
	var deck := [["club", 1, "sha"], ["heart", 9, "shan"], ["club", 3, "bagua"], ["diamond", 4, "tao"]]
	for i in range(4, 110): deck.append(["heart", 7, "shan"])
	if not k.start_military_hero_batch(81756, HERO, Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck, "hp": [health, neighbor_hp, 4, 4, 4, 4, 4, 4],
	}, Roster.REVISION_B5_V1): return false
	for _i in 60:
		var d := decision()
		if d.get("kind") == "play" and d.actor == 0: return true
		if d.is_empty(): return false
		var op := option("pass")
		if op.is_empty(): op = AI.pick(k.view_for(int(d.actor)))
		if not submit(op): return false
	return false


func _rail(caption := "振锋") -> Control:
	for item: Control in table._standard_skills:
		if item.text == caption: return item
	return null


func _pose(form: int) -> bool:
	for _i in 90:
		var m: Motion = table._layout_seats[0]._form_motion
		if is_instance_valid(m) and m.form == form and m.elapsed > 0.15 and m.is_visible_in_tree():
			var before := m.surface.get_texture().get_image()
			if before != null and before.get_used_rect().get_area() > 3000:
				await create_timer(0.15).timeout
				if not is_instance_valid(m) or not m.visible: return false
				return before.get_data() != m.surface.get_texture().get_image().get_data() \
					and m.figure.duration > 0 and m.backdrop.duration > 0
		await create_timer(0.05).timeout
	return false


func _still(suffix: String) -> bool:
	var tex: Texture2D = table._layout_seats[0]._portrait.texture
	return tex != null and tex.resource_path.ends_with(suffix)


func _cue(clip: String, take: Array) -> bool:
	for _i in 60:
		var stream := audio.voice.stream
		if stream != null and audio.voice.playing and take.any(func(i: int) -> bool:
				return stream.resource_path.get_file() == clip + "_%d.mp3" % i):
			for sample in pcm.get_buffer(pcm.get_frames_available()):
				if sample.length_squared() > 0.00000002:
					print("PCM ", stream.resource_path)
					return true
		await create_timer(0.035).timeout
	return false


func _cutin(take: String, cue: int) -> bool:
	for _i in 100:
		var f = table._taishici_fx
		if is_instance_valid(f._rig) and f.track == take and f.elapsed > 0.18 and not f._rig._layers.is_empty():
			if cue != 0:
				var s := audio._zhen_cue
				if s != null and s.stream.resource_path.ends_with("effect_shiTaiShiCi_skill_2026_%d.mp3" % cue):
					for sample in fx_pcm.get_buffer(fx_pcm.get_frames_available()):
						if sample.length_squared() > 0.00000002:
							print("SFX PCM ", s.stream.resource_path)
							return true
			else:
				return audio._zhen_cue == null
		await create_timer(0.04).timeout
	return false


func _case(health: int, han: int, lie: int, expected: int, skin: bool, interactive: bool) -> bool:
	var pref := Prefs.live()
	pref.choose_skin(HERO, Motion.SKIN if skin else "")
	pref.choose_motion("full")
	pref.link_skin_voices(true)
	if not ck(_fixture(health, Kernel.SHI_TAISHICI_FORM_RULES, 2 if interactive else 4), "817 real military-eight entry"):
		return false
	await begin()
	fx_bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(fx_bus, &"TaiShiCiEffectsQA")
	fx_pcm = AudioEffectCapture.new()
	AudioServer.add_bus_effect(fx_bus, fx_pcm)
	table.source_zhenfeng_cue.connect(func(action: int) -> void:
		audio.play_shi_taishici_cue(action)
		if audio._zhen_cue != null: audio._zhen_cue.bus = &"TaiShiCiEffectsQA")
	if skin and interactive:
		if not ck(await _pose(0), "81702 before use: live idle portrait + background"): return false
		if not await _check_charge(0, 1): return false
		await photo("00-81702-initial")
	var playable := _rail() as BaseButton
	if not ck(playable != null and not playable.disabled, "振锋 rail is enabled before use"): return false
	var play_deadline := int(table._view.decision_clock.deadline_ms)
	await click(playable)
	if not ck(decision().get("zhenfeng_form", false) and replies.size() == 1, "振锋 opens the first option row"): return false
	var heal := b("ZhenFengStart_Recover") as BaseButton
	if not ck(heal != null and heal.disabled == (int(own().hp) == int(own().max_hp)), "recover plate mirrors health"):
		return false
	var request := int(decision().request_id)
	var deadline := int(table._view.decision_clock.deadline_ms)
	if not ck(deadline == play_deadline, "opening the option row keeps the play timer"):
		return false
	if interactive: await photo("01-zhenfeng-action-row")
	if han < 0:
		await click(heal)
	else:
		await click(b("ZhenFengStart_Modify"))
		var dlg = table._zhen
		if not ck(dlg.visible and not table._flow.visible and dlg._clock.visible and dlg._clock.deadline_ms == deadline,
				"editor owns the modal prompt and inherits its timer"): return false
		if interactive:
			if not ck(dlg._band.size.is_equal_approx(Vector2(1334,539))
					and dlg._actions[0].size == Vector2(162,63) and dlg._actions[1].size == Vector2(116,35)
					and is_equal_approx(dlg._actions[1].get_rect().get_center().x - dlg._actions[0].get_rect().get_center().x, 200.0),
					"retail base-dialog height, original plate sizes and anchor offset"): return false
			await click(b("ZhenFeng_0_0"))
			await click(b("ZhenFeng_0_1"))
			await click(b("ZhenFeng_1_2"))
			if not ck(dlg._lights[1].visible and not dlg._lights[0].visible and dlg._lights[5].visible,
					"replacement clears only the old highlight in its own column"): return false
			await click(b("ZhenFeng_1_2"))
			if not ck(dlg._lights[1].visible and not dlg._lights[5].visible, "click selected option again clears it"): return false
			await click(b("ZhenFengColumn_0"))
			if not ck(dlg._show_help.visible and not dlg._show_help.lines.text.is_empty(), "column skill opens its real description"): return false
			if not ck(table._cancel_selection() and not dlg._show_help.visible and dlg.visible, "close description, not editor"): return false
			if not ck(replies.size() == 1 and not own().has("zhenfeng"), "preview/description never submits or changes pose"): return false
			await click(b("ZhenFengBack"))
			if not ck(not dlg.visible and int(decision().request_id) == request and
					int(table._view.decision_clock.deadline_ms) == deadline and replies.size() == 1 and not own().has("zhenfeng"),
					"back returns to same waiting action without spending or restarting timer"): return false
			await click(b("ZhenFengStart_Modify"))
			if not ck(not dlg._lights.any(func(a: Control) -> bool: return a.visible), "reopen clears unsubmitted choices"): return false
		if han > 0: await click(b("ZhenFeng_0_%d" % (han-1)))
		if lie > 0: await click(b("ZhenFeng_1_%d" % (lie-1)))
		if interactive: await photo("02-zhenfeng-two-columns")
		if not ck(replies.size() == 1 and not own().has("zhenfeng"), "local options do not change art before confirm"): return false
		if interactive:
			var invalid := String(option(Attack.REWRITE).id).get_slice(":",0) + ":-1:-1:shi_zhenfeng:shi_zhenfeng:99:0"
			if not ck(not session.local_choice(request, int(decision().revision), invalid), "unknown X pair cannot be committed"):
				return false
		await click(b("ZhenFengConfirm"))
	if not ck(accepted and replies.size() == 2 and int(own().zhenfeng.form) == expected, "one authoritative reply changes state to #%d" % expected):
		return false
	if han >= 0 and not ck(replies.back().ends_with(":%d:%d" % [han,lie]) and own().zhenfeng.hanzhan == (Attack.MEASURES[han - 1] if han > 0 else "")
			and own().zhenfeng.zhanlie == (Attack.MEASURES[lie - 1] if lie > 0 else ""),
			"sent/committed exact X pair including omitted columns"): return false
	if han < 0 and not ck(int(own().hp) == mini(int(own().max_hp), health + 2), "actual heal has bounded +2 HP"): return false
	if not ck(decision().options.all(func(op: Dictionary) -> bool: return op.skill != Attack.ZHEN), "used limit does not allow activation again"): return false
	if not ck(await _cue("SKILL_81702_zhenfeng" if skin else "SKILL_1352_817", [1,2] if han < 0 else [3,4]), "correct recovery/rewrite voice reaches mixed PCM"):
		return false
	var raw := maxi(0, han)
	var f = table._taishici_fx
	var track: String = (f.SKIN_TRACKS if skin else f.STOCK_TRACKS)[raw]
	if not ck(await _cutin(track, raw if skin else 0), "original live world track " + track): return false
	if interactive: await photo("03-zhenfeng-skin-cutin")
	f.stop()
	if not ck(_still("%s#%d.png" % ["81702" if skin else "81701", expected]), "original still follows committed form"):
		return false
	if skin:
		if not ck(await _pose(expected), "81702 changed to authored moving pair #%d" % expected): return false
		if interactive:
			for _i in 45:
				if table._layout_seats[0]._skill_motion_switch == null: break
				await create_timer(0.05).timeout
			if not ck(table._layout_seats[0]._skill_motion_switch == null, "local change-skin burst clears after the authored one-shot"): return false
			await photo("04-81702-transformed")
		pref.choose_motion("off")
		await settle()
		if not ck(not is_instance_valid(table._layout_seats[0]._form_motion) and _still("81702#%d.png" % expected)
				and pref.skin_for(HERO) == "81702", "motion off keeps matched still and saved skin"): return false
		if interactive: await photo("05-81702-static")
	if not ck(Replay.validate_replay(k.replay_record()).ok, "56 replay reconstructs the same committed pair"): return false
	if interactive and not await _hanzhan(): return false
	AudioServer.remove_bus(fx_bus)
	await end_board()
	return true


func _hanzhan() -> bool:
	# Use a real Sha response so the neighbor holds 3 cards at 2/4 HP:
	# the original max-HP measure would draw one; the rewritten one won't.
	if not ck(take("use", 0, 1) and decision().get("kind") == "dodge" and submit(option("respond")),
			"another seat spends an actual Shan before 酣战"):
		return false
	session._publish()
	await settle()
	if not await _check_charge(1, 0): return false
	await photo("06-zhanlie-one-held")
	var neighbor: Dictionary = k.view_for(1).players[1]
	if not ck(int(neighbor.hp)==2 and int(neighbor.max_hp)==4 and int(neighbor.hand_count)==3, "HP measure fixture distinguishes current from max"):
		return false
	var duel: Array[Dictionary] = []
	session.presentation_events.connect(func(events: Array[Dictionary], _view: Dictionary) -> void:
		duel.append_array(events))
	var before_click := replies.size()
	await click(_rail("酣战"))
	await click(table._layout_seats[1])
	if not ck(replies.size() == before_click, "酣战 targets via the portrait before confirmation"): return false
	await click(b("ConfirmAction"))
	var reached := duel.any(func(event: Dictionary) -> bool:
		return (event.kind == "use" and event.get("card") == "juedou" and event.get("virtual", false)
			and int(event.get("actor", -1)) == 0 and int(event.get("target", -1)) == 1))
	if not ck(reached and int(k.view_for(1).players[1].hand_count) == 3,
			"酣战 uses the selected HP measure and emits a real virtual Duel"):
		return false
	return true


func _check_charge(held: int, remain: int) -> bool:
	var charge = table._zhan_charge
	var lie := _rail("战烈")
	if not ck(charge != null and lie != null and charge.visible, "real 1351 has a separate battery"):
		return false
	var plate: Rect2 = charge.get_global_rect()
	var label_box := lie.get_global_rect()
	print("817 physical rail at 1334x750: battery=", plate, " caption=", label_box)
	if not ck(plate.size.is_equal_approx(Vector2(72,36)) and label_box.size.is_equal_approx(Vector2(70,34))
			and is_equal_approx(label_box.end.x - plate.end.x, 70.0)
			and is_equal_approx(plate.end.y, label_box.end.y),
			"battery and 战烈 share the native bottom anchor at full design scale"): return false
	if not ck(not plate.intersects(table._pc_count.get_global_rect())
			and table._row.get_global_rect().end.x <= plate.position.x,
			"full-scale battery does not cover the hand cards or counter"): return false
	# Actual pixels, not the parent rect: NinePatchRect can overflow its
	# measured footprint and erase the left half of the first glyph.
	var origin := label_box.position.ceil()
	var label_roi := Rect2i(Vector2i(origin), Vector2i(label_box.end.floor() - origin))
	var battery_roi := Rect2i(plate)
	charge.hide()
	await RenderingServer.frame_post_draw
	var hidden := root.get_texture().get_image()
	charge.show()
	await RenderingServer.frame_post_draw
	var painted := root.get_texture().get_image()
	if not ck(hidden.get_region(label_roi).get_data() == painted.get_region(label_roi).get_data()
			and hidden.get_region(battery_roi).get_data() != painted.get_region(battery_roi).get_data(),
			"painted charge is visible and neither 战烈 glyph is covered"): return false
	if not ck(charge.size == Vector2(80,40) and charge._pips.size() == 6
			and int(own().zhanlie.marks) == held and int(own().zhanlie.remaining_this_turn) == remain,
			"source six-pip gauge updates from live discarded Sha and turn budget"): return false
	for i in 6:
		var pip: TextureRect = charge._pips[i]
		if not ck((pip.material != null) == (i >= held + remain)
				and is_equal_approx(pip.modulate.a, 0.4 if i >= held and i < held + remain else 1.0),
				"pip %d of held=%d, remaining=%d uses the correct brightness/tone" % [i+1, held, remain]): return false
	var before_click := replies.size()
	await click(charge)
	if not ck(table._zhan_tip.visible and table._zhan_tip.lines.text ==
			("已有标记：%d\n本回合还可获得标记：%d\n本回合无法获得标记：%d" % [held, remain, 6-held-remain])
			and before_click == replies.size(), "battery opens original three-count hint without sending a choice"):
		return false
	if held > 0: await photo("07-zhanlie-count-hint")
	table._zhan_tip.hide()
	return true


func _legacy() -> bool:
	if not ck(_fixture(5, Kernel.SHI_WEIYAN_FORM_RULES), "form12 fixture before compatibility check"): return false
	var select := {}
	for op: Dictionary in decision().options:
		if op.skill == Attack.ZHEN: select = op; break
	if not ck(submit(select) and not decision().has("zhenfeng_form") and submit(option("choose_measure"))
			and decision().stage == "han_measure" and submit(option("set_measure"))
			and decision().stage == "lie_measure" and submit(option("set_measure")), "form12 old decision IDs remain playable"): return false
	return ck(Replay.validate_replay(k.replay_record()).ok, "form12 replay still validates")


func run() -> void:
	create_timer(120).timeout.connect(func() -> void: ck(false, "817 timed out"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750), "817 real 1334×750 viewport"): return
	if not await _case(5, 1, 3, 3, true, true): return
	if not await _case(5, 2, 0, 2, true, false): return
	if not await _case(5, 3, 1, 4, true, false): return
	if not await _case(5, 0, 2, 1, true, false): return
	if not await _case(5, 0, 0, 1, false, false): return
	if not await _case(2, -1, 0, 1, false, false): return
	for han in [1,2,3]:
		if not await _case(5, han, 0, [3,2,4][han-1], false, false): return
	if not _legacy(): return
	print("PC_SHI_TAISHICI_PASS")
	quit()
