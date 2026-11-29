extends "res://tests/test_native_demo_front.gd"

const Session := preload("res://application/match_session.gd")
const F := preload("res://tests/yuanshou_play_fixture.gd")
const Calls := preload("res://appearance/pc_card_calls.gd")

var session: Session
var board: Control
var host: Control
var cap: AudioEffectCapture
var casts := {}
var replies := {}
var mode_card := {}


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and DirAccess.dir_exists_absolute(out),"Windows native table with fresh profile"): return
	create_timer(85.0).timeout.connect(func():ck(false,"Yuanshou fixture timeout"))
	root.size = Vector2i(1334,750)
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("yuanshou-three-seats",PASS_A): return
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("voice",85)
	Prefs.live().set_audio_enabled("voice",true)
	Prefs.live().choose_audio_level("music",0)
	Prefs.live().choose_hand_pick_voice(false)
	Prefs.live().choose_response_preselection(false)
	if not await tap("Classic") or not await tap("Entry_6") or not await tap("Section_command") or not await tap("StartGame"): return
	host=app._board
	board=host._table
	session=host._session
	session.changed.connect(func(_v:Dictionary): session._timer.stop.call_deferred())

	var first := session.current_view()
	var k := session._kernel
	if not ck(app.state=="match" and first.mode_id==F.Deck.YUANSHOU_MODE and first.players.size()==6 and first.viewer==4
			and first.owned_seats==[0,2,4] and first.decision.is_empty() and first.yuanshou_pending==0,
		"lobby opens real group 40; commander is focused, upper wing owns first play"): return
	if not ck(k._cards.size()==155 and first.deck_count==129 and first.players[0].hand_count==6
		and first.players.slice(1).all(func(p): return p.hand_count==4),"155-card shuffle, six four-card deals, upper wing actually draws two"): return
	var switch:Control=board._yuanshou_switch
	var footer:Control=board.get_node_or_null("YuanshouOperation")
	if not ck(footer!=null and not board._pc_count.visible, "SanJun table mounts only the source-style hand counter"):return
	var hand_rect:Rect2=board._scroll.get_rect()
	if not ck(is_equal_approx(hand_rect.position.x,242.0) and is_equal_approx(board.size.x-hand_rect.end.x,300.0)
		and hand_rect.size.y>=138.0 and hand_rect.end.y==board.size.y,
		"real hand ScrollContainer has the source gutters and room for selected card lift"):return
	if not ck(footer.shade.get_rect().is_equal_approx(Rect2(0,450,1334,300)) and is_equal_approx(footer.shade.color.a,0.3)
		and footer.counter.get_rect().is_equal_approx(Rect2(140,622.5,100,25))
		and footer.shade.mouse_filter==Control.MOUSE_FILTER_IGNORE and footer.counter.mouse_filter==Control.MOUSE_FILTER_IGNORE,
		"mounted source shade and nine-patch are passive, at their design anchors"):return
	var deal_deadline:=Time.get_ticks_msec()+1500
	while (board._draw_motion==null or board._draw_motion.get_child_count()==0) and Time.get_ticks_msec()<deal_deadline:
		await process_frame
	var fixed:Dictionary=board._seat_origins()
	if not ck(board._draw_motion!=null and board._draw_motion.get_child_count()>=6
		and board._draw_motion.get_children().filter(func(n):return str(n.name).begins_with("RemoteDraw_")).size()==5,
		"initial publication creates six moving groups; all five non-focused hands are backs"): return
	var remote:Node2D=board._draw_motion.find_child("RemoteDraw_*",true,false)
	var from:=remote.position
	await create_timer(0.19).timeout
	if not ck(remote.position!=from and remote.get_child(0).texture is AtlasTexture,
		"rendered deck backs actually change position before landing"): return
	if not ck(switch._lights[0].visible and switch._pulse!=null and switch._lights[0].modulate.a<0.95
		and not switch._lights[4].visible,"other player-owned active seat uses retail pulse timings"): return
	await _draw("01-yuanshou-opening-and-pending.png")
	if not ck(switch._selected[4].visible and not switch._normal[4].visible
		and switch._selected[4].size==Vector2(161,135) and switch._normal[0].size==Vector2(146,120),
		"source plate sizes and layers are retained without stretching"): return
	if not ck(F.LOCAL.all(func(id):
		var tile:TextureRect=switch._portraits[id]
		return (tile.texture.resource_path.ends_with("icon_%s.png"%first.players[id].hero)
			and tile.size==Vector2(88,88) and tile.get_parent().scale==Vector2(.8,.8)
			and not switch._names[id].text.is_empty() and switch._names[id].get_parent().size==Vector2(88,20))),
		"independent retail small icon and source name strip for each owned seat"): return

	Prefs.live().choose_motion("reduced")
	if not ck(switch._lights[0].visible and switch._pulse==null and switch._lights[0].modulate.a==1.0,
		"reduced motion leaves one static and readable pending plate"): return
	Prefs.live().choose_motion("full")
	if not ck(switch._pulse!=null and switch._lights[0].visible,"restoring motion restarts the pending pulse"):return
	var help:Control=board.get_node("MatchHelp")
	await click_here(help.get_global_transform_with_canvas()*Vector2(25,43))
	if not ck(board._help.visible and session.current_view().viewer==4,"extended touch strip does not steal corner help"):return
	await click_here(help.get_global_transform_with_canvas()*Vector2(25,43))
	if not ck(not board._help.visible,"corner help still closes without changing hands"):return

	var pending:Dictionary=k.view_for_yuanshou_player(0,0).decision
	var t0:int=session._clock_end
	var stock_hash:String=k.fingerprint()
	if not ck(not session.set_yuanshou_focus(1) and not session.local_choice(pending.request_id,pending.revision,pending.options[0].id)
		and k.view_for_yuanshou_player(0,3).is_empty(),"enemy focus denied; commander cannot submit upper wing's request"): return
	cap=AudioEffectCapture.new()
	cap.buffer_length=2.0
	AudioServer.add_bus()
	var bus:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,"YuanshouReceipt")
	AudioServer.add_bus_effect(bus,cap)
	for lane:AudioStreamPlayer in host._battle_audio._card_call_players:
		lane.bus="YuanshouReceipt"

	host._battle_audio._menu_fx.bus="YuanshouReceipt"
	cap.clear_buffer()
	var tr:Transform2D=switch.get_global_transform_with_canvas()
	await mouse(tr*Vector2(95,110),true)
	if not ck(switch._armed==4,"overlapping source hitboxes preserve first live entry precedence"):return
	await mouse(tr*Vector2(95,158),false)
	if not ck(session.current_view().viewer==4 and switch._armed<0 and k.fingerprint()==stock_hash,
		"release over a different entry does not switch or dispatch a command"):return
	await mouse(tr*Vector2(95,164),true)
	if not ck(switch._armed==0 and session.current_view().viewer==4,
		"press alone does not switch while the view is armed"):return
	await mouse(tr*Vector2(95,164),false)
	if not ck(session.current_view().viewer==0 and not switch._lights[0].visible
		and switch._pulse==null and switch._selected[0].visible,
		"valid release swaps source frame and stops this pending pulse"):return
	if not await _focus(4):return
	await create_timer(0.12).timeout
	var quiet:=cap.get_buffer(cap.get_frames_available())
	proofs.append({"switch_audio_pcm_frames":quiet.size()})
	if not ck(Array(quiet).all(func(frame):return absf(frame.x)<0.0001 and absf(frame.y)<0.0001)
		and not host._battle_audio._menu_fx.playing
		and host._battle_audio._card_call_players.all(func(lane):return not lane.playing),
		"verified silent switch and cancelled gesture on the card/menu WASAPI bus"):return
	var idsets := {}
	for seat in [4,2,0,4]:
		if not await _focus(seat):return
		var v:=session.current_view()
		idsets[seat]=v.hand.map(func(c):return c.id)
		var mounted:Array=board._row.get_children().map(func(tile):return int(String(tile.name).trim_prefix("Hand_")))
		if not ck(v.viewer==seat and v.hand.size()==v.players[seat].hand_count and mounted==idsets[seat] and board._seat_origins()==fixed
			and board._layout_seats[seat].is_local_seat and (seat==0 or v.decision.is_empty()),
			"switch seat %d replaces only the private hand / controls; all six positions stay fixed"%seat): return
		if not ck(k.fingerprint()==stock_hash and session._clock_end==t0,"switching cannot submit or extend another seat's pending clock"): return
		var own:Dictionary=v.players[seat]
		var hand_limit:=maxi(0,int(own.get("hand_limit",own.hp)))
		if not ck(footer.counter.visible and footer.numbers.held=="%d/"%own.hand_count and footer.numbers.limit==str(hand_limit),
			"left plate reads focused seat %d: %d/%d"%[seat,own.hand_count,hand_limit]):return
		await frames(3)
		var timer:Control=board._self_timebar
		if not ck(timer.is_visible_in_tree()==(seat==0),"visible clock follows the request owner, not the portrait selected before switching"):return
		if seat==0:
			var fraction:float=timer.fraction
			await create_timer(0.13).timeout
			if not ck(timer.deadline_ms==t0 and timer.fraction>0.0 and timer.fraction<fraction,
				"focused vanguard resumes the original live deadline with a shrinking fill"):return
			if not ck(absf(board._prompt.get_rect().get_center().y-(timer.position.y+timer.size.y*0.5)-2.0)<0.75,
				"original prompt stays over the live time bar, not a detached line"):return
			await _draw("06-yuanshou-operation.png")
			var use:Dictionary=v.decision.options.filter(func(o):return o.action=="use" and o.card>=0)[0]
			var tile:=board.find_child("Hand_%d"%int(use.card),true,false) as Control
			await click_here(_at(tile))
			if not ck(board._selected_id==int(use.card) and k.fingerprint()==stock_hash,
				"draft is visible but unsubmitted before leaving the acting seat"):return
	if not ck(not idsets[0].any(func(i):return i in idsets[2] or i in idsets[4])
		and not idsets[2].any(func(i):return i in idsets[4]),"physical hands are distinct, no second hidden hand in the strip"): return


	for i in 65:
		var actor:int=k.waiting_seat()
		if actor<0:break
		if actor in F.LOCAL:
			if not await _focus(actor):return
			var v:=session.current_view()
			if not ck(v.viewer==actor and v.decision.actor==actor,"local options only visible from owning seat %d"%actor): return
			var op:=F.choose(v,casts,replies)
			if not await _play(v,op,i):return
		else:
			# Stand-in for the opponent only. Production handles the same legal request and
			# emits real effects; no edits to a hand, draw pile, request, or local command.
			var their:Dictionary=k.view_for(actor)
			var op:=F.choose(their,casts,replies)
			if not ck(k.submit(actor,their.decision.request_id,their.decision.revision,op.id).ok,"fixture opponent legal choice"): return
			session._publish()
		if casts.size()==3 and replies.size()==3 and not mode_card.is_empty():break

	if not ck(casts.size()==3 and replies.size()==3 and F.LOCAL.all(func(s):return casts.has(s) and replies.has(s)),
		"commander and both vanguards each really played and responded in a single lobby-started game"):return
	if not ck(not mode_card.is_empty(),"same lobby game also used a physical native SanJun group trick"):return
	if not ck(Replay.validate_replay(k.replay_record(),false).ok and k.audit_zones().is_empty(),
		"seat-attributed input log replays strictly and physical cards are conserved"):return
	var real:=session.current_view()
	var mock:=real.duplicate(true)
	mock.players[0].alive=false
	mock.yuanshou_pending=0
	switch.present(mock,true,true)
	if not ck(switch._dead[0].visible and switch._dead[0].size==Vector2(58,95.5)
		and switch._normal[0].material!=null and switch._portraits[0].material!=null
		and not switch._lights[0].visible and switch._seat_under(Vector2(96,162))<0,
		"isolated defeated projection uses source death overlay, gray layers and no hit target"):return
	await _draw("05-switch-defeated-projection.png")
	switch.present(real,true,true)
	if not ck(not switch._dead[0].visible and switch._normal[0].material==null
		and switch._portraits[0].material==null,"alive projection clears death-only layers"):return
	proofs.append({"casts":casts,"responses":replies,"native_trick":mode_card,"seed":first.seed})
	_write()
	print("PC_YUANSHOU_LOBBY_THREE_SEATS PASS ",proofs.size())
	app.queue_free()
	await frames(15)
	quit()


func _focus(seat:int)->bool:
	if session.current_view().viewer==seat: return true
	var switch:Control=board._yuanshou_switch
	var at:Rect2=switch.hit_rect(seat)
	if not ck(at.has_area() and switch.is_visible_in_tree() and switch._seat_under(at.get_center())==seat,
		"switch widget reachable for real seat %d"%seat):return false
	await click_here(switch.get_global_transform_with_canvas()*at.get_center())
	return ck(session.current_view().viewer==seat and board._selected_id<0,"release focuses real seat %d and clears former draft"%seat)


func _play(v:Dictionary, op:Dictionary, index:int)->bool:
	var d:Dictionary=v.decision
	var actor:=int(d.actor)
	var card_id:=int(op.card)
	var k:=session._kernel
	var accepted:int=k.replay_record().commands.size()
	var sounded: bool=op.action in ["use","respond"] and card_id>=0 and op.skill==""
	var route: String=Calls.path(op.effective,op.get("nature",""),v.players[actor]) if sounded else ""
	if route.is_empty():sounded=false
	if sounded:
		for lane:AudioStreamPlayer in host._battle_audio._card_call_players:
			lane.stop()
			lane.stream=null
		cap.clear_buffer()
	var before: int=int(v.events.back().seq)
	if card_id>=0:
		var tile:=board.find_child("Hand_%d"%card_id,true,false) as Control
		if not ck(tile!=null and not tile.disabled,"play/reply uses actual visible tile"):
			print("FAILED OPTION ",d.kind," ",op)
			return false
		await click_here(_at(tile))
		if op.action=="use" and int(op.target)>=0 and op.target!=actor:
			await click_here(_at(board._layout_seats[op.target].face_hit))
		if not await _tap_board("ConfirmAction"): return false
	else:
		if not await _tap_board("Action_"+String(op.action)): return false
	var after:Dictionary=k.replay_record()
	if not ck(after.commands.size()==accepted+1 and int(after.commands.back().actor)==actor and after.commands.back().option==op.id,
		"native UI dispatched one exact request as seat %d"%actor):
		print("FAILED COMMAND ", index, " ", d.kind, " ", op, " actual ", after.commands.back() if not after.commands.is_empty() else null)
		return false
	if op.action in ["use","respond"] and card_id>=0:
		var next:=session.current_view()
		var evt:Dictionary={}
		for ev:Dictionary in next.events:
			if ev.seq>before and ev.kind==op.action and ev.actor==actor and ev.get("shown",{}).get("id")==card_id:evt=ev;break
		if not ck(not evt.is_empty() and not next.hand.any(func(c):return c.id==card_id),
			"actual card left seat %d and became a public %s event"%[actor,op.action]):return false
		var on_table:bool=board._played._entries.any(func(row):return row.seq==evt.seq and row.actor==actor and row.id==card_id and row.start_size.x>0.0)
		if not ck(on_table,"shared native played-card flight has the focused seat's hand as origin"):return false
		if sounded:
			var has_stream:=false
			for lane:AudioStreamPlayer in host._battle_audio._card_call_players:
				if lane.stream!=null and lane.stream.resource_path.ends_with(route.get_file()):has_stream=true
			await create_timer(0.17).timeout
			var amplitude:=0.0
			for pair in cap.get_buffer(cap.get_frames_available()):amplitude=maxf(amplitude,absf(pair.x))
			if not ck(has_stream and amplitude>0.001,"seat %d %s dispatched %s to the real audio bus"%[actor,op.action,route.get_file()]):return false
			proofs.append({"seat":actor,"kind":op.action,"card":op.effective,"voice":route,"peak_db":linear_to_db(amplitude)})
		if op.action=="use":
			if not casts.has(actor):
				casts[actor]=op.effective
				await _draw("02-cast-seat-%d.png"%actor)
			elif op.effective in F.Deck.GROUP_TRICKS:
				mode_card={"seat":actor,"card":op.effective,"id":card_id}
				await _draw("04-yuanshou-native-trick.png")
		else:
			replies[actor]=op.effective
			await _draw("03-response-seat-%d.png"%actor)
	return true


func _tap_board(name:String)->bool:
	var hit:=board.find_child(name,true,false) as BaseButton
	if not ck(hit!=null and hit.is_visible_in_tree() and not hit.disabled,"available operation key "+name):
		print("DECISION ",session.current_view().decision)
		return false
	await click_here(_at(hit))
	return true


func _at(n:Control)->Vector2:
	return n.get_global_transform_with_canvas()*(n.size/2.0)
