extends RefCounted
## 嵇康（PC 392）：选目标、支付、逐人比装备为三个独立步骤。残韵的历史属于获得技能的玩家。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const HP := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b5_yj_strings"
const ASK := "pc_native_yj5_strings_choice"
const PLAY := "pc_native_yj5_strings_play"
const QING := "yj5_qingxian"
const JUE := "yj5_juexiang"
const CAN := "yj5_canyun"

static func peers(sim, a: int, key: String) -> Array:
	var old: Array=sim._players[a].get("b5_can_spent",[]) if key==CAN else []
	return L.seats(sim,a,false).filter(func(t: int) -> bool:return t not in old)

static func append_play(sim, a: int, opts: Array[Dictionary]) -> void:
	if sim._players[a].hp<=0 or F.payables(sim,a).is_empty():return
	for key: String in [QING,CAN]:
		if sim._has_skill(a,key) and sim._players[a].get(key+"_phase",-1)!=F.epoch(sim) and not peers(sim,a,key).is_empty():
			opts.append(F.root(sim,PLAY,key,("清弦" if key==QING else "残韵")+"：选择角色，弃置等量的牌"))

static func death(sim, killer: int, victim: int, reason: String) -> bool:
	var p: Dictionary=sim._players[victim]
	if reason=="possession" or p.get("b5_jue_death",false) or not sim._has_skill(victim,JUE):return false
	p.b5_jue_death=true
	F.start(sim,FRAME,victim,JUE,"punish",{"killer":killer,"reason":reason})
	return true

static func _resume(sim, f: Dictionary) -> void:
	F.close(sim)
	sim._after_death_skills(int(f.killer),int(f.source),String(f.reason))

static func equipment(sim, t: int) -> int:
	var n:=0
	for slot: String in sim._equip_slots():
		if int(sim._players[t].get(slot,-1))>=0:n+=1
	return n

static func _grant(sim, t: int, key: String) -> void:
	var p: Dictionary=sim._players[t]
	if not sim._has_skill(t,key,true):
		var ids: Array=p.get("hero_gained",[])
		if key not in ids:ids.append(key)
		p.hero_gained=ids
		var grants: Dictionary=p.get("b5_string_grants",{})
		grants[key]=11055 if key==CAN else 11054
		p.b5_string_grants=grants
		sim._emit("skill_gained",{"actor":t,"skills":[key],"reason":JUE})

static func _clubs(sim, a: int, f: Dictionary) -> Array[Dictionary]:
	var opts: Array[Dictionary]=[]
	for t: int in L.seats(sim,a):
		for z: Dictionary in sim._zone_choices(t,true,a):
			if z.action=="hidden" or int(z.card)<0:continue
			if Wu.suit(sim,t,int(z.card),false,z.action=="remove_judgment")!="club":continue
			var o:=F.choice(sim,f,"b5_jue_club",F.C.card_name(z.effective),int(z.card),t)
			o.zone=z.action
			o.shown=sim._public_card(int(z.card))
			opts.append(o)
	return opts

static func _flip(xs: Array, id: int) -> void:
	if id in xs:xs.erase(id)
	else:xs.append(id)

static func step(sim, f: Dictionary) -> void:
	var a:=int(f.source)
	var owner:=a
	var opts: Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"targets":
			optional=true
			var cap:=mini(int(sim._players[a].hp),F.payables(sim,a).size())
			for t: int in peers(sim,a,String(f.effect)):
				if t not in f.seats and f.seats.size()>=cap:continue
				var o:=F.peer_option(sim,f,"b5_string_peer",t)
				o.selected=t in f.seats
				opts.append(o)
			if not f.seats.is_empty():opts.append(F.choice(sim,f,"b5_string_cost","确定目标，选择弃牌"))
			hint="选择至多体力值名不同的其他角色"
		"price":
			optional=true
			for id: int in F.payables(sim,a):
				if id not in f.price and f.price.size()>=f.seats.size():continue
				var o:=F.card_option(sim,f,"b5_string_card",id)
				o.selected=id in f.price
				opts.append(o)
			if f.price.size()==f.seats.size():opts.append(F.choice(sim,f,"b5_string_commit","弃置这些牌并奏弦"))
			hint="选择与目标数相等的牌"
		"resolve":
			if not sim._present(a):
				F.close(sim)
				return
			if int(f.i)>=f.seats.size():
				F.close(sim)
				if f.seats.size()==int(f.x):sim._draw(a,1,[],String(f.effect))
				return
			var t:=int(f.seats[f.i])
			f.i+=1
			if sim._present(t):
				var delta:=equipment(sim,t)-equipment(sim,a)
				if delta<0:
					if sim._can_recover(t):sim._heal(a,t,String(f.effect))
				elif delta==0:sim._draw(t,1,[],String(f.effect))
				else:HP.lose_hp(sim,t,1,String(f.effect))
			return
		"punish":
			f.step="killer_hp"
			L.skill(sim,a,JUE)
			var k:=int(f.killer)
			if k>=0 and sim._present(k):
				sim._native_move_begin()
				var lion:=false
				for slot: String in sim._equip_slots():
					if sim._discard_equipment(k,slot,JUE,true,k):lion=true
				sim._native_move_end()
				if lion:sim._heal(k,k,"baiyin")
			return
		"killer_hp":
			f.step="legacy"
			var k:=int(f.killer)
			if k>=0 and sim._present(k):HP.lose_hp(sim,k,1,JUE)
			return
		"legacy":
			for t: int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"b5_jue_give",t))
			if opts.is_empty():
				_resume(sim,f)
				return
			optional=true
			hint="绝响：可选择一名其他角色获得残韵"
		"club":
			owner=int(f.recipient)
			if sim._present(owner):opts=_clubs(sim,owner,f)
			if opts.is_empty():
				_resume(sim,f)
				return
			optional=true
			hint="绝响：可弃置场上一张梅花牌，获得绝响"
		"return":
			_resume(sim,f)
			return
	F.ask(sim,f,owner,opts,optional,ASK,hint)

static func apply(sim, owner: int, op: Dictionary, f: Dictionary) -> void:
	var a:=int(f.source)
	var key:=String(f.effect)
	var t:=int(op.target)
	var id:=int(op.card)
	match String(op.action):
		"pass":
			if key==JUE:_resume(sim,f)
			else:F.close(sim)
		"b5_string_peer":_flip(f.seats,t)
		"b5_string_cost":f.step="price"
		"b5_string_card":_flip(f.price,id)
		"b5_string_commit":
			var p: Dictionary=sim._players[a]
			p[key+"_phase"]=F.epoch(sim)
			f.x=int(p.hp)
			var selected: Array=f.seats
			f.seats=L.seats(sim,a,false).filter(func(s: int)->bool:return s in selected)
			if key==CAN:
				var spent: Array=p.get("b5_can_spent",[])
				spent.append_array(f.seats)
				p.b5_can_spent=spent
			f.step="resolve"
			f.i=0
			sim._emit("skill",{"actor":a,"targets":f.seats.duplicate(),"skill":key})
			sim._native_move_begin()
			var lion:=false
			for material: int in f.price:
				if sim._discard_held(a,material,key,true):lion=true
			sim._native_move_end()
			if lion:sim._heal(a,a,"baiyin")
		"b5_jue_give":
			f.recipient=t
			f.step="club"
			_grant(sim,t,CAN)
		"b5_jue_club":
			f.step="return"
			if sim._remove_zone_card(t,{"action":op.zone,"card":id},JUE,owner)>=0:
				var still_on_table: bool=L.he(sim,t).has(id) or sim._players[t].judgment.any(func(entry: Dictionary)->bool:return int(entry.id)==id)
				if not still_on_table:_grant(sim,owner,JUE)
