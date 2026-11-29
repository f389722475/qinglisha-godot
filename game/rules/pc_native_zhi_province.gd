extends RefCounted
## 刘璋。势力由已有在场角色决定；“生”的实体只在武将牌、手牌之间移动一次。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const FRAME := "b5_zhi_province"
const ASK := "pc_native_zhi5_province_choice"
const JU := "zhi_jutu"
const YAO := "zhi_yaohu"
const HUAI := "zhi_huaibi"
const PILE := "zhi_sheng"

static func _factions(sim)->Array:
	var result:Array=[]
	for t:int in L.seats(sim,sim._active):
		var faction:=String(sim._effective_faction(t))
		if not faction.is_empty() and faction not in result:result.append(faction)
	return result

static func _count(sim,a:int)->int:
	var faction:=String(sim._players[a].get("b9_y_faction",""))
	if faction.is_empty():return 0
	return L.seats(sim,a).filter(func(t:int)->bool:return sim._effective_faction(t)==faction).size()

static func hand_delta(sim,a:int)->int:
	return _count(sim,a) if sim._native_lord_eligible(a,HUAI) else 0

static func turn_open(sim,a:int)->bool:
	if not sim._has_skill(a,YAO) or sim._players[a].get("b9_y_round",-1)==sim._round or _factions(sim).is_empty():return false
	sim._players[a].b9_y_round=sim._round
	F.start(sim,FRAME,a,YAO,"faction")
	return true

static func prepare(sim,a:int)->bool:
	if not sim._has_skill(a,JU) or sim._players[a].get("b9_ju_turn",-1)==sim._turn:return false
	sim._players[a].b9_ju_turn=sim._turn
	L.skill(sim,a,JU)
	F.start(sim,FRAME,a,JU,"draw",{"picked":[]})
	var pile:=L.pile(sim,a,PILE).duplicate()
	if not pile.is_empty():_withdraw(sim,a,a,pile,JU)
	return true

static func _withdraw(sim,a:int,t:int,ids:Array,key:String)->void:
	var rest:=L.pile(sim,a,PILE)
	var got:Array=[]
	for id:int in ids:
		if id in rest:rest.erase(id);got.append(id)
	if got.is_empty():return
	L._assign(sim,a,PILE,rest);sim._gain_hand_many(t,got,key);sim._native_sp4_after_gain(t,got.size())
	L.pile_changed(sim,true)
	sim._emit("general_take",{"actor":t,"source":a,"pile":PILE,"amount":got.size(),"skill":key})

static func play_open(sim,t:int)->bool:
	var p:Dictionary=sim._players[t]
	if p.get("b9_y_open",-1)!=F.epoch(sim):
		p.b9_y_open=F.epoch(sim);p.b9_y_seen=[]
	for a:int in L.seats(sim,t,false):
		if a in p.b9_y_seen or not sim._has_skill(a,YAO) or L.pile(sim,a,PILE).is_empty() or sim._players[a].get("b9_y_faction","")!=sim._effective_faction(t):continue
		p.b9_y_seen.append(a)
		L.skill(sim,a,YAO)
		F.start(sim,FRAME,a,YAO,"take",{"target":t})
		return true
	return false

static func _huntable(sim,owner:int,holder:int,t:int)->bool:
	# Use the holder's real attack range, not Liu Zhang's range and not the general free-distance retaliation helper.
	return t!=owner and t!=holder and sim._present(t) and sim.Drill6.reach(sim,holder,t) and sim._native_target_allowed(holder,t,"sha")

static func _debt(sim,t:int,a:int)->void:
	var p:Dictionary=sim._players[t]
	if p.get("b9_y_epoch",-1)!=F.epoch(sim):p.b9_y_creditors=[]
	p.b9_y_epoch=F.epoch(sim)
	if a not in p.b9_y_creditors:p.b9_y_creditors.append(a)

static func designated(sim,c:Dictionary)->bool:
	var t:=int(c.source)
	if t<0 or t!=sim._active or sim._phase!="play" or c.has("b73_all_canceled") or c.get("delay_resolution",false) or not sim.Records4._damage_card(String(c.effect)):return false
	if (c.effect=="sha" and c.step!="sha_specify") or (c.effect!="sha" and c.step!="start"):return false
	var p:Dictionary=sim._players[t]
	if p.get("b9_y_epoch",-1)!=F.epoch(sim):return false
	var targets:Array=sim._native_declared_targets(c)
	for a:int in p.get("b9_y_creditors",[]):
		var flag:="b9_y_bill_"+str(a)
		if c.has(flag) or a not in targets or not sim._present(a):continue
		c[flag]=true
		F.start(sim,FRAME,a,YAO,"pay",{"target":t,"ref":int(c.id),"picked":[]})
		return true
	return false

static func _cancel(sim,f:Dictionary)->void:
	var a:=int(f.source);var c:=H.parent_card(sim,int(f.ref))
	F.close(sim)
	if c.is_empty():return
	var remaining:Array=sim._native_declared_targets(c).duplicate();remaining.erase(a)
	if remaining.is_empty():c.b73_all_canceled=YAO
	else:
		c.b73_targets=remaining.duplicate()
		sim.SPTargets._switch_targets(sim,c,remaining)
	sim._emit("target_cancelled",{"actor":a,"source":c.source,"target":a,"card":c.effect,"skill":YAO})

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var opts:Array[Dictionary]=[]
	match String(f.step):
		"faction":
			for fac:String in _factions(sim):
				var o:=F.choice(sim,f,"b9_y_faction",fac);o.faction=fac;o.id+="_"+fac;opts.append(o)
			F.ask(sim,f,a,opts,false,ASK,"邀虎：选择场上实际存在的一种势力")
		"draw":
			f.n=_count(sim,a);f.step="store"
			sim._draw(a,int(f.n)+1,[],JU)
		"store":
			var held:=G.transferable(sim,a)
			if f.picked.size()>=mini(int(f.n),held.size()):
				F.close(sim)
				if not f.picked.is_empty():L._park(sim,a,PILE,f.picked,a,JU)
				return
			for id:int in held:
				if id not in f.picked:opts.append(F.card_option(sim,f,"b9_ju_store",id))
			F.ask(sim,f,a,opts,false,ASK,"据土：将所选牌置于武将牌上，称为生")
		"take":
			for id:int in L.pile(sim,a,PILE):opts.append(F.card_option(sim,f,"b9_y_take",id))
			F.ask(sim,f,t,opts,false,ASK,"邀虎：由你挑选一张生")
		"victim":
			for peer:int in L.seats(sim,t,false):
				if _huntable(sim,a,t,peer):opts.append(F.peer_option(sim,f,"b9_y_victim",peer))
			if opts.is_empty():F.close(sim);_debt(sim,t,a);return
			F.ask(sim,f,a,opts,false,ASK,"邀虎：为其指定攻击范围内的另一名角色")
		"ultimatum":
			var v:=int(f.victim)
			if _huntable(sim,a,t,v):
				for r:Dictionary in sim._native_sp_timed_sha_options(t,v):
					var o:Dictionary=r.duplicate();o.route=r;o.action="b9_y_sha";o.label="使用杀（不计次数）";opts.append(o)
			opts.append(F.choice(sim,f,"b9_y_refuse","本阶段使用伤害牌指定刘璋时须交两张牌"))
			F.ask(sim,f,t,opts,false,ASK,"邀虎：由获得生的人决定是否出杀")
		"pay":
			var held:=G.transferable(sim,t)
			if held.size()<2:_cancel(sim,f);return
			for id:int in held:
				if id not in f.picked:opts.append(F.card_option(sim,f,"b9_y_pay",id))
			F.ask(sim,f,t,opts,true,ASK,"交给刘璋两张牌，否则取消对刘璋的目标")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	match String(o.action):
		"b9_y_faction":
			F.close(sim);sim._players[a].b9_y_faction=o.faction;L.skill(sim,a,YAO)
			sim._emit("faction_mark",{"actor":a,"skill":YAO,"faction":o.faction})
		"b9_ju_store":f.picked.append(int(o.card))
		"b9_y_take":
			f.step="victim";_withdraw(sim,a,t,[int(o.card)],YAO)
		"b9_y_victim":f.victim=int(o.target);f.step="ultimatum"
		"b9_y_sha":
			F.close(sim);sim._native_sp_timed_sha(t,int(f.victim),o.route)
		"b9_y_refuse":F.close(sim);_debt(sim,t,a)
		"pass":_cancel(sim,f)
		"b9_y_pay":
			f.picked.append(int(o.card))
			if f.picked.size()==2:F.close(sim);G.send(sim,t,a,f.picked,YAO)

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b9_y_faction"):state.yaohu_faction=p.b9_y_faction
	var ids:=L.pile(sim,a,PILE)
	if not ids.is_empty():state.sheng_cards=D.faces(sim,ids)
