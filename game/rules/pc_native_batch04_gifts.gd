extends RefCounted
## 法正、张松、蔡夫人、甘夫人：秘密手牌、实际交牌批次、技能专属收支不与桌面其他移动混算。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const Tracker := preload("res://rules/pc_native_sp4_deck_skills.gd")
const Cat := preload("res://rules/pc_native_sp_recon_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const Wei := preload("res://rules/pc_country_wei_completion_rules.gd")
const FRAME := "b4_gift"
const ASK := "pc_native_yj4_gift_choice"
const PLAY := "pc_native_yj4_gift_play"
const EN := "yj_enyuan"
const XUAN := "yj_xuanhuo"
const QIANG := "yj_qiangshi"
const TU := "yj_xiantu"
const TING := "yj_qieting"
const XIAN := "yj_xianzhou"
const ZHI := "sp4_zhijie"
const SHU := "sp4_shushen"

static func _live(sim,a:int)->bool:
	return a>=0 and sim._present(a)

static func _has(sim,a:int,key:String)->bool:
	return _live(sim,a) and sim._has_skill(a,key)

static func transferable(sim,a:int,hand_only:=false,equip_only:=false)->Array:
	return L.he(sim,a).filter(func(id:int)->bool:
		var hand:bool=id in sim._players[a].hand
		return (not hand_only or hand) and (not equip_only or not hand) and AE.payable(sim,a,id))

static func send(sim,a:int,t:int,ids:Array,key:String)->int:
	if not _live(sim,a) or not _live(sim,t) or a==t:return 0
	var cards:Array[int]=[]
	var public_faces:Array=[]
	var lion:=false
	sim._native_move_begin()
	for id:int in ids:
		if id not in L.he(sim,a) or not AE.payable(sim,a,id):continue
		var public_card:bool=id not in sim._players[a].hand
		if sim._take(a,id,public_card):lion=true
		if id in sim._removed:continue
		cards.append(id)
		if public_card:public_faces.append(sim._public_card(id))
	if not cards.is_empty():
		sim._gain_hand_many(t,cards,key)
		sim._emit("skill_given",{"actor":a,"target":t,"skill":key,"amount":cards.size(),"shown_cards":public_faces})
	sim._native_move_end()
	if not cards.is_empty():sim._native_sp4_after_gain(t,cards.size())
	if lion and _live(sim,a):sim._heal(a,a,"baiyin")
	return cards.size()

static func _heart(sim,a:int)->Array:
	return transferable(sim,a,true).filter(func(id:int)->bool:return Wu.suit(sim,a,id)=="heart")

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if L.seats(sim,a,false).is_empty():return
	var p:Dictionary=sim._players[a]
	if _has(sim,a,XUAN) and p.get("yj4_xuan_phase",-1)!=F.epoch(sim) and not _heart(sim,a).is_empty():
		opts.append(F.root(sim,PLAY,XUAN,"眩惑：交出一张红桃手牌"))
	if _has(sim,a,XIAN) and not p.get("yj4_xian_spent",false) and not transferable(sim,a,false,true).is_empty():
		opts.append(F.root(sim,PLAY,XIAN,"献州：交出装备区内所有可移动的牌"))

static func open(sim,a:int,key:String)->void:
	F.start(sim,FRAME,a,key,"xuan_price" if key==XUAN else "xian_peer")

static func play_open(sim,t:int)->bool:
	for a:int in L.seats(sim,sim._active):
		for key:String in [QIANG,TU,ZHI]:
			if not _has(sim,a,key):continue
			var tag:=key+"_"+str(a)
			if sim._hero_turn.get(tag,-1)==F.epoch(sim):continue
			sim._hero_turn[tag]=F.epoch(sim)
			if key==QIANG:
				if a!=t or not L.seats(sim,a,false).any(func(s:int)->bool:return not sim._players[s].hand.is_empty()):continue
				F.start(sim,FRAME,a,key,"qiang")
			elif key==TU:
				if a==t:continue
				F.start(sim,FRAME,a,key,"tu",{"peer":t})
			else:
				if sim._players[t].hand.is_empty() or sim._players[a].get("sp4_zhi_round",-1)==sim._round:continue
				F.start(sim,FRAME,a,key,"zhi",{"peer":t})
			return true
	return false

static func _mark_qieting(sim,a:int,peers:Array)->void:
	if a==sim._active and peers.any(func(t:Variant)->bool:return t is int and t>=0 and t!=a):
		sim._hero_turn.yj4_ting_foreign=true

static func card(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if a>=0 and not f.get("delay_resolution",false):_mark_qieting(sim,a,sim._native_declared_targets(f))

static func _later(sim,job:Dictionary)->void:
	var q:Array=sim._v5_state.get("b4_gift_jobs",[])
	q.append(job)
	sim._v5_state.b4_gift_jobs=q

static func _shu(sim,a:int,mode:String)->void:
	if not _has(sim,a,SHU) or sim._players[a].get("sp4_shu_"+mode,-1)==sim._turn:return
	_later(sim,{"skill":SHU,"a":a,"mode":mode})

static func gained(sim,a:int,ids:Array)->void:
	if ids.size()>=2:_shu(sim,a,"heal_peer")

static func observe(sim,kind:String,e:Dictionary)->void:
	var a:=int(e.get("actor",-1))
	var t:=int(e.get("target",-1))
	if kind=="heal" and int(e.get("amount",0))>0 and _live(sim,t):
		_shu(sim,t,"draw_peer")
		if a!=t and _live(sim,a) and _has(sim,t,EN):
			_later(sim,{"skill":EN,"a":t,"t":a,"n":int(e.amount)})
	if kind=="death" and int(e.get("source",-1))==sim._active and sim._phase=="play":
		sim._hero_turn.yj4_kill_epoch=F.epoch(sim)
	if not F.is_use(kind,e) or a<0:return
	# A dodge response names the Sha source for the UI; it did not designate the attacker as its own card target.
	if kind=="use" or (kind=="respond" and e.card=="tao"):_mark_qieting(sim,a,e.get("targets",[t]))
	var typ:=Cat.category(String(e.card))
	if typ<0:return
	var types:Dictionary=sim._hero_turn.get("sp4_zhi_types_"+str(a),{})
	var count:=int(types.get(str(typ),0))+1
	types[str(typ)]=count
	sim._hero_turn["sp4_zhi_types_"+str(a)]=types
	if _has(sim,a,QIANG) and int(sim._hero_turn.get("yj4_qiang_"+str(a),-1))==typ:_later(sim,{"skill":QIANG,"a":a})
	if a!=sim._active or sim._phase!="play":return
	for mark:Dictionary in sim._hero_turn.get("sp4_zhi_records",[]):
		if int(mark.epoch)!=F.epoch(sim) or int(mark.typ)!=typ:continue
		var ids:Array=[]
		for face:Dictionary in sim._revealed_materials(e):
			if int(face.get("id",-1))>=0:ids.append(int(face.id))
		var job:={"skill":ZHI,"a":a,"sponsor":int(mark.owner),"discard":count-1,"epoch":F.epoch(sim),"card":String(e.card),"ids":ids}
		if kind=="use" and not sim._frames.is_empty() and Tracker._matches(sim._frames.back(),job):
			_attach(sim._frames.back(),job)
		elif kind=="respond":
			if e.card=="wuxie" and not sim._frames.is_empty() and sim._frames.back().kind=="card":_attach(sim._frames.back(),job)
			else:_later(sim,job)
		else:
			var pending:Array=sim._v5_state.get("b4_gift_wait",[])
			pending.append(job)
			sim._v5_state.b4_gift_wait=pending

static func _attach(f:Dictionary,job:Dictionary)->void:
	var jobs:Array=f.get("b4_gift_after",[])
	jobs.append(job)
	f.b4_gift_after=jobs

static func created(sim,f:Dictionary)->void:
	var q:Array=sim._v5_state.get("b4_gift_wait",[])
	for j:Dictionary in q.duplicate():
		if Tracker._matches(f,j):
			q.erase(j)
			_attach(f,j)

static func finished(sim,f:Dictionary)->void:
	for j:Dictionary in f.get("b4_gift_after",[]):_later(sim,j)
	f.erase("b4_gift_after")

static func _balance(sim,a:int,epoch:int,delta:int)->void:
	for m:Dictionary in sim._hero_turn.get("sp4_zhi_records",[]):
		if int(m.owner)==a and int(m.epoch)==epoch:
			m.net=int(m.net)+delta
			return

static func flush(sim)->bool:
	var wait:Array=sim._v5_state.get("b4_gift_wait",[])
	while not wait.is_empty():_later(sim,wait.pop_front())
	var q:Array=sim._v5_state.get("b4_gift_jobs",[])
	while not q.is_empty():
		var j:Dictionary=q.pop_front()
		var a:=int(j.a)
		if not _live(sim,a):continue
		match String(j.skill):
			EN:
				if not _live(sim,int(j.t)):continue
				L.skill(sim,a,EN)
				for i in int(j.n):sim._draw(int(j.t),1)
				return true
			QIANG:
				if not _has(sim,a,QIANG):continue
				F.start(sim,FRAME,a,QIANG,"qiang_draw")
			SHU:
				if not _has(sim,a,SHU) or sim._players[a].get("sp4_shu_"+String(j.mode),-1)==sim._turn:continue
				F.start(sim,FRAME,a,SHU,String(j.mode))
			ZHI:
				var earned:Array[int]=[]
				F.start(sim,FRAME,a,ZHI,"zhi_discard",{"left":int(j.discard),"sponsor":j.sponsor,"epoch":j.epoch})
				sim._draw(a,1,earned,ZHI)
				_balance(sim,int(j.sponsor),int(j.epoch),earned.size())
		return true
	return false

static func damaged(sim,f:Dictionary)->bool:
	var a:=int(f.target)
	var t:=int(f.source)
	if not _has(sim,a,EN) or t==a or not _live(sim,t) or f.get("yj4_en_after",false):return false
	f.yj4_en_after=true
	L.skill(sim,a,EN)
	F.start(sim,FRAME,a,EN,"resent",{"peer":t})
	return true

static func wants_end(sim)->bool:
	return not sim._hero_turn.get("yj4_tu_givers",[]).is_empty() or not sim._hero_turn.get("sp4_zhi_records",[]).is_empty()

static func play_end(sim,a:int)->bool:
	var owners:Array=sim._hero_turn.get("yj4_tu_givers",[])
	while not owners.is_empty():
		var who:=int(owners.pop_front())
		if int(sim._hero_turn.get("yj4_kill_epoch",-1))!=F.epoch(sim) and _live(sim,who):
			F.L.CV.lose_hp(sim,who,1,TU)
			return true
	var records:Array=sim._hero_turn.get("sp4_zhi_records",[])
	while not records.is_empty():
		var m:Dictionary=records.pop_front()
		if int(m.epoch)!=F.epoch(sim) or int(m.net)<=0:continue
		if _live(sim,int(m.owner)):sim._draw(int(m.owner),1)
		if _live(sim,a):sim._draw(a,1)
		return true
	return false

static func end_phase_tail(sim,a:int)->bool:
	if not _live(sim,a) or sim._hero_turn.get("yj4_ting_foreign",false):return false
	for who:int in L.seats(sim,a,false):
		var tag:="yj4_ting_"+str(who)
		if not _has(sim,who,TING) or sim._hero_turn.get(tag,-1)==F.epoch(sim):continue
		sim._hero_turn[tag]=F.epoch(sim)
		F.start(sim,FRAME,who,TING,"ting",{"peer":a})
		return true
	return false

static func _reveal(sim,owner:int,seat:int,id:int,key:String)->void:
	if id<0 or id not in sim._players[seat].hand:return
	var typ:=Cat.category(String(sim._cards[id].type))
	L.skill(sim,owner,key)
	sim._emit("skill_reveal",{"actor":owner,"target":seat,"skill":key,"shown":sim._public_card(id)})
	if key==QIANG:sim._hero_turn["yj4_qiang_"+str(owner)]=typ
	else:
		sim._players[owner].sp4_zhi_round=sim._round
		var marks:Array=sim._hero_turn.get("sp4_zhi_records",[])
		marks.append({"owner":owner,"typ":typ,"epoch":F.epoch(sim),"net":0})
		sim._hero_turn.sp4_zhi_records=marks

static func _reach(sim,a:int,t:int)->bool:
	return a!=t and _live(sim,t) and sim._native_attack_contains(a,t,sim._distance(a,t)<=sim._attack_reach(a,sim._equipment(a,"weapon")))

static func _xuan_zones(sim,a:int,t:int)->Array[Dictionary]:
	var opts:Array[Dictionary]=[]
	for z:Dictionary in sim._zone_choices(t,false,a):
		if z.action=="hidden" or AE.payable(sim,t,int(z.card)):
			var o:Dictionary=sim._opt("yj4_gift_take",int(z.card),t,XUAN,XUAN)
			o.zone=z
			o.label="一张暗手牌" if z.action=="hidden" else F.C.card_name(String(z.effective))
			opts.append(o)
	return opts

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	var owner:=a
	var optional:=false
	var opts:Array[Dictionary]=[]
	var hint:=""
	match String(f.step):
		"xuan_price":
			optional=true
			for id:int in _heart(sim,a):opts.append(F.card_option(sim,f,"yj4_gift_price",id))
			hint="眩惑：选择交出的红桃手牌"
		"xuan_peer","xian_peer","qiang":
			optional=true
			for who:int in L.seats(sim,a,false):
				if f.step!="qiang" or not sim._players[who].hand.is_empty():
					opts.append(F.peer_option(sim,f,"yj4_gift_peer",who))
			hint="选择一名其他角色"
		"xuan_take":
			if _live(sim,a) and _live(sim,t):opts=_xuan_zones(sim,a,t)
			hint="眩惑：从对方的手牌或装备中获得一张"
		"xuan_again":
			if int(f.taken) in sim._players[a].hand:
				for who:int in L.seats(sim,a,false):
					if who!=t:opts.append(F.peer_option(sim,f,"yj4_gift_relay",who))
			optional=true
			hint="眩惑：可将刚取得的牌交给第三人"
		"resent":
			owner=t
			for id:int in _heart(sim,t):opts.append(F.card_option(sim,f,"yj4_gift_heart",id))
			opts.append(F.choice(sim,f,"yj4_gift_lose","失去1点体力"))
			hint="恩怨：交给法正一张红桃手牌，或失去1点体力"
		"tu":
			optional=true
			opts.append(F.choice(sim,f,"yj4_gift_tu","摸两张牌并交给当前角色两张牌",-1,t))
			hint="献图：若当前角色本阶段未杀死过角色，你将失去1点体力"
		"tu_select":
			var available:=transferable(sim,a)
			var need:=mini(2,available.size())
			if need==0 or not _live(sim,t):
				F.close(sim)
				return
			for id:int in available:
				if f.picked.size()>=need and id not in f.picked:continue
				var op:=F.card_option(sim,f,"yj4_gift_toggle",id)
				op.selected=id in f.picked
				opts.append(op)
			if f.picked.size()==need:opts.append(F.choice(sim,f,"yj4_gift_send","交出所选牌"))
			hint="献图：同一次交牌"
		"qiang_draw":
			optional=true
			opts.append(F.choice(sim,f,"yj4_gift_draw","强识：摸一张牌"))
			hint="强识"
		"zhi":
			optional=true
			if a==t:
				for id:int in sim._players[t].hand:opts.append(F.card_option(sim,f,"sp4_gift_show",id))
			else:opts.append(F.choice(sim,f,"sp4_gift_show","展示其一张暗手牌",-1,t))
			hint="智诫：展示出牌角色的一张手牌"
		"zhi_discard":
			if int(f.left)<=0 or not _live(sim,a):
				F.close(sim)
				return
			for id:int in F.payables(sim,a):opts.append(F.card_option(sim,f,"sp4_gift_pay",id))
			hint="智诫：还须弃置 %d 张牌"%f.left
		"heal_peer","draw_peer":
			optional=true
			for who:int in L.seats(sim,a,false):
				if f.step=="draw_peer" or int(sim._players[who].hp)<int(sim._players[who].max_hp):
					opts.append(F.peer_option(sim,f,"sp4_gift_bless",who))
			hint="淑慎：令一名其他角色"+("回复1点体力" if f.step=="heal_peer" else "摸两张牌")
		"ting":
			optional=true
			opts.append(F.choice(sim,f,"yj4_gift_draw","窃听：摸一张牌"))
			var moves:Array[Dictionary]=[]
			Wei._push_moves(sim,moves,t,a,TING)
			for z:Dictionary in moves:
				if z.zone=="judgment" or not AE.payable(sim,t,int(z.card)):continue
				var op:=F.choice(sim,f,"yj4_gift_equip","移动 "+F.C.card_name(String(z.effective)),int(z.card),t)
				op.move=z
				opts.append(op)
			hint="窃听：摸牌，或移动该角色的一件装备至自己的对应空栏"
		"xian_choose":
			owner=t
			opts.append(F.choice(sim,f,"yj4_gift_recover","令其回复 %d 点体力"%int(f.n),-1,a))
			for who:int in L.seats(sim,t,false):
				if not _reach(sim,t,who) or (f.selected.size()>=int(f.n) and who not in f.selected):continue
				var op:=F.peer_option(sim,f,"yj4_gift_target",who)
				op.selected=who in f.selected
				opts.append(op)
			if not f.selected.is_empty():opts.append(F.choice(sim,f,"yj4_gift_strike","确定伤害目标"))
			hint="献州：回复体力，或对自己攻击范围内至多 %d 人各造成1点伤害"%f.n
		"xian_hits":
			if f.selected.is_empty() or not _live(sim,t):
				F.close(sim)
				return
			var who:=int(f.selected.pop_front())
			if _live(sim,who):F.damage(sim,t,who,XIAN)
			return
	F.ask(sim,f,owner,opts,optional,ASK,hint)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	var id:=int(op.card)
	var t:=int(op.target)
	var owner:=int(f.source)
	match String(op.action):
		"pass":F.close(sim)
		"yj4_gift_price":
			f.price=id
			f.step="xuan_peer"
		"yj4_gift_peer":
			f.peer=t
			match String(f.effect):
				XUAN:
					sim._players[a].yj4_xuan_phase=F.epoch(sim)
					L.skill(sim,a,XUAN)
					f.step="xuan_take"
					send(sim,a,t,[int(f.price)],XUAN)
				QIANG:
					F.close(sim)
					var hand:Array=sim._players[t].hand
					if not hand.is_empty():_reveal(sim,a,t,int(hand[sim._rng.pick(hand.size())]),QIANG)
				XIAN:
					sim._players[a].yj4_xian_spent=true
					f.step="xian_choose"
					f.selected=[]
					L.skill(sim,a,XIAN)
					f.n=send(sim,a,t,transferable(sim,a,false,true),XIAN)
		"yj4_gift_take":
			var physical:int=sim._snatch_card(a,t,op.zone,XUAN)
			if physical<0:F.close(sim)
			else:
				f.taken=physical
				f.step="xuan_again"
		"yj4_gift_relay":
			F.close(sim)
			send(sim,a,t,[int(f.taken)],XUAN)
		"yj4_gift_heart":
			F.close(sim)
			send(sim,a,owner,[id],EN)
		"yj4_gift_lose":
			F.close(sim)
			F.L.CV.lose_hp(sim,a,1,EN)
		"yj4_gift_tu":
			L.skill(sim,a,TU)
			var list:Array=sim._hero_turn.get("yj4_tu_givers",[])
			if a not in list:list.append(a)
			sim._hero_turn.yj4_tu_givers=list
			f.step="tu_select"
			f.picked=[]
			sim._draw(a,2,[],TU)
		"yj4_gift_toggle":
			if id in f.picked:f.picked.erase(id)
			else:f.picked.append(id)
		"yj4_gift_send":
			F.close(sim)
			send(sim,a,int(f.peer),f.picked,TU)
		"yj4_gift_draw":
			F.close(sim)
			L.skill(sim,a,String(f.effect))
			sim._draw(a,1,[],String(f.effect))
		"sp4_gift_show":
			t=int(f.peer)
			F.close(sim)
			if id<0 and not sim._players[t].hand.is_empty():id=int(sim._players[t].hand[sim._rng.pick(sim._players[t].hand.size())])
			_reveal(sim,a,t,id,ZHI)
		"sp4_gift_pay":
			f.left=int(f.left)-1
			sim._discard_held(a,id,ZHI)
			if id in sim._discard:_balance(sim,int(f.sponsor),int(f.epoch),-1)
		"sp4_gift_bless":
			sim._players[a]["sp4_shu_"+String(f.step)]=sim._turn
			F.close(sim)
			L.skill(sim,a,SHU)
			if f.step=="heal_peer":sim._heal(a,t,SHU)
			else:sim._draw(t,2,[],SHU)
		"yj4_gift_equip":
			F.close(sim)
			L.skill(sim,a,TING)
			Wei._move_field(sim,a,op.move)
		"yj4_gift_recover":
			F.close(sim)
			sim._heal(a,owner,XIAN,int(f.n))
		"yj4_gift_target":
			if t in f.selected:f.selected.erase(t)
			else:f.selected.append(t)
		"yj4_gift_strike":
			var chosen:Array=f.selected.duplicate()
			f.selected=L.seats(sim,a,false).filter(func(who:int)->bool:return who in chosen)
			f.step="xian_hits"
