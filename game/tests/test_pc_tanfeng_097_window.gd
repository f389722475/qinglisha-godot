extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Isolated real 1334x750 Military-8 production mouse path; no fixture UI or forged offer.
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Prefs := preload("res://application/client_preferences.gd")
const MENU := "PCTanFengBranches"

class ObservedVoice extends Audio:
	var lines := 0
	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		super._play(player, stream)
		if player == voice and stream is AudioStreamMP3 and voice.playing and stream.get_length() > 0.0 \
				and stream.resource_path.get_file() in ["SKILL_1400_836_1.mp3", "SKILL_1400_836_2.mp3"]:
			lines += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and capture.is_absolute_path()
			and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750), "real isolated 1334x750 window"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	Prefs.live().set_audio_enabled("voice", true)
	Prefs.live().choose_audio_level("voice", 100)
	Prefs.live().link_skin_voices(false)
	var ok := await parallel_branches()
	if is_instance_valid(host): await end_table()
	if ok: ok = await decline("TanFengBranchesCancel")
	if is_instance_valid(host): await end_table()
	if ok: ok = await decline("TanFengBranchesConfirm")
	if is_instance_valid(host): await end_table()
	print("PC_TANFENG_097_WINDOW_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func boot() -> bool:
	return start(836) and reach(0, "pc_native_shi_choice", "tan_main")


func ui(key: String) -> Control:
	return table.find_child(key, true, false) as Control


func showing(key: String) -> bool:
	var c := ui(key)
	return c != null and c.is_visible_in_tree()


func glowing(id: int) -> bool:
	var option := ui("TanFengOption_%d" % id)
	var glow := option.get_node_or_null(^"SelectionGlow") as CanvasItem if option != null else null
	return glow != null and glow.is_visible_in_tree()


func clock_cutoff() -> int:
	return int(host.current_view().get("decision_clock", {}).get("deadline_ms", -1))


func fired() -> String:
	return String(k.replay_record().commands.back().option)


func can_pass() -> bool:
	return decision().get("options", []).any(func(option: Dictionary) -> bool: return option.action == "pass")


func strict() -> bool:
	var row: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(row is Dictionary and REPLAY.validate_replay(row, true).ok and k.audit_zones().is_empty(),
		"replay independently reproduces accepted actions and conserves cards")


func parallel_branches() -> bool:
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
	var cast := button("TanFengBranchesConfirm")
	if not check(showing(MENU) and cast != null and not cast.disabled and not glowing(1) and not glowing(2)
			and sends == 0, "both scrolls open unselected"):
		return false
	await take_photo("01-two-scrolls-empty")
	if not (await click(ui("TanFengOption_2")) and await click(ui("TanFengOption_1"))
			and await click(ui("TanFengOption_1"))): return false
	if not check(sends == 0 and not glowing(1) and glowing(2), "toggle one item without clearing the other or submitting"):
		return false
	if not await click(ui("TanFengOption_2")): return false
	if not check(not glowing(1) and not glowing(2) and sends == 0, "toggling the last item restores an empty draft"): return false
	if not (await click(ui("TanFengOption_2")) and await click(ui("TanFengOption_1"))): return false
	await take_photo("02-two-scrolls-both")
	if not await click(cast): return false
	if not check(sends == 1 and accepted and fired() == "pc_tanfeng_branches:3" and not showing(MENU),
		"both scrolls commit a single bitmask, independent of click order"): return false
	var target_button := button("TanFengStripTargetConfirm")
	var home := decision()
	var cutoff := clock_cutoff()
	var before: Array = k.view_for(0).players.map(func(p: Dictionary) -> int: return int(p.hand_count))
	if not check(target_button != null and target_button.disabled and not can_pass(),
		"required strip target starts with nothing confirmed"): return false
	if not (await click(table._layout_seats[1].face_hit) and await click(ui("TanFengStripTargetConfirm"))): return false
	if not check(showing("SourceZonePicker") and sends == 1 and decision().request_id == home.request_id
			and cutoff >= 0 and cutoff == clock_cutoff(), "opening the card zone from a portrait is only a local draft"):
		return false
	if not await click(ui("SourceZoneCancel")): return false
	if not check(not showing("SourceZonePicker") and showing("TanFengStripTargetConfirm")
			and decision().request_id == home.request_id and cutoff == clock_cutoff() and sends == 1,
		"cancel returns to target selection with unchanged request, clock and hands"): return false
	await take_photo("03-target-after-local-cancel")
	if not (await click(table._layout_seats[2].face_hit) and await click(ui("TanFengStripTargetConfirm"))): return false
	var done := button("SourceZoneConfirm")
	if not check(done != null and done.disabled, "no discard can be sent from the empty card draft"): return false
	if not (await click(ui("ZoneBack_0")) and await click(ui("ZoneBack_1")) and await click(ui("ZoneBack_2"))): return false
	if not check(not (ui("ZoneBack_0") as Tile).selected and (ui("ZoneBack_1") as Tile).selected
			and (ui("ZoneBack_2") as Tile).selected, "third card replaces the earliest draft selection"):
		return false
	if not check(not done.disabled and sends == 1 and int(k.view_for(0).players[1].hand_count) == before[1]
			and int(k.view_for(0).players[2].hand_count) == before[2], "two opaque slots are selected but neither hand changes"):
		return false
	await take_photo("04-two-hidden-cards-draft")
	if not await click(done): return false
	if not check(sends == 2 and accepted and fired() == "pc_tanfeng_strip:2:2:"
			and int(k.view_for(0).players[2].hand_count) == before[2] - 2 and not showing("SourceZonePicker"),
		"one commit transmits only opaque hand count, discards two, then opens fire targeting"): return false
	var fire_button := button("ConfirmAction")
	if not check(fire_button != null and fire_button.disabled and not can_pass(),
		"fire damage waits for its own mandatory confirmed target"): return false
	var hp := int(k.view_for(0).players[2].hp)
	if not await click(table._layout_seats[2].face_hit): return false
	if not check(not button("ConfirmAction").disabled and sends == 2 and int(k.view_for(0).players[2].hp) == hp,
		"same portrait may be chosen for both but tapping does not deal damage"): return false
	await take_photo("05-fire-target-draft")
	if not await click(ui("ConfirmAction")): return false
	var hit := k._events.filter(func(event: Dictionary) -> bool: return event.kind == "damage" and event.get("card") == "shi_tanfeng")
	var ok := check(sends == 3 and accepted and int(k.view_for(0).players[2].hp) == hp - 1
			and hit.any(func(event: Dictionary) -> bool: return event.get("nature") == "fire") and audio.lines > 0,
		"confirmed fire branch deals fire damage and invokes the pinned 1400 MP3") and strict()
	audio.stop_battle()
	return ok


func decline(control: String) -> bool:
	if not boot(): return false
	await begin_table()
	if not await click(ui(control)): return false
	return check(sends == 1 and accepted and not showing(MENU) and not showing("SourceZonePicker")
		and not decision().has("pc_tanfeng_strip") and k._discard.is_empty(),
		"empty confirm or explicit cancel declines without touching any card: " + control) and strict()
