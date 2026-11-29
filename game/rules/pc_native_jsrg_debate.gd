extends RefCounted
## 江山如故议事：各席只拿到自己的暗选请求，所有意见锁定后同时亮牌。票数按牌算，结算对象按席算。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Life := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b4_jsrg_debate"
const ASK := "pc_native_sp4_debate_choice"
const PLAY := "pc_native_sp4_debate_play"
const CHAO := "jsrg_chaozheng"
const SHE := "jsrg_shelun"
const FA := "jsrg_fayi"
const SHAN := "jsrg_shanzheng"
const XIONG := "jsrg_xiongbao"
const LIE := "jsrg_liedu"

static func _others(sim,a:int,key:String)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:
		return sim._native_attack_contains(a,t,sim._distance(a,t)<=sim._attack_reach(a,sim._equipment(a,"weapon"))) if key==SHE else not sim._players[t].hand.is_empty())

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	for key:String in [SHE,SHAN]:
		if (sim._has_skill(a,key) and sim._hero_turn.get("sp4_debate_"+key,-1)!=F.epoch(sim)
				and (key!=SHE or not sim._players[a].hand.is_empty()) and not _others(sim,a,key).is_empty()):
			opts.append(F.root(sim,PLAY,key,"发动赦论" if key==SHE else "发动擅政"))

static func prepare(sim,a:int)->bool:
	if not sim._has_skill(a,CHAO) or sim._hero_turn.get("sp4_chao_epoch",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_chao_epoch=F.epoch(sim)
	if _others(sim,a,CHAO).is_empty():return false
	F.start(sim,FRAME,a,CHAO,"chao_offer")
	return true

static func open(sim,a:int,s:String)->void:
	F.start(sim,FRAME,a,s,"select",{"picked":[]})

static func _begin(sim,f:Dictionary,eligible:Array)->void:
	var voters:Array=[]
	for t:int in eligible:
		if sim._present(t) and not sim._players[t].hand.is_empty() and t not in voters:voters.append(t)
	f.voters=voters
	f.cursor=0
	f.ballots={}
	f.expanded=[]
	f.boosters=voters.filter(func(t:int)->bool:return sim._has_skill(t,XIONG) and sim._players[t].hand.size()>=2)
	f.step="boost"
	sim._emit("debate_begin",{"actor":f.source,"skill":f.effect,"voters":voters.duplicate()})

static func _finish_result(sim,f:Dictionary)->void:
	var reds:Array=[]
	var blacks:Array=[]
	var red_count:=0
	var black_count:=0
	var shown:Array=[]
	for t:int in f.voters:
		for id:int in f.ballots.get(str(t),[]):
			if not sim._present(t) or id not in sim._players[t].hand:continue
			var red:=C.is_red(Wu.suit(sim,t,id))
			if red:
				red_count+=1
				if t not in reds:reds.append(t)
			else:
				black_count+=1
				if t not in blacks:blacks.append(t)
			shown.append({"actor":t,"shown":sim._public_card(id),"opinion":"red" if red else "black"})
	f.red=reds
	f.black=blacks
	f.outcome="red" if red_count>black_count else ("black" if black_count>red_count else "tie")
	sim._emit("debate_result",{"actor":f.source,"skill":f.effect,"outcome":f.outcome,"opinions":shown})
	f.fayi=f.voters.filter(func(t:int)->bool:return sim._present(t) and sim._has_skill(t,FA) and ((t in reds and not blacks.is_empty()) or (t in blacks and not reds.is_empty())))
	match String(f.effect):
		CHAO:
			f.todo=reds.duplicate()
			f.unanimous=(red_count>0 and black_count==0) or (black_count>0 and red_count==0)
			f.step="chao_result"
		SHE:
			f.todo=f.picked.duplicate()
			f.step="she_result"
		SHAN:
			f.step="shan_prize"
			f.taken=0
		_:f.step="after"

static func _target_opts(sim,f:Dictionary,ids:Array,op:String)->Array[Dictionary]:
	var opts:Array[Dictionary]=[]
	for t:int in ids:
		if sim._present(t):opts.append(F.peer_option(sim,f,op,t))
	return opts

static func step(sim,f:Dictionary)->void:
	var owner:=int(f.source)
	var actor:=owner
	var optional:=false
	var opts:Array[Dictionary]=[]
	var tip:=""
	match String(f.step):
		"chao_offer":
			optional=true
			opts.append(F.choice(sim,f,"sp4_debate_chao","令所有其他有手牌的角色议事"))
		"select":
			for t:int in _others(sim,owner,f.effect):
				if f.effect==SHE and f.picked.size()>=2 and t not in f.picked:continue
				var o:=F.peer_option(sim,f,"sp4_debate_pick",t)
				o.selected=t in f.picked
				if o.selected:o.label="取消 "+o.label
				opts.append(o)
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"sp4_debate_begin","确定议事对象"))
			optional=true
		"boost":
			if not f.boosters.is_empty() and f.voters.size()+f.expanded.size()<8:
				actor=int(f.boosters[0])
				if not sim._present(actor) or sim._players[actor].hand.size()<2:
					f.boosters.pop_front()
					return
				opts.append(F.choice(sim,f,"sp4_debate_bonus","凶暴：多展示一张，其他角色随机展示"))
				opts.append(F.choice(sim,f,"sp4_debate_plain","照常议事"))
			else:
				f.step="vote"
				return
		"vote":
			if int(f.cursor)>=f.voters.size():
				_finish_result(sim,f)
				return
			actor=int(f.voters[int(f.cursor)])
			if not sim._present(actor) or sim._players[actor].hand.is_empty():
				f.cursor+=1
				return
			if not f.expanded.is_empty() and actor not in f.expanded:
				var hand:Array=sim._players[actor].hand
				f.ballots[str(actor)]=[int(hand[sim._rng.pick(hand.size())])]
				f.cursor+=1
				return
			for id:int in sim._players[actor].hand:
				if id not in f.ballots.get(str(actor),[]):opts.append(F.card_option(sim,f,"sp4_debate_vote",id))
			tip="秘密选择意见牌；所有人选定后同时亮出"
		"chao_result":
			while not f.todo.is_empty():
				var t:=int(f.todo.pop_front())
				if not sim._present(t):continue
				if f.outcome=="red":sim._heal(owner,t,CHAO)
				elif f.outcome=="black":Life.lose_hp(sim,t,1,CHAO)
				return
			f.step="after"
			if f.unanimous and sim._present(owner):sim._draw(owner,f.voters.size())
			return
		"she_result":
			if f.outcome=="tie" or f.todo.is_empty():
				f.step="after"
				return
			var t:=int(f.todo.pop_front())
			if not sim._present(t):return
			if f.outcome=="black":
				F.damage(sim,owner,t,SHE)
				return
			f.strip_seat=t
			f.left=2
			f.step="strip"
			return
		"strip":
			var t:=int(f.strip_seat)
			var zones:Array=sim._zone_choices(t,false,owner) if sim._present(t) and sim._present(owner) else []
			if int(f.left)<=0 or zones.is_empty():
				f.step="she_result"
				return
			for zone:Dictionary in zones:
				var o:=F.choice(sim,f,"sp4_debate_strip","一张暗手牌" if zone.action=="hidden" else C.card_name(zone.effective),int(zone.card),t)
				o.id+=":"+String(zone.action)
				o.zone=zone
				opts.append(o)
		"shan_prize":
			if not sim._present(owner) or f.outcome=="tie":
				f.step="after"
				return
			if f.outcome=="red":
				opts=_target_opts(sim,f,L.seats(sim,owner).filter(func(t:int)->bool:return t not in f.voters),"sp4_debate_hit")
			else:
				for t:int in f.voters:
					if not sim._present(t) or t==owner:continue
					for id:int in f.ballots.get(str(t),[]):
						if id in sim._players[t].hand:
							var o:=F.card_option(sim,f,"sp4_debate_take",id)
							o.target=t
							opts.append(o)
				opts.append(F.choice(sim,f,"sp4_debate_done","结束取牌"))
			if opts.is_empty():
				f.step="after"
				return
		"after":
			if f.fayi.is_empty():
				F.close(sim)
				return
			actor=int(f.fayi.pop_front())
			if not sim._present(actor):return
			f.punisher=actor
			f.punish=[]
			f.opponents=[]
			for t:int in f.voters:
				if t!=actor and ((actor in f.red and t in f.black) or (actor in f.black and t in f.red)):f.opponents.append(t)
			f.step="fayi"
			return
		"fayi":
			actor=int(f.punisher)
			if not sim._present(actor):
				f.step="after"
				return
			opts=_target_opts(sim,f,f.opponents.filter(func(t:int)->bool:return t not in f.punish),"sp4_debate_fayi")
			opts.append(F.choice(sim,f,"sp4_debate_punish","确定（%d人）"%f.punish.size()))
		"fayi_hit":
			if f.punish.is_empty():
				f.step="after"
				return
			var t:=int(f.punish.pop_front())
			F.damage(sim,int(f.punisher),t,FA)
			return
	F.ask(sim,f,actor,opts,optional,ASK,tip)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	var owner:=int(f.source)
	match String(op.action):
		"pass":F.close(sim)
		"sp4_debate_chao":
			L.skill(sim,owner,CHAO)
			_begin(sim,f,L.seats(sim,owner,false))
		"sp4_debate_pick":
			var t:=int(op.target)
			if t in f.picked:f.picked.erase(t)
			else:f.picked.append(t)
		"sp4_debate_begin":
			L.skill(sim,owner,String(f.effect))
			sim._hero_turn["sp4_debate_"+String(f.effect)]=F.epoch(sim)
			var seats:=L.seats(sim,owner)
			if f.effect==SHAN:seats=seats.filter(func(t:int)->bool:return t==owner or t in f.picked)
			else:seats=seats.filter(func(t:int)->bool:return t not in f.picked and sim._players[t].hand.size()<=sim._players[owner].hand.size())
			_begin(sim,f,seats)
		"sp4_debate_bonus","sp4_debate_plain":
			f.boosters.pop_front()
			if op.action=="sp4_debate_bonus":
				L.skill(sim,a,XIONG)
				f.expanded.append(a)
		"sp4_debate_vote":
			var ballots:Array=f.ballots.get(str(a),[])
			ballots.append(int(op.card))
			f.ballots[str(a)]=ballots
			if ballots.size()>=(2 if a in f.expanded else 1):f.cursor+=1
		"sp4_debate_strip":
			f.left-=1
			sim._remove_zone_card(int(op.target),op.zone,SHE,owner)
		"sp4_debate_hit":
			f.step="after"
			F.damage(sim,owner,int(op.target),SHAN)
		"sp4_debate_take":
			var t:=int(op.target)
			var id:=int(op.card)
			if id in sim._players[t].hand:
				sim._take(t,id,true)
				sim._gain_hand(owner,id,SHAN)
				sim._native_sp4_after_gain(owner)
				sim._emit("skill_taken",{"actor":owner,"target":t,"skill":SHAN,"shown":sim._public_card(id),"amount":1})
				f.taken+=1
			if int(f.taken)>=5:f.step="after"
		"sp4_debate_done":f.step="after"
		"sp4_debate_fayi":
			if f.punish.is_empty():L.skill(sim,a,FA)
			f.punish.append(int(op.target))
			if f.punish.size()>=2:f.step="fayi_hit"
		"sp4_debate_punish":f.step="fayi_hit"

static func stamp(sim,f:Dictionary,caster:int)->void:
	if caster<0 or not sim._present(caster) or not sim._has_skill(caster,LIE):return
	f.jsrg_liedu=L.seats(sim,caster,false).filter(func(t:int)->bool:
		return sim._visible_sex(t)==1 or sim._players[t].hand.size()>sim._players[caster].hand.size())

static func no_reply(f:Dictionary,seat:int)->bool:
	return seat in f.get("jsrg_liedu",[])
