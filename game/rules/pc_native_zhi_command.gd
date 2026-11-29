extends RefCounted
## 皇甫嵩、吕范、朱儁：整肃以外的六项独有技能。技能发起人和实际出杀人分开记录。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "b5_zhi_command"
const ASK := "pc_native_zhi5_command_choice"
const PLAY := "pc_native_zhi5_command_play"
const TAO := "zhi_taoluan_yan"
const SHI := "zhi_shiji"
const DIAO := "zhi_diaodu"
const DIAN := "zhi_diancai"
const YANG := "zhi_yangjie"
const JU := "zhi_jujiang"

static func _fire_target(sim,a:int,t:int)->bool:
	return a!=t and sim._present(a) and sim._present(t) and sim._native_target_allowed(a,t,"sha")

static func final_judge(sim,f:Dictionary,t:int,id:int)->bool:
	if id<0 or id not in sim._ordering or Wu.suit(sim,t,id,false,true)!="spade":return false
	for a:int in L.seats(sim,sim._active):
		if not sim._has_skill(a,TAO) or sim._players[a].get("b5_tao_turn",-1)==sim._turn:continue
		var stamp:="b5_tao_offer_"+str(a)
		if f.has(stamp):continue
		f[stamp]=true
		F.start(sim,FRAME,a,TAO,"judge",{"target":t,"face":id,"judge_id":int(f.id)})
		return true
	return false

static func before_damage(sim,f:Dictionary,s:int,t:int)->bool:
	if f.has("b5_shi_offered") or s<0 or s==t or not sim._present(s) or not sim._present(t) or not sim._has_skill(s,SHI):return false
	if String(f.get("nature","")) in ["","normal"] or sim._players[t].hand.is_empty():return false
	var hand:int=sim._players[s].hand.size()
	if not L.seats(sim,s,false).any(func(p:int)->bool:return sim._players[p].hand.size()>=hand):return false
	f.b5_shi_offered=true
	F.start(sim,FRAME,s,SHI,"inspect_offer",{"target":t})
	return true

static func _moves(sim)->Array[Dictionary]:
	var options:Array[Dictionary]=[]
	for op:Dictionary in Turn._field_moves(sim,DIAO):
		if op.zone!="judgment" and sim.AE.can_target_equipment(sim,int(op.card)) and int(op.card) in G.transferable(sim,int(op.from),false,true):
			options.append(op)
	return options

static func prepare(sim,a:int)->bool:
	if not sim._has_skill(a,DIAO) or sim._players[a].get("b5_diao_epoch",-1)==F.epoch(sim) or _moves(sim).is_empty():return false
	sim._players[a].b5_diao_epoch=F.epoch(sim)
	F.start(sim,FRAME,a,DIAO,"move")
	return true

static func lost(sim,a:int)->void:
	if sim._phase!="play" or a==sim._active or not sim._has_skill(a,DIAN):return
	var p:Dictionary=sim._players[a]
	if p.get("b5_dian_epoch",-1)!=F.epoch(sim):
		p.b5_dian_epoch=F.epoch(sim)
		p.b5_dian_count=0
	p.b5_dian_count=int(p.b5_dian_count)+1

static func _dian_eligible(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	# End-of-play uses the just-finished play epoch, not the next phase's epoch.
	return sim._has_skill(a,DIAN) and p.get("b5_dian_settled",-1)!=F.epoch(sim) and p.get("b5_dian_epoch",-1)==F.epoch(sim) and int(p.get("b5_dian_count",0))>=int(p.hp) and p.hand.size()<int(p.max_hp)

static func wants_end(sim,t:int)->bool:
	return L.seats(sim,t,false).any(func(a:int)->bool:return _dian_eligible(sim,a))

static func play_end(sim,t:int)->bool:
	for a:int in L.seats(sim,t,false):
		if not _dian_eligible(sim,a):continue
		sim._players[a].b5_dian_settled=F.epoch(sim)
		F.start(sim,FRAME,a,DIAN,"refill",{"target":t})
		return true
	return false

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,YANG) and sim._hero_turn.used.get(YANG,-1)!=F.epoch(sim):
		for t:int in L.seats(sim,a,false):
			if sim.Pindian._eligible(sim,a,t):opts.append(sim._opt(PLAY,-1,t,YANG,YANG))

static func play(sim,a:int,op:Dictionary)->void:
	if not sim.Pindian._eligible(sim,a,int(op.target)):return
	sim._hero_turn.used[YANG]=F.epoch(sim)
	L.skill(sim,a,YANG)
	sim._native_sp_compare_start(a,a,int(op.target),YANG)

static func compared(sim,f:Dictionary,winner:int)->void:
	if f.effect!=YANG or winner==int(f.source):return
	var a:=int(f.source)
	var t:=int(f.target)
	if sim._present(a) and L.seats(sim,a,false).any(func(s:int)->bool:return _fire_target(sim,s,t)):
		F.start(sim,FRAME,a,YANG,"direct",{"target":t})

static func rescued(sim,f:Dictionary,t:int)->bool:
	for a:int in L.seats(sim,t,false):
		var stamp:="b5_ju_offer_"+str(a)
		if not sim._has_skill(a,JU) or sim._players[a].get("b5_ju_spent",false) or f.has(stamp):continue
		f[stamp]=true
		F.start(sim,FRAME,a,JU,"rescue",{"target":t})
		return true
	return false

static func project(sim,a:int,out:Dictionary)->void:
	if sim._has_skill(a,JU):out.jujiang_spent=bool(sim._players[a].get("b5_ju_spent",false))

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"judge":
			opts.append(F.choice(sim,f,"b5_tao_take","终止判定并获得判定牌",int(f.face),t))
			if _fire_target(sim,a,t):opts.append(F.choice(sim,f,"b5_tao_fire","终止判定并对其使用火杀",-1,t))
			F.ask(sim,f,a,opts,true,ASK,"讨乱：是否终止此次黑桃判定？")
			sim._choice.shown=sim._public_card(int(f.face))
		"inspect_offer":
			opts.append(F.choice(sim,f,"b5_shi_see","查看手牌",-1,t))
			F.ask(sim,f,a,opts,true,ASK,"势击：是否查看其手牌并弃置其中的红色牌？")
		"red":
			opts.append(F.choice(sim,f,"b5_shi_settle","弃置可弃的红色手牌并摸等量牌",-1,t))
			F.ask(sim,f,a,opts,false,ASK,"势击：仅你可查看这些手牌")
			sim._choice.private_read=Deck.faces(sim,sim._players[t].hand)
			sim._choice.private_read_owner=t
		"move":F.ask(sim,f,a,_moves(sim),true,ASK,"调度：选择装备和移入角色")
		"refill":
			opts.append(F.choice(sim,f,"b5_dian_refill","摸至体力上限"))
			F.ask(sim,f,a,opts,true,ASK,"典财：是否摸牌？")
		"direct":
			for s:int in L.seats(sim,a,false):
				if _fire_target(sim,s,t):opts.append(F.peer_option(sim,f,"b5_yang_direct",s))
			F.ask(sim,f,a,opts,true,ASK,"佯解：令另一名其他角色对拼点目标使用火杀")
		"rescue":
			opts.append(F.choice(sim,f,"b5_ju_hit","对刚脱离濒死的角色造成1点伤害",-1,t))
			F.ask(sim,f,a,opts,true,ASK,"拒降：是否使用限定技？")

static func _fire(sim,owner:int,s:int,t:int,key:String)->void:
	if _fire_target(sim,s,t):
		sim.Gear.begin_sha(sim,s,t,[],key,false,[t],false,0,"fire",-1,{"sp4_virtual_sha":true,"b4_cast_nature":true,"b5_directed_owner":owner})

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	var t:=int(f.target)
	var key:=String(f.effect)
	if op.action=="b5_shi_see":
		L.skill(sim,a,key)
		f.step="red"
		return
	F.close(sim)
	match String(op.action):
		"b5_tao_take","b5_tao_fire":
			var id:=int(f.face)
			if sim._frames.is_empty() or sim._frames.back().id!=f.judge_id or id not in sim._ordering:return
			var judge:Dictionary=sim._frames.back()
			judge.b5_tao_ended=true
			sim._players[a].b5_tao_turn=sim._turn
			L.skill(sim,a,key)
			sim._emit("judge_cancelled",{"actor":a,"target":t,"skill":key,"card":judge.effect,"shown":sim._public_card(id)})
			if op.action=="b5_tao_take":Deck.gain(sim,a,[id],key)
			else:
				sim._discard_ordered(id,false)
				_fire(sim,a,a,t,key)
		"b5_shi_settle":
			var count:=0
			sim._native_move_begin(t)
			for id:int in sim._players[t].hand.duplicate():
				if Wu.suit(sim,t,id) not in ["heart","diamond"] or id not in F.payables(sim,t) or sim.AE.prevent_leave(sim,t,id,key):continue
				sim._discard_held(t,id,key,false,false,a)
				if id not in sim._players[t].hand:count+=1
			sim._native_move_end()
			if count>0:sim._draw(a,count,[],key)
		"wei_move_field":
			if not _moves(sim).any(func(v:Dictionary)->bool:return v.id==op.id):return
			L.skill(sim,a,key)
			Turn.Board._move_field(sim,a,op)
			if sim._present(int(op.from)):sim._draw(int(op.from),1,[],key)
		"b5_dian_refill":
			L.skill(sim,a,key)
			sim._draw(a,maxi(0,int(sim._players[a].max_hp)-sim._players[a].hand.size()),[],key)
		"b5_yang_direct":_fire(sim,a,int(op.target),t,key)
		"b5_ju_hit":
			if not sim._present(t) or int(sim._players[t].hp)<=0 or sim._players[a].get("b5_ju_spent",false):return
			sim._players[a].b5_ju_spent=true
			L.skill(sim,a,key)
			F.damage(sim,a,t,key)
