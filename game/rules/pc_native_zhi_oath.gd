extends RefCounted
## 王甫赵累's 义 mark belongs to a specific donor. Snapshot both directions
## on actual damage, not on HP loss, prevention, or later mark relocation.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Gift := preload("res://rules/pc_native_zhi_gifts.gd")
const FRAME := "b5_zhi_oath"
const ASK := "pc_native_zhi5_oath_choice"
const YI := "zhi_xunyi"

static func setup(sim)->bool:
	for a:int in L.seats(sim,sim._lord):
		var p:Dictionary=sim._players[a]
		if not sim._has_skill(a,YI) or p.get("b5_yi_setup",false):continue
		p.b5_yi_setup=true
		if L.seats(sim,a,false).is_empty():continue
		F.start(sim,FRAME,a,YI,"initial")
		return true
	return false

static func committed(sim,f:Dictionary,source:int,target:int,n:int)->void:
	var jobs:Array=[]
	for a:int in L.seats(sim,target):
		var b:=int(sim._players[a].get("b5_yi_peer",-1))
		if b<0 or not sim._has_skill(a,YI) or not sim._present(b):continue
		for member:int in [a,b]:
			var partner:=b if member==a else a
			for point:int in n:
				if source==member and target!=partner:jobs.append([a,partner,true])
				if target==member and source!=partner:jobs.append([a,partner,false])
	if not jobs.is_empty():f.b5_yi_jobs=jobs

static func damaged(sim,f:Dictionary)->bool:
	var jobs:Array=f.get("b5_yi_jobs",[])
	while not jobs.is_empty():
		var job:Array=jobs.pop_front()
		var a:=int(job[0])
		var t:=int(job[1])
		if not sim._present(a) or not sim._present(t) or not sim._has_skill(a,YI):continue
		if job[2]:
			L.skill(sim,a,YI)
			sim._draw(t,1,[],YI)
			return true
		if not Gift.costs(sim,t).is_empty():
			L.skill(sim,a,YI)
			F.start(sim,FRAME,a,YI,"discard",{"target":t})
			return true
	return false

static func death(sim,killer:int,victim:int,reason:String)->bool:
	if reason=="possession":return false
	sim._players[victim].erase("b5_yi_peer")
	for a:int in L.seats(sim,victim,false):
		var p:Dictionary=sim._players[a]
		if p.get("b5_yi_peer",-1)!=victim:continue
		p.erase("b5_yi_peer")
		if not sim._has_skill(a,YI) or L.seats(sim,a,false).is_empty():continue
		F.start(sim,FRAME,a,YI,"relocate",{"killer":killer,"victim":victim,"reason":reason})
		return true
	return false

static func project(sim,t:int,out:Dictionary)->void:
	var owners:Array[int]=[]
	for a:int in L.seats(sim,t,false):
		if sim._players[a].get("b5_yi_peer",-1)==t:owners.append(a)
	if not owners.is_empty():out.xunyi_owners=owners

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	if f.step=="discard":
		var t:=int(f.target)
		for id:int in Gift.costs(sim,t):opts.append(F.card_option(sim,f,"b5_yi_discard",id))
		F.ask(sim,f,t,opts,false,ASK,"殉义：弃置一张牌")
	else:
		for t:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"b5_yi_peer",t))
		F.ask(sim,f,a,opts,f.step=="relocate",ASK,"殉义：选择获得义标记的其他角色")

static func apply(sim,who:int,op:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	F.close(sim)
	if op.action=="b5_yi_discard":
		sim._discard_held(who,int(op.card),YI)
		return
	if op.action=="b5_yi_peer":
		sim._players[a].b5_yi_peer=int(op.target)
		L.skill(sim,a,YI)
		sim._emit("skill_mark",{"actor":a,"target":int(op.target),"skill":YI,"mark":"义","amount":1})
	if f.step=="relocate":sim._after_death_skills(int(f.killer),int(f.victim),String(f.reason))
