extends "res://tests/test_native_pc_country_ordinary_drag_live.gd"
## Seeded standard deck and accepted real requests, with a live Windows framebuffer.

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(_capture), "isolated Windows window"):
		quit(2)
		return
	create_timer(35.0).timeout.connect(func() -> void: printerr("PC_COUNTRY_SANJIAN timeout"); quit(1))
	AudioServer.set_bus_mute(0,true)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	await _scenario(false,"full")
	await _scenario(true,"off")
	await _scenario(true,"full")
	_session.stop()
	_app.queue_free()
	await _frames()
	var fails := _checks.filter(func(it: Dictionary) -> bool: return not it.ok).size()
	var f := FileAccess.open(_capture.path_join("country-sanjian.json"),FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"checks":_checks,"failures":fails},"  "))
		f.close()
	else:
		fails += 1
	print("PC_COUNTRY_SANJIAN checks=%d failures=%d" % [_checks.size(),fails])
	quit(int(fails!=0))


func _local(k: Session.Kernel, action: String, card := -1, target := -1) -> bool:
	if k.waiting_seat()!=0: return false
	var d: Dictionary = k.view_for(0).decision
	for op: Dictionary in d.options:
		if op.action==action and (card<0 or int(op.card)==card) and (target<0 or int(op.target)==target):
			var ok := _session.local_choice(d.request_id,d.revision,op.id)
			_session._timer.stop()
			return ok
	return false


func _cue() -> Node2D:
	return _table.find_child("EquipTrigger_gz_sanjian_*",true,false) as Node2D


func _scenario(invoke: bool, motion: String) -> void:
	var label := "decline" if not invoke else motion
	Prefs.live().choose_motion(motion)
	var k := Session.Kernel.new()
	if not _check(k.start_country_practice(3,"gz_32030","gz_32033",{},Country.QUN)
			and _reach_local_play(k), label+": actual six-seat opening"): return
	root.size = Vector2i(1024,768) if not invoke else Vector2i(1334,750)
	_session.stop()
	_app._rule_mode = Country.ID
	_app._country_ruleset = Country.QUN
	_app._new_table()
	_table = _app._table as Table
	_session._begin_live(k,Country.ID,Country.QUN)
	_session._timer.stop()
	await _frames()
	var wait_until := Time.get_ticks_msec()+5500
	while _table._opening!=null and Time.get_ticks_msec()<wait_until:
		await process_frame
	if not _check(_table._opening==null,label+": separate opening animation finished"): return
	if not _check(_local(k,"use",77,0),label+": physical weapon installed"): return
	await _frames()
	_check(_cue()==null and k.view_for(0).players[0].weapon.type=="gz_sanjian",label+": equipping does not play activation")
	if not _check(_local(k,"use",34,1),label+": real Sha produces follow-up request"): return
	await _frames()
	var before := k.view_for(0)
	var d: Dictionary = before.decision
	if not _check(d.kind=="gz_sanjian" and _cue()==null,label+": offer alone has no effect"): return
	var cut := {}
	for op: Dictionary in d.options:
		if op.action=="gz_cut" and int(op.target)==2:
			cut = op
			break
	if not _check(not cut.is_empty() and not before.hand.is_empty(),label+": target is distinct from source and original Sha target"): return
	if not _check(_local(k,"gz_cut" if invoke else "pass",int(cut.card) if invoke else -1,2 if invoke else -1),
			label+": selected actual command accepted"): return
	await _frames()
	var after := k.view_for(0)
	var es: Array = after.events.filter(func(e: Dictionary) -> bool: return (
		(e.kind=="skill" and e.get("skill")=="gz_sanjian" and int(e.actor)==0)
		or (e.kind=="damage" and e.get("card")=="gz_sanjian" and int(e.target)==2)))
	_check(es.size()==2*int(invoke) and int(after.players[2].hp)==int(before.players[2].hp)-int(invoke)
			and after.hand.size()==before.hand.size()-int(invoke),
			label+": native request result unchanged")
	var child := _cue()
	if motion!="full" or not invoke:
		_check(child==null,label+": no cue")
	elif _check(child!=null and child.is_visible_in_tree(),label+": original rig mounted only after accepted trigger"):
		var span: float = child.get("duration")
		_check(absf(span-40.0/30.0)<0.0001 and child.position.is_equal_approx(_table._seat_origins()[0])
				and not child.position.is_equal_approx(_table._seat_origins()[2]),
				"non-looping native track and source-portrait anchor",{"seconds":span,"point":child.position})
		_session._publish()
		_session._timer.stop()
		await create_timer(span*0.36).timeout
		_check(_cue()==child and child.get_child_count()>0,"same live rig advances on redraw")
		if is_instance_valid(child):
			await _screenshot("sanjian-source-portrait")
		await create_timer(span).timeout
		_check(_cue()==null,"original clip ran to completion and removed itself")
	_check(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),false).ok,
			label+": strict replay and physical deck audit")
