extends "res://tests/test_native_pc_country_ordinary_drag_live.gd"
## One native operation caption in the timed lane; the physical card still owns its rules tooltip.

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture),"actual isolated Windows viewport"):
		quit(2)
		return
	create_timer(55.0).timeout.connect(func() -> void: printerr("PC_STOCK_OPERATE_TIP timeout"); quit(1))
	Prefs.live().choose_motion("off")
	Prefs.live().choose_response_preselection(false)
	Prefs.live().choose_card_slide(true)
	AudioServer.set_bus_mute(0,true)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	await _card_caption("wuzhong", Vector2i(1334,750))
	await _card_caption("shunshou", Vector2i(1024,768))
	await _card_caption("bagua", Vector2i(1600,720))
	await _card_caption("wuzhong", Vector2i(1334,750), Army.FIVE)
	await _card_caption("shunshou", Vector2i(1600,720), Army.EIGHT)
	_session.stop()
	_app.queue_free()
	await _frames()
	var failures := _checks.filter(func(test: Dictionary) -> bool: return not test.ok).size()
	var log := FileAccess.open(_capture.path_join("stock-operate-tip.json"),FileAccess.WRITE)
	if log:
		log.store_string(JSON.stringify({"checks":_checks,"failures":failures},"  "))
		log.close()
	else:
		failures+=1
	print("PC_STOCK_OPERATE_TIP checks=%d failures=%d" % [_checks.size(),failures])
	quit(int(failures!=0))


func _card_caption(printed: String, extent: Vector2i, mode := Country.ID) -> void:
	var targeted := printed=="shunshou"
	var country := mode==Country.ID
	var fixture: Array = (AIM[printed] if targeted else USE_ZONE[printed]) if country else [2828,0,1 if targeted else 0]
	var id: int = fixture[1]
	var label := printed+"-"+mode
	var k := Session.Kernel.new()
	var started := false
	if country:
		started = k.start_country_practice(int(fixture[0]),"gz_32030","gz_32033",{},Country.QUN)
	else:
		var heroes := [15,161,2,5,9,11,16,18].map(func(n: int) -> String: return Heroes.key(n))
		heroes.resize(Army.seat_count(mode))
		var cards: Array = [["spade",3,"shunshou"] if targeted else ["heart",7,"wuzhong"]]
		while cards.size()<90: cards.append(["club",7,"sha"])
		started = k.start_military_hero_batch(int(fixture[0]),heroes[0],mode,
			{"heroes":heroes,"roles":Army.roles(mode),"deck":cards}, Heroes.REVISION_B5_V1)
	if not _check(started and _reach_local_play(k),label+": real standard local request"): return
	root.size = extent
	_session.stop()
	_app._rule_mode = mode
	_app._country_ruleset = Country.QUN if country else Country.CLASSIC
	_app._new_table()
	_table = _app._table as Table
	_sent.clear()
	_table.choice_requested.connect(func(req: int, rev: int, command: String) -> void: _sent.append([req,rev,command]))
	_session._begin_live(k,mode,_app._country_ruleset)
	await _frames()
	var until := Time.get_ticks_msec()+4000
	while not _table._auto_input_clear() and Time.get_ticks_msec()<until:
		await process_frame
	var tile := _table.find_child("Hand_%d"%id,true,false) as Tile
	if not _check(tile!=null and not tile.disabled,label+": actual legal printed hand card"): return
	var view := _session.current_view()
	var d: Dictionary = view.decision
	var clock: Dictionary = view.decision_clock
	var chosen: Dictionary = {}
	for o: Dictionary in d.options:
		if o.action=="use" and o.card==id and o.target==fixture[2] and o.effective==printed and o.skill=="":
			chosen = o
			break
	var state := k.fingerprint()
	await _tap(tile)
	var rules := Catalog.card_description(printed)
	_check(_table._selected_id==id and _sent.is_empty() and k.fingerprint()==state and rules in tile.tooltip_text,
		label+": card still selects, and its rules remain accessible on hover")
	_timed_lane(label+"-select",clock)
	await _screenshot(label+"-selected")
	if targeted:
		await _tap(_table._layout_seats[int(fixture[2])].face_hit)
		_check(_table._target==fixture[2] and _table._prompt.text.contains("顺手牵羊"),"target pick changes the one operation caption")
		_timed_lane(label+"-target",clock)
	else:
		var area := _table.get_global_transform_with_canvas()*(_table.size/2+Vector2(0,36*_table._ray_scale()))
		await _begin(_center(tile),area)
		_check(is_instance_valid(_table._card_drag) and _table._card_drag.use_zone.in_area and _sent.is_empty(),
			label+": selection can still enter the illuminated drop zone")
		_timed_lane(label+"-held",clock)
		var cancel_at := _table.get_global_transform_with_canvas()*Vector2(_table.size.x/2,16)
		_move(cancel_at,true)
		_button(cancel_at,false)
		await _frames()
		_check(_sent.is_empty() and k.fingerprint()==state,label+": dragging off the zone remains cancelable")

	var cancel := _table.find_child("ClearSelection",true,false) as BaseButton
	if not _check(cancel!=null and not cancel.disabled,label+": clear selection reachable"): return
	await _tap(cancel)
	_check(_table._selected_id<0 and k.fingerprint()==state,label+": cancel restores stock turn request")
	_timed_lane(label+"-cleared",clock)
	await _tap(tile)
	if targeted: await _tap(_table._layout_seats[int(fixture[2])].face_hit)
	var confirm := _table.find_child("ConfirmAction",true,false) as BaseButton
	if not _check(confirm!=null and not confirm.disabled and not chosen.is_empty(),label+": ordinary confirmation remains available"): return
	await _tap(confirm)
	_check(_sent==[[d.request_id,d.revision,chosen.id]] and Replay.validate_replay(k.replay_record(),not country).ok,
		label+": confirmation still submits exactly the authoritative choice")


func _timed_lane(label: String, clock: Dictionary) -> void:
	var prompt: Label = _table._prompt
	var detail: Label = _table._detail
	var bar = _table._self_timebar
	var has_detail := detail.is_visible_in_tree() and not detail.text.is_empty()
	var meter: Rect2 = Rect2(bar.position,bar.size*bar.scale)
	_check(bar.visible and bar.deadline_ms==clock.deadline_ms and bar.duration_ms==clock.duration_ms
		and prompt.is_visible_in_tree() and not prompt.text.is_empty()
		and prompt.get_rect().intersects(meter)
		and meter.position.y>=_table._flow.position.y+_table._flow.size.y*_table._flow.scale.y
		and meter.end.y<=_table._scroll.position.y,
		label+": one operation label is centered on the real unreset request timer")
	_check(not has_detail, label+": no duplicate inline card rules", {
		"prompt":prompt.text,"prompt_rect":str(prompt.get_rect()),"detail":detail.text if has_detail else "",
		"detail_rect":str(detail.get_rect()),"overlap":has_detail and prompt.get_rect().intersects(detail.get_rect())})
