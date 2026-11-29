extends "res://tests/test_original_pc_drag_play_live.gd"
## Unmodified Model 47 local deck: physical card, window input, authoritative command and replay.
const Country := preload("res://content/country_catalog.gd")
const Catalog := preload("res://content/identity_catalog.gd")
const USE_ZONE := {
	"jiu": [9,18,0], "wuzhong": [4,94,0], "shandian": [18,1,0], "wugu": [34,85,0],
	"nanman": [4,25,0], "wanjian": [4,82,0], "taoyuan": [13,81,0],
	"cixiong": [3,2,0], "bagua": [12,3,0], "hanbing": [13,4,0], "jueying": [8,10,0],
	"qinggang": [22,11,0], "zhangba": [44,23,0], "dawan": [12,26,0], "baiyin": [27,28,0],
	"tengjia": [38,30,0], "renwang": [1,31,0], "dilu": [5,37,0], "zhuge": [41,54,0],
	"zhuque": [31,55,0], "guanshi": [26,62,0], "zixin": [8,80,0], "qilin": [26,89,0],
	"chitu": [5,90,0], "zhuahuang": [50,107,0],
	"gz_yiyi": [4,102,0], "gz_sanjian": [3,77,0], "gz_wuliu": [40,65,0],
}
const AIM := {
	"juedou": [50,27,1], "guohe": [10,7,1], "shunshou": [1,59,1],
	"huogong": [3,84,1], "huogong-self": [3,84,0], "lebu": [10,92,1], "bingliang": [5,47,1],
	"sha-fire": [6,88,1], "sha-thunder": [8,43,1], "gz_zhibi": [10,35,1],
}
const ORDINARY_INPUT_ONLY := {
	"tiesuo": [34,53,0],
}


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture),
			"Windows with isolated preferences"):
		quit(2)
		return
	create_timer(110.0).timeout.connect(func() -> void: printerr("PC_COUNTRY_ORDINARY_DRAG timeout"); quit(1))
	AudioServer.set_bus_mute(0,true)
	Prefs.live().choose_motion("off")
	Prefs.live().choose_response_preselection(false)
	Prefs.live().choose_card_slide(true)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())

	var stock_gear := {}
	for print_row: Array in Country.deck(Country.QUN):
		var typ: String = print_row[2]
		if Catalog.definition(typ).get("kind") in Catalog.Military.SLOTS and Army.has_face(typ, ""):
			stock_gear[typ] = true
	_check(stock_gear.size()==18 and stock_gear.keys().all(func(typ: String) -> bool: return USE_ZONE.has(typ)),
		"all 18 group-15 ordinary equipment faces are represented")
	for flow: String in USE_ZONE:
		await _exercise(flow, USE_ZONE[flow], true)
	for flow: String in AIM:
		await _exercise(flow, AIM[flow], false)
	for flow: String in ORDINARY_INPUT_ONLY:
		await _exercise(flow, ORDINARY_INPUT_ONLY[flow], false, true)

	_session.stop()
	_app.queue_free()
	await _frames()
	var failures := _checks.filter(func(test: Dictionary) -> bool: return not test.ok).size()
	var receipt := FileAccess.open(_capture.path_join("country-ordinary-drag.json"),FileAccess.WRITE)
	if receipt != null:
		receipt.store_string(JSON.stringify({"checks":_checks,"failures":failures},"  "))
		receipt.close()
	else:
		failures += 1
	print("PC_COUNTRY_ORDINARY_DRAG checks=%d failures=%d" % [_checks.size(),failures])
	quit(int(failures!=0))


func _reach_local_play(k: Session.Kernel) -> bool:
	for i in 32:
		var actor := k.waiting_seat()
		if actor < 0: return false
		var d: Dictionary = k.view_for(actor).decision
		if actor==0 and d.kind=="play": return true
		var op: Dictionary = d.options[0]
		for next: Dictionary in d.options:
			if next.action in ["pass","end"]:
				op = next
				break
		if not k.submit(actor,d.request_id,d.revision,op.id).ok: return false
	return false


func _exercise(flow: String, fixture: Array, use_zone: bool, manual_only := false) -> void:
	var printed := flow.get_slice("-",0)
	var nature := flow.get_slice("-",1) if printed=="sha" else ""
	var id: int = fixture[1]
	var target_id: int = fixture[2]
	var k := Session.Kernel.new()
	var started := k.start_country_practice(int(fixture[0]),"gz_32030","gz_32033",{},Country.QUN)
	if not _check(started and _reach_local_play(k),flow+": seeded six-seat deal reaches real local play"): return
	root.size = Vector2i(1024,768) if int(fixture[0])%2 else Vector2i(1334,750)
	_session.stop()
	_app._rule_mode = Country.ID
	_app._country_ruleset = Country.QUN
	_app._new_table()
	_table = _app._table as Table
	_sent.clear()
	_table.choice_requested.connect(func(req: int, rev: int, command: String) -> void: _sent.append([req,rev,command]))
	_session._begin_live(k,Country.ID,Country.QUN)
	await _frames()
	var deadline := Time.get_ticks_msec()+4500
	while not _table._auto_input_clear() and Time.get_ticks_msec()<deadline:
		await process_frame

	var view := _session.current_view()
	var d: Dictionary = view.decision
	var hand := _table.find_child("Hand_%d"%id,true,false) as Tile
	var choice := {}
	for op: Dictionary in d.options:
		if (op.card==id and op.action=="use" and op.effective==printed and op.skill==""
				and op.target==target_id and op.get("nature","")==nature):
			choice = op
			break
	if not _check(view.players.size()==6 and not choice.is_empty() and hand!=null and not hand.disabled
		and view.hand.any(func(c: Dictionary) -> bool: return c.id==id and c.type==printed and c.get("nature","")==nature),
		flow+": offered option belongs to this actual physical print", {"id":id,"target":target_id}): return
	if printed=="gz_zhibi":
		_check(d.options.any(func(op: Dictionary) -> bool: return op.card==id and op.action=="recast"),
			"Known Both offers a separate Recast choice")
	var fingerprint := k.fingerprint()
	var count: int = k.replay_record().commands.size()
	var tr := _table.get_global_transform_with_canvas()
	var light := tr * (_table.size/2+Vector2(0,36*_table._ray_scale()))
	var target := light if use_zone else _center(_table._layout_seats[target_id].face_hit)
	var empty := tr * Vector2(_table.size.x*0.50,_table.size.y*0.50)
	if use_zone:
		empty = tr * Vector2(_table.size.x*0.50,16.0)
	await _tap(hand)
	if not _check(_table._selected_id==id and _sent.is_empty() and k.fingerprint()==fingerprint,
			flow+": clicking only selects"): return
	if manual_only:
		for attempt: Vector2 in [light, _center(_table._layout_seats[target_id if target_id>0 else 1].face_hit)]:
			await _begin(_center(hand),attempt)
			var preview = _table._card_drag
			_check((not is_instance_valid(preview) or (not preview.dragging and not preview.visible)),flow+": no generic drag preview")
			_button(attempt,false)
			await _frames()
		_check(_sent.is_empty() and k.fingerprint()==fingerprint,flow+": special input has not committed")
		return

	await _begin(_center(hand),empty)
	var drag = _table._card_drag
	var preview: bool = is_instance_valid(drag) and drag.dragging and (not drag.use_zone.in_area if use_zone else drag.hovered_seat<0)
	var preview_ok := _check(preview and _sent.is_empty(),flow+": invalid release preview")
	_button(empty,false)
	await _frames()
	if not _check((not is_instance_valid(drag) or not drag.visible) and _table._selected_id==id and _sent.is_empty() and k.fingerprint()==fingerprint,
			flow+": invalid drop preserves the draft") or not preview_ok: return

	if printed=="gz_zhibi":
		await _begin(_center(hand),light)
		_check(drag.dragging and drag.hovered_seat<0 and (not is_instance_valid(drag.use_zone) or not drag.use_zone.visible),
			"Known Both shows no central Recast drop zone")
		_button(light,false)
		await _frames()
		_check(_sent.is_empty() and k.fingerprint()==fingerprint,"central release does not accidentally Recast Known Both")

	if flow=="shunshou":
		var far := _center(_table._layout_seats[3].face_hit)
		var no_option: bool = not d.options.any(func(op: Dictionary) -> bool:
			return op.action=="use" and op.card==id and op.effective==printed and op.target==3)
		await _begin(_center(hand),far)
		_check(no_option and drag.dragging and drag.hovered_seat<0
			and _table._layout_seats[3]._drag_target==Seat.DragTarget.UNAVAILABLE,
			"Snatch cannot target the real out-of-range seat")
		_button(far,false)
		await _frames()
		_check(_sent.is_empty() and k.fingerprint()==fingerprint,
			"releasing on an out-of-range portrait does not spend Snatch")

	await _begin(_center(hand),target)
	var hot: bool = drag.dragging and (drag.use_zone.in_area and drag.use_zone._hot.visible if use_zone else
		(not is_instance_valid(drag.use_zone) or not drag.use_zone.visible) and drag.hovered_seat==target_id and _table._layout_seats[target_id]._drag_target==Seat.DragTarget.HIT)
	_check(hot and _sent.is_empty() and k.fingerprint()==fingerprint,flow+": native zone or portrait hits before release")
	if hot and flow in ["wuzhong","bagua","chitu","shunshou","huogong-self","bingliang",
			"sha-fire","sha-thunder","gz_yiyi","gz_zhibi","gz_sanjian","gz_wuliu"]:
		await _screenshot(flow+"-held")
	_button(target,false)
	await _frames()
	var after := _session.current_view()
	var slot: String = Catalog.definition(printed).get("kind","")
	var equipped := slot in Catalog.Military.SLOTS
	var events: Array = after.events.filter(func(e: Dictionary) -> bool:
		return int(e.get("actor",-1))==0 and e.get("card")==printed and (
			e.kind=="equip" if equipped else e.kind=="use" and int(e.get("shown",{}).get("id",-1))==id
			and e.get("nature","")==nature))
	_check(_sent==[[d.request_id,d.revision,choice.id]] and events.size()==1 and not drag.visible
			and not after.hand.any(func(c: Dictionary) -> bool: return c.id==id)
			and (not equipped or after.players[0].get(slot,{}).get("id",-1)==id),
			flow+": one exact choice consumed, affecting the authoritative action or slot", {"sent":_sent})
	_button(target,false)
	await _frames()
	var privacy: bool = after.players.slice(1).all(func(p: Dictionary) -> bool:
		return int(p.gz_revealed)!=0 or (p.gz_main.is_empty() and p.gz_vice.is_empty() and p.role.is_empty()))
	_check(_sent.size()==1 and k.replay_record().commands.size()==count+1 and k.audit_zones().is_empty()
		and privacy and Replay.validate_replay(k.replay_record(),false).ok,
		flow+": no duplicate submission; zones, hidden information and strict replay validate")
