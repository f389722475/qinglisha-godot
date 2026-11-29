extends "res://tests/test_native_hand_moves_and_cast_live.gd"
## Real fixed-deck Army8 requests over DemoMatch/MatchSession; no manufactured event signals.
var _ticks: Array[Dictionary] = []
var _checks: Array[Dictionary] = []
var _meter_damage := -1
var _last_diagnostics: Array = []


func _scene(hero: int, source_hp: int, target_hp: int, type: String) -> Kernel:
	var roster := [hero, 8, 9, 10, 11, 4, 6, 13]
	var deck: Array = []
	for index in 89:
		deck.append(["club", 5, "chitu"])
	deck[0] = ["spade", 7, type]
	if type == "nanman":
		deck[8] = ["club", 7, "sha"]
	var state := Kernel.new()
	if not _require(state.start_military_hero_batch(278, Heroes.key(hero), Army.EIGHT, {
		"heroes": roster.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"],
		"deck": deck, "hp": [source_hp, target_hp, 4, 4, 4, 4, 4, 4],
	}, Heroes.REVISION_B5_V1), "valid fixed rules/deck"):
		return null
	_session.stop()
	_app._new_table()
	_session._begin_live(state, Army.EIGHT)
	_session._timer.stop()
	for frame in 7:
		await process_frame
	var until := Time.get_ticks_msec() + 4200
	while _app._table._opening != null and Time.get_ticks_msec() < until:
		await process_frame
	return state


func _paint(seat: int) -> Dictionary:
	var paper = _app._table._layout_seats[seat].paper
	return {"gray": paper._base.material.get_shader_parameter(&"defeated"),
		"stamp": paper._stamp.visible, "asset": paper._stamp.texture.resource_path.get_file() if paper._stamp.texture != null else "",
		"bar": paper._hp_bar.visible, "hp": paper._hp_fills.filter(func(pip: Sprite2D) -> bool: return pip.visible).size()}


func _mark(name: String, seq: int, seat: int, more := {}) -> void:
	_ticks.append({"kind":name, "seq":seq, "seat":seat, "ms":Time.get_ticks_msec(), "frame":Engine.get_process_frames(),
		"logical_alive":_session.current_view().players[seat].alive, "paint":_paint(seat), "extra":more})


func _observe() -> void:
	_ticks.clear()
	_last_diagnostics.clear()
	_app._battle_audio._stop_pc_hits()
	var t := _app._table
	t.source_timed_hit_started.connect(func(seq: int, seat: int) -> void:
		var group: Node = t._sha_layer.get_node_or_null("SourceGroupHit_%d_%d" % [seat, seq])
		var slash: Variant = t._hit_nodes.get(seat)
		_mark("lead", seq, seat, {"group": group != null and group.visible, "slash": slash != null and slash.visible}))
	t.source_hit_played.connect(func(seq: int, seat: int, pip: int) -> void:
		_mark("hit", seq, seat, {"pip": pip}))
	t.ordered_card_damage.connect(func(event: Dictionary) -> void:
		var audio := _app._battle_audio
		var lanes: Array = [audio._hit_fx, audio._thunder_fx]
		lanes.append_array(audio._hit_overflow)
		var started := lanes.filter(func(player: AudioStreamPlayer) -> bool:
			return player.playing and player.stream != null and player.get_playback_position() < 0.08)
		_mark("sound", int(event.seq), int(event.get("target",event.get("actor",-1))), {"files":started.map(
			func(player: AudioStreamPlayer) -> String: return player.stream.resource_path.get_file())}))
	if t.has_signal("source_hp_loss_played"):
		t.connect("source_hp_loss_played", func(seq: int, seat: int, pip: int) -> void:
			var fx: Sprite2D = t.get("_life_break_nodes").get(seat)
			_mark("loss", seq, seat, {"pip":pip, "asset":fx.texture.resource_path.get_file(), "visible":fx.visible}))
	if t.has_signal("ordered_death"):
		t.connect("ordered_death", func(event: Dictionary) -> void:
			var voice := _app._battle_audio.voice
			var effect: AudioStreamPlayer = _app._battle_audio.get("_death_fx")
			_mark("death", int(event.seq), int(event.actor), {"voice": voice.stream.resource_path if voice.playing and voice.stream != null else "", "sfx": effect.stream.resource_path.get_file() if effect.playing and effect.stream != null else ""}))


func _one(kind: String, seat: int) -> Dictionary:
	for tick in _ticks:
		if tick.kind == kind and tick.seat == seat:
			return tick
	return {}


func _wait_feedback(seat: int, dying: bool, stem := "") -> float:
	var peak := -200.0
	var until := Time.get_ticks_msec() + 2650
	var shot := stem.is_empty()
	while Time.get_ticks_msec() < until:
		await process_frame
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(_meter_damage, 0))
		var lead := _one("lead", seat)
		var hit := _one("hit", seat)
		if not shot and not lead.is_empty() and hit.is_empty():
			shot = true
			await _shot(stem + "-impact")
		if (not dying or not _one("death", seat).is_empty()) and not hit.is_empty() and peak > -65.0:
			break
	return peak


func _assert_death(seat: int, stem: String, peak: float) -> void:
	var lead := _one("lead", seat)
	var hit := _one("hit", seat)
	var audio := _one("sound", seat)
	var death := _one("death", seat)
	var ms := int(hit.get("ms", 0)) - int(lead.get("ms", 0))
	_require(not lead.is_empty() and not lead.logical_alive and not lead.paint.gray and lead.paint.hp == 1,
		stem + " already dead in rules while the colored portrait still shows the prior health")
	_require(not hit.is_empty() and ms >= 148 and ms <= 375 and not hit.paint.gray and hit.paint.hp == 0 and hit.paint.bar,
		stem + " goes from attack to final HP and flash without a premature stamp")
	_require(not audio.is_empty() and audio.seq == hit.get("seq", -1) and peak > -65.0,
		stem + " matching non-silent hurt sound")
	_require(not death.is_empty() and death.paint.gray and death.paint.stamp and not death.paint.bar
		and death.frame > int(hit.get("frame", -1)) and death.extra.sfx == "dead.mp3",
		stem + " death stamp and native death sound start after the impact frame")


func _lethal(motion: String, group: bool) -> void:
	Prefs.live().choose_motion(motion)
	var tag := "lethal-" + ("nanman" if group else "sha") + "-" + motion
	var state := await _scene(15, 4, 1, "nanman" if group else "sha")
	if state == null or not _to_play(state, 0):
		return
	_observe()
	if not _submit(state, 0, "use", 0, 0 if group else 1):
		return
	# Real rescue prompts are passed, while Nanman seat 2 responds with its own Sha.
	for i in 50:
		if state.waiting_seat() < 0 or (state.waiting_seat() == 0 and state.view_for(0).decision.kind == "play"):
			break
		var who := state.waiting_seat()
		var d: Dictionary = state.view_for(who).decision
		if group and who == 2 and not _find(state, who, "respond", "", 8).is_empty():
			if not _submit(state, who, "respond", 8): return
		elif not _submit(state, who, "pass"):
			return
	var alive: bool = state.view_for(0).players[1].alive
	var immediate := _paint(1)
	_require(not alive and immediate.gray == (motion != "full"), tag + " authority never waits for presentation")
	var peak := -200.0
	if motion == "full":
		peak = await _wait_feedback(1, true, tag)
		_assert_death(1, tag, peak)
		await _shot(tag + "-stamp")
		if group:
			var until := Time.get_ticks_msec() + 3700
			while _app._table._impact_drain_active and Time.get_ticks_msec() < until:
				await process_frame
			var damage := _events(state, func(e: Dictionary) -> bool: return e.kind == "damage" and e.get("card") == "nanman")
			_require(damage.size() == 6 and _one("lead",1).get("extra",{}).get("group",false)
				and damage.all(func(e: Dictionary) -> bool: return _ticks.any(func(t: Dictionary) -> bool:
					return t.kind == "hit" and t.seq == e.seq))
				and _one("hit", 2).is_empty(), tag + " each of six real damage recipients gets its own cue; response gets none")
	else:
		await process_frame
		_require(immediate.stamp and _ticks.is_empty(), tag + " reduced motion skips presentation queue")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, tag + " legal tape and zones")
	_checks.append({"case":tag,"peak_db":peak,"timeline":_ticks.duplicate(true),"publications":_last_diagnostics.duplicate(true)})


func _skill() -> void:
	Prefs.live().choose_motion("full")
	var state := await _scene(34, 3, 4, "qinggang")
	if state == null or not _to_play(state, 0):
		return
	_observe()
	if not _submit(state, 0, "pc_use_hero_skill") or not _submit(state, 0, "hp_cost") 			or not _submit(state, 0, "select_target", -1, 1):
		return
	var peak := await _wait_feedback(1, false)
	var loss := _one("loss", 0)
	var lead := _one("lead", 1)
	var hit := _one("hit", 1)
	var sound := _one("sound", 0)
	var damage := _events(state, func(e: Dictionary) -> bool: return e.kind == "damage" and e.get("card") == "qiangxi")
	var own_loss := _events(state, func(e: Dictionary) -> bool: return e.kind == "hp_loss" and e.get("card") == "qiangxi")
	_require(damage.size() == 1 and own_loss.size() == 1 and not loss.is_empty() and loss.extra.asset == "life-break-strip.png"
		and loss.extra.visible and loss.paint.hp == 2 and loss.ms <= int(lead.get("ms",0)),
		"native Qiangxi pays a distinct HP loss before the target's damage pose")
	_require(not sound.is_empty() and "raw_hit_old.mp3" in sound.extra.files and peak > -65.0, "original LifeBreak sound")
	_require(not lead.is_empty() and lead.extra.slash and lead.paint.hp == 4 and not hit.is_empty() and hit.paint.hp == 3
		and int(hit.get("ms",0)) - int(lead.get("ms",0)) >= 148, "non-card normal damage gets art, then HP and audio")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, "Qiangxi legal tape and zones")
	_checks.append({"case":"qiangxi","peak_db":peak,"timeline":_ticks.duplicate(true),"publications":_last_diagnostics.duplicate(true)})


func _terminal() -> void:
	Prefs.live().choose_motion("full")
	var state := await _scene(34, 1, 4, "qinggang")
	if state == null or not _to_play(state, 0):
		return
	_observe()
	if not _submit(state, 0, "pc_use_hero_skill") or not _submit(state, 0, "hp_cost") \
			or not _submit(state, 0, "select_target", -1, 1):
		return
	for i in 50:
		if state.waiting_seat() < 0:
			break
		if not _submit(state, state.waiting_seat(), "pass"):
			return
	var table := _app._table
	_require(not state.view_for(0).winner.is_empty() and not table._result.visible,
		"terminal rule commits immediately, but the result overlay does not preempt local death")
	var settled_at := -1
	var until := Time.get_ticks_msec() + 3500
	while Time.get_ticks_msec() < until:
		await process_frame
		if table._result.visible:
			settled_at = Time.get_ticks_msec()
			break
	var loss := _one("loss", 0)
	var death := _one("death", 0)
	_require(not loss.is_empty() and not loss.paint.gray and not death.is_empty() and death.paint.asset == "dead_me.png"
		and death.frame > int(loss.get("frame", -1)) and death.extra.sfx == "dead.mp3"
		and settled_at > int(death.get("ms", 0)), "local LifeBreak, death stamp and sound, then result")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, "terminal rules replay")
	_checks.append({"case":"local-terminal","result_ms":settled_at,"timeline":_ticks.duplicate(true)})


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(), "isolated Windows/WASAPI"):
		quit(2)
		return
	var p := Prefs.live()
	p.choose_audio_level("music", 0)
	p.choose_audio_level("voice", 100)
	p.choose_audio_level("effects", 100)
	AudioServer.set_bus_mute(0, true)
	AudioServer.add_bus()
	_meter_damage = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_meter_damage, "LethalHitMeter")
	_app = Demo.instantiate() as App
	root.add_child(_app)
	var audio := _app._battle_audio
	audio._hit_fx.bus = "LethalHitMeter"
	audio.child_entered_tree.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer and node.name.begins_with("HitFxOverlap"):
			node.bus = "LethalHitMeter")
	_session = _app._session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.changed.connect(func(v: Dictionary) -> void:
		var t := _app._table
		if v.players.size() == 8 and not v.events.is_empty() and v.revision >= 0:
			_last_diagnostics.append({"seq":v.events.back().seq,"hp":v.players[1].hp,
				"alive":v.players[1].alive,"mode":v.mode_id, "decision": v.decision.get("kind", ""),
				"paint":_paint(1),"pending": t.get("_damage_hp_pending").duplicate(true),
				"delta":v.events.slice(-4).map(func(e: Dictionary) -> Array:
					return [e.seq,e.kind,e.get("target",-1),e.get("amount",0)])}))
	_app._rule_mode = Army.EIGHT
	await _lethal("full", false)
	await _lethal("full", true)
	await _skill()
	await _terminal()
	await _lethal("off", false)
	_require(_checks.size() == 5, "five fixed live cases")
	var file := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify({"pass":not failed,"cases":_checks,"display":DisplayServer.get_name(),
		"audio":AudioServer.get_driver_name(),"driver":RenderingServer.get_current_rendering_driver_name()}, "  "))
	file.close()
	_session.stop()
	print("PC_DEATH_HIT_ORDER cases=%d ok=%s" % [_checks.size(), not failed])
	quit(int(failed))
