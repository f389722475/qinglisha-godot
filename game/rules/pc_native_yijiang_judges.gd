extends RefCounted
## 王异 421/422、曹冲 441/442、虞翻 452/453。改判与本体、天妒共用判定链，不另掷结果。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const Cat := preload("res://rules/pc_native_sp_recon_rules.gd")
const V := preload("res://rules/pc_native_reaction_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "b4_yj_judges"
const ASK := "pc_native_yj4_judges_choice"
const ZHEN := "yj_zhenlie"
const MI := "yj_miji"
const XIANG := "yj_chengxiang"
const REN := "yj_renxin"
const ZONG := "yj_zongxuan"
const ZHI := "yj_zhiyan"
const JUDGE := "yj4_miji_judge"

static func phase(sim,a:int,is_end:bool)->bool:
	if sim._has_skill(a,MI) and sim._players[a].hp<sim._players[a].max_hp and sim._hero_turn.get("yj4_mi_epoch",-1)!=F.epoch(sim):
		sim._hero_turn.yj4_mi_epoch=F.epoch(sim)
		F.start(sim,FRAME,a,MI,"offer_mi")
		return true
	if is_end and sim._has_skill(a,ZHI) and sim._hero_turn.get("yj4_zhi_draw_epoch",-1)!=F.epoch(sim):
		sim._hero_turn.yj4_zhi_draw_epoch=F.epoch(sim)
		F.start(sim,FRAME,a,ZHI,"zhiyan")
		return true
	return false

static func retrial(sim,f:Dictionary,a:int)->bool:
	if a!=int(f.target) or not sim._present(a) or not sim._has_skill(a,ZHEN) or f.get("yj4_zhen_asked",false):return false
	if sim._deck.is_empty() and sim._discard.is_empty():return false
	f.yj4_zhen_asked=true
	F.start(sim,FRAME,a,ZHEN,"zhen",{"before":int(f.judged),"ref":int(f.id),"judge_effect":String(f.effect)})
	return true

static func judged(sim,f:Dictionary,a:int,face:int,taken:bool)->void:
	if face<0:
		F.close(sim)
		return
	var suit:=Wu.suit(sim,a,face,true,true)
	sim._emit("judge",{"actor":a,"effect":MI,"shown":Wu.face(sim,a,face,true)})
	if not taken:sim._to_discard(face,suit,true)
	if not sim._present(a) or suit not in ["club","spade"]:
		F.close(sim)
		return
	f.seen=Deck.lift(sim,int(sim._players[a].max_hp)-int(sim._players[a].hp),true)
	f.step="mi_give"

static func after_damage(sim,f:Dictionary)->bool:
	var a:=int(f.target)
	if not sim._present(a) or not sim._has_skill(a,XIANG) or f.get("yj4_xiang_offer",false):return false
	f.yj4_xiang_offer=true
	F.start(sim,FRAME,a,XIANG,"offer_xiang")
	return true

static func _equip_cost(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return Cat.category(sim._cards[id].type)==2)

static func prevent(sim,f:Dictionary,n:int)->bool:
	var t:=int(f.target)
	if n<=0 or sim._players[t].hp!=1:return false
	for a:int in L.seats(sim,t,false):
		var key:="yj4_ren_"+str(a)
		if sim._has_skill(a,REN) and not f.get(key,false) and not _equip_cost(sim,a).is_empty():
			f[key]=true
			f.sp4_ji_amount=n
			f.step="b4_jishan_resume"
			F.start(sim,FRAME,a,REN,"save",{"target":t,"ref":int(f.id)})
			return true
	return false

static func move(sim,begin:bool)->void:
	if begin:
		sim._v5_state.yj4_zong_depth=int(sim._v5_state.get("yj4_zong_depth",0))+1
		return
	var level:=int(sim._v5_state.get("yj4_zong_depth",0))-1
	if level>0:
		sim._v5_state.yj4_zong_depth=level
		return
	sim._v5_state.erase("yj4_zong_depth")
	var groups:Dictionary=sim._v5_state.get("yj4_zong_batch",{})
	for seat:Variant in groups:_queue(sim,int(seat),groups[seat])
	sim._v5_state.erase("yj4_zong_batch")

static func _queue(sim,a:int,ids:Array)->void:
	var jobs:Array=sim._v5_state.get("yj4_zong_jobs",[])
	if not sim._native_batch05():jobs.append({"seat":a,"ids":ids.duplicate()})
	else:
		for key:String in [ZONG,sim.Hand16.ZONG]:
			if sim._has_skill(a,key):jobs.append({"seat":a,"key":key,"ids":ids.duplicate()})
	sim._v5_state.yj4_zong_jobs=jobs

static func discarded(sim,a:int,id:int,why:String)->void:
	if why in ["death","replace","recast"] or not sim._present(a) or (not sim._has_skill(a,ZONG) and not (sim._native_batch05() and sim._has_skill(a,sim.Hand16.ZONG))) or id not in sim._discard:return
	if why=="limit" and sim._phase=="discard" and a==sim._active:
		var bundle:Array=sim._hero_turn.get("yj4_zong_limit",[])
		bundle.append(id)
		sim._hero_turn.yj4_zong_limit=bundle
	elif int(sim._v5_state.get("yj4_zong_depth",0))>0:
		var groups:Dictionary=sim._v5_state.get("yj4_zong_batch",{})
		if not groups.has(str(a)):groups[str(a)]=[]
		groups[str(a)].append(id)
		sim._v5_state.yj4_zong_batch=groups
	else:_queue(sim,a,[id])

static func limit_done(sim,a:int)->bool:
	var ids:Array=sim._hero_turn.get("yj4_zong_limit",[])
	if ids.is_empty():return false
	sim._hero_turn.erase("yj4_zong_limit")
	_queue(sim,a,ids)
	return true

static func flush(sim)->bool:
	var jobs:Array=sim._v5_state.get("yj4_zong_jobs",[])
	while not jobs.is_empty():
		var g:Dictionary=jobs.pop_front()
		var a:=int(g.seat)
		var key:=String(g.get("key",ZONG))
		if not sim._present(a) or not sim._has_skill(a,key):continue
		var ids:Array=g.ids.filter(func(id:int)->bool:return id in sim._discard)
		if not ids.is_empty():
			F.start(sim,FRAME,a,key,"stack",{"seen":ids,"picked":[]})
			return true
	return false

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	var optional:=false
	var tip:=""
	if not sim._present(a):
		if f.step in ["mi_give","xiang"]:Deck.discard(sim,f.seen)
		F.close(sim)
		return
	match String(f.step):
		"offer_mi","offer_xiang":
			optional=true
			opts.append(F.choice(sim,f,"yj4_mi_start" if f.effect==MI else "yj4_xiang_start","进行判定" if f.effect==MI else "亮出牌堆顶四张"))
		"zhen":
			optional=true
			var o:=F.choice(sim,f,"yj4_zhen_top","用牌堆顶替换当前判定牌")
			o.shown=sim._public_card(int(f.before))
			opts.append(o)
		"save":
			optional=true
			for id:int in _equip_cost(sim,a):opts.append(F.card_option(sim,f,"yj4_ren_pay",id))
			tip="翻面并弃置装备牌，防止这次伤害"
		"mi_give":
			if f.seen.is_empty():
				F.close(sim)
				return
			for t:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"yj4_mi_give",t))
			tip="仅你可见："+Deck.info(sim,f.seen)+"。将这些牌交给同一名角色"
		"xiang","stack":
			var sum:=0
			if f.step=="xiang":
				for id:int in f.picked:sum+=int(sim._cards[id].rank)
			for id:int in f.seen:
				if (f.step=="stack" and id not in sim._discard) or (f.step=="xiang" and id not in sim._ordering):continue
				if id not in f.picked and f.step=="xiang" and sum+int(sim._cards[id].rank)>13:continue
				var o:=F.card_option(sim,f,"yj4_deck_pick",id)
				o.selected=id in f.picked
				if o.selected:o.label="取消 "+o.label
				opts.append(o)
			opts.append(F.choice(sim,f,"yj4_deck_done","确定（%d张）"%f.picked.size()))
			tip=("当前合计 %d / 13"%sum) if f.step=="xiang" else "依次选择：第一张将位于牌堆最上方"
		"zhiyan":
			optional=true
			for t:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"yj4_zhi_peer",t))
		"zhi_equip":
			var t:=int(f.target)
			var id:=int(f.material)
			F.close(sim)
			if id<0 or not sim._present(t):return
			Deck.reveal(sim,t,ZHI,[id])
			if Cat.category(sim._cards[id].type)!=2 or id not in sim._players[t].hand:return
			var slot:=String(F.C.definition(sim._cards[id].type).kind)
			if sim._native_area_closed(t,slot) or not sim._native_material_allowed(t,id):return
			F.start(sim,FRAME,a,ZHI,"zhi_heal",{"target":t})
			sim._play_card(t,t,id,sim._cards[id].type,"")
			return
		"zhi_heal":
			F.close(sim)
			if sim._present(int(f.target)):sim._heal(a,int(f.target),ZHI)
			return
	F.ask(sim,f,a,opts,optional,ASK,tip)
	if f.step=="zhen" and not sim._choice.is_empty():sim._choice.judge_effect=f.judge_effect

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	match String(op.action):
		"pass":F.close(sim)
		"yj4_mi_start":
			L.skill(sim,a,MI)
			f.step="wait_judge"
			sim._begin_variant_judge(a,JUDGE)
		"yj4_zhen_top":
			F.close(sim)
			var parent:Dictionary=sim._frames.back()
			if int(parent.id)!=int(f.ref):return
			var after:int=sim._pop_draw()
			if after<0:return
			L.skill(sim,a,ZHEN)
			sim._discard_ordered(int(parent.judged),false)
			sim._ordering.append(after)
			parent.judged=after
			sim._emit("judge_replaced",{"actor":a,"target":a,"effect":parent.effect,"previous":sim._public_card(int(f.before)),"shown":sim._public_card(after)})
		"yj4_ren_pay":
			F.close(sim)
			var parent:Dictionary=sim._frames.back()
			if int(f.ref)!=int(parent.id) or int(op.card) not in _equip_cost(sim,a):return
			F.close(sim)
			L.skill(sim,a,REN)
			V._flip(sim,a,REN)
			sim._discard_held(a,int(op.card),REN)
			sim._emit("damage_prevented",{"actor":parent.source,"target":f.target,"card":parent.effect,"amount":parent.sp4_ji_amount,"skill":REN})
		"yj4_mi_give":
			F.close(sim)
			Deck.gain(sim,int(op.target),f.seen,MI)
		"yj4_xiang_start":
			L.skill(sim,a,XIANG)
			f.seen=Deck.lift(sim,4)
			Deck.reveal(sim,a,XIANG,f.seen)
			f.picked=[]
			f.step="xiang"
		"yj4_deck_pick":
			var id:=int(op.card)
			if id in f.picked:f.picked.erase(id)
			else:f.picked.append(id)
		"yj4_deck_done":
			F.close(sim)
			if f.effect==XIANG:
				Deck.gain(sim,a,f.picked,XIANG)
				Deck.discard(sim,f.seen.filter(func(id:int)->bool:return id not in f.picked))
			elif not f.picked.is_empty():
				var ids:Array=f.picked.filter(func(id:int)->bool:return id in sim._discard)
				if ids.is_empty():return
				var key:=String(f.effect)
				L.skill(sim,a,key)
				if sim._native_batch05():
					for id:int in ids:sim.Conduct6.left_discard(sim,id)
				Deck.stack(sim,ids,true,true)
				sim._emit("deck_top",{"actor":a,"skill":key,"amount":ids.size()})
		"yj4_zhi_peer":
			L.skill(sim,a,ZHI)
			var receipt:Array[int]=[]
			f.target=int(op.target)
			f.step="zhi_equip"
			sim._draw(int(f.target),1,receipt,ZHI)
			f.material=-1 if receipt.is_empty() else receipt[0]
