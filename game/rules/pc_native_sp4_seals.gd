extends RefCounted
## 司马徽：印由发印者分别管理，印授的技能不覆盖武将原有/其他来源的同名技能。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const V := preload("res://rules/pc_native_mougong_deck_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const HP := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b4_sp_seals"
const ASK := "pc_native_sp4_seals_ask"
const PLAY := "pc_native_sp4_seals_play"
const JIAN := "sp4_jianjie"
const CHENG := "sp4_chenghao"
const YIN := "sp4_yinshi"
const HUO := "sp4_seal_huoji"
const LIAN := "sp4_seal_lianhuan"
const YE := "sp4_seal_yeyan"

static func seal(p:Dictionary,k:String)->int:
	return int(p.get("b4_seals",{}).get(k,-1))

static func grants(p:Dictionary,k:String)->bool:
	match k:
		HUO,LIAN:return seal(p,k)>=0
		YE:return seal(p,HUO)>=0 and seal(p,LIAN)>=0
	return false

static func give(sim,owner:int,from:int,to:int,k:String)->void:
	if from>=0:
		if seal(sim._players[from],k)!=owner:return
		sim._players[from].b4_seals.erase(k)
	if to>=0:
		var marks:Dictionary=sim._players[to].get("b4_seals",{})
		marks[k]=owner;sim._players[to].b4_seals=marks
	sim._emit("skill_mark",{"actor":owner,"target":to,"previous":from,"skill":JIAN,"seal":k})

static func turn_open(sim,a:int)->bool:
	if sim._round!=1 or not sim._present(a) or not sim._has_skill(a,JIAN) or sim._players[a].get("b4_seals_open",false):return false
	sim._players[a].b4_seals_open=true
	if L.seats(sim,a,false).is_empty() or L.seats(sim,a).any(func(t:int)->bool:return grants(sim._players[t],HUO) or grants(sim._players[t],LIAN)):return false
	F.start(sim,FRAME,a,JIAN,"first",{"first":-1});return true

static func death(sim,killer:int,t:int,reason:String)->bool:
	var p:Dictionary=sim._players[t]
	for k:String in [HUO,LIAN]:
		var owner:=seal(p,k)
		if owner<0:continue
		give(sim,owner,t,-1,k)
		if sim._present(owner) and sim._has_skill(owner,JIAN):
			F.start(sim,FRAME,owner,JIAN,"inherit",{"dead":t,"killer":killer,"reason":reason,"seal":k})
			return true
	return false

static func unarmoured(sim,f:Dictionary)->bool:
	var t:=int(f.target)
	if not sim._has_skill(t,YIN) or int(sim._players[t].get("armor",-1))>=0 or grants(sim._players[t],HUO) or grants(sim._players[t],LIAN):return false
	if String(f.get("nature","")) not in ["fire","thunder"] and F.C.definition(String(f.effect)).get("kind","") not in ["trick","delayed"]:return false
	if sim._native_committed_passive_rules() and int(f.amount)>0:L.skill(sim,t,YIN)
	sim._emit("damage_prevented",{"actor":f.source,"target":t,"card":f.effect,"skill":YIN})
	F.close(sim);return true

static func after_damage(sim,f:Dictionary)->bool:
	if f.has("chain_from") or not f.get("linked_hit",false) or not sim._present(int(f.target)) or String(f.get("nature","")) not in ["fire","thunder"]:return false
	var asked:Array=f.get("b4_cheng_asked",[])
	for a:int in L.seats(sim,sim._active):
		if a in asked or not sim._has_skill(a,CHENG):continue
		asked.append(a);f.b4_cheng_asked=asked
		F.start(sim,FRAME,a,CHENG,"look");return true
	return false

static func uses(sim,a:int,k:String)->int:
	var p:Dictionary=sim._players[a]
	return int(p.get("b4_seal_uses",{}).get(k,0)) if p.get("b4_seal_turn",-1)==sim._turn else 0

static func spend(sim,a:int,k:String)->void:
	var p:Dictionary=sim._players[a]
	if p.get("b4_seal_turn",-1)!=sim._turn:p.b4_seal_turn=sim._turn;p.b4_seal_uses={}
	p.b4_seal_uses[k]=uses(sim,a,k)+1
	L.skill(sim,a,k)

static func payable(sim,a:int,id:int,k:String)->bool:
	if id not in sim._players[a].hand:return false
	var su:=G.Wu.suit(sim,a,id)
	return F.C.is_red(su) if k==HUO else su=="club"

static func variants(sim,a:int,k:String,id:int)->Array[Dictionary]:
	var opts:Array[Dictionary]=[]
	if not payable(sim,a,id,k) or uses(sim,a,k)>=3:return opts
	var effect:="huogong" if k==HUO else "tiesuo"
	var dark:=not F.C.is_red(G.Wu.suit(sim,a,id))
	if not sim._native_no_more_uses(a):
		for o:Dictionary in V._trick_options(sim,{"effect":k},a,effect):
			var legal:=true
			for t:int in o.targets:
				if not sim._native_target_allowed(a,t,effect,dark) or sim._native_blocked_target(t,effect) or (k==HUO and t==a and sim._players[a].hand.size()==1):legal=false
			if legal:opts.append(o)
	if k==LIAN:opts.append(F.choice(sim,{"effect":k},"seal_recast","不指定目标，重铸这张梅花手牌",id))
	return opts

static func four(sim,a:int,picked:Array)->Array:
	var suits:Array=[]
	for id:int in picked:suits.append(G.Wu.suit(sim,a,id))
	return F.payables(sim,a).filter(func(id:int)->bool:return id in sim._players[a].hand and G.Wu.suit(sim,a,id) in ["heart","diamond","club","spade"] and G.Wu.suit(sim,a,id) not in suits)

static func has_four(sim,a:int)->bool:
	var suits:Dictionary={}
	for id:int in four(sim,a,[]):suits[G.Wu.suit(sim,a,id)]=true
	return suits.size()==4

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,JIAN) and sim._round>1 and p.get("b4_seal_shift",-1)!=F.epoch(sim):
		if L.seats(sim,a).any(func(t:int)->bool:return seal(sim._players[t],HUO)==a or seal(sim._players[t],LIAN)==a):
			opts.append(F.root(sim,PLAY,JIAN,"荐杰：移动龙印或凤印"))
	for k:String in [HUO,LIAN]:
		if not sim._has_skill(a,k) or uses(sim,a,k)>=3:continue
		for id:int in p.hand:
			if variants(sim,a,k,id).is_empty():continue
			var o:Dictionary=sim._opt(PLAY,id,-1,k,k)
			o.label=("火计" if k==HUO else "连环")+"："+F.C.card_name(sim._cards[id].type);opts.append(o)
	if sim._has_skill(a,YE) and not p.get("b4_seal_yeyan_used",false):opts.append(F.root(sim,PLAY,YE,"业炎：分配至多三点火焰伤害"))

static func play(sim,a:int,o:Dictionary)->void:
	match String(o.skill):
		JIAN:F.start(sim,FRAME,a,JIAN,"move")
		YE:F.start(sim,FRAME,a,YE,"firepeer",{"plan":{},"ring":[],"rest":3,"picked":[]})
		HUO,LIAN:F.start(sim,FRAME,a,String(o.skill),"cast",{"cost":int(o.card)})

static func commit_fire(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var p:Dictionary=sim._players[a]
	if not grants(p,YE) or p.get("b4_seal_yeyan_used",false):F.close(sim);return
	p.b4_seal_yeyan_used=true
	f.ring=L.seats(sim,sim._active).filter(func(t:int)->bool:return f.plan.has(str(t)))
	f.step="burn"
	L.skill(sim,a,YE)
	for k:String in [HUO,LIAN]:give(sim,seal(p,k),a,-1,k)
	if f.plan.values().any(func(n:int)->bool:return n>=2):
		sim._native_move_begin()
		for id:int in f.picked:sim._discard_held(a,id,YE)
		sim._native_move_end()
		HP.lose_hp(sim,a,3,YE)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	var opt:=false
	var hint:=""
	if f.step=="resume":
		F.close(sim);sim._after_death_skills(int(f.killer),int(f.dead),String(f.reason));return
	if f.step=="burn":
		if f.ring.is_empty():F.close(sim);return
		var t:=int(f.ring.pop_front())
		if sim._present(t):sim._new_frame("damage",{"source":a,"target":t,"effect":YE,"nature":"fire","material":-1,"amount":int(f.plan[str(t)])})
		return
	if not sim._present(a):
		if f.has("cards"):D.discard(sim,f.cards)
		if f.has("dead"):f.step="resume";return
		F.close(sim);return
	match String(f.step):
		"first","second","inherit","to":
			for t:int in L.seats(sim,a):
				if f.step in ["first","second"] and (a==t or t==int(f.first)):continue
				if f.step=="to" and t==int(f.from):continue
				var k:String=f.get("seal",HUO if f.step=="first" else LIAN)
				if seal(sim._players[t],k)<0:opts.append(F.peer_option(sim,f,"seal_give",t))
			opt=f.step in ["inherit","to"];hint="荐杰：选择领印角色"
			if opts.is_empty() and f.step=="inherit":f.step="resume";return
		"move":
			opt=true;hint="荐杰：选择要转移的印"
			for t:int in L.seats(sim,a):
				for k:String in [HUO,LIAN]:
					if seal(sim._players[t],k)!=a:continue
					var o:=F.peer_option(sim,f,"seal_move",t);o.seal=k;o.id+=":"+k;o.label+=(" · 龙印" if k==HUO else " · 凤印");opts.append(o)
		"cast":
			opt=true;opts=variants(sim,a,String(f.effect),int(f.cost));hint="选择合法目标或重铸"
		"look":
			opt=true;opts.append(F.choice(sim,f,"seal_look","称好：观看并分配牌堆顶牌"))
		"share":
			if f.cards.is_empty():F.close(sim);return
			hint="称好：选择分给同一名角色的一组牌（仅你可见）"
			for id:int in f.cards:
				var o:=F.card_option(sim,f,"seal_select",id);o.selected=id in f.picked;opts.append(o)
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"seal_commit","分配这些牌"))
			elif sim._native_contested_hero_rules():
				opts.append(F.choice(sim,f,"seal_keep","留给自己"))
		"receiver","firepeer":
			for t:int in L.seats(sim,a):
				if f.step=="firepeer" and (int(f.rest)==0 or f.plan.has(str(t))):continue
				opts.append(F.peer_option(sim,f,"seal_peer",t))
			if f.step=="firepeer":
				opt=true;hint="业炎：选择一名角色，或确认已分配的伤害"
				if not f.plan.is_empty():opts.append(F.choice(sim,f,"seal_commit","确认伤害分配"))
		"amount":
			for n in range(1,(int(f.rest) if has_four(sim,a) else 1)+1):
				var o:=F.choice(sim,f,"seal_amount","%d 点火焰伤害"%n);o.quantity=n;o.id+=":"+str(n);opts.append(o)
		"cost":
			opt=true;hint="业炎：先弃置四张不同花色的手牌并失去3点体力"
			for id:int in four(sim,a,f.picked):opts.append(F.card_option(sim,f,"seal_cost",id))
	F.ask(sim,f,a,opts,opt,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var t:=int(o.get("target",-1))
	if o.action=="pass":
		if f.step=="inherit":f.step="resume"
		else:F.close(sim)
		return
	match String(f.step):
		"first":L.skill(sim,a,JIAN);give(sim,a,-1,t,HUO);f.first=t;f.step="second"
		"second":give(sim,a,-1,t,LIAN);F.close(sim)
		"inherit":give(sim,a,-1,t,String(f.seal));f.step="resume"
		"move":f.from=t;f.seal=String(o.seal);f.step="to"
		"to":
			give(sim,a,int(f.from),t,String(f.seal));sim._players[a].b4_seal_shift=F.epoch(sim);F.close(sim)
		"cast":
			var k:=String(f.effect)
			var id:=int(f.cost)
			if not variants(sim,a,k,id).any(func(x:Dictionary)->bool:return x.id==o.id):F.close(sim);return
			F.close(sim);spend(sim,a,k)
			if o.action=="seal_recast":
				sim._native_move_begin();sim._take(a,id,true);sim._to_discard(id);sim._native_move_end()
				sim._emit("recast",{"actor":a,"skill":k,"shown":sim._public_card(id)});sim._draw(a,1,[],k)
			else:sim._native_virtual_trick(a,String(o.effective),o.targets,[id],k)
		"look":
			var n:=1+L.seats(sim,a).filter(func(s:int)->bool:return sim._players[s].linked).size()
			L.skill(sim,a,CHENG);f.cards=D.lift(sim,n,true);f.picked=[];f.step="share"
		"share":
			if o.action=="seal_keep":
				# ChengHao.lua:191–211. Take the remaining reserved cards in one move;
				# close before gain hooks so they cannot pop or reuse the wrong frame.
				var rest:Array=f.cards.duplicate()
				F.close(sim);D.gain(sim,a,rest,CHENG)
			elif o.action=="seal_commit":f.step="receiver"
			elif o.card in f.picked:f.picked.erase(o.card)
			else:f.picked.append(int(o.card))
		"receiver":
			var ids:Array=f.picked.duplicate()
			for id:int in ids:f.cards.erase(id)
			f.picked=[];f.step="share";D.gain(sim,t,ids,CHENG)
		"firepeer":
			if o.action=="seal_commit":
				if f.plan.values().any(func(n:int)->bool:return n>=2):f.step="cost"
				else:commit_fire(sim,f)
			else:f.peer=t;f.step="amount"
		"amount":f.plan[str(f.peer)]=int(o.quantity);f.rest-=int(o.quantity);f.step="firepeer"
		"cost":
			f.picked.append(int(o.card))
			if f.picked.size()==4:commit_fire(sim,f)

static func project(p:Dictionary,state:Dictionary)->void:
	if p.get("b4_seals",{}).is_empty():return
	state.seals=p.b4_seals.duplicate()
	var keys:Array=state.get("gained_skills",[]).duplicate()
	for k:String in [HUO,LIAN,YE]:
		if grants(p,k) and k not in keys:keys.append(k)
	state.gained_skills=keys
