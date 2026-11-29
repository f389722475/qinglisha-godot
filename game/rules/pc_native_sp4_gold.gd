extends RefCounted
## 曹嵩：库存的六金不是本人享有的六种效果。取用、期限、跳阶段分别记账。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const HP := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b4_six_gold"
const ASK := "pc_native_sp4_gold_ask"
const PLAY := "pc_native_sp4_gold_play"
const GOLD := "sp4_yijin"
const UNREAL := "sp4_guanzong"
const IDS := [1093,1096,1097,1095,1102,1100]
const TITLES := {1093:"膴仕",1096:"金迷",1097:"贾凶",1095:"通神",1102:"拥蔽",1100:"厚任"}

static func setup(sim)->void:
	for p:Dictionary in sim._players:
		if sim._has_skill(int(p.id),GOLD) and not p.has("b4_gold_stock"):
			p.b4_gold_stock=IDS.duplicate()
			sim._emit("skill_mark",{"actor":p.id,"skill":GOLD,"stock":IDS.duplicate()})

static func mark(sim,a:int)->int:
	return int(sim._players[a].get("b4_gold_mark",0)) if sim._present(a) else 0

static func holders(sim,a:int)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:return not mark(sim,t) and sim._players[t].get("b4_gold_stock",[]).is_empty())

static func turn_open(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if not sim._present(a) or p.get("b4_gold_open",-1)==sim._turn:return false
	p.b4_gold_open=sim._turn
	if mark(sim,a):p.b4_gold_due=sim._turn
	if sim._has_skill(a,GOLD) and p.get("b4_gold_stock",[]).is_empty() and not mark(sim,a):
		L.skill(sim,a,GOLD)
		sim._kill(-1,a,GOLD)
		return true
	return false

static func play_open(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	var phase:=F.epoch(sim)
	if mark(sim,a)==1097 and p.get("b4_gold_lose_epoch",-1)!=phase:
		p.b4_gold_lose_epoch=phase
		p.b4_gold_cap_turn=sim._turn
		p.b4_gold_cap=int(p.get("b4_gold_cap",0))+3
		HP.lose_hp(sim,a,1,"sp4_yijin_1097")
		return true
	if sim._has_skill(a,GOLD) and p.get("b4_gold_give",-1)!=phase and not p.get("b4_gold_stock",[]).is_empty() and not holders(sim,a).is_empty():
		p.b4_gold_give=phase
		F.start(sim,FRAME,a,GOLD,"token");return true
	return false

static func skip(sim,a:int,phase:String)->bool:
	var token:=mark(sim,a)
	if not ((token==1096 and phase in ["play","discard"]) or (token==1102 and phase=="draw")):return false
	var p:Dictionary=sim._players[a]
	var flag:="b4_gold_skip_"+phase
	if p.get(flag,false):return false
	p[flag]=true
	sim._emit("phase_skipped",{"actor":a,"phase":phase,"skill":"sp4_yijin_"+str(token)})
	return true

static func prevent(sim,f:Dictionary)->bool:
	if mark(sim,int(f.target))!=1095 or String(f.get("nature",""))=="thunder":return false
	sim._emit("damage_prevented",{"actor":f.source,"target":f.target,"card":f.effect,"skill":"sp4_yijin_1095"})
	F.close(sim);return true

static func clear_mark(p:Dictionary)->void:
	for k in ["b4_gold_due","b4_gold_skip_draw","b4_gold_skip_play","b4_gold_skip_discard","b4_gold_mark"]:p.erase(k)

static func turn_end(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	if int(p.get("b4_gold_due",-1))==sim._turn:
		var token:=int(p.get("b4_gold_mark",0))
		clear_mark(p)
		if token==1100 and sim._present(a):sim._heal(a,a,"sp4_yijin_1100",3)
		sim._emit("skill_mark",{"actor":a,"skill":GOLD,"token":token,"removed":true})
	p.erase("b4_gold_cap")
	p.erase("b4_gold_cap_turn")

static func append_play(sim,a:int,ops:Array[Dictionary])->void:
	if sim._has_skill(a,UNREAL) and sim._players[a].get("b4_guanzong",-1)!=F.epoch(sim) and L.seats(sim,a,false).size()>=2:
		ops.append(F.root(sim,PLAY,UNREAL,"惯纵：指定虚拟伤害的来源与目标"))

static func play(sim,a:int)->void:
	F.start(sim,FRAME,a,UNREAL,"source_seat")

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):F.close(sim);return
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"token":
			for id:int in sim._players[a].get("b4_gold_stock",[]):
				var o:=F.choice(sim,f,"sp4_gold_token",TITLES[id])
				o.id+=":"+str(id);o.token=id;opts.append(o)
		"recipient":
			for t:int in holders(sim,a):opts.append(F.peer_option(sim,f,"sp4_gold_gain",t))
		"source_seat","victim":
			for t:int in L.seats(sim,a,false):
				if t!=int(f.get("from_seat",-1)):opts.append(F.peer_option(sim,f,"sp4_gold_peer",t))
	F.ask(sim,f,a,opts,f.effect==UNREAL,ASK,{"token":"亿金：选择一金","recipient":"亿金：交给没有金标记的其他角色","source_seat":"惯纵：先选择伤害来源","victim":"惯纵：再选择另一名伤害目标"}.get(f.step,""))

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var t:=int(o.get("target",-1))
	if o.action=="pass":F.close(sim);return
	match String(f.step):
		"token":f.token=int(o.token);f.step="recipient"
		"recipient":
			if t in holders(sim,a) and f.token in sim._players[a].get("b4_gold_stock",[]):
				sim._players[a].b4_gold_stock.erase(f.token)
				clear_mark(sim._players[t])
				sim._players[t].b4_gold_mark=int(f.token)
				L.skill(sim,a,GOLD)
				sim._emit("skill_mark",{"actor":a,"target":t,"skill":GOLD,"token":int(f.token)})
			F.close(sim)
		"source_seat":f.from_seat=t;f.step="victim"
		"victim":
			var source:=int(f.from_seat)
			F.close(sim)
			if t==source or a in [t,source] or not sim._present(t) or not sim._present(source):return
			sim._players[a].b4_guanzong=F.epoch(sim)
			L.skill(sim,a,UNREAL)
			sim._new_frame("damage",{"source":source,"target":t,"effect":UNREAL,"material":-1,"amount":1,"b4_unreal":true,"step":"start"})

static func project(sim,a:int,out:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b4_gold_stock"):out.gold_stock=p.b4_gold_stock.duplicate()
	if mark(sim,a):out.gold_token=mark(sim,a)
