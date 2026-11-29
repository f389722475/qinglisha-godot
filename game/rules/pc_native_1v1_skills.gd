extends RefCounted
## Two original PC 30/4-only owners and its own resolution of physical spell 4001.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const T := preload("res://content/pc_native_1v1_table.gd")
const FRAME := "pc_duel30_skill"
const ASK := "pc_duel30_skill_choice"
const PLAY := "duel30_mouzhu_play"
const MOU := "duel30_mouzhu"
const YAN := "duel30_yanhuo"
const CUO := "duel30_cuorui"
const LIE := "duel30_liewei"
const FLOOD_ASK := "pc_duel30_flood"
const STRIP := "duel30_strip"
const DAMAGE := "duel30_damage"

static func cue(sim,seat:int,key:String)->void:
	sim._emit("skill",{"actor":seat,"skill":key})

static func deal(sim,seat:int,first_deal:bool)->int:
	if sim._has_skill(seat,CUO):
		sim._players[seat].duel30_skip_judge=true
		cue(sim,seat,CUO)
		return 2+sim._one.available(seat).size()
	return int(sim._one_state.ordinary[(0 if seat==sim._one_state.first else 1) if first_deal else 2])

static func skip_judge(sim,seat:int)->bool:
	if not sim._players[seat].get("duel30_skip_judge",false):return false
	sim._players[seat].erase("duel30_skip_judge")
	cue(sim,seat,CUO)
	sim._emit("phase_skipped",{"actor":seat,"phase":"judge","skill":CUO})
	sim._advance_phase("draw")
	return true

static func append_play(sim,seat:int,options:Array[Dictionary])->void:
	if seat!=sim._active or sim._phase!="play" or not sim._has_skill(seat,MOU):return
	var t:=1-seat
	if sim._players[seat].get("duel30_mou_epoch",-1)==F.epoch(sim) or not sim._present(t) or sim._players[t].hand.is_empty():return
	var op:Dictionary=sim._opt(PLAY,-1,t,MOU,MOU)
	op.label="谋诛：令对手交给你一张手牌";options.append(op)

static func mou(sim,seat:int)->void:
	sim._players[seat].duel30_mou_epoch=F.epoch(sim)
	cue(sim,seat,MOU)
	F.start(sim,FRAME,seat,MOU,"gift",{"target":1-seat})

static func before_cleanup(sim,source:int,t:int,reason:String)->bool:
	var p:Dictionary=sim._players[t]
	if not p.get("duel30_yan_offered",false) and sim._has_skill(t,YAN,true) and sim._present(1-t):
		p.duel30_yan_offered=true
		# Native YanHuo:20–31 counts hand plus equipped slots (max four), not delayed tricks.
		var n:int=p.hand.size()+mini(4,equips(sim,t).size())
		if n>0 and not sim._zone_choices(1-t,false,t).is_empty():
			F.start(sim,FRAME,t,YAN,"ask_yan",{"target":1-t,"left":n,"dead":t,"killer":source,"why":reason})
			return true
	if not p.get("duel30_lie_offered",false) and source==1-t and sim._present(source) and sim._has_skill(source,LIE):
		p.duel30_lie_offered=true
		F.start(sim,FRAME,source,LIE,"ask_lie",{"target":t,"dead":t,"killer":source,"why":reason})
		return true
	return false

static func finish_death_window(sim,f:Dictionary)->void:
	F.close(sim)
	var dead:=int(f.dead);var killer:=int(f.killer);var reason:=String(f.why)
	if not before_cleanup(sim,killer,dead,reason):sim._finish_death(killer,dead,reason)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"after_gift":
			if sim._present(a) and sim._present(t) and sim._players[t].hand.size()<sim._players[a].hand.size():f.step="retaliate"
			else:F.close(sim)
		"after_lie":finish_death_window(sim,f)
		"gift":
			for id:int in sim._players[t].hand:opts.append(F.card_option(sim,f,"duel30_give",id))
			F.ask(sim,f,t,opts,false,ASK,"谋诛：由你交出一张自己的手牌")
		"retaliate":
			for e:String in ["sha","juedou"]:
				if sim._native_blocked_target(a,e) or not sim._native_target_allowed(t,a,e):continue
				if e=="sha" and not sim._sha_in_range(t,a,sim._equipment(t,"weapon")):continue
				opts.append(F.choice(sim,f,"duel30_as_"+e,"视为对何进使用普通杀" if e=="sha" else "视为对何进使用决斗",-1,a))
			F.ask(sim,f,t,opts,false,ASK,"谋诛：由交牌的对手选择实际使用的牌")
		"ask_yan","ask_lie":
			var yan:bool=f.step=="ask_yan"
			opts.append(F.choice(sim,f,"duel30_accept","延祸：依次弃置对手的牌" if yan else "裂围：摸三张牌"))
			F.ask(sim,f,a,opts,true,ASK,"发动延祸？" if yan else "发动裂围？")
		"strip":
			opts=sim._zone_choices(t,false,a)
			if int(f.left)<=0 or opts.is_empty():finish_death_window(sim,f);return
			F.ask(sim,f,a,opts,false,ASK,"延祸：还可依次弃置 %d 张；手牌不可窥视"%int(f.left))

static func input(sim,who:int,op:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	match String(op.action):
		"duel30_give":
			var id:=int(op.card)
			if who!=t or id not in sim._players[t].hand:return
			f.step="after_gift"
			sim._native_move_begin()
			sim._take(t,id,false);sim._gain_hand_many(a,[id],MOU)
			sim._emit("gain",{"actor":a,"source":t,"amount":1,"skill":MOU})
			sim._native_move_end();sim._native_sp4_after_gain(a,1)
		"duel30_as_sha","duel30_as_juedou":
			F.close(sim)
			if op.action=="duel30_as_sha":
				sim._native_sp4_virtual_sha(t,[a],MOU,"",{"sp4_virtual_sha":true,"b4_cast_nature":true,"duel30_skill_owner":a})
			else:sim._native_virtual_trick(t,"juedou",[a],[],MOU,-1,0,a)
		"pass":finish_death_window(sim,f)
		"duel30_accept":
			if f.effect==YAN:cue(sim,a,YAN);f.step="strip"
			else:f.step="after_lie";cue(sim,a,LIE);sim._draw(a,3)
		_:
			if f.step=="strip" and who==a:
				if sim._remove_zone_card(t,op,YAN,a)>=0:f.left-=1

static func equips(sim,seat:int)->Array:
	return sim._equip_slots().filter(func(slot:String)->bool:return int(sim._players[seat].get(slot,-1))>=0)

static func flood(sim,f:Dictionary)->void:
	var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	if not equips(sim,t).is_empty():
		var strip:Dictionary=sim._opt(STRIP);strip.label="弃置装备区里的所有牌";opts.append(strip)
	var hurt:Dictionary=sim._opt(DAMAGE);hurt.label="受到对方造成的1点普通伤害";opts.append(hurt)
	if opts.size()==1:flood_input(sim,t,hurt,f)
	else:sim._open(FLOOD_ASK,t,opts,f)

static func flood_input(sim,t:int,op:Dictionary,f:Dictionary)->void:
	f.step=sim._after_card_target(f)
	if op.action==STRIP:
		sim._native_move_begin()
		for slot:String in equips(sim,t):sim._discard_equipment(t,slot,T.FLOOD,false,t)
		sim._native_move_end()
	else:
		sim._new_frame("damage",{"source":int(f.source),"target":t,"amount":1,"effect":T.FLOOD,"material":int(f.material),"nature":""})
