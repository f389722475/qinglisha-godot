extends RefCounted
## 摸/出/弃牌阶段真正进入前可选择跳过；不伪造阶段开始，不把“替换摸牌”误计作跳过。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Gifts := preload("res://rules/pc_native_batch04_gifts.gd")
const Plans := preload("res://rules/pc_native_mougong_phase_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "b4_phase_gates"
const ASK := "pc_native_sp4_phase_choice"
const FEN := "yj_fenli"
const PING := "yj_pingkou"
const HUAN := "sp4_huantu"
const BI := "sp4_bihuo"
const BO := "sp4_bojian"
const JI := "sp4_jiwei"

static func _live(sim,a:int)->bool:
	return a>=0 and sim._present(a)

static func _has(sim,a:int,key:String)->bool:
	return _live(sim,a) and sim._has_skill(a,key)

static func _metric(sim,a:int,phase:String)->int:
	if phase=="play":return int(sim._players[a].hp)
	if phase=="draw":return sim._players[a].hand.size()
	return L.he(sim,a).size()-sim._players[a].hand.size()

static func _top(sim,a:int,phase:String)->bool:
	var n:=_metric(sim,a,phase)
	if phase=="discard" and n<=0:return false
	for t:int in L.seats(sim,a,false):
		if _metric(sim,t,phase)>n:return false
	return true

static func intercept(sim,phase:String)->bool:
	var a:=int(sim._active)
	if phase not in ["draw","play","discard"] or not _live(sim,a):return false
	var stamp:="%d:%d:%s"%[sim._turn,a,phase]
	if sim._v5_state.get("sp4_gate_pass","")==stamp:
		sim._v5_state.erase("sp4_gate_pass")
		return false
	if Plans.planned(sim,phase):return false
	var jobs:Array=[]
	for who:int in L.seats(sim,a):
		if who==a and _has(sim,a,FEN) and _top(sim,a,phase):jobs.append({"key":FEN,"a":a})
		elif who!=a and phase=="draw" and _has(sim,who,HUAN) and sim._players[who].get("sp4_huan_round",-1)!=sim._round and sim._native_attack_contains(who,a,sim._distance(who,a)<=sim._attack_reach(who,sim._equipment(who,"weapon"))) and not Gifts.transferable(sim,who).is_empty():
			jobs.append({"key":HUAN,"a":who})
	if jobs.is_empty():return false
	F.start(sim,FRAME,a,FEN,"gate",{"jobs":jobs,"phase_name":phase,"stamp":stamp})
	return true

static func _skip(sim,f:Dictionary,key:String)->void:
	var a:=int(f.source)
	var phase:=String(f.phase_name)
	F.close(sim)
	sim._emit("phase_skipped",{"actor":a,"phase":phase,"skill":key})
	match phase:
		"draw":sim._native_skip_draw(a)
		"play":sim._advance_phase("discard")
		"discard":sim._advance_phase("end")

static func rescued(sim,f:Dictionary,t:int)->bool:
	var seen:Array=f.get("sp4_bi_checked",[])
	for a:int in L.seats(sim,sim._active):
		if a in seen or not _has(sim,a,BI) or sim._players[a].get("sp4_bi_spent",false):continue
		seen.append(a)
		f.sp4_bi_checked=seen
		F.start(sim,FRAME,a,BI,"protect",{"peer":t})
		return true
	return false

static func distance(sim,a:int,t:int)->int:
	var p:Dictionary=sim._players[t]
	return int(p.get("sp4_bi_distance",0)) if a!=t and p.get("sp4_bi_round",-1)==sim._round else 0

static func end_phase(sim,t:int)->bool:
	var queue:Array=sim._hero_turn.get("sp4_huan_due",[])
	while not queue.is_empty():
		var a:=int(queue.pop_front())
		if _live(sim,a) and _live(sim,t):
			F.start(sim,FRAME,a,HUAN,"settle",{"peer":t})
			return true
	return false

static func observe(sim,kind:String,e:Dictionary)->void:
	var a:=int(e.get("actor",-1))
	if kind=="phase_skipped" and a==sim._active:
		sim._hero_turn.yj4_skips=int(sim._hero_turn.get("yj4_skips",0))+1
	if not F.is_use(kind,e) or a<0 or a!=sim._active or sim._phase!="play":return
	var p:Dictionary=sim._players[a]
	# Continue recording across temporary skill suppression: next personal phase compares to the actual prior phase.
	if not sim._has_skill(a,BO,true):return
	var record:Dictionary=p.get("sp4_bo_now",{})
	if int(record.get("epoch",-1))!=F.epoch(sim):
		record={"epoch":F.epoch(sim),"n":0,"suits":[],"cards":[]}
		p.sp4_bo_now=record
	record.n=int(record.n)+1
	var faces:Array=sim._revealed_materials(e)
	var suit:="none"
	if faces.size()==1:suit=String(faces[0].get("suit","none"))
	if suit not in record.suits:record.suits.append(suit)
	for face:Dictionary in faces:
		var id:=int(face.get("id",-1))
		if id>=0 and id not in record.cards:record.cards.append(id)

static func wants_end(sim,a:int)->bool:
	return sim._has_skill(a,BO,true)

static func play_end(sim,a:int)->bool:
	if not wants_end(sim,a) or sim._hero_turn.get("sp4_bo_done",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_bo_done=F.epoch(sim)
	var p:Dictionary=sim._players[a]
	var record:Dictionary=p.get("sp4_bo_now",{})
	if int(record.get("epoch",-1))!=F.epoch(sim):record={"n":0,"suits":[],"cards":[]}
	var last:Array=p.get("sp4_bo_last",[0,0])
	p.sp4_bo_last=[int(record.n),record.suits.size()]
	if not _has(sim,a,BO):return false
	if int(record.n)!=int(last[0]) and record.suits.size()!=int(last[1]):
		L.skill(sim,a,BO)
		sim._draw(a,1,[],BO)
		return true
	var cards:Array=record.cards.filter(func(id:int)->bool:return id in sim._discard)
	if cards.is_empty():return false
	L.skill(sim,a,BO)
	F.start(sim,FRAME,a,BO,"bo_card",{"cards":cards})
	return true

static func lost(sim,ids:Array)->void:
	if not ids.is_empty():sim._hero_turn.sp4_ji_loss=true

static func turn_end(sim,t:int)->bool:
	if sim._native_batch05() and _has(sim,t,sim.Turns14.PING) and int(sim._hero_turn.get("yj4_skips",0))>0 and not sim._hero_turn.get("b514_ping_asked",false):
		sim._hero_turn.b514_ping_asked=true
		F.start(sim,FRAME,t,sim.Turns14.PING,"choose_hits",{"picked":[],"n":int(sim._hero_turn.yj4_skips)})
		return true
	if _has(sim,t,PING) and int(sim._hero_turn.get("yj4_skips",0))>0 and not sim._hero_turn.get("yj4_ping_asked",false):
		sim._hero_turn.yj4_ping_asked=true
		F.start(sim,FRAME,t,PING,"choose_hits",{"picked":[],"n":int(sim._hero_turn.yj4_skips)})
		return true
	if sim._hero_turn.get("sp4_ji_loss",false):
		for a:int in L.seats(sim,t,false):
			if not _has(sim,a,JI) or sim._hero_turn.get("sp4_ji_end_"+str(a),false):continue
			sim._hero_turn["sp4_ji_end_"+str(a)]=true
			L.skill(sim,a,JI)
			sim._draw(a,1,[],JI)
			return true
	return false

static func prepare(sim,a:int)->bool:
	if not _has(sim,a,JI) or sim._hero_turn.get("sp4_ji_prepare",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_ji_prepare=F.epoch(sim)
	var ids:Array=sim._players[a].hand
	if ids.size()<maxi(L.seats(sim,a).size(),int(sim._players[a].hp)) or L.seats(sim,a,false).is_empty():return false
	var red:Array=ids.filter(func(id:int)->bool:return F.C.is_red(Wu.suit(sim,a,id)))
	var black:Array=ids.filter(func(id:int)->bool:return not F.C.is_red(Wu.suit(sim,a,id)))
	L.skill(sim,a,JI)
	F.start(sim,FRAME,a,JI,"ji_color",{"red":red,"black":black,"batches":{},"picked":[]})
	return true

static func _assign_color(f:Dictionary,c:String)->void:
	f.left=f[c].duplicate()
	f.step="ji_assign"

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	var owner:=a
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"gate":
			if f.jobs.is_empty():
				F.close(sim)
				sim._v5_state.sp4_gate_pass=f.stamp
				sim._advance_phase(String(f.phase_name))
				return
			var job:Dictionary=f.jobs[0]
			owner=int(job.a)
			f.effect=job.key
			optional=true
			if job.key==FEN:
				var skip:=F.choice(sim,f,"yj4_fen_skip","奋励：跳过"+String({"draw":"摸牌","play":"出牌","discard":"弃牌"}[f.phase_name])+"阶段")
				skip.phase=f.phase_name
				opts.append(skip)
			else:
				for id:int in Gifts.transferable(sim,owner):opts.append(F.card_option(sim,f,"sp4_huan_pay",id))
			if opts.is_empty():
				f.jobs.pop_front()
				return
			hint="可跳过即将进入的阶段"
		"skip_paid":
			_skip(sim,f,HUAN)
			return
		"settle":
			opts.append(F.choice(sim,f,"sp4_huan_care","令其回复1点体力并摸两张牌",-1,t))
			opts.append(F.choice(sim,f,"sp4_huan_trade","自己摸三张并交给其两张手牌"))
			hint="缓图：结算本回合已经发动的效果"
		"huan_send":
			var hand:=Gifts.transferable(sim,a,true)
			var n:=mini(2,hand.size())
			if n==0:
				F.close(sim)
				return
			for id:int in hand:
				if f.picked.size()>=n and id not in f.picked:continue
				var op:=F.card_option(sim,f,"sp4_gate_card",id)
				op.selected=id in f.picked
				opts.append(op)
			if f.picked.size()==n:opts.append(F.choice(sim,f,"sp4_huan_send","交给该角色"))
			hint="缓图：选择两张手牌"
		"protect":
			optional=true
			opts.append(F.choice(sim,f,"sp4_bi_save","避祸：令其摸三张牌，直到本轮结束其距离增加",-1,t))
			hint="该角色已脱离濒死"
		"choose_hits":
			optional=true
			for who:int in L.seats(sim,a,false):
				if f.picked.size()>=int(f.n) and who not in f.picked:continue
				var op:=F.peer_option(sim,f,"yj4_ping_toggle",who)
				op.selected=who in f.picked
				opts.append(op)
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"yj4_ping_begin","依次造成伤害"))
			hint="平寇：至多选择 %d 名其他角色"%f.n
			if f.effect!=PING:hint+="；结算后从牌堆随机获得一张装备"
		"hits":
			if f.todo.is_empty():
				F.close(sim)
				if sim._native_batch05() and f.effect==sim.Turns14.PING:sim.Turns14.ping_reward(sim,a)
				return
			var who:=int(f.todo.pop_front())
			if _live(sim,who):F.damage(sim,a,who,String(f.effect))
			return
		"bo_card":
			for id:int in f.cards:
				if id in sim._discard:opts.append(F.card_option(sim,f,"sp4_bo_card",id))
			hint="博鉴：选择本阶段使用过且仍在弃牌堆的牌"
		"bo_peer":
			for who:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"sp4_bo_peer",who))
			hint="将选中的牌交给该角色"
		"ji_color":
			if f.red.size()!=f.black.size():
				_assign_color(f,"red" if f.red.size()>f.black.size() else "black")
				return
			opts.append(F.choice(sim,f,"sp4_ji_red","分配红色牌"))
			opts.append(F.choice(sim,f,"sp4_ji_black","分配黑色牌"))
			hint="济危：两色数量相同，选择一种"
		"ji_assign":
			if f.left.is_empty():
				F.close(sim)
				for who:int in L.seats(sim,a,false):
					var portion:Array=f.batches.get(str(who),[])
					if not portion.is_empty():Gifts.send(sim,a,who,portion,JI)
				return
			for id:int in f.left:
				var op:=F.card_option(sim,f,"sp4_gate_card",id)
				op.selected=id in f.picked
				opts.append(op)
			if not f.picked.is_empty():
				for who:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"sp4_ji_assign",who))
			hint="济危：选择一组牌与收牌人，分配完毕后统一交牌"
	F.ask(sim,f,owner,opts,optional,ASK,hint)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	var t:=int(op.target)
	var owner:=int(f.source)
	var id:=int(op.card)
	match String(op.action):
		"pass":
			if f.step=="gate":f.jobs.pop_front()
			else:F.close(sim)
		"yj4_fen_skip":
			L.skill(sim,a,FEN)
			_skip(sim,f,FEN)
		"sp4_huan_pay":
			sim._players[a].sp4_huan_round=sim._round
			L.skill(sim,a,HUAN)
			Gifts.send(sim,a,owner,[id],HUAN)
			var queue:Array=sim._hero_turn.get("sp4_huan_due",[])
			queue.append(a)
			sim._hero_turn.sp4_huan_due=queue
			f.step="skip_paid"
		"sp4_huan_care":
			F.close(sim)
			sim._heal(a,t,HUAN)
			sim._draw(t,2,[],HUAN)
		"sp4_huan_trade":
			f.picked=[]
			f.step="huan_send"
			sim._draw(a,3,[],HUAN)
		"sp4_gate_card","yj4_ping_toggle":
			var value:=t if op.action=="yj4_ping_toggle" else id
			if value in f.picked:f.picked.erase(value)
			else:f.picked.append(value)
		"sp4_huan_send":
			F.close(sim)
			Gifts.send(sim,a,int(f.peer),f.picked,HUAN)
		"sp4_bi_save":
			F.close(sim)
			sim._players[a].sp4_bi_spent=true
			L.skill(sim,a,BI)
			sim._draw(t,3,[],BI)
			var p:Dictionary=sim._players[t]
			p.sp4_bi_distance=distance(sim,-1,t)+L.seats(sim,a).size()
			p.sp4_bi_round=sim._round
		"yj4_ping_begin":
			L.skill(sim,a,String(f.effect))
			f.todo=L.seats(sim,a,false).filter(func(who:int)->bool:return who in f.picked)
			f.step="hits"
		"sp4_bo_card":
			f.price=id
			f.step="bo_peer"
		"sp4_bo_peer":
			F.close(sim)
			var card:=int(f.price)
			if card in sim._discard:
				sim._discard.erase(card)
				sim._gain_hand(t,card,BO)
				sim._native_sp4_after_gain(t)
				sim._emit("gain",{"actor":t,"skill":BO,"amount":1,"shown":sim._public_card(card)})
		"sp4_ji_red","sp4_ji_black":_assign_color(f,"red" if op.action=="sp4_ji_red" else "black")
		"sp4_ji_assign":
			var give:Array=f.batches.get(str(t),[])
			for card:int in f.picked:
				if card in f.left:
					f.left.erase(card)
					give.append(card)
			f.batches[str(t)]=give
			f.picked=[]
