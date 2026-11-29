extends RefCounted
## 兴李密：按本回合实际进入弃牌堆的花色动态计费；陈笃按一次移动归并，不把三次单弃拼成一批。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const V := preload("res://rules/pc_native_batch04_cast.gd")
const Lord := preload("res://rules/pc_native_lord_rules.gd")
const FRAME := "b4_testimony"
const ASK := "pc_native_jsrg_testimony_ask"
const PLAY := "pc_native_jsrg_testimony_play"
const REPLY := "pc_native_jsrg_testimony_reply"
const CI := "jsrg_ciying"
const CHEN := "jsrg_chendu"

static func suits(sim)->Array:
	if sim._v5_state.get("b4_ci_turn",-1)!=sim._turn:
		sim._v5_state.b4_ci_turn=sim._turn;sim._v5_state.b4_ci_suits=[]
	return sim._v5_state.b4_ci_suits

static func discarded_suit(sim,id:int)->void:
	if id<0:return
	var su:=String(sim._cards[id].suit)
	var seen:=suits(sim)
	if su in ["heart","spade","diamond","club"] and su not in seen:seen.append(su)

static func need(sim)->int:return maxi(1,3-suits(sim).size())

static func costs(sim,a:int,using:bool)->Array:
	var palette:Array=sim._native_reply_colors(a) if not sim._frames.is_empty() else []
	return G.transferable(sim,a).filter(func(id:int)->bool:return sim._native_material_allowed(a,id,using) and (palette.is_empty() or sim._native_reply_materials(a,[id],palette)))

static func eligible(sim,a:int,using:bool)->bool:
	return sim._present(a) and sim._has_skill(a,CI) and sim._players[a].get("b4_ci_paid_turn",-1)!=sim._turn and costs(sim,a,using).size()>=need(sim)

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if eligible(sim,a,true) and not sim._native_no_more_uses(a):opts.append(F.root(sim,PLAY,CI,"辞应：将至少 %d 张牌当基本牌使用"%need(sim)))

static func replies(sim,a:int,k:String,using:bool,target:int,opts:Array[Dictionary])->void:
	if k not in V.BASIC or sim._frames.is_empty() or not eligible(sim,a,using):return
	var f:Dictionary=sim._frames.back()
	if f.kind not in ["card","rescue",Lord.LOAN]:return
	if k=="sha" and using and target>=0 and (not sim._sha_in_range(a,target,sim._equipment(a,"weapon")) or not sim._native_target_allowed(a,target,"sha")):return
	var o:Dictionary=sim._opt(REPLY,-1,target,k,CI);o.using=using;o.label="辞应："+F.C.card_name(k);opts.append(o)

static func open(sim,a:int,kind:String,o:Dictionary)->void:
	var parent:Dictionary=sim._frames.back() if not sim._frames.is_empty() else {}
	F.start(sim,FRAME,a,CI,"price",{"origin":kind,"parent_id":int(parent.get("id",-1)),"op":o.duplicate(true),"using":bool(o.get("using",kind not in ["duel","aoe_sha"])),"picked":[]})

static func receipt(sim,a:int,ids:Array)->void:
	sim._players[a].b4_ci_paid_turn=sim._turn
	sim._players[a].b4_ci_receipt={"ids":ids.duplicate(),"turn":sim._turn,"settled":false}
	L.skill(sim,a,CI)

static func settle(sim,a:int)->void:
	var r:Dictionary=sim._players[a].get("b4_ci_receipt",{})
	if r.is_empty():return
	r.settled=true

static func enqueue(sim,a:int,ids:Array)->void:
	var actual:Array=ids.filter(func(id:int)->bool:return id in sim._discard)
	if actual.size()<3 or not sim._present(a) or not sim._has_skill(a,CHEN):return
	var jobs:Array=sim._v5_state.get("b4_chendu_jobs",[])
	jobs.append({"a":a,"ids":actual.duplicate(),"active":sim._active});sim._v5_state.b4_chendu_jobs=jobs

static func group(sim,enter:bool)->void:
	var s:Dictionary=sim._v5_state
	var depth:=int(s.get("b4_chendu_depth",0))
	if enter:s.b4_chendu_depth=depth+1;return
	if depth>1:s.b4_chendu_depth=depth-1;return
	s.erase("b4_chendu_depth")
	var rows:Dictionary=s.get("b4_chendu_groups",{})
	s.erase("b4_chendu_groups")
	for k:String in rows:enqueue(sim,int(k),rows[k])

static func discarded(sim,a:int,id:int,reason:String)->void:
	if id not in sim._discard or reason in ["death","possession","replace","recast"] or not sim._has_skill(a,CHEN):return
	var p:Dictionary=sim._players[a]
	if reason=="limit" and sim._active==a and sim._phase=="discard":
		var values:Array=p.get("b4_chendu_limit",[])
		if id not in values:values.append(id)
		p.b4_chendu_limit=values
	elif sim._v5_state.get("b4_chendu_depth",0)>0:
		var groups:Dictionary=sim._v5_state.get("b4_chendu_groups",{})
		var ids:Array=groups.get(str(a),[])
		if id not in ids:ids.append(id)
		groups[str(a)]=ids;sim._v5_state.b4_chendu_groups=groups

static func end_discard(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b4_chendu_limit"):enqueue(sim,a,p.b4_chendu_limit);p.erase("b4_chendu_limit")

static func capture(sim,f:Dictionary)->void:
	var ids:Array=f.get("materials",[int(f.get("material",-1))])
	f.b4_chen_ordered=ids.filter(func(id:int)->bool:return id>=0 and id in sim._ordering)

static func finished(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if a<0:return
	var provider:=int(f.get("b4_ci_provider",a))
	if f.get("hero_played_skill","")==CI or f.get("b4_ci_declared",false):settle(sim,provider)
	if f.get("delay_resolution",false):return
	enqueue(sim,provider,f.get("b4_chen_ordered",[]))

static func flush(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		var p:Dictionary=sim._players[a]
		var r:Dictionary=p.get("b4_ci_receipt",{})
		if r.is_empty() or not r.settled or r.ids.any(func(id:int)->bool:return id in sim._ordering):continue
		p.erase("b4_ci_receipt")
		if r.get("response_batch",false):enqueue(sim,a,r.ids)
		if suits(sim).size()==4 and r.turn==sim._turn:
			var n:int=mini(int(p.max_hp),5)-p.hand.size()
			if n>0:sim._draw(a,n,[],CI);return true
	var jobs:Array=sim._v5_state.get("b4_chendu_jobs",[])
	while not jobs.is_empty():
		var job:Dictionary=jobs.pop_front()
		var a:=int(job.a)
		var ids:Array=job.ids.filter(func(id:int)->bool:return id in sim._discard)
		if ids.is_empty() or not sim._present(a) or not sim._has_skill(a,CHEN) or L.seats(sim,a,false).is_empty():continue
		F.start(sim,FRAME,a,CHEN,"choose",{"ids":ids,"active":int(job.active),"picked":[],"given":[]});L.skill(sim,a,CHEN);return true
	return false

static func pay_reply(sim,a:int,k:String,t:int,ordered:bool)->void:
	var p:Dictionary=sim._players[a]
	var ids:Array=p.get("b4_ci_committing",[])
	p.erase("b4_ci_committing")
	if ids.is_empty():return
	var faces:Array=[];var lion:=false
	sim._native_move_begin()
	for id:int in ids:
		faces.append(G.Wu.face(sim,a,id))
		if sim._take(a,id,true):lion=true
		if ordered:sim._ordering.append(id)
		else:sim._to_discard(id)
	sim._native_move_end()
	if lion:sim._heal(a,a,"baiyin")
	sim._emit("respond",{"actor":a,"target":t,"card":k,"materials":faces,"virtual":true,"skill_form":CI})
	p.b4_ci_receipt.response_batch=true;settle(sim,a)

static func take_committing(sim,a:int)->Array:
	var ids:Array=sim._players[a].get("b4_ci_committing",[]);sim._players[a].erase("b4_ci_committing");return ids

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):F.close(sim);return
	var opts:Array[Dictionary]=[];var opt:=false;var hint:=""
	match String(f.step):
		"price":
			opt=true;hint="辞应：最少 %d 张，当前已选 %d 张"%[need(sim),f.picked.size()]
			for id:int in costs(sim,a,bool(f.using)):
				var o:=F.card_option(sim,f,"test_cost",id);o.selected=id in f.picked;opts.append(o)
			if f.picked.size()>=need(sim):opts.append(F.choice(sim,f,"test_done","确认材料"))
		"basic":
			opt=true
			for k:String in V.BASIC:opts.append_array(V.options(sim,a,CI,k,f.picked))
			hint="辞应：选择基本牌与合法目标"
		"choose":
			f.ids=f.ids.filter(func(id:int)->bool:return id in sim._discard)
			if f.ids.is_empty():F.close(sim);return
			for id:int in f.ids:
				var o:=F.card_option(sim,f,"test_collect",id);o.selected=id in f.picked;opts.append(o)
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"test_confirm","将这组牌交给一名其他角色"))
			hint="陈笃：分配本次进入弃牌堆的牌"
		"give":
			var obliged:bool=f.active!=a and sim._present(int(f.active)) and f.active not in f.given
			for t:int in L.seats(sim,a,false):
				if obliged and f.picked.size()>=f.ids.size() and t!=int(f.active):continue
				opts.append(F.peer_option(sim,f,"test_give",t))
			hint="陈笃：回合外分配须包含当前回合角色"
	F.ask(sim,f,a,opts,opt,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if o.action=="pass":F.close(sim);return
	match String(o.action):
		"test_cost","test_collect":
			if o.card in f.picked:f.picked.erase(o.card)
			else:f.picked.append(int(o.card))
		"test_done":
			var ids:Array=f.picked.duplicate()
			if ids.size()<need(sim) or not ids.all(func(id:int)->bool:return id in costs(sim,a,bool(f.using))):F.close(sim);return
			if f.origin=="play":f.step="basic";return
			var event:=String(f.origin);var ref:=int(f.parent_id);var op:Dictionary=f.op.duplicate(true)
			F.close(sim)
			if sim._frames.is_empty() or int(sim._frames.back().id)!=ref:return
			var parent:Dictionary=sim._frames.back()
			receipt(sim,a,ids)
			if parent.kind==Lord.LOAN:
				p.b4_ci_receipt.response_batch=true;settle(sim,a)
				Lord._commit_loan(sim,parent,a,ids,CI,"");return
			op.b4_ci_paid=true;op.materials=ids;op.card=int(ids[0])
			if op.action==REPLY:op.action="respond"
			p.b4_ci_committing=ids
			sim._apply(event,a,op)
		"b4_cast":
			var ids:Array=f.picked.duplicate();F.close(sim);receipt(sim,a,ids);V.cast(sim,a,CI,o,ids,false,{"b4_ci_declared":true})
		"test_confirm":f.step="give"
		"test_give":
			var t:=int(o.target);var ids:Array=f.picked.duplicate()
			for id:int in ids:f.ids.erase(id)
			if t not in f.given:f.given.append(t)
			f.picked=[];f.step="choose";D.gain(sim,t,ids,CHEN,true)
