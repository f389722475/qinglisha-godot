extends RefCounted
## PC 4.6.1.0 806: enters as Wei. Country 4 is the limited transformation, not an initial pick.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const X := preload("res://rules/pc_native_yj4_designations.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const Pin := preload("res://rules/pc_native_pindian.gd")
const Army := preload("res://content/pc_military_identity.gd")
const FRAME := "jsrg_sima_zhao"
const ASK := "pc_native_jsrg_sima_choice"
const PLAY := "pc_native_jsrg_sima_play"
const XIE := "jsrg_xiezheng"
const QIAN := "jsrg_qiantun"
const WEI := "jsrg_weisi"
const ZHAO := "jsrg_zhaoxiong"
const DANG := "jsrg_dangyi"
const SIEGE := "binglinchengxiax"
const PILE := "jsrg_weisi_sealed"
const COMMON := [12,21,33,39,50,59,63,65,67,69,73,74,79]
const LIMITED := [8,10,58,71,72,86,87,88,89,90]

static func policy(mode:int,section:=0)->Dictionary:
	# gs_specialSpell_spellConfigData + groupDefine: ask happy1v2 BEFORE arena (50/9).
	var limited:=mode in LIMITED or (mode==50 and section==9)
	return {"priority":not limited and mode not in COMMON,"sources":2 if limited else 1,
		"once":limited,"capture":2 if limited else 0,"spoils":1 if limited else 0}

static func room(sim)->Dictionary:
	var r:Dictionary=Army.MODES.get(sim._military_mode,{})
	return policy(int(r.get("source_mode",0)),int(r.get("source_section",0)))

static func wrong_faction(sim,a:int,key:String)->bool:
	return (key==QIAN and sim._effective_faction(a)!="魏") or (key==WEI and sim._effective_faction(a)!="群")

static func steadfast(key:String)->bool:return key in [ZHAO,DANG]

static func cue(sim,a:int,key:String,moment:int)->void:
	var e:={"actor":a,"skill":key,"native_sound_time":moment}
	# specialXuanSiMaZhaoList={806}; learning the skill alone does not unlock his full-screen cut-in.
	if key==ZHAO and sim._players[a].hero=="pc_hero_806":e.native_clip="smz_zhaoxiong"
	sim._emit("skill",e)

static func prepare(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if not X.has(sim,a,ZHAO) or p.get("m22_zhao",false) or p.get("m22_pre_offer",-1)==F.epoch(sim) or int(p.hp)>=int(p.max_hp):return false
	p.m22_pre_offer=F.epoch(sim)
	F.start(sim,FRAME,a,ZHAO,"transform")
	return true

static func project(p:Dictionary,state:Dictionary)->void:
	if p.get("m22_zhao",false):state.xiezheng_level=2;state.zhaoxiong_spent=true
	if p.has("m22_dang_used"):state.dangyi_uses=int(p.m22_dang_used)

static func siege_targets(sim,a:int,prioritize:bool)->Array:
	var legal:Array=F.L.seats(sim,a,false).filter(func(t:int)->bool:return sim._native_target_allowed(a,t,SIEGE,false) and not sim._native_blocked_target(t,SIEGE))
	if prioritize:
		var peers:=legal.filter(func(t:int)->bool:return sim._effective_faction(t)==sim._effective_faction(a))
		if not peers.is_empty():return peers
	return legal

static func providers(sim,a:int)->Array:
	return F.L.seats(sim,a).filter(func(t:int)->bool:return not sim._players[t].hand.is_empty())

static func end_phase(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	var room_rule:=room(sim)
	if not X.has(sim,a,XIE) or p.get("m22_end_offer",-1)==F.epoch(sim) or (room_rule.once and p.get("m22_xie_once",false)):return false
	p.m22_end_offer=F.epoch(sim)
	if providers(sim,a).is_empty() or siege_targets(sim,a,false).is_empty():return false
	F.start(sim,FRAME,a,XIE,"providers",{"picked":[],"policy":room_rule})
	return true

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if a!=sim._active or sim._phase!="play":return
	var p:Dictionary=sim._players[a]
	for key:String in [QIAN,WEI]:
		if not X.has(sim,a,key) or p.get("m22_"+key,-1)==F.epoch(sim):continue
		for t:int in F.L.seats(sim,a,false):
			# Native QianTun:147–164 and WeiSi:94–107 select the owner of a
			# reveal/seal, NOT a comparison participant or a Duel card target.
			if key==QIAN and sim._players[t].hand.is_empty():continue
			var op:Dictionary=sim._opt(PLAY,-1,t,key,key)
			op.label=("谦吞：" if key==QIAN else "威肆：")+String(sim._hero_profile(sim._players[t].hero).name)
			opts.append(op)

static func begin_play(sim,a:int,o:Dictionary)->void:
	var key:=String(o.skill)
	sim._players[a]["m22_"+key]=F.epoch(sim)
	cue(sim,a,key,1)
	F.start(sim,FRAME,a,key,"show" if key==QIAN else "seal",{"target":int(o.target),"picked":[]})

static func after_compare(sim,f:Dictionary,winner:int)->void:
	if f.effect!=QIAN:return
	var a:=int(f.source)
	var t:=int(f.target)
	if not X.live(sim,a):return
	var shown:Array=f.m22_shown
	var won:=winner==a
	cue(sim,a,QIAN,2 if won else 3)
	var elig:Array=sim._players[t].hand.filter(func(id:int)->bool:return (id in shown)==won) if X.live(sim,t) else []
	var cap:=int(room(sim).capture)
	# The native config explicitly says RANDOM on a cap, for both outcomes.
	if cap>0:
		var rest:=elig.duplicate()
		elig=[]
		while elig.size()<cap and not rest.is_empty():elig.append(rest.pop_at(sim._rng.pick(rest.size())))
	transfer(sim,t,a,elig,QIAN)
	D.reveal(sim,a,QIAN,sim._players[a].hand)

static func transfer(sim,t:int,a:int,ids:Array,key:String)->void:
	if not X.live(sim,t) or not X.live(sim,a):return
	var got:Array=[]
	sim._native_move_begin()
	for id:int in ids:
		if id not in sim._players[t].hand:continue
		sim._take(t,id,false);got.append(id)
	if not got.is_empty():
		sim._gain_hand_many(a,got,key)
		sim._emit("gain",{"actor":a,"source":t,"amount":got.size(),"skill":key})
	sim._native_move_end()
	if not got.is_empty():sim._native_sp4_after_gain(a,got.size())

static func seal(sim,t:int,ids:Array)->void:
	var held:=ids.filter(func(id:int)->bool:return id in sim._players[t].hand)
	if held.is_empty():return
	sim._native_move_begin()
	F.L._park(sim,t,PILE,held,t,WEI)
	sim._native_move_end()
	# Append across activations instead of overwriting another caster's stored hands.
	var by_turn:Dictionary=sim._players[t].get("m22_return",{})
	var k:=str(sim._turn)
	var due:Array=by_turn.get(k,[])
	due.append_array(held);by_turn[k]=due;sim._players[t].m22_return=by_turn

static func turn_end(sim)->void:
	for p:Dictionary in sim._players:
		if not p.has("m22_return"):continue
		var t:=int(p.id)
		var due_by_turn:Dictionary=p.m22_return
		for k:String in due_by_turn.keys():
			if int(k)>sim._turn:continue
			var due:Array=due_by_turn[k].filter(func(id:int)->bool:return id in F.L.pile(sim,t,PILE))
			due_by_turn.erase(k)
			if X.live(sim,t) and not due.is_empty():
				sim._native_move_begin()
				F.L._redeem(sim,t,PILE,due,t)
				sim._native_move_end()
				sim._native_sp4_after_gain(t,due.size())
		if due_by_turn.is_empty():p.erase("m22_return")

static func boost(sim,hit:Dictionary)->bool:
	var a:=int(hit.source)
	if not X.live(sim,a) or int(hit.get("amount",1))<1 or not sim._native_lord_eligible(a,DANG) or hit.get("m22_boost_offer",false):return false
	var p:Dictionary=sim._players[a]
	if p.get("m22_dang_turn",-1)==sim._turn or int(p.get("m22_dang_used",0))>=2:return false
	hit.m22_boost_offer=true;hit.step="damage_apply"
	F.start(sim,FRAME,a,DANG,"boost",{"ref":hit.id,"target":hit.target})
	return true

static func stamp_hit(sim,hit:Dictionary)->void:
	if sim._frames.is_empty():return
	var p:Dictionary=sim._frames.back()
	if p.kind=="damage" and hit.has("chain_from"):
		if p.has("m22_siege_ref"):hit.m22_siege_ref=p.m22_siege_ref
		return
	if p.kind!="card" or p.effect!=hit.effect or int(p.get("material",-1))!=int(hit.get("material",-1)):return
	if p.has("m22_siege_ref"):hit.m22_siege_ref=p.m22_siege_ref
	if p.has("m22_weisi") and int(hit.target)==int(p.m22_weisi) and int(hit.source)==int(p.source):
		hit.m22_duelist=p.source

static func committed(sim,hit:Dictionary)->void:
	if hit.has("m22_duelist"):hit.m22_real_duel=true
	if not hit.has("m22_siege_ref"):return
	for c:Dictionary in sim._frames:
		if c.id==hit.m22_siege_ref:c.m22_siege_hit=true;return

static func damaged(sim,hit:Dictionary)->void:
	if not hit.get("m22_real_duel",false) or hit.get("m22_duel_taken",false):return
	hit.m22_duel_taken=true
	var a:=int(hit.m22_duelist)
	var t:=int(hit.target)
	if not X.live(sim,a) or not X.live(sim,t) or sim._players[t].hand.is_empty():return
	cue(sim,a,WEI,2)
	var left:Array=sim._players[t].hand.duplicate()
	if int(room(sim).spoils)==1:left=[left[sim._rng.pick(left.size())]]
	transfer(sim,t,a,left,WEI)

static func finished(sim,c:Dictionary)->void:
	if c.has("m22_xie_owner") and not c.get("m22_siege_hit",false) and X.live(sim,int(c.m22_xie_owner)):
		F.L.CV.lose_hp(sim,int(c.m22_xie_owner),1,XIE)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	if not X.live(sim,a) or (t>=0 and not X.live(sim,t)):F.close(sim);return
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"transform":
			opts.append(F.choice(sim,f,"m22_transform","变更势力为群、获得荡异并升级挟征"))
			F.ask(sim,f,a,opts,true,ASK,"昭凶：是否发动限定技？")
		"boost":
			opts.append(F.choice(sim,f,"m22_boost","令此次伤害+1",-1,t))
			F.ask(sim,f,a,opts,true,ASK,"荡异：本回合限一次，每局限两次")
		"providers":
			var sources:=providers(sim,a)
			for peer:int in sources:
				if peer in f.picked:continue
				opts.append(F.peer_option(sim,f,"m22_provider",peer))
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"m22_stack","确定置牌角色"))
			F.ask(sim,f,a,opts,true,ASK,"挟征：选择至多%d名依次置随机手牌于牌堆顶的角色"%int(f.policy.sources))
		"siege":
			for peer:int in siege_targets(sim,a,bool(f.policy.priority) and not sim._players[a].get("m22_zhao",false)):
				opts.append(F.peer_option(sim,f,"m22_siege",peer))
			F.ask(sim,f,a,opts,false,ASK,"挟征：选择兵临城下的目标")
		"show","seal":
			var pool:Array=sim._players[t].hand
			f.picked=f.picked.filter(func(id:int)->bool:return id in pool)
			for id:int in pool:
				var o:=F.card_option(sim,f,"m22_mark",id)
				o.selected=id in f.picked;opts.append(o)
			if f.step=="seal" or (f.step=="show" and not f.picked.is_empty()):
				opts.append(F.choice(sim,f,"m22_accept","确定（%d张）"%f.picked.size()))
			var msg:="谦吞：至少展示一张，只能用展示牌拼点" if f.step=="show" else "威肆：可扣置任意张手牌直到本回合结束"
			F.ask(sim,f,t,opts,false,ASK,msg)

static func apply(sim,who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var id:=int(o.card)
	match String(o.action):
		"pass":F.close(sim)
		"m22_transform":
			F.close(sim)
			var p:Dictionary=sim._players[a]
			p.m22_zhao=true;p.b8_faction="群"
			var gained:Array=p.get("hero_gained",[])
			if DANG not in gained:gained.append(DANG)
			p.hero_gained=gained
			cue(sim,a,ZHAO,0)
			sim._emit("faction_changed",{"actor":a,"skill":ZHAO,"faction":"群"})
			sim._emit("skill_change",{"actor":a,"skill":DANG,"reason":ZHAO,"active":true})
		"m22_boost":
			var hit:=X._parent(sim,f)
			F.close(sim)
			if hit.is_empty() or not sim._native_lord_eligible(a,DANG):return
			sim._players[a].m22_dang_turn=sim._turn
			sim._players[a].m22_dang_used=int(sim._players[a].get("m22_dang_used",0))+1
			hit.amount=int(hit.get("amount",1))+1
			cue(sim,a,DANG,0)
		"m22_provider":
			var peer:=int(o.target)
			f.picked.append(peer)
			if f.picked.size()<int(f.policy.sources):return
			stack_providers(sim,f)
		"m22_stack":stack_providers(sim,f)
		"m22_siege":
			var target:=int(o.target)
			F.close(sim)
			sim._native_virtual_trick(a,SIEGE,[target],[],XIE,-1,0,a,{"m22_xie_owner":a})
		"m22_mark":
			if id in f.picked:f.picked.erase(id)
			else:f.picked.append(id)
		"m22_accept":
			var picked:Array=f.picked.duplicate()
			F.close(sim)
			if who!=t:return
			if f.step=="show" and not picked.is_empty():
				D.reveal(sim,t,QIAN,picked)
				if Pin._eligible(sim,a,t):Pin._start(sim,a,t,QIAN,"first",{"b53_invoker":a,"m22_shown":picked})
			elif f.step=="seal":
				seal(sim,t,picked)
				# Sealing the last card can itself activate Kongcheng. Keep the
				# sealed cards even if the ensuing virtual Duel is now illegal.
				if X.live(sim,a) and X.live(sim,t) and sim._native_target_allowed(a,t,"juedou",false) and not sim._native_blocked_target(t,"juedou"):
					sim._native_virtual_trick(a,"juedou",[t],[],WEI,-1,0,a,{"m22_weisi":t})

static func stack_providers(sim,f:Dictionary)->void:
	var a:=int(f.source)
	cue(sim,a,XIE,1)
	if f.policy.once:sim._players[a].m22_xie_once=true
	sim._native_move_begin()
	for s:int in f.picked:
		var hand:Array=sim._players[s].hand
		if hand.is_empty():continue
		var random_id:=int(hand[sim._rng.pick(hand.size())])
		sim._take(s,random_id,false);sim._deck.push_front(random_id)
		sim._emit("deck_stacked",{"actor":s,"skill":XIE,"amount":1})
	sim._native_move_end()
	f.step="siege"
