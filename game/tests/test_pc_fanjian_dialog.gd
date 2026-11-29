extends SceneTree
## Real Windows viewport and buttons, natural military deals. Every move uses
## the match kernel's current legal request. No mutation of RNG, hand or HP.
const Kernel:=preload("res://rules/match_kernel.gd")
const Session:=preload("res://application/match_session.gd")
const Army:=preload("res://content/pc_military_identity.gd")
const Heroes:=preload("res://content/pc_hero_batch01.gd")
const AI:=preload("res://rules/identity_ai.gd")
const Arena:=preload("res://presentation/original_pc/table/arena.tscn")
const Fan:=preload("res://presentation/original_pc/table/fanjian_picker.gd")
const Audio:=preload("res://presentation/battle/battle_audio.gd")
var out:=""
var k:Kernel
var table:Control
var game:Session
var audio:Audio
var signals_sent:=0
var accepted:=false
var seen:={}

func _initialize()->void:
	run.call_deferred()
func ck(ok:bool,note:String)->bool:
	if not ok:push_error("FANJIAN FAIL: "+note);quit(1)
	else:print("PASS ",note)
	return ok
func event_list(key:String)->Array:
	return k.view_for(0).events.filter(func(e:Dictionary)->bool:return e.kind==key and e.get("skill",e.get("effect",""))=="fanjian")
func frame(count:=3)->void:
	for i in count:await process_frame
func press(control:Control)->void:
	var p:=control.get_global_transform_with_canvas()*(control.size/2.0)
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true)
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p
		e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;root.push_input(e,true)
	await frame()
func shot(file:String)->void:
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(out.path_join(file+".png"))==OK,"capture "+file)

func start(as_receiver:bool,hold_yingzi:=false)->bool:
	k=Kernel.new()
	var ids:=[3,12,5,9,13,7,11,16] if as_receiver else [12,3,5,9,13,7,11,16]
	var heroes:=ids.map(func(id:int)->String:return Heroes.key(id))
	if not k.start_military_hero_batch(278,heroes[0],Army.EIGHT,{"roles":Army.roles(Army.EIGHT),"heroes":heroes},Heroes.REVISION_B5_V1):return false
	var who:=1 if as_receiver else 0
	for i in 180:
		var actor:=k.waiting_seat()
		if actor<0:return false
		var view:=k.view_for(actor);var d:Dictionary=view.decision
		if hold_yingzi and actor==0 and d.get("effect")=="yingzi" and d.get("kind")=="pc_hero_skill":return true
		var op:=AI.pick(view)
		if actor==who and d.kind=="play":
			if not as_receiver:return true
			for o:Dictionary in d.options:
				if o.action=="pc_use_hero_skill" and o.skill=="fanjian":op=o;break
		elif d.kind=="pc_hero_skill" and actor==1 and d.effect=="fanjian":
			for o:Dictionary in d.options:
				if o.action=="select_target" and o.target==0:op=o;break
		elif as_receiver and d.kind=="play":
			for o:Dictionary in d.options:
				if o.action=="end":op=o;break
		if op.is_empty() or not k.submit(actor,d.request_id,d.revision,op.id).ok:
			print("preparation stopped at ",actor," / ",d.get("kind")," / ",d.get("effect"))
			return false
		if as_receiver and Fan.matches(k.view_for(0).decision):return true
	print("no reply after natural turn progression; next seat=",k.waiting_seat())
	return false

func open_table(seconds:=Session.DEMO_PLAY_SECONDS)->void:
	table=Arena.instantiate()
	table.assemble(8);root.add_child(table);table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game=Session.new();root.add_child(game);game.local_pc_play_seconds=seconds
	audio=Audio.new()
	audio.music=AudioStreamPlayer.new();audio.add_child(audio.music)
	audio.voice=AudioStreamPlayer.new();audio.add_child(audio.voice)
	root.add_child(audio)
	game.presentation_events.connect(func(ev:Array[Dictionary],view:Dictionary)->void:audio.present(ev,view,"",true))
	signals_sent=0;accepted=false
	table.choice_requested.connect(func(request:int,revision:int,id:String)->void:
		signals_sent+=1;accepted=game.local_choice(request,revision,id))
	game.changed.connect(table.apply_view);game._begin_live(k,Army.EIGHT)
	await frame(7)

func close_table()->void:
	game.stop();game.queue_free();table.queue_free();audio.queue_free()
	await frame()

func run()->void:
	create_timer(30).timeout.connect(func()->void:push_error("fanjian test timed out");quit(1))
	for a:String in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if not ck(out.is_absolute_path() and DisplayServer.get_name()=="Windows" and root.size==Vector2i(1334,750),"actual 1334x750 Windows viewport"):return
	for invoke:bool in [true,false]:
		if not ck(start(false,true),"Zhou Yu enters original optional YingZi window"):return
		await open_table()
		var old:int=k.view_for(0).hand.size()
		if not ck(table._prompt.text=="你可发动英姿，多摸1张牌" and table._yingzi_hint.get_parsed_text()==table._prompt.text
			and table._yingzi_hint.text.contains("[color=#8ffff6]英姿[/color]") and table._fanjian==null,
			"YingZi uses the native light-cyan skill name and optional draw wording, not the suit dialog"):return
		var yes:=table.find_child("Action_invoke",true,false) as Button
		var no:=table.find_child("Action_pass",true,false) as Button
		if not ck(yes.text=="确定" and no.text=="取消" and table._prompt.position.y>yes.get_global_rect().end.y,"YingZi uses source Confirm/Cancel plates, hint above the hand"):return
		if invoke:await shot("00-yingzi-offer")
		await press(table.find_child("Action_invoke" if invoke else "Action_pass",true,false))
		var es:Array=k.view_for(0).events.filter(func(e:Dictionary)->bool:return e.kind=="skill" and int(e.get("native_spell_id",0))==55)
		if not ck(accepted and signals_sent==1 and k.view_for(0).hand.size()==old+2+int(invoke) and es.size()==int(invoke),"accept draws three and announces; decline draws two without a skill event"):return
		if invoke:
			await create_timer(0.08).timeout
			if not ck(audio.voice.playing and audio.voice.get_playback_position()>0 and audio.voice.stream.resource_path.get_file().begins_with("SKILL_55_12_"),"actual registered YingZi voice plays after accepted command"):return
		await close_table()
	if not ck(start(false),"Zhou Yu reaches legal play from a natural eight-seat deal"):return
	await open_table()
	var button:=table.find_child("Skill_1",true,false) as Control
	# Find by binding, not text aliases shared by Jie/Mou heroes.
	for n:Node in table.get_node("SkillArea").get_children():
		if n is Button and n.text=="反间" and not n.disabled:button=n
	if not ck(is_instance_valid(button) and not button.disabled,"classic spell 56 rail button available"):return
	await press(button)
	if not ck(k.view_for(0).decision.effect=="fanjian" and table._skill_input.mode=="forced_portrait" and table._fanjian==null,"caster chooses the other general, not a suit or a list of names"):return
	await press(table._layout_seats[1].face_hit)
	if not ck(int(table._target)==1 and signals_sent==1 and event_list("skill").is_empty(),"target tap does not dispatch before confirm"):return
	await shot("01-caster-chooses-seat")
	await press(table.find_child("ConfirmAction",true,false))
	if not ck(signals_sent==2 and accepted and k.waiting_seat()==1 and Fan.matches(k.view_for(1).decision),"caster commits and the other seat alone receives the suit request"):return
	await create_timer(0.08).timeout
	if not ck(audio.voice.playing and audio.voice.get_playback_position()>0 and audio.voice.stream.resource_path.get_file().begins_with("SKILL_56_12_"),"actual registered FanJian voice plays on activation"):return
	await close_table()
	for suit:String in Fan.SUITS:
		if not ck(start(true),"opponent's real FanJian gives a local guess"):return
		await open_table()
		var d:Dictionary=k.view_for(0).decision
		var picker:Fan=table._fanjian
		var hp:int=k.view_for(0).players[0].hp
		var hand:int=k.view_for(0).hand.size()
		print("guess =",suit," picker=",is_instance_valid(picker)," command lane=",table._flow.visible," self timer=",table._self_timebar.visible,
			" window=",game.current_view().get("decision_clock",{}))
		if not ck(picker!=null and picker.visible and picker._buttons.size()==4 and not table._flow.visible and not table._self_timebar.visible
			and picker._clock.visible and not d.has("shown"),"native four-suit dialog, only its timer, no hidden hand revealed"):return
		for i in Fan.SUITS.size():
			var b:=picker._buttons[i]
			if not ck(b.texture_normal.resource_path.ends_with("/dialog_pokercolor%d.png"%i)
				and (b.position+b.size/2.0).is_equal_approx(Vector2(397+180*i,180.5)) and b.size==Vector2(119,121),
				"native suit asset/order/center "+Fan.NAMES[i]):return
		if suit=="heart":
			var frac:float=picker._clock.fraction
			await create_timer(0.22).timeout
			if not ck(picker._clock.fraction<frac and signals_sent==0,"source dialog follows real decision clock before any click"):return
			await shot("02-guess-suits")
		await press(picker.get_node("SpellTitleBand/Suit_"+suit))
		if not ck(accepted and signals_sent==1 and not picker.visible,"one suit click submits and closes, no confirm"):return
		var got:=event_list("skill_given")
		var guesses:=event_list("suit_guess")
		if not ck(got.size()==1 and guesses.size()==1 and k.view_for(0).hand.size()==hand+1
			and guesses[0].suit==suit and guesses[0].correct==(got[0].shown.suit==suit),"display and transfer one real card after the guess"):return
		var correct:bool=guesses[0].correct
		var damage:Array=k.view_for(0).events.filter(func(e:Dictionary)->bool:return e.kind=="damage" and int(e.actor)==1 and int(e.target)==0)
		if not ck(k.view_for(0).players[0].hp==hp-int(not correct) and damage.size()==int(not correct)
			and k.audit_zones().is_empty(),"wrong guess causes source damage, correct guess has none"):return
		seen[correct]=true
		await close_table()
	if not ck(seen.size()==2,"natural fixture covers both correct and wrong branches"):return
	if not ck(start(true),"prepare the real mandatory request for expiry"):return
	await open_table(1)
	var expiry:int=game.current_view().decision_clock.deadline_ms
	await create_timer(0.19).timeout
	if not ck(game.current_view().decision_clock.deadline_ms==expiry,"republication may not restart the suit choice deadline"):return
	var wait_to:=Time.get_ticks_msec()+1850
	while event_list("suit_guess").is_empty() and Time.get_ticks_msec()<wait_to:await process_frame
	if not ck(event_list("suit_guess").size()==1 and event_list("skill_given").size()==1 and signals_sent==0
		and not table._fanjian.visible,"local timeout settles one legal guess via MatchSession, without clicking a button"):return
	await close_table()
	print("PC_FANJIAN_56_PASS")
	quit(0)
