extends "res://tests/test_original_pc_drag_play_live.gd"
## Source-sized use light submits the ordinary physical equipment choice only.
const C055 := preload("res://content/identity_catalog.gd")
const LOADS := preload("res://presentation/visual_loads.gd")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):
			_capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args
			and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture),
			"actual Windows window and isolated profile"):
		quit(2)
		return
	create_timer(45.0).timeout.connect(func() -> void: printerr("PC_EQUIP_DRAG timeout"); quit(1))
	Prefs.live().choose_motion("off")
	Prefs.live().choose_response_preselection(false)
	Prefs.live().choose_card_slide(true)
	AudioServer.set_bus_mute(0,true)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())

	var military_gear: Array[String] = ["cixiong","guanshi","bagua","dilu"]
	for printed: Array in Army.Prints.ROWS:
		var typ: String = printed[2]
		if C055.definition(typ).get("kind") in C055.Military.SLOTS and typ not in military_gear:
			military_gear.append(typ)
	_check(military_gear.size()==22,"Group 1 has 22 different ordinary equipment names")
	for i in range(0,military_gear.size(),4):
		var extent:=Vector2i(1334,750) if i%8==0 else Vector2i(1600,720)
		await _case(military_gear.slice(i,i+4),extent,Army.EIGHT)
	await _case(["qinggang","bagua","dilu","chitu"],Vector2i(1334,750),Army.FIVE)
	await _five_non_equipment()

	_session.stop()
	_app.queue_free()
	var until := Time.get_ticks_msec()+3500
	while LOADS.live().is_processing() and Time.get_ticks_msec()<until:
		await process_frame
	await _frames()
	var failures := _checks.filter(func(row: Dictionary) -> bool: return not row.ok).size()
	var file := FileAccess.open(_capture.path_join("equip-drag.json"),FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_checks,"  "))
		file.close()
	else:
		failures += 1
	print("PC_EQUIP_DRAG checks=%d failures=%d" % [_checks.size(),failures])
	quit(int(failures!=0))


func _equipment_fixture(printed: Array, mode: String) -> Session.Kernel:
	var heroes := [15,161,2,5,9,11,16,18].map(func(id: int) -> String: return Heroes.key(id))
	heroes.resize(Army.seat_count(mode))
	var cards: Array = []
	for item: String in printed:
		for row: Array in Army.Prints.ROWS:
			if row[2]==item:
				cards.append(row.duplicate())
				break
	if cards.size()!=printed.size(): return null
	while cards.size()<84:
		cards.append(["diamond",2,"shan"])
	var k := Session.Kernel.new()
	if not k.start_military_hero_batch(2828,heroes[0],mode,
			{"heroes":heroes,"roles":Army.roles(mode),"deck":cards},Heroes.REVISION_B5_V1):
		return null
	for i in 30:
		var seat := k.waiting_seat()
		if seat<0: return null
		var d: Dictionary = k.view_for(seat).decision
		if seat==0 and d.kind=="play": return k
		var op: Dictionary = d.options[0]
		for o: Dictionary in d.options:
			if o.action=="pass":
				op=o
				break
		if not k.submit(seat,d.request_id,d.revision,op.id).ok: return null
	return null


func _case(printed: Array, extent: Vector2i, mode: String) -> void:
	var k := _equipment_fixture(printed,mode)
	if not _check(k!=null,"real starting deck and local play",{"prints":printed,"extent":str(extent),"mode":mode}):
		return
	await _mount(k,mode,extent)
	for id: int in printed.size():
		var typ: String = printed[id]
		await _card(k,id,typ,C055.definition(typ).kind)


func _mount(k: Session.Kernel, mode: String, extent: Vector2i) -> void:
	root.size = extent
	_session.stop()
	_app._rule_mode = mode
	_app._new_table()
	_table = _app._table as Table
	_sent.clear()
	_table.choice_requested.connect(func(req: int, rev: int, command: String) -> void: _sent.append([req,rev,command]))
	_session._begin_live(k,mode)
	await _frames()


func _physical_op(d: Dictionary, id: int, printed: String) -> Dictionary:
	for op: Dictionary in d.options:
		if op.action=="use" and op.card==id and op.effective==printed and op.target==0 and op.skill=="":
			return op
	return {}


func _zone_raised() -> bool:
	var drag = _table._card_drag
	return is_instance_valid(drag) and is_instance_valid(drag.use_zone) and drag.use_zone.visible


func _card(k: Session.Kernel, id: int, printed: String, slot: String) -> void:
	var before := _session.current_view()
	var d: Dictionary = before.decision
	var op := _physical_op(d,id,printed)
	var hand := _table.find_child("Hand_%d"%id,true,false) as Tile
	if not _check(hand!=null and not hand.disabled and not op.is_empty(),printed+": original ordinary action is legal and not a conversion"):
		return
	var count := _sent.size()
	var state := k.fingerprint()
	var report_count: int = k.replay_record().commands.size()
	var prev_slot: int = before.players[0].get(slot,{}).get("id",-1)
	var host := _table.get_global_transform_with_canvas()
	var on_light: Vector2 = host * (_table.size/2+Vector2(0,36*_table._ray_scale()))
	var outside: Vector2 = host * Vector2(_table.size.x/2,16)
	await _tap(hand)
	var confirm := _table.find_child("ConfirmAction", true, false) as BaseButton
	if not _check(_table._selected_id==id and _sent.size()==count and k.fingerprint()==state
			and is_instance_valid(confirm) and not confirm.disabled,printed+": click remains selection, not use"):
		return

	if printed=="cixiong":
		Prefs.live().choose_card_slide(false)
		await _begin(_center(hand),on_light)
		_button(on_light,false)
		await _frames()
		_check(not _zone_raised() and _sent.size()==count and k.fingerprint()==state,
			"drag preference off leaves a legal print unplayed")
		Prefs.live().choose_card_slide(true)

	await _begin(_center(hand),outside)
	var raised := _zone_raised()
	var zone = _table._card_drag.use_zone if raised else null
	_check(raised and hand._drag_detached and zone._idle.visible and not zone.in_area,
		printed+": original idle light and physical face detach while dragging, no slot change")
	_button(outside,false)
	await _frames()
	_check(not _zone_raised() and not hand._drag_detached and _table._selected_id==id
		and _sent.size()==count and k.fingerprint()==state,printed+": outside release restores the exact draft")
	if not raised: return
	await _begin(_center(hand),on_light)
	_check(_zone_raised() and zone.in_area and zone._hot.visible
		and _sent.size()==count and k.fingerprint()==state
		and _table._layout_seats.all(func(seat: Seat) -> bool: return seat._drag_target==Seat.DragTarget.NONE),
		printed+": light is hot without seat targeting or optimistic equipment")
	if printed in ["cixiong","dilu","zhangba"]:
		await _screenshot(String(before.mode_id)+"-"+printed+"-light")
	_button(on_light,false)
	await _frames()

	var after := _session.current_view()
	var equips: Array = after.events.filter(func(e: Dictionary) -> bool:
		return e.kind=="equip" and e.actor==0 and e.card==printed)
	_check(_sent.size()==count+1 and _sent.back()==[d.request_id,d.revision,op.id]
		and after.players[0].get(slot,{}).get("id",-1)==id and equips.size()==1
		and not after.hand.any(func(c: Dictionary) -> bool: return c.id==id)
		and not _zone_raised(),
		printed+": exact command, one accepted equip projection, own slot " + slot,
		{"before":prev_slot,"after":after.players[0].get(slot,{}).get("id",-1)})
	if printed=="guanshi":
		_check(prev_slot==0 and after.players[0].weapon.type=="guanshi",
			"replacement goes through the real old-weapon removal and new-slot rules")
	_button(on_light,false)
	await _frames()
	_check(_sent.size()==count+1 and k.replay_record().commands.size()==report_count+1
		and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record()).ok,
		printed+": repeated release cannot resubmit and replay still validates")


func _five_non_equipment() -> void:
	var k:=_equipment_fixture(["wuzhong","sha"],Army.FIVE)
	if not _check(k!=null,"real five-seat ordinary tricks and Slash fixture"):
		return
	await _mount(k,Army.FIVE,Vector2i(1334,750))
	var targetless:=_table.find_child("Hand_0",true,false) as Tile
	var host:=_table.get_global_transform_with_canvas()
	var hit:=host*(_table.size/2+Vector2(0,36*_table._ray_scale()))
	var opening_hand: int = _session.current_view().hand.size()
	await _begin(_center(targetless),hit)
	var zone:=_zone_raised()
	_button(hit,false)
	await _frames()
	if not _check(zone and _sent.size()==1 and _session.current_view().hand.size()==opening_hand+1,
			"five-seat normal draw trick commits once and draws two"):
		return
	var d: Dictionary=_session.current_view().decision
	var seat:=1
	var expected: Dictionary={}
	for op: Dictionary in d.options:
		if op.action=="use" and op.card==1 and op.effective=="sha" and op.target==seat and op.skill=="":
			expected=op
			break
	var slash:=_table.find_child("Hand_1",true,false) as Tile
	if not _check(not expected.is_empty() and is_instance_valid(slash) and not slash.disabled,
		"five-seat physical Slash has a legal adjacent seat"):
		return
	var aim:=_center(_table._layout_seats[seat].face_hit)
	var pending:=k.fingerprint()
	await _begin(_center(slash),aim)
	_check(not _zone_raised() and _table._layout_seats[seat]._drag_target==Seat.DragTarget.HIT
		and k.fingerprint()==pending and _sent.size()==1,"five-seat Slash previews an actual seat instead of the use light")
	_button(aim,false)
	await _frames()
	_check(_sent.size()==2 and _sent.back()==[d.request_id,d.revision,expected.id]
		and k.waiting_seat()==seat and k.view_for(seat).decision.kind=="dodge"
		and Replay.validate_replay(k.replay_record()).ok,
		"five-seat aimed drop submits only the printed Slash and waits for a separate response")
