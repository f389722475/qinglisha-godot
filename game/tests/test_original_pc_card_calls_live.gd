extends SceneTree
const Scene:=preload("res://presentation/original_pc/front/demo_match.tscn")
const App:=preload("res://presentation/original_pc/front/demo_match.gd")
const Session:=preload("res://application/match_session.gd")
const Army:=preload("res://content/pc_military_identity.gd")
const Heroes:=preload("res://content/pc_hero_batch01.gd")
const Replay:=preload("res://rules/replay_codec.gd")
const Prefs:=preload("res://application/client_preferences.gd")
const WIDE:=Vector2i(1334,750)
var _app:App
var _session:Session
var _out:=""
func _initialize()->void:call_deferred("_run")
func _ok(value:bool,message:String)->bool:
	if not value:printerr("CARD_CALL FAIL ",message);quit(1)
	return value
func _settle()->void:
	for i in 4:await process_frame
func _view()->Dictionary:return _session.current_view()
func _card_event(kind:String,id:int)->Dictionary:
	for ev:Dictionary in _view().events:
		if ev.kind==kind and int(ev.get("shown",{}).get("id",-1))==id:return ev
	return {}
func _tap(key:String)->bool:
	await _settle()
	var b:=_app.find_child(key,true,false) as BaseButton
	if not _ok(b!=null and b.is_visible_in_tree() and not b.disabled,"physical button "+key):return false
	var pos:=b.get_global_rect().get_center()
	var m:=InputEventMouseMotion.new();m.position=pos;m.global_position=pos;root.push_input(m,true)
	for pressed:bool in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=pos;e.global_position=pos;e.pressed=pressed
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;root.push_input(e,true)
	await _settle();return true
## Actual hand/seat/confirm input; measure the card channel independently of music/hits.
var facts:Array=[]
var audio_failures:=0
var _call_players:Array[AudioStreamPlayer]=[]

func mark(ok:bool, what:String, data:Dictionary={})->void:
	data=data.duplicate();data.check=what;data.ok=ok;facts.append(data)
	if not ok:audio_failures+=1;printerr("CARD_CALL FAIL ",what)

func _run()->void:
	var args:=OS.get_cmdline_user_args()
	for arg:String in args:
		if arg.begins_with("--capture-dir="):_out=arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name()=="Windows" and AudioServer.get_driver_name()!="Dummy" and "--isolated-prefs" in args and _out.is_absolute_path(),"Windows / hardware audio and isolated profile"):return
	root.size=WIDE;root.unresizable=true
	Prefs.live().choose_motion("off");Prefs.live().choose_audio_level("music",0)
	# Only card speech may reach this meter. Mute this test process's OS output, not its measured bus.
	Prefs.live().choose_audio_level("effects",0);Prefs.live().choose_audio_level("voice",100)
	AudioServer.set_bus_mute(0,true)
	_app=Scene.instantiate() as App;root.add_child(_app)
	_session=_app.get_node("MatchSession") as Session
	_session.changed.connect(func(_v:Dictionary)->void:_session._timer.stop.call_deferred())
	_session.military_identity_replay_root=_out
	var pick:=_app.find_child("CardPick",true,false) as AudioStreamPlayer
	_call_players=_app._battle_audio._card_call_players
	for i in _call_players.size():
		_meter_bus(_call_players[i],"CardCallMeter%d"%i)
	if pick!=null:_meter_bus(pick,"CardPickMeter")
	for female:bool in [false,true]:
		var s:=_deal_voice(female)
		if not _ok(s!=null,"real eight-player deal"):return
		_session.stop();_app._rule_mode=Army.EIGHT;_app._new_table();_session._begin_live(s,Army.EIGHT)
		await _settle()
		var sample:="card_1_%d.mp3"%(2 if female else 1)
		var pre:=s.fingerprint()
		if Prefs.live().has_method("choose_hand_pick_voice"):Prefs.live().call("choose_hand_pick_voice",female)
		if not await _tap("Hand_0"):return
		mark(s.fingerprint()==pre,"picking a card submits no game command")
		if female:
			await _meter(pick,sample,"opt-in hand pick: female")
			if not await _tap("Hand_0"):return
			mark(s.fingerprint()==pre and (pick==null or not pick.playing),"deselect does not speak again")
			if not await _tap("Hand_0"):return
			if pick!=null:
				var until:=Time.get_ticks_msec()+3500
				while pick.playing and Time.get_ticks_msec()<until:await process_frame
		else:
			mark(not _call_active() and (pick==null or not pick.playing),"original timing: no call on selection")
		if not await _tap("Seat_1") or not await _tap("ConfirmAction"):return
		await _meter(null,sample,"confirmed physical Sha: "+("female" if female else "male"))
		mark(int(_card_event("use",0).get("actor",-1))==0 and s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok,"actual played card / replay")
		Prefs.live().choose_hand_pick_voice(false)
		if not await _tap("Hand_1") or not await _tap("ConfirmAction"):return
		await _meter(null,"card_7_%d.mp3"%(2 if female else 1),"self-target trick: "+("female" if female else "male"),2600)
		if female:
			var until:=Time.get_ticks_msec()+4000
			while _call_active() and Time.get_ticks_msec()<until:await process_frame
			Prefs.live().choose_hand_pick_voice(true)
			if not await _tap("Hand_2") or not await _tap("Seat_1"):return
			var already:=pick.get_playback_position()
			if not await _tap("ConfirmAction"):return
			mark(already>0 and pick.playing and pick.get_playback_position()>=already and not _call_active() and not _card_event("use",2).is_empty(),"immediate confirmation of the same physical Duel keeps a single call")
	if not await _real_response(pick):return
	Prefs.live().choose_audio_level("effects",0)
	Prefs.live().choose_audio_level("voice",100)
	if not await _rapid_counter():return
	_session.stop()
	var f:=FileAccess.open(_out.path_join("card-calls-live.json"),FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"driver":AudioServer.get_driver_name(),"facts":facts,"failures":audio_failures},"  "));f.close()
	print("CARD_CALLS_LIVE facts=%d failures=%d"%[facts.size(),audio_failures]);quit(int(audio_failures!=0))

func _deal_voice(female:bool)->Session.Kernel:
	var ids:=[13 if female else 802,3,5,10,1,4,6,12]
	var deck:Array=[]
	for i in 84:deck.append([["spade",7,"sha"],["heart",7,"wuzhong"],["spade",1,"juedou"]][i] if i<3 else ["club",5,"chitu"])
	var setup:={"heroes":ids.map(func(id:int)->String:return Heroes.key(id)),"roles":["zhu","zhong","fan","nei","fan","fan","zhong","fan"],"deck":deck}
	var s:=Session.Kernel.new()
	if not s.start_military_hero_batch(278,Heroes.key(ids[0]),Army.EIGHT,setup,Heroes.REVISION_B5_V1):return null
	for i in 32:
		var a:=s.waiting_seat();var d:Dictionary=s.view_for(a).decision
		if d.kind=="play" and a==0:return s
		var pick:Dictionary=d.options[0]
		for o:Dictionary in d.options:
			if o.action=="pass":pick=o;break
		if not s.submit(a,d.request_id,d.revision,pick.id).ok:return null
	return null

func _real_response(pick:AudioStreamPlayer)->bool:
	_session.stop();Prefs.live().choose_hand_pick_voice(false)
	var ids:=[13,3,10,5,1,4,6,12]
	var deck:Array=[]
	for i in 84:deck.append(["spade",7,"sha"] if i%4==0 else (["heart",2,"shan"] if i%4==1 else ["club",5,"chitu"]))
	var cfg:={"heroes":ids.map(func(i:int)->String:return Heroes.key(i)),"roles":["zhong","zhu","fan","nei","fan","fan","zhong","fan"],"deck":deck}
	var s:=Session.Kernel.new()
	if not _ok(s.start_military_hero_batch(278,Heroes.key(13),Army.EIGHT,cfg,Heroes.REVISION_B5_V1),"response match"):return false
	var sha:Dictionary={}
	for i in 100:
		var a:=s.waiting_seat();var d:Dictionary=s.view_for(a).decision
		for op:Dictionary in d.options:
			if a==1 and op.action=="use" and op.effective=="sha" and op.target==0:sha=op;break
		var choice:Dictionary=d.options[0]
		if sha.is_empty():
			for op:Dictionary in d.options:
				if op.action in ["end","pass"]:choice=op;break
		else:choice=sha
		if not _ok(s.submit(a,d.request_id,d.revision,choice.id).ok,"legal opposing command"):return false
		if not sha.is_empty():break
	var dodge:Dictionary={}
	for i in 12:
		var seat:=s.waiting_seat();var d:Dictionary=s.view_for(seat).decision
		var pass_op:Dictionary={}
		for op:Dictionary in d.options:
			if seat==0 and op.action=="respond" and op.effective=="shan":dodge=op
			if op.action=="pass":pass_op=op
		if not dodge.is_empty() or pass_op.is_empty():break
		if not _ok(s.submit(seat,d.request_id,d.revision,pass_op.id).ok,"decline intervening optional skill"):return false
	if not _ok(s.waiting_seat()==0 and not dodge.is_empty(),"real local response window: "+s.view_for(s.waiting_seat()).decision.get("kind","none")):return false
	_app._rule_mode=Army.EIGHT;_app._new_table();_session._begin_live(s,Army.EIGHT)
	await _settle()
	if int(_app._table._selected_id)!=int(dodge.card):
		if not await _tap("Hand_%d"%int(dodge.card)):return false
	if not await _tap("ConfirmAction"):return false
	await _meter(null,"card_2_2.mp3","actual female Shan response",2200)
	var pair:Array[Dictionary]=[]
	for e:Dictionary in s.view_for(0).events:
		if (e.kind=="use" and e.card=="sha" and e.actor==1) or (e.kind=="respond" and e.card=="shan" and e.actor==0):pair.append(e)
	if not _ok(pair.size()==2 and s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok,"real Sha/Shan event pair"):return false
	var hub=_app._battle_audio
	hub.stop_battle()
	# The renderer may receive both public events in one update. They are taken
	# verbatim from the match above, not synthesised for the two audio calls.
	var v:=_view();hub.present(pair,v,"",true)
	await _meter(null,"card_1_1.mp3","batched leading Sha not erased")
	await _meter(null,"card_2_2.mp3","batched following Shan audible in its own lane",2200)
	var paused:=v.duplicate();paused.replay=true;paused.playing=false;hub.present(pair,paused,"",true)
	mark(not _call_active() and not pick.playing,"paused replay and seeking are silent")
	Prefs.live().choose_audio_level("voice",0);Prefs.live().choose_audio_level("effects",100)
	hub.present(pair,v,"",true)
	mark(not _call_active() and not pick.playing,"voice mute suppresses card speech with effects still on")
	return true

func _rapid_counter()->bool:
	_session.stop();_app._new_table()
	var ids:=[802,13,3,5,1,4,6,12]
	var deck:Array=[]
	for i in 84:
		deck.append(["spade",3,"shunshou"] if i==0 else (["spade",11,"wuxie"] if i==4 else ["club",5,"chitu"]))
	var config:={"heroes":ids.map(func(id:int)->String:return Heroes.key(id)),"roles":["zhu","fan","zhong","nei","fan","fan","zhong","fan"],"deck":deck}
	var s:=Session.Kernel.new()
	if not _ok(s.start_military_hero_batch(278,Heroes.key(ids[0]),Army.EIGHT,config,Heroes.REVISION_B5_V1),"rapid counter fixture"):return false
	for i in 32:
		var seat:=s.waiting_seat();var d:Dictionary=s.view_for(seat).decision
		if seat==0 and d.kind=="play":break
		var pick_option:Dictionary=d.options[0]
		for o:Dictionary in d.options:
			if o.action=="pass":pick_option=o;break
		if not _ok(s.submit(seat,d.request_id,d.revision,pick_option.id).ok,"legal fixture decision"):return false
	_session._begin_live(s,Army.EIGHT)
	await _settle()
	for key:String in ["Hand_0","Seat_1","ConfirmAction"]:
		if not await _tap(key):return false
	if not _ok(s.waiting_seat()==1 and s.view_for(1).decision.kind=="counter" and not _card_event("use",0).is_empty(),
		"production Snatch requires genuine Wuxie from seat 1"):return false
	await _meter(null,"card_4_1.mp3","retail Snatch audible before another accepted action")
	var spoken:=_playing_call("card_4_1.mp3")
	if not _ok(spoken!=null,"live leading call has its own lane"):return false
	var until:=Time.get_ticks_msec()+650
	while spoken.playing and spoken.get_playback_position()<0.37 and Time.get_ticks_msec()<until:await process_frame
	var before:=spoken.get_playback_position()
	var old_file:=spoken.stream.resource_path if spoken.stream!=null else ""
	var clip_secs:=spoken.stream.get_length() if spoken.stream!=null else 0.0
	var d:Dictionary=s.view_for(1).decision
	var op:Dictionary={}
	for option:Dictionary in d.options:
		if option.action=="respond" and option.get("effective")=="wuxie" and option.card==4:op=option;break
	if not _ok(not op.is_empty() and s.submit(1,d.request_id,d.revision,op.id).ok,"separate committed Wuxie command"):return false
	_session._publish()
	var first:=0.0
	var response:=0.0
	var first_peak:=-200.0
	var response_peak:=-200.0
	var concurrent:=false
	until=Time.get_ticks_msec()+950
	while Time.get_ticks_msec()<until:
		await process_frame
		var first_now:=0.0
		var response_now:=0.0
		var lead:=_playing_call("card_4_1.mp3")
		var reply:=_playing_call("card_13_2.mp3")
		if lead!=null:
			first_now=lead.get_playback_position()
			first_peak=maxf(first_peak,_peak(lead))
		if reply!=null:
			response_now=reply.get_playback_position()
			response_peak=maxf(response_peak,_peak(reply))
		first=maxf(first,first_now);response=maxf(response,response_now)
		concurrent=concurrent or (first_now>before+0.06 and response_now>0.06 and first_peak> -65 and response_peak> -65)
		if concurrent:break
	mark(before>0.22 and before<clip_secs-0.25 and response>0.06 and concurrent and not _card_event("respond",4).is_empty()
		and s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok,
		"separate accepted Snatch and Wuxie retain both voices through the next command",
		{"leading_file":old_file,"snatch_clip_seconds":clip_secs,"snatch_at_counter":before,
		"snatch_after_counter":first,"wuxie_after_counter":response,"snatch_peak_db":first_peak,
		"wuxie_peak_db":response_peak,"concurrent":concurrent})
	Prefs.live().choose_audio_level("voice",0)
	mark(not _call_active(),"live mute stops every overlapping card call")
	return true

func _call_active()->bool:
	return _call_players.any(func(player:AudioStreamPlayer)->bool:return player.playing)

func _playing_call(expected:String)->AudioStreamPlayer:
	for player:AudioStreamPlayer in _call_players:
		if player.playing and player.stream!=null and player.stream.resource_path.ends_with("/"+expected):return player
	return null

func _meter_bus(player:AudioStreamPlayer,label:String)->void:
	AudioServer.add_bus()
	var bus:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,label)
	player.bus=label

func _peak(player:AudioStreamPlayer)->float:
	var bus:=AudioServer.get_bus_index(player.bus)
	if bus<0:return -200
	return maxf(AudioServer.get_bus_peak_volume_left_db(bus,0),AudioServer.get_bus_peak_volume_right_db(bus,0))

func _meter(player:AudioStreamPlayer, expected:String, label:String, timeout:=850)->void:
	var peak:=-200.0;var secs:=0.0;var source:=""
	var until:=Time.get_ticks_msec()+timeout
	while Time.get_ticks_msec()<until:
		await process_frame
		var observed:=_playing_call(expected) if player==null else player
		if observed==null or not observed.playing or observed.stream==null:continue
		source=observed.stream.resource_path
		if not source.ends_with("/"+expected):continue
		secs=maxf(secs,observed.get_playback_position())
		peak=maxf(peak,_peak(observed))
		if secs>0.06 and peak> -75:break
	mark(source.ends_with("/"+expected) and secs>0.06 and peak> -75,label,{"source":source,"seconds":secs,"peak_db":peak,"sha256":FileAccess.get_sha256(source) if not source.is_empty() else ""})
