extends "res://tests/test_pc_cuifu_caiqiu.gd"
## Two source-bound 东郊 reply stages through genuine Windows input.

const HEROES := [860, 9, 10, 5, 13, 7, 11, 16]
const TRICK_HAND := [28, 93, 143, 86, 106, 31, 51, 87]
const EQUIP_HAND := [135, 117, 72, 64, 3, 4, 104, 133]
const TAKE_EQUIP_HAND := [136, 61, 45, 108, 128, 26, 35, 21]


func _begin(equip: bool, take_equip := false) -> K:
	var s := K.new()
	var heroes := HEROES.map(func(id: int) -> String: return R.key(id))
	var roles := Army.roles(Army.EIGHT)
	if take_equip:
		roles[0] = "zhong"
		roles[1] = "zhu"
	var seed_value := 3 if take_equip else (4 if equip else 7)
	if not s.start_military_hero_batch(seed_value, heroes[0], Army.EIGHT,
			{"roles": roles, "heroes": heroes}, R.REVISION_B5_V1): return null
	var offered: Dictionary = s.view_for(0).decision
	var outfits: Array = offered.options.filter(func(op: Dictionary) -> bool: return op.effective == Rules.DONG)
	if outfits.size() != 1 or not s.submit(0, offered.request_id, offered.revision, outfits[0].id).ok: return null
	var cards: Array[int] = []
	cards.assign(TAKE_EQUIP_HAND if take_equip else (EQUIP_HAND if equip else TRICK_HAND))
	offered = s.view_for(0).decision
	if not s.submit(0, offered.request_id, offered.revision, MaterialEdit.option_id(cards, -1)).ok: return null
	if take_equip:
		# 就座 1 的主公先合法装备麒麟弓，其余座位依规则弃牌/结束直到本席。
		offered = s.view_for(1).decision
		if not s.submit(1, offered.request_id, offered.revision, "use:43:1:qilin:").ok: return null
		for _i in 40:
			var seat := s.waiting_seat()
			if seat < 0: return null
			var v := s.view_for(seat)
			offered = v.decision
			if seat == 0 and offered.kind == "play": break
			var safe: Array = offered.options.filter(func(op: Dictionary) -> bool: return op.action in ["end", "pass", "discard"])
			var action: Dictionary = safe[0] if not safe.is_empty() else Ai.pick(v)
			if action.is_empty() or not s.submit(seat, offered.request_id, offered.revision, action.id).ok: return null
	offered = s.view_for(0).decision
	var use := "use:26:0:wanjian:" if take_equip else ("use:11:0:fangtian:" if equip else "use:28:0:wugu:")
	if offered.is_empty() or not s.submit(0, offered.request_id, offered.revision, use).ok: return null
	return s


func _begin_window(equip: bool, timeout := 60, take_equip := false) -> bool:
	kernel = _begin(equip, take_equip)
	if not ck(kernel != null, "seeded gameplay reaches genuine 东郊"): return false
	submitted = 0
	table = Hud.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game = Session.new()
	root.add_child(game)
	game.local_pc_play_seconds = timeout
	table.choice_requested.connect(submit)
	game.changed.connect(table.apply_view)
	game._begin_live(kernel, Army.EIGHT)
	await frames(4)
	return ck(table._skill_input.mode == "forced_portrait" and table._skill_input.spell == 1478
			and table._self_timebar.visible and table._flow.get_child_count() == 2,
			"1478 is the shared portrait selection with timebar, no per-name buttons")


func _open_zone(peer: int) -> void:
	await click(table._layout_seats[peer].face_hit)
	await click(table._flow.get_node("ConfirmAction"))


func _trick() -> bool:
	if not await _begin_window(false): return false
	var d: Dictionary = kernel.view_for(0).decision
	var before := kernel.fingerprint()
	var deadline: int = table._self_timebar.deadline_ms
	if not ck(d.pc_dongjiao_zones.size() == 7 and kernel.view_for(1).decision.is_empty()
			and not table._skill_input.can_target(0) and table._skill_input.can_target(1),
			"only legally offered portraits; private projection never exported to another seat"): return false
	await click(table._layout_seats[1].face_hit)
	await shot("01-dongjiao-trick-target")
	await click(table._flow.get_node("ConfirmAction"))
	var zone = table._zone_picker
	if not ck(zone != null and zone.visible and zone._skill_zone.target == 1 and zone._groups.size() == 2
			and zone._title.texture != null and not table._self_timebar.visible
			and zone._yin_clock.deadline_ms == deadline and zone._yin_clock.visible
			and zone._skill_zone.hand.all(func(card: Dictionary) -> bool: return not card.has("face"))
			and kernel.fingerprint() == before and submitted == 0,
			"Confirm opens local picker, moves the same clock, shows anonymous backs only"): return false
	await shot("02-dongjiao-no-commit-zone")
	await click(zone._skill_cancel)
	if not ck(not zone.visible and table._self_timebar.deadline_ms == deadline and table._self_timebar.visible
			and kernel.fingerprint() == before and submitted == 0, "Cancel returns without passing or spending time again"): return false
	await _open_zone(2)
	if not ck(zone.visible and zone._skill_zone.target == 2 and zone._yin_clock.deadline_ms == deadline,
			"retarget rebuilds the correct private zone at the same deadline"): return false
	var target := 2
	var raw_hidden: int = kernel._players[target].hand[0]
	for invalid in ["pc_dongjiao_take:0:-1", Rules.dongjiao_id(target, raw_hidden), "pc_dongjiao_take:2:+0"]:
		if not ck(not kernel.submit(0, d.request_id, d.revision, invalid).ok, "reject noncanonical, hidden index or ineligible target"): return false
	if not ck(kernel.fingerprint() == before, "invalid submissions do not partially spend"): return false
	await click(zone._groups[0].tiles[0])
	var cmd: Dictionary = kernel.replay_record().commands[3]
	if not ck(not zone.visible and accepted and submitted == 1 and cmd.option == Rules.dongjiao_id(target, -1),
			"first blind card atomically takes one card with one accepted command"): return false
	if not _compare_old(target, -1, false): return false
	await _finish_window()
	return true


func _compare_old(target: int, card: int, take_equip: bool) -> bool:
	var old := _begin(false, take_equip)
	var old_d: Dictionary = old.view_for(0).decision
	var target_receipt: Dictionary = old_d.options.filter(func(op: Dictionary) -> bool: return int(op.target) == target)[0]
	if not ck(old.submit(0, old_d.request_id, old_d.revision, target_receipt.id).ok, "old match keeps 2-step target input"): return false
	old_d = old.view_for(0).decision
	var zone_pick: Array = old_d.options.filter(func(op: Dictionary) -> bool: return int(op.card) == card)
	return ck(zone_pick.size() == 1 and old.submit(0, old_d.request_id, old_d.revision, zone_pick[0].id).ok
			and old._players == kernel._players and old._events == kernel._events and old._deck == kernel._deck
			and old._discard == kernel._discard and Replay.validate_replay(old.replay_record()).ok
			and Replay.validate_replay(kernel.replay_record()).ok, "both old and new replays match actual state and event sequence")


func _take_equip() -> bool:
	if not await _begin_window(false, 60, true): return false
	var d: Dictionary = kernel.view_for(0).decision
	var before := kernel.fingerprint()
	var id := Rules.dongjiao_id(1, 43)
	if not ck(kernel.view_for(1).players[1].weapon.id == 43 and d.pc_dongjiao_zones[1].equip.weapon.id == id
			and d.pc_dongjiao_zones[1].judge.is_empty()
			and not kernel.submit(0, d.request_id, d.revision, Rules.dongjiao_id(2, 43)).ok
			and kernel.fingerprint() == before, "public blade is authorized only for its actual target"): return false
	await _open_zone(1)
	var zone = table._zone_picker
	if not ck(zone != null and zone.visible and zone._skill_zone.equip.weapon.face.id == 43,
			"visible public equipment on the dedicated lower row"): return false
	await shot("04-dongjiao-take-equipped")
	await click(zone._groups[1].tiles[0])
	if not ck(accepted and submitted == 1 and not zone.visible and kernel.replay_record().commands.back().option == id
			and kernel._players[1].weapon == -1 and 43 in kernel._players[0].hand,
			"one click transferred the exact public equipment to the caster"): return false
	if not _compare_old(1, 43, true): return false
	await _finish_window()
	return true


func _timeout() -> bool:
	if not await _begin_window(false, 2): return false
	var d: Dictionary = kernel.view_for(0).decision
	await _open_zone(1)
	var zone = table._zone_picker
	if not ck(zone.visible and submitted == 0, "2-second decision reaches real zone scope"): return false
	await create_timer(2.1).timeout
	var replies: Array = kernel.replay_record().commands.filter(func(cmd: Dictionary) -> bool:
		return int(cmd.actor) == 0 and int(cmd.request_id) == int(d.request_id) and int(cmd.revision) == int(d.revision))
	if not ck(not zone.visible and submitted == 0 and replies.size() == 1 and String(replies[0].option).begins_with("pass:")
			and not kernel._players[0].has("b88_east_trick"),
			"expired original deadline passes once; pending target did not spend the trigger"): return false
	await _finish_window()
	return true


func _equip() -> bool:
	if not await _begin_window(true): return false
	var before: int = kernel.view_for(0).hand.size()
	if not ck(table._skill_input.can_target(0) and not table._skill_input.can_target(1),
			"an alone qualifying self draw is still clicked; other seats disabled"): return false
	await click(table._layout_seats[0].face_hit)
	await shot("03-dongjiao-equipment-draw")
	await click(table._flow.get_node("ConfirmAction"))
	if not ck(accepted and submitted == 1 and kernel.view_for(0).hand.size() == before + 2
			and Replay.validate_replay(kernel.replay_record()).ok, "equipment branch draws two by a live portrait commit"): return false
	await _finish_window()
	return true


func run() -> void:
	create_timer(45).timeout.connect(func() -> void: ck(false, "1478 suite timeout"))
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
	if not await _trick(): return
	if not await _equip(): return
	if not await _take_equip(): return
	if not await _timeout(): return
	print("PC_CUIFU_DONGJIAO_1478_PASS")
	quit()
