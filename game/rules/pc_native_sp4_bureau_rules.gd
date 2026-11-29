extends RefCounted
## Native spell classes JieBing/HanNan, BingDe/QingTao, ZhaoHuo/YiXiang/YiRang.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Duel := preload("res://rules/pc_native_pindian.gd")
const Policy := preload("res://rules/pc_native_sp_policy_rules.gd")
const Cat := preload("res://rules/pc_native_sp_recon_rules.gd")
const Cap := preload("res://rules/pc_native_divine_awakening_rules.gd")
const FRAME := "b4_sp_bureau"
const ASK := "pc_native_sp4_bureau_choice"
const PLAY := "pc_native_sp4_bureau_play"
const JIE := "sp4_jiebing"
const HAN := "sp4_hannan"
const BING := "sp4_bingde"
const QING := "sp4_qingtao"
const ZHAO := "sp4_zhaohuo"
const XIANG := "sp4_yixiang"
const RANG := "sp4_yirang"
const SUITS := ["spade","heart","club","diamond"]
const SYMBOL := ["♠","♥","♣","♦"]

static func _state(sim)->Dictionary:
	if sim._hero_turn.get("sp4_bing_epoch",-1)!=F.epoch(sim):
		sim._hero_turn.sp4_bing_epoch=F.epoch(sim)
		sim._hero_turn.sp4_bing={"count":{},"used":[],"ended":false}
	return sim._hero_turn.sp4_bing

static func observe(sim,kind:String,ev:Dictionary)->void:
	var a:=int(ev.get("actor",-1))
	if a<0 or a!=sim._active or sim._phase!="play" or not F.is_use(kind,ev) or not sim._has_skill(a,BING):return
	var face:Dictionary=ev.get("shown",{})
	if face.is_empty() and ev.get("materials",[]).size()==1 and ev.materials[0] is Dictionary:face=ev.materials[0]
	var suit:=String(face.get("suit",""))
	if suit in SUITS:
		var state:=_state(sim)
		state.count[suit]=int(state.count.get(suit,0))+1

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,HAN) and sim._hero_turn.get("sp4_han",-1)!=F.epoch(sim):
		for t:int in L.seats(sim,a,false):
			if Duel._eligible(sim,a,t):
				var o:=F.root(sim,PLAY,HAN,"扞难 · 与%s拼点"%sim._hero_profile(sim._players[t].hero).name)
				o.target=t
				o.id+=":"+str(t)
				opts.append(o)
	if sim._has_skill(a,BING) and not F.payables(sim,a).is_empty():
		var st:=_state(sim)
		if not st.ended and st.used.size()<4:opts.append(F.root(sim,PLAY,BING,"发动秉德"))

static func open(sim,a:int,op:Dictionary)->void:
	if op.skill==HAN:
		sim._hero_turn.sp4_han=F.epoch(sim)
		if sim._native_contested_hero_rules():L.skill(sim,a,HAN)
		sim._native_sp_compare_start(a,a,int(op.target),HAN)
	else:F.start(sim,FRAME,a,BING,"bing_cost")

static func compared(sim,f:Dictionary,winner:int)->void:
	if f.effect!=HAN or winner<0 or not sim._present(winner):return
	var other:=int(f.target) if winner==int(f.source) else int(f.source)
	F.damage(sim,winner,other,HAN)

static func _movable(sim,a:int) -> Array:
	return L.he(sim,a).filter(func(id:int)->bool:
		var kind:=String(sim._cards[id].type)
		return id in sim._players[a].hand or not (kind in C.Advanced.IMMOBILE or C.Advanced.VEHICLES.has(kind)))

static func after_damage(sim,f:Dictionary)->bool:
	var a:=int(f.target)
	if not sim._present(a) or f.get("sp4_jie_seen",false) or not sim._has_skill(a,JIE):return false
	f.sp4_jie_seen=true
	for p:int in L.seats(sim,a,false):
		if p!=int(f.source) and not _movable(sim,p).is_empty():
			F.start(sim,FRAME,a,JIE,"jie",{"dealer":int(f.source)})
			return true
	return false

static func qing(sim,a:int,at_draw:bool)->bool:
	if not sim._present(a) or not sim._has_skill(a,QING) or _movable(sim,a).is_empty():return false
	var key:="sp4_qing_draw_seen" if at_draw else "sp4_qing_end_seen"
	if sim._hero_turn.get(key,-1)==F.epoch(sim) or (not at_draw and sim._hero_turn.get("sp4_qing_was_used",false)):return false
	sim._hero_turn[key]=F.epoch(sim)
	F.start(sim,FRAME,a,QING,"qing",{"at_draw":at_draw})
	return true

static func dying(sim,f:Dictionary,t:int)->void:
	if f.get("sp4_zhao_set",false) or int(sim._players[t].hp)>0:return
	f.sp4_zhao_set=true
	for a:int in L.seats(sim,sim._active):
		if a!=t and sim._has_skill(a,ZHAO) and int(sim._players[a].max_hp)>1:
			var diff:=int(sim._players[a].max_hp)-1
			if sim._native_committed_passive_rules():L.skill(sim,a,ZHAO)
			Cap.max_hp(sim,a,-diff,ZHAO)
			sim._draw(a,diff)

static func _absent_basics(sim,owner:int)->Array:
	var names:Dictionary={}
	for id:int in sim._players[owner].hand:names[String(sim._cards[id].type)]=true
	return sim._deck.filter(func(id:int)->bool:return Cat.category(sim._cards[id].type)==0 and not names.has(String(sim._cards[id].type)))

static func specified(sim,f:Dictionary)->bool:
	var owner:=int(f.source)
	if owner<0 or not sim._present(owner):return false
	var seen:Array=f.get("sp4_xiang_offers",[])
	for t:int in sim._native_declared_targets(f):
		if t<0 or not sim._present(t) or t in seen or int(sim._players[owner].hp)<=int(sim._players[t].hp):continue
		if sim._has_skill(t,XIANG) and sim._players[t].get("sp4_xiang",-1)!=sim._turn and not _absent_basics(sim,t).is_empty():
			seen.append(t)
			f.sp4_xiang_offers=seen
			F.start(sim,FRAME,t,XIANG,"xiang")
			return true
	return false

static func _nonbasic(sim,a:int)->Array:
	return _movable(sim,a).filter(func(id:int)->bool:return Cat.category(sim._cards[id].type)>0)

static func play_open(sim,a:int)->bool:
	if not sim._has_skill(a,RANG) or sim._hero_turn.get("sp4_rang_epoch",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_rang_epoch=F.epoch(sim)
	if not _nonbasic(sim,a).is_empty():
		for t:int in L.seats(sim,a,false):
			if int(sim._players[t].max_hp)>int(sim._players[a].max_hp):
				F.start(sim,FRAME,a,RANG,"rang")
				return true
	return false

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):
		F.close(sim)
		return
	var opts:Array[Dictionary]=[]
	var optional:=true
	var hint:=""
	match String(f.step):
		"bing_cost","qing":
			for id:int in (F.payables(sim,a) if f.step=="bing_cost" else _movable(sim,a)):
				opts.append(F.card_option(sim,f,"sp4_bing_cost" if f.step=="bing_cost" else "sp4_qing_recast",id))
			hint="秉德：选择要弃置的牌" if f.step=="bing_cost" else "清滔：选择要重铸的牌"
		"bing_suit":
			var st:=_state(sim)
			for i in SUITS.size():
				var suit:=String(SUITS[i])
				if suit in st.used:continue
				var o:=F.choice(sim,f,"sp4_bing_suit","%s · 摸%d张"%[SYMBOL[i],int(st.count.get(suit,0))])
				o.id+=":"+suit
				o.suit=suit
				o.amount=int(st.count.get(suit,0))
				o.again=suit==f.paid
				opts.append(o)
			optional=false
		"jie","rang":
			for t:int in L.seats(sim,a,false):
				if (f.step=="jie" and t!=int(f.dealer) and not _movable(sim,t).is_empty()) or (f.step=="rang" and int(sim._players[t].max_hp)>int(sim._players[a].max_hp)):
					opts.append(F.peer_option(sim,f,"sp4_jie_take" if f.step=="jie" else "sp4_rang",t))
			optional=f.step=="rang"
		"xiang":opts.append(F.choice(sim,f,"sp4_xiang_gain","随机获得一张手中没有牌名的基本牌"))
	F.ask(sim,f,a,opts,optional,ASK,hint)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	match String(op.action):
		"pass":F.close(sim)
		"sp4_bing_cost":
			f.paid=Wu.suit(sim,a,int(op.card))
			f.step="bing_suit"
			L.skill(sim,a,BING)
			sim._discard_held(a,int(op.card),BING)
		"sp4_bing_suit":
			F.close(sim)
			var state:=_state(sim)
			state.used.append(String(op.suit))
			state.ended=op.suit!=f.paid
			sim._emit("skill_result",{"actor":a,"skill":BING,"suit":op.suit,"amount":op.amount})
			if int(op.amount)>0:sim._draw(a,int(op.amount))
		"sp4_qing_recast":
			F.close(sim)
			if f.at_draw:sim._hero_turn.sp4_qing_was_used=true
			var id:=int(op.card)
			var bonus:bool=String(sim._cards[id].type)=="jiu" or Cat.category(sim._cards[id].type)!=0
			if sim._native_contested_hero_rules():L.skill(sim,a,QING)
			Policy._recast(sim,a,id,QING)
			if bonus:sim._draw(a,1)
		"sp4_jie_take":
			F.close(sim)
			var t:=int(op.target)
			var choices:=_movable(sim,t)
			if choices.is_empty():return
			var id:=int(choices[sim._rng.pick(choices.size())])
			if sim._native_committed_passive_rules():L.skill(sim,a,JIE)
			var lost:bool=sim._take(t,id,true)
			sim._gain_hand(a,id,JIE)
			sim._emit("skill_taken",{"actor":a,"target":t,"skill":JIE,"shown":sim._public_card(id),"amount":1})
			sim._native_sp4_after_gain(a)
			if lost:sim._heal(t,t,"baiyin")
			var type:=String(sim._cards[id].type)
			if Cat.category(type)==2 and not sim._native_area_closed(a,C.definition(type).kind) and sim._native_material_allowed(a,id) and not sim._native_no_more_uses(a):
				sim._play_card(a,a,id,type,"")
		"sp4_xiang_gain":
			F.close(sim)
			var ids:=_absent_basics(sim,a)
			if ids.is_empty():return
			var id:=int(ids[sim._rng.pick(ids.size())])
			sim._players[a].sp4_xiang=sim._turn
			if sim._native_contested_hero_rules():L.skill(sim,a,XIANG)
			sim._deck.erase(id)
			sim._gain_hand(a,id,XIANG)
			sim._native_sp4_after_gain(a)
			sim._emit("gain",{"actor":a,"skill":XIANG,"amount":1})
		"sp4_rang":
			F.close(sim)
			var other:=int(op.target)
			var kinds:Dictionary={}
			var gifts:=_nonbasic(sim,a)
			if sim._native_contested_hero_rules() and not gifts.is_empty():L.skill(sim,a,RANG)
			sim._native_move_begin()
			for id:int in gifts:
				L.give(sim,a,other,id,RANG)
				if id in sim._players[other].hand:kinds[Cat.category(sim._cards[id].type)]=true
			sim._native_move_end()
			if not kinds.is_empty() and sim._present(a):
				Cap.max_hp(sim,a,int(sim._players[other].max_hp)-int(sim._players[a].max_hp),RANG)
				sim._heal(a,a,RANG,kinds.size())
