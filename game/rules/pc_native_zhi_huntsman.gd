extends RefCounted
## 周处：装备在手里时是酒，置入装备区与从手里“使用装备”是两条不同路径。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const FRAME := "b5_zhi_huntsman"
const ASK := "pc_native_zhi5_hunt_choice"
const PLAY := "pc_native_zhi5_hunt_play"
const XIANG := "zhi_xianghai"
const CHU := "zhi_chuhai"
const ZHANG := "zhi_zhangming"

static func lost(p:Dictionary,skill:String)->bool:
	return skill==XIANG and p.get("b8_chu_terminal","")=="success"

static func _working(sim,a:int)->bool:
	return a>=0 and sim._present(a) and not sim._players[a].has("b8_chu_terminal") and sim._has_skill(a,CHU)

static func _slot(sim,id:int)->String:
	return String(F.C.definition(String(sim._cards[id].type)).get("kind",""))

static func is_wine(sim,a:int,id:int)->bool:
	return a>=0 and id>=0 and id in sim._players[a].hand and _slot(sim,id) in sim._equip_slots() and sim._has_skill(a,XIANG)

static func legal_form(sim,a:int,op:Dictionary,effect:String)->bool:
	var ids:Array=op.get("materials",[int(op.get("card",-1))])
	for id:int in ids:
		if is_wine(sim,a,id) and (effect!="jiu" or ids.size()!=1 or op.get("skill","")!=XIANG):return false
	return true

static func limit(sim,a:int)->int:
	var n:=0
	for p:Dictionary in sim._players:
		if p.id!=a and sim._present(int(p.id)) and sim._has_skill(int(p.id),XIANG):n-=1
	return n

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if not _working(sim,a) or sim._hero_turn.used.get(CHU,-1)==F.epoch(sim):return
	for t:int in L.seats(sim,a,false):
		# Choose the opponent before drawing. The skill does not require a starting hand of one's own.
		if not sim._players[t].hand.is_empty() and not sim._has_skill(t,"qianjie"):opts.append(sim._opt(PLAY,-1,t,CHU,CHU))

static func play(sim,a:int,o:Dictionary)->void:
	var t:=int(o.target)
	if not _working(sim,a) or not sim._present(t) or t==a or sim._players[t].hand.is_empty() or sim._has_skill(t,"qianjie"):return
	sim._hero_turn.used[CHU]=F.epoch(sim)
	sim._emit("skill",{"actor":a,"target":t,"skill":CHU,"native_sound_time":0})
	F.start(sim,FRAME,a,CHU,"compare",{"target":t})
	sim._draw(a,1,[],CHU)

static func bonus(sim,a:int)->int:
	return maxi(0,4-int(sim.SPMomentum.equip_count(sim,a)))

static func compared(sim,f:Dictionary,winner:int)->void:
	if f.effect!=CHU:return
	var a:=int(f.source)
	var t:=int(f.target)
	if not _working(sim,a):return
	if winner!=a:
		if int(f.b8_compare_rank)<=6:
			sim._players[a].b8_chu_terminal="failure"
			sim._emit("skill",{"actor":a,"skill":CHU,"native_sound_time":202})
		return
	var p:Dictionary=sim._players[a]
	if p.get("b8_chu_epoch",-1)!=F.epoch(sim):p.b8_chu_peers=[]
	p.b8_chu_epoch=F.epoch(sim)
	if t not in p.b8_chu_peers:p.b8_chu_peers.append(t)
	if sim._present(t) and not sim._players[t].hand.is_empty():F.start(sim,FRAME,a,CHU,"read",{"target":t})

static func equipped(sim,a:int)->void:
	if not _working(sim,a) or sim.SPMomentum.equip_count(sim,a)<3:return
	sim._players[a].b8_chu_terminal="success"
	sim._emit("skill",{"actor":a,"skill":CHU,"native_sound_time":201})
	var heal:=int(sim._players[a].max_hp)-int(sim._players[a].hp)
	if heal>0:sim._heal(a,a,CHU,heal)
	sim._emit("skill_lost",{"actor":a,"skill":XIANG,"reason":CHU})
	sim.NativeTurn.add_skill(sim,a,ZHANG,CHU)

static func _find(sim,accept:Callable)->int:
	for pile:Array in [sim._deck,sim._discard]:
		for id:int in pile:
			if accept.call(id):return id
	return -1

static func _detach(sim,id:int)->void:
	if id in sim._discard:sim._discard.erase(id);D._unmask(sim,id)
	else:sim._deck.erase(id)

static func _gather(sim,a:int,categories:Array,skill:String)->void:
	var ids:Array=[]
	for c:int in categories:
		var id:=_find(sim,func(i:int)->bool:return F.Cat.category(String(sim._cards[i].type))==c)
		if id<0:continue
		_detach(sim,id)
		ids.append(id)
	if ids.is_empty():return
	if skill==ZHANG:
		var p:Dictionary=sim._players[a]
		if p.get("b8_free_turn",-1)!=sim._turn:p.b8_free=[]
		p.b8_free_turn=sim._turn
		p.b8_free.append_array(ids)
	sim._gain_hand_many(a,ids,skill);sim._native_sp4_after_gain(a,ids.size())
	sim._emit("gain",{"actor":a,"amount":ids.size(),"skill":skill})

static func exempt(sim,a:int,id:int)->bool:
	var p:Dictionary=sim._players[a]
	return p.get("b8_free_turn",-1)==sim._turn and id in p.get("b8_free",[])

static func note_take(sim,a:int,id:int)->void:
	if a>=0 and id in sim._players[a].hand and sim._players[a].has("b8_free"):sim._players[a].b8_free.erase(id)

static func observe(sim,e:Dictionary)->void:
	if sim._frames.is_empty():return
	var c:Dictionary=sim._frames.back()
	var a:=int(e.actor)
	if c.kind=="card" and c.source==a and c.effect==e.card and not c.get("b8_liu_diamond",false) and c.get("b5_use_suit","")=="club" and sim._has_skill(a,ZHANG):
		c.v4_no_response=true
		L.skill(sim,a,ZHANG)

static func unanswerable_counter(sim,a:int,o:Dictionary)->bool:
	if not sim._has_skill(a,ZHANG):return false
	var ids:Array=o.get("materials",[int(o.get("card",-1))])
	return not ids.is_empty() and ids.all(func(i:int)->bool:return i>=0 and sim.Wu.suit(sim,a,i)=="club")

static func damaged(sim,hit:Dictionary)->bool:
	var a:=int(hit.source)
	var t:=int(hit.target)
	if a<0 or a==t or not sim._present(a) or hit.has("b8_hunt_checked"):return false
	hit.b8_hunt_checked=true
	var p:Dictionary=sim._players[a]
	var chu:bool=_working(sim,a) and sim._active==a and sim._phase=="play" and p.get("b8_chu_epoch",-1)==F.epoch(sim) and t in p.get("b8_chu_peers",[])
	# Snapshot ownership before placing equipment: success on this hit cannot retroactively add Zhangming to it.
	var zhang:bool=sim._has_skill(a,ZHANG) and p.get("b8_zhang_turn",-1)!=sim._turn
	if not chu and not zhang:return false
	if zhang:p.b8_zhang_turn=sim._turn
	F.start(sim,FRAME,a,ZHANG if zhang else CHU,"damage",{"target":t,"chu":chu,"zhang":zhang})
	return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	match String(f.step):
		"compare":
			F.close(sim)
			if sim.Pindian._eligible(sim,a,t):sim.Pindian._start(sim,a,t,CHU,"first",{"b53_invoker":a})
		"read":
			var opts:Array[Dictionary]=[F.choice(sim,f,"b8_chu_read","查看完毕")]
			F.ask(sim,f,a,opts,false,ASK,"除害：观看此人的剩余手牌")
			sim._choice.private_read=D.faces(sim,sim._players[t].hand)
			sim._choice.private_read_owner=t
		"damage":
			f.step="zhang"
			if f.chu:
				for slot:String in sim._equip_slots():
					if int(sim._players[a][slot])>=0 or sim._native_area_closed(a,slot):continue
					var id:=_find(sim,func(i:int)->bool:return _slot(sim,i)==slot)
					if id<0:continue
					_detach(sim,id);sim._ordering.append(id)
					sim._equip_ordered(a,id,slot)
					break
		"zhang":
			if not f.zhang or not sim._present(a):F.close(sim);return
			f.cats=[0,1,2];f.step="gain"
			L.skill(sim,a,ZHANG)
			var eligible:Array=sim._native_sp_discard_cards(t,sim._players[t].hand) if sim._present(t) else []
			if not eligible.is_empty():
				var id:=int(eligible[sim._rng.pick(eligible.size())])
				f.cats.erase(F.Cat.category(String(sim._cards[id].type)))
				sim._discard_held(t,id,ZHANG)
		"gain":
			F.close(sim)
			if sim._present(a):_gather(sim,a,f.cats,ZHANG)

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	if o.action!="b8_chu_read":return
	var a:=int(f.source);var t:=int(f.target)
	var cats:Array=[]
	for id:int in sim._players[t].hand:
		var c:=F.Cat.category(String(sim._cards[id].type))
		if c not in cats:cats.append(c)
	F.close(sim)
	_gather(sim,a,cats,CHU)

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b8_chu_terminal"):state.chuhai_result=p.b8_chu_terminal
