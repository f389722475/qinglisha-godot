extends RefCounted
## 1177/1178、1240–1243：秘密选牌不是议事，三级血途是实际派生技能，不用假武将覆盖。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Cap := preload("res://rules/pc_native_divine_awakening_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "b4_sp_mission"
const ASK := "pc_native_sp4_mission_choice"
const PLAY := "pc_native_sp4_mission_play"
const LAI := "sp4_laishou"
const LUAN := "sp4_luanqun"
const XUE := "sp4_xuetu"
const XUE2 := "sp4_xuetu_lv2"
const XUE3 := "sp4_xuetu_lv3"
const WEI := "sp4_weiming"

static func _present(sim,a:int)->bool:
	return a>=0 and sim._present(a)

static func prevent(sim,f:Dictionary,n:int)->bool:
	var a:=int(f.target)
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,LAI) or int(p.max_hp)>=9 or n-mini(int(p.get("b4_shield",0)),n)<int(p.hp):return false
	L.skill(sim,a,LAI)
	sim._frames.pop_back()
	Cap.max_hp(sim,a,n,LAI)
	sim._emit("damage_prevented",{"actor":f.source,"target":a,"card":f.effect,"skill":LAI})
	return true

static func prepare(sim,a:int)->bool:
	if not sim._has_skill(a,LAI) or int(sim._players[a].max_hp)<9 or sim._hero_turn.get("sp4_lai_prepare",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_lai_prepare=F.epoch(sim)
	L.skill(sim,a,LAI)
	sim._kill(-1,a,LAI)
	return true

static func _unmarked(sim,a:int)->Array:
	var done:Array=sim._players[a].get("sp4_mission_seats",[])
	return L.seats(sim,a,false).filter(func(t:int)->bool:return t not in done)

static func play_open(sim,a:int)->bool:
	if not sim._has_skill(a,WEI) or sim._players[a].has("sp4_mission_result") or _unmarked(sim,a).is_empty() or sim._hero_turn.get("sp4_wei_begin",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_wei_begin=F.epoch(sim)
	F.start(sim,FRAME,a,WEI,"record")
	return true

static func death(sim,source:int,t:int,reason:String)->void:
	if reason=="possession":return
	for a:int in L.seats(sim,sim._active):
		var p:Dictionary=sim._players[a]
		if not sim._has_skill(a,WEI) or p.has("sp4_mission_result"):continue
		var marked:bool=t in p.get("sp4_mission_seats",[])
		if not marked and source!=a:continue
		p.sp4_mission_result="failure" if marked else "success"
		L.skill(sim,a,WEI)
		var key:=XUE3 if marked else XUE2
		if sim._has_skill(a,XUE,true):
			p.sp4_xue_replaced=true
			var gained:Array=p.get("hero_gained",[])
			gained.erase(XUE)
			if key not in gained:gained.append(key)
			p.hero_gained=gained
			sim._emit("skill_gained",{"actor":a,"skill":key,"old_skill":XUE,"source_skill":WEI})
		sim._emit("mission",{"actor":a,"target":t,"skill":WEI,"result":p.sp4_mission_result})

static func lost(p:Dictionary,key:String)->bool:
	return key==XUE and p.get("sp4_xue_replaced",false) and XUE not in p.get("hero_gained",[])

static func _used(sim,a:int,slot:String)->bool:
	return int(sim._players[a].get("sp4_xue_slots",{}).get(slot,-1))==F.epoch(sim)

static func _mode(sim,a:int)->String:
	for key:String in [XUE3,XUE2,XUE]:
		if sim._has_skill(a,key):return key
	return ""

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,LUAN) and not p.hand.is_empty() and int(p.get("sp4_luan_play",-1))!=F.epoch(sim):
		opts.append(F.root(sim,PLAY,LUAN,"乱群：所有有手牌的角色同时展示一张手牌"))
	var key:=_mode(sim,a)
	if key.is_empty():return
	for side:String in ["heal","draw"]:
		if key!=XUE2 and (bool(p.get("sp4_xue_yin",false))!=(side=="draw") or _used(sim,a,key)):continue
		if key==XUE2 and _used(sim,a,key+side):continue
		for t:int in L.seats(sim,a,key!=XUE3):
			if side=="heal":
				if key!=XUE3 and int(sim._players[t].hp)>=int(sim._players[t].max_hp):continue
				if key==XUE3 and L.he(sim,t).is_empty():continue
			var op:Dictionary=sim._opt(PLAY,-1,t,key,key)
			op.id+=":"+side
			op.side=side
			op.label=("血途：令其回复1点体力" if side=="heal" else "血途：令其摸两张牌") if key!=XUE3 else ("血途：自己回复，令其弃两张" if side=="heal" else "血途：自己摸牌，对其造成伤害")
			opts.append(op)

static func open(sim,a:int,op:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	var key:=String(op.skill)
	var t:=int(op.target)
	if key==LUAN:
		p.sp4_luan_play=F.epoch(sim)
		L.skill(sim,a,LUAN)
		F.start(sim,FRAME,a,LUAN,"ballot",{"voters":L.seats(sim,a).filter(func(s:int)->bool:return not sim._players[s].hand.is_empty()),"cursor":0,"votes":{}})
		return
	var side:=String(op.side)
	var slots:Dictionary=p.get("sp4_xue_slots",{})
	slots[key+side if key==XUE2 else key]=F.epoch(sim)
	p.sp4_xue_slots=slots
	if key!=XUE2:p.sp4_xue_yin=not bool(p.get("sp4_xue_yin",false))
	if key==XUE2 and sim._native_reaction_hero_rules():
		# XueTu_Lv2.lua:37,39,104,125,330,333; GameAnimLogic.lua:1235,1251–1252.
		sim._emit("skill",{"actor":a,"target":t,"skill":key,"native_sound_time":1 if side=="heal" else 2})
	else:L.skill(sim,a,key)
	if key!=XUE3:
		if side=="heal":sim._heal(a,t,key)
		else:sim._draw(t,2)
	else:
		F.start(sim,FRAME,a,key,"xue_discard" if side=="heal" else "xue_damage",{"peer":t,"left":2})
		if side=="heal":sim._heal(a,a,key)
		else:sim._draw(a,1)

static func turn_end(sim,a:int)->void:
	sim._players[a].erase("sp4_luan_sources")

static func allows(sim,a:int,t:int)->bool:
	if a<0 or sim._active!=a or sim._phase!="play":return true
	var p:Dictionary=sim._players[a]
	var who:Array=p.get("sp4_luan_sources",[])
	return who.is_empty() or int(p.get("sp4_first_attack",-1))==F.epoch(sim) or t in who

static func stamp(sim,f:Dictionary)->void:
	if f.get("effect","")!="sha" or f.get("delay_resolution",false):return
	var a:=int(f.source)
	if not _present(sim,a):return
	var p:Dictionary=sim._players[a]
	f.sp4_luan_no_reply=p.get("sp4_luan_sources",[]).duplicate()
	if sim._active==a and sim._phase=="play" and int(p.get("sp4_first_attack",-1))!=F.epoch(sim):
		if not f.sp4_luan_no_reply.is_empty():f.sp4_luan_first=f.sp4_luan_no_reply.duplicate()
		p.sp4_first_attack=F.epoch(sim)

static func finish_targets(f:Dictionary)->void:
	if not f.has("sp4_luan_first") or not f.has("sha_targets"):return
	f.sha_targets=f.sha_targets.filter(func(t:int)->bool:return t in f.sp4_luan_first)
	if f.has("used") and f.used.has("targets"):f.used.targets=f.sha_targets.duplicate()
	if not f.sha_targets.is_empty() and f.target not in f.sha_targets:
		f.target=f.sha_targets[0]
		if f.has("used"):f.used.target=f.target

static func _reveal(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var candidates:Array=[]
	var different:Array=[]
	var all:Array=[]
	var own_id:=int(f.votes.get(str(a),-1))
	if own_id<0 or own_id not in sim._players[a].hand:
		F.close(sim)
		return
	var own_red:=F.C.is_red(Wu.suit(sim,a,own_id))
	for t:int in f.voters:
		var id:=int(f.votes.get(str(t),-1))
		if id<0 or not sim._present(t) or id not in sim._players[t].hand:continue
		all.append({"actor":t,"shown":sim._public_card(id)})
		if t==a:continue
		if own_red==F.C.is_red(Wu.suit(sim,t,id)):candidates.append({"seat":t,"card":id})
		else:different.append(t)
	sim._emit("skill_reveal",{"actor":a,"skill":LUAN,"reveals":all})
	f.candidates=candidates
	f.different=different
	f.picked=[]
	f.step="claim"

static func _claim(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var ids:Array=[]
	var froms:Array=[]
	for rec:Dictionary in f.candidates:
		var who:=int(rec.seat)
		var id:=int(rec.card)
		if id in f.picked and sim._present(who) and id in sim._players[who].hand:
			ids.append(id)
			froms.append(who)
	F.close(sim)
	if not ids.is_empty():
		sim._native_move_begin()
		for i in ids.size():sim._take(int(froms[i]),int(ids[i]),true)
		sim._gain_hand_many(a,ids,LUAN)
		sim._native_move_end()
		sim._native_sp4_after_gain(a,ids.size())
		sim._emit("gain",{"actor":a,"skill":LUAN,"amount":ids.size(),"shown_cards":ids.map(func(id:int)->Dictionary:return sim._public_card(id))})
	for t:int in f.different:
		if not sim._present(t):continue
		var marks:Array=sim._players[t].get("sp4_luan_sources",[])
		if a not in marks:marks.append(a)
		sim._players[t].sp4_luan_sources=marks
		sim._emit("skill_mark",{"actor":a,"target":t,"skill":LUAN})

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var owner:=a
	var opts:Array[Dictionary]=[]
	var hint:=""
	match String(f.step):
		"record":
			for t:int in _unmarked(sim,a):opts.append(F.peer_option(sim,f,"sp4_wei_record",t))
			hint="威命：记录一名其他角色"
		"xue_damage":
			F.close(sim)
			if _present(sim,a) and _present(sim,int(f.peer)):F.damage(sim,a,int(f.peer),XUE3)
			return
		"xue_discard":
			owner=int(f.peer)
			if not _present(sim,owner) or int(f.left)<=0:
				F.close(sim)
				return
			for id:int in F.payables(sim,owner):opts.append(F.card_option(sim,f,"sp4_xue_pay",id))
			hint="血途：选择自己弃置的牌"
		"ballot":
			if int(f.cursor)>=f.voters.size():
				_reveal(sim,f)
				return
			owner=int(f.voters[int(f.cursor)])
			if not _present(sim,owner) or sim._players[owner].hand.is_empty():
				f.cursor+=1
				return
			for id:int in sim._players[owner].hand:opts.append(F.card_option(sim,f,"sp4_luan_vote",id))
			hint="乱群：秘密选定一张，所有人选定后同时亮出"
		"claim":
			if f.candidates.is_empty():
				_claim(sim,f)
				return
			for rec:Dictionary in f.candidates:
				if f.picked.size()>=4 and rec.card not in f.picked:continue
				var op:=F.card_option(sim,f,"sp4_luan_take",int(rec.card))
				op.target=int(rec.seat)
				op.selected=rec.card in f.picked
				opts.append(op)
			opts.append(F.choice(sim,f,"sp4_luan_done","确定获得 %d 张"%f.picked.size()))
			hint="乱群：获得至多四张其他角色亮出的同色牌"
	F.ask(sim,f,owner,opts,false,ASK,hint)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	match String(op.action):
		"sp4_wei_record":
			var marks:Array=sim._players[a].get("sp4_mission_seats",[])
			marks.append(int(op.target))
			sim._players[a].sp4_mission_seats=marks
			F.close(sim)
			L.skill(sim,a,WEI)
			sim._emit("skill_mark",{"actor":a,"target":op.target,"skill":WEI})
		"sp4_xue_pay":
			f.left=int(f.left)-1
			sim._discard_held(a,int(op.card),XUE3)
		"sp4_luan_vote":
			f.votes[str(a)]=int(op.card)
			f.cursor+=1
		"sp4_luan_take":
			var id:=int(op.card)
			if id in f.picked:f.picked.erase(id)
			else:f.picked.append(id)
		"sp4_luan_done":_claim(sim,f)
