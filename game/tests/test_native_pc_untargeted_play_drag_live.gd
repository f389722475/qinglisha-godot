extends "res://tests/test_original_pc_drag_use_zone_live.gd"
## Real local Army8 hand input; printed cards can confirm only their normal use.

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture),"real Windows window and isolated account"):
		quit(2)
		return
	create_timer(40).timeout.connect(func() -> void: _check(false,"fixture timed out"); _finish())
	AudioServer.set_bus_mute(0,true)
	Prefs.live().choose_response_preselection(false)
	Prefs.live().choose_card_slide(true)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	for card: String in ["jiu","wuzhong","shandian","wugu","nanman","wanjian","taoyuan"]:
		await _play_area_card(card)
	for card: String in ["nanman", "wanjian"]:
		await _play_area_card(card, true)
	_session.stop()
	_app.queue_free()
	await _frames()
	var errors := _checks.filter(func(row: Dictionary) -> bool: return not row.ok).size()
	var f := FileAccess.open(_capture.path_join("plays.json"),FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_checks,"  "))
		f.close()
	else:
		errors+=1
	print("PC_USE_ZONE_PLAYS checks=%d failures=%d" % [_checks.size(),errors])
	quit(0 if not errors else 1)


func _initial_play(printed: String) -> Session.Kernel:
	if printed == "taoyuan":
		# Actual Slash -> damage -> next own turn; never inject a public HP view.
		return _fixture_for(printed)
	var keys := [15,161,2,5,9,11,16,18].map(func(id: int) -> String: return Heroes.key(id))
	var cards: Array = [["spade",1,printed]]
	for i in 90: cards.append(["club",7,"shan" if printed == "wanjian" else "sha"])
	var s := Session.Kernel.new()
	if not s.start_military_hero_batch(2828,keys[0],Army.EIGHT,
			{"heroes":keys,"roles":Army.roles(Army.EIGHT),"deck":cards},Heroes.REVISION_B5_V1):
		return null
	for i in 24:
		var seat := s.waiting_seat()
		if seat<0: return null
		var d: Dictionary = s.view_for(seat).decision
		if seat == 0 and d.kind == "play": return s
		var chosen: Dictionary = d.options[0]
		for op: Dictionary in d.options:
			if op.action == "pass":
				chosen = op
				break
		if not s.submit(seat,d.request_id,d.revision,chosen.id).ok: return null
	return null


func _play_area_card(printed: String, direct := false) -> void:
	var k := _initial_play(printed)
	if not _check(k!=null,printed+": valid real local prompt"):return
	var wide := printed in ["shandian","wugu","wanjian"]
	root.size = Vector2i(1600,720) if wide else Vector2i(1334,750)
	var prefs := Prefs.live()
	prefs.choose_motion("off")
	_session.stop()
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_table = _app._table as Table
	_sent.clear()
	_table.choice_requested.connect(func(req: int, rev: int, choice: String) -> void: _sent.append([req,rev,choice]))
	_session._begin_live(k,Army.EIGHT)
	await _frames()
	prefs.choose_motion("full" if wide else "off")
	var before := _session.current_view()
	var d: Dictionary = before.decision
	var op: Dictionary = {}
	for option: Dictionary in d.options:
		if option.card==0 and option.effective==printed and option.target==0 and option.action=="use" and option.skill=="":
			op=option
			break
	var hand := _table.find_child("Hand_0",true,false) as Tile
	if not _check(hand!=null and not op.is_empty(),printed+": legal printed card and zero manual target"):
		return
	var rules := k.fingerprint()
	var local_to_window := _table.get_global_transform_with_canvas()
	var hit: Vector2 = local_to_window * (_table.size/2+Vector2(0,36*_table._ray_scale()))
	var zone: Node2D
	if direct:
		var locked := d.duplicate(true)
		locked.options.append(op.merged({"skill": "conversion"}, true))
		_check(_table._direct_group_click(0, locked).is_empty(), printed + ": ambiguous conversion requires intentional selection")
		locked.kind = "counter"
		_check(_table._direct_group_click(0, locked).is_empty(), printed + ": no shortcut in response")
		await _tap(hand)
	else:
		var click_cast := printed in ["nanman", "wanjian"]
		if not click_cast:
			await _tap(hand)
			_check(_table._selected_id==0 and _sent.is_empty() and k.fingerprint()==rules,
				printed+": normal click still does not commit")
		var outside: Vector2 = local_to_window * Vector2(_table.size.x/2,10)
		await _begin(_center(hand),outside)
		var drag := _table._card_drag
		zone = drag.use_zone if is_instance_valid(drag) else null
		var shape_ok: bool = is_instance_valid(zone) and zone.visible and not zone.in_area and hand._drag_detached
		_check(shape_ok,printed+": source light zone follows the correct hand print")
		_button(outside,false)
		await _frames()
		_check(_sent.is_empty() and k.fingerprint()==rules and not hand._drag_detached and _table._selected_id==(-1 if click_cast else 0),
			printed+": an invalid drop leaves the original draft and state alone")
		if not shape_ok: return
		await _begin(_center(hand),hit)
		_check(zone.in_area and zone.get("_hot").visible and _sent.is_empty() and k.fingerprint()==rules
			and _table._layout_seats.all(func(seat: Seat) -> bool: return seat._drag_target==Seat.DragTarget.NONE),
			printed+": hot drop zone has no manual seat cue and does not send before release")
		if printed in ["wugu","shandian"]: await _screenshot(printed+"-use-zone")
		_button(hit,false)
	await _frames()
	var after := _session.current_view()
	var emitted: Array = after.events.filter(func(e: Dictionary) -> bool:
		return e.kind=="use" and e.actor==0 and e.get("card")==printed and int(e.get("shown",{}).get("id",-1))==0)
	if not _check(_sent==[[d.request_id,d.revision,op.id]] and emitted.size()==1 and (direct or not zone.visible)
			and not after.hand.any(func(card: Dictionary) -> bool: return card.id==0),printed+": one exact command and one public accepted card"):
		return
	match printed:
		"jiu": _check(after.players[0].wine_ready and after.players[0].hp==before.players[0].hp,
			"wine prepares the local seat; not a rescue or manual target")
		"wuzhong": _check(after.hand.size()==before.hand.size()+1,"the usual personal draw of two follows")
		"shandian": _check(after.players[0].judgment.any(func(e: Dictionary) -> bool: return e.card.type=="shandian")
				and after.players[0].hp==before.players[0].hp,"lightning installs in own judgment zone without judging it early")
		"wugu": _check(after.decision.get("kind")=="harvest_pick" and after.harvest.target==0
				and after.harvest.slots.size()==8 and is_instance_valid(_table._harvest_panel) and _table._harvest_panel.visible
				and after.harvest.slots.all(func(slot: Dictionary) -> bool: return slot.taken_by==-1),
				"harvest creates the separate actual public pick tray without taking a card")
		"nanman","wanjian":
			var remote := k.waiting_seat()
			_check(remote>0 and k.view_for(remote).decision.get("kind")==("aoe_sha" if printed=="nanman" else "dodge"),
				printed+": first affected remote must respond normally")
		"taoyuan": _check(after.players[0].hp==before.players[0].hp+1,
			"orchard heals genuinely missing HP without selecting any portrait")
	if printed=="wugu": await _screenshot("wugu-separate-pick")
	_button(hit,false)
	await _frames()
	_check(_sent.size()==1 and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record()).ok,
		printed+": no replay duplicate or material-selector click-through")
