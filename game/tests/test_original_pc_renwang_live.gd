extends "res://tests/test_original_pc_equip_triggers_live.gd"
## Verify the specific passive block, not every black attack or armor landing.

var _baseline := false
var _done := 0


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	_baseline = "--baseline" in args
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and "--isolated-prefs" in args and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out),
			"actual Windows rendering and isolated WASAPI meter"):
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	var prefs := Prefs.live()
	prefs.choose_motion("full")
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 0)
	prefs.choose_audio_level("effects", 100)
	AudioServer.set_bus_mute(0, true)
	AudioServer.add_bus()
	_meter = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_meter, "EquipTriggerMeter")
	_app = Demo.instantiate() as App
	root.add_child(_app)
	_app._battle_audio.child_entered_tree.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer and String(node.name) == "EquipTrigger_renwang":
			node.bus = "EquipTriggerMeter")
	_session = _app.get_node("MatchSession") as Session
	_app._rule_mode = Army.EIGHT
	await _block("black-own", 0, false, false, false)
	await _block("black-remote", 1, false, false, false)
	if not _baseline:
		await _block("red-not-blocked", 0, true, false, false)
		await _block("qinggang-bypass", 1, false, true, false)
		await _block("black-effects-muted", 0, false, false, true)
	_require(_done == (2 if _baseline else 5) and _av.size() == (0 if _baseline else 2),
		"all scoped paths produced receipts")
	_session.stop()
	var loads = root.get_node("VisualLoads")
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 4000
	while loads.is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	for i in 5:
		await process_frame
	var file := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify({"ok":not failed,"baseline":_baseline,"complete":_done,"driver":AudioServer.get_driver_name(),
		"renderer":RenderingServer.get_current_rendering_driver_name(),"cases":results,"av":_av}, "  "))
	file.close()
	print("RENWANG_LIVE baseline=", _baseline, " cases=", _done, " passed=", not failed)
	quit(1 if failed else 0)


func _shield(armor: int, red: bool, bypass: bool) -> Kernel:
	route.clear()
	var roster := [802, 3, 5, 10, 1, 4, 6, 12]
	var cards: Array = []
	for i in 84:
		cards.append(["club", 5, "chitu"])
	cards[4 * armor] = ["club", 2, "renwang"]
	cards[4 if armor == 0 else 48] = ["heart", 10, "sha"] if red else ["spade", 7, "sha"]
	if bypass:
		cards[0] = ["spade", 6, "qinggang"]
	var state := Kernel.new()
	if not _require(state.start_military_hero_batch(278, Heroes.key(roster[0]), Army.EIGHT, {
			"heroes": roster.map(func(id: int) -> String: return Heroes.key(id)),
			"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"],
			"deck": cards}, Heroes.REVISION_B5_V1), "valid reproducible Army8 fixture"):
		return null
	_app._new_table()
	_session._begin_live(state, Army.EIGHT)
	_session._timer.stop()
	for i in 5:
		await process_frame
	var until := Time.get_ticks_msec() + 3000
	while _app._table._opening != null and Time.get_ticks_msec() < until:
		await process_frame
	return state


func _block(tag: String, owner: int, red: bool, bypass: bool, mute: bool) -> void:
	var state := await _shield(owner, red, bypass)
	if state == null:
		return
	if bypass and (not _to_play(state, 0) or not _submit(state, 0, "use", 0)):
		return
	if not _to_play(state, owner) or not _submit(state, owner, "use", 4 * owner):
		return
	_require(not _active("renwang") and _app._battle_audio._equip_fx.playing
		and _app._battle_audio._equip_fx.stream.resource_path.ends_with("/raw_equip.mp3"),
		tag + " independent generic equip landing, no Renwang cue")
	var attacker := 1 - owner
	if not _to_play(state, attacker):
		return
	var hp := int(state.view_for(0).players[owner].hp)
	if mute:
		Prefs.live().choose_audio_level("effects", 0)
	if not _submit(state, attacker, "use", 4 if owner == 0 else 48, owner):
		return
	var blocked := not red and not bypass
	if not blocked and state.waiting_seat() == owner and not _submit(state, owner, "pass"):
		return
	var activates := _weapon_triggers("renwang", state)
	var disallowed := _events(state, func(e: Dictionary) -> bool:
		return e.kind == "card_ineffective" and e.get("skill") == "renwang")
	var accepted := activates.size() == int(blocked) and disallowed.size() == int(blocked)
	if blocked and accepted:
		accepted = (int(activates[0].actor) == owner and int(disallowed[0].target) == owner
			and int(activates[0].seq) < int(disallowed[0].seq))
	_require(accepted and int(state.view_for(0).players[owner].hp) == hp - int(not blocked),
		tag + " accepted block requires the exact public defense with no damage")
	if not blocked or _baseline:
		_require(not _active("renwang"), tag + " no audio or clip from this path")
	elif mute:
		var lane := _app._battle_audio._equip_triggers.get("renwang") as AudioStreamPlayer
		var holder: Node2D = _app._table._equip_trigger_fx
		var clip := holder.get_child(0) as AnimatedSprite2D if holder != null and holder.get_child_count() == 1 else null
		_require((lane == null or not lane.playing) and clip != null, tag + " effects mute keeps truthful optional visuals")
	else:
		var holder: Node2D = _app._table._equip_trigger_fx
		var clip := holder.get_child(0) as AnimatedSprite2D if holder != null and holder.get_child_count() == 1 else null
		_require(clip != null and clip.sprite_frames.get_frame_count(&"default") == 24,
			tag + " uses configured 24 of the 26 source atlas frames")
		await _verify_av("renwang", owner, tag)
		_observe_restored(state, "renwang")
	Prefs.live().choose_audio_level("effects", 100)
	_record(state, tag, "renwang", int(blocked), {"owner":owner,"blocked":blocked,
		"audio_or_visual_absent":_baseline or not blocked,"exact_ineffective_events":disallowed})
	_done += 1
