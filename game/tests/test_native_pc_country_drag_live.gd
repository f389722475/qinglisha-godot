extends "res://tests/test_original_pc_drag_play_live.gd"
## Standard Country only: normal shuffled rules, real session host and Windows pointer.
const Country := preload("res://content/country_catalog.gd")
const CASES := {
	"sha": [3, Country.QUN, 34, "play"],
	"shan": [5, Country.QUN, 69, "dodge"],
	"tao": [38, Country.QUN, 91, "rescue"],
	"self": [17, Country.STANDARD, 97, "play"],
}


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture)
		and DirAccess.get_files_at(_capture).is_empty(), "isolated native Windows fixture"): _complete(); return
	create_timer(55).timeout.connect(func() -> void: _check(false, "country drop fixture timed out"); _complete())
	AudioServer.set_bus_mute(0,true)
	Prefs.live().choose_motion("off")
	Prefs.live().choose_response_preselection(false)
	for flow: String in CASES:
		root.size = Vector2i(1334,750) if flow in ["sha","tao"] else Vector2i(1024,768)
		_sent.clear()
		await _exercise_country(flow)
		if is_instance_valid(_app):
			_session.stop()
			_app.queue_free()
		await _frames()
	_complete()


func _complete() -> void:
	var failures := _checks.filter(func(test: Dictionary) -> bool: return not test.ok).size()
	if _capture.is_absolute_path():
		var log := FileAccess.open(_capture.path_join("country-card-drag.json"),FileAccess.WRITE)
		if log != null:
			log.store_string(JSON.stringify({"checks":_checks,"failures":failures},"  "))
			log.close()
		else:
			failures += 1
	print("PC_COUNTRY_DRAG checks=%d failures=%d" % [_checks.size(),failures])
	quit(int(failures!=0))


func _advance_to(flow: String, state: Session.Kernel, printed: String, expected: int, kind: String) -> Dictionary:
	for i in 64:
		var actor := state.waiting_seat()
		if actor < 0: break
		var local := state.view_for(actor)
		var d: Dictionary = local.decision
		if actor==0 and d.kind==kind:
			for o: Dictionary in d.options:
				if o.card==expected and o.effective==printed and o.skill=="" and o.action==("use" if kind=="play" else "respond"):
					return o
		var option: Dictionary = d.options[0]
		for o: Dictionary in d.options:
			if o.action in ["pass","end"]:
				option=o
				break
		if actor==0 and d.kind=="discard":
			for o: Dictionary in d.options:
				if o.action=="discard" and o.effective!=printed:
					option=o
					break
		if actor>0 and d.kind=="play":
			for o: Dictionary in d.options:
				if o.action=="use" and (o.effective in ["sha","juedou","huogong"] and int(o.target)==0
						or o.effective in ["nanman","wanjian"]):
					option=o
					break
		if not state.submit(actor,d.request_id,d.revision,option.id).ok: break
	_check(false, flow+": did not reach real request", {"seed":state.replay_record().seed})
	return {}


func _exercise_country(flow: String) -> void:
	var data: Array = CASES[flow]
	var printed := "tao" if flow=="self" else flow
	var expected: int = data[2]
	var kind: String = data[3]
	var rules: String = data[1]
	var uses_zone := flow!="sha"
	Prefs.live().choose_card_slide(true)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_app._rule_mode = Country.ID
	_app._country_ruleset = rules
	_app._new_table()
	_table = _app._table as Table
	_session = _app._session
	_session.changed.connect(func(_next: Dictionary) -> void: _session._timer.stop.call_deferred())
	_table.choice_requested.connect(func(id: int, revision: int, option: String) -> void: _sent.append([id,revision,option]))
	if not _check(_session.start_country(int(data[0]),"gz_32030",rules,"gz_32033"), flow+": real six-seat start"): return
	_session._timer.stop()
	var state: Session.Kernel = _session._kernel
	var wanted := _advance_to(flow,state,printed,expected,kind)
	if wanted.is_empty(): return
	_session._publish()
	await _frames()
	var deadline := Time.get_ticks_msec()+5000
	while not _table._auto_input_clear() and Time.get_ticks_msec()<deadline:
		await process_frame
	var view := _session.current_view()
	var d: Dictionary = view.decision
	var hand := _table.find_child("Hand_%d"%expected,true,false) as Tile
	if not _check(view.players.size()==6 and view.mode_id==Country.ID and d.kind==kind and hand!=null and not hand.disabled
		and view.hand.any(func(card: Dictionary) -> bool: return card.id==expected and card.type==printed)
		and (kind!="rescue" or d.target==0 and view.players[0].hp==0), flow+": actual printed material for live local request",
		{"rule":rules,"print":expected,"history":state.replay_record().commands.size(),"seat":d.get("target",-1)}): return
	var count: int = state.replay_record().commands.size()
	var digest := state.fingerprint()
	var before_hp: int = view.players[0].hp
	await _tap(hand)
	if not _check(_table._selected_id==expected and _sent.is_empty() and state.fingerprint()==digest,
		flow+": normal pointer click selects, never confirms"): return
	var drag = _table._card_drag
	var host := _table.get_global_transform_with_canvas()
	var target: Vector2
	var outside: Vector2
	if uses_zone:
		var rect: Rect2 = drag.use_zone.drop_area
		target = host * rect.get_center()
		outside = host * Vector2(rect.position.x-33,rect.get_center().y)
	else:
		target = _center(_table._layout_seats[int(wanted.target)].face_hit)
		outside = _center(_table._layout_seats[0].face_hit)
	await _begin(_center(hand),outside)
	var rejected: bool = (not drag.use_zone.in_area if uses_zone else drag.hovered_seat<0)
	_check(drag.dragging and rejected and _sent.is_empty(),flow+": native drag preview distinguishes invalid release")
	_button(outside,false)
	await _frames()
	if not _check(state.fingerprint()==digest and _sent.is_empty()
		and not drag.visible and _table._selected_id==expected,flow+": invalid drop cancels without using a card"):return
	await _begin(_center(hand),target)
	if not _check(drag.dragging and (drag.use_zone.in_area if uses_zone else drag.hovered_seat==wanted.target)
		and state.fingerprint()==digest and _sent.is_empty(),flow+": real ray or card-light region is hot; holding sends nothing"):return
	if uses_zone:
		_check(drag.use_zone._hot.visible and hand._drag_detached and not _table._row._drag_tile
			and _table._layout_seats.all(func(seat: Seat) -> bool: return seat._drag_target==Seat.DragTarget.NONE),
			flow+": targetless response uses the native light and no target arrow")
	await _screenshot(flow+"-held-native")
	_table._help.show()
	await _frames()
	_button(target,false)
	_table._help.hide()
	await _frames()
	if not _check(_sent.is_empty() and state.fingerprint()==digest and not drag.dragging,flow+": modal rejects a captured release"):return
	Prefs.live().choose_card_slide(false)
	await _begin(_center(hand),target)
	_button(target,false)
	await _frames()
	if not _check(_sent.is_empty() and state.fingerprint()==digest and not drag.dragging,flow+": disabled preference cannot submit"):return
	Prefs.live().choose_card_slide(true)
	await _begin(_center(hand),target)
	_button(target,false)
	await _frames()
	var result := _session.current_view()
	var entries: Array = result.events.filter(func(e: Dictionary) -> bool:
		return (e.kind==("use" if kind=="play" else "respond") and int(e.get("actor",-1))==0
			and e.get("card")==printed and int(e.get("shown",{}).get("id",-1))==expected))
	if not _check(_sent==[[d.request_id,d.revision,wanted.id]] and entries.size()==1 and not drag.visible
		and state.replay_record().commands.size()==count+1,
		flow+": legal release submits exactly the real stamped option and spends one print", {"sent":_sent}):return
	_check(int(result.players[0].hp)==before_hp+int(printed=="tao"),flow+": physical response resolves under the live HP rules")
	var privacy: bool = result.players.slice(1).all(func(p: Dictionary) -> bool:
		return int(p.gz_revealed)!=0 or (p.gz_main.is_empty() and p.gz_vice.is_empty() and p.role.is_empty()))
	_check(privacy and state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record(),false).ok,
		flow+": strict replay, zones and hidden opponents survive native drag")
	_button(target,false)
	await _frames()
	_check(_sent.size()==1,flow+": repeated release cannot submit another command")
