extends "res://tests/test_original_pc_drag_play_live.gd"
## Production Army8 picker -> hand replacement, keep, timeout, and replay authority.
const Policy := preload("res://rules/army_lord_first.gd")
const BoardStrip := preload("res://presentation/original_pc/hud/opening_hand_strip.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture),"isolated native Windows run"):
		quit(2)
		return
	create_timer(55.0).timeout.connect(func() -> void: printerr("PC_OPENING_REDRAW timeout"); quit(1))
	Prefs.live().choose_motion("off")
	Prefs.live().choose_response_preselection(false)
	AudioServer.set_bus_mute(0,true)
	await _exercise("redraw",Vector2i(1334,750))
	await _exercise("pass",Vector2i(1024,768))
	await _exercise("timeout",Vector2i(960,960))
	# Old callers and strict records without a token still replay the old rule.
	var old := Session.Kernel.new()
	var role: Dictionary = Policy.public_opening(278)
	var hero := Heroes.key(1) if role.lord_hero!=Heroes.key(1) else Heroes.key(2)
	var old_enter := old.start_military_hero_batch(278,hero,Army.EIGHT,{"pregame":Policy.SCHEME},Heroes.REVISION_B5_V1)
	_check(old_enter and not old.view_for(0).has("opening_redraw") and not old.replay_record().setup.has("opening_redraw")
		and Replay.validate_replay(old.replay_record(),false).ok,"existing draft records keep their former rules")
	var failures := _checks.filter(func(row: Dictionary) -> bool: return not row.ok).size()
	var file := FileAccess.open(_capture.path_join("opening-redraw.json"),FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"checks":_checks,"failures":failures},"  "))
		file.close()
	else:
		failures+=1
	print("PC_OPENING_REDRAW checks=%d failures=%d" % [_checks.size(),failures])
	quit(int(failures!=0))


func _show_match(flow: String, extent: Vector2i) -> bool:
	_sent.clear()
	root.size = extent
	_app = Scene.instantiate() as App
	root.add_child(_app)
	if not _app.open_mode(Army.EIGHT,_capture.path_join("profile-"+flow)): return false
	_app._seed = 278
	_session = _app._session
	if flow == "timeout": _session.local_pc_play_seconds = 2
	else: _session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	var until := Time.get_ticks_msec()+8500
	while _app._page!="picker" and Time.get_ticks_msec()<until:
		await process_frame
	var free := _app.find_child("FreeChoose",true,false) as Control
	if not _check(free!=null,flow+": reachable local military picker after preparation"): return false
	await _tap(free)
	var hero := _app.find_child("Hero_pc_hero_1",true,false) as Control
	if hero==null or not hero.is_visible_in_tree():
		hero = _app.find_child("Hero_pc_hero_2",true,false) as Control
	if not _check(hero!=null and hero.is_visible_in_tree(),flow+": actual legal general control"):return false
	await _tap(hero)
	var confirm := _app.find_child("ConfirmGeneral",true,false) as BaseButton
	if not _check(confirm!=null and not confirm.disabled,flow+": confirm through actual picker"): return false
	await _tap(confirm)
	until = Time.get_ticks_msec()+15000
	while _app._page in ["army_skin","army_brief"] and Time.get_ticks_msec()<until: await process_frame
	_table = _app._table as Table
	if not _check(is_instance_valid(_table),flow+": production route actually entered a table"): return false
	_table.choice_requested.connect(func(req: int, rev: int, id: String) -> void: _sent.append([req,rev,id]))
	var deadline := Time.get_ticks_msec()+2200
	while _session.current_view().decision.get("kind")!="opening_hand" and Time.get_ticks_msec()<deadline:
		await process_frame
	return true


func _exercise(flow: String, extent: Vector2i) -> void:
	if await _show_match(flow,extent):
		await _check_request(flow)
	_session.stop()
	_app.queue_free()
	await _frames()


func _check_request(flow: String) -> void:
	await _frames()
	var before := _session.current_view()
	var d: Dictionary = before.decision
	var strip := _table.find_child("OpeningHandStrip",true,false) as BoardStrip
	var opted: bool = d.get("kind")=="opening_hand" and d.get("redraw_left")==1 and before.players.size()==8
	if not _check(opted and strip!=null and strip.is_visible_in_tree(),flow+": opening hand route holds before turn one",
			{"kind":d.get("kind",""),"phase":before.phase}): return
	var hand: Array = before.hand.map(func(c: Dictionary) -> int: return int(c.id))
	var clock: Dictionary = before.decision_clock
	var count: int = _session._kernel.replay_record().commands.size()
	_check(not _table._prompt.visible and not _table._detail.visible and not _table._flow.visible
		and not _table._self_timebar.visible and "免费换牌 1 次" in strip._caption.text,
		flow+": one honest local caption; no duplicated fallback or inventory")
	_check(strip._meter.visible and strip._meter.deadline_ms==clock.deadline_ms and strip._meter.duration_ms==clock.duration_ms,
		flow+": native strip uses the room request clock")
	var meter := Rect2(strip._meter.position,strip._meter.size*strip._meter.scale)
	_check(not strip._replace.get_rect().intersects(strip._keep.get_rect())
		and strip._keep.get_rect().end.y<meter.position.y and meter.end.y<_table._scroll.position.y
		and strip._caption.get_rect().intersects(meter),flow+": actionable plates above one caption and the hand", {"replace":str(strip._replace.get_rect()),"keep":str(strip._keep.get_rect()),"meter":str(meter),"hand_top":_table._scroll.position.y,"caption":str(strip._caption.get_rect())})
	await _screenshot(flow+"-before")
	var selected: Dictionary = {}
	for op: Dictionary in d.options:
		if op.action==("redraw" if flow=="redraw" else "pass"): selected=op
	if not _check(not selected.is_empty(),flow+": offered option is authorized"): return
	if flow=="timeout":
		var end := int(clock.deadline_ms)+2500
		while _session.current_view().decision.get("kind")=="opening_hand" and Time.get_ticks_msec()<end:
			await process_frame
		_check(Time.get_ticks_msec()>=int(clock.deadline_ms)-40, "natural timer, not a fixture-submitted timeout")
	else:
		if flow=="redraw":
			_table._submit_opening_hand(selected.id,d.request_id,d.revision-1)
			_check(_sent.is_empty(), "stale revision cannot spend the opening allowance")
			_table._help.show()
			_table._submit_opening_hand(selected.id,d.request_id,d.revision)
			_table._help.hide()
			_check(_sent.is_empty(), "modal blocks the live opening button callback")
		# A layout change must not regrant a fresh clock.
		root.size += Vector2i(39,0)
		await _frames()
		_check(_session.current_view().decision_clock.deadline_ms==clock.deadline_ms and
			strip._stamp==Vector2i(d.request_id,d.revision),flow+": reflow preserves request and deadline")
		await _tap(strip._replace if flow=="redraw" else strip._keep)
	var current := _session.current_view()
	var k: Session.Kernel = _session._kernel
	var record := k.replay_record()
	var next_hand: Array = current.hand.map(func(c: Dictionary) -> int: return int(c.id))
	var count_redraw: int = current.events.filter(func(e: Dictionary) -> bool: return e.kind=="opening_redraw").size()
	_check(not strip.visible and current.decision.get("kind")!="opening_hand" and record.setup.opening_redraw=="once",
		flow+": no second free use; strip and old clock close")
	var wanted: Array = [] if flow=="timeout" else [[d.request_id,d.revision,selected.id]]
	_check(record.commands.size()>count and record.commands[count].option==selected.id and _sent==wanted,
		flow+": one real stamped option (timeout keeps hand without a click)")
	_check((count_redraw==1 and not hand.any(func(id: int) -> bool: return id in next_hand)) if flow=="redraw" else
		(count_redraw==0 and hand.all(func(id: int) -> bool: return id in next_hand)),
		flow+": existing zone rules replace or preserve the exact starting hand")
	_check(k.audit_zones().is_empty() and Replay.validate_replay(record,false).ok,
		flow+": strict replay and card conservation")
	var fake := record.duplicate(true)
	fake.setup.opening_redraw="twice"
	var missing := record.duplicate(true)
	missing.setup.erase("opening_redraw")
	_check(not Replay.validate_replay(fake,false).ok and not Replay.validate_replay(missing,false).ok,
		flow+": cannot claim an unoffered policy or remove policy from a new replay")
	await _screenshot(flow+"-after")
