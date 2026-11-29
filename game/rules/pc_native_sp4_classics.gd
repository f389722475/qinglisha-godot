extends RefCounted
## 马日磾、兴王濬。六经按 PC Utils.lua:6607–6645 判类，特别是具有伤害属性的【闪电】属于诗。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const Gift := preload("res://rules/pc_native_batch04_gifts.gd")
const FRAME := "b4_classics"
const ASK := "pc_native_sp4_classics_choice"
const PLAY := "pc_native_sp4_classics_play"
const CHENG := "sp4_chengye"
const BU := "sp4_buxu"
const LIU := "jsrg_chengliu"
const JIAN := "jsrg_jianlou"
const PILE := "典"
const LABELS := ["诗经","尚书","仪礼","易经","乐经","春秋"]
# Native 4.6.1 SpellData rows with BOTH SPELL_TYPE_STRATAGEM (2) and SPELL_TYPE_SHANGHAI (2097152).
const DAMAGE_NAMES := ["万箭齐发","决斗","南蛮入侵","奇正相生","水淹七军","火攻","火烧连营","趁火打劫","闪电","阵前交锋"]

static func slot(sim,id:int)->int:
	var card:=String(sim._cards[id].type)
	if card in ["sha","shan","tao","jiu"]:return 1
	if card=="wuxie":return 2
	if card=="wuzhong":return 3
	if card=="lebu":return 4
	if F.Cat.category(card)==2:return 5
	return 0 if F.C.card_name(card) in DAMAGE_NAMES else -1

static func missing(sim,a:int)->Array[int]:
	var result:Array[int]=[0,1,2,3,4,5]
	for id:int in L.pile(sim,a,PILE):result.erase(slot(sim,id))
	return result

static func _field_kind(sim,id:int)->bool:
	var card:=String(sim._cards[id].type)
	return F.Cat.category(card)==2 or F.C.definition(card).get("kind","")=="delayed"

static func _record(sim,from:int,id:int,field:bool)->void:
	if id<0 or id not in sim._discard or (field and not _field_kind(sim,id)):return
	var q:Array=sim._v5_state.get("b4_dian_drops",[])
	var book:=slot(sim,id)
	for a:int in L.seats(sim,sim._active):
		if a!=from and book>=0 and sim._has_skill(a,CHENG) and book in missing(sim,a):
			q.append({"a":a,"id":id,"key":CHENG})
		if field and F.Cat.category(String(sim._cards[id].type))==2 and sim._has_skill(a,JIAN) and sim._players[a].get("b4_jian_turn",-1)!=sim._turn:
			var existing:Dictionary={}
			for r:Dictionary in q:
				if r.a==a and r.key==JIAN:existing=r;break
			if existing.is_empty():q.append({"a":a,"ids":[id],"key":JIAN})
			elif id not in existing.ids:existing.ids.append(id)
	if not q.is_empty():sim._v5_state.b4_dian_drops=q

static func board(sim,a:int,id:int)->void:
	_record(sim,a,id,true)

static func finished(sim,f:Dictionary)->void:
	var id:=int(f.get("material",-1))
	if f.get("delay_resolution",false):
		if f.effect=="shandian" and int(f.get("target",-1))>=0:board(sim,int(f.target),id)
	elif f.get("sp4_literal",false) and id>=0 and String(sim._cards[id].type)==String(f.effect):
		_record(sim,int(f.source),id,false)
	# Real counter/dodge cards held in ordering are eligible only at the actual discard.
	var waiting:Dictionary=sim._v5_state.get("b4_dian_ordered",{})
	for k:String in waiting.keys():
		if int(waiting[k].parent)==int(f.id):waiting.erase(k)

static func response(sim,kind:String,e:Dictionary)->void:
	if kind!="respond" or not F.is_use(kind,e) or e.get("virtual",false):return
	var shown:Dictionary=e.get("shown",{})
	var id:=int(shown.get("id",-1))
	var a:=int(e.get("actor",-1))
	if id<0 or a<0 or String(sim._cards[id].type)!=String(e.card):return
	if id in sim._discard:_record(sim,a,id,false)
	elif id in sim._ordering:
		var data:Dictionary=sim._v5_state.get("b4_dian_ordered",{})
		var parent:=-1
		for i in range(sim._frames.size()-1,-1,-1):
			if sim._frames[i].kind=="card":
				parent=int(sim._frames[i].id)
				break
		if parent>=0:
			data[str(id)]={"from":a,"parent":parent}
			sim._v5_state.b4_dian_ordered=data

static func ordered_discard(sim,id:int)->void:
	var data:Dictionary=sim._v5_state.get("b4_dian_ordered",{})
	if data.has(str(id)):
		var a:=int(data[str(id)].from)
		data.erase(str(id))
		_record(sim,a,id,false)

static func gained(sim,ids:Array)->void:
	var data:Dictionary=sim._v5_state.get("b4_dian_ordered",{})
	for id:int in ids:data.erase(str(id))

static func _store(sim,a:int,id:int,source:Array,key:String)->void:
	if id not in source or slot(sim,id) not in missing(sim,a):return
	source.erase(id)
	var cards:Array=L.pile(sim,a,PILE).duplicate()
	cards.append(id)
	L._assign(sim,a,PILE,cards)
	L.pile_changed(sim,true)
	sim._emit("general_store",{"actor":a,"skill":key,"pile":PILE,"shown":sim._public_card(id),"volume":LABELS[slot(sim,id)]})

static func flush(sim)->bool:
	var q:Array=sim._v5_state.get("b4_dian_drops",[])
	while not q.is_empty():
		var job:Dictionary=q.pop_front()
		var a:=int(job.a)
		if not sim._present(a) or not sim._has_skill(a,String(job.key)):continue
		if job.key==CHENG:
			var id:=int(job.id)
			if id not in sim._discard or slot(sim,id) not in missing(sim,a):continue
			L.skill(sim,a,CHENG)
			_store(sim,a,id,sim._discard,CHENG)
			return true
		var options:Array=job.ids.filter(func(id:int)->bool:return id in sim._discard)
		if options.is_empty() or _pay(sim,a).is_empty() or sim._players[a].get("b4_jian_turn",-1)==sim._turn:continue
		F.start(sim,FRAME,a,JIAN,"offer",{"pieces":options})
		return true
	return false

static func cleanup(sim,a:int)->void:
	var cards:=L.pile(sim,a,PILE)
	for id:int in cards.duplicate():
		cards.erase(id)
		sim._to_discard(id)

static func play_open(sim,a:int)->bool:
	if sim._hero_turn.get("b4_dian_play",-1)==F.epoch(sim):return false
	sim._hero_turn.b4_dian_play=F.epoch(sim)
	if not sim._has_skill(a,CHENG) or not missing(sim,a).is_empty():return false
	var pile:=L.pile(sim,a,PILE)
	var ids:Array[int]=[]
	ids.assign(pile)
	pile.clear()
	L.skill(sim,a,CHENG)
	L.pile_changed(sim,false)
	sim._gain_hand_many(a,ids,CHENG)
	sim._native_sp4_after_gain(a,ids.size())
	return true

static func _pay(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return Gift.AE.payable(sim,a,id))

static func _bu_cost(sim,a:int)->int:
	var p:Dictionary=sim._players[a]
	return 1+int(p.get("b4_bu_count",0)) if p.get("b4_bu_epoch",-1)==F.epoch(sim) else 1

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,BU) and sim._has_skill(a,CHENG) and not missing(sim,a).is_empty() and _pay(sim,a).size()>=_bu_cost(sim,a):
		opts.append(F.root(sim,PLAY,BU,"补续：弃置 %d 张牌并补一部缺失的经"%_bu_cost(sim,a)))

static func open(sim,a:int)->void:
	F.start(sim,FRAME,a,BU,"cost",{"picked":[],"n":_bu_cost(sim,a)})

static func _equipment_count(sim,a:int)->int:
	return L.he(sim,a).size()-sim._players[a].hand.size()

static func _targets(sim,a:int)->Array:
	var used:Array=sim._hero_turn.get("b4_chengliu_"+str(a),[])
	return L.seats(sim,a,false).filter(func(t:int)->bool:return t not in used and _equipment_count(sim,t)<_equipment_count(sim,a))

static func prepare(sim,a:int)->bool:
	if not sim._has_skill(a,LIU) or sim._hero_turn.get("b4_chengliu_epoch",-1)==F.epoch(sim) or _targets(sim,a).is_empty():return false
	sim._hero_turn.b4_chengliu_epoch=F.epoch(sim)
	F.start(sim,FRAME,a,LIU,"pick")
	return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):
		F.close(sim)
		return
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"cost":
			var allowed:=_pay(sim,a)
			if allowed.size()<int(f.n):
				F.close(sim)
				return
			f.picked=f.picked.filter(func(id:int)->bool:return id in allowed)
			for id:int in allowed:
				if f.picked.size()>=int(f.n) and id not in f.picked:continue
				var o:=F.card_option(sim,f,"sp4_book_toggle",id)
				o.selected=id in f.picked
				opts.append(o)
			if f.picked.size()==int(f.n):opts.append(F.choice(sim,f,"sp4_book_commit","确定支付"))
			optional=true
			hint="补续：选择 %d 张牌"%int(f.n)
		"volume":
			for v:int in missing(sim,a):
				var o:=F.choice(sim,f,"sp4_book_volume","补续《"+LABELS[v]+"》")
				o.volume=v
				o.id+=":"+str(v)
				opts.append(o)
			hint="指定缺失的六经之一"
		"offer":
			var available:Array=f.pieces.filter(func(id:int)->bool:return id in sim._discard)
			if available.is_empty():
				F.close(sim)
				return
			for id:int in _pay(sim,a):opts.append(F.card_option(sim,f,"sp4_book_jian_cost",id))
			optional=true
			hint="舰楼：弃置一张牌，获得这次从场上进入弃牌堆的一张装备"
		"salvage":
			for id:int in f.pieces:
				if id in sim._discard:opts.append(F.card_option(sim,f,"sp4_book_salvage",id))
			hint="舰楼：选择要获得的装备"
		"equip":
			var id:=int(f.won)
			F.close(sim)
			if id in sim._players[a].hand:
				var slot_name:=String(F.C.definition(String(sim._cards[id].type)).kind)
				if int(sim._players[a].get(slot_name,-1))<0 and not sim._native_area_closed(a,slot_name) and sim._native_material_allowed(a,id) and sim._native_target_allowed(a,a,String(sim._cards[id].type)):
					sim._play_card(a,a,id,String(sim._cards[id].type),"",-1,false)
			return
		"pick":
			for t:int in _targets(sim,a):opts.append(F.peer_option(sim,f,"sp4_book_strike",t))
			optional=not f.get("repeat_paid",false)
			hint="乘流：对装备区牌数比自己少、且本回合未选过的一名角色造成1点伤害"
		"again":
			# The next target is checked against the board after payment, not the previous equipment count.
			if not _targets(sim,a).any(func(t:int)->bool:return _equipment_count(sim,t)<_equipment_count(sim,a)-1):
				F.close(sim)
				return
			for id:int in _pay(sim,a):
				if id not in sim._players[a].hand:opts.append(F.card_option(sim,f,"sp4_book_again",id))
			optional=true
			hint="乘流：可以弃置装备区里的一张牌，重复此流程"
	F.ask(sim,f,a,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var id:=int(o.card)
	match String(o.action):
		"pass":F.close(sim)
		"sp4_book_toggle":
			if id in f.picked:f.picked.erase(id)
			else:f.picked.append(id)
		"sp4_book_commit":
			if f.picked.size()!=int(f.n) or not f.picked.all(func(n:int)->bool:return n in _pay(sim,a)):return
			L.skill(sim,a,BU)
			sim._players[a].b4_bu_epoch=F.epoch(sim)
			sim._players[a].b4_bu_count=int(f.n)
			f.step="volume"
			sim._native_move_begin(a)
			var lion:=false
			for n:int in f.picked:
				if sim._discard_held(a,n,BU,true):lion=true
			sim._native_move_end()
			if lion and sim._present(a):sim._heal(a,a,"baiyin")
		"sp4_book_volume":
			var v:=int(o.volume)
			var pool:Array=sim._deck.filter(func(n:int)->bool:return slot(sim,n)==v)
			F.close(sim)
			if not pool.is_empty():_store(sim,a,int(pool[sim._rng.pick(pool.size())]),sim._deck,BU)
		"sp4_book_jian_cost":
			sim._players[a].b4_jian_turn=sim._turn
			L.skill(sim,a,JIAN)
			f.step="salvage"
			sim._discard_held(a,id,JIAN)
		"sp4_book_salvage":
			f.step="equip"
			f.won=id
			Deck.gain(sim,a,[id],JIAN,true)
		"sp4_book_strike":
			var t:=int(o.target)
			var used:Array=sim._hero_turn.get("b4_chengliu_"+str(a),[])
			used.append(t)
			sim._hero_turn["b4_chengliu_"+str(a)]=used
			f.step="again"
			L.skill(sim,a,LIU)
			F.damage(sim,a,t,LIU)
		"sp4_book_again":
			f.step="pick"
			f.repeat_paid=true
			sim._discard_held(a,id,LIU)
