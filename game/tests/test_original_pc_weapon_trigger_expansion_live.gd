extends "res://tests/test_original_pc_equip_triggers_live.gd"
## Keep the exact same live route as the existing equipment tests, including a trigger-only WASAPI meter.


func _weapon_match(rows: Dictionary) -> Kernel:
	var ids := [802, 3, 5, 10, 1, 4, 6, 12]
	var cards: Array = []
	for i in 84:
		cards.append(rows.get(i, ["club", 5, "chitu"]))
	var state := Kernel.new()
	if not _require(state.start_military_hero_batch(278, Heroes.key(ids[0]), Army.EIGHT, {
		"heroes": ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"],
		"deck": cards,
	}, Heroes.REVISION_B5_V1), "fixed Army8 weapon expansion match starts"):
		return null
	_app._new_table()
	_session._begin_live(state, Army.EIGHT)
	_session._timer.stop()
	for i in 5:
		await process_frame
	var deadline := Time.get_ticks_msec() + 4000
	while _app._table._opening != null and Time.get_ticks_msec() < deadline:
		await process_frame
	return state


func _fan(use: bool) -> void:
	route.clear()
	var key := "zhuque"
	var tag := key + ("-accepted" if use else "-declined")
	var s := await _weapon_match({0:["diamond",12,key],1:["club",7,"sha"]})
	if s == null or not _to_play(s, 0) or not _submit(s, 0, "use", 0):
		return
	await create_timer(0.45).timeout
	if not _submit(s, 0, "use", 1, 1):
		return
	_require(s.view_for(0).decision.kind == "fan_change" and _weapon_triggers(key, s).is_empty() and not _active(key), tag + " landing/prompt alone is silent")
	if not _submit(s, 0, "invoke" if use else "pass"):
		return
	if use:
		await _verify_av(key, 0, tag)
		_observe_restored(s, key)
	else:
		_require(not _active(key), tag + " passing makes no clip/cue")
	var hits := _events(s, func(e: Dictionary) -> bool: return e.kind == "damage" and e.target == 1)
	var nature := String(hits[0].get("nature", "")) if hits.size() == 1 else "missing"
	_require(nature == ("fire" if use else ""), tag + " resulting damage nature is correct: " + nature)
	_record(s, tag, key, int(use), {"nature":nature})


func _blade(use: bool) -> void:
	route.clear()
	var key := "qinglong"
	var tag := key + ("-accepted" if use else "-declined")
	var s := await _weapon_match({0:["spade",5,key],1:["club",7,"sha"],2:["spade",8,"sha","thunder"],4:["heart",2,"shan"]})
	if s == null or not _to_play(s, 0) or not _submit(s, 0, "use", 0):
		return
	await create_timer(0.45).timeout
	if not _submit(s, 0, "use", 1, 1) or not _submit(s, 1, "respond", 4):
		return
	_require(s.view_for(0).decision.kind == "blade_retry" and _weapon_triggers(key, s).is_empty() and not _active(key), tag + " played Dodge, retry offered but not played")
	if not _submit(s, 0, "use_sha" if use else "pass", 2 if use else -10000):
		return
	if use:
		await _verify_av(key, 0, tag)
		_observe_restored(s, key)
	else:
		_require(not _active(key), tag + " passing makes no clip/cue")
	var hits := _events(s, func(e: Dictionary) -> bool: return e.kind == "damage" and e.target == 1)
	_require(hits.size() == int(use) and (not use or hits[0].nature == "thunder"), tag + " only accepted retry deals thunder damage")
	_record(s, tag, key, int(use), {"damage":hits.size()})


func _bow(use: bool) -> void:
	route.clear()
	var key := "qilin"
	var tag := key + ("-accepted-seat1" if use else "-declined-seat1")
	var s := await _weapon_match({0:["club",5,"dilu"],4:["heart",5,key],5:["club",7,"sha"]})
	if s == null or not _to_play(s, 0) or not _submit(s, 0, "use", 0) or not _to_play(s, 1) or not _submit(s, 1, "use", 4):
		return
	await create_timer(0.45).timeout
	if not _submit(s, 1, "use", 5, 0):
		return
	_require(s.view_for(1).decision.kind == "bow_mount" and _weapon_triggers(key, s).is_empty() and not _active(key), tag + " mount offer is silent")
	if not _submit(s, 1, "remove_defensive_mount" if use else "pass"):
		return
	if use:
		await _verify_av(key, 1, tag)
		_observe_restored(s, key)
	else:
		_require(not _active(key), tag + " passing makes no clip/cue")
	var hits := _events(s, func(e: Dictionary) -> bool: return e.kind == "damage" and e.target == 0)
	_require(hits.size() == 1 and hits[0].amount == 1 and s.view_for(1).players[0].defensive_mount.is_empty() == use,
		tag + " bow removes the mount only when confirmed and still hits")
	_record(s, tag, key, int(use), {"damage":hits.size(), "mount_removed":s.view_for(1).players[0].defensive_mount.is_empty()})


func _knife(empty_hand: bool) -> void:
	route.clear()
	var key := "guding"
	var tag := key + ("-empty-seat0" if empty_hand else "-holding-seat0")
	var s := await _weapon_match({4:["spade",1,key],5:["club",7,"sha"]})
	if s == null or not _to_play(s, 0):
		return
	if empty_hand:
		# Equip every card via the actual request; deplete by replacing the same offensive mount.
		for card: Dictionary in s.view_for(0).hand:
			if not _submit(s, 0, "use", card.id):
				return
	if not _to_play(s, 1) or not _submit(s, 1, "use", 4):
		return
	await create_timer(0.45).timeout
	_require((s.view_for(1).players[0].hand_count == 0) == empty_hand and not _active(key), tag + " measured defender hand and isolated landing")
	if not _submit(s, 1, "use", 5, 0):
		return
	if empty_hand:
		await _verify_av(key, 1, tag)
		_observe_restored(s, key)
	else:
		_require(not _active(key), tag + " nonempty hand keeps trigger silent")
	var hits := _events(s, func(e: Dictionary) -> bool: return e.kind == "damage" and e.target == 0)
	_require(hits.size() == 1 and hits[0].amount == 1 + int(empty_hand), tag + " correct damage for the defender hand state")
	_record(s, tag, key, int(empty_hand), {"damage":hits[0].amount if not hits.is_empty() else -1})


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
		and "--isolated-prefs" in args and _out.is_absolute_path(), "native Windows/WASAPI and isolated prefs"):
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
		if node is AudioStreamPlayer and String(node.name).begins_with("EquipTrigger_"):
			node.bus = "EquipTriggerMeter")
	_session = _app.get_node("MatchSession") as Session
	_app._rule_mode = Army.EIGHT
	await _fan(true)
	await _fan(false)
	await _blade(true)
	await _blade(false)
	await _bow(true)
	await _bow(false)
	await _knife(true)
	await _knife(false)
	_require(results.size() == 8 and _av.size() == 4, "8 actual rule cases and all 4 audible clips")
	var file := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify({"mode":Army.EIGHT,"driver":AudioServer.get_driver_name(),
		"cases":results,"av":_av,"ok":not failed}, "  "))
	file.close()
	_session.stop()
	print("WEAPON_TRIGGER_EXPANSION_LIVE mode=", Army.EIGHT, " cases=", results.size(), " av=", _av.size(), " ok=", not failed)
	quit(1 if failed else 0)
