extends RefCounted
## PC 4.6.1.0: 曹叡、孙休、孙资刘放。分开记录阶段次数、整回合禁用花色、下个个人回合，以及濒死结束时的偿付。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Gifts := preload("res://rules/pc_native_batch04_gifts.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const R := preload("res://rules/pc_native_reaction_rules.gd")
const FRAME := "b4_rulers"
const ASK := "pc_native_yj4_ruler_choice"
const PLAY := "pc_native_yj4_ruler_play"
const HUI := "yj_huituo"
const MING := "yj_mingjian"
const SHUAI := "yj_xingshuai"
const YAN := "yj_yanzhu"
const XUE := "yj_xingxue"
const ZHAO := "yj_zhaofu"
const GUI := "yj_guizao"
const JI := "yj_jiyu"
const HJ := "yj4_huituo_judge"

static func live(sim,a:int)->bool:
	return a>=0 and a<sim._players.size() and sim._present(a)

static func _has(sim,a:int,key:String)->bool:
	return live(sim,a) and sim._has_skill(a,key)

static func lord_reach(sim,a:int,t:int)->bool:
	if a==t or sim._lord<0 or not live(sim,a) or not live(sim,t) or sim._effective_faction(a)!="吴":return false
	for lord:int in sim._native_lord_seats(ZHAO):
		if a!=lord and t!=lord and sim._distance(lord,t)<=1:return true
	return false

static func lost(p:Dictionary,key:String)->bool:
	return (key==YAN and p.get("yj4_yan_lost",false)) or (key=="jie5_yanzhu" and p.get("j19_yan_lost",false))

static func begin_turn(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	if not p.has("yj4_ming_wait") and not p.has("yj4_ming_turn"):return
	if not p.has("yj4_ming_wait"):
		p.erase("yj4_ming_turn")
		p.erase("yj4_ming_amount")
		return
	p.yj4_ming_amount=int(p.get("yj4_ming_wait",0))
	p.erase("yj4_ming_wait")
	p.yj4_ming_turn=sim._turn

static func bonus(sim,a:int)->int:
	var p:Dictionary=sim._players[a]
	return int(p.get("yj4_ming_amount",0)) if int(p.get("yj4_ming_turn",-1))==sim._turn and a==sim._active else 0

static func _bans(sim,a:int)->Array:
	return sim._hero_turn.get("yj4_ji_suits_"+str(a),[])

static func permits(sim,a:int,o:Dictionary)->bool:
	var bans:=_bans(sim,a)
	if bans.is_empty():return true
	var ids:Array=o.get("materials",[int(o.card)] if int(o.get("card",-1))>=0 else [])
	if ids.is_empty():return true
	var suit:=Wu.suit(sim,a,int(ids[0]))
	for id:int in ids:
		if Wu.suit(sim,a,id)!=suit:return true
	return suit not in bans

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	var can_ji:bool=_has(sim,a,JI) and (int(p.get("yj4_ji_epoch",-1))!=F.epoch(sim) or p.hand.any(func(id:int)->bool:return Wu.suit(sim,a,id) not in _bans(sim,a)))
	var seen:Array=sim._hero_turn.get("yj4_ji_seats_"+str(a),[])
	for t:int in L.seats(sim,a):
		if can_ji and t not in seen and not sim._players[t].hand.is_empty():opts.append(sim._opt(PLAY,-1,t,JI,JI))
		if a==t:continue
		if _has(sim,a,MING) and not p.hand.is_empty() and int(p.get("yj4_ming_epoch",-1))!=F.epoch(sim):opts.append(sim._opt(PLAY,-1,t,MING,MING))
		if sim._native_batch05() and _has(sim,a,sim.Household19.YAN) and p.get("j19_yan_epoch",-1)!=F.epoch(sim) and not sim._zone_choices(t,true,a).is_empty():
			opts.append(sim._opt(PLAY,-1,t,sim.Household19.YAN,sim.Household19.YAN))
		if _has(sim,a,YAN) and int(p.get("yj4_yan_epoch",-1))!=F.epoch(sim) and not L.he(sim,t).is_empty():opts.append(sim._opt(PLAY,-1,t,YAN,YAN))

static func open(sim,a:int,o:Dictionary)->void:
	var t:=int(o.target)
	var key:=String(o.skill)
	L.skill(sim,a,key)
	var p:Dictionary=sim._players[a]
	match key:
		MING:
			p.yj4_ming_epoch=F.epoch(sim)
			Gifts.send(sim,a,t,p.hand.duplicate(),MING)
			sim._players[t].yj4_ming_wait=int(sim._players[t].get("yj4_ming_wait",0))+1
		"jie5_yanzhu":
			p.j19_yan_epoch=F.epoch(sim)
			F.start(sim,sim.Household19.FRAME,a,key,"yan",{"peer":t})
		YAN:
			p.yj4_yan_epoch=F.epoch(sim)
			F.start(sim,FRAME,a,YAN,"yan",{"peer":t})
		JI:
			p.yj4_ji_epoch=F.epoch(sim)
			var seats:Array=sim._hero_turn.get("yj4_ji_seats_"+str(a),[])
			seats.append(t)
			sim._hero_turn["yj4_ji_seats_"+str(a)]=seats
			F.start(sim,FRAME,a,JI,"ji",{"peer":t})

static func after_damage(sim,f:Dictionary)->bool:
	var a:=int(f.target)
	if not _has(sim,a,HUI) or f.get("yj4_hui_asked",false):return false
	f.yj4_hui_asked=true
	F.start(sim,FRAME,a,HUI,"huo",{"amount":int(f.get("sp4_damage_committed",f.get("amount",1)))})
	return true

static func judged(sim,parent:Dictionary,t:int,id:int,taken:bool)->void:
	var a:=int(parent.source)
	var n:=int(parent.amount)
	F.close(sim)
	if id<0:return
	var suit:=Wu.suit(sim,t,id,true,true)
	sim._emit("judge",{"actor":t,"effect":HUI,"shown":Wu.face(sim,t,id,true)})
	if not taken:sim._to_discard(id,suit,true)
	if not live(sim,t):return
	if F.C.is_red(suit):sim._heal(a,t,HUI)
	else:sim._draw(t,n,[],HUI)

static func _helpers(sim,a:int)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:return sim._effective_faction(t)=="魏")

static func dying(sim,rescue:Dictionary,t:int)->bool:
	if not live(sim,t) or int(sim._players[t].hp)>0 or rescue.get("yj4_shuai_asked",false) or sim._players[t].get("yj4_shuai_spent",false) or not sim._native_lord_eligible(t,SHUAI):return false
	rescue.yj4_shuai_asked=true
	if _helpers(sim,t).is_empty():return false
	F.start(sim,FRAME,t,SHUAI,"call",{"ref":int(rescue.id)})
	return true

static func settled(sim,rescue:Dictionary)->void:
	var paying:Array=rescue.get("yj4_shuai_debt",[])
	if not paying.is_empty():F.start(sim,FRAME,int(rescue.target),SHUAI,"debts",{"queue":paying.duplicate()})

static func discarded(sim,a:int,face:Dictionary,why:String,by:int)->void:
	if a!=sim._active or sim._phase!="discard" or by not in [-2,a] or why in ["death","replace","recast"] or not _has(sim,a,GUI):return
	if int(sim._hero_turn.get("yj4_gui_epoch",-1))!=F.epoch(sim):
		sim._hero_turn.yj4_gui_epoch=F.epoch(sim)
		sim._hero_turn.yj4_gui_suits=[]
	sim._hero_turn.yj4_gui_suits.append(String(face.suit))

static func discard_done(sim,a:int)->bool:
	if not _has(sim,a,GUI) or int(sim._hero_turn.get("yj4_gui_epoch",-1))!=F.epoch(sim) or sim._hero_turn.get("yj4_gui_done",-1)==F.epoch(sim):return false
	sim._hero_turn.yj4_gui_done=F.epoch(sim)
	var suits:Array=sim._hero_turn.get("yj4_gui_suits",[])
	if suits.size()<2 or not suits.all(func(s:String)->bool:return suits.count(s)==1):return false
	F.start(sim,FRAME,a,GUI,"gui")
	return true

static func end_phase(sim,a:int)->bool:
	for key:String in [XUE,"jie5_xingxue"]:
		if (key!=XUE and not sim._native_batch05()) or not _has(sim,a,key):continue
		var stamp:="yj4_xue_epoch" if key==XUE else "j19_xue_epoch"
		if sim._hero_turn.get(stamp,-1)==F.epoch(sim):continue
		sim._hero_turn[stamp]=F.epoch(sim)
		var upgraded:=bool(sim._players[a].get("yj4_yan_lost" if key==XUE else "j19_yan_lost",false))
		var cap:=int(sim._players[a].max_hp if upgraded else sim._players[a].hp)
		if cap<=0:continue
		F.start(sim,FRAME,a,key,"xue",{"cap":cap,"selected":[],"j19_gift":upgraded and key!=XUE})
		return true
	return false

static func _cards(sim,t:int,only_hand:bool)->Array:
	return F.payables(sim,t).filter(func(id:int)->bool:return (not only_hand or id in sim._players[t].hand) and Gifts.AE.payable(sim,t,id))

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	if not live(sim,a) and f.step!="debts":
		F.close(sim)
		return
	var opts:Array[Dictionary]=[]
	var owner:=a
	var optional:=false
	var hint:=""
	match String(f.step):
		"huo":
			optional=true
			for who:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"yj4_ruler_judge",who))
			hint="恢拓：让一名角色判定，红色回复体力，黑色摸牌"
		"call":
			optional=true
			opts.append(F.choice(sim,f,"yj4_ruler_call","兴衰：向其他魏势力角色求助"))
			hint="兴衰（限定技）"
		"helpers":
			if f.queue.is_empty():
				F.close(sim)
				return
			t=int(f.queue.pop_front())
			if not live(sim,t) or sim._effective_faction(t)!="魏":return
			owner=t
			f.peer=t
			opts.append(F.choice(sim,f,"yj4_ruler_help","令主公回复1点体力",-1,a))
			opts.append(F.choice(sim,f,"yj4_ruler_decline","不响应"))
			hint="兴衰：响应者在此次濒死结算结束后受到1点伤害"
		"debts":
			if f.queue.is_empty():
				F.close(sim)
				return
			t=int(f.queue.pop_front())
			if live(sim,t):F.damage(sim,-1,t,SHUAI)
			return
		"yan","ji":
			if not live(sim,t):
				F.close(sim)
				return
			owner=t
			if f.step=="yan" and not Gifts.transferable(sim,t,false,true).is_empty():opts.append(F.choice(sim,f,"yj4_ruler_surrender","交出装备区内所有牌，令孙休升级兴学",-1,a))
			for id:int in _cards(sim,t,f.step=="ji"):opts.append(F.card_option(sim,f,"yj4_ruler_drop",id))
			hint="宴诛：交出全部装备，或弃一张牌" if f.step=="yan" else "讥谀：选择要弃置的手牌"
		"spade":
			F.close(sim)
			if live(sim,t):F.L.CV.lose_hp(sim,t,1,JI)
			return
		"gui":
			optional=true
			opts.append(F.choice(sim,f,"yj4_ruler_draw","摸一张牌"))
			if int(sim._players[a].hp)<int(sim._players[a].max_hp):opts.append(F.choice(sim,f,"yj4_ruler_heal","回复1点体力"))
			hint="瑰藻：弃牌阶段弃置的至少两张牌，花色各不相同"
		"xue":
			for peer:int in L.seats(sim,a):
				if peer not in f.selected and f.selected.size()>=int(f.cap):continue
				var opt:=F.peer_option(sim,f,"yj4_ruler_toggle",peer)
				opt.selected=peer in f.selected
				opts.append(opt)
			if not f.selected.is_empty():opts.append(F.choice(sim,f,"yj4_ruler_study","确定兴学人选"))
			optional=true
			hint="兴学：选择至多 %d 名角色，依座次各摸一张，然后各自置一张于牌堆顶"%int(f.cap)
		"study_next":
			if f.queue.is_empty():
				F.close(sim)
				return
			t=int(f.queue.pop_front())
			if not live(sim,t):return
			f.peer=t
			f.step="return"
			sim._draw(t,1,[],String(f.effect))
			return
		"return":
			if not live(sim,t) or Gifts.transferable(sim,t).is_empty():
				f.step="study_next"
				return
			owner=t
			for id:int in Gifts.transferable(sim,t):
				opts.append(F.card_option(sim,f,"yj4_ruler_stack",id))
				if f.get("j19_gift",false):
					for s:int in f.selected:
						if s==t or not live(sim,s):continue
						var o:=F.choice(sim,f,"j19_study_give","将%s交给%s"%[F.C.card_name(sim._cards[id].type),sim._hero_profile(sim._players[s].hero).name],id,s)
						opts.append(o)
			hint="兴学：选择一张牌置于牌堆顶，或交给本次选中的另一人" if f.get("j19_gift",false) else "兴学：选择一张牌置于牌堆顶（暗手牌不向旁人公开）"
	F.ask(sim,f,owner,opts,optional,ASK,hint)

static func apply(sim,owner:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	var id:=int(o.card)
	match String(o.action):
		"pass":F.close(sim)
		"yj4_ruler_judge":
			t=int(o.target)
			L.skill(sim,a,HUI)
			f.step="judging"
			sim._begin_variant_judge(t,HJ)
		"yj4_ruler_call":
			L.skill(sim,a,SHUAI)
			sim._players[a].yj4_shuai_spent=true
			f.queue=_helpers(sim,a)
			f.step="helpers"
		"yj4_ruler_decline":pass
		"yj4_ruler_help":
			for frame:Dictionary in sim._frames:
				if int(frame.id)==int(f.ref):
					var debt:Array=frame.get("yj4_shuai_debt",[])
					debt.append(owner)
					frame.yj4_shuai_debt=debt
					break
			sim._heal(owner,a,SHUAI)
		"yj4_ruler_surrender":
			F.close(sim)
			var actual:=Gifts.send(sim,t,a,Gifts.transferable(sim,t,false,true),YAN)
			if actual>0:
				sim._players[a].yj4_yan_lost=true
				sim._emit("skill_lost",{"actor":a,"skill":YAN,"upgraded":XUE})
		"yj4_ruler_drop":
			var suit:=Wu.suit(sim,owner,id)
			if f.effect==JI:
				var suits:=_bans(sim,a)
				if suit not in suits:suits.append(suit)
				sim._hero_turn["yj4_ji_suits_"+str(a)]=suits
			if f.effect==JI and suit=="spade":f.step="spade"
			else:F.close(sim)
			sim._discard_held(owner,id,String(f.effect))
			if f.effect==JI and suit=="spade" and live(sim,a):R._flip(sim,a,JI)
		"yj4_ruler_draw","yj4_ruler_heal":
			F.close(sim)
			L.skill(sim,a,GUI)
			if o.action=="yj4_ruler_draw":sim._draw(a,1,[],GUI)
			else:sim._heal(a,a,GUI)
		"yj4_ruler_toggle":
			t=int(o.target)
			if t in f.selected:f.selected.erase(t)
			else:f.selected.append(t)
		"j19_study_give":
			f.step="study_next";Gifts.send(sim,owner,int(o.target),[id],String(f.effect))
		"yj4_ruler_study":
			L.skill(sim,a,String(f.effect))
			f.queue=L.seats(sim,a).filter(func(s:int)->bool:return s in f.selected)
			f.step="study_next"
		"yj4_ruler_stack":
			f.step="study_next"
			var public_card:bool=id not in sim._players[owner].hand
			var lion:bool=sim._take(owner,id,public_card)
			if id not in sim._removed:
				sim._deck.push_front(id)
				var event:={"actor":owner,"skill":f.effect,"amount":1}
				if public_card:event.shown=sim._public_card(id)
				sim._emit("return_to_deck",event)
			if lion and live(sim,owner):sim._heal(owner,owner,"baiyin")
