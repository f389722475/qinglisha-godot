extends RefCounted
## PC erjiang: 420 将驰 / 424 智愚 / 425 父魂 / 427 伏枥 / 436 自守 / 437 宗室.
## Original IDs 33 武圣, 34 咆哮, 423 奇策, 426 当先 are supplied by earlier frozen rules.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const V := preload("res://rules/pc_native_reaction_rules.gd")
const FRAME := "b4_yj_draw"
const ASK := "pc_native_yj4_draw_choice"
const JIANG := "yj_jiangchi"
const HUN := "yj_fuhun"
const LI := "yj_fuli"
const SHOU := "yj_zishou"
const ZONG := "yj_zongshi"
const YU := "yj_zhiyu"

static func groups(sim) -> int:
	var countries:Dictionary={}
	for seat:int in L.seats(sim,sim._active):countries[sim._effective_faction(seat)]=true
	return countries.size()

static func draw_open(sim,owner:int) -> bool:
	if not sim._present(owner):return false
	for s:String in [HUN,JIANG,SHOU]:
		if sim._has_skill(owner,s) and sim._hero_turn.get("yj4_offer_"+s,-1)!=F.epoch(sim):
			sim._hero_turn["yj4_offer_"+s]=F.epoch(sim)
			F.start(sim,FRAME,owner,s,"draw")
			return true
	return false

static func delta(sim,actor:int) -> int:
	var t:Dictionary=sim._players[actor]
	var n:=0
	if actor==sim._active and int(t.get("yj4_jiang_epoch",-1))==F.epoch(sim):
		n+=int(t.get("yj4_jiang",0))
	if actor==sim._active and int(t.get("yj4_shou_epoch",-1))==F.epoch(sim):
		n+=int(t.get("yj4_shou_bonus",0))
	return n

static func mode(sim,actor:int) -> int:
	if actor<0 or actor!=sim._active or int(sim._players[actor].get("yj4_jiang_turn",-1))!=sim._turn:return 0
	return int(sim._players[actor].yj4_jiang)

static func self_only(sim,actor:int,target:int) -> bool:
	return actor>=0 and target>=0 and actor!=target and int(sim._players[actor].get("yj4_shou_turn",-1))==sim._turn

static func grants(sim,actor:int,key:String) -> bool:
	return key in ["wusheng","paoxiao"] and int(sim._players[actor].get("yj4_fuhun_until",-1))==sim._turn

static func dying(sim, f:Dictionary, target:int) -> bool:
	if int(sim._players[target].hp)>0:return false
	if sim._native_batch05() and sim._has_skill(target,sim.Turns14.FU) and not sim._players[target].get("b514_fuli",false) and not f.get("b514_fuli_seen",false):
		f.b514_fuli_seen=true
		F.start(sim,FRAME,target,sim.Turns14.FU,"rescue");return true
	if not sim._has_skill(target,LI) or sim._players[target].get("yj4_fuli",false) or f.get("yj4_fuli_seen",false):return false
	f.yj4_fuli_seen=true
	F.start(sim,FRAME,target,LI,"rescue")
	return true

static func after_damage(sim,f:Dictionary) -> bool:
	var t:=int(f.target)
	if not sim._present(t) or f.get("yj4_yu_seen",false) or not sim._has_skill(t,YU):return false
	f.yj4_yu_seen=true
	F.start(sim,FRAME,t,YU,"hurt",{"dealer":int(f.source)})
	return true

static func step(sim,f:Dictionary) -> void:
	var a:=int(f.source)
	if not sim._present(a):
		F.close(sim)
		return
	var opts:Array[Dictionary]=[]
	var actor:=a
	var optional:=true
	var hint:=""
	match String(f.step):
		"draw":
			match String(f.effect):
				HUN:
					opts.append(F.choice(sim,f,"yj4_fuhun","放弃常规摸牌，亮出并获得两张牌"))
				JIANG:
					opts.append(F.choice(sim,f,"yj4_jiang_more","多摸一张，本回合不可使用或打出杀"))
					opts.append(F.choice(sim,f,"yj4_jiang_less","少摸一张，本回合出杀不限距离、次数加一"))
				SHOU:
					opts.append(F.choice(sim,f,"yj4_shou","额外摸%d张，本回合使用牌不能指定其他角色"%groups(sim)))
		"rescue":
			opts.append(F.choice(sim,f,"yj4_fuli","伏枥：回复至势力数，仅全场唯一最高才翻面" if f.effect!=LI else "伏枥：回复体力至势力数，然后翻面"))
		"hurt":opts.append(F.choice(sim,f,"yj4_zhiyu","摸一张牌，然后展示全部手牌"))
		"pay":
			actor=int(f.dealer)
			if actor<0 or not sim._present(actor):
				F.close(sim)
				return
			for id:int in sim._native_sp_discard_cards(actor,sim._players[actor].hand):
				opts.append(F.card_option(sim,f,"yj4_yu_pay",id))
			optional=false
			hint="智愚：伤害来源弃一张手牌"
	F.ask(sim,f,actor,opts,optional,ASK,hint)
	if f.effect==JIANG and sim._choice.get("kind","")==ASK:
		sim._choice.self_sha=sim._players[actor].hand.filter(func(id:int)->bool:return sim._cards[id].type=="sha").size()

static func apply(sim,actor:int,op:Dictionary,f:Dictionary) -> void:
	F.close(sim)
	match String(op.action):
		"pass":return
		"yj4_jiang_more","yj4_jiang_less":
			var m:=1 if op.action=="yj4_jiang_more" else -1
			var p:Dictionary=sim._players[actor]
			p.yj4_jiang=m
			p.yj4_jiang_turn=sim._turn
			p.yj4_jiang_epoch=F.epoch(sim)
			sim._emit("skill",{"actor":actor,"skill":JIANG,"draw_delta":m})
		"yj4_shou":
			var n:=groups(sim)
			var p:Dictionary=sim._players[actor]
			p.yj4_shou_bonus=n
			p.yj4_shou_turn=sim._turn
			p.yj4_shou_epoch=F.epoch(sim)
			sim._emit("skill",{"actor":actor,"skill":SHOU,"draw_delta":n})
		"yj4_fuhun":
			if sim._native_reaction_hero_rules():L.skill(sim,actor,HUN)
			var faces:Array=[]
			var ids:Array[int]=[]
			var colors:Dictionary={}
			for i in 2:
				var id:int=sim._pop_draw()
				if id<0:break
				ids.append(id)
				sim._ordering.append(id)
				var face:Dictionary=sim._public_card(id)
				faces.append(face)
				colors[C.is_red(String(face.suit))]=true
			sim._emit("skill_reveal",{"actor":actor,"skill":HUN,"shown_cards":faces})
			for id:int in ids:sim._ordering.erase(id)
			if not ids.is_empty():
				sim._gain_hand_many(actor,ids,HUN)
				sim._native_sp4_after_gain(actor,ids.size())
			if colors.size()==2:
				sim._players[actor].yj4_fuhun_until=sim._turn
				sim._emit("skill_status",{"actor":actor,"skill":HUN,"grants":["wusheng","paoxiao"],"active":true})
			# Replaced, not skipped: complete the draw phase and run its normal after-draw hooks.
			sim._hero_turn.v4_draw_done=true
			sim._native_yj4_replaced_draw(actor)
		"yj4_fuli":
			var key:=String(f.effect)
			sim._players[actor]["yj4_fuli" if key==LI else "b514_fuli"]=true
			L.skill(sim,actor,key)
			var n:=groups(sim)-int(sim._players[actor].hp)
			if n>0:sim._heal(actor,actor,key,n)
			if key==LI or sim.Turns14.unique_high(sim,actor):V._flip(sim,actor,key)
		"yj4_zhiyu":
			L.skill(sim,actor,YU)
			sim._draw(actor,1)
			var faces:Array=[]
			var colors:Dictionary={}
			for id:int in sim._players[actor].hand:
				var face:Dictionary=sim._public_card(id)
				faces.append(face)
				colors[C.is_red(String(face.suit))]=true
			sim._emit("skill_reveal",{"actor":actor,"skill":YU,"shown_cards":faces})
			var dealer:=int(f.dealer)
			if colors.size()==1 and dealer>=0 and sim._present(dealer):
				F.start(sim,FRAME,actor,YU,"pay",{"dealer":dealer})
		"yj4_yu_pay":sim._discard_held(actor,int(op.card),YU)
