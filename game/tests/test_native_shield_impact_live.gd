extends "res://tests/test_native_death_hit_order_live.gd"
## Tests the production Army8 snapshot, clothes-independent paint, real Spine and WASAPI.
const ArmorRules := preload("res://rules/pc_native_mougong_armor_rules.gd")
const Edit := preload("res://content/pc_material_edit.gd")
var _shield_trace: Array[Dictionary] = []
var _results: Array[Dictionary] = []
var _peak := -200.0
var _meter_shield := -1


func _badge(seat: int) -> Node2D:
	var paper: Control = _app._table._layout_seats[seat].paper
	return paper.find_child("SourceShield", true, false) as Node2D


func _view_count(kind: String, seat: int, seq := -1) -> Dictionary:
	var badge := _badge(seat)
	var paper: Control = _app._table._layout_seats[seat].paper
	var numbers := paper.find_child("NumericHealth", true, false) as CanvasItem
	var combat: Dictionary = _session.current_view().players[seat]
	return {"kind":kind,"seq":seq,"seat":seat,"at":Time.get_ticks_msec(),"frame":Engine.get_process_frames(),
		"numeric":numbers != null and numbers.visible,
		"shown_shield": int(badge.get("value")) if badge != null and badge.is_visible_in_tree() else 0,
		"track":String(badge.get("track")) if badge != null else "",
		"source_event":String(badge.get("last_event")) if badge != null else "",
		"rule_shield":int(combat.get("shield",0)),"rule_hp":int(combat.hp),
		"shown_hp":int(paper.get("_paint_hp")) if numbers != null else _paint(seat).hp}


func _observe_shield(seat: int) -> void:
	_shield_trace.clear()
	_app._battle_audio._stop_pc_hits()
	_peak = -200.0
	var t := _app._table
	t.source_timed_hit_started.connect(func(seq:int, s:int) -> void:
		if s == seat: _shield_trace.append(_view_count("strike", s, seq)))
	t.source_hit_played.connect(func(seq:int, s:int, _pip:int) -> void:
		if s == seat: _shield_trace.append(_view_count("hp-loss", s, seq)))
	if t.has_signal("source_shield_changed"):
		t.connect("source_shield_changed", func(seq:int, s:int, _next:int) -> void:
			if s == seat: _shield_trace.append(_view_count("shield-change", s, seq)))
	if t.has_signal("source_hp_loss_played"):
		t.connect("source_hp_loss_played", func(seq:int, s:int, _pip:int) -> void:
			if s == seat: _shield_trace.append(_view_count("pay-hp", s, seq)))
	t.ordered_card_damage.connect(func(e:Dictionary) -> void:
		if int(e.get("target",-1)) != seat: return
		var row := _view_count("impact-audio", seat, int(e.seq))
		var lanes: Array = [_app._battle_audio._hit_fx, _app._battle_audio._thunder_fx]
		lanes.append_array(_app._battle_audio._hit_overflow)
		row.paths = lanes.filter(func(player:AudioStreamPlayer) -> bool:
			return player.playing and player.stream != null and player.get_playback_position() < 0.09).map(
				func(player:AudioStreamPlayer) -> String: return player.stream.resource_path.get_file())
		_shield_trace.append(row))


func _find_kind(kind: String) -> Dictionary:
	for row: Dictionary in _shield_trace:
		if row.kind == kind: return row
	return {}


func _combat(mixed: bool, motion: bool) -> void:
	var tag := "wine-and-shield" if mixed else ("shield-only" if motion else "shield-static")
	Prefs.live().choose_motion("full" if motion else "off")
	var cards := {0: ["spade",7,"sha"], 1: ["club",9,"jiu"]}
	var state := await _fixture(15, cards, 0, {1:645})
	if state == null or not _to_play(state, 0): return
	if mixed and not _submit(state, 0, "use", 1, 0): return
	_observe_shield(1)
	var initial := _view_count("round-start", 1)
	_shield_trace.append(initial)
	var hp := int(initial.rule_hp)
	_require(initial.rule_shield == 1 and initial.shown_shield == 1 and initial.numeric
		and initial.track == ("play2" if motion else ""), tag + " expected real initial badge and original numerical health")
	if motion and not mixed: await _shot("01-shield")
	if not _submit(state, 0, "use", 0, 1): return
	var accepted := _view_count("authority", 1)
	_shield_trace.append(accepted)
	_require(accepted.rule_shield == 0 and accepted.rule_hp == hp-int(mixed)
		and accepted.shown_shield == int(motion), tag + " real authority before presentation")
	var hit := _events(state, func(e: Dictionary) -> bool:
		return e.kind == "damage" and e.get("target",-1)==1 and e.get("card","")=="sha")
	if not _require(hit.size()==1 and hit[0].shield_absorbed==1 and hit[0].hp_loss==int(mixed),
		tag + " one actual committed hit, no mocked absorb"): return
	var until := Time.get_ticks_msec() + 2100
	var during := false
	var saw_marker := false
	while Time.get_ticks_msec() < until:
		await process_frame
		var now := _view_count("frame", 1)
		if not during and now.track == "play1":
			during = true
			_require(now.numeric, tag + " native reduce track retains ribbon until finished")
			if not mixed: await _shot("02-shield-break")
		if now.source_event != "" and not saw_marker:
			saw_marker = true
			_shield_trace.append(_view_count("authored-count",1))
		if not now.numeric and _peak > -67.0 and (not motion or not _find_kind("impact-audio").is_empty()):
			break
	var after := _view_count("settled", 1)
	_shield_trace.append(after)
	_require(after.shown_shield==0 and not after.numeric and after.shown_hp == hp-int(mixed)
		and _peak > -67.0, tag + " clears badge, resumes correct pips and is not silent")
	if motion:
		var cut := _find_kind("shield-change")
		var slash := _find_kind("strike")
		var sound := _find_kind("impact-audio")
		var lost := _find_kind("hp-loss")
		_require(not cut.is_empty() and cut.track=="play1" and not slash.is_empty() and slash.shown_shield==1
			and int(cut.get("at",0)) - int(slash.get("at",0)) >= 148 and during and saw_marker
			and sound.get("seq",-1)==int(hit[0].seq)
			and ("raw_hit_new2.mp3" if mixed else "raw_hit_shield_normal.mp3") in sound.get("paths",[])
			and (not lost.is_empty()) == mixed,
			tag + " strike -> actual shield track, correct sound and no spurious HP flash")
	else:
		_require(not during and _find_kind("shield-change").is_empty(), tag + " static mode has no stale shield clip")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, tag + " deterministic rules/zones")
	_results.append({"case":tag,"peak":_peak,"receipt":_shield_trace.duplicate(true)})


func _gain() -> void:
	Prefs.live().choose_motion("full")
	var state := await _fixture(644, {0:["club",8,"sha"]})
	if state == null: return
	for _i in 8:
		var actor := state.waiting_seat()
		if actor != 0: break
		var ask: Dictionary = state.view_for(actor).decision
		if ask.get("kind") == ArmorRules.ASK and ask.get("stage") == "ku_gift": break
		if not _submit(state, actor, "pass"): return
	var d: Dictionary = state.view_for(0).decision
	if not _require(d.get("kind") == ArmorRules.ASK and d.get("stage") == "ku_gift",
		"native play phase opens the actual Ku Rou request"): return
	_observe_shield(0)
	var materials: Array[int] = [0]
	if not _require(_commit(state,0,d,Edit.option_id(materials,2)), "real 苦肉 submits legal selected material and recipient"):
		return
	var until := Time.get_ticks_msec() + 2500
	var changing := false
	var key := ""
	while Time.get_ticks_msec() < until:
		await process_frame
		var cue := _view_count("frame",0)
		changing = changing or cue.track == "play"
		if cue.track == "play" and cue.source_event != "": key = cue.source_event
		if cue.track=="play2" and cue.shown_shield==2: break
	var end := _view_count("settled",0)
	var applied := _find_kind("shield-change")
	var paid := _find_kind("pay-hp")
	_require(changing and key != "" and end.rule_shield == 2 and end.shown_shield == 2
		and end.track == "play2" and end.numeric and not applied.is_empty() and not paid.is_empty()
		and int(paid.get("seq",0)) < int(applied.get("seq",0)),
			"native gain uses authored play then play2, after real HP cost")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, "gain recorded without changing game law")
	await _shot("03-shield-gain")
	Prefs.live().choose_motion("off")
	await process_frame
	var stopped := _view_count("reduced",0)
	_require(stopped.shown_shield==2 and stopped.track.is_empty() and stopped.numeric,
		"disabling motion leaves correct shield/HP but stops the idle Spine")
	Prefs.live().choose_motion("full")
	await process_frame
	var resumed := _view_count("re-enabled",0)
	_require(resumed.shown_shield==2 and resumed.track=="play2" and resumed.numeric,
		"re-enabling motion resumes original idle without another gain")
	_results.append({"case":"kurou-shield-gain","track_event":key,"receipt":_shield_trace.duplicate(true),
		"settled":end,"stopped":stopped,"resumed":resumed})


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _out=arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name()=="Windows" and AudioServer.get_driver_name()=="WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(), "Windows/WASAPI isolated run"):
		quit(2)
		return
	root.size = Vector2i(1600,900)
	var prefs := Prefs.live()
	prefs.choose_audio_level("music",0)
	prefs.choose_audio_level("voice",0)
	prefs.choose_audio_level("effects",100)
	AudioServer.set_bus_mute(0,true)
	AudioServer.add_bus()
	_meter_shield=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(_meter_shield,"ShieldHitMeter")
	_app=Demo.instantiate() as App
	root.add_child(_app)
	_app._battle_audio._hit_fx.bus="ShieldHitMeter"
	_app._battle_audio._thunder_fx.bus="ShieldHitMeter"
	_app._battle_audio.child_entered_tree.connect(func(n:Node) -> void:
		if n is AudioStreamPlayer and n.name.begins_with("HitFxOverlap"): n.bus="ShieldHitMeter")
	process_frame.connect(func() -> void:
		_peak = maxf(_peak, AudioServer.get_bus_peak_volume_left_db(_meter_shield,0)))
	_session=_app._session
	_session.changed.connect(func(_v:Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode=Army.EIGHT
	await _combat(false,true)
	await _combat(true,true)
	await _combat(false,false)
	await _gain()
	_require(_results.size()==4,"four real combat/cost/settings branches")
	var file:=FileAccess.open(_out.path_join("receipt.json"),FileAccess.WRITE)
	if file==null:
		quit(2)
		return
	file.store_string(JSON.stringify({"pass":not failed,"cases":_results,"audio":AudioServer.get_driver_name(),
		"driver":RenderingServer.get_current_rendering_driver_name()}, "  "))
	file.close()
	_session.stop()
	print("PC_NATIVE_SHIELD cases=%d pass=%s" % [_results.size(),not failed])
	quit(int(failed))
