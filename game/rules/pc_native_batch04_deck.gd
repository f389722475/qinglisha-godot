extends RefCounted
## 同一张实体牌在牌堆、处理区、手牌和弃牌堆之间移动。私看的处理牌不能因旧轮次亮过而再次公开。
const F := preload("res://rules/pc_native_batch04_choices.gd")

static func lift(sim,n:int,private_view:=false)->Array[int]:
	var ids:Array[int]=[]
	for i in maxi(0,n):
		var id:int=sim._pop_draw()
		if id<0:break
		ids.append(id)
		sim._ordering.append(id)
		if private_view:
			var hidden:Array=sim._v5_state.get("b4_private_order",[])
			hidden.append(id)
			sim._v5_state.b4_private_order=hidden
	return ids

static func faces(sim,ids:Array)->Array:
	return ids.map(func(id:int)->Dictionary:return sim._public_card(id))

static func reveal(sim,a:int,key:String,ids:Array)->void:
	if not ids.is_empty():sim._emit("skill_reveal",{"actor":a,"skill":key,"shown_cards":faces(sim,ids)})

static func _unmask(sim,id:int)->void:
	if not sim._v5_state.has("b4_private_order"):return
	sim._v5_state.b4_private_order.erase(id)
	if sim._v5_state.b4_private_order.is_empty():sim._v5_state.erase("b4_private_order")

static func discard(sim,ids:Array)->void:
	for id:int in ids:
		_unmask(sim,id)
		sim._discard_ordered(id,false)

static func gain(sim,a:int,ids:Array,skill:String,from_discard:=false)->int:
	var got:Array[int]=[]
	var source:Array=sim._discard if from_discard else sim._ordering
	for id:int in ids:
		if id in source:
			source.erase(id)
			_unmask(sim,id)
			got.append(id)
	if not got.is_empty():
		sim._gain_hand_many(a,got,skill)
		sim._native_sp4_after_gain(a,got.size())
		sim._emit("gain",{"actor":a,"skill":skill,"amount":got.size()})
	return got.size()

static func stack(sim,ids:Array,top:bool,from_discard:=false)->void:
	var src:Array=sim._discard if from_discard else sim._ordering
	var order:Array=ids.duplicate()
	if top:order.reverse()
	for id:int in order:
		if id in src:
			src.erase(id)
			_unmask(sim,id)
			if top:sim._deck.push_front(id)
			else:sim._deck.push_back(id)

static func give_random_zone(sim,a:int,t:int,key:String)->int:
	var choices:Array=sim._zone_choices(t,false,a)
	var weighted:Array=[]
	for op:Dictionary in choices:
		if op.action=="hidden":
			# Equip and hand material have equal probability per card, not per zone.
			for i in sim._players[t].hand.size():weighted.append(op)
		else:weighted.append(op)
	if weighted.is_empty():return -1
	return sim._snatch_card(a,t,weighted[sim._rng.pick(weighted.size())],key)

static func info(sim,ids:Array)->String:
	var names:=PackedStringArray()
	for id:int in ids:
		var c:Dictionary=sim._public_card(id)
		names.append("%s %s%d"%[F.C.card_name(c.type),c.suit,int(c.rank)])
	return "、".join(names)
