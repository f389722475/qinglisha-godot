extends RefCounted
## 始计·勇。一次“杀”可以有多个结算位置：御严、等力、毅烈均不能只看最后一个目标。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const FRAME := "b5_zhi_vanguard"
const ASK := "pc_native_zhi5_vanguard_choice"
const PLAY := "pc_native_zhi5_vanguard_play"
const YI := "zhi_yilie"
const FEN := "zhi_fenming"
const YONG := "zhi_yiyong"
const XIE := "zhi_shanxie"
const JUN := "zhi_jungong"
const DENG := "zhi_dengli"

static func can_strike(sim,a:int,t:int)->bool:
	return (a!=t and sim._present(a) and sim._present(t) and not sim._native_no_more_uses(a) and not sim._native_sha_forbidden(a)
		and sim._sha_in_range(a,t,sim._equipment(a,"weapon"),false,false,true))

static func _fen_permits(sim,a:int,t:int)->bool:
	return sim._present(t) and int(sim._players[t].hp)<=int(sim._players[a].hp) and (not sim._players[t].linked or (t!=a and not sim._zone_choices(t,false).is_empty()))

static func _weapons(sim)->Array:
	return sim._deck.filter(func(id:int)->bool:return F.C.definition(sim._cards[id].type).get("kind","")=="weapon")

static func _board_weapons(sim)->Array:
	return L.seats(sim,sim._active).filter(func(a:int)->bool:return int(sim._players[a].weapon)>=0 and sim.AE.can_target_equipment(sim,int(sim._players[a].weapon)) and sim.AE.payable(sim,a,int(sim._players[a].weapon)))

static func _price(sim,a:int)->int:
	var p:Dictionary=sim._players[a]
	return 1+int(p.get("b7_jun_count",0)) if p.get("b7_jun_turn",-1)==sim._turn else 1

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,FEN) and sim._hero_turn.used.get(FEN,-1)!=F.epoch(sim):
		for t:int in L.seats(sim,a):
			if _fen_permits(sim,a,t):opts.append(sim._opt(PLAY,-1,t,FEN,FEN))
	if sim._has_skill(a,XIE) and sim._hero_turn.used.get(XIE,-1)!=F.epoch(sim) and (not _weapons(sim).is_empty() or not _board_weapons(sim).is_empty()):
		opts.append(F.root(sim,PLAY,XIE,"擅械"))
	if sim._has_skill(a,JUN) and sim._players[a].get("b7_jun_locked",-1)!=sim._turn and L.seats(sim,a,false).any(func(t:int)->bool:return can_strike(sim,a,t)):
		opts.append(F.root(sim,PLAY,JUN,"峻攻"))

static func play(sim,a:int,op:Dictionary)->void:
	var key:=String(op.skill)
	if key==JUN:
		F.start(sim,FRAME,a,JUN,"price",{"quota":_price(sim,a),"picked":[]})
		return
	sim._hero_turn.used[key]=F.epoch(sim)
	L.skill(sim,a,key)
	if key==FEN:
		var t:=int(op.target)
		if not _fen_permits(sim,a,t):return
		if sim._players[t].linked:F.start(sim,FRAME,a,key,"zone",{"target":t})
		else:sim._set_linked(t,true,FEN)
	elif key==XIE:
		var pile:=_weapons(sim)
		if not pile.is_empty():
			var id:=int(pile[sim._rng.pick(pile.size())])
			sim._deck.erase(id)
			sim._gain_hand(a,id,key)
			sim._native_sp4_after_gain(a)
			sim._emit("gain",{"actor":a,"skill":key,"amount":1})
		else:
			var board:=_board_weapons(sim)
			if not board.is_empty():
				var t:=int(board[sim._rng.pick(board.size())])
				sim._snatch_card(a,t,{"action":"remove_weapon","card":sim._players[t].weapon},key)

static func play_open(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,YI) or p.get("b7_yi_asked",-1)==F.epoch(sim):return false
	p.b7_yi_asked=F.epoch(sim)
	F.start(sim,FRAME,a,YI,"stance")
	return true

static func sha_bonus(sim,a:int)->int:
	return int(sim._players[a].get("b7_yi_phase",-1)==F.epoch(sim) and sim._active==a)

static func after_dodge(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if f.effect!="sha" or not sim._present(a) or sim._players[a].get("b7_yi_draw",-1)!=sim._turn:return
	var seen:Array=f.get("b7_yi_hits",[])
	var index:=int(f.get("index",1))-1
	if index in seen:return
	seen.append(index)
	f.b7_yi_hits=seen
	sim._draw(a,1,[],YI)

static func specified(sim,card:Dictionary,t:int,index:int)->bool:
	var s:=int(card.source)
	if s==t or not sim._present(s) or not sim._present(t):return false
	if int(sim._players[s].hp)==int(sim._players[t].hp):
		for a:int in [s,t]:
			var stamp:="b7_deng_%d_%d"%[index,a]
			if card.has(stamp) or not sim._has_skill(a,DENG):continue
			card[stamp]=true
			F.start(sim,FRAME,a,DENG,"balance",{"target":t if a==s else s})
			return true
	# Freeze this target's declaration threshold; equipment may change while waiting for Shan.
	if sim._has_skill(s,XIE):
		var limits:Dictionary=card.get("b7_shan_limits",{})
		if not limits.has(str(index)):
			limits[str(index)]=2*sim._attack_reach(s,sim._equipment(s,"weapon"))
			card.b7_shan_limits=limits
	return false

static func _threshold(f:Dictionary)->int:
	return int(f.get("b7_shan_limits",{}).get(str(int(f.get("index",0))-1),-1))

static func filter_dodge(sim,f:Dictionary,opts:Array[Dictionary])->Array[Dictionary]:
	var n:=_threshold(f)
	if n<0:return opts
	return opts.filter(func(o:Dictionary)->bool:
		if o.action=="armor":return false # virtual Bagua/Bazhen provides no numbered Shan
		if o.action=="respond" and int(o.card)>=0:return int(sim._cards[int(o.card)].rank)>n
		return true)

static func note_response(sim,kind:String,e:Dictionary)->void:
	if kind!="respond" or e.get("card","")!="shan":return
	for i in range(sim._frames.size()-1,-1,-1):
		var f:Dictionary=sim._frames[i]
		if f.kind!="card":continue
		if f.effect=="sha" and _threshold(f)>=0:
			var faces:Array=e.get("materials",[])
			var face:Dictionary=e.get("shown",faces[0] if faces.size()==1 and faces[0] is Dictionary else {})
			f.b7_shan_rank=int(face.get("rank",0))
		return

static func rejects_dodge(sim,f:Dictionary)->bool:
	var threshold:=_threshold(f)
	if threshold<0:return false
	var rank:=int(f.get("b7_shan_rank",0))
	f.erase("b7_shan_rank")
	if rank>threshold:return false
	sim._emit("card_ineffective",{"actor":f.source,"target":f.target,"card":"shan","skill":XIE})
	return true

static func _in_reach(sim,hit:Dictionary)->Array:
	var c:=H.parent_card(sim,int(hit.get("b5_usage_ref",-1)))
	if c.is_empty() or c.effect!="sha":return []
	return c.get("materials",[]).filter(func(i:int)->bool:return i in sim._ordering or i in sim._discard)

static func damaged(sim,hit:Dictionary)->bool:
	var a:=int(hit.target)
	var t:=int(hit.source)
	if hit.has("b7_yong_offered") or hit.effect!="sha" or t<0 or t==a or not sim._present(a) or not sim._present(t) or not sim._has_skill(a,YONG) or int(sim._players[a].weapon)<0:return false
	var ids:=_in_reach(sim,hit)
	if ids.is_empty():return false
	hit.b7_yong_offered=true
	F.start(sim,FRAME,a,YONG,"recover",{"target":t,"ids":ids})
	return true

static func committed(sim,hit:Dictionary)->void:
	var c:=H.parent_card(sim,int(hit.get("b5_usage_ref",-1)))
	if not c.is_empty() and c.has("b7_jun_owner"):
		sim._players[int(c.b7_jun_owner)].b7_jun_locked=sim._turn

static func counter_damage(sim,f:Dictionary)->int:
	var c:=H.parent_card(sim,int(f.get("b5_usage_ref",-1)))
	return int(not c.is_empty() and c.get("b7_yong_unarmed",-1)==int(f.target) and not f.has("chain_from"))

static func project(sim,a:int,state:Dictionary)->void:
	if sim._has_skill(a,JUN):state.jungong={"next_cost":_price(sim,a),"locked":sim._players[a].get("b7_jun_locked",-1)==sim._turn}

static func _cast(sim,a:int,t:int,key:String,ids:Array,extra:Dictionary)->void:
	if not can_strike(sim,a,t):return
	var fields:={"sp4_virtual_sha":true,"b4_cast_nature":true}
	fields.merge(extra)
	sim.Gear.begin_sha(sim,a,t,ids,key,false,[t],false,0,"",-1,fields)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"stance":
			opts.append(F.choice(sim,f,"b7_yi_extra","本出牌阶段可多用一张杀"))
			opts.append(F.choice(sim,f,"b7_yi_draw","杀被闪抵消时摸一张牌"))
			opts.append(F.choice(sim,f,"b7_yi_both","背水：两项均选并流失一点体力"))
			F.ask(sim,f,a,opts,true,ASK,"毅烈：选择出牌阶段效果")
		"zone":F.ask(sim,f,a,H._zone(sim,f,a,t,"b7_fen_take",false),false,ASK,"奋命：获得横置角色的一张牌")
		"balance":
			opts.append(F.choice(sim,f,"b7_deng_draw","摸一张牌"))
			F.ask(sim,f,a,opts,true,ASK,"等力：指定目标或成为目标时体力相同")
		"price":
			opts.append(F.choice(sim,f,"b7_jun_hp","流失%d点体力"%int(f.quota)))
			if F.payables(sim,a).size()>=int(f.quota):opts.append(F.choice(sim,f,"b7_jun_pay","弃置%d张牌"%int(f.quota)))
			F.ask(sim,f,a,opts,true,ASK,"峻攻：选择本次代价")
		"cards":
			for id:int in F.payables(sim,a):
				if id not in f.picked:opts.append(F.card_option(sim,f,"b7_jun_card",id))
			F.ask(sim,f,a,opts,true,ASK,"峻攻：选足指定数量")
		"target":
			for s:int in L.seats(sim,a,false):
				if can_strike(sim,a,s):opts.append(F.peer_option(sim,f,"b7_jun_target",s))
			F.ask(sim,f,a,opts,true,ASK,"选择普通杀目标（不限距离和次数）")
		"strike":
			F.close(sim)
			if sim._present(a) and int(sim._players[a].hp)>0:_cast(sim,a,t,JUN,[],{"b7_jun_owner":a})
		"recover":
			opts.append(F.choice(sim,f,"b7_yong_gain","获得此次杀的实体牌并反击",-1,t))
			F.ask(sim,f,a,opts,true,ASK,"异勇：收回处理中的实体，并将它们当成普通杀")
		"retaliate":
			F.close(sim)
			if not f.got.is_empty() and f.got.all(func(id:int)->bool:return id in sim._players[a].hand and sim._native_material_allowed(a,id)):
				_cast(sim,a,t,YONG,f.got,{"b7_yong_unarmed":t if int(sim._players[t].weapon)<0 else -1})

static func apply(sim,who:int,op:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var id:=int(op.get("card",-1))
	match String(op.action):
		"pass":F.close(sim)
		"b7_yi_extra","b7_yi_draw","b7_yi_both":
			F.close(sim)
			L.skill(sim,a,YI)
			if op.action!="b7_yi_draw":sim._players[a].b7_yi_phase=F.epoch(sim)
			if op.action!="b7_yi_extra":sim._players[a].b7_yi_draw=sim._turn
			if op.action=="b7_yi_both":L.CV.lose_hp(sim,a,1,YI)
		"b7_fen_take":
			F.close(sim)
			sim._snatch_card(a,t,{"action":op.zone,"card":id},FEN)
		"b7_deng_draw":
			F.close(sim)
			L.skill(sim,a,DENG)
			sim._draw(a,1,[],DENG)
		"b7_jun_hp","b7_jun_pay":
			f.hp_cost=op.action=="b7_jun_hp"
			f.step="target" if f.hp_cost else "cards"
		"b7_jun_card":
			f.picked.append(id)
			if f.picked.size()>=int(f.quota):f.step="target"
		"b7_jun_target":
			f.target=int(op.target)
			f.step="strike"
			var p:Dictionary=sim._players[a]
			p.b7_jun_count=int(f.quota)
			p.b7_jun_turn=sim._turn
			L.skill(sim,a,JUN)
			if f.hp_cost:L.CV.lose_hp(sim,a,int(f.quota),JUN)
			else:
				sim._native_move_begin(a)
				for card:int in f.picked:sim._discard_held(a,card,JUN)
				sim._native_move_end()
		"b7_yong_gain":
			f.step="retaliate"
			f.got=[]
			L.skill(sim,a,YONG)
			for card:int in f.ids:
				if card not in sim._ordering and card not in sim._discard:continue
				sim._ordering.erase(card)
				sim._discard.erase(card)
				D._unmask(sim,card)
				f.got.append(card)
			if not f.got.is_empty():
				sim._gain_hand_many(a,f.got,YONG)
				sim._native_sp4_after_gain(a,f.got.size())
				sim._emit("gain",{"actor":a,"amount":f.got.size(),"skill":YONG})
