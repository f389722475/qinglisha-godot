extends RefCounted
## 将星 522 / 525。威风按声明时的第一张牌记账，结算完才给惧；知略先付体力，再执行移动或摸牌出杀。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const T := preload("res://rules/pc_native_turn_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const FRAME := "b5_star_vanguard"
const ASK := "pc_native_star5_vanguard_choice"
const PLAY := "pc_native_star5_plan_play"
const FEAR := "star_weifeng"
const PLAN := "star_zhilve"
const NAMES := ["sha","huogong","nanman","wanjian","juedou"]

static func used(sim,e:Dictionary)->void:
	var a:=int(e.actor)
	if a!=sim._active or sim._phase!="play" or e.card not in NAMES or not sim._has_skill(a,FEAR):return
	var p:Dictionary=sim._players[a]
	if p.get("b10_wei_epoch",-1)==F.epoch(sim):return
	p.b10_wei_epoch=F.epoch(sim)
	for n:int in range(sim._frames.size()-1,-1,-1):
		var c:Dictionary=sim._frames[n]
		if c.kind=="card" and c.source==a and c.effect==e.card:
			c.b10_first=true
			return

static func finished(sim,c:Dictionary)->void:
	if not c.get("b10_first",false) or c.has("b73_all_canceled"):return
	var a:=int(c.source)
	if not sim._present(a) or not sim._has_skill(a,FEAR):return
	var targets:Array=c.get("b73_final_targets",sim._native_declared_targets(c))
	var peers:=targets.filter(func(t:int)->bool:return _markable(sim,a,t))
	if not peers.is_empty():F.start(sim,FRAME,a,FEAR,"mark",{"peers":peers,"name_key":String(c.effect)})

static func _markable(sim,a:int,t:int)->bool:
	return t!=a and t>=0 and sim._present(t) and not sim._players[t].has("b10_fear")

static func clear(sim,a:int)->void:
	if not sim._players[a].erase("b10_wei_set"):return
	for p:Dictionary in sim._players:
		if int(p.get("b10_fear",{}).get("owner",-1))==a:p.erase("b10_fear")

static func damage(sim,h:Dictionary)->bool:
	var t:=int(h.target);var p:Dictionary=sim._players[t]
	if not p.has("b10_fear") or h.get("b10_wei_resolved",false):return false
	var mark:Dictionary=p.b10_fear;var a:=int(mark.owner)
	if not sim._present(a) or not sim._has_skill(a,FEAR):return false
	h.b10_wei_resolved=true;p.erase("b10_fear");L.skill(sim,a,FEAR)
	sim._emit("mark_removed",{"actor":a,"target":t,"skill":FEAR,"name":mark.card})
	if h.effect==mark.card:
		h.amount=int(h.get("amount",1))+1
	elif not G.transferable(sim,t).is_empty():
		F.start(sim,FRAME,a,FEAR,"claim",{"target":t});return true
	return false

static func project(sim,seat:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[seat]
	if p.has("b10_fear"):state.weifeng=p.b10_fear.duplicate()

static func limit(sim,a:int)->int:
	return int(sim._players[a].get("b10_plan_turn",-1)==sim._turn)

static func _victims(sim,a:int)->Array:
	if sim._native_no_more_uses(a) or sim._native_sha_forbidden(a):return []
	return L.seats(sim,a,false).filter(func(t:int)->bool:return sim._native_sp_raid_target_ok(a,t))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if not sim._has_skill(a,PLAN) or sim._players[a].hp<1 or sim._hero_turn.used.get(PLAN,-1)==F.epoch(sim):return
	if not T._field_moves(sim,PLAN).is_empty():opts.append(sim._opt(PLAY,-1,-1,"board",PLAN))
	if not _victims(sim,a).is_empty():opts.append(sim._opt(PLAY,-1,-1,"strike",PLAN))

static func play(sim,a:int,o:Dictionary)->void:
	sim._hero_turn.used[PLAN]=F.epoch(sim)
	sim._players[a].b10_plan_turn=sim._turn
	L.skill(sim,a,PLAN);F.start(sim,FRAME,a,PLAN,"board" if o.effective=="board" else "draw")
	L.CV.lose_hp(sim,a,1,PLAN)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var opts:Array[Dictionary]=[]
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"mark":
			for v:int in f.peers:
				if _markable(sim,a,v):opts.append(F.peer_option(sim,f,"b10_fear_mark",v))
			F.ask(sim,f,a,opts,false,ASK,"威风：选择这张牌结算后的一个无惧目标")
		"claim":
			var legal:=G.transferable(sim,t)
			var hand:=G.transferable(sim,t,true)
			for zone:Dictionary in sim._zone_choices(t,false,a):
				if zone.action=="hidden" and hand.is_empty():continue
				if zone.action!="hidden" and int(zone.card) not in legal:continue
				var q:=zone.duplicate();q.action="b10_fear_take";q.zone_op=zone;opts.append(q)
			F.ask(sim,f,a,opts,false,ASK,"威风：获得一张手牌或装备区的牌")
		"board":
			F.ask(sim,f,a,T._field_moves(sim,PLAN),false,ASK,"知略：移动一张场上的装备或延时锦囊")
		"draw":
			f.step="strike";sim._draw(a,1,[],PLAN)
		"strike":
			for v:int in _victims(sim,a):opts.append(F.peer_option(sim,f,"b10_plan_sha",v))
			F.ask(sim,f,a,opts,false,ASK,"知略：为不计次数的普通杀选一个目标")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(o.target);var stage:=String(f.step)
	F.close(sim)
	match stage:
		"mark":
			if _markable(sim,a,t):
				sim._players[t].b10_fear={"owner":a,"card":f.name_key};sim._players[a].b10_wei_set=true
				L.skill(sim,a,FEAR);sim._emit("mark",{"actor":a,"target":t,"name":f.name_key,"skill":FEAR})
		"claim":
			var zone:Dictionary=o.zone_op.duplicate()
			if zone.action=="hidden":zone.eligible_hand=G.transferable(sim,int(f.target),true)
			sim._snatch_card(a,int(f.target),zone,FEAR)
		"board":T.Board._move_field(sim,a,o)
		"strike":
			if t in _victims(sim,a):sim.Gear.begin_sha(sim,a,t,[],PLAN,false,[],false,0,"",-1,{"sp4_virtual_sha":true,"b4_cast_nature":true})
