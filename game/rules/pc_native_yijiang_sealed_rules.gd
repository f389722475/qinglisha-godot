extends RefCounted
## PC 157 吴国太, 160 于禁, 382 孙登, 815 阳球. The active seat receives only its own legal choices.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "b4_yj_sealed"
const ASK := "pc_native_yj4_sealed_choice"
const PLAY := "pc_native_yj4_sealed_play"
const GAN := "yj_ganlu"
const JIE_GAN := "jie_yj_ganlu"
const BUY := "yj_buyi"
const YUE := "yj_jieyue"
const KUANG := "yj_kuangbi"
const SAO := "sp4_saojian"

static func _hand_cost(sim,a:int)->Array:return sim._native_sp_discard_cards(a,sim._players[a].hand)

static func _ngear(sim,t:int)->int:
	return sim._equip_slots().filter(func(s:String)->bool:return int(sim._players[t].get(s,-1))>=0).size()

static func cleanup(sim,a:int)->void:
	for key:String in [KUANG,YUE]:
		var ids:=L.pile(sim,a,key)
		for id:int in ids:sim._to_discard(id)
		ids.clear()
	sim._players[a].erase("yj4_donors")

static func _movable(sim,owner:int,slot:String)->bool:
	var id:=int(sim._players[owner].get(slot,-1))
	if id<0:return false
	var name:=String(sim._cards[id].type)
	return not (C.Advanced.VEHICLES.has(name) or name in C.Advanced.IMMOBILE)

static func _can_swap_slot(sim,a:int,b:int,slot:String)->bool:
	for t:int in [a,b]:
		if int(sim._players[t].get(slot,-1))>=0:
			var dest:=b if t==a else a
			if not _movable(sim,t,slot) or sim._native_area_closed(dest,slot):return false
	return int(sim._players[a].get(slot,-1))>=0 or int(sim._players[b].get(slot,-1))>=0

static func _pairs(sim,owner:int,t:int,key:=GAN)->Array:
	var lost:=int(sim._players[owner].max_hp)-int(sim._players[owner].hp)
	var n:=_ngear(sim,t)
	if key==JIE_GAN:
		var out:Array=[]
		for b:int in L.seats(sim,owner):
			if b==t:continue
			# GanLuNew: count movable cards in each direction for this pair, not sealed slots or fixed vehicles.
			var left:=0;var right:=0
			for slot:String in sim._equip_slots():
				if not _can_swap_slot(sim,t,b,slot):continue
				left+=int(sim._players[t].get(slot,-1)>=0);right+=int(sim._players[b].get(slot,-1)>=0)
			if left+right>0 and (t==owner or b==owner or absi(left-right)<=lost):out.append(b)
		return out
	return L.seats(sim,owner).filter(func(b:int)->bool:return b!=t and absi(n-_ngear(sim,b))<=lost and sim._equip_slots().any(func(slot:String)->bool:return _can_swap_slot(sim,t,b,slot)))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	for s:String in ([GAN,JIE_GAN,KUANG,SAO] if sim._native_batch05() else [GAN,KUANG,SAO]):
		if not sim._has_skill(a,s) or sim._hero_turn.get("yj4_used_"+s,-1)==F.epoch(sim):continue
		var ok:=false
		for t:int in L.seats(sim,a,s in [GAN,JIE_GAN]):
			if (s in [GAN,JIE_GAN] and not _pairs(sim,a,t,s).is_empty()) or (s==KUANG and not L.he(sim,t).is_empty()) or (s==SAO and not sim._players[t].hand.is_empty()):
				ok=true
				break
		if ok:opts.append(F.root(sim,PLAY,s,{GAN:"发动甘露",JIE_GAN:"发动甘露",KUANG:"发动匡弼",SAO:"发动扫奸"}[s]))

static func open(sim,a:int,s:String)->void:
	F.start(sim,FRAME,a,s,"target",{"picked":[]})

static func end_phase(sim,a:int)->bool:
	if not sim._has_skill(a,YUE) or sim._hero_turn.get("yj4_yue_end",false):return false
	sim._hero_turn.yj4_yue_end=true
	if _hand_cost(sim,a).is_empty() or L.seats(sim,a,false).is_empty():return false
	F.start(sim,FRAME,a,YUE,"yue_cost")
	return true

static func form(sim,a:int,id:int,card:String)->bool:
	if card not in ["wuxie","shan"] or id not in sim._players[a].hand or L.pile(sim,a,YUE).is_empty() or not sim._has_skill(a,YUE):return false
	var suit:=Wu.suit(sim,a,id)
	return suit in ["heart","diamond"] if card=="shan" else suit in ["spade","club"]

static func _collect(sim,a:int,key:String)->int:
	var ids:Array=L.pile(sim,a,key).duplicate()
	if ids.is_empty():return 0
	L._assign(sim,a,key,[])
	sim._gain_hand_many(a,ids,key)
	L.pile_changed(sim,true)
	sim._native_sp4_after_gain(a,ids.size())
	sim._emit("general_take",{"actor":a,"source":a,"pile":key,"amount":ids.size()})
	return ids.size()

static func turn_open(sim,a:int)->void:
	# 匡弼 expires at next turn start, even if a prepare phase is skipped. Each grant retains its own donor.
	if sim._players[a].get("yj4_kuang_tick",-1)==sim._turn:return
	sim._players[a].yj4_kuang_tick=sim._turn
	var counts:Dictionary=sim._players[a].get("yj4_donors",{})
	if not counts.is_empty():
		var copied:=counts.duplicate()
		counts.clear()
		var held:=L.pile(sim,a,KUANG).duplicate()
		_collect(sim,a,KUANG)
		for donor in copied:
			var n:=0
			for id:int in copied[donor]:n+=int(id in held)
			if n>0 and sim._present(int(donor)):sim._draw(int(donor),n)

static func prepare(sim,a:int)->bool:
	return sim._has_skill(a,YUE) and _collect(sim,a,YUE)>0

static func dying(sim,f:Dictionary,t:int)->bool:
	if int(sim._players[t].hp)>0 or sim._players[t].hand.is_empty():return false
	var seen:Array=f.get("yj4_buy_seen",[])
	for a:int in L.seats(sim,sim._active):
		if a not in seen and sim._has_skill(a,BUY):
			seen.append(a)
			f.yj4_buy_seen=seen
			F.start(sim,FRAME,a,BUY,"buy",{"target":t})
			return true
	return false

static func _swap(sim, a:int, b:int,key:=GAN) -> void:
	var moves:Array=[]
	var heal:Array=[]
	var slots:Array=sim._equip_slots().filter(func(slot:String)->bool:return _can_swap_slot(sim,a,b,slot))
	var cargo:Dictionary={}
	sim._native_move_begin()
	for t:int in [a,b]:
		for s:String in slots:
			var id:=int(sim._players[t].get(s,-1))
			if id<0 or sim._native_sp_vehicle_stays(t,id,key):continue
			if s=="treasure" and sim._ox_cargo.has(id):
				cargo[id]=sim._ox_cargo[id]
				sim._ox_cargo.erase(id)
			if sim._take(t,id,true):heal.append(t)
			if id in sim._removed:continue
			sim._ordering.append(id)
			moves.append([b if t==a else a,id,s])
	for m:Array in moves:
		var dest:=int(m[0])
		var id:=int(m[1])
		var slot:=String(m[2])
		sim._equip_ordered(dest,id,slot)
		if cargo.has(id):
			if int(sim._players[dest][slot])==id:sim._ox_cargo[id]=cargo[id]
			else:
				for item:int in cargo[id]:
					sim._to_discard(item)
					sim._emit("discard",{"actor":a if dest==b else b,"shown":sim._public_card(item),"reason":"ox_lost"})
	sim._native_move_end()
	for t:int in heal:
		if sim._present(t):sim._heal(t,t,"baiyin")

static func _store(sim,owner:int,giver:int,key:String,ids:Array)->Array:
	var stored:Array=L.pile(sim,owner,key)
	var put:Array=[]
	var lion:=false
	sim._native_move_begin()
	for id:int in ids:
		if id not in L.he(sim,giver) or sim._native_sp_vehicle_stays(giver,id,key):continue
		lion=sim._take(giver,id,id not in sim._players[giver].hand) or lion
		if id in sim._removed:continue
		stored.append(id)
		put.append(id)
	if not put.is_empty():
		L._assign(sim,owner,key,stored)
		L.pile_changed(sim,false)
		sim._emit("general_store",{"actor":owner,"source":giver,"pile":key,"amount":put.size(),"skill":key})
	sim._native_move_end()
	if lion:sim._heal(giver,giver,"baiyin")
	return put

static func step(sim,f:Dictionary)->void:
	var owner:=int(f.source)
	var t:=int(f.target)
	var s:=String(f.effect)
	if not sim._present(owner) or (t>=0 and not sim._present(t)):
		F.close(sim)
		return
	var actor:=owner
	var opts:Array[Dictionary]=[]
	var optional:=true
	var tip:=""
	match String(f.step):
		"target","yue_peer","gan_second":
			var seats:Array=_pairs(sim,owner,t,s) if f.step=="gan_second" else L.seats(sim,owner,s in [GAN,JIE_GAN])
			for b:int in seats:
				if f.step=="target":
					if s in [GAN,JIE_GAN] and _pairs(sim,owner,b,s).is_empty():continue
					if s==KUANG and L.he(sim,b).is_empty():continue
					if s==SAO and sim._players[b].hand.is_empty():continue
				opts.append(F.peer_option(sim,f,"yj4_seal_peer",b))
			if f.step=="gan_second":tip="选择交换装备区的第二名角色"
			optional=f.step!="yue_peer"
		"buy":
			if owner==t:
				for id:int in sim._players[t].hand:opts.append(F.card_option(sim,f,"yj4_buy_reveal",id))
			else:opts.append(F.choice(sim,f,"yj4_buy_reveal","展示其一张暗手牌",-1,t))
		"yue_cost","sao_pick","sao_pay","yue_feed","kuang_feed":
			var ids:Array=[]
			var act:=""
			match String(f.step):
				"yue_cost":
					ids=_hand_cost(sim,owner)
					act="yj4_yue_cost"
				"sao_pick":
					ids=sim._players[t].hand
					act="yj4_sao_mark"
					optional=false
					tip="扫奸：秘密选择一张手牌（仅你可见）"
				"sao_pay":
					ids=_hand_cost(sim,t)
					actor=t
					act="yj4_sao_discard"
					optional=false
					tip="扫奸：弃一张手牌（第%d张）"%(1+int(f.count))
				"yue_feed","kuang_feed":
					actor=t
					ids=L.he(sim,t)
					act="yj4_yue_park" if s==YUE else "yj4_kuang_park"
					optional=false
			for id:int in ids:
				if id not in f.get("picked",[]):opts.append(F.card_option(sim,f,act,id))
			if f.step=="yue_feed":
				opts.append(F.choice(sim,f,"yj4_yue_refuse","不交出牌，令其弃置你一张牌"))
			elif f.step=="kuang_feed":
				opts.append(F.choice(sim,f,"yj4_kuang_done","确定交出%d张"%f.picked.size()))
		"yue_strip":
			for raw:Dictionary in sim._zone_choices(t,false,owner):
				var o:=F.choice(sim,f,"yj4_yue_strip","一张暗手牌" if raw.action=="hidden" else C.card_name(raw.effective),int(raw.card),t)
				o.id+=":"+String(raw.action)
				o.zone=raw
				opts.append(o)
			optional=false
	F.ask(sim,f,actor,opts,optional,ASK,tip)

static func apply(sim,actor:int,op:Dictionary,f:Dictionary)->void:
	var owner:=int(f.source)
	var t:=int(f.target)
	var s:=String(f.effect)
	match String(op.action):
		"pass":F.close(sim)
		"yj4_seal_peer":
			var b:=int(op.target)
			if f.step=="gan_second":
				F.close(sim)
				sim._hero_turn["yj4_used_"+s]=F.epoch(sim)
				sim._emit("skill",{"actor":owner,"targets":[t,b],"skill":s})
				_swap(sim,t,b,s)
			else:
				f.target=b
				if s in [KUANG,SAO]:
					sim._hero_turn["yj4_used_"+s]=F.epoch(sim)
					sim._emit("skill",{"actor":owner,"target":b,"skill":s})
				f.step={GAN:"gan_second",JIE_GAN:"gan_second",YUE:"yue_feed",KUANG:"kuang_feed",SAO:"sao_pick"}[s]
		"yj4_buy_reveal":
			F.close(sim)
			if sim._players[t].hand.is_empty():return
			var id:=int(op.card)
			if id<0:id=sim._players[t].hand[sim._rng.pick(sim._players[t].hand.size())]
			if sim._native_batch05():L.skill(sim,owner,BUY)
			sim._emit("skill_reveal",{"actor":owner,"target":t,"skill":BUY,"shown":sim._public_card(id)})
			if C.definition(sim._cards[id].type).kind!="basic" and id in _hand_cost(sim,t):
				sim._discard_held(t,id,BUY)
				sim._heal(owner,t,BUY)
		"yj4_yue_cost":
			f.step="yue_peer"
			L.skill(sim,owner,YUE)
			sim._discard_held(owner,int(op.card),YUE)
		"yj4_yue_park":
			F.close(sim)
			_store(sim,owner,t,YUE,[int(op.card)])
		"yj4_yue_refuse":f.step="yue_strip"
		"yj4_yue_strip":
			F.close(sim)
			sim._remove_zone_card(t,op.zone,YUE,owner)
		"yj4_kuang_park","yj4_kuang_done":
			if op.action=="yj4_kuang_park":
				f.picked.append(int(op.card))
				if f.picked.size()<3 and f.picked.size()<L.he(sim,t).size():return
			F.close(sim)
			var put:=_store(sim,owner,t,KUANG,f.picked)
			var p:Dictionary=sim._players[owner]
			if not put.is_empty():
				if not p.has("yj4_donors"):p.yj4_donors={}
				var group:Array=p.yj4_donors.get(str(t),[])
				group.append_array(put)
				p.yj4_donors[str(t)]=group
		"yj4_sao_mark":
			f.mark=int(op.card)
			f.count=0
			f.step="sao_pay"
		"yj4_sao_discard":
			f.count+=1
			var id:=int(op.card)
			if id==int(f.mark) or int(f.count)>=5:F.close(sim)
			sim._discard_held(t,id,SAO)
