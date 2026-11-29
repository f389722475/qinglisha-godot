extends RefCounted
## A single six-card public 仁 zone, shared with 神华佗. Overflow is not a withdrawal.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_divine_diplomacy_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const R := preload("res://rules/pc_native_zhi_reserves.gd")
const X := preload("res://rules/pc_native_yj5_admonition.gd")
const FRAME := "b5_zhi_benevolence"
const ASK := "pc_native_zhi5_ren_choice"
const PLAY := "pc_native_zhi5_ren_play"
const YUAN := "zhi_yuanqing"
const SHU := "zhi_shuchen"
const JI := "zhi_jishi"
const LIAO := "zhi_liaoyi"
const BING := "zhi_binglun"
const GE := "zhi_gebo"
const SONG := "zhi_songshu"

static func park(sim, a: int, key: String, ids: Array, from_discard: bool) -> void:
	var src: Array = sim._discard if from_discard else sim._ordering
	var pile := D.repository(sim)
	var moved: Array[int] = []
	var spilled: Array[int] = []
	for id: int in ids:
		if id not in src:continue
		src.erase(id)
		pile.append(id)
		moved.append(id)
		if pile.size() > D.REPOSITORY_LIMIT:spilled.append(int(pile.pop_front()))
	sim._v5_state.b41_renku = pile
	for id: int in spilled:sim._to_discard(id,"",false)
	if not moved.is_empty():sim._emit("skill_mark",{"actor":a,"skill":key,"mark":"仁","amount":pile.size(),"shown_cards":Deck.faces(sim,moved),"overflow":spilled})

static func departed(sim) -> void:
	for a: int in L.seats(sim,sim._active):
		if sim._has_skill(a,JI):
			L.skill(sim,a,JI)
			sim._draw(a,1,[],JI)

static func withdraw(sim, owner:int, recipient:int, key:String, ids:Array) -> int:
	var pile := D.repository(sim)
	var moved:Array[int]=[]
	for id:int in ids:
		if id not in pile:continue
		pile.erase(id)
		moved.append(id)
	if moved.is_empty():return 0
	if recipient>=0:
		sim._gain_hand_many(recipient,moved,key)
		sim._native_sp4_after_gain(recipient,moved.size())
	else:
		for id:int in moved:sim._to_discard(id,"",false)
	sim._emit("skill_mark",{"actor":owner,"target":recipient,"skill":key,"mark":"仁","amount":pile.size(),"shown_cards":Deck.faces(sim,moved)})
	departed(sim)
	return moved.size()

static func _jishi(sim,a:int,ids:Array) -> void:
	if not sim._has_skill(a,JI) or not ids.any(func(id:int)->bool:return id in sim._discard):return
	L.skill(sim,a,JI)
	park(sim,a,JI,ids,true)

static func finished(sim,f:Dictionary) -> void:
	var a:=int(f.source)
	if a<0 or not sim._present(a) or f.get("delay_resolution",false):return
	if not f.get("b5_caused_damage",false):_jishi(sim,a,f.get("materials",[int(f.material)]))
	R.finished(sim,a)

static func observe(sim,kind:String,e:Dictionary) -> void:
	if not F.is_use(kind,e):return
	var a:=int(e.actor)
	if not sim._has_skill(a,JI) and not sim._has_skill(a,R.MI):return
	if kind=="use" and not sim._frames.is_empty():
		var c:Dictionary=sim._frames.back()
		if c.kind=="card" and c.source==a and c.effect==e.card:return
	var jobs:Array=sim._v5_state.get("b5_ren_responses",[])
	jobs.append({"owner":a,"ids":X._ids(e)})
	sim._v5_state.b5_ren_responses=jobs

static func flush(sim) -> bool:
	var jobs:Array=sim._v5_state.get("b5_ren_responses",[])
	for j:Dictionary in jobs:
		if j.ids.any(func(id:int)->bool:return id in sim._ordering):continue
		jobs.erase(j)
		if sim._present(int(j.owner)):
			_jishi(sim,int(j.owner),j.ids)
			R.finished(sim,int(j.owner))
		return true
	return false

static func healed(sim,e:Dictionary) -> void:
	if int(e.amount)<=0:return
	for a:int in L.seats(sim,int(e.target)):
		if sim._has_skill(a,GE):
			L.skill(sim,a,GE)
			park(sim,a,GE,Deck.lift(sim,1),false)

static func play_end(sim,a:int) -> bool:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,YUAN) or p.get("b5_yuan_epoch",-1)==F.epoch(sim):return false
	p.b5_yuan_epoch=F.epoch(sim)
	var ids:Array[int]=[]
	for cat:int in R.categories(sim,a):
		var pool:Array=sim._discard.filter(func(id:int)->bool:return F.Cat.category(String(sim._cards[id].type))==cat)
		if not pool.is_empty():ids.append(int(pool[sim._rng.pick(pool.size())]))
	if ids.is_empty():return false
	L.skill(sim,a,YUAN)
	park(sim,a,YUAN,ids,true)
	return true

static func dying(sim,f:Dictionary,t:int) -> bool:
	if f.get("b5_shu_entered",false):return false
	f.b5_shu_entered=true
	if int(sim._players[t].hp)>0 or D.repository(sim).size()<4:return false
	# This owner takes the entire pile. Refilling it during rescue is not a new dying entry.
	for a:int in L.seats(sim,int(f.get("origin",t))):
		if not sim._has_skill(a,SHU):continue
		L.skill(sim,a,SHU)
		withdraw(sim,a,a,SHU,D.repository(sim).duplicate())
		sim._heal(a,t,SHU)
		return true
	return false

static func turn_open(sim,t:int) -> bool:
	if sim._v5_state.get("b5_liao_settled",-1)==sim._turn:return false
	if not sim._present(t) or sim._players[t].get("hero_face_down",false):
		sim._v5_state.b5_liao_settled=sim._turn
		return false
	var diff:=int(sim._players[t].hand.size())-int(sim._players[t].hp)
	var n:=mini(4,absi(diff))
	if n==0 or (diff<0 and D.repository(sim).size()<n) or (diff>0 and G.transferable(sim,t).size()<n):
		sim._v5_state.b5_liao_settled=sim._turn
		return false
	for a:int in L.seats(sim,t,false):
		var p:Dictionary=sim._players[a]
		if p.get("b5_liao_turn",-1)==sim._turn or not sim._has_skill(a,LIAO):continue
		# start_turn subsequently replaces _hero_turn; the same physical turn must not offer again.
		p.b5_liao_turn=sim._turn
		F.start(sim,FRAME,a,LIAO,"offer",{"target":t,"deposit":diff>0,"n":n,"picked":[]})
		return true
	sim._v5_state.b5_liao_settled=sim._turn
	return false

static func draw_start(sim,t:int) -> bool:
	if sim._hero_turn.get("v4_draw_done",false) or sim._hero_turn.get("b5_song_settled",-1)==F.epoch(sim):return false
	if D.repository(sim).is_empty():
		sim._hero_turn.b5_song_settled=F.epoch(sim)
		return false
	for a:int in L.seats(sim,t,false):
		var stamp:="b5_song_"+str(a)
		var hp:=int(sim._players[a].hp)
		if hp<=0 or hp>=int(sim._players[t].hp) or not sim._has_skill(a,SONG) or sim._hero_turn.get(stamp,-1)==F.epoch(sim):continue
		sim._hero_turn[stamp]=F.epoch(sim)
		F.start(sim,FRAME,a,SONG,"offer",{"target":t,"deposit":false,"n":mini(mini(5,hp),D.repository(sim).size()),"picked":[]})
		return true
	sim._hero_turn.b5_song_settled=F.epoch(sim)
	return false

static func barred(sim,a:int,t:int) -> bool:
	return a>=0 and t>=0 and a!=t and sim._players[a].get("b5_song_turn",-1)==sim._turn

static func end_turn(sim,a:int) -> bool:
	var p:Dictionary=sim._players[a]
	var owners:Array=p.get("b5_bing_heals",[])
	if owners.is_empty():return false
	var origin:=int(owners.pop_front())
	if sim._present(a):sim._heal(origin,a,BING)
	return true

static func append_play(sim,a:int,opts:Array[Dictionary]) -> void:
	if sim._has_skill(a,BING) and not D.repository(sim).is_empty() and sim._players[a].get("b5_bing_epoch",-1)!=F.epoch(sim):
		opts.append(F.root(sim,PLAY,BING,"病论：弃置一张仁，让一名角色选择摸牌或回合结束后回复"))

static func project(sim,a:int,out:Dictionary) -> void:
	var p:Dictionary=sim._players[a]
	if not p.get("b5_bing_heals",[]).is_empty():out.binglun_delayed=p.b5_bing_heals.size()
	if p.get("b5_song_turn",-1)==sim._turn:out.songshu_self_only=true

static func step(sim,f:Dictionary) -> void:
	var a:=int(f.source)
	var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"offer":
			opts.append(F.choice(sim,f,"b5_ren_accept","发动"+("疗疫" if f.effect==LIAO else "颂蜀")))
			F.ask(sim,f,a,opts,true,ASK,"是否使该角色与仁区交换牌？")
		"pick":
			var pool:Array=G.transferable(sim,t) if f.deposit else D.repository(sim)
			for id:int in pool:
				if id not in f.picked:opts.append(F.card_option(sim,f,"b5_ren_pick",id))
			F.ask(sim,f,t,opts,false,ASK,"选择%d张%s（已选%d）"%[int(f.n),"自己的牌置入仁区" if f.deposit else "仁牌获得",f.picked.size()])
		"bing_card":
			for id:int in D.repository(sim):opts.append(F.card_option(sim,f,"b5_bing_card",id))
			F.ask(sim,f,a,opts,true,ASK,"病论：选择弃置的仁牌")
		"bing_peer":
			for seat:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"b5_bing_peer",seat))
			F.ask(sim,f,a,opts,true,ASK,"病论：选择受益者")
		"bing_effect":
			opts.append(F.choice(sim,f,"b5_bing_draw","立即摸一张"))
			opts.append(F.choice(sim,f,"b5_bing_heal","你的回合结束后回复一点体力"))
			F.ask(sim,f,t,opts,false,ASK,"病论：选择效果")

static func apply(sim,who:int,op:Dictionary,f:Dictionary) -> void:
	var a:=int(f.source)
	var t:=int(f.target)
	var key:=String(f.effect)
	match String(op.action):
		"pass":F.close(sim)
		"b5_ren_accept":
			L.skill(sim,a,key)
			if key==SONG:
				sim._hero_turn.v4_draw_done=true
				sim._players[t].b5_song_turn=sim._turn
			f.step="pick"
		"b5_ren_pick":
			f.picked.append(int(op.card))
			if f.picked.size()<int(f.n):return
			F.close(sim)
			if not f.deposit:
				withdraw(sim,a,t,key,f.picked)
			else:
				var lion:=false
				var moved:Array[int]=[]
				sim._native_move_begin()
				for id:int in f.picked:
					if id not in G.transferable(sim,t):continue
					if sim._take(t,id,true):lion=true
					if id not in sim._removed:
						sim._ordering.append(id)
						moved.append(id)
				park(sim,a,key,moved,false)
				sim._native_move_end()
				if lion and sim._present(t):sim._heal(t,t,"baiyin")
		"b5_bing_card":
			f.payment=int(op.card)
			f.step="bing_peer"
		"b5_bing_peer":
			var peer:=int(op.target)
			if int(f.payment) not in D.repository(sim):
				F.close(sim)
				return
			sim._players[a].b5_bing_epoch=F.epoch(sim)
			f.target=peer
			f.step="bing_effect"
			L.skill(sim,a,BING)
			withdraw(sim,a,-1,BING,[int(f.payment)])
		"b5_bing_draw","b5_bing_heal":
			F.close(sim)
			if op.action=="b5_bing_draw":
				sim._draw(who,1,[],BING)
			else:
				var pending:Array=sim._players[who].get("b5_bing_heals",[])
				pending.append(a)
				sim._players[who].b5_bing_heals=pending
