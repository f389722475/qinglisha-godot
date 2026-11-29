extends "res://tests/test_native_pc_trick_drag_live.gd"
## Input goes through the production table. Targeting does not settle nested requests.

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture),"actual Windows window and isolated profile"):
		quit(2)
		return
	create_timer(36).timeout.connect(func() -> void: _check(false,"timed out"); _finish())
	AudioServer.set_bus_mute(0,true)
	Prefs.live().choose_card_slide(true)
	Prefs.live().choose_motion("off")
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	for route: String in ["lebu","bingliang","huogong-other","huogong-self","huogong-last"]:
		await _exercise_delay_fire(route)
	_session.stop()
	_app.queue_free()
	await _frames()
	var errors := _checks.filter(func(row: Dictionary) -> bool: return not row.ok).size()
	var f := FileAccess.open(_capture.path_join("delayed-fire.json"),FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_checks,"  "))
		f.close()
	else: errors+=1
	print("PC_DELAYED_FIRE_DRAG checks=%d failures=%d" % [_checks.size(),errors])
	quit(0 if errors==0 else 1)


func _fixture_delay_fire(printed: String, drain: bool) -> Session.Kernel:
	var keys := [15,161,2,5,9,11,16,18].map(func(id: int) -> String: return Heroes.key(id))
	var cards: Array = [["diamond",12,printed]]
	for i in range(1,91):
		cards.append(["club",4,printed] if i==1 and printed!="huogong" else
			(["diamond",5,"chitu"] if drain else ["diamond",7,"sha"]))
	var k := Session.Kernel.new()
	if not k.start_military_hero_batch(2828,keys[0],Army.EIGHT,
			{"heroes":keys,"roles":Army.roles(Army.EIGHT),"deck":cards},Heroes.REVISION_B5_V1):
		return null
	for i in 26:
		var seat := k.waiting_seat()
		if seat<0: return null
		var d: Dictionary = k.view_for(seat).decision
		if seat==0 and d.kind=="play": return k
		var op: Dictionary = d.options[0]
		for offered: Dictionary in d.options:
			if offered.action=="pass":
				op=offered
				break
		if not k.submit(seat,d.request_id,d.revision,op.id).ok: return null
	return null


func _offered_target(d: Dictionary, printed: String, id: int, seat: int) -> Dictionary:
	for op: Dictionary in d.get("options",[]):
		if op.card==id and op.get("effective")==printed and op.action=="use" and op.skill=="" and op.target==seat:
			return op
	return {}


func _exercise_delay_fire(route: String) -> void:
	var printed := "huogong" if route.begins_with("huogong") else route
	var last_only := route=="huogong-last"
	var target := 0 if route=="huogong-self" else 1
	root.size = Vector2i(1600,720) if printed=="huogong" else Vector2i(1334,750)
	var k := _fixture_delay_fire(printed,last_only)
	if not _check(k!=null,route+": real Army8 prompts"):return
	_session.stop()
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_table = _app._table as Table
	_sent.clear()
	_table.choice_requested.connect(func(req: int, rev: int, id: String) -> void: _sent.append([req,rev,id]))
	_session._begin_live(k,Army.EIGHT)
	await _frames()
	if last_only:
		# Spend every other physical card through real session equip (including swaps).
		while _session.current_view().hand.size()>1:
			var v := _session.current_view()
			var id := -1
			for material: Dictionary in v.hand:
				if material.type=="chitu":
					id=int(material.id)
					break
			var slot := _offered_target(v.decision,"chitu",id,0)
			if not _check(not slot.is_empty() and _session.local_choice(v.decision.request_id,v.decision.revision,slot.id),
					"last-card fixture spends a legal real mount"):return
		await _frames()
	var before := _session.current_view()
	var d: Dictionary = before.decision
	var op := _offered_target(d,printed,0,target)
	var hand := _table.find_child("Hand_0",true,false) as Tile
	if not _check(hand!=null and not op.is_empty(),route+": exact usable card in a real hand"):return
	var reject := -1
	if printed=="lebu" or last_only: reject=0
	elif printed=="bingliang": reject=4
	var invalid_at := _center(_table._layout_seats[reject].face_hit) if reject>=0 else (
		_table.get_global_transform_with_canvas()*(_table.size*Vector2(0.5,0.54)))
	if not _check(reject<0 or _offered_target(d,printed,0,reject).is_empty(),route+": rejected destination has no offered command"):
		return
	var fingerprint := k.fingerprint()
	await _tap(hand)
	_check(_table._selected_id==0 and _sent.is_empty() and k.fingerprint()==fingerprint,route+": simple click is only selection")
	await _begin(_center(hand),invalid_at)
	var drag := _table._card_drag
	var preview := is_instance_valid(drag) and drag.dragging
	_check(preview and drag.hovered_seat==-1,route+": invalid aim still shows preview but no accepted target")
	_button(invalid_at,false)
	await _frames()
	_check(_sent.is_empty() and k.fingerprint()==fingerprint and _table._selected_id==0,route+": rejected drop preserves the real draft")
	if not preview or last_only:return
	var face := _center(_table._layout_seats[target].face_hit)
	await _begin(_center(hand),face)
	if not _check(drag.dragging and drag.hovered_seat==target and _sent.is_empty() and k.fingerprint()==fingerprint,
			route+": native target ray locks only after a valid hit, no preview commit"):return
	await _screenshot(route+"-aim")
	_button(face,false)
	await _frames()
	var next := _session.current_view()
	var uses: Array = next.events.filter(func(e: Dictionary) -> bool:
		return e.kind=="use" and e.actor==0 and e.get("card")==printed and int(e.get("target",-1))==target)
	if not _check(_sent==[[d.request_id,d.revision,op.id]] and uses.size()==1 and not drag.visible
			and not next.hand.any(func(card: Dictionary) -> bool: return card.id==0),route+": one stamped command for the right destination"):
		return
	if printed!="huogong":
		_check(next.players[target].judgment.any(func(e: Dictionary) -> bool: return e.card.type==printed)
			and next.players[target].hp==before.players[target].hp,route+": installs only, no premature judgment or damage")
		var second := _table.find_child("Hand_1",true,false) as Tile
		if not _check(second!=null and _offered_target(next.decision,printed,1,target).is_empty(),
				route+": current occupied slot no longer offers that target"):return
		await _begin(_center(second),face)
		_check(drag.dragging and drag.hovered_seat==-1,route+": duplicate slot gets no eligible cue")
		_button(face,false)
		await _frames()
		_check(_sent.size()==1 and _session.current_view().hand.any(func(card: Dictionary) -> bool: return card.id==1),
			route+": rejected duplicate drop spends nothing")
	else:
		var show: Dictionary = k.view_for(target).decision
		if not _check(k.waiting_seat()==target and show.kind=="fire_show" and not next.has("fire_reveal")
				and (target==0 or next.decision.is_empty()),route+": awaits a separate authorized disclosure, without showing an opponent card"):
			return
		if target==0:
			var show_tile := _table.find_child("Hand_1",true,false) as Tile
			var confirm := _table.find_child("ConfirmAction",true,false) as BaseButton
			if not _check(show_tile!=null and confirm!=null and confirm.disabled and confirm.text=="展示",
					"self-fire displays its own separate, not-yet-committed show control"):return
			await _tap(show_tile)
			confirm = _table.find_child("ConfirmAction",true,false) as BaseButton
			if not _check(confirm!=null and not confirm.disabled,"the selected card enables the replacement show control"):
				return
			await _tap(confirm)
			var pay := _session.current_view()
			_check(_sent.size()==2 and pay.decision.get("kind")=="fire_pay"
				and int(pay.get("fire_reveal",{}).get("shown",{}).get("id",-1))==1
				and pay.hand.any(func(card: Dictionary) -> bool: return card.id==1),
				"separate disclosure shows the exact card and does not itself discard or deal damage")
			var pass_button := _table.find_child("Action_pass",true,false) as BaseButton
			if not _check(pass_button!=null,"fire payment remains separately cancellable"):return
			await _tap(pass_button)
			_check(_sent.size()==3 and _session.current_view().players[0].hp==before.players[0].hp,
				"declining payment does not automatically hurt the self-target")
	var count := _sent.size()
	_button(face,false)
	await _frames()
	_check(_sent.size()==count and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record()).ok,
		route+": no duplicate command, hand reveal or zone corruption after a second release")
