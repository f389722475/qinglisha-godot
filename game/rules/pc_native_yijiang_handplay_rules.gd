extends RefCounted
## 一将公孙渊/岑昏。怀异依实体手牌及实际取得张数结算；链祸不放大后续的连环传导。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Life := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b4_yj_handplay"
const ASK := "pc_native_yj4_handplay_choice"
const PLAY := "pc_native_yj4_handplay_play"
const HUAI := "yj_huaiyi"
const JI := "yj_jishe"
const LIAN := "yj_lianhuo"

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,HUAI) and not sim._players[a].hand.is_empty() and sim._hero_turn.get("yj4_huai_epoch",-1)!=F.epoch(sim):
		opts.append(F.root(sim,PLAY,HUAI,"怀异：展示所有手牌"))
	if sim._has_skill(a,JI) and sim._native_hand_limit(a,int(sim._players[a].hp),false)>0:
		opts.append(F.root(sim,PLAY,JI,"极奢：摸一张牌，本回合手牌上限−1"))

static func _color(sim,a:int,id:int)->String:
	return "red" if F.C.is_red(Wu.suit(sim,a,id)) else "black"

static func open(sim,a:int,key:String)->void:
	L.skill(sim,a,key)
	if key==JI:
		sim._hero_turn.yj4_ji_delta=int(sim._hero_turn.get("yj4_ji_delta",0))+1
		sim._draw(a,1)
		return
	sim._hero_turn.yj4_huai_epoch=F.epoch(sim)
	var colors:Array=[]
	for id:int in sim._players[a].hand:
		var color:=_color(sim,a,id)
		if color not in colors:colors.append(color)
		sim._emit("skill_reveal",{"actor":a,"skill":HUAI,"shown":sim._public_card(id)})
	if colors.size()==2:F.start(sim,FRAME,a,HUAI,"color",{"taken":0,"picked":[]})

static func reduce_limit(sim,a:int)->int:
	return int(sim._hero_turn.get("yj4_ji_delta",0)) if a==sim._active else 0

static func end_phase(sim,a:int)->bool:
	if not sim._has_skill(a,JI) or not sim._players[a].hand.is_empty() or sim._players[a].hp<=0 or sim._hero_turn.get("yj4_ji_end",-1)==F.epoch(sim):return false
	sim._hero_turn.yj4_ji_end=F.epoch(sim)
	if not L.seats(sim,a).any(func(t:int)->bool:return not sim._players[t].linked):return false
	F.start(sim,FRAME,a,JI,"link",{"picked":[],"max_targets":int(sim._players[a].hp)})
	return true

static func on_fire(sim,f:Dictionary)->void:
	var t:=int(f.target)
	if f.get("yj4_lian_counted",false) or f.get("nature","")!="fire" or f.has("chain_from") or not sim._present(t):return
	if sim._players[t].linked and sim._has_skill(t,LIAN):
		f.yj4_lian_counted=true
		f.amount=int(f.get("amount",1))+1
		L.skill(sim,t,LIAN)

static func _end_take(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var cost:=int(f.taken)>1
	F.close(sim)
	if cost and sim._present(a):Life.lose_hp(sim,a,1,HUAI)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	var tip:=""
	if not sim._present(a):
		F.close(sim)
		return
	match String(f.step):
		"color":
			for color:String in ["red","black"]:
				var o:=F.choice(sim,f,"yj4_huai_"+color,"弃置所有红色手牌" if color=="red" else "弃置所有黑色手牌")
				o.amount=sim._native_sp_discard_cards(a,sim._players[a].hand).filter(func(id:int)->bool:return _color(sim,a,id)==color).size()
				opts.append(o)
		"take":
			if int(f.taken)>=int(f.quota):
				_end_take(sim,f)
				return
			for t:int in L.seats(sim,a,false):
				if t in f.picked:continue
				for z:Dictionary in sim._zone_choices(t,false,a):
					var label:=String(sim._hero_profile(sim._players[t].hero).name)+" · "+("一张暗手牌" if z.action=="hidden" else F.C.card_name(z.effective))
					var o:=F.choice(sim,f,"yj4_huai_take",label,int(z.card),t)
					o.id+=":"+String(z.action)
					o.zone=z
					opts.append(o)
			if opts.is_empty():
				_end_take(sim,f)
				return
			opts.append(F.choice(sim,f,"yj4_huai_done","结束取牌"))
		"link":
			for t:int in L.seats(sim,a):
				if t not in f.picked and not sim._players[t].linked:opts.append(F.peer_option(sim,f,"yj4_ji_link",t))
			opts.append(F.choice(sim,f,"yj4_ji_confirm","确定横置（已选%d）"%f.picked.size()))
		"resolve_links":
			if f.picked.is_empty():
				F.close(sim)
				return
			var t:=int(f.picked.pop_front())
			if sim._present(t) and not sim._players[t].linked:sim._set_linked(t,true,JI)
			return
	F.ask(sim,f,a,opts,false,ASK,tip)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	match String(op.action):
		"yj4_huai_red","yj4_huai_black":
			var color:="red" if op.action=="yj4_huai_red" else "black"
			var pay:Array=sim._native_sp_discard_cards(a,sim._players[a].hand).filter(func(id:int)->bool:return _color(sim,a,id)==color)
			f.quota=0
			f.step="take"
			sim._native_move_begin()
			for id:int in pay:
				if id in sim._players[a].hand:
					sim._discard_held(a,id,HUAI)
					if id not in sim._players[a].hand:f.quota+=1
			sim._native_move_end()
		"yj4_huai_take":
			var t:=int(op.target)
			f.picked.append(t)
			if sim._snatch_card(a,t,op.zone,HUAI)>=0:f.taken+=1
		"yj4_huai_done":_end_take(sim,f)
		"yj4_ji_link":
			if f.picked.is_empty():L.skill(sim,a,JI)
			f.picked.append(int(op.target))
			if f.picked.size()>=int(f.max_targets):f.step="resolve_links"
		"yj4_ji_confirm":f.step="resolve_links"
