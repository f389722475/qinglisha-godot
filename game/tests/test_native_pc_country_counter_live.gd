extends "res://tests/test_original_pc_drag_play_live.gd"
## Real Windows card/button interaction against four shipped standard-game asks.
const Country := preload("res://content/country_catalog.gd")
const CASES := {
	"camp": [74,52,"gz_wuxie","gz_counter_camp"],
	"single": [74,52,"gz_wuxie","respond"],
	"hidden": [9,52,"gz_wuxie","pass"],
	"ordinary": [15,22,"wuxie","respond"],
}


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _capture=arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture)
		and DirAccess.get_files_at(_capture).is_empty(),"actual isolated Windows fixture"): _complete(); return
	create_timer(44).timeout.connect(func() -> void: _check(false,"Country counter timed out"); _complete())
	AudioServer.set_bus_mute(0,true)
	Prefs.live().choose_motion("off")
	Prefs.live().choose_response_preselection(false)
	for key: String in CASES:
		root.size=Vector2i(1024,768) if key=="hidden" else Vector2i(1334,750)
		_sent.clear()
		await _exercise_counter(key)
		if is_instance_valid(_app):
			_session.stop()
			_app.queue_free()
		await _frames()
	_complete()


func _complete() -> void:
	var failures := _checks.filter(func(test: Dictionary) -> bool: return not test.ok).size()
	if _capture.is_absolute_path():
		var log := FileAccess.open(_capture.path_join("country-counter.json"),FileAccess.WRITE)
		if log!=null:
			log.store_string(JSON.stringify({"checks":_checks,"failures":failures},"  "))
			log.close()
		else:
			failures+=1
	print("PC_COUNTRY_COUNTER checks=%d failures=%d" % [_checks.size(),failures])
	quit(int(failures!=0))


func _advance(state: Session.Kernel, id: int, printed: String, exposed: bool) -> bool:
	for step in 72:
		var actor:=state.waiting_seat()
		if actor<0:return false
		var v:=state.view_for(actor)
		var d:Dictionary=v.decision
		if actor==0 and d.kind=="counter" and d.options.any(func(o:Dictionary) -> bool: return o.card==id and o.action=="respond" and o.effective==printed):
			var has_camp: bool=d.options.any(func(o:Dictionary) -> bool: return o.card==id and o.action=="gz_counter_camp")
			if has_camp==exposed:return true
		var choice:Dictionary=d.options[0]
		for op:Dictionary in d.options:
			if op.action in ["pass","end"]:
				choice=op
				break
		if exposed and d.kind=="gz_reveal":
			for op:Dictionary in d.options:
				if op.action=="gz_main":choice=op;break
		if actor>0 and d.kind=="play":
			for op:Dictionary in d.options:
				if op.action=="use" and (op.effective in ["nanman","wanjian","wugu","taoyuan"]
						or (not exposed and op.effective in ["guohe","shunshou","juedou"] and int(op.target)==0)):
					choice=op
					break
		if not state.submit(actor,d.request_id,d.revision,choice.id).ok:break
	return false


func _scope(name_at: String) -> Button:
	return _table._flow.get_node_or_null("CountryCounter"+name_at) as Button


func _exercise_counter(key: String) -> void:
	var data: Array=CASES[key]
	var id: int=data[1]
	var printed: String=data[2]
	var chosen: String=data[3]
	var exposed: bool=key in ["camp","single"]
	_app=Scene.instantiate() as App
	root.add_child(_app)
	_app._rule_mode=Country.ID
	_app._country_ruleset=Country.QUN
	_app._new_table()
	_table=_app._table
	_session=_app._session
	_session.changed.connect(func(_view:Dictionary)->void:_session._timer.stop.call_deferred())
	_table.choice_requested.connect(func(req:int,rev:int,opt:String)->void:_sent.append([req,rev,opt]))
	if not _check(_session.start_country(int(data[0]),"gz_32030",Country.QUN,"gz_32033"),key+": native standard opening"):return
	_session._timer.stop()
	var state:Session.Kernel=_session._kernel
	if not _check(_advance(state,id,printed,exposed),key+": standard shuffled deck reaches a real counter ask"):return
	_session._publish()
	await _frames()
	var until:=Time.get_ticks_msec()+4500
	while not _table._auto_input_clear() and Time.get_ticks_msec()<until:await process_frame
	var d:Dictionary=_session.current_view().decision
	var choice:Dictionary={}
	for op:Dictionary in d.options:
		if op.action==chosen and (chosen=="pass" or int(op.card)==id and op.effective==printed and op.skill==""):
			choice=op
			break
	var card:=_table.find_child("Hand_%d"%id,true,false) as Tile
	if not _check(not choice.is_empty() and card!=null and not card.disabled and _table._selected_id<0 and _scope("Single")==null,
		key+": no scope buttons before selecting a true offered hand print"):return
	var before:=state.fingerprint()
	var history: int=state.replay_record().commands.size()
	await _tap(card)
	if not _check(_table._selected_id==id and _sent.is_empty() and state.fingerprint()==before,
		key+": pressing the material alone sends nothing"):return
	var confirm:Button=_table._flow.get_node_or_null("ConfirmAction")
	if printed=="wuxie":
		if not _check(confirm!=null and not confirm.disabled and _scope("Single")==null and _table._flow.has_node("Action_pass"),
			"ordinary 无懈 stays on its existing Confirm/Pass controls"):return
		await _tap(confirm)
	else:
		var a := _scope("Single")
		var b := _scope("Camp")
		var c := _scope("Cancel")
		if not _check(a!=null and b!=null and c!=null and not a.disabled and b.disabled!=exposed and not c.disabled
			and not is_instance_valid(confirm) and not _table._flow.has_node("Action_pass") and not _table._flow.has_node("ClearSelection"),
			key+": exactly the original three response controls; unavailable scope is disabled"):return
		var label_a := a.get_node("Caption") as Label
		var label_b := b.get_node("Caption") as Label
		if not _check(label_a.text=="对单个" and label_b.text=="对势力" and label_a.get_theme_font_size("font_size")==28
			and a.background_texture.resource_path.ends_with("game_skill_confirm.png")
			and c.word_texture.resource_path.ends_with("game_skill_label_cancel.png")
			and Rect2(Vector2.ZERO,Vector2(root.size)).has_point(_center(a))
			and Rect2(Vector2.ZERO,Vector2(root.size)).has_point(_center(b))
			and Rect2(Vector2.ZERO,Vector2(root.size)).has_point(_center(c)),key+": original type bindings/art and operable geometry"):return
		_check(c.size.y==35.0 and a.size.y==63.0 and is_equal_approx(a.get_rect().get_center().y,c.get_rect().get_center().y),
			key+": stock cancel keeps its natural height centered beside the two scope plates")
		if exposed:
			_check(is_equal_approx(b.get_rect().get_center().x-a.get_rect().get_center().x,200.0) and b.position.x<c.position.x,
				key+": desktop scope pair uses 200 logical units between centers and preserves Cancel order",
				{"single":str(a.position),"camp":str(b.position),"cancel":str(c.position)})
		await _screenshot(key+"-scopes")
		if key=="hidden":
			await _tap(b)
			if not _check(_sent.is_empty() and state.fingerprint()==before and _scope("Camp").disabled,
				"unrevealed target cannot submit faction scope"):return
			await _tap(card)
			if not _check(_scope("Single")==null and _sent.is_empty() and state.fingerprint()==before,
				"selecting the same print again can clear the UI without declining the ask"):return
			await _tap(card)
		var submit := _scope("Camp" if key=="camp" else ("Cancel" if key=="hidden" else "Single"))
		await _tap(submit)
	if not _check(_sent==[[d.request_id,d.revision,choice.id]] and state.replay_record().commands.size()==history+1
		and state.replay_record().commands.back().option==choice.id,
		key+": actual button dispatches exactly the expected stamped rule option",{"sent":_sent}):return
	var after:=_session.current_view()
	var retains: bool=after.hand.any(func(c:Dictionary)->bool:return c.id==id)
	_check(retains==(chosen=="pass") and _scope("Single")==null and state.audit_zones().is_empty()
		and Replay.validate_replay(state.replay_record(),false).ok,
		key+": correct card consumption, dismiss, zone integrity and strict replay")
