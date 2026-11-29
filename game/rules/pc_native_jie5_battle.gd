extends RefCounted
## 界王异与界关兴张苞：按具体牌的目标、实体材料和本次直接伤害结算。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const FRAME := "b5_jie_battle"
const ASK := "pc_native_jie5_battle_choice"
const ZHEN := "jie5_zhenlie"
const MI := "jie5_miji"
const HUN := "jie5_fuhun"

static func designated(sim,c:Dictionary)->bool:
	if c.get("delay_resolution",false) or c.get("b73_all_canceled",false):return false
	if c.effect=="sha":
		if c.step!="sha_specify":return false
	elif c.step!="start" or F.C.definition(c.effect).get("kind","")!="trick":return false
	var src:=int(c.source)
	if src<0:return false
	for a:int in sim._native_declared_targets(c):
		if a==src or not sim._present(a) or a in c.get("j17_asked",[]) or not sim._has_skill(a,ZHEN):continue
		if not c.has("j17_asked"):c.j17_asked=[]
		c.j17_asked.append(a)
		F.start(sim,FRAME,a,ZHEN,"zhen",{"target":src,"ref":int(c.id),"origin":c.effect});return true
	return false

static func ineffective(sim,c:Dictionary)->bool:
	var t:=int(c.get("target",-1))
	if t not in c.get("j17_immune",[]):return false
	if not (c.effect=="sha" and c.step=="sha_guard") and c.step not in ["counter","resolve"]:return false
	sim._emit("card_ineffective",{"actor":int(c.source),"target":t,"card":c.effect,"skill":ZHEN})
	c.step=sim._after_card_target(c);return true

static func end_phase(sim,a:int)->bool:
	if not sim._present(a) or not sim._has_skill(a,MI) or sim._players[a].get("j17_mi_phase",-1)==F.epoch(sim):return false
	var p:Dictionary=sim._players[a];p.j17_mi_phase=F.epoch(sim)
	if int(p.hp)>=int(p.max_hp):return false
	F.start(sim,FRAME,a,MI,"mi_draw");return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.get("target",-1));var opts:Array[Dictionary]=[];var optional:=false;var hint:=""
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"zhen":
			opts.append(F.choice(sim,f,"j17_zhen","失去1点体力，使此牌对你无效",-1,t));optional=true;hint="贞烈：接受后弃置使用者一张牌"
		"zhen_strip":
			if sim._present(t):
				for z:Dictionary in sim._zone_choices(t,false,a):
					var op:=F.choice(sim,f,"j17_strip","一张暗手牌" if z.action=="hidden" else F.C.card_name(z.effective),int(z.card),t)
					op.id+=":"+String(z.action);op.zone=z;opts.append(op)
			hint="贞烈：弃置此牌使用者的一张牌"
		"mi_draw":
			for n:int in range(1,int(sim._players[a].max_hp)-int(sim._players[a].hp)+1):
				var o:=F.choice(sim,f,"j17_mi_draw","摸%d张牌"%n);o.id+=":"+str(n);o.amount=n;opts.append(o)
			optional=true;hint="秘计：选择不超过已损失体力的摸牌数"
		"mi_gift":
			if int(f.n)>0 and G.transferable(sim,a,true).size()>=int(f.n) and not F.L.seats(sim,a,false).is_empty():
				for id:int in G.transferable(sim,a,true):
					if id not in f.picked:opts.append(F.card_option(sim,f,"j17_mi_card",id))
			optional=true;hint="可将与实际摸牌数等量的手牌交给一名其他角色"
		"mi_peer":
			for p:int in F.L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"j17_mi_peer",p))
			optional=true;hint="秘计：选择收下这批牌的角色"
	F.ask(sim,f,a,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	match String(o.action):
		"pass":F.close(sim)
		"j17_zhen":
			if sim._frames.size()<2:return
			var c:Dictionary=sim._frames[-2]
			if c.kind!="card" or c.id!=f.ref or a not in sim._native_declared_targets(c):return
			if not c.has("j17_immune"):c.j17_immune=[]
			c.j17_immune.append(a) # Keep original declared targets; only the effect on this seat is void.
			f.step="zhen_strip"
			F.L.skill(sim,a,ZHEN)
			F.L.CV.lose_hp(sim,a,1,ZHEN)
		"j17_strip":
			var t:=int(f.target);F.close(sim)
			if sim._present(t):sim._remove_zone_card(t,o.zone,ZHEN,a)
		"j17_mi_draw":
			var n:=int(o.amount)
			if n<1 or n>int(sim._players[a].max_hp)-int(sim._players[a].hp):return
			f.step="mi_gift";f.picked=[]
			F.L.skill(sim,a,MI)
			var drawn:Array[int]=[]
			sim._draw(a,n,drawn,MI);f.n=drawn.size()
		"j17_mi_card":
			if o.card not in G.transferable(sim,a,true) or o.card in f.picked:return
			f.picked.append(int(o.card))
			if f.picked.size()==f.n:f.step="mi_peer"
		"j17_mi_peer":
			if f.picked.size()!=f.n or not f.picked.all(func(id:int)->bool:return id in G.transferable(sim,a,true)):return
			F.close(sim);G.send(sim,a,int(o.target),f.picked,MI)

static func _pairs(sim,a:int,using_card:bool)->Array:
	var out:Array=[]
	if not sim._has_skill(a,HUN):return out
	var hand:Array=sim._players[a].hand.filter(func(id:int)->bool:
		return sim._native_material_allowed(a,id,using_card) and sim._native_divine_pair_material(a,id,"sha"))
	for i:int in hand.size():
		for j:int in range(i+1,hand.size()):out.append([hand[i],hand[j]])
	return out

static func tag(op:Dictionary,ids:Array)->void:
	op.materials=ids.duplicate();op.j17_hun=true;op.id+=":fh:"+str(ids[1])

static func _option(sim,a:int,action:String,t:int,ids:Array)->Dictionary:
	var op:Dictionary=sim._sha_option(action,int(ids[0]),t,HUN,a)
	tag(op,ids);return op

static func black(sim,a:int,ids:Array)->bool:
	return not ids.is_empty() and ids.all(func(id:int)->bool:return not F.C.is_red(G.Wu.suit(sim,a,id)))

static func _reachable(sim,a:int,t:int,ids:Array)->bool:
	var first:=str(G.Wu.suit(sim,a,ids[0]));var second:=str(G.Wu.suit(sim,a,ids[1]))
	var red:bool=F.C.is_red(first) and F.C.is_red(second)
	var red_range:bool=red and sim._native_force_red_range(a)
	# A lone diamond material does not turn a mixed-suit virtual Sha into a diamond Sha.
	var special:bool=sim._native_sha_range_exempt(a,-1,HUN) or (first==second and first=="diamond" and sim._has_skill(a,"jie_wusheng"))
	return sim._native_target_allowed(a,t,"sha",black(sim,a,ids) and not sim.Pursuit8.first_material_sha(sim,a,ids)) and sim._sha_in_range(a,t,sim._equipment(a,"weapon"),false,false,red_range or special,0,ids)

static func responses(sim,a:int,card:String,using_card:bool,t:int,options:Array[Dictionary])->void:
	if card!="sha":return
	for ids:Array in _pairs(sim,a,using_card):
		if t<0 or _reachable(sim,a,t,ids):options.append(_option(sim,a,"respond",-1,ids))

static func append_play(sim,a:int,options:Array[Dictionary])->void:
	if sim._native_no_more_uses(a) or sim._native_sha_forbidden(a):return
	var weapon:String=sim._equipment(a,"weapon")
	for ids:Array in _pairs(sim,a,true):
		var seats:Array=[]
		for t:int in F.L.seats(sim,a,false):
			if (sim._native_free_sha(a,t,weapon) or sim.Gear._spear_suit(sim,a,ids)) and _reachable(sim,a,t,ids):
				seats.append(t);options.append(_option(sim,a,"use",t,ids))
		var extra:int=int(G.Wu.tianyi(sim,a) or sim.Pindian.extra_sha(sim,a)>0)
		var halberd:bool=weapon=="fangtian" and sim._players[a].hand.size()==2
		var cap:=1+extra+(2 if halberd else 0)
		if cap>1:
			for mask:int in range(1,1<<seats.size()):
				var picked:Array[int]=[]
				for i:int in seats.size():
					if mask&(1<<i):picked.append(seats[i])
				if picked.size()<2 or picked.size()>cap:continue
				var o:=_option(sim,a,"use",picked[0],ids);o.targets=picked;o.id+=":"+str(picked);options.append(o)

static func given(sim,a:int,key:String)->bool:
	return key in ["jie_wusheng","jie_paoxiao"] and sim._players[a].get("j17_fuhun_turn",-1)==sim._turn

static func damaged(sim,f:Dictionary)->void:
	var src:=int(f.source)
	if f.has("chain_from") or f.get("b4_unreal",false) or not f.get("j17_fuhun_damage",false) or f.get("j17_fuhun_done",false) or src<0:return
	f.j17_fuhun_done=true
	if src!=sim._active or sim._phase!="play" or not sim._present(src) or not sim._has_skill(src,HUN) or given(sim,src,"jie_wusheng"):return
	sim._players[src].j17_fuhun_turn=sim._turn
	for key:String in ["jie_wusheng","jie_paoxiao"]:
		sim._emit("skill_status",{"actor":src,"target":src,"skill":key,"origin":HUN,"active":true})
