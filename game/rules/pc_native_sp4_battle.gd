extends RefCounted
## 原生 PC 4.6.1：牵招、鲍信、木鹿大王。伤害的已提交时点和响应时点分开，判定次数不会被子事件重置。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const Pin := preload("res://rules/pc_native_pindian.gd")
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const FRAME := "b4_sp_battle"
const ASK := "pc_native_sp4_battle_choice"
const PLAY := "pc_native_sp4_battle_play"
const SHI := "sp4_shihe"
const ZHEN := "sp4_zhenfu"
const MU := "sp4_mutao"
const YI := "sp4_yimou"
const SHOU := "sp4_shoufa"
const ZHOU := "sp4_zhoulin"
const YU := "sp4_yuxiang"
const BEASTS := ["豹","鹰","熊","兔"]

static func _skill(sim,a:int,key:String)->bool:
	return a>=0 and sim._present(a) and sim._has_skill(a,key)

static func _armor(sim,a:int)->int:
	return int(sim._players[a].get("b4_shield",0))

static func distance(sim,a:int,t:int)->int:
	if a==t:return 0
	return int(_armor(sim,t)>0 and _skill(sim,t,YU))-int(_armor(sim,a)>0 and _skill(sim,a,YU))

static func turn_begin(sim,a:int)->void:
	sim._players[a].erase("sp4_fixed_beast")
	for p:Dictionary in sim._players:
		var marks:Dictionary=p.get("sp4_shi_guard",{})
		if marks.has(str(a)) and int(marks[str(a)])<0:marks[str(a)]=sim._turn

static func turn_end(sim,a:int)->void:
	for p:Dictionary in sim._players:
		var marks:Dictionary=p.get("sp4_shi_guard",{})
		if int(marks.get(str(a),-1))==sim._turn:marks.erase(str(a))

static func incoming(sim,f:Dictionary)->bool:
	var t:=int(f.target)
	if int(f.source)>=0 and sim._players[t].get("sp4_shi_guard",{}).has(str(f.source)):
		sim._emit("damage_prevented",{"actor":f.source,"target":t,"skill":SHI,"card":f.effect})
		sim._frames.pop_back()
		return true
	if f.get("nature","")=="fire" and _skill(sim,t,YU) and _armor(sim,t)>0 and not f.get("sp4_elephant",false):
		f.sp4_elephant=true
		f.amount=int(f.amount)+1
		L.skill(sim,t,YU)
	return false

static func discarded(sim,a:int,id:int,reason:String)->void:
	if a==sim._active and _skill(sim,a,ZHEN) and reason not in ["death","replace","recast"] and id in sim._discard:
		sim._hero_turn.sp4_zhen_lost=true

static func end_phase(sim,a:int)->bool:
	if not _skill(sim,a,ZHEN) or not sim._hero_turn.get("sp4_zhen_lost",false) or sim._hero_turn.get("sp4_zhen_end",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_zhen_end=F.epoch(sim)
	F.start(sim,FRAME,a,ZHEN,"zhen")
	return true

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	if _skill(sim,a,SHI) and int(p.get("sp4_shi_play",-1))!=F.epoch(sim):
		for t:int in L.seats(sim,a,false):
			if Pin._eligible(sim,a,t):opts.append(sim._opt(PLAY,-1,t,SHI,SHI))
	if _skill(sim,a,MU) and int(p.get("sp4_mu_play",-1))!=F.epoch(sim):
		for t:int in L.seats(sim,a):
			# Eligibility is public; having a Sha is never probed when options are projected.
			if not sim._players[t].hand.is_empty():opts.append(sim._opt(PLAY,-1,t,MU,MU))
	if _skill(sim,a,ZHOU) and _skill(sim,a,SHOU) and not p.get("sp4_zhou_spent",false):
		opts.append(F.root(sim,PLAY,ZHOU,"咒鳞：获得护甲并指定野兽"))

static func open(sim,a:int,op:Dictionary)->void:
	var t:=int(op.target)
	match String(op.skill):
		SHI:
			sim._players[a].sp4_shi_play=F.epoch(sim)
			L.skill(sim,a,SHI)
			sim._native_sp_compare_start(a,a,t,SHI)
		MU:
			sim._players[a].sp4_mu_play=F.epoch(sim)
			L.skill(sim,a,MU)
			var ids:Array[int]=[]
			for id:int in sim._players[t].hand:
				if sim._cards[id].type=="sha":ids.append(id)
			if ids.is_empty():return
			sim._native_move_begin(t)
			for id:int in ids:sim._take(t,id,true)
			L._assign(sim,t,MU,ids)
			sim._native_move_end()
			L.pile_changed(sim,false)
			sim._emit("general_store",{"actor":t,"skill":MU,"pile":MU,"shown_cards":Deck.faces(sim,ids),"amount":ids.size()})
			F.start(sim,FRAME,a,MU,"distribute",{"donor":t,"last":t})
		ZHOU:F.start(sim,FRAME,a,ZHOU,"beast")

static func compared(sim,f:Dictionary,winner:int)->void:
	if String(f.effect)!=SHI:return
	var a:=int(f.source)
	if winner==a:
		var d:Dictionary=sim._players[a].get("sp4_shi_guard",{})
		d[str(f.target)]=-1
		sim._players[a].sp4_shi_guard=d
	elif sim._present(a):
		var ids:=F.payables(sim,a)
		if not ids.is_empty():sim._discard_held(a,ids[sim._rng.pick(ids.size())],SHI)

static func _beast_targets(sim,a:int,near:bool)->Array[int]:
	var result:Array[int]=[]
	for t:int in L.seats(sim,a):
		var distance_to:=0 if a==t else int(sim._distance(a,t) if near else sim._distance(t,a))
		if (distance_to<=2)==near:result.append(t)
	return result

static func committed(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if a>=0 and int(sim._hero_turn.get("sp4_beast_first_"+str(a),-1))!=sim._turn:
		# The first committed damage counts even when the player declines or gains the skill later.
		sim._hero_turn["sp4_beast_first_"+str(a)]=sim._turn
		f.sp4_beast_first=true

static func after_damage(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	var t:=int(f.target)
	if f.get("sp4_beast_first",false) and not f.get("sp4_beast_out",false):
		f.sp4_beast_out=true
		if _skill(sim,a,SHOU) and not _beast_targets(sim,a,true).is_empty():
			F.start(sim,FRAME,a,SHOU,"shou",{"near":true})
			return true
	if not f.get("sp4_beast_in",false):
		f.sp4_beast_in=true
		if _skill(sim,t,SHOU) and int(sim._hero_turn.get("sp4_beast_in_"+str(t),0))<5 and not _beast_targets(sim,t,false).is_empty():
			F.start(sim,FRAME,t,SHOU,"shou",{"near":false})
			return true
	if sim._present(t):
		var done:Array=f.get("sp4_yi_offered",[])
		for who:int in L.seats(sim,sim._active):
			if who in done or not _skill(sim,who,YI) or (who!=t and sim._distance(t,who)>1):continue
			done.append(who)
			f.sp4_yi_offered=done
			F.start(sim,FRAME,who,YI,"yi",{"hurt":t})
			return true
	return false

static func cleanup(sim,a:int)->void:
	var pile:=L.pile(sim,a,MU)
	for id:int in pile:sim._to_discard(id)
	pile.clear()

static func _next(sim,last:int)->int:
	for i in range(1,sim._seat_count+1):
		var t:int=sim._seat_offset(last,i)
		if sim._present(t):return t
	return -1

static func _distribute(sim,f:Dictionary)->void:
	var a:=int(f.donor)
	var pile:=L.pile(sim,a,MU)
	if not sim._present(a):
		cleanup(sim,a)
		F.close(sim)
		return
	if not pile.is_empty():
		var who:=_next(sim,int(f.last))
		if who<0:
			cleanup(sim,a)
			F.close(sim)
			return
		var id:=int(pile.pop_at(sim._rng.pick(pile.size())))
		f.last=who
		L.pile_changed(sim,true)
		sim._gain_hand(who,id,MU)
		sim._native_sp4_after_gain(who)
		sim._emit("skill_given",{"actor":a,"target":who,"skill":MU,"amount":1,"shown":sim._public_card(id)})
		return
	var t:=int(f.last)
	F.close(sim)
	if sim._present(t):
		var amount:=mini(2,sim._players[t].hand.filter(func(id:int)->bool:return sim._cards[id].type=="sha").size())
		if amount>0:sim._new_frame("damage",{"source":a,"target":t,"material":-1,"effect":MU,"amount":amount})

static func _equipment(sim,a:int,t:int)->Array:
	return sim._zone_choices(t,false,a).filter(func(op:Dictionary)->bool:return op.action!="hidden")

static func _do_beast(sim,a:int,t:int)->void:
	var equip:=_equipment(sim,a,t)
	var can_take:bool=not equip.is_empty() or (a!=t and not sim._players[t].hand.is_empty())
	var pool:Array=["豹","兔"]
	if can_take:pool.append("鹰")
	if not equip.is_empty():pool.append("熊")
	var kind:=String(sim._players[a].get("sp4_fixed_beast",""))
	if kind.is_empty():kind=pool[sim._rng.pick(pool.size())]
	sim._emit("skill_result",{"actor":a,"target":t,"skill":SHOU,"beast":kind})
	match kind:
		"豹":F.damage(sim,-1,t,SHOU)
		"兔":sim._draw(t,1)
		"熊":
			if not equip.is_empty():sim._discard_held(t,int(equip[sim._rng.pick(equip.size())].card),SHOU,false,false,a)
		"鹰":
			if a!=t:Deck.give_random_zone(sim,a,t,SHOU)
			elif not equip.is_empty():sim._snatch_card(a,t,equip[sim._rng.pick(equip.size())],SHOU)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	if f.step=="distribute":
		_distribute(sim,f)
		return
	var owner:=a
	var optional:=false
	var hint:=""
	match String(f.step):
		"zhen":
			optional=true
			hint="镇抚：可令一名其他角色获得1点护甲"
			for t:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"sp4_zhen_shield",t))
		"beast":
			hint="咒鳞：选择兽法固定执行的效果"
			for kind:String in BEASTS:
				var op:=F.choice(sim,f,"sp4_zhou_beast",kind)
				op.id+=":"+str(BEASTS.find(kind))
				op.beast=kind
				opts.append(op)
		"shou":
			optional=true
			hint="兽法：选择执行效果的角色"
			for t:int in _beast_targets(sim,a,bool(f.near)):opts.append(F.peer_option(sim,f,"sp4_shou_target",t))
		"yi":
			optional=true
			hint="毅谋：为受伤角色选择一项"
			opts.append(F.choice(sim,f,"sp4_yi_sha","令其随机获得牌堆中一张杀",-1,int(f.hurt)))
			if not sim._players[int(f.hurt)].hand.is_empty() and not L.seats(sim,int(f.hurt),false).is_empty():
				opts.append(F.choice(sim,f,"sp4_yi_give","令其交给另一名角色一张手牌，然后摸一张牌",-1,int(f.hurt)))
		"yi_card":
			owner=int(f.hurt)
			hint="毅谋：选择自己交出的手牌"
			for id:int in sim._players[owner].hand:opts.append(F.card_option(sim,f,"sp4_yi_card",id))
		"yi_peer":
			owner=int(f.hurt)
			hint="毅谋：选择收牌的其他角色"
			for t:int in L.seats(sim,owner,false):opts.append(F.peer_option(sim,f,"sp4_yi_peer",t))
	F.ask(sim,f,owner,opts,optional,ASK,hint)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	var t:=int(op.target)
	var source:=int(f.source)
	match String(op.action):
		"pass":F.close(sim)
		"sp4_zhen_shield":
			F.close(sim)
			L.skill(sim,a,ZHEN)
			Shi._shield(sim,t,1,ZHEN)
		"sp4_zhou_beast":
			F.close(sim)
			sim._players[a].sp4_zhou_spent=true
			sim._players[a].sp4_fixed_beast=String(op.beast)
			L.skill(sim,a,ZHOU)
			Shi._shield(sim,a,2,ZHOU)
			sim._emit("skill_result",{"actor":a,"skill":ZHOU,"beast":op.beast})
		"sp4_shou_target":
			if not bool(f.near):sim._hero_turn["sp4_beast_in_"+str(a)]=int(sim._hero_turn.get("sp4_beast_in_"+str(a),0))+1
			F.close(sim)
			L.skill(sim,a,SHOU)
			_do_beast(sim,a,t)
		"sp4_yi_sha":
			F.close(sim)
			L.skill(sim,source,YI)
			var ids:Array=sim._deck.filter(func(id:int)->bool:return sim._cards[id].type=="sha")
			if not ids.is_empty():
				var id:=int(ids[sim._rng.pick(ids.size())])
				sim._deck.erase(id)
				sim._gain_hand(t,id,YI)
				sim._native_sp4_after_gain(t)
				sim._emit("gain",{"actor":t,"skill":YI,"amount":1})
		"sp4_yi_give":
			L.skill(sim,source,YI)
			f.step="yi_card"
		"sp4_yi_card":
			f.price=int(op.card)
			f.step="yi_peer"
		"sp4_yi_peer":
			F.close(sim)
			if int(f.price) in sim._players[a].hand and sim._present(t):
				L.give(sim,a,t,int(f.price),YI)
				sim._draw(a,1)
