extends RefCounted
## PC 4.6.1.0 界法正、界凌统、界满宠。只把已经移动的实体牌计入同一次转移；选择不是移动。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const React := preload("res://rules/pc_native_reaction_rules.gd")
const EN := "jie5_enyuan"
const XU := "jie5_xuanhuo"
const FENG := "jie5_xuanfeng"
const JUN := "jie5_junxing"
const FRAME := "b5_jie_fields"
const ASK := "pc_native_jie5_fields_choice"
const PLAY := "pc_native_jie5_fields_play"

static func alive(sim,a:int)->bool:
	return a>=0 and sim._present(a)

static func owns(sim,a:int,key:String)->bool:
	return alive(sim,a) and sim._has_skill(a,key)

static func _q(sim,job:Dictionary)->void:
	var arr:Array=sim._v5_state.get("j18_jobs",[])
	arr.append(job)
	sim._v5_state.j18_jobs=arr

static func lost(sim,a:int)->void:
	if a>=0:sim._hero_turn["j18_lost_"+str(a)]=true

static func take(sim,a:int,id:int)->void:
	if id not in F.L.he(sim,a):return
	lost(sim,a)
	var origins:Dictionary=sim._v5_state.get("j18_from",{})
	origins[id]=a
	sim._v5_state.j18_from=origins

static func forget(sim,id:int)->void:
	if sim._v5_state.has("j18_from"):sim._v5_state.j18_from.erase(id)

static func move(sim,begin:bool)->void:
	var stack:Array=sim._v5_state.get("j18_batches",[])
	if begin:
		stack.append({})
		sim._v5_state.j18_batches=stack
	elif not stack.is_empty():
		var counts:Dictionary=stack.pop_back()
		for dest:int in counts:
			_earned(sim,dest,counts[dest])

static func _earned(sim,t:int,counts:Dictionary)->void:
	for a:int in counts:
		if int(counts[a])>=2 and a!=t and owns(sim,t,EN):_q(sim,{"a":t,"t":a,"key":EN})

static func gain(sim,t:int,ids:Array)->void:
	if not sim._v5_state.has("j18_from"):return
	var origins:Dictionary=sim._v5_state.j18_from
	var stack:Array=sim._v5_state.get("j18_batches",[])
	var counts:Dictionary={} if stack.is_empty() else stack.back().get(t,{})
	for id:int in ids:
		if not origins.has(id):continue
		var a:=int(origins[id])
		origins.erase(id)
		if a!=t and owns(sim,t,EN):counts[a]=int(counts.get(a,0))+1
	if stack.is_empty():_earned(sim,t,counts)
	elif not counts.is_empty():stack.back()[t]=counts

static func equip_loss(sim,a:int)->void:
	if not owns(sim,a,FENG):return
	if int(sim._v5_state.get("b58_loss_depth",0))<=0:
		_q(sim,{"a":a,"key":FENG})
	else:
		var group:Array=sim._v5_state.get("j18_equip",[])
		if a not in group:group.append(a)
		sim._v5_state.j18_equip=group

static func equip_end(sim)->void:
	if int(sim._v5_state.get("b58_loss_depth",0))!=0:return
	for a:int in sim._v5_state.get("j18_equip",[]):_q(sim,{"a":a,"key":FENG})
	sim._v5_state.erase("j18_equip")

static func discard_tail(sim,a:int)->bool:
	if not owns(sim,a,FENG) or int(sim._hero_turn.get("b66_whirl_discard_epoch",-1))!=F.epoch(sim) or int(sim._hero_turn.get("b66_discard_count",0))<2 or sim._hero_turn.get("j18_feng_tail",-1)==F.epoch(sim):return false
	sim._hero_turn.j18_feng_tail=F.epoch(sim)
	_q(sim,{"a":a,"key":FENG})
	return true

static func flush(sim)->bool:
	# Between independent engine operations, an unclaimed outgoing card is not a later transfer
	# (e.g. a revealed/played card recovered from ordering, or from the top of the deck).
	if sim._v5_state.get("j18_batches",[]).is_empty():sim._v5_state.erase("j18_from")
	var q:Array=sim._v5_state.get("j18_jobs",[])
	while not q.is_empty():
		var job:Dictionary=q.pop_front()
		var a:=int(job.a)
		if not owns(sim,a,job.key):continue
		if job.key==EN:
			if not alive(sim,int(job.t)):continue
			F.start(sim,FRAME,a,EN,"reward",{"peer":int(job.t)})
		else:F.start(sim,FRAME,a,FENG,"whirl",{"count":0})
		return true
	return false

static func draw_open(sim,a:int)->bool:
	if not owns(sim,a,XU) or sim._hero_turn.get("j18_draw",-1)==F.epoch(sim):return false
	sim._hero_turn.j18_draw=F.epoch(sim)
	F.start(sim,FRAME,a,XU,"drawer")
	return true

static func damaged(sim,f:Dictionary)->bool:
	var a:=int(f.target)
	var t:=int(f.source)
	if not owns(sim,a,EN) or not alive(sim,t) or int(f.get("j18_en_points",0))>=int(f.get("sp4_damage_committed",0)):return false
	f.j18_en_points=int(f.get("j18_en_points",0))+1
	F.start(sim,FRAME,a,EN,"grudge",{"peer":t})
	return true

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if owns(sim,a,JUN) and sim._players[a].get("j18_jun",-1)!=F.epoch(sim) and not _legal(sim,a,true).is_empty() and not F.L.seats(sim,a,false).is_empty():opts.append(F.root(sim,PLAY,JUN,"峻刑：弃置任意张手牌"))

static func _legal(sim,a:int,hand:=false)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return (not hand or id in sim._players[a].hand) and sim.AE.payable(sim,a,id))

static func _range(sim,a:int,t:int)->bool:
	return a!=t and alive(sim,t) and G._reach(sim,a,t) and sim._native_target_allowed(a,t,"sha") and not sim._native_blocked_target(t,"sha")

static func _moves(sim,a:int)->Array[Dictionary]:
	var opts:Array[Dictionary]=[]
	for l:int in F.L.seats(sim,a,false):
		for r:int in F.L.seats(sim,a,false):
			if l==r:continue
			var pieces:Array[Dictionary]=[]
			G.Wei._push_moves(sim,pieces,l,r,FENG)
			for o:Dictionary in pieces:
				if o.zone in sim._equip_slots() and int(o.card) in G.transferable(sim,l,false,true) and sim.AE.can_target_equipment(sim,int(o.card)):
					o.action="j18_move"
					o.label="移动%s：%s → %s"%[F.C.card_name(String(sim._cards[int(o.card)].type)),sim._hero_profile(sim._players[l].hero).name,sim._hero_profile(sim._players[r].hero).name]
					opts.append(o)
	return opts

static func _zones(sim,f:Dictionary,t:int,discard:bool)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var allowed:Array=_legal(sim,t) if discard else G.transferable(sim,t)
	var held:Array=f.get("taken",[])
	for z:Dictionary in sim._zone_choices(t,false,int(f.source)):
		if z.action=="hidden":
			if not sim._players[t].hand.any(func(id:int)->bool:return id in allowed and id not in held):continue
		elif int(z.card) not in allowed or int(z.card) in held:continue
		var o:=F.choice(sim,f,"j18_strip" if discard else "j18_take","一张暗手牌" if z.action=="hidden" else F.C.card_name(String(z.effective)),int(z.card),t)
		o.zone=z
		out.append(o)
	return out

static func _select(sim,f:Dictionary,legal:Array,ops:Array[Dictionary],need:int)->void:
	f.picked=f.picked.filter(func(id:int)->bool:return id in legal)
	for id:int in legal:
		if id not in f.picked and need>0 and f.picked.size()>=need:continue
		var o:=F.card_option(sim,f,"j18_mark",id)
		o.selected=id in f.picked;ops.append(o)
	if not f.picked.is_empty() and (need<0 or f.picked.size()==need):ops.append(F.choice(sim,f,"j18_ok","确定（%d）"%f.picked.size()))

static func _bundle(sim,a:int,ids:Array,key:String)->void:
	var lion:=false
	sim._native_move_begin(a)
	for id:int in ids:
		if sim._discard_held(a,id,key,true):lion=true
	sim._native_move_end()
	if lion and alive(sim,a):sim._heal(a,a,"baiyin")

static func _finish_take(sim,f:Dictionary)->void:
	var ids:Array=f.taken
	F.close(sim)
	if not ids.is_empty():G.send(sim,int(f.peer),int(f.source),ids,XU)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.get("peer",-1));var who:=a
	if not alive(sim,a) or (t>=0 and not alive(sim,t)):F.close(sim);return
	var ops:Array[Dictionary]=[];var optional:=false;var hint:=""
	match String(f.step):
		"reward","grudge":
			optional=true
			ops.append(F.choice(sim,f,"j18_en","令其摸一张牌" if f.step=="reward" else "令伤害来源交一张手牌或失去1点体力",-1,t))
			hint="恩怨"
		"pay":
			who=t
			for id:int in G.transferable(sim,t,true):ops.append(F.card_option(sim,f,"j18_give",id))
			ops.append(F.choice(sim,f,"j18_hp","失去1点体力"))
			hint="恩怨：可交给法正任意一张手牌"
		"drawer":
			optional=true
			for p:int in F.L.seats(sim,a,false):ops.append(F.peer_option(sim,f,"j18_drawer",p))
			hint="眩惑：改为令一名其他角色摸两张牌"
		"victim":
			for p:int in F.L.seats(sim,t,false):
				if _range(sim,t,p):ops.append(F.peer_option(sim,f,"j18_victim",p))
			if ops.is_empty():f.step="take";return
			hint="眩惑：指定其攻击范围内的杀的目标"
		"attack":
			who=t
			if _range(sim,t,int(f.victim)):
				for route:Dictionary in sim._native_sp_timed_sha_options(t,int(f.victim)):
					var o:=route.duplicate();o.route=route;o.action="j18_attack";ops.append(o)
			ops.append(F.choice(sim,f,"j18_yield","让法正获得两张牌"))
			hint="眩惑：使用杀，或让其获得两张牌"
		"take":
			ops=_zones(sim,f,t,false)
			if f.taken.size()>=2 or ops.is_empty():_finish_take(sim,f);return
			hint="眩惑：选择要获得的第%d张牌"%(1+f.taken.size())
		"whirl","strip":
			optional=true
			for p:int in F.L.seats(sim,a,false):ops.append_array(_zones(sim,f,p,true))
			if f.step=="whirl":ops.append_array(_moves(sim,a))
			hint="旋风：弃置一张牌或移动装备" if f.step=="whirl" else "旋风：可再弃置一张牌"
		"cost":
			optional=true;_select(sim,f,_legal(sim,a,true),ops,-1);hint="峻刑：选择要弃置的手牌"
		"punish":
			optional=true
			for p:int in F.L.seats(sim,a,false):ops.append(F.peer_option(sim,f,"j18_punish",p))
			hint="峻刑：选择其他角色"
		"sentence":
			who=t
			if _legal(sim,t).size()>=int(f.n):_select(sim,f,_legal(sim,t),ops,int(f.n))
			ops.append(F.choice(sim,f,"j18_flip","翻面并摸%d张牌"%int(f.n)))
			hint="峻刑：弃等量牌并失去1点体力，或翻面并摸牌"
	F.ask(sim,f,who,ops,optional,ASK,hint)

static func apply(sim,who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.get("peer",-1));var id:=int(o.card)
	match String(o.action):
		"pass":F.close(sim)
		"j18_en":
			var reward:bool=f.step=="reward"
			if reward:F.close(sim)
			else:f.step="pay"
			sim._emit("skill",{"actor":a,"target":t,"skill":EN,"native_sound_time":1 if reward else 2})
			if reward:sim._draw(t,1,[],EN)
		"j18_hp":F.close(sim);F.L.CV.lose_hp(sim,t,1,EN)
		"j18_give":F.close(sim);G.send(sim,t,a,[id],EN)
		"j18_drawer":
			t=int(o.target);f.peer=t;f.step="victim";f.taken=[]
			F.L.skill(sim,a,XU)
			sim._draw(t,2,[],XU)
			# Replaced the draw, not the phase. Resume with the ordinary post-draw transition.
			sim._hero_turn.v4_draw_done=true
			sim._hero_turn.j18_draw_tail=true
		"j18_victim":f.victim=int(o.target);f.step="attack"
		"j18_attack":F.close(sim);sim._native_sp_timed_sha(t,int(f.victim),o.route)
		"j18_yield":f.step="take"
		"j18_take":
			if o.zone.action=="hidden":
				var valid:Array=G.transferable(sim,t,true).filter(func(n:int)->bool:return n not in f.taken)
				if valid.is_empty():return
				id=int(valid[sim._rng.pick(valid.size())])
			f.taken.append(id)
		"j18_strip":
			if f.step=="whirl":F.L.skill(sim,a,FENG)
			f.count=int(f.count)+1;f.step="strip"
			if int(f.count)>=2:F.close(sim)
			var z:Dictionary=o.zone.duplicate()
			if z.action=="hidden":
				var legal:=_legal(sim,int(o.target),true)
				if not legal.is_empty():sim._discard_held(int(o.target),int(legal[sim._rng.pick(legal.size())]),FENG,false,false,a)
			else:sim._remove_zone_card(int(o.target),z,FENG,a)
		"j18_move":
			F.close(sim);F.L.skill(sim,a,FENG)
			sim._native_move_begin();G.Wei._move_field(sim,a,o);sim._native_move_end()
		"j18_mark":
			if id in f.picked:f.picked.erase(id)
			else:f.picked.append(id)
		"j18_ok":
			if f.step=="cost":f.step="punish"
			else:
				var ids:Array=f.picked
				if ids.size()!=int(f.n) or not ids.all(func(n:int)->bool:return n in _legal(sim,t)):return
				F.close(sim);_bundle(sim,t,ids,JUN)
				if alive(sim,t):F.L.CV.lose_hp(sim,t,1,JUN)
		"j18_punish":
			var ids:Array=f.picked
			if ids.is_empty() or not ids.all(func(n:int)->bool:return n in _legal(sim,a,true)):F.close(sim);return
			sim._players[a].j18_jun=F.epoch(sim);f.peer=int(o.target);f.n=ids.size();f.picked=[];f.step="sentence"
			F.L.skill(sim,a,JUN);_bundle(sim,a,ids,JUN)
		"j18_flip":
			F.close(sim);React._flip(sim,t,JUN)
			if alive(sim,t):sim._draw(t,int(f.n),[],JUN)
