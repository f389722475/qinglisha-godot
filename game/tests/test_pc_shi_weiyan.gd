extends SceneTree
## Native 835 through the Windows table/session/kernel, including actual pointer input.
const Kernel := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Roster := preload("res://content/pc_hero_batch01.gd")
const Rules := preload("res://rules/pc_native_shi_weiyan_rules.gd")
const AI := preload("res://rules/identity_ai.gd")
const Session := preload("res://application/match_session.gd")
const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const Audio := preload("res://presentation/battle/battle_audio.gd")
var k: Kernel
var table: Control
var session: Session
var audio: Audio
var pcm: AudioEffectCapture
var bus: int
var capture := ""
var replies: Array[String] = []
var accepted := false


func _initialize() -> void:
	run.call_deferred()


func ck(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else:
		push_error("PC_835_FAIL " + note + " :: " + str(decision()))
		quit(1)
	return ok


func settle(frames := 4) -> void:
	for _i in frames: await process_frame


func b(name_at: String) -> Control:
	return table.find_child(name_at, true, false) as Control


func hand(id: int) -> Control:
	return table._row.get_node_or_null("Hand_%d" % id) as Control


func click(n: Control) -> void:
	if not ck(n != null and n.is_visible_in_tree(), "target visible: " + (String(n.name) if n != null else "(missing)")): return
	var point := n.get_global_transform_with_canvas() * (n.size * 0.5)
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.global_position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed = down
		root.push_input(e, true)
	await settle()


func photo(key: String) -> void:
	if capture.is_empty(): return
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(capture.path_join(key + ".png")) == OK, "frame " + key)


func decision() -> Dictionary:
	return k.view_for(k.waiting_seat()).decision if k != null and k.waiting_seat() >= 0 else {}


func own() -> Dictionary:
	return k.view_for(0).players[0]


func option(action: String, card := -1, target := -1) -> Dictionary:
	for row: Dictionary in decision().get("options", []):
		if row.action == action and (card < 0 or int(row.card) == card) and (target < 0 or int(row.target) == target):
			return row
	return {}


func submit(opt: Dictionary) -> bool:
	var d := decision()
	return not opt.is_empty() and k.submit(int(d.actor), int(d.request_id), int(d.revision), opt.id).ok


func take(action: String, card := -1, to := -1) -> bool:
	var d := decision()
	var opt := option(action, card, to)
	return not opt.is_empty() and session.local_choice(int(d.request_id), int(d.revision), opt.id)


func fixture(own_hp := 5, neighbor_hp := 4, revision := Kernel.SHI_WEIYAN_FORM_RULES, test_zones := false) -> bool:
	k = Kernel.new()
	k._military_form_revision = revision
	var heroes := [835, 9, 11, 10, 14, 3, 4, 7].map(func(i: int) -> String: return Roster.key(i))
	var deck := [["club", 1, "sha"], ["heart", 9, "shan"], ["club", 3, "bagua"], ["diamond", 4, "tao"]]
	for i in range(4, 110):
		deck.append(["spade", 8, "sha"] if i == 32 else ["heart", 8, "tao"] if i == 33 else ["heart", 7, "shan"])
	if test_zones:
		deck[8] = ["spade", 6, "qinggang"]
		deck[109] = ["heart", 6, "lebu"]
	var roles := Army.roles(Army.EIGHT)
	if neighbor_hp == 1:
		# Lord killing a loyalist correctly discards ALL his own materials.
		# Use a rebel for the Beishui-payment fixture, not that penalty path.
		roles[1] = "fan"
		roles[3] = "zhong"
	if not k.start_military_hero_batch(83512, heroes[0], Army.EIGHT, {
		"roles": roles, "heroes": heroes, "deck": deck, "hp": [own_hp, neighbor_hp, 4, 4, 4, 4, 4, 4],
	}, Roster.REVISION_B5_V1): return false
	for _i in 60:
		var d := decision()
		if d.get("kind") == Rules.ASK and d.effect == Rules.HAO:
			if test_zones:
				if not 8 in k._players[2].hand or not 109 in k._deck: return false
				k._take(2, 8, true, false, true)
				k._equip_ordered(2, 8)
				k._deck.erase(109)
				k._attach_judgment(1, 2, 109, "lebu")
			return true
		if d.is_empty(): return false
		var action := option("pass")
		if action.is_empty(): action = AI.pick(k.view_for(int(d.actor)))
		if not submit(action): return false
	return false


func begin() -> void:
	table = Arena.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	session = Session.new()
	root.add_child(session)
	session.local_pc_play_seconds = 120
	audio = Audio.new()
	audio.music = AudioStreamPlayer.new()
	audio.voice = AudioStreamPlayer.new()
	audio.add_child(audio.music)
	audio.add_child(audio.voice)
	bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, &"WeiYanVoiceQA")
	pcm = AudioEffectCapture.new()
	AudioServer.add_bus_effect(bus, pcm)
	audio.voice.bus = &"WeiYanVoiceQA"
	root.add_child(audio)
	replies.clear()
	accepted = false
	table.choice_requested.connect(func(req: int, rev: int, id: String) -> void:
		replies.append(id)
		accepted = session.local_choice(req, rev, id))
	session.changed.connect(table.apply_view)
	session.presentation_events.connect(func(events: Array[Dictionary], view: Dictionary) -> void:
		audio.present(events, view, "", true)
		table.show_battle_events(events, false))
	session._begin_live(k, Army.EIGHT)
	await settle(12)
	if table._opening != null: table._stop_opening()


func end_board() -> void:
	session.stop()
	session.queue_free()
	table.queue_free()
	audio.queue_free()
	await settle()
	AudioServer.remove_bus(bus)


func heard(spell: int, suffixes: Array) -> bool:
	for _i in 50:
		if audio.voice.playing and audio.voice.stream.resource_path.get_file().begins_with("SKILL_%d_83501_" % spell) and \
				suffixes.any(func(i: int) -> bool: return audio.voice.stream.resource_path.ends_with("_%d.mp3" % i)):
			for sample in pcm.get_buffer(pcm.get_frames_available()):
				if sample.length_squared() > 0.00000002:
					print("PCM ", audio.voice.stream.resource_path)
					return true
		await create_timer(0.05).timeout
	return false


func await_cutin(kind := &"SourceZhongAoWorld") -> bool:
	for _i in 90:
		var rig = table._weiyan_fx._rig
		if is_instance_valid(rig) and rig.name == kind and rig.elapsed > 0.18 and not rig._layers.is_empty(): return true
		await create_timer(0.04).timeout
	return false


func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	if not capture.is_empty():
		DirAccess.make_dir_recursive_absolute(capture)
	get_root().size = Vector2i(1334, 750)
	if not await hp_only(): return
	if not await discard_and_kuanggu(): return
	if not await failure(): return
	if not await discard_only_and_yinzhan(): return
	if not await notable_haokua(): return
	if not ck(fixture(5, 4, Kernel.SHI_ZHOUYU_FORM_RULES) and decision().stage == "hao_cost"
			and submit(option("pass")) and own().zhongao.status == "failed" and not own().has("hao_bank"),
			"form-11 playback retains the legacy first-pass reply and snapshot"): return
	print("PC_SHI_WEIYAN_835 PASS")
	quit(0)


func hp_only() -> bool:
	if not ck(fixture(), "open military 8 at the real 壮誓 start-of-play decision"): return false
	await begin()
	var d := decision()
	var c := b("HaoConfirm") as Button
	var hp := int(own().hp)
	var time := int(session.current_view().decision_clock.deadline_ms)
	var start_hash := k.fingerprint()
	var original: Array = k.view_for(0).hand
	for bad in [Rules.hao_id(hp + 1, [1]), Rules.hao_id(1, [1, 1]), Rules.hao_id(1, [4]), Rules.PAY + "01:1", Rules.PAY + "0"]:
		if not ck(not k.submit(0, int(d.request_id), int(d.revision), bad).ok, "reject invalid atomic cost " + bad): return false
	if not ck(k.fingerprint() == start_hash and c.disabled and own().hao_bank == Vector2i.ZERO, "no rejected payment altered the real game"): return false
	await photo("01-hao-hand")
	await click(hand(1))
	if not ck(not c.disabled and replies.is_empty() and table._weiyan.picked == [1], "hand selection remains local"): return false
	await click(b("HaoCancel"))
	if not ck(replies.is_empty() and table._weiyan.stage == "hao_life" and table._weiyan.picked.is_empty() and c.disabled
			and decision().request_id == d.request_id and own().zhongao.status == "pending"
			and int(session.current_view().decision_clock.deadline_ms) == time, "first Cancel skips only discards and keeps the same deadline"): return false
	await photo("02-hao-health-zero")
	await click(c)
	if not ck(replies.is_empty(), "zero health step cannot be confirmed"): return false
	await click(b("IncreaseHp"))
	await click(b("IncreaseHp"))
	await click(b("DecreaseHp"))
	await photo("03-hao-health-one")
	await click(c)
	if not ck(accepted and replies == [Rules.hao_id(1, [])] and int(own().hp) == hp - 1 and own().hao_bank == Vector2i(0, 1)
			and k.view_for(0).hand == original and own().zhongao.status == "pending" and k.audit_zones().is_empty(),
			"one accepted HP-only reply, right bar increases, no cards lost"): return false
	if not ck(await heard(1396, [1, 2]), "壮誓 committed voice: nonzero rendered PCM"): return false
	var record := k.replay_record()
	var playback := Replay.validate_replay(record)
	if not ck(record.form_rules == Kernel.SHI_WEIYAN_FORM_RULES and playback.ok,
			"form-12 packet is reproducible through the replay codec"): return false
	await click(b("SourceHaoKuaGauge"))
	if not ck(b("SourceHaoKuaPropTip") != null and b("SourceHaoKuaPropTip").visible,
			"portrait gauge opens the two native counts by click"): return false
	await photo("04-hao-count-tip")
	await end_board()
	return true


func discard_and_kuanggu() -> bool:
	if not ck(fixture(5, 1), "load the reserved credited-kill fixture"): return false
	await begin()
	await click(hand(1))
	await click(hand(2))
	await click(b("HaoConfirm"))
	if not ck(replies.is_empty() and table._weiyan.picked == [1, 2] and table._weiyan.stage == "hao_life",
			"confirmed discards are staged; hand is not paid early"): return false
	await click(b("IncreaseHp"))
	await click(b("HaoConfirm"))
	if not ck(accepted and replies == [Rules.hao_id(1, [1, 2])] and own().hao_bank == Vector2i(2, 1)
			and 1 in k._discard and 2 in k._discard and not option("use", 0, 2).is_empty(),
			"single combined payment, distant target is genuinely legal"): return false
	await settle(10)
	await photo("05-hao-two-gauges")
	if not ck(take("use", 0, 1) and decision().kind == "rescue" and take("pass"),
			"unanswerable Sha reaches rescue; attacker declines to spare target"): return false
	if not ck(not k.view_for(0).players[1].alive and own().zhongao.status == "success"
			and own().hao_bank == Vector2i(1, 0) and k._sha_used == 0 and decision().stage == "gu_choice",
			"first Sha skips defense and quota; kill upgrades and opens KuangGu"): return false
	await settle()
	var title := table.find_child("SourceKuangGuTitle", true, false)
	if not ck(title != null and title.repeating and title.duration > 0 and b("KuangGu_beishui").visible,
			"level 2 has the authored live passive title and Beishui plate"): return false
	if not ck(await await_cutin(), "credited kill starts native 11-page ZhongAo Spine"): return false
	await photo("06-zhongao-success-cutin")
	table._weiyan_fx.stop()
	await settle()
	await photo("07-kuanggu-options")
	await click(b("KuangGu_beishui"))
	if not ck(decision().stage == "gu_pay" and not b("HaoCancel").visible and (b("HaoConfirm") as Button).disabled,
			"Beishui opens the compulsory hand/equipment discard"): return false
	await click(hand(3))
	await click(b("HaoConfirm"))
	if not ck(accepted and 3 in k._discard and k._hero_turn.b5_kuang_sha == 1 and k.audit_zones().is_empty(),
			"Beishui actual discard and real extra Sha quota"): return false
	if not ck(await heard(1399, [1, 2]), "KuangGu choice reaches PCM"): return false
	await end_board()
	return true


func failure() -> bool:
	if not ck(fixture(1), "load 1 HP; unlimited still uses 0/1 stepper"): return false
	await begin()
	var eye := table.find_child("SourceYinZhanRedEye", true, false)
	if not ck(own().yinzhan_red_eye and is_instance_valid(eye) and eye.repeating and eye.duration > 0.0 and
			not eye._layers.is_empty(), "below 3 HP mounts and renders the native looping YinZhan red eye"): return false
	await click(b("HaoCancel"))
	if not ck(b("HaoHpStepper").visible and table._weiyan.cap == 1 and replies.is_empty(),
			"one current HP does not silently preselect a cost"): return false
	await click(b("HaoCancel"))
	if not ck(accepted and replies.size() == 1 and own().zhongao.status == "failed" and not own().has("hao_bank")
			and k._has_skill(0, Rules.KUN) and k._has_skill(0, Rules.GU) and k.audit_zones().is_empty(),
			"only final 0/0 fails, removes 壮誓 and grants 困奋"): return false
	var sign := table.find_child("SourceZhongAoFailure", true, false) as Sprite2D
	var shatter := table.find_child("SourceHaoKuaEnd", true, false)
	if not ck(sign != null and sign.is_visible_in_tree() and shatter != null and shatter.duration > 0,
			"failed badge and native gauge removal animation"): return false
	if not ck(await await_cutin(), "failure starts native ZhongAo Spine alternate track"): return false
	await photo("08-zhongao-failure-cutin")
	if not ck(await heard(1398, [4, 5]), "failure selects 1398 play-time 3 and reaches PCM"): return false
	await end_board()
	return true


func discard_only_and_yinzhan() -> bool:
	if not ck(fixture(4, 4, Kernel.SHI_WEIYAN_FORM_RULES, true),
			"load a wounded attacker and target with a real weapon and delayed trick"): return false
	await begin()
	await click(hand(1))
	await click(hand(2))
	await click(b("HaoConfirm"))
	await click(b("HaoCancel"))
	if not ck(accepted and replies == [Rules.hao_id(0, [1, 2])] and own().hao_bank == Vector2i(2, 0)
			and int(own().hp) == 4 and 1 in k._discard and 2 in k._discard,
			"second Cancel keeps confirmed discards, pays no HP and does not fail the mission"): return false
	var target_before: Dictionary = k.view_for(0).players[2]
	if not ck(take("use", 0, 2) and decision().stage == "yin_pick"
			and int(k.view_for(0).players[2].hp) == int(target_before.hp) - 2
			and int(own().hp) == 5 and own().hao_bank == Vector2i(1, 0) and k._sha_used == 1,
			"actual distant Sha deals +1, uses the normal quota and triggers YinZhan recovery"): return false
	await settle()
	var zone: Control = table._zone_picker
	if not ck(zone != null and zone.visible and zone._caption.text == "请选择弃置的牌"
			and zone._title.texture.resource_path.ends_with("game_skill_tittle_1397.png")
			and not option("hidden").is_empty() and int(option("hidden").card) < 0
			and not option("remove_weapon", 8).is_empty() and option("remove_judgment").is_empty()
			and k.view_for(0).players[2].judgment[0].card.id == 109 and zone._groups.size() == 2,
			"YinZhan mode 2 keeps hand cards anonymous, exposes equipment, excludes judgment"): return false
	if not ck(zone._groups[1].tiles.size() == 4 and zone._groups[1].tiles[0].name == "ZoneFace_8"
			and zone._groups[1].tiles[1].name == "EquipWell_armor"
			and zone._groups[1].tiles[1].mouse_filter == Control.MOUSE_FILTER_IGNORE
			and zone._groups[0].tiles[0].size == Vector2(136, 182)
			and zone._groups[1].root.position.y - zone._groups[0].root.position.y == 192
			and zone._yin_clock.visible and zone._yin_clock.deadline_ms == int(session.current_view().decision_clock.deadline_ms),
			"native row pitch, source-sized cards, ordered empty wells and authoritative countdown"): return false
	await photo("09-yinzhan-picker")
	if not ck(await heard(1397, [3]), "YinZhan combined voice reaches PCM"): return false
	var prior: Array = k._players[2].hand.duplicate()
	if not ck(not own().yinzhan_red_eye and table.find_child("SourceYinZhanRedEye", true, false) == null,
			"red eye stays off at exactly three held cards with healthy HP"): return false
	await click(zone._buttons[0])
	var claimed: Array = prior.filter(func(id: int) -> bool: return id in k._players[0].hand and id not in k._players[2].hand)
	if not ck(accepted and claimed.size() == 1 and claimed[0] not in k._discard and k.audit_zones().is_empty(),
			"clicking a real hidden slot discards then claims exactly that physical card"): return false
	await end_board()
	return true


func notable_haokua() -> bool:
	if not ck(fixture(), "load a size-three commitment"): return false
	await begin()
	for id in [1, 2, 3]: await click(hand(id))
	await click(b("HaoConfirm"))
	if not ck(replies.is_empty() and not is_instance_valid(table._weiyan_fx._rig), "staged cards do not play the world animation"): return false
	await click(b("HaoCancel"))
	if not ck(accepted and own().hao_bank == Vector2i(3, 0) and not own().yinzhan_red_eye,
			"three paid hand cards hit the cast threshold but exactly three remain"): return false
	if not ck(await await_cutin(&"SourceHaoKuaWorld"), "notable cost starts the authored three-page HaoKua Spine"): return false
	await photo("10-hao-large-payment")
	table._weiyan_fx.stop()
	if not ck(take("use", 0, 2) and int(own().hp) == 5 and own().yinzhan_red_eye,
			"actual distant Sha lowers held cards below three and triggers the eye independently of HP"): return false
	await settle()
	if not ck(table.find_child("SourceYinZhanRedEye", true, false) != null, "red eye mounted on the stock portrait after card loss"): return false
	await end_board()
	if not ck(fixture(3), "load three HP for the dying exception"): return false
	await begin()
	await click(b("HaoCancel"))
	for _i in 3: await click(b("IncreaseHp"))
	await click(b("HaoConfirm"))
	if not ck(accepted and int(own().hp) == 0 and decision().kind == "rescue" and own().zhongao.status == "failed",
			"three HP enters the real rescue window and fails the pending mission"): return false
	if not ck(await await_cutin(), "dying uses the mission failure world track rather than the large-cost cast"): return false
	if not ck(k.audit_zones().is_empty(), "zone conservation after dying"): return false
	await end_board()
	return true
