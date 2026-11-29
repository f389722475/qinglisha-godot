extends "res://tests/test_native_stock_damage_timing_live.gd"
## Real Army8 stock cards, with no injected HP, equipment, or presentation events.
var _blast_cases: Array[Dictionary] = []
var _at_lead := {}


func _watch_blasts(state: Kernel) -> void:
	_observe(state)
	_at_lead.clear()
	var arena := _app._table
	arena.source_timed_hit_started.connect(func(seq: int, seat: int) -> void:
		var cue: Variant = arena._wine_hits.get(seat)
		_at_lead[seq] = {
			"has_blast": is_instance_valid(cue) and cue.is_visible_in_tree(),
			"has_ray": is_instance_valid(cue) and cue._ray.visible,
			"source": cue.source if is_instance_valid(cue) else -1,
			"hp": _hp(seat)
		})


func _await_blasts(state: Kernel, card: String, label: String, expect: Array, motion: bool) -> void:
	var hits := _hits(state, card)
	if not _require(hits.size() == expect.size(), label + " exact real damage receipt count"):
		return
	for i in hits.size():
		var event: Dictionary = hits[i]
		_require([event.target, event.amount] == expect[i], label + " equipment and element damage amount")
	_require(Replay.validate_replay(state.replay_record()).ok and state.audit_zones().is_empty(), label + " replay and conservation")
	var traces := {}
	var limit := Time.get_ticks_msec() + 2750
	var peak := -200.0
	while Time.get_ticks_msec() < limit:
		await process_frame
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(_hit_meter, 0))
		for event: Dictionary in hits:
			var target := int(event.target)
			var blast: Variant = _app._table._wine_hits.get(target)
			if motion and not traces.has(target) and is_instance_valid(blast) and blast._number.visible \
					and blast._number.modulate.a > 0.32:
				var number: Variant = blast._number
				var damage := str(-int(event.amount))
				var glyphs: Array[int] = []
				for child in number.get_children():
					if child is Sprite2D and child.visible and child.texture is AtlasTexture:
						var region: Rect2 = child.texture.region
						glyphs.append(int(region.position.x / 87.0) + 5 * int(region.position.y / 112.0))
				var expected_glyphs: Array[int] = [0]
				for digit: String in damage.substr(1):
					expected_glyphs.append(1 + int(digit))
				_require(glyphs == expected_glyphs and is_equal_approx(number.scale.x, 0.6 + 0.1 * (int(event.amount) - 2)),
					label + " source glyphs and scaling for " + damage)
				traces[target] = {"glyphs": glyphs, "amount": event.amount, "alpha": number.modulate.a}
				await _shot("%s-%d" % [label, event.amount])
		if motion and traces.size() == hits.size() and _sound.size() >= hits.size() and peak > -70.0:
			break
		if not motion and peak > -70.0:
			break
	var receipts: Array = []
	for event: Dictionary in hits:
		var seq := int(event.seq)
		var lp: Dictionary = _at_lead.get(seq, {})
		var hp: Dictionary = _pip.get(seq, {})
		var audio: Dictionary = _sound.get(seq, {})
		if motion:
			var delta := int(hp.get("at", -4000)) - int(_lead.get(seq, {}).get("at", 0))
			_require(lp.get("has_blast", false) and lp.get("source", -1) == int(event.actor)
				and lp.get("has_ray") == (event.actor != event.target)
				and traces.has(event.target), label + " distinct source/recipient and number at impact, no self ray")
			_require(delta >= 297 and delta <= 530 and absi(int(hp.get("at", 0)) - int(audio.get("at", -2000))) < 40
				and "raw_hit_huo2.mp3" in audio.get("new_asset", []),
				label + " fire HP and heavy sound continue on the configured beat")
		else:
			_require(lp.is_empty() and not _app._table._wine_hits.has(int(event.target)),
				label + " no ray or number when motion is off")
		receipts.append({"event":event,"start":lp,"hp":hp,"audio":audio,"number":traces.get(event.target,{})})
	_require(peak > -70.0, label + " readable non-silent original fire effect on WASAPI")
	_blast_cases.append({"case":label,"hits":receipts,"peak":peak})


func _vine_fire(motion: bool) -> void:
	Prefs.live().choose_motion("full" if motion else "off")
	var state := await _fixture(15, {0:["club",2,"tengjia"],1:["heart",9,"tao"],
		4:["heart",2,"huogong"],5:["heart",6,"tao"]})
	if state == null or not _to_play(state,0) or not _submit(state,0,"use",0,0) \
			or not _submit(state,0,"end") or not _to_play(state,1): return
	if not _submit(state,1,"use",4,0) or not _submit(state,0,"reveal",1): return
	await _settle_moves()
	_watch_blasts(state)
	if not _submit(state,1,"discard",5): return
	await _await_blasts(state,"huogong","fire-vine" if motion else "fire-vine-static",[[0,2]],motion)


func _wine_vine_chain() -> void:
	Prefs.live().choose_motion("full")
	var state := await _fixture(15, {0:["club",2,"tengjia"],1:["club",12,"tiesuo"],4:["spade",9,"jiu"],
		5:["heart",7,"sha","fire"],6:["spade",2,"tengjia"]})
	if state == null or not _to_play(state,0) or not _submit(state,0,"use",0,0): return
	var pair: Dictionary = {}
	for option: Dictionary in state.view_for(0).decision.options:
		if option.effective == "tiesuo" and option.get("targets",[]) == [0,1]:
			pair = option
			break
	if not _choose(state,0,pair,"use original 2-target chain") or not _submit(state,0,"end") \
			or not _to_play(state,1) or not _submit(state,1,"use",6,1) \
			or not _submit(state,1,"use",4,1): return
	await _settle_moves()
	_watch_blasts(state)
	if not _submit(state,1,"use",5,0): return
	if state.view_for(0).decision.get("kind") == "jianxiong" and not _submit(state,0,"pass"): return
	var hits := _hits(state,"sha")
	if hits.size()!=2:
		print("CHAIN DIAGNOSTIC: ", JSON.stringify({"view":state.view_for(0).decision,
			"waiting":state.waiting_seat(),"events": state.view_for(0).events.slice(-13),
			"links":state.view_for(0).players.map(func(s: Dictionary) -> Array: return [s.hp,s.linked])}))
	_require(hits.size()==2 and hits[0].get("wine_boost",0)==1 and hits[1].get("chain_from",-1)==0
		and not hits[1].has("wine_boost"), "only initial Sha was wine boosted; actual damage transfers")
	await _await_blasts(state,"sha","wine-vine-chain",[[0,3],[1,4]],true)


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name()=="Windows" and AudioServer.get_driver_name()=="WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(), "real isolated renderer and audio"):
		quit(2)
		return
	root.size = Vector2i(1600,900)
	Prefs.live().choose_audio_level("music",0)
	Prefs.live().choose_audio_level("voice",0)
	Prefs.live().choose_audio_level("effects",100)
	AudioServer.set_bus_mute(0,true)
	AudioServer.add_bus()
	_hit_meter = AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(_hit_meter,"BlastMeter")
	_app = Demo.instantiate() as App
	root.add_child(_app)
	_app._battle_audio._hit_fx.bus = "BlastMeter"
	_app._battle_audio._thunder_fx.bus = "BlastMeter"
	_app._battle_audio.child_entered_tree.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer and String(node.name).begins_with("HitFxOverlap"):
			node.bus = "BlastMeter")
	_session = _app._session
	_session.changed.connect(func(_v:Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	await _vine_fire(true)
	await _wine_vine_chain()
	await _vine_fire(false)
	_require(_blast_cases.size()==3,"three real combat/settings cases")
	var file := FileAccess.open(_out.path_join("receipt.json"),FileAccess.WRITE)
	if file==null:
		quit(2)
		return
	file.store_string(JSON.stringify({"pass":not failed,"cases":_blast_cases},"  "))
	file.close()
	_session.stop()
	print("NATIVE_STOCK_HEAVY_HIT cases=%d pass=%s" % [_blast_cases.size(),not failed])
	quit(int(failed))

