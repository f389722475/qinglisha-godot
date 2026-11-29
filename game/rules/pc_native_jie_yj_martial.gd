extends RefCounted
## 原生界韩当 11188／界曹休 1062。434 解烦、760 千驹沿用已登记的相同原生编号。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Min := preload("res://rules/pc_native_xinghe_ministers.gd")
const GONG := "jie_yj_gongqi"
const QING := "jie_yj_qingxi"
const FRAME := "b5_jie_yj_martial"
const ASK := "pc_native_xinghe5_martial_choice"
const PLAY := "pc_native_xinghe5_gong_play"

static func wide(sim,a:int,spending_mount:=false,materials:Array=[])->bool:
	if not sim._has_skill(a,GONG):return false
	var p:Dictionary=sim._players[a]
	# The relic inventory has its own combined slot. A paid horse does not grant range to its own use.
	for slot:String in sim._equip_slots():
		var id:=int(p.get(slot,-1))
		if id<0 or id in materials or (materials.is_empty() and spending_mount and slot in ["offensive_mount","combined_mount"]):continue
		if F.C.definition(sim._cards[id].type).get("kind","") in ["offensive_mount","defensive_mount","combined_mount"]:return true
	return false

static func _costs(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return F.Cat.category(sim._cards[id].type)>0)

static func _peers(sim,a:int)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:return not Min.zones(sim,a,t,GONG,"b513_gong_drop","he").is_empty())

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,GONG) and sim._players[a].get("b513_gong",-1)!=F.epoch(sim) and not _costs(sim,a).is_empty() and not _peers(sim,a).is_empty():
		opts.append(F.root(sim,PLAY,GONG,"弓骑：弃一张非基本牌，再弃置其他角色的一张牌"))

static func begin(sim,a:int)->void:
	F.start(sim,FRAME,a,GONG,"gong_pay")

static func outgoing(sim,h:Dictionary)->bool:
	var a:=int(h.source);var t:=int(h.target)
	if a<0 or a==t or not sim._present(a) or not sim._present(t) or int(h.get("amount",1))<=0 or h.get("b4_unreal",false) or h.get("b513_qing_asked",false):return false
	if not sim._has_skill(a,QING) or sim._players[a].get("b513_qing",-1)==sim._turn:return false
	h.b513_qing_asked=true
	F.start(sim,FRAME,a,QING,"qing_offer",{"target":t,"ref":int(h.id)})
	return true

static func _extra(sim,f:Dictionary)->void:
	F.close(sim)
	if sim._frames.is_empty():return
	var h:Dictionary=sim._frames.back()
	if h.kind=="damage" and h.id==f.ref:h.amount=int(h.get("amount",1))+1

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var opts:Array[Dictionary]=[]
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"gong_pay":
			for id:int in _costs(sim,a):opts.append(F.card_option(sim,f,"b513_gong_cost",id))
			F.ask(sim,f,a,opts,true,ASK,"弓骑：选择自己的一张非基本牌")
		"gong_peer":
			for other:int in _peers(sim,a):opts.append(F.peer_option(sim,f,"b513_gong_peer",other))
			F.ask(sim,f,a,opts,true,ASK,"弓骑：确认目标后才支付所选牌")
		"gong_drop":F.ask(sim,f,a,Min.zones(sim,a,t,GONG,"b513_gong_drop","he"),false,ASK,"弓骑：弃置目标的一张牌")
		"qing_offer":F.ask(sim,f,a,[F.choice(sim,f,"b513_qing_offer","发动倾袭",-1,t)],true,ASK,"倾袭：本回合限一次")
		"qing_choice":
			opts.append(F.choice(sim,f,"b513_qing_plus","令本次伤害增加1点"))
			if sim._native_sp_discard_cards(t,sim._players[t].hand).size()>=int(f.price):
				opts.append(F.choice(sim,f,"b513_qing_discard","弃置 %d 张手牌" % f.price))
			F.ask(sim,f,t,opts,false,ASK,"倾袭：由受伤角色决定")
		"qing_pay":
			for id:int in sim._native_sp_discard_cards(t,sim._players[t].hand):
				if id not in f.picked:opts.append(F.card_option(sim,f,"b513_qing_card",id))
			F.ask(sim,f,t,opts,false,ASK,"倾袭：只允许手牌，不得以装备区代付")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	match String(o.action):
		"pass":F.close(sim)
		"b513_gong_cost":f.payment=int(o.card);f.step="gong_peer"
		"b513_gong_peer":
			if int(f.payment) not in _costs(sim,a):F.close(sim);return
			f.target=int(o.target);f.step="gong_drop";sim._players[a].b513_gong=F.epoch(sim)
			sim._emit("skill",{"actor":a,"target":int(f.target),"skill":GONG})
			sim._discard_held(a,int(f.payment),GONG)
		"b513_gong_drop":F.close(sim);sim._remove_zone_card(t,o.zone,GONG,a)
		"b513_qing_offer":
			sim._players[a].b513_qing=sim._turn
			f.price=maxi(1,4-int(sim._distance(a,t)));f.step="qing_choice"
			sim._emit("skill",{"actor":a,"target":t,"skill":QING})
		"b513_qing_plus":_extra(sim,f)
		"b513_qing_discard":f.picked=[];f.step="qing_pay"
		"b513_qing_card":
			f.picked.append(int(o.card))
			if f.picked.size()!=int(f.price):return
			var ids:Array=f.picked.duplicate();F.close(sim);sim._native_move_begin()
			for id:int in ids:sim._discard_held(t,id,QING)
			sim._native_move_end()
