extends RefCounted
## 起刘宏：授予的是手杀飞扬/跋扈（10006、10007），不是其它同名玩法的变体。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const R := preload("res://content/pc_hero_batch01.gd")
const FRAME := "b4_jsrg_court"
const ASK := "pc_native_sp4_court_choice"
const PLAY := "pc_native_sp4_court_play"
const SHEN := "jsrg_shenchong"
const JU := "jsrg_julian"
const FEI := "jsrg_feiyang_10006"
const BAH := "jsrg_bahu_10007"

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if not sim._has_skill(a,SHEN) or sim._players[a].has("sp4_shen_grantee"):return
	for t:int in L.seats(sim,a,false):
		var o:=F.root(sim,PLAY,SHEN,"慎宠："+String(sim._hero_profile(sim._players[t].hero).name))
		o.target=t
		o.id+=":"+str(t)
		opts.append(o)

static func grant(sim,a:int,t:int)->void:
	if t==a or not sim._present(t) or not sim._has_skill(a,SHEN) or sim._players[a].has("sp4_shen_grantee"):return
	sim._players[a].sp4_shen_grantee=t
	sim._emit("skill",{"actor":a,"skill":SHEN,"target":t})
	Turn.add_skill(sim,t,FEI,SHEN)
	Turn.add_skill(sim,t,BAH,SHEN)

static func lost(p:Dictionary,key:String)->bool:
	return key in p.get("sp4_shen_lost",[]) and key not in p.get("hero_gained",[])

static func death(sim,giver:int)->void:
	var left:Dictionary=sim._players[giver]
	if not left.has("sp4_shen_grantee") or left.get("sp4_shen_taken",false):return
	left.sp4_shen_taken=true
	var target:=int(left.sp4_shen_grantee)
	if not sim._present(target):return
	var p:Dictionary=sim._players[target]
	var keys:Array=sim._hero_profile(p.hero).skills.duplicate()
	for k:Variant in p.get("hero_gained",[])+p.get("b89_keys",[])+[p.get("avatar_ability","")]:
		if k!="" and k not in keys:keys.append(k)
	for sheet:Dictionary in [R.SPELLS,R.Batch02.SPELLS,R.Batch03.SPELLS,R.Batch04.SPELLS,R.Batch04.AUX_SPELLS]:
		for row:Array in sheet.values():
			var k:=String(row[0])
			if k not in keys and sim._has_skill(target,k,true):keys.append(k)
	var removed:Array=p.get("sp4_shen_lost",[]).duplicate()
	for k:Variant in keys:
		if k not in removed:removed.append(k)
	p.sp4_shen_lost=removed
	p.hero_gained=[]
	p.b89_keys=[]
	sim._emit("skills_lost",{"actor":target,"target":giver,"skills":keys,"reason":SHEN})
	sim._native_move_begin()
	for id:int in p.hand.duplicate():
		if id in p.hand:sim._discard_held(target,id,SHEN)
	sim._native_move_end()

static func prepare(sim,a:int)->bool:
	if not sim._has_skill(a,BAH) or sim._hero_turn.get("sp4_bahu_prepare",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_bahu_prepare=F.epoch(sim)
	L.skill(sim,a,BAH)
	sim._draw(a,1)
	return true

static func judge_open(sim,a:int)->bool:
	if not sim._has_skill(a,FEI) or sim._hero_turn.get("sp4_fei_phase",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_fei_phase=F.epoch(sim)
	if sim._players[a].judgment.is_empty() or _hand_cost(sim,a).size()<2:return false
	F.start(sim,FRAME,a,FEI,"cost",{"picked":[]})
	return true

static func _hand_cost(sim,a:int)->Array:
	return sim._native_sp_discard_cards(a,sim._players[a].hand)

static func _eligible(sim,a:int,lord:int)->bool:
	return lord!=a and sim._present(a) and sim._present(lord) and sim._effective_faction(a)=="群" and sim._native_lord_eligible(lord,JU)

static func _count(sim,a:int,lord:int)->int:
	var p:Dictionary=sim._players[a]
	return int(p.get("sp4_ju_counts",{}).get(str(lord),0)) if p.get("sp4_ju_turn",-1)==sim._turn else 0

static func drawn(sim,a:int,origin:String)->void:
	if origin==JU or sim._phase in ["setup","finished"] or (sim._active==a and sim._phase=="draw") or not sim._present(a) or sim._effective_faction(a)!="群":return
	var pending:Array=sim._v5_state.get("sp4_ju_queue",[])
	for lord:int in sim._native_lord_seats(JU):
		if _eligible(sim,a,lord) and _count(sim,a,lord)<2:pending.append([a,lord,sim._turn])
	if not pending.is_empty():sim._v5_state.sp4_ju_queue=pending

static func flush(sim)->bool:
	var pending:Array=sim._v5_state.get("sp4_ju_queue",[])
	while not pending.is_empty():
		var e:Array=pending.pop_front()
		var a:=int(e[0])
		var lord:=int(e[1])
		if int(e[2])==sim._turn and _eligible(sim,a,lord) and _count(sim,a,lord)<2:
			F.start(sim,FRAME,lord,JU,"extra_draw",{"beneficiary":a})
			return true
	return false

static func end_phase(sim,a:int)->bool:
	if not sim._native_lord_eligible(a,JU) or sim._hero_turn.get("sp4_ju_end",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_ju_end=F.epoch(sim)
	var peers:Array=L.seats(sim,a,false).filter(func(t:int)->bool:return _eligible(sim,t,a) and not sim._players[t].hand.is_empty())
	if peers.is_empty():return false
	F.start(sim,FRAME,a,JU,"collect",{"peers":peers})
	return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	var optional:=false
	var tip:=""
	match String(f.step):
		"cost":
			optional=true
			for id:int in _hand_cost(sim,a):
				if id not in f.picked:opts.append(F.card_option(sim,f,"sp4_court_cost",id))
			tip="飞扬：弃置两张手牌后移除一张判定牌"
		"remove":
			for row:Dictionary in sim._players[a].judgment:
				var o:=F.card_option(sim,f,"sp4_court_remove",int(row.id))
				o.shown=sim._judgment_face(int(row.id),sim._pending_effect(row))
				o.label=F.C.card_name(String(o.shown.type))
				opts.append(o)
		"extra_draw":
			a=int(f.beneficiary)
			optional=true
			opts.append(F.choice(sim,f,"sp4_court_draw","聚敛：摸一张牌"))
		"collect":
			optional=true
			opts.append(F.choice(sim,f,"sp4_court_collect","获得其他群势力角色各一张手牌"))
		"take":
			if f.peers.is_empty() or not sim._present(a):
				F.close(sim)
				return
			var t:=int(f.peers.pop_front())
			if _eligible(sim,t,a) and not sim._players[t].hand.is_empty():sim._snatch_card(a,t,sim._opt("hidden",-1,t),JU)
			return
	F.ask(sim,f,a,opts,optional,ASK,tip)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	match String(op.action):
		"pass":F.close(sim)
		"sp4_court_cost":
			f.picked.append(int(op.card))
			if f.picked.size()==2:
				var available:=_hand_cost(sim,a)
				if not f.picked.all(func(id:int)->bool:return id in available) or sim._players[a].judgment.is_empty():
					F.close(sim)
					return
				f.step="remove"
				L.skill(sim,a,FEI)
				sim._native_move_begin()
				for id:int in f.picked:sim._discard_held(a,id,FEI)
				sim._native_move_end()
		"sp4_court_remove":
			F.close(sim)
			sim._remove_judgment(a,int(op.card),FEI,a)
		"sp4_court_draw":
			var lord:=int(f.source)
			F.close(sim)
			if not _eligible(sim,a,lord) or _count(sim,a,lord)>=2:return
			var p:Dictionary=sim._players[a]
			if p.get("sp4_ju_turn",-1)!=sim._turn:
				p.sp4_ju_turn=sim._turn
				p.sp4_ju_counts={}
			p.sp4_ju_counts[str(lord)]=_count(sim,a,lord)+1
			var cue:={"actor":lord,"skill":JU,"target":a}
			if sim._native_batch05():cue.native_sound_time=1
			sim._emit("skill",cue)
			var receipt:Array[int]=[]
			sim._draw(a,1,receipt,JU)
		"sp4_court_collect":
			if sim._native_batch05():
				sim._emit("skill",{"actor":a,"skill":JU,"native_sound_time":2})
			else:L.skill(sim,a,JU)
			f.step="take"
