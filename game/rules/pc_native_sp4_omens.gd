extends RefCounted
## 562 周群 / 579 谯周. PC TianSuan.lua:54,97–159 (private weight, public draw, assign).
## The server's initial counts are not in the client; offline weights use mobile/skill.js:23911ff.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const FRAME := "b4_sp_omens"
const ASK := "pc_native_sp4_omen_choice"
const PLAY := "pc_native_sp4_tiansuan"
const TIAN := "sp4_tiansuan"
const ZHI := "sp4_zhiming"
const XING := "sp4_xingbu"
const SIGNS := ["上上签","上签","中签","下签","下下签"]
const STOCK := [0,1,1,2,2,2,3,3,4]
const STARS := ["荧惑守心","白虹贯日","五星连珠"]

static func _start(sim, owner:int, key:String, stage:String, more:={}) -> void:
	F.start(sim,FRAME,owner,key,stage,more)

static func turn_start(sim, active:int) -> void:
	if sim._v5_state.get("sp4_omen_turn",-1)==sim._turn:return
	sim._v5_state.sp4_omen_turn=sim._turn
	var p:Dictionary=sim._players[active]
	p.erase("sp4_lot_to")
	p.erase("sp4_lot_kind")
	p.erase("sp4_xing_active")
	p.erase("sp4_xing_turn")
	if p.has("sp4_xing_wait"):
		p.sp4_xing_active=p.sp4_xing_wait
		p.erase("sp4_xing_wait")
		p.sp4_xing_turn=sim._turn

static func stars(sim, active:int) -> Array:
	var p:Dictionary=sim._players[active]
	return p.get("sp4_xing_active",[]) if int(p.get("sp4_xing_turn",-1))==sim._turn and active==sim._active else []

static func prepare(sim, owner:int) -> bool:
	var p:Dictionary=sim._players[owner]
	if 0 in stars(sim,owner) and p.get("sp4_xing_pay",-1)!=sim._turn:
		p.sp4_xing_pay=sim._turn
		if not _discard_hand(sim,owner).is_empty():
			_start(sim,owner,XING,"star_pay")
			return true
	if sim._has_skill(owner,ZHI) and p.get("sp4_zhi_prep",-1)!=sim._turn:
		p.sp4_zhi_prep=sim._turn
		return _zhiming(sim,owner)
	return false

static func discard_end(sim, owner:int) -> bool:
	if not sim._has_skill(owner,ZHI) or sim._players[owner].get("sp4_zhi_discard",-1)==F.epoch(sim):return false
	sim._players[owner].sp4_zhi_discard=F.epoch(sim)
	return _zhiming(sim,owner)

static func _zhiming(sim, owner:int) -> bool:
	L.skill(sim,owner,ZHI)
	sim._draw(owner,1)
	if not L.he(sim,owner).is_empty():_start(sim,owner,ZHI,"top")
	return true

static func end_phase(sim,owner:int) -> bool:
	if not sim._has_skill(owner,XING) or sim._hero_turn.get("sp4_xing_offer",false):return false
	sim._hero_turn.sp4_xing_offer=true
	if sim._deck.is_empty() and sim._discard.is_empty():return false
	_start(sim,owner,XING,"star_offer")
	return true

static func _discard_hand(sim,seat:int) -> Array:
	return sim._native_sp_discard_cards(seat,sim._players[seat].hand)

static func has_lot(sim,seat:int,tier:int) -> bool:
	if seat<0:return false
	for p:Dictionary in sim._players:
		if p.alive and int(p.get("sp4_lot_to",-1))==seat and int(p.get("sp4_lot_kind",-1))==tier:return true
	return false

static func project(sim,seat:int,view:Dictionary) -> void:
	var p:Dictionary=sim._players[seat]
	var signs:=[]
	for tier in SIGNS.size():
		if has_lot(sim,seat,tier):signs.append(SIGNS[tier])
	if not signs.is_empty():view.tiansuan_signs=signs
	if not p.get("sp4_xing_wait",[]).is_empty():view.xingbu_next=p.sp4_xing_wait.map(func(i:int)->String:return STARS[i])
	if not stars(sim,seat).is_empty():view.xingbu_active=stars(sim,seat).map(func(i:int)->String:return STARS[i])

static func modify_damage(sim, f:Dictionary) -> bool:
	# Apply incoming damage modifiers once, after the attack has its outgoing bonuses and before armour.
	if f.get("sp4_lot_checked",false):return false
	var target:=int(f.target)
	if not sim._players.any(func(p: Dictionary) -> bool: return p.alive and int(p.get("sp4_lot_to",-1))==target):return false
	f.sp4_lot_checked=true
	if has_lot(sim,target,0):
		sim._emit("damage_prevented",{"actor":f.source,"target":target,"card":f.effect,"skill":TIAN})
		F.close(sim)
		return true
	if has_lot(sim,target,2):f.nature="fire"
	var count:=int(f.get("amount",1))
	if has_lot(sim,target,1) or has_lot(sim,target,2):count=mini(count,1)
	for t:int in [3,4]:
		if has_lot(sim,target,t):count+=1
	f.amount=count
	return false

static func after_damage(sim, f:Dictionary) -> void:
	if f.get("sp4_upper_reward",false):return
	f.sp4_upper_reward=true
	var peer:=int(f.target)
	if sim._present(peer) and has_lot(sim,peer,1):
		sim._draw(peer,int(f.get("sp4_damage_committed",0)))

static func append_play(sim,owner:int,opts:Array[Dictionary])->void:
	if sim._has_skill(owner,TIAN) and int(sim._players[owner].get("sp4_draw_round",-1))!=sim._round:
		opts.append(F.root(sim,PLAY,TIAN,"天算 · 抽取命运签"))

static func open(sim,owner:int)->void:
	_start(sim,owner,TIAN,"weight")

static func _steal_options(sim,f:Dictionary,owner:int,peer:int)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var perfect:=int(f.tier)==0
	for raw:Dictionary in sim._zone_choices(peer,perfect,owner):
		if raw.action=="hidden":
			if peer==owner:continue
			if perfect:
				for id:int in sim._players[peer].hand:
					var face:=F.card_option(sim,f,"sp4_take_seen",id)
					face.target=peer
					out.append(face)
			else:
				var concealed:=F.choice(sim,f,"sp4_take_area","一张暗手牌",-1,peer)
				concealed.zone=raw
				out.append(concealed)
		else:
			var o:=F.choice(sim,f,"sp4_take_area",C.card_name(String(raw.effective)),int(raw.card),peer)
			o.id+=":"+String(raw.action)
			o.zone=raw
			out.append(o)
	return out

static func step(sim,f:Dictionary)->void:
	var owner:=int(f.source)
	if not sim._present(owner):
		F.close(sim)
		return
	var opts:Array[Dictionary]=[]
	var optional:=false
	var tip:=""
	match String(f.step):
		"weight":
			for i in range(-1,5):
				var op:=F.choice(sim,f,"sp4_draw_lot","不增加权重" if i<0 else "额外放入"+String(SIGNS[i]))
				op.id+=":"+str(i)
				op.tier=i
				opts.append(op)
			optional=true
			tip="天算：秘密选择是否增加一支签"
		"assign","star_peer":
			for t:int in L.seats(sim,owner,f.step=="assign"):
				opts.append(F.peer_option(sim,f,"sp4_assign" if f.step=="assign" else "sp4_star_peer",t))
			optional = f.step=="star_peer"
			tip="将%s交给一名角色"%SIGNS[int(f.tier)] if f.step=="assign" else "星卜："+String(STARS[int(f.star)])
		"take":
			if sim._present(int(f.target)):opts=_steal_options(sim,f,owner,int(f.target))
			tip="观看手牌并获得其区域内一张牌" if int(f.tier)==0 else "从其手牌或装备区获得一张牌"
		"top","star_pay":
			var top:bool=f.step=="top"
			var ids:Array=L.he(sim,owner) if top else _discard_hand(sim,owner)
			for id:int in ids:opts.append(F.card_option(sim,f,"sp4_top" if top else "sp4_star_pay",id))
			optional=top
			tip="知命：可将一张牌置于牌堆顶" if top else "荧惑守心：弃置一张手牌"
		"star_offer":
			opts.append(F.choice(sim,f,"sp4_star_reveal","亮出牌堆顶三张牌"))
			optional=true
	F.ask(sim,f,owner,opts,optional,ASK,tip)
	if sim._choice.get("kind","")==ASK:
		if f.step=="assign":sim._choice.sign_tier=int(f.tier)
		if f.step=="star_peer":sim._choice.star=int(f.star)

static func apply(sim,actor:int,op:Dictionary,f:Dictionary)->void:
	match String(op.action):
		"pass":F.close(sim)
		"sp4_draw_lot":
			var bag:Array=STOCK.duplicate()
			if int(op.tier)>=0:bag.append(int(op.tier))
			f.tier=bag[sim._rng.pick(bag.size())]
			sim._players[actor].sp4_draw_round=sim._round
			f.step="assign"
			# Never publish the secret extra ticket. Only the drawn sign is public.
			sim._emit("skill_result",{"actor":actor,"skill":TIAN,"sign":SIGNS[int(f.tier)]})
		"sp4_assign":
			var peer:=int(op.target)
			sim._players[actor].sp4_lot_to=peer
			sim._players[actor].sp4_lot_kind=int(f.tier)
			f.target=peer
			sim._emit("skill",{"actor":actor,"target":peer,"skill":TIAN,"sign":SIGNS[int(f.tier)]})
			if int(f.tier)<2:f.step="take"
			else:F.close(sim)
		"sp4_take_seen","sp4_take_area":
			F.close(sim)
			if op.action=="sp4_take_seen":
				var target:=int(f.target)
				var id:=int(op.card)
				if id in sim._players[target].hand:
					sim._take(target,id)
					sim._gain_hand(actor,id,TIAN)
					sim._emit("skill_taken",{"actor":actor,"target":target,"skill":TIAN,"zone":"hand","amount":1})
					sim._native_sp4_after_gain(actor)
			else:
				sim._snatch_card(actor,int(f.target),op.zone,TIAN)
		"sp4_top":
			var id:=int(op.card)
			F.close(sim)
			if not sim._native_sp_vehicle_stays(actor,id,ZHI):
				var lion:bool=sim._take(actor,id,id not in sim._players[actor].hand)
				sim._deck.push_front(id)
				sim._emit("skill_topdeck",{"actor":actor,"skill":ZHI,"amount":1})
				if lion:sim._heal(actor,actor,"baiyin")
		"sp4_star_pay":
			F.close(sim)
			sim._discard_held(actor,int(op.card),XING)
		"sp4_star_reveal":
			var ids:Array[int]=[]
			var faces:Array=[]
			var red:=0
			for i in 3:
				var id:int=sim._pop_draw()
				if id<0:break
				ids.append(id)
				sim._ordering.append(id)
				var face:Dictionary=sim._public_card(id)
				faces.append(face)
				if C.is_red(String(face.suit)):red+=1
			sim._emit("skill_reveal",{"actor":actor,"skill":XING,"shown_cards":faces,"amount":ids.size()})
			for id:int in ids:sim._discard_ordered(id,false)
			f.star=2 if red==3 else 1 if red==2 else 0
			f.step="star_peer"
		"sp4_star_peer":
			var t:=int(op.target)
			var pending:Array=sim._players[t].get("sp4_xing_wait",[])
			if int(f.star) not in pending:pending.append(int(f.star))
			sim._players[t].sp4_xing_wait=pending
			sim._emit("skill",{"actor":actor,"target":t,"skill":XING,"star":STARS[int(f.star)]})
			F.close(sim)
