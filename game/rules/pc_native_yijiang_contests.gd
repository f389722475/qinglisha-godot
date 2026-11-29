extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
## PC 4.6.1.0: 高顺、张嶷、李儒。拼点沿用实体牌比较；怃戎先分别私选，再同时公开。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const Pin := preload("res://rules/pc_native_pindian.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "b4_yj_contest"
const ASK := "pc_native_yj4_contest_choice"
const PLAY := "pc_native_yj4_contest_play"
const XIAN := "yj_xianzhen"
const JIN := "yj_jinjiu"
const WU := "yj_wurong"
const SHI := "yj_shizhi"
const JUE := "yj_juece"
const MIE := "yj_mieji"
const FEN := "yj_fencheng"
const JX := "jie5_xianzhen"
const JJ := "jie5_jinjiu"
const JC := "jie5_juece"
const JM := "jie5_mieji"

static func forced(sim,a:int,id:int)->String:
	if a<0 or id<0 or id not in sim._players[a].hand:return ""
	var printed:=String(sim._cards[id].type)
	if printed=="jiu" and sim._native_batch05() and sim._has_skill(a,JJ):return JJ
	if printed=="jiu" and sim._has_skill(a,JIN):return JIN
	if printed=="shan" and int(sim._players[a].hp)==1 and sim._has_skill(a,SHI):return SHI
	return ""

static func allows(sim,a:int,op:Dictionary,effect:String)->bool:
	var id:=int(op.get("card",-1))
	# Multiple physical cards paid for a separate virtual skill are not a natural use of either printed face.
	if not op.get("materials",[]).is_empty() or id<0:return true
	var key:=forced(sim,a,id)
	if key.is_empty():return true
	return effect=="sha" and String(op.get("skill",""))==key

static func _type(sim,a:int,id:int)->String:
	return "sha" if not forced(sim,a,id).is_empty() else String(sim._cards[id].type)

static func marked(sim,a:int,t:int)->bool:
	return a>=0 and a==sim._active and sim._phase=="play" and t>=0 and int(sim._players[a].get("yj4_xian_epoch",-1))==F.epoch(sim) and int(sim._players[a].get("yj4_xian_peer",-1))==t

static func barred(sim,a:int)->bool:
	return a>=0 and (int(sim._players[a].get("yj4_xian_loss",-1))==sim._turn or (sim._active==a and sim._phase=="play" and int(sim._players[a].get("j18_xian_loss",-1))==F.epoch(sim)))

static func ignores_armor(sim,t:int,others:=false)->bool:
	if not marked(sim,sim._active,t) and not (others and t!=sim._active):return false
	# A nested responder/third party keeps their own armor interactions; never mark an entire multi-target Sha.
	for i in range(sim._frames.size()-1,-1,-1):
		var f:Dictionary=sim._frames[i]
		if f.kind in ["card","damage"]:
			return int(f.get("source",-1))==sim._active and (int(f.get("target",-1))==t or (f.kind=="card" and t in sim._native_declared_targets(f)))
		if f.kind=="judge" and f.get("reason","") not in ["bagua","bazhen"]:return false
	return false

static func compared(sim,f:Dictionary,winner:int)->void:
	if f.effect not in [XIAN,JX]:return
	var a:=int(f.source)
	if winner==a:
		sim._players[a].yj4_xian_epoch=F.epoch(sim)
		sim._players[a].yj4_xian_peer=int(f.target)
	elif f.effect==XIAN:sim._players[a].yj4_xian_loss=sim._turn
	else:sim._players[a].j18_xian_loss=F.epoch(sim)
	if f.effect==JX and f.get("j18_compared_sha",false):sim._players[a].j18_xian_sha=sim._turn

static func exempt(sim,a:int,id:int)->bool:
	return sim._players[a].get("j18_xian_sha",-1)==sim._turn and String(sim._cards[id].type)=="sha"

static func _trick(sim,a:int,id:int)->bool:
	return F.Cat.category(_type(sim,a,id))==1

static func _costs(sim,a:int)->Array:
	return sim._players[a].hand.filter(func(id:int)->bool:return _trick(sim,a,id) and not F.C.is_red(Wu.suit(sim,a,id)) and AE.payable(sim,a,id))

static func _pay(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return AE.payable(sim,a,id))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	var seats:=L.seats(sim,a,false)
	if seats.is_empty():return
	if sim._native_batch05() and sim._has_skill(a,JX) and int(p.get("yj4_xian_used",-1))!=F.epoch(sim):
		for t:int in seats:
			if Pin._eligible(sim,a,t):opts.append(sim._opt(PLAY,-1,t,JX,JX))
	if sim._has_skill(a,XIAN) and int(p.get("yj4_xian_used",-1))!=F.epoch(sim):
		for t:int in seats:
			if Pin._eligible(sim,a,t):opts.append(sim._opt(PLAY,-1,t,XIAN,XIAN))
	if sim._has_skill(a,WU) and not p.hand.is_empty() and int(p.get("yj4_wu_epoch",-1))!=F.epoch(sim):
		for t:int in seats:
			if not sim._players[t].hand.is_empty():opts.append(sim._opt(PLAY,-1,t,WU,WU))
	if sim._native_batch05() and sim._has_skill(a,JM) and int(p.get("yj4_mie_epoch",-1))!=F.epoch(sim) and not _costs(sim,a).is_empty() and seats.any(func(t:int)->bool:return not L.he(sim,t).is_empty()):
		opts.append(F.root(sim,PLAY,JM,"灭计：展示并将黑色锦囊置于牌堆顶"))
	if sim._has_skill(a,MIE) and int(p.get("yj4_mie_epoch",-1))!=F.epoch(sim) and not _costs(sim,a).is_empty() and seats.any(func(t:int)->bool:return not L.he(sim,t).is_empty()):
		opts.append(F.root(sim,PLAY,MIE,"灭计：将黑色锦囊置于牌堆顶"))
	if sim._has_skill(a,FEN) and not p.get("yj4_fen_spent",false):opts.append(F.root(sim,PLAY,FEN,"焚城：令其他角色依座次弃牌或受火焰伤害"))

static func open(sim,a:int,op:Dictionary)->void:
	var t:=int(op.target)
	match String(op.skill):
		XIAN,JX:
			sim._players[a].yj4_xian_used=F.epoch(sim)
			L.skill(sim,a,String(op.skill))
			sim._native_sp_compare_start(a,a,t,String(op.skill))
		WU:
			sim._players[a].yj4_wu_epoch=F.epoch(sim)
			L.skill(sim,a,WU)
			F.start(sim,FRAME,a,WU,"own",{"peer":t})
		MIE,JM:F.start(sim,FRAME,a,String(op.skill),"price")
		FEN:
			sim._players[a].yj4_fen_spent=true
			L.skill(sim,a,FEN)
			F.start(sim,FRAME,a,FEN,"next",{"peers":L.seats(sim,a,false),"need":1})


static func _mie_peers(sim, a: int) -> Array[int]:
	return L.seats(sim, a, false).filter(func(peer: int) -> bool: return not L.he(sim, peer).is_empty())


static func material_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if f.effect != MIE or d.stage != "price":
		return {}
	var peers := _mie_peers(sim, actor)
	return MaterialEdit.make(MaterialEdit.cards(d, "yj4_contest_top"), 1, 1, peers) if not peers.is_empty() else {}

static func end_phase(sim,a:int)->bool:
	if sim._native_batch05() and sim._has_skill(a,JC) and sim._hero_turn.get("j18_jue_epoch",-1)!=F.epoch(sim):
		sim._hero_turn.j18_jue_epoch=F.epoch(sim)
		if L.seats(sim,a,false).any(func(t:int)->bool:return sim._hero_turn.get("j18_lost_"+str(t),false)):
			F.start(sim,FRAME,a,JC,"empty");return true
	if not sim._has_skill(a,JUE) or sim._hero_turn.get("yj4_jue_epoch",-1)==F.epoch(sim):return false
	sim._hero_turn.yj4_jue_epoch=F.epoch(sim)
	if not L.seats(sim,a,false).any(func(t:int)->bool:return sim._players[t].hand.is_empty()):return false
	F.start(sim,FRAME,a,JUE,"empty")
	return true

static func _fire(sim,f:Dictionary,t:int)->void:
	f.step="next"
	f.need=1
	sim._new_frame("damage",{"source":int(f.source),"target":t,"effect":FEN,"material":-1,"amount":2,"nature":"fire"})

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	var who:=a
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	if (f.effect!=FEN and not sim._present(a)) or (t>=0 and not sim._present(t) and f.step!="next"):
		if f.effect==FEN:f.step="next"
		else:F.close(sim)
		return
	match String(f.step):
		"own","other":
			who=a if f.step=="own" else t
			for id:int in sim._players[who].hand:opts.append(F.card_option(sim,f,"yj4_contest_show",id))
			hint="怃戎：秘密选择一张手牌，双方选定后同时展示"
		"strike":F.close(sim);F.damage(sim,a,t,WU);return
		"take":
			for z:Dictionary in sim._zone_choices(t,false,a):
				if z.action!="hidden" and not AE.payable(sim,t,int(z.card)):continue
				var o:=F.choice(sim,f,"yj4_contest_take","取一张暗手牌" if z.action=="hidden" else "取走 "+F.C.card_name(String(z.effective)),int(z.card),t)
				o.zone=z
				opts.append(o)
			hint="怃戎：获得对方的一张牌"
		"empty":
			optional=true
			for peer:int in L.seats(sim,a,false):
				if (sim._hero_turn.get("j18_lost_"+str(peer),false) if f.effect==JC else sim._players[peer].hand.is_empty()):opts.append(F.peer_option(sim,f,"yj4_contest_hit",peer))
			hint="绝策：可以对本回合失过牌的其他角色造成1点伤害" if f.effect==JC else "绝策：可以对一名没有手牌的其他角色造成1点伤害"
		"price":
			optional=true
			for id:int in _costs(sim,a):opts.append(F.card_option(sim,f,"yj4_contest_top",id))
			hint="灭计：选择置于牌堆顶的黑色锦囊"
		"peer":
			optional=true
			for peer:int in _mie_peers(sim,a):
				opts.append(F.peer_option(sim,f,"yj4_contest_mie",peer))
			hint="灭计：选择一名有牌的其他角色"
		"mie_choose","mie_second":
			who=t
			if f.step=="mie_choose":
				for id:int in sim.Gift4.transferable(sim,t):
					if _trick(sim,t,id):opts.append(F.card_option(sim,f,"j18_mie_give",id))
			for id:int in _pay(sim,t):
				if not _trick(sim,t,id):opts.append(F.card_option(sim,f,"j18_mie_discard",id))
			hint="灭计：给一张锦囊，或弃置两张非锦囊（不足则弃一张）" if f.step=="mie_choose" else "灭计：须再弃置一张非锦囊"
		"discard","another":
			who=t
			for id:int in _pay(sim,t):
				if f.step=="discard" or not _trick(sim,t,id):opts.append(F.card_option(sim,f,"yj4_contest_discard",id))
			hint="灭计：弃置一张牌，若不是锦囊牌则还须弃一张非锦囊牌" if f.step=="discard" else "灭计：还须弃一张非锦囊牌"
		"next":
			if f.peers.is_empty():
				F.close(sim)
				return
			t=int(f.peers.pop_front())
			if sim._present(t):
				f.peer=t
				f.step="choose"
				f.chosen=[]
			return
		"choose":
			who=t
			var legal:=_pay(sim,t)
			f.chosen=f.chosen.filter(func(id:int)->bool:return id in legal)
			if legal.size()>=int(f.need):
				for id:int in legal:
					var o:=F.card_option(sim,f,"yj4_contest_mark",id)
					o.selected=id in f.chosen
					opts.append(o)
				if f.chosen.size()>=int(f.need):opts.append(F.choice(sim,f,"yj4_contest_pay","确定弃置 %d 张牌"%f.chosen.size()))
			opts.append(F.choice(sim,f,"yj4_contest_burn","受到2点火焰伤害"))
			hint="焚城：弃置至少 %d 张牌，或受到2点火焰伤害"%int(f.need)
	F.ask(sim,f,who,opts,optional,ASK,hint)

static func apply(sim,who:int,o:Dictionary,f:Dictionary)->void:
	if o.action == MaterialEdit.COMMIT:
		f.price = int(o.materials[0])
		var joint := o.duplicate()
		joint.action = "yj4_contest_mie"
		apply(sim, who, joint, f)
		return
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	var id:=int(o.card)
	match String(o.action):
		"pass":F.close(sim)
		"yj4_contest_show":
			if f.step=="own":
				f.left=id
				f.step="other"
				return
			var left:=int(f.left)
			if left not in sim._players[a].hand or id not in sim._players[t].hand:
				F.close(sim)
				return
			var mine:=_type(sim,a,left)
			var theirs:=_type(sim,t,id)
			sim._emit("skill_reveal",{"actor":a,"target":t,"skill":WU,"shown_cards":[sim._public_card(left),sim._public_card(id)]})
			var hit:=mine=="sha" and theirs!="shan"
			var steal:=mine!="sha" and theirs=="shan"
			if (not hit and not steal) or left not in _pay(sim,a):
				F.close(sim)
				return
			f.step="strike" if hit else "take"
			sim._discard_held(a,left,WU)
		"yj4_contest_take":
			F.close(sim)
			sim._snatch_card(a,t,o.zone,WU)
		"yj4_contest_hit":
			F.close(sim)
			L.skill(sim,a,String(f.effect))
			F.damage(sim,a,int(o.target),String(f.effect))
		"yj4_contest_top":
			f.price=id
			f.step="peer"
		"yj4_contest_mie":
			var price:=int(f.price)
			if price not in _costs(sim,a):
				F.close(sim)
				return
			f.peer=int(o.target)
			f.step="mie_choose" if f.effect==JM else "discard"
			sim._players[a].yj4_mie_epoch=F.epoch(sim)
			L.skill(sim,a,String(f.effect))
			if f.effect==JM:sim._emit("skill_reveal",{"actor":a,"target":int(o.target),"skill":JM,"shown_cards":[sim._public_card(price)]})
			sim._native_move_begin(a)
			sim._take(a,price,true)
			sim._deck.push_front(price)
			sim._native_move_end()
			if f.effect!=JM:sim._emit("skill_reveal",{"actor":a,"target":int(o.target),"skill":String(f.effect),"shown_cards":[sim._public_card(price)]})
		"j18_mie_give":
			F.close(sim);sim.Gift4.send(sim,who,a,[id],JM)
		"j18_mie_discard":
			if f.step=="mie_second":F.close(sim)
			else:f.step="mie_second"
			sim._discard_held(who,id,JM)
		"yj4_contest_discard":
			var finished:bool=f.step=="another" or _trick(sim,who,id)
			if finished:F.close(sim)
			else:f.step="another"
			sim._discard_held(who,id,MIE)
		"yj4_contest_mark":
			if id in f.chosen:f.chosen.erase(id)
			else:f.chosen.append(id)
		"yj4_contest_burn":_fire(sim,f,t)
		"yj4_contest_pay":
			var paid:=0
			var lion:=false
			sim._native_move_begin(t)
			for physical:int in f.chosen:
				if physical not in _pay(sim,t):continue
				if sim._discard_held(t,physical,FEN,true):lion=true
				if physical not in L.he(sim,t):paid+=1
			sim._native_move_end()
			f.need=paid+1
			f.step="next"
			if lion and sim._present(t):sim._heal(t,t,"baiyin")
