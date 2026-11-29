extends "res://tests/test_native_stock_damage_timing_live.gd"
## A physical Iron Chain and a physical baseline Sha. Rules stay independent of paint.
var _findings: Array[Dictionary] = []
var _marks: Array[Dictionary] = []


func _chain_ink(seat: int) -> Dictionary:
	var panel: Control = _app._table._layout_seats[seat]
	var clip := panel.find_child("LinkedChains", true, false) as Control
	return {"shown":clip!=null and clip.is_visible_in_tree(),"width":clip.size.x if clip!=null else 0,
		"linked":bool(panel.get("_linked")),"full":float(panel.get("_chain_width"))}


func _both() -> Array[Dictionary]:
	return [_chain_ink(0),_chain_ink(1)]


func _trace_mark(tag: String, seq: int, seat: int) -> void:
	_marks.append({"tag":tag,"seq":seq,"seat":seat,"ink":_both(),"at":Time.get_ticks_usec(),
		"frame":Engine.get_process_frames()})


func _listen(state: Kernel) -> void:
	_marks.clear()
	_observe(state)
	var arena := _app._table
	arena.source_timed_hit_started.connect(func(seq:int,seat:int) -> void: _trace_mark("hit-lead",seq,seat))
	arena.source_hit_played.connect(func(seq:int,seat:int,_pip:int) -> void: _trace_mark("hit-pips",seq,seat))
	arena.ordered_card_damage.connect(func(e:Dictionary) -> void: _trace_mark("hit-audio",int(e.seq),int(e.target)))
	arena.ordered_death.connect(func(e:Dictionary)->void: _trace_mark("death",int(e.seq),int(e.actor)))
	if arena.has_signal("source_link_played"):
		arena.connect("source_link_played",func(seq:int,seat:int,linked:bool) -> void:
			_trace_mark("link-on" if linked else "link-off",seq,seat))


func _mark(tag: String, seq: int) -> Dictionary:
	for row: Dictionary in _marks:
		if row.tag==tag and row.seq==seq: return row
	return {}


func _full_ink(row: Dictionary) -> bool:
	return row.get("shown",false) and row.get("linked",false) and float(row.width) >= float(row.full)-1.0


func _wait_chains() -> void:
	var limit := Time.get_ticks_msec()+1850
	while Time.get_ticks_msec()<limit and not _both().all(_full_ink):
		await process_frame


func _scenario(tag: String, blocked := false, toggle := false) -> void:
	Prefs.live().choose_motion("full")
	var cards: Dictionary = {0:["club",12,"tiesuo"],1:["heart",7,"sha","fire"]}
	if blocked: cards[4]=["heart",2,"shan"]
	var state := await _fixture(299,cards)
	if state==null or not _to_play(state,0): return
	await _settle_moves()
	_listen(state)
	var duo: Dictionary = {}
	for row: Dictionary in state.view_for(0).decision.options:
		if row.effective=="tiesuo" and row.get("targets",[])==[0,1]:
			duo=row
			break
	if not _choose(state,0,duo,"commit the real two-seat Iron Chain"):
		return
	var in_events := _events(state,func(e:Dictionary)->bool: return e.kind=="link_changed" and bool(e.linked))
	_require(in_events.size()==2,"the two linked receipts are committed")
	await _wait_chains()
	_require(_both().all(_full_ink),tag+" chain is genuinely present over both portraits before the hit")
	if not _submit(state,0,"use",1,1): return
	if blocked:
		if not _submit(state,1,"respond",4): return
		await _settle_moves()
		_require(_hits(state,"sha").is_empty() and _both().all(_full_ink)
			and not _marks.any(func(m:Dictionary)->bool:return m.tag=="link-off"),
			"real Dodge produces no unchain; both static properties survive")
	else:
		var hits := _hits(state,"sha")
		var removes := _events(state,func(e:Dictionary)->bool:
			return e.kind=="link_changed" and not e.linked and e.reason=="damage")
		if not _require(hits.size()==2 and removes.size()==2 and hits[0].target==1 and hits[1].target==0
			and hits[0].seq<removes[0].seq and removes[0].seq<hits[1].seq and hits[1].seq<removes[1].seq
			and state.view_for(0).players.slice(0,2).all(func(s:Dictionary)->bool:return not s.linked),
			tag+" committed damage/link-change order is per seat"): return
		var before := _both()
		_require(before.all(_full_ink),tag+" already-resolved snapshots do not hide the chain before visual impacts")
		var limit := Time.get_ticks_msec()+2450
		var captured := false
		var wiped := false
		while Time.get_ticks_msec()<limit:
			await process_frame
			if not captured and not _mark("hit-lead",hits[0].seq).is_empty():
				captured=true
				if toggle:
					Prefs.live().choose_motion("off")
					await process_frame
					_require(_both().all(func(s:Dictionary)->bool:return not s.shown and not s.linked),
						"motion off during the lead clears both holds and snaps to the latest true snapshot")
					Prefs.live().choose_motion("full")
					await process_frame
					break
				await _shot("01-before-first-unchain")
			if not toggle and not wiped:
				var ink := _chain_ink(1)
				if ink.shown and not ink.linked and ink.width>1 and ink.width<ink.full-1:
					wiped=true
					await _shot("02-first-unchain-wipe")
			if not toggle and not _mark("link-off",removes[1].seq).is_empty() and _both().all(
				func(s:Dictionary)->bool:return not s.shown and not s.linked):
				break
		_require(captured and _both().all(func(s:Dictionary)->bool:return not s.shown and not s.linked),tag+" no stale chains remain")
		if toggle:
			_require(not _marks.any(func(m:Dictionary)->bool:return m.tag=="link-off"),
				"changing motion suppresses old queued callbacks even when turned back on")
		else:
			_require(wiped,"the original chain actually contracts across rendered frames")
			for i in hits.size():
				var lead := _mark("hit-lead",hits[i].seq)
				var pips := _mark("hit-pips",hits[i].seq)
				var audio := _mark("hit-audio",hits[i].seq)
				var unchain := _mark("link-off",removes[i].seq)
				var seat := int(hits[i].target)
				_require(not lead.is_empty() and not pips.is_empty() and not audio.is_empty() and not unchain.is_empty()
					and _full_ink(lead.ink[seat]) and _full_ink(pips.ink[seat]) and _full_ink(audio.ink[seat])
					and int(lead.at)<int(pips.at) and int(pips.at)<=int(audio.at) and int(audio.at)<=int(unchain.at)
					and not unchain.ink[seat].linked and unchain.ink[seat].shown
					and (i!=0 or _full_ink(unchain.ink[0])),
					"each recipient retains their chain through impact/audio, then starts their own wipe")
			var hitsound: Dictionary = _sound.get(int(hits[0].seq),{})
			_require("raw_hit_huo.mp3" in hitsound.get("new_asset",[]),"authored fire sound retained")
	_require(Replay.validate_replay(state.replay_record()).ok and state.audit_zones().is_empty(),
		"presentation does not change the actual replay or zones")
	_findings.append({"case":tag,"marks":_marks.duplicate(true),"end":_both()})


func _lethal_link() -> void:
	Prefs.live().choose_motion("full")
	var state := await _fixture(15, {0:["club",2,"tengjia"],1:["club",12,"tiesuo"],4:["spade",9,"jiu"],
		5:["heart",7,"sha","fire"],6:["spade",2,"tengjia"]})
	if state==null or not _to_play(state,0) or not _submit(state,0,"use",0,0): return
	await _settle_moves()
	var pair: Dictionary = {}
	for row: Dictionary in state.view_for(0).decision.options:
		if row.effective=="tiesuo" and row.get("targets",[])==[0,1]:
			pair=row
			break
	if not _choose(state,0,pair,"chain actual recipients before the lethal hit"): return
	await _wait_chains()
	if not _submit(state,0,"end") or not _to_play(state,1) or not _submit(state,1,"use",6,1) \
			or not _submit(state,1,"use",4,1): return
	await _settle_moves()
	_listen(state)
	if not _submit(state,1,"use",5,0): return
	if state.view_for(0).decision.get("kind")=="jianxiong" and not _submit(state,0,"pass"): return
	var kill := _events(state,func(e:Dictionary)->bool:return e.kind=="death" and int(e.actor)==1)
	var hits := _hits(state,"sha")
	if not _require(kill.size()==1 and hits.size()==2 and hits[1].target==1 and int(hits[1].amount)==4
		and not state.view_for(0).players[1].alive and not state.view_for(0).players[1].linked,
		"real linked seat dies; server has already removed the link"): return
	var limit := Time.get_ticks_msec()+3000
	while Time.get_ticks_msec()<limit and _mark("death",kill[0].seq).is_empty():
		await process_frame
	var hit := _mark("hit-pips",hits[1].seq)
	var death := _mark("death",kill[0].seq)
	_require(not hit.is_empty() and _full_ink(hit.ink[1]) and not death.is_empty()
		and int(death.at)>int(hit.at) and not death.ink[1].shown and not death.ink[1].linked,
		"lethal chain remains through the hit and disappears with the death paint, not the snapshot")
	_require(Replay.validate_replay(state.replay_record()).ok and state.audit_zones().is_empty(),
		"lethal stock-card replay is unchanged")
	_findings.append({"case":"lethal-chain","marks":_marks.duplicate(true),"end":_both()})


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _out=arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name()=="Windows" and AudioServer.get_driver_name()=="WASAPI"
		and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(),"isolated real renderer"):
		quit(2)
		return
	root.size=Vector2i(1600,900)
	Prefs.live().choose_audio_level("music",0)
	Prefs.live().choose_audio_level("voice",0)
	Prefs.live().choose_audio_level("effects",100)
	AudioServer.set_bus_mute(0,true)
	_app=Demo.instantiate() as App
	root.add_child(_app)
	_session=_app._session
	_session.changed.connect(func(_v:Dictionary)->void:_session._timer.stop.call_deferred())
	_app._rule_mode=Army.EIGHT
	await _scenario("damage-propagates")
	await _scenario("dodge-keeps-links",true)
	await _scenario("motion-off-during-lead",false,true)
	await _lethal_link()
	_require(_findings.size()==4,"four real paths")
	var file:=FileAccess.open(_out.path_join("receipt.json"),FileAccess.WRITE)
	if file==null:
		quit(2)
		return
	file.store_string(JSON.stringify({"pass":not failed,"cases":_findings},"  "))
	file.close()
	_session.stop()
	print("NATIVE_CHAIN_STATE_ORDER cases=%d pass=%s" % [_findings.size(),not failed])
	quit(int(failed))

