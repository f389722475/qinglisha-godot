extends RefCounted
## PC 武将 158/182/189/323/786。使用正式判定、距离和伤害帧；暗手牌永远只给匿名选项。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const R := preload("res://rules/pc_native_reaction_rules.gd")
const Cap := preload("res://rules/pc_native_divine_awakening_rules.gd")
const Cat := preload("res://rules/pc_native_sp_recon_rules.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const FRAME := "b4_stratagem"
const ASK := "pc_native_yj4_stratagem_choice"
const PLAY := "pc_native_yj4_stratagem_play"
const PO := "yj_pojun"
const JIE_PO := "jie5_pojun"
const DAN := "yj_danshou"
const QIAN := "yj_qianxi"
const DING := "yj_dingpin"
const JIE_DING := "jie5_dingpin"
const FA := "yj_faen"
const CHENG := "sp4_chengxiong"
const WANG := "sp4_wangzhuan"
const QJ := "yj4_qianxi_judge"
const DJ := "yj4_dingpin_judge"

static func _alive(sim,a:int)->bool:
	return a>=0 and sim._present(a)

static func _has(sim,a:int,k:String)->bool:
	return _alive(sim,a) and sim._has_skill(a,k)

static func _types(sim,a:int)->Array:
	return sim._hero_turn.get("yj4_ding_types_"+str(a),[])

static func _remember(sim,a:int,card:String)->void:
	var typ:=Cat.category(card)
	if a<0 or typ<0:return
	var types:=_types(sim,a)
	if typ not in types:types.append(typ)
	sim._hero_turn["yj4_ding_types_"+str(a)]=types
	if sim._native_batch05():
		var counts:Dictionary=sim._hero_turn.get("j17_ding_types_"+str(a),{})
		counts[typ]=int(counts.get(typ,0))+1
		sim._hero_turn["j17_ding_types_"+str(a)]=counts

static func discarded(sim,a:int,id:int,reason:String)->void:
	if id in sim._discard and reason not in ["death","replace","recast"]:_remember(sim,a,sim._cards[id].type)

static func observe(sim,kind:String,e:Dictionary)->void:
	var a:=int(e.get("actor",-1))
	if F.is_use(kind,e) and a>=0:
		_remember(sim,a,String(e.card))
		var p:Dictionary=sim._players[a]
		if int(p.get("sp4_zhang_epoch",-1))!=F.epoch(sim):
			p.sp4_zhang_epoch=F.epoch(sim)
			p.sp4_zhang_count=0
		p.sp4_zhang_count+=1
	if kind!="turn_over" and (kind!="link_changed" or not e.get("linked",false)):return
	var t:=a if kind=="turn_over" else int(e.get("target",-1))
	if not _alive(sim,t):return
	var jobs:Array=sim._v5_state.get("yj4_fa_jobs",[])
	for who:int in L.seats(sim,sim._active):
		if _has(sim,who,FA):jobs.append([who,t])
	if not jobs.is_empty():sim._v5_state.yj4_fa_jobs=jobs

static func flush(sim)->bool:
	var q:Array=sim._v5_state.get("yj4_fa_jobs",[])
	while not q.is_empty():
		var job:Array=q.pop_front()
		if _has(sim,int(job[0]),FA) and _alive(sim,int(job[1])):
			F.start(sim,FRAME,int(job[0]),FA,"grace",{"peer":int(job[1])})
			return true
	return false

static func _price(sim,a:int)->int:
	var p:Dictionary=sim._players[a]
	return 1+int(p.get("yj4_dan_paid",0)) if int(p.get("yj4_dan_epoch",-1))==F.epoch(sim) else 1

static func _reach(sim,a:int,t:int,cost:Array)->bool:
	if a==t or not _alive(sim,t) or (_price(sim,a)<=2 and L.he(sim,t).is_empty()):return false
	var p:Dictionary=sim._players[a]
	var weapon:="" if int(p.get("weapon",-1)) in cost else String(sim._equipment(a,"weapon"))
	var spend_mount:bool=int(p.get("offensive_mount",-1)) in cost or int(p.get("combined_mount",-1)) in cost
	return sim._native_attack_contains(a,t,sim._distance(a,t,spend_mount)<=sim._attack_reach(a,weapon))

static func _can_pay(sim,a:int,selected:Array,available:Array,n:int)->bool:
	if selected.size()>n or available.size()<n:return false
	# Only the weapon and outbound mounts can invalidate the attack range when paid. Do not enumerate the hand powerset.
	var gear:Array=[]
	for slot:String in ["weapon","offensive_mount","combined_mount"]:
		var id:=int(sim._players[a].get(slot,-1))
		if id>=0 and id in available and id not in selected and id not in gear:gear.append(id)
	var neutral:=available.size()-selected.size()-gear.size()
	for mask in range(1<<gear.size()):
		var plan:Array=selected.duplicate()
		for i in gear.size():
			if mask & (1<<i):plan.append(gear[i])
		if plan.size()>n or plan.size()+neutral<n:continue
		for t:int in L.seats(sim,a,false):
			if _reach(sim,a,t,plan):return true
	return false

static func _ding_price(sim,a:int,key:=DING)->Array:
	if key==JIE_DING:
		var counts:Dictionary=sim._hero_turn.get("j17_ding_types_"+str(a),{})
		return F.payables(sim,a).filter(func(id:int)->bool:return int(counts.get(Cat.category(sim._cards[id].type),0))==0)
	return F.payables(sim,a).filter(func(id:int)->bool:return id in sim._players[a].hand and Cat.category(sim._cards[id].type) not in _types(sim,a))

static func _ding_targets(sim,a:int,key:=DING)->Array:
	if key==JIE_DING:
		var used:Array=sim._hero_turn.get("j17_ding_wins_"+str(a),[])
		return L.seats(sim,a).filter(func(t:int)->bool:return t not in used)
	var marks:Array=sim._hero_turn.get("yj4_ding_wins_"+str(a),[])
	return L.seats(sim,a).filter(func(t:int)->bool:return t not in marks and int(sim._players[t].hp)<int(sim._players[t].max_hp))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._native_batch05() and _has(sim,a,JIE_DING) and not _ding_price(sim,a,JIE_DING).is_empty() and not _ding_targets(sim,a,JIE_DING).is_empty():
		opts.append(F.root(sim,PLAY,JIE_DING,"定品：弃置本回合未使用／弃置过的类型，令一名角色判定"))
	if _has(sim,a,DING) and not _ding_price(sim,a).is_empty() and not _ding_targets(sim,a).is_empty():
		opts.append(F.root(sim,PLAY,DING,"定品：弃置本回合未使用或弃置过的类别"))
	if _has(sim,a,DAN) and _can_pay(sim,a,[],F.payables(sim,a),_price(sim,a)):
		opts.append(F.root(sim,PLAY,DAN,"胆守：弃置 %d 张牌"%_price(sim,a)))

static func open(sim,a:int,key:String)->void:
	F.start(sim,FRAME,a,key,"ding_price" if key in [DING,JIE_DING] else "dan_price",{"paid":[],"n":_price(sim,a)})

static func _zones(sim,a:int,t:int)->Array:
	return sim._zone_choices(t,false,a)

static func _pick_zone(sim,f:Dictionary,a:int,t:int,action:String)->Array[Dictionary]:
	var opts:Array[Dictionary]=[]
	for z:Dictionary in _zones(sim,a,t):
		var hidden:bool=z.action=="hidden"
		if f.effect in [PO, JIE_PO] and not hidden and not AE.payable(sim,t,int(z.card)):continue
		var op:=F.choice(sim,f,action,"一张暗手牌" if hidden else F.C.card_name(String(z.effective)),int(z.card),t)
		op.zone=z.action
		opts.append(op)
	return opts

static func _material(sim,t:int,op:Dictionary)->int:
	if not _alive(sim,t):return -1
	if op.zone=="hidden":
		var ids:Array=sim._players[t].hand
		return -1 if ids.is_empty() else int(ids[sim._rng.pick(ids.size())])
	var id:=int(op.card)
	return id if id>=0 and int(sim._players[t].get(String(op.zone).trim_prefix("remove_"),-1))==id else -1

static func _cheng_targets(sim,a:int,n:int)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:return L.he(sim,t).size()>=n and not _zones(sim,a,t).is_empty())

static func specified(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	if not _alive(sim,a):return false
	if f.effect == "sha":
		for key: String in [PO, JIE_PO]:
			if key == JIE_PO and not sim._native_batch05():continue
			if key == PO and (sim._active != a or sim._phase != "play"):continue
			if not _has(sim, a, key):continue
			var flag := "yj4_po_asked" if key == PO else "b5_po_asked"
			var asked: Array = f.get(flag, [])
			for t: int in sim._native_declared_targets(f):
				if t in asked or not _alive(sim,t) or int(sim._players[t].hp)<=0 or _zones(sim,a,t).is_empty():continue
				asked.append(t)
				f[flag] = asked
				F.start(sim, FRAME, a, key, "capture", {"peer":t,"n":int(sim._players[t].hp),"stored":0})
				return true
	if f.get("delay_resolution",false) or f.get("sp4_cheng_asked",false) or Cat.category(String(f.effect))!=1 or not _has(sim,a,CHENG):return false
	var targets:Array=sim._native_declared_targets(f)
	if targets.is_empty() or a in targets:return false
	f.sp4_cheng_asked=true
	var n:=int(sim._players[a].get("sp4_zhang_count",1))
	if _cheng_targets(sim,a,n).is_empty():return false
	var ids:Array=f.get("materials",[int(f.get("material",-1))])
	var color:=""
	if ids.size()==1 and int(ids[0])>=0:color="red" if F.C.is_red(Wu.suit(sim,a,int(ids[0]))) else "black"
	F.start(sim,FRAME,a,CHENG,"cheng_target",{"threshold":n,"color":color})
	return true

static func cleanup(sim,t:int,restore:bool)->void:
	_restore_pile(sim, t, restore, PO)
	if sim._native_batch05():_restore_pile(sim, t, restore, JIE_PO)

static func _restore_pile(sim,t:int,restore:bool,key:String)->void:
	var pile:=L.pile(sim,t,key)
	if pile.is_empty():return
	var ids:Array=pile.duplicate()
	pile.clear()
	if restore and _alive(sim,t):
		sim._gain_hand_many(t,ids,key)
		sim._native_sp4_after_gain(t,ids.size())
		sim._emit("gain",{"actor":t,"skill":key,"amount":ids.size()})
		L.pile_changed(sim,true)
	else:
		for id:int in ids:sim._to_discard(id)

static func turn_end(sim)->void:
	for p:Dictionary in sim._players:cleanup(sim,int(p.id),true)

static func _equip_count(sim, seat: int) -> int:
	var n := 0
	for slot: String in sim._equip_slots():
		if int(sim._players[seat].get(slot, -1)) >= 0:n += 1
	return n

static func boost_jie(sim, f: Dictionary) -> void:
	var a := int(f.source)
	var t := int(f.target)
	if f.effect != "sha" or f.has("chain_from") or f.get("hero_damage_transfer", false) or f.get("b5_po_damage", false):return
	f.b5_po_damage = true
	if not _has(sim, a, JIE_PO) or not _alive(sim, t):return
	if sim._players[t].hand.size() <= sim._players[a].hand.size() and _equip_count(sim, t) <= _equip_count(sim, a):
		f.amount = int(f.get("amount", 1)) + 1
		L.skill(sim, a, JIE_PO)

static func outgoing(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	var t:=int(f.target)
	if f.effect!="sha" or f.has("chain_from") or f.get("yj4_qian_asked",false) or not _has(sim,a,QIAN) or sim._distance(a,t)!=1:return false
	f.yj4_qian_asked=true
	F.start(sim,FRAME,a,QIAN,"qian",{"peer":t,"ref":int(f.id)})
	return true

static func judged(sim,parent:Dictionary,t:int,face:int,taken:bool)->void:
	var key:=String(parent.effect)
	var a:=int(parent.source)
	var suit:=Wu.suit(sim,t,face,true,true) if face>=0 else ""
	F.close(sim)
	if face<0:return
	sim._emit("judge",{"actor":t,"effect":key,"shown":Wu.face(sim,t,face,true)})
	if not taken:sim._to_discard(face,suit,true)
	if key==QIAN:
		if suit=="heart" or sim._frames.is_empty():return
		var original:Dictionary=sim._frames.back()
		if int(original.id)!=int(parent.ref):return
		F.close(sim)
		sim._emit("damage_prevented",{"actor":a,"target":parent.peer,"skill":key,"card":"sha"})
		if _alive(sim,int(parent.peer)):Cap.max_hp(sim,int(parent.peer),-1,key,a)
	elif key==JIE_DING:
		if suit=="heart":
			# Only discount this paid card; another use/discard during the judgment still counts.
			var counts:Dictionary=sim._hero_turn.get("j17_ding_types_"+str(a),{})
			var typ:=int(parent.price_type)
			if counts.has(typ):counts[typ]=maxi(0,int(counts[typ])-1)
		elif suit=="diamond":
			if _alive(sim,a):R._flip(sim,a,key)
		elif suit in ["spade","club"]:
			var wins:Array=sim._hero_turn.get("j17_ding_wins_"+str(a),[])
			if t not in wins:wins.append(t)
			sim._hero_turn["j17_ding_wins_"+str(a)]=wins
			if _alive(sim,t):sim._draw(t,clampi(int(sim._players[t].hp),0,3),[],key)
	elif key==DING:
		if F.C.is_red(suit):
			if _alive(sim,a):R._flip(sim,a,DING)
		else:
			var marks:Array=sim._hero_turn.get("yj4_ding_wins_"+str(a),[])
			marks.append(t)
			sim._hero_turn["yj4_ding_wins_"+str(a)]=marks
			if _alive(sim,t):sim._draw(t,maxi(0,int(sim._players[t].max_hp)-int(sim._players[t].hp)))

static func after_damage(sim,f:Dictionary)->bool:
	# Cardlessness is determined by the cause, not by material -1: a virtual duel/sha is still a game card.
	if Cat.category(String(f.effect))>=0:return false
	var owners:Array=f.get("sp4_wang_asked",[])
	for a:int in [int(f.source),int(f.target)]:
		if a in owners or not _has(sim,a,WANG):continue
		owners.append(a)
		f.sp4_wang_asked=owners
		F.start(sim,FRAME,a,WANG,"silence")
		return true
	return false

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	var owner:=a
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"capture":
			if int(f.stored)>=int(f.n) or not _alive(sim,t):
				F.close(sim)
				return
			opts=_pick_zone(sim,f,a,t,"yj4_strat_hide")
			optional=true
			hint="破军：扣置目标的牌，或结束选择"
		"dan_price":
			for id:int in F.payables(sim,a):
				if id not in f.paid and not _can_pay(sim,a,f.paid+[id],F.payables(sim,a),int(f.n)):continue
				var op:=F.card_option(sim,f,"yj4_strat_pay",id)
				op.selected=id in f.paid
				opts.append(op)
			if f.paid.size()==int(f.n):
				for peer:int in L.seats(sim,a,false):
					if _reach(sim,a,peer,f.paid):opts.append(F.peer_option(sim,f,"yj4_dan_commit",peer))
			optional=true
			hint="胆守：先选足费用，再选择支付后仍在攻击范围内的目标"
		"dan_strip","cheng_strip":
			opts=_pick_zone(sim,f,a,t,"yj4_strat_strip")
			optional=f.effect==CHENG
			hint="弃置目标的一张牌"
		"dan_give":
			owner=t
			for id:int in L.he(sim,t):
				if AE.payable(sim,t,id):opts.append(F.card_option(sim,f,"yj4_strat_give",id))
			hint="胆守：选择交给技能使用者的牌"
		"dan_result":
			if not _alive(sim,t) or not _alive(sim,a):
				F.close(sim)
				return
			match int(f.n):
				1:f.step="dan_strip"
				2:f.step="dan_give"
				3:
					F.close(sim)
					F.damage(sim,a,t,DAN)
				_:
					F.close(sim)
					sim._draw(a,2)
					if _alive(sim,t):sim._draw(t,2)
			return
		"ding_price":
			optional=true
			for id:int in _ding_price(sim,a,String(f.effect)):opts.append(F.card_option(sim,f,"yj4_strat_price",id))
			hint="定品：选择要弃置的牌" if f.effect==JIE_DING else "定品：选择要弃置的手牌"
		"ding_target":
			optional=true
			for peer:int in _ding_targets(sim,a,String(f.effect)):opts.append(F.peer_option(sim,f,"yj4_ding_target",peer))
			hint="定品：选择判定者" if f.effect==JIE_DING else "定品：选择已受伤的判定者"
		"qian":
			optional=true
			opts.append(F.choice(sim,f,"yj4_qian_judge","潜袭：进行判定",-1,t))
			hint="若非红桃，防止本次伤害并令该目标减1点体力上限"
		"grace":
			optional=true
			opts.append(F.choice(sim,f,"yj4_grace_draw","法恩：令其摸一张牌",-1,t))
			hint="法恩"
		"cheng_target":
			optional=true
			for peer:int in _cheng_targets(sim,a,int(f.threshold)):opts.append(F.peer_option(sim,f,"sp4_cheng_target",peer))
			hint="惩凶：选择牌数足够的其他角色"
		"silence":
			optional=true
			opts.append(F.choice(sim,f,"sp4_wang_draw","摸一张，令当前回合角色非锁定技失效",-1,sim._active))
			hint="妄专"
	F.ask(sim,f,owner,opts,optional,ASK,hint)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	var id:=int(op.card)
	var t:=int(op.target)
	var owner:=int(f.source)
	match String(op.action):
		"pass":F.close(sim)
		"yj4_strat_hide":
			var key := String(f.effect)
			id=_material(sim,t,op)
			if id<0:return
			if not AE.payable(sim,t,id):return
			if int(f.stored)==0:L.skill(sim,a,key)
			var lion:bool=sim._take(t,id,op.zone!="hidden")
			var pile:=L.pile(sim,t,key)
			pile.append(id)
			L._assign(sim,t,key,pile)
			L.pile_changed(sim,false)
			f.stored=int(f.stored)+1
			sim._emit("general_store",{"actor":t,"source":a,"skill":key,"pile":key,"amount":1})
			if lion:sim._heal(t,t,"baiyin")
		"yj4_strat_pay":
			if id in f.paid:f.paid.erase(id)
			else:f.paid.append(id)
		"yj4_dan_commit":
			if not _reach(sim,a,t,f.paid) or not f.paid.all(func(v:int)->bool:return v in F.payables(sim,a)):return
			f.peer=t
			f.step="dan_result"
			sim._players[a].yj4_dan_epoch=F.epoch(sim)
			sim._players[a].yj4_dan_paid=int(f.n)
			L.skill(sim,a,DAN)
			sim._native_move_begin(a)
			for price:int in f.paid:sim._discard_held(a,price,DAN)
			sim._native_move_end()
		"yj4_strat_strip":
			id=_material(sim,t,op)
			F.close(sim)
			if id<0:return
			var color:="red" if F.C.is_red(Wu.suit(sim,t,id)) else "black"
			sim._discard_held(t,id,String(f.effect),false,false,a)
			if f.effect==CHENG and id in sim._discard and color==String(f.color):F.damage(sim,a,t,CHENG)
		"yj4_strat_give":
			F.close(sim)
			L.give(sim,a,owner,id,DAN)
		"yj4_strat_price":
			f.price=id
			f.step="ding_target"
		"yj4_ding_target":
			var key:=String(f.effect)
			if int(f.price) not in _ding_price(sim,a,key) or t not in _ding_targets(sim,a,key):F.close(sim);return
			f.price_type=Cat.category(sim._cards[int(f.price)].type)
			L.skill(sim,a,key)
			f.step="judging"
			sim._discard_held(a,int(f.price),key)
			sim._begin_variant_judge(t,DJ)
		"yj4_qian_judge":
			L.skill(sim,a,QIAN)
			f.step="judging"
			sim._begin_variant_judge(a,QJ)
		"yj4_grace_draw":
			F.close(sim)
			L.skill(sim,a,FA)
			sim._draw(t,1)
		"sp4_cheng_target":
			L.skill(sim,a,CHENG)
			f.peer=t
			f.step="cheng_strip"
		"sp4_wang_draw":
			F.close(sim)
			L.skill(sim,a,WANG)
			sim._draw(a,1)
			if _alive(sim,sim._active):
				sim._players[sim._active].v5_nonlocked_off=sim._turn
				sim._emit("skills_disabled",{"actor":a,"target":sim._active,"skill":WANG,"until_turn":sim._turn})
