extends RefCounted
## JieYanZhu / JieXingXue and JieAnGuo. The shared lord skill 744 remains a passive range rule.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const R := preload("res://rules/pc_native_yijiang_rulers.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const FRAME := "jie5_household"
const ASK := "pc_native_jie5_household_choice"
const YAN := "jie5_yanzhu"
const XUE := "jie5_xingxue"
const AN := "jie5_anguo"

static func equips(sim,t:int)->Array:
	return F.L.he(sim,t).filter(func(id:int)->bool:return id not in sim._players[t].hand)

static func can_surrender(sim,t:int)->bool:
	var eq:=equips(sim,t)
	return not eq.is_empty() and eq.all(func(id:int)->bool:return G.AE.payable(sim,t,id))

static func holders(sim,t:int)->Array[int]:
	var owners:Array[int]=[]
	if t<0 or not R.live(sim,t):return owners
	for a:int in F.L.seats(sim,t):
		if sim._players[a].get("j19_an_holder",-1)==t and R._has(sim,a,AN):owners.append(a)
	return owners

static func eligible(sim,a:int,initial:bool)->Array:
	var history:Array=sim._v5_state.get("j19_an_history",[])
	return F.L.seats(sim,a,false).filter(func(t:int)->bool:return initial or t not in history)

static func setup(sim)->bool:
	for a:int in F.L.seats(sim,sim._active):
		if not R._has(sim,a,AN) or sim._players[a].get("j19_an_started",false):continue
		sim._players[a].j19_an_started=true
		if not eligible(sim,a,true).is_empty():
			F.start(sim,FRAME,a,AN,"grant")
			return true
	return false

static func play_open(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if not R._has(sim,a,AN) or not R.live(sim,int(p.get("j19_an_holder",-1))) or p.get("j19_an_phase",-1)==F.epoch(sim) or eligible(sim,a,false).is_empty():return false
	p.j19_an_phase=F.epoch(sim)
	F.start(sim,FRAME,a,AN,"move")
	return true

static func mark(sim,a:int,t:int,reason:String)->void:
	var p:Dictionary=sim._players[a]
	var old:=int(p.get("j19_an_holder",-1))
	if old>=0:sim._emit("skill_mark",{"actor":a,"target":old,"skill":AN,"removed":true,"reason":reason})
	p.erase("j19_an_holder")
	if t<0:return
	var history:Array=sim._v5_state.get("j19_an_history",[])
	if t not in history:history.append(t)
	sim._v5_state.j19_an_history=history
	p.j19_an_holder=t
	sim._emit("skill_mark",{"actor":a,"target":t,"skill":AN})

static func activated(sim,a:int,index:int)->void:
	# MediaPlayer:1750: 1115: only spellIndex 4 selects sound time 2.
	sim._emit("skill",{"actor":a,"skill":AN,"native_sound_time":2 if index==4 else 1})

static func prevent(sim,f:Dictionary,n:int)->bool:
	var a:=int(f.target)
	if not R._has(sim,a,AN) or n<1 or n<int(sim._players[a].hp) or not R.live(sim,int(sim._players[a].get("j19_an_holder",-1))) or not holders(sim,int(f.source)).is_empty():return false
	activated(sim,a,3)
	sim._emit("damage_prevented",{"actor":f.source,"target":a,"card":f.effect,"skill":AN})
	F.close(sim)
	return true

static func dying(sim,f:Dictionary,t:int)->bool:
	if not R.live(sim,t) or int(sim._players[t].hp)>0:return false
	var owners:=holders(sim,t)
	if owners.is_empty():return false
	# Consume on this dying entry, before healing or the owner's HP cost can dispatch other events.
	f.j19_an_owners=owners.duplicate()
	for a:int in owners:mark(sim,a,-1,"dying")
	F.start(sim,FRAME,int(owners[0]),AN,"rescue",{"peer":t,"owners":owners})
	return true

static func before_death(sim,t:int)->void:
	for p:Dictionary in sim._players:
		var a:=int(p.id)
		if p.has("j19_an_holder") and (a==t or int(p.j19_an_holder)==t):mark(sim,a,-1,"death")

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	var opts:Array[Dictionary]=[]
	var who:=a
	var optional:=false
	var hint:=""
	match String(f.step):
		"grant","move":
			if not R.live(sim,a):F.close(sim);return
			for s:int in eligible(sim,a,f.step=="grant"):opts.append(F.peer_option(sim,f,"j19_mark",s))
			optional=f.step=="move";hint="安国：选择获得标记的其他角色"
		"yan":
			if not R.live(sim,a) or not R.live(sim,t):F.close(sim);return
			who=t
			if can_surrender(sim,t):opts.append(F.choice(sim,f,"j19_equips","交出所有装备，升级兴学"))
			if not sim._zone_choices(t,true,a).is_empty():opts.append(F.choice(sim,f,"j19_allow","令孙休获得区域内的一张牌"))
			hint="宴诛：由被指定者选择"
		"take":
			if not R.live(sim,a) or not R.live(sim,t):F.close(sim);return
			for z:Dictionary in sim._zone_choices(t,true,a):
				var o:=F.choice(sim,f,"j19_zone","手牌（牌面不可见）" if z.action=="hidden" else F.C.card_name(z.effective),int(z.card),t)
				o.zone_action=z.action;o.id+=":"+str(z.action);opts.append(o)
			hint="宴诛：选择对方的手牌、装备或判定牌"
		"rescue":
			if f.owners.is_empty():F.close(sim);return
			a=int(f.owners.pop_front());f.source=a
			if not R.live(sim,a) or not R.live(sim,t):return
			activated(sim,a,4)
			f.step="cost"
			if int(sim._players[t].hp)<1:sim._heal(a,t,AN,1-int(sim._players[t].hp))
			return
		"cost":
			if not R.live(sim,a) or not R.live(sim,t):f.step="rescue";return
			if int(sim._players[a].hp)>1:opts.append(F.choice(sim,f,"j19_lose_hp","失去体力至1点"))
			if int(sim._players[a].max_hp)>1:opts.append(F.choice(sim,f,"j19_lose_max","减少体力上限至1点"))
			if opts.is_empty():f.step="shield";return
			hint="安国：选择代价"
		"shield":
			f.step="rescue"
			if R.live(sim,t):sim.Shi._shield(sim,t,1,AN)
			return
	F.ask(sim,f,who,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var owner:=int(f.source)
	var t:=int(f.get("peer",-1))
	match String(o.action):
		"pass":F.close(sim)
		"j19_mark":
			var first:bool=f.step=="grant"
			F.close(sim);activated(sim,a,1 if first else 2);mark(sim,a,int(o.target),"grant" if first else "move")
		"j19_equips":
			F.close(sim)
			if not can_surrender(sim,t):return
			var all_equips:=equips(sim,t)
			if G.send(sim,t,owner,all_equips,YAN)>0:
				sim._players[owner].j19_yan_lost=true
				sim._emit("skill_lost",{"actor":owner,"skill":YAN,"upgraded":XUE})
		"j19_allow":f.step="take"
		"j19_zone":
			F.close(sim);sim._snatch_card(owner,t,{"action":o.zone_action,"card":o.card,"target":t},YAN)
		"j19_lose_hp":
			f.step="shield";F.L.CV.lose_hp(sim,a,int(sim._players[a].hp)-1,AN)
		"j19_lose_max":
			f.step="shield";sim.DivineAwake.max_hp(sim,a,1-int(sim._players[a].max_hp),AN)
