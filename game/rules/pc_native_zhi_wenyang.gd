extends RefCounted
## PC 文鸯 580 是魏／吴双势力将。玩家席位不变；只有实际有效势力的选项能提交。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const FRAME := "b5_zhi_wenyang"
const ASK := "pc_native_zhi5_wenyang_choice"
const PLAY := "pc_native_zhi5_wenyang_play"
const QUE := "zhi_quedi"
const ZHUI := "zhi_zhuifeng"
const CHONG := "zhi_chongjian"
const CHOU := "zhi_choujue"

static func wrong_faction(sim,a:int,key:String)->bool:
	if key==ZHUI:return sim._effective_faction(a)!="魏"
	if key==CHONG:return sim._effective_faction(a)!="吴"
	return false

static func gear(sim,a:int,id:int)->bool:
	return id>=0 and a>=0 and sim._has_skill(a,CHONG) and id in G.transferable(sim,a) and F.C.definition(sim._cards[id].type).get("kind","") in sim._equip_slots()

static func _duel_target(sim,a:int,t:int)->bool:
	return t!=a and sim._present(t) and sim._native_target_allowed(a,t,"juedou") and not sim.NativeHero.blocks_target(sim,t,"juedou")

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,ZHUI) or int(p.hp)<1 or sim._native_no_more_uses(a):return
	if p.get("b9_zhui_epoch",-1)==F.epoch(sim) and (p.get("b9_zhui_off",false) or int(p.get("b9_zhui_used",0))>=2):return
	for t:int in L.seats(sim,a,false):
		if _duel_target(sim,a,t):opts.append(sim._opt(PLAY,-1,t,ZHUI,ZHUI))

static func play(sim,a:int,o:Dictionary)->void:
	var p:Dictionary=sim._players[a];var t:=int(o.target)
	if not _duel_target(sim,a,t) or not sim._has_skill(a,ZHUI):return
	if p.get("b9_zhui_epoch",-1)!=F.epoch(sim):
		p.b9_zhui_epoch=F.epoch(sim);p.b9_zhui_used=0;p.b9_zhui_off=false
	p.b9_zhui_used+=1
	L.skill(sim,a,ZHUI)
	F.start(sim,FRAME,a,ZHUI,"duel",{"target":t})
	L.CV.lose_hp(sim,a,1,ZHUI)

static func _cost(sim,a:int)->Array:
	return sim._native_sp_discard_cards(a,sim._players[a].hand).filter(func(id:int)->bool:return F.Cat.category(String(sim._cards[id].type))==0)

static func _available(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if p.get("b9_que_turn",-1)!=sim._turn:return true
	return int(p.get("b9_que_used",0))<1+int(p.get("b9_que_extra",0))

static func _turn(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	if p.get("b9_que_turn",-1)!=sim._turn:
		p.b9_que_turn=sim._turn;p.b9_que_used=0;p.b9_que_extra=0

static func designated(sim,c:Dictionary)->bool:
	var a:=int(c.source)
	if a<0 or c.effect not in ["sha","juedou"] or c.has("b9_que_offer") or c.has("b73_all_canceled") or not sim._has_skill(a,QUE) or not _available(sim,a):return false
	if (c.effect=="sha" and c.step!="sha_specify") or (c.effect=="juedou" and c.step!="start"):return false
	var ts:Array=sim._native_declared_targets(c)
	if ts.size()!=1:return false
	var t:=int(ts[0])
	if not sim._present(t) or (G.transferable(sim,t,true).is_empty() and _cost(sim,a).is_empty()):return false
	c.b9_que_offer=true
	F.start(sim,FRAME,a,QUE,"choose",{"target":t,"ref":int(c.id)})
	return true

static func prevents(sim,h:Dictionary)->bool:
	if not h.has("b9_feng_source") or int(h.target)!=int(h.b9_feng_source):return false
	var a:=int(h.target)
	sim._players[a].b9_zhui_off=true
	h.b5_prevent_key=ZHUI;h.step="b5_zhi_prevented"
	L.skill(sim,a,ZHUI)
	return true

static func damaged(sim,h:Dictionary)->bool:
	if h.has("b9_chong_taken") or h.has("chain_from") or not h.has("sp4_sha_ref"):return false
	var c:=H.parent_card(sim,int(h.sp4_sha_ref))
	var a:=int(h.source);var t:=int(h.target)
	if c.is_empty() or not c.get("b9_chong",false) or c.source!=a or not sim._present(a) or not sim._present(t) or G.transferable(sim,t,false,true).is_empty():return false
	h.b9_chong_taken=true
	F.start(sim,FRAME,a,CHONG,"take_gear",{"target":t,"n":int(h.sp4_damage_committed),"picked":[]})
	return true

static func killed(sim,a:int,t:int)->void:
	if a<0 or a==t or not sim._present(a) or not sim._has_skill(a,CHOU) or sim._players[t].get("b9_chou_dead",false):return
	sim._players[t].b9_chou_dead=true
	_turn(sim,a);sim._players[a].b9_que_extra+=1
	L.skill(sim,a,CHOU);sim.DivineAwake.max_hp(sim,a,1,CHOU)
	sim._draw(a,2,[],CHOU)

static func _finish_que(sim,f:Dictionary)->void:
	F.close(sim)
	if f.get("both",false):sim.DivineAwake.max_hp(sim,int(f.source),-1,QUE)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var opts:Array[Dictionary]=[]
	match String(f.step):
		"duel":
			F.close(sim)
			if sim._present(a) and sim._present(t):sim._native_virtual_trick(a,"juedou",[t],[],ZHUI,-1,0,a,{"b9_feng_source":a})
		"choose":
			if not G.transferable(sim,t,true).is_empty():opts.append(F.choice(sim,f,"b9_q_take","获得其一张手牌"))
			if not _cost(sim,a).is_empty():opts.append(F.choice(sim,f,"b9_q_boost","弃一张基本牌，令本牌伤害＋1"))
			if not opts.is_empty():opts.append(F.choice(sim,f,"b9_q_both","背水：尽可能执行两项，减少一点体力上限"))
			F.ask(sim,f,a,opts,true,ASK,"却敌：每回合一次，仇决可额外增加次数")
		"cost":
			var pool:=_cost(sim,a)
			if pool.is_empty():_finish_que(sim,f);return
			for id:int in pool:opts.append(F.card_option(sim,f,"b9_q_pay",id))
			F.ask(sim,f,a,opts,false,ASK,"却敌：弃置一张基本手牌")
		"done":_finish_que(sim,f)
		"take_gear":
			var held:=G.transferable(sim,t,false,true)
			var quota:=mini(int(f.n),held.size())
			if f.picked.size()>=quota:
				F.close(sim)
				sim._native_move_begin()
				for id:int in f.picked:
					for slot:String in sim._equip_slots():
						if int(sim._players[t][slot])==id:sim._snatch_card(a,t,{"action":"remove_"+slot,"card":id},CHONG);break
				sim._native_move_end()
				return
			for id:int in held:
				if id not in f.picked:opts.append(F.card_option(sim,f,"b9_chong_take",id))
			F.ask(sim,f,a,opts,false,ASK,"冲坚：获得实际伤害值张该目标的装备")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	match String(o.action):
		"pass":F.close(sim)
		"b9_q_take","b9_q_boost","b9_q_both":
			_turn(sim,a);sim._players[a].b9_que_used+=1;L.skill(sim,a,QUE)
			f.both=o.action=="b9_q_both";f.step="done" if o.action=="b9_q_take" else "cost"
			if o.action!="b9_q_boost":
				var hand:=G.transferable(sim,t,true)
				if not hand.is_empty():sim._snatch_card(a,t,{"action":"hidden","card":-1,"eligible_hand":hand},QUE)
		"b9_q_pay":
			var c:=H.parent_card(sim,int(f.ref))
			f.step="done"
			sim._discard_held(a,int(o.card),QUE)
			if not c.is_empty():
				if c.effect=="sha":c.base_damage=int(c.get("base_damage",1))+1
				else:c.b9_duel_bonus=int(c.get("b9_duel_bonus",0))+1
		"b9_chong_take":f.picked.append(int(o.card))

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,QUE,true) and p.get("b9_que_turn",-1)==sim._turn:
		state.quedi_remaining=maxi(0,1+int(p.get("b9_que_extra",0))-int(p.get("b9_que_used",0)))
