extends RefCounted
## 向宠。离开手／装备区、最后进入弃牌堆及“一次失去”三者不能用同一个全局 last_card 猜测。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const FRAME := "b5_zhi_guardpost"
const ASK := "pc_native_zhi5_guardpost_choice"
const PLAY := "pc_native_zhi5_guardpost_play"
const GU := "zhi_guying"
const MU := "zhi_muzhen"

static func _owned(sim,a:int)->bool:
	return a>=0 and a!=sim._active and sim._present(a) and sim._has_skill(a,GU)

static func note_take(sim,a:int,id:int)->void:
	var marks:Dictionary=sim._v5_state.get("b9_gu_origins",{})
	marks.erase(id)
	if _owned(sim,a) and id in L.he(sim,a):
		marks[id]=a
		sim._v5_state.b9_gu_origins=marks

static func clear_gains(sim,ids:Array)->void:
	var marks:Dictionary=sim._v5_state.get("b9_gu_origins",{})
	for id:int in ids:marks.erase(id)

static func _queue(sim,a:int,id:int,ref:int)->void:
	if not _owned(sim,a) or sim._players[a].get("b9_gu_turn",-1)==sim._turn:return
	var q:Array=sim._v5_state.get("b9_gu_queue",[])
	q.append({"owner":a,"active":sim._active,"turn":sim._turn,"card":id,"ref":ref})
	sim._v5_state.b9_gu_queue=q

static func _grouped(sim,a:int,ids:Array,ref:int)->void:
	if not _owned(sim,a) or ids.is_empty():return
	if int(sim._v5_state.get("b9_move_depth",0))==0:
		if ids.size()==1:_queue(sim,a,int(ids[0]),ref)
		return
	var groups:Dictionary=sim._v5_state.get("b9_gu_groups",{})
	var row:Dictionary=groups.get(a,{"ids":[],"ref":ref})
	for id:int in ids:
		if id not in row.ids:row.ids.append(id)
	groups[a]=row
	sim._v5_state.b9_gu_groups=groups

static func movement(sim,begin:bool)->void:
	var n:=int(sim._v5_state.get("b9_move_depth",0))
	if begin:
		# Independent game actions may happen inside a composite movement; aggregate attributed losses by owner.
		sim._v5_state.b9_move_depth=n+1
		return
	if n<=0:return
	if n>1:sim._v5_state.b9_move_depth=n-1;return
	sim._v5_state.erase("b9_move_depth")
	var groups:Dictionary=sim._v5_state.get("b9_gu_groups",{})
	sim._v5_state.erase("b9_gu_groups")
	for a:int in groups:
		var row:Dictionary=groups[a]
		if row.ids.size()==1:_queue(sim,a,int(row.ids[0]),int(row.ref))

static func discarded(sim,a:int,id:int,reason:String)->void:
	var marks:Dictionary=sim._v5_state.get("b9_gu_origins",{})
	if int(marks.get(id,-1))!=a:return
	marks.erase(id)
	if reason not in ["death","replace","possession","recast"]:_grouped(sim,a,[id],-1)

static func observe(sim,e:Dictionary)->void:
	var marks:Dictionary=sim._v5_state.get("b9_gu_origins",{})
	if marks.is_empty():return
	var by_owner:Dictionary={}
	var ref:=-1
	var faces:Array=[e.shown] if e.has("shown") else e.get("materials",[])
	for face:Variant in faces:
		if not face is Dictionary:continue
		var id:=int(face.get("id",-1))
		if not marks.has(id):continue
		var a:=int(marks[id]);marks.erase(id)
		if a!=int(e.get("provider",e.actor)) and not e.get("borrowed",[]).any(func(o:Dictionary)->bool:return int(o.owner)==a and int(o.id)==id):continue
		if not by_owner.has(a):by_owner[a]=[]
		by_owner[a].append(id)
		if id in sim._ordering:
			for j:int in range(sim._frames.size()-1,-1,-1):
				var c:Dictionary=sim._frames[j]
				if c.kind=="card":ref=int(c.id);break
	for a:int in by_owner:_grouped(sim,a,by_owner[a],ref)

static func flush(sim)->bool:
	var q:Array=sim._v5_state.get("b9_gu_queue",[])
	for row:Dictionary in q.duplicate():
		var a:=int(row.owner);var t:=int(row.active);var id:=int(row.card)
		if row.turn==sim._turn and id in sim._ordering and sim._frames.any(func(c:Dictionary)->bool:return c.id==row.ref):continue
		q.erase(row)
		if row.turn!=sim._turn or not _owned(sim,a) or not sim._present(t) or sim._players[a].get("b9_gu_turn",-1)==sim._turn:continue
		if id not in sim._discard and G.transferable(sim,t).is_empty():continue
		sim._players[a].b9_gu_turn=sim._turn
		sim._players[a].b9_gu_count=int(sim._players[a].get("b9_gu_count",0))+1
		L.skill(sim,a,GU)
		F.start(sim,FRAME,a,GU,"choice",{"target":t,"lost":id})
		return true
	return false

static func prepare(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	var n:=int(p.get("b9_gu_count",0))
	if n<=0 or not sim._has_skill(a,GU):return false
	p.erase("b9_gu_count")
	var quota:=mini(n,F.payables(sim,a).size())
	L.skill(sim,a,GU)
	if quota<1:return false
	F.start(sim,FRAME,a,GU,"debt",{"n":quota,"picked":[]})
	return true

static func _gear(sim,a:int)->Array:
	return G.transferable(sim,a).filter(func(i:int)->bool:return F.C.definition(sim._cards[i].type).get("kind","") in sim._equip_slots())

static func _slot_ok(sim,t:int,id:int)->bool:
	var slot:=String(F.C.definition(sim._cards[id].type).get("kind",""))
	return sim._present(t) and slot in sim._equip_slots() and int(sim._players[t][slot])<0 and not sim._native_area_closed(t,slot) and sim.AE.can_target_equipment(sim,id)

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if not sim._has_skill(a,MU):return
	var peers:=L.seats(sim,a,false)
	if sim._hero_turn.used.get("b9_mu_give",-1)!=F.epoch(sim) and G.transferable(sim,a).size()>=2:
		for t:int in peers:
			if not G.transferable(sim,t,false,true).is_empty():opts.append(sim._opt(PLAY,-1,t,"give",MU))
	if sim._hero_turn.used.get("b9_mu_place",-1)!=F.epoch(sim):
		for id:int in _gear(sim,a):
			for t:int in peers:
				if _slot_ok(sim,t,id):opts.append(sim._opt(PLAY,id,t,"place",MU))

static func play(sim,a:int,o:Dictionary)->void:
	var t:=int(o.target)
	if o.effective=="give":F.start(sim,FRAME,a,MU,"give",{"target":t,"picked":[]});return
	var id:=int(o.card)
	if id not in _gear(sim,a) or not _slot_ok(sim,t,id):return
	sim._hero_turn.used.b9_mu_place=F.epoch(sim)
	L.skill(sim,a,MU)
	F.start(sim,FRAME,a,MU,"take_hand",{"target":t})
	var lion:bool=sim._take(a,id,true)
	if id not in sim._removed:
		sim._ordering.append(id)
		sim._equip_ordered(t,id)
	if lion:sim._heal(a,a,"baiyin")

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"choice":
			if not G.transferable(sim,t).is_empty():opts.append(F.choice(sim,f,"b9_gu_gift","随机交出你的一张牌"))
			if int(f.lost) in sim._discard:opts.append(F.choice(sim,f,"b9_gu_return","令向宠收回原实体牌"))
			F.ask(sim,f,t,opts,false,ASK,"固营：由当前回合的角色选择")
		"equip":
			F.close(sim)
			var id:=int(f.lost);var k:=String(sim._cards[id].type)
			if id in sim._players[a].hand and F.C.definition(k).get("kind","") in sim._equip_slots() and not sim._native_no_more_uses(a) and sim._native_material_allowed(a,id) and sim._native_play_allowed(a,sim._opt("use",id,a,k)) and sim._native_target_allowed(a,a,k):
				sim._play_card(a,a,id,k,"")
		"debt","give":
			var debt:bool=f.step=="debt"
			for id:int in (F.payables(sim,a) if debt else G.transferable(sim,a)):
				if id not in f.picked:opts.append(F.card_option(sim,f,"b9_gu_pay" if debt else "b9_mu_give",id))
			F.ask(sim,f,a,opts,not debt and f.picked.is_empty(),ASK,"固营：弃置欠牌" if debt else "睦阵：交出两张牌")
		"equip_pick":
			for id:int in G.transferable(sim,t,false,true):opts.append(F.card_option(sim,f,"b9_mu_take",id))
			F.ask(sim,f,a,opts,false,ASK,"睦阵：获得一张装备区的牌")
		"take_hand":
			F.close(sim)
			if sim._present(t) and not G.transferable(sim,t,true).is_empty():sim._snatch_card(a,t,{"action":"hidden","card":-1,"eligible_hand":G.transferable(sim,t,true)},MU)

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var id:=int(o.get("card",-1))
	match String(o.action):
		"pass":F.close(sim)
		"b9_gu_gift":
			F.close(sim)
			var legal:=G.transferable(sim,t)
			if not legal.is_empty():G.send(sim,t,a,[legal[sim._rng.pick(legal.size())]],GU)
		"b9_gu_return":
			f.step="equip"
			D.gain(sim,a,[int(f.lost)],GU,true)
		"b9_gu_pay":
			f.picked.append(id)
			if f.picked.size()>=int(f.n):
				F.close(sim)
				sim._native_move_begin(a)
				for card:int in f.picked:sim._discard_held(a,card,GU)
				sim._native_move_end()
		"b9_mu_give":
			f.picked.append(id)
			if f.picked.size()==2:
				f.step="equip_pick"
				sim._hero_turn.used.b9_mu_give=F.epoch(sim)
				L.skill(sim,a,MU);G.send(sim,a,t,f.picked,MU)
		"b9_mu_take":
			F.close(sim)
			if id in G.transferable(sim,t,false,true):G.send(sim,t,a,[id],MU)

static func project(sim,a:int,state:Dictionary)->void:
	var n:=int(sim._players[a].get("b9_gu_count",0))
	if n>0:state.guying_debt=n
