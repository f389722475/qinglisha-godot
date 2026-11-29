extends RefCounted
## 始计·勇，花鬘、孙翊。所有牌号都是牌区内的同一实体；只有公开用牌事件才结算“厉”。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const Cast := preload("res://rules/pc_native_batch04_cast.gd")
const Drill := preload("res://rules/pc_native_zhi_drill.gd")
const Strike := preload("res://rules/pc_native_zhi_vanguard.gd")
const FRAME := "b5_zhi_flower"
const ASK := "pc_native_zhi5_flower_choice"
const XIANG := "zhi_xiangzhen"
const FANG := "zhi_fangzong"
const XI := "zhi_xizhan"
const ZAO := "zhi_zaoli"
const MOMENTS := {"spade":1,"heart":3,"club":4,"diamond":5}

static func _fang(sim,a:int)->bool:
	return sim._has_skill(a,FANG) and sim._players[a].get("b7_fang_off",-1)!=sim._turn

static func barred(sim,s:int,t:int,k:String)->bool:
	if s<0 or t<0 or s==t or not sim._present(s) or not sim._present(t) or not sim.Records4._damage_card(k):return false
	if not ((s==sim._active and sim._phase=="play" and _fang(sim,s)) or _fang(sim,t)):return false
	return Drill.reach(sim,s,t)

static func prune_group(sim,c:Dictionary)->void:
	if not c.has("targets") or c.get("b7_fang_checked",false):return
	c.b7_fang_checked=true
	var rows:Array=c.targets.filter(func(t:int)->bool:return not barred(sim,int(c.source),t,String(c.effect)))
	if rows.size()==c.targets.size():return
	if rows.is_empty():c.b73_all_canceled=FANG
	else:sim.SPTargets._switch_targets(sim,c,rows)

static func immune(sim,c:Dictionary,t:int)->bool:
	if c.effect!="nanman" or t<0 or not sim._has_skill(t,XIANG):return false
	L.skill(sim,t,XIANG)
	sim._emit("card_ineffective",{"actor":int(c.source),"target":t,"card":"nanman","skill":XIANG})
	return true

static func committed(sim,hit:Dictionary)->void:
	if not hit.has("b5_usage_ref"):return
	var c:=H.parent_card(sim,int(hit.b5_usage_ref))
	if c.is_empty() or c.effect!="nanman":return
	var s:=int(hit.source)
	var sources:Array=c.get("b7_nanman_sources",[])
	if s not in sources:sources.append(s)
	c.b7_nanman_sources=sources

static func finished(sim,c:Dictionary)->void:
	if c.effect!="nanman" or not c.has("b7_nanman_sources"):return
	for a:int in L.seats(sim,sim._active):
		if not sim._has_skill(a,XIANG):continue
		L.skill(sim,a,XIANG)
		sim._draw(a,1,[],XIANG)
		for s:int in c.b7_nanman_sources:
			if s>=0 and sim._present(s):sim._draw(s,1,[],XIANG)

static func end_phase(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if not _fang(sim,a) or p.get("b7_fang_end",-1)==F.epoch(sim):return false
	p.b7_fang_end=F.epoch(sim)
	var n:int=L.seats(sim,a).size()-p.hand.size()
	if n<=0:return false
	L.skill(sim,a,FANG)
	sim._draw(a,n,[],FANG)
	return true

static func turn_open(sim,t:int)->bool:
	var p:Dictionary=sim._players[t]
	if sim._has_skill(t,ZAO) and int(p.get("b7_li",0))>0 and p.get("b7_zao_open",-1)!=sim._turn:
		var n:=int(p.b7_li)
		p.b7_li=0
		p.b7_zao_open=sim._turn
		L.skill(sim,t,ZAO)
		F.start(sim,FRAME,t,ZAO,"zao_pick",{"marks":n,"picked":[]})
		return true
	for a:int in L.seats(sim,t,false):
		if not sim._has_skill(a,XI) or sim._players[a].get("b7_xi_turn",-1)==sim._turn:continue
		sim._players[a].b7_xi_turn=sim._turn
		F.start(sim,FRAME,a,XI,"xi_pay",{"target":t})
		return true
	return false

static func fresh(sim,a:int,id:int)->bool:
	var p:Dictionary=sim._players[a]
	return p.get("b7_fresh_turn",-1)==sim._turn and id in p.get("b7_fresh",[])

static func zaoli_marked(sim, a: int, id: int) -> bool:
	# The fresh-receipt tracker is also used by 雅; do not stamp the other skill.
	return a >= 0 and a < sim._players.size() and id >= 0 and sim._present(a) \
		and sim._has_skill(a, ZAO, true) and id in sim._players[a].hand and fresh(sim, a, id)

static func allowed(sim,a:int,id:int)->bool:
	if id<0 or a<0 or sim._active!=a or sim._phase!="play" or not sim._has_skill(a,ZAO):return true
	var p:Dictionary=sim._players[a]
	return id not in p.hand or fresh(sim,a,id)

static func gained(sim,a:int,ids:Array)->void:
	var origins:Dictionary=sim._v5_state.get("b7_zao_from_hand",{})
	for id:int in ids:origins.erase(id)
	if a<0 or (not sim._has_skill(a,ZAO) and not sim._has_skill(a,sim.Appraise8.YA)) or sim._phase not in ["prepare","judge","draw","play","play_end","discard","end","turn_end"]:return
	var p:Dictionary=sim._players[a]
	if p.get("b7_fresh_turn",-1)!=sim._turn:
		p.b7_fresh_turn=sim._turn
		p.b7_fresh=[]
	for id:int in ids:
		if id not in p.b7_fresh:p.b7_fresh.append(id)

static func note_take(sim,a:int,id:int)->void:
	var origins:Dictionary=sim._v5_state.get("b7_zao_from_hand",{})
	if a>=0 and sim._has_skill(a,ZAO) and id in sim._players[a].hand:
		origins[id]=a
		sim._v5_state.b7_zao_from_hand=origins
	else:origins.erase(id)

static func observe(sim,kind:String,e:Dictionary)->void:
	if kind not in ["use","respond","discard"]:return
	var origins:Dictionary=sim._v5_state.get("b7_zao_from_hand",{})
	var a:=int(e.get("actor",-1))
	if a<0 or not sim._has_skill(a,ZAO):return
	var ids:Array=[]
	for face:Variant in e.get("materials",[]):
		if face is Dictionary and face.has("id") and int(face.id)>=0:ids.append(int(face.id))
	if e.has("shown") and e.shown is Dictionary and int(e.shown.get("id",-1))>=0 and int(e.shown.id) not in ids:ids.append(int(e.shown.id))
	var actual:=false
	for id:int in ids:
		if int(origins.get(id,-1))==a:
			actual=true
			origins.erase(id)
	if kind=="discard" or not actual:return
	var p:Dictionary=sim._players[a]
	if int(p.get("b7_li",0))<4:
		p.b7_li=int(p.get("b7_li",0))+1
		L.skill(sim,a,ZAO)

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,ZAO):state.zaoli_li=int(p.get("b7_li",0))
	if sim._has_skill(a,FANG):state.fangzong_active=_fang(sim,a)

static func _xi_cast(sim,a:int,t:int,suit:String)->void:
	if not sim._present(a) or not sim._present(t):return
	var actor:=t if suit=="spade" else a
	var peer:=a if suit=="heart" else t
	var k:=String({"spade":"jiu","heart":"wuzhong","club":"tiesuo","diamond":"sha"}.get(suit,""))
	if k.is_empty() or not Cast.permitted(sim,actor,k,[],[peer],XI):return
	if k=="sha" and not Strike.can_strike(sim,a,t):return
	Cast.cast(sim,actor,XI,{"effective":k,"nature":"fire" if k=="sha" else "","targets":[peer]},[],true,{"b5_free_count":true,"b5_directed_owner":a})

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"xi_pay":
			opts.append(F.choice(sim,f,"b7_xi_hp","流失一点体力；芳踪不失效"))
			for id:int in F.payables(sim,a):opts.append(F.card_option(sim,f,"b7_xi_discard",id))
			F.ask(sim,f,a,opts,false,ASK,"嬉战：弃一张牌或流失一点体力")
		"xi_cast":
			F.close(sim)
			_xi_cast(sim,a,int(f.target),String(f.suit))
		"zao_pick":
			for id:int in F.payables(sim,a):
				if id not in f.picked:opts.append(F.card_option(sim,f,"b7_zao_card",id))
			# PC 1005 ZaoLiNew explicitly requires at least one when a discard is possible.
			if opts.is_empty() and f.picked.is_empty():
				f.cost=0;f.step="zao_draw"
				return
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"b7_zao_done","确认弃置并摸牌"))
			F.ask(sim,f,a,opts,false,ASK,"躁厉：弃置至少一张可弃的牌")
		"zao_draw":
			f.step="zao_hp"
			sim._draw(a,int(f.marks)+int(f.cost),[],ZAO)
		"zao_hp":
			F.close(sim)
			if sim._present(a) and int(f.marks)>2:L.CV.lose_hp(sim,a,1,ZAO)

static func apply(sim,who:int,op:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var id:=int(op.get("card",-1))
	match String(op.action):
		"b7_xi_hp":
			F.close(sim)
			sim._emit("skill",{"actor":a,"target":t,"skill":XI,"native_sound_time":2})
			L.CV.lose_hp(sim,a,1,XI)
		"b7_xi_discard":
			var suit:String=sim.Wu.suit(sim,a,id)
			f.step="xi_cast";f.suit=suit
			sim._discard_held(a,id,XI)
			if id in L.he(sim,a):
				f.step="xi_pay"
				return
			sim._players[a].b7_fang_off=sim._turn
			sim._emit("skill",{"actor":a,"target":t,"skill":XI,"native_sound_time":int(MOMENTS.get(suit,0))})
		"b7_zao_card":f.picked.append(id)
		"b7_zao_done":
			f.step="zao_draw"
			f.cost=0
			sim._native_move_begin(a)
			for card:int in f.picked:
				if card not in F.payables(sim,a):continue
				sim._discard_held(a,card,ZAO)
				if card not in L.he(sim,a):f.cost=int(f.cost)+1
			sim._native_move_end()
