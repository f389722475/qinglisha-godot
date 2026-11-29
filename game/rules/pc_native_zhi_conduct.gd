extends RefCounted
## 孔融、张昌蒲、蒋钦。个人手牌查看仅挂到持有该决定的座位，不公开展示。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "b5_zhi_conduct"
const ASK := "pc_native_zhi5_conduct_choice"
const PLAY := "pc_native_zhi5_conduct_play"
const MING := "zhi_mingshi"
const LI := "zhi_lirang"
const DI := "zhi_difei"
const YAN := "zhi_yanjiao"
const JIAN := "zhi_jianyi"
const SHANG := "zhi_shangyi"

static func prepare(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,LI) and p.get("b5_qian",false):
		p.b5_qian=false
		p.b5_li_skip=true
		sim._emit("skill_mark",{"actor":a,"skill":LI,"mark":"谦","amount":0})

static func skip_draw(sim,a:int)->bool:
	if not sim._players[a].get("b5_li_skip",false):return false
	sim._players[a].erase("b5_li_skip")
	sim._emit("phase_skipped",{"actor":a,"phase":"draw","skill":LI})
	sim._native_skip_draw(a)
	return true

static func turn_open(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if int(p.get("b5_yan_due",0))>0 and int(p.get("b5_yan_when",sim._turn))<sim._turn:
		var count:=int(p.b5_yan_due)
		p.erase("b5_yan_due")
		p.erase("b5_yan_when")
		L.skill(sim,a,YAN)
		sim._draw(a,count,[],YAN)
		return true
	return false

static func draw_start(sim,t:int)->bool:
	for a:int in L.seats(sim,t,false):
		var p:Dictionary=sim._players[a]
		if not sim._has_skill(a,LI) or p.get("b5_qian",false) or p.get("b5_li_epoch",-1)==F.epoch(sim):continue
		p.b5_li_epoch=F.epoch(sim)
		F.start(sim,FRAME,a,LI,"draw_offer",{"target":t})
		return true
	return false

static func bonus(sim,t:int)->int:
	return int(sim._hero_turn.get("b5_li_bonus",0)) if sim._hero_turn.get("b5_li_epoch",-1)==F.epoch(sim) and t==sim._active else 0

static func discarded(sim,a:int,id:int,reason:String,discarder:int)->void:
	if id not in sim._discard or reason in ["death","ox_lost","recast","possession"]:return
	if sim.C.definition(sim._cards[id].type).get("kind","")=="armor":
		var armors:Array=sim._hero_turn.get("b5_jian_armors",[])
		if id not in armors:armors.append(id)
		sim._hero_turn.b5_jian_armors=armors
	if sim._active!=a or sim._phase!="discard" or discarder not in [a,-2] or reason=="replace":return
	var ids:Array=sim._hero_turn.get("b5_li_discards",[])
	if int(sim._hero_turn.get("b5_li_discard_epoch",-1))!=F.epoch(sim):ids=[]
	if id not in ids:ids.append(id)
	sim._hero_turn.b5_li_discard_epoch=F.epoch(sim)
	sim._hero_turn.b5_li_discards=ids

static func left_discard(sim,id:int)->void:
	for key:String in ["b5_li_discards","b5_jian_armors"]:
		if sim._hero_turn.has(key):sim._hero_turn[key].erase(id)

static func _still(sim,list:Array)->Array:
	return list.filter(func(id:int)->bool:return id in sim._discard)

static func discard_done(sim,t:int)->bool:
	if sim._hero_turn.get("b5_li_discard_epoch",-1)!=F.epoch(sim) or _still(sim,sim._hero_turn.get("b5_li_discards",[])).is_empty():return false
	for a:int in L.seats(sim,t,false):
		var p:Dictionary=sim._players[a]
		if not sim._has_skill(a,LI) or not p.get("b5_qian",false) or p.get("b5_li_sweep",-1)==F.epoch(sim):continue
		p.b5_li_sweep=F.epoch(sim)
		F.start(sim,FRAME,a,LI,"salvage",{"target":t,"picked":[]})
		return true
	return false

static func turn_end(sim,t:int)->bool:
	if _still(sim,sim._hero_turn.get("b5_jian_armors",[])).is_empty():return false
	for a:int in L.seats(sim,t,false):
		if sim._has_skill(a,JIAN) and sim._players[a].get("b5_jian_turn",-1)!=sim._turn:
			sim._players[a].b5_jian_turn=sim._turn
			F.start(sim,FRAME,a,JIAN,"armor",{"target":t})
			return true
	return false

static func _ming_ids(sim,a:int)->Array:
	var ids:Array=F.payables(sim,a).duplicate()
	for j:Dictionary in sim._players[a].judgment:
		if sim._native_sp_discard_allowed(a,int(j.id)):ids.append(int(j.id))
	return ids

static func damaged(sim,f:Dictionary)->bool:
	var t:=int(f.target)
	if not sim._present(t):return false
	var p:Dictionary=sim._players[t]
	var s:=int(f.source)
	if sim._has_skill(t,MING) and p.get("b5_qian",false) and s>=0 and sim._present(s) and not f.has("b5_ming_done") and not _ming_ids(sim,s).is_empty():
		f.b5_ming_done=true
		L.skill(sim,t,MING)
		F.start(sim,FRAME,t,MING,"discard_source",{"target":s})
		return true
	if sim._has_skill(t,DI) and p.get("b5_di_turn",-1)!=sim._turn:
		p.b5_di_turn=sim._turn
		L.skill(sim,t,DI)
		F.start(sim,FRAME,t,DI,"defend",{"suit":String(f.get("b5_card_suit",""))})
		return true
	return false

static func _suits(sim,a:int)->Array:
	var valid:Array=[]
	var held:Array=G.transferable(sim,a,true)
	for id:int in sim._players[a].hand:
		var s:=Wu.suit(sim,a,id)
		if s!="" and s not in valid:valid.append(s)
	return valid.filter(func(s:String)->bool:return not sim._players[a].hand.any(func(id:int)->bool:return Wu.suit(sim,a,id)==s and id not in held))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	for key:String in [YAN,SHANG]:
		if not sim._has_skill(a,key) or sim._hero_turn.used.get(key,-1)==F.epoch(sim):continue
		if key==YAN and (_suits(sim,a).is_empty() or L.seats(sim,a,false).is_empty()):continue
		if key==SHANG and (F.payables(sim,a).is_empty() or not L.seats(sim,a,false).any(func(t:int)->bool:return not G.transferable(sim,t,true).is_empty())):continue
		opts.append(F.root(sim,PLAY,key,"严教" if key==YAN else "尚义"))

static func project(sim,a:int,out:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,LI):out.qian=bool(p.get("b5_qian",false))
	if sim._has_skill(a,YAN):out.yanjiao_pending=int(p.get("b5_yan_due",0))

static func _settle_salvage(sim,a:int,ids:Array)->void:
	if not _still(sim,ids).is_empty():
		L.skill(sim,a,LI)
		Deck.gain(sim,a,ids,LI,true)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"draw_offer":
			opts.append(F.choice(sim,f,"b5_li_grant","令其多摸两张牌，获得谦标记",-1,t))
			F.ask(sim,f,a,opts,true,ASK,"礼让：是否发动？")
		"salvage":
			for id:int in _still(sim,sim._hero_turn.get("b5_li_discards",[])):
				if id not in f.picked:opts.append(F.card_option(sim,f,"b5_li_pick",id))
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"b5_li_done","仅获得已选的牌"))
			F.ask(sim,f,a,opts,f.picked.is_empty(),ASK,"礼让：从本阶段弃置的牌中获得至多两张")
		"armor":
			for id:int in _still(sim,sim._hero_turn.get("b5_jian_armors",[])):opts.append(F.card_option(sim,f,"b5_jian_take",id))
			F.ask(sim,f,a,opts,false,ASK,"俭衣：获得本回合实际弃置且仍在弃牌堆的防具")
		"discard_source":
			for id:int in _ming_ids(sim,t):opts.append(F.card_option(sim,f,"b5_ming_pay",id))
			F.ask(sim,f,t,opts,false,ASK,"名士：伤害来源选择自己区域内一张牌弃置")
		"defend":
			opts.append(F.choice(sim,f,"b5_di_draw","摸一张牌"))
			for id:int in F.payables(sim,a):
				if id in sim._players[a].hand:opts.append(F.card_option(sim,f,"b5_di_discard",id))
			F.ask(sim,f,a,opts,false,ASK,"抵诽：摸一张牌或弃一张手牌，然后展示手牌")
		"suit":
			for s:String in _suits(sim,a):
				var op:Dictionary=sim._opt("b5_yan_suit",-1,-1,s,YAN)
				opts.append(op)
			F.ask(sim,f,a,opts,true,ASK,"严教：选择一种花色的全部手牌")
		"cost":
			for id:int in F.payables(sim,a):opts.append(F.card_option(sim,f,"b5_shang_cost",id))
			F.ask(sim,f,a,opts,true,ASK,"尚义：选择弃置的牌")
		"peer":
			for peer:int in L.seats(sim,a,false):
				if f.effect==YAN or not G.transferable(sim,peer,true).is_empty():opts.append(F.peer_option(sim,f,"b5_conduct_peer",peer))
			F.ask(sim,f,a,opts,true,ASK,"选择其他角色")
		"first_view":
			opts.append(F.choice(sim,f,"b5_shang_seen","查看完毕"))
			F.ask(sim,f,t,opts,false,ASK,"尚义：先查看技能使用者的手牌")
			sim._choice.private_read=Deck.faces(sim,sim._players[a].hand)
			sim._choice.private_read_owner=a
		"second_view":
			for id:int in G.transferable(sim,t,true):opts.append(F.card_option(sim,f,"b5_shang_take",id))
			if opts.is_empty():
				F.close(sim)
				return
			F.ask(sim,f,a,opts,false,ASK,"尚义：查看对方手牌并获得一张")
			sim._choice.private_read=Deck.faces(sim,sim._players[t].hand)
			sim._choice.private_read_owner=t
			sim._choice.private_card_action="b5_shang_take"

static func apply(sim,who:int,op:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var id:=int(op.get("card",-1))
	match String(op.action):
		"pass":F.close(sim)
		"b5_li_grant":
			F.close(sim)
			L.skill(sim,a,LI)
			var n:=bonus(sim,t)
			sim._hero_turn.b5_li_epoch=F.epoch(sim)
			sim._hero_turn.b5_li_bonus=n+2
			sim._players[a].b5_qian=true
			sim._emit("skill_mark",{"actor":a,"skill":LI,"mark":"谦","amount":1})
		"b5_li_pick","b5_li_done":
			if op.action=="b5_li_pick":f.picked.append(id)
			if op.action=="b5_li_done" or f.picked.size()==2 or _still(sim,sim._hero_turn.get("b5_li_discards",[])).size()==f.picked.size():
				F.close(sim)
				_settle_salvage(sim,a,f.picked)
		"b5_jian_take":
			F.close(sim)
			L.skill(sim,a,JIAN)
			Deck.gain(sim,a,[id],JIAN,true)
		"b5_ming_pay":
			F.close(sim)
			var suit:=Wu.suit(sim,t,id)
			if id in L.he(sim,t):sim._discard_held(t,id,MING,false,false,t)
			else:sim._remove_judgment(t,id,MING,t)
			if id in L.he(sim,t) or sim._players[t].judgment.any(func(j:Dictionary)->bool:return int(j.id)==id):return
			if suit in ["spade","club"] and id in sim._discard:Deck.gain(sim,a,[id],MING,true)
			elif suit in ["heart","diamond"]:sim._heal(a,a,MING)
		"b5_di_draw","b5_di_discard":
			F.close(sim)
			if op.action=="b5_di_draw":sim._draw(a,1,[],DI)
			else:sim._discard_held(a,id,DI)
			var hand:Array=sim._players[a].hand.duplicate()
			Deck.reveal(sim,a,DI,hand)
			if f.suit=="" or not hand.any(func(i:int)->bool:return Wu.suit(sim,a,i)==f.suit):sim._heal(a,a,DI)
		"b5_yan_suit":
			f.suit=String(op.effective)
			f.step="peer"
		"b5_shang_cost":
			f.cost=id
			f.step="peer"
		"b5_conduct_peer":
			t=int(op.target)
			if f.effect==YAN:
				F.close(sim)
				var ids:Array=sim._players[a].hand.filter(func(i:int)->bool:return Wu.suit(sim,a,i)==f.suit)
				if ids.is_empty() or f.suit not in _suits(sim,a):return
				sim._hero_turn.used[YAN]=F.epoch(sim)
				L.skill(sim,a,YAN)
				var n:=G.send(sim,a,t,ids,YAN)
				if n>0:
					sim._players[a].b5_yan_due=int(sim._players[a].get("b5_yan_due",0))+n
					sim._players[a].b5_yan_when=sim._turn
					F.damage(sim,a,t,YAN)
			else:
				if int(f.cost) not in F.payables(sim,a):F.close(sim);return
				sim._hero_turn.used[SHANG]=F.epoch(sim)
				f.target=t
				f.step="first_view"
				L.skill(sim,a,SHANG)
				sim._discard_held(a,int(f.cost),SHANG)
		"b5_shang_seen":f.step="second_view"
		"b5_shang_take":
			F.close(sim)
			if id in G.transferable(sim,t,true):G.send(sim,t,a,[id],SHANG)
