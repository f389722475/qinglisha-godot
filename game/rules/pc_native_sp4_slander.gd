extends RefCounted
## 清河公主。globleText.wubiaoji2：每名角色每回合仅其第一张使用牌、结算结束才检查同名诬。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const V := preload("res://rules/pc_native_batch04_cast.gd")
const HP := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b4_slander"
const ASK := "pc_native_sp4_slander_ask"
const PLAY := "pc_native_sp4_slander_play"
const ZEN := "sp4_zengou"
const FEI := "sp4_feili"

static func options(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,ZEN) or p.get("b4_zen_used",-1)==F.epoch(sim):return
	for t:int in L.seats(sim,a):
		if t in p.get("b4_fei_ban",[]):continue
		var o:Dictionary=sim._opt(PLAY,-1,t,ZEN,ZEN)
		o.label="谮构：观看"+String(sim._hero_profile(sim._players[t].hero).name)+"的手牌";opts.append(o)

static func play(sim,a:int,o:Dictionary)->void:
	var t:=int(o.target)
	var held:Array=sim._players[t].hand.duplicate()
	var own:Array=sim._players[a].hand.duplicate()
	var common:Array=[]
	var absent:Array=V.names(sim,"basic")
	for id:int in held:
		var k:=String(sim._cards[id].type)
		absent.erase(k)
		if k not in common and own.any(func(x:int)->bool:return sim._cards[x].type==k):common.append(k)
	L.skill(sim,a,ZEN);sim._players[a].b4_zen_used=F.epoch(sim)
	F.start(sim,FRAME,a,ZEN,"plan",{"peer":t,"looked":held,"common":common,"absent":absent,"cast":[],"queue":[a,t] if a!=t else [a]})

static func observe(sim,kind:String,e:Dictionary)->void:
	if not F.is_use(kind,e):return
	var a:=int(e.get("actor",-1))
	if a<0 or a>=sim._seat_count:return
	var p:Dictionary=sim._players[a]
	if p.get("b4_first_use_turn",-1)==sim._turn:return
	p.b4_first_use_turn=sim._turn
	if p.get("b4_wu",[]).is_empty():return
	if kind=="use" and not sim._frames.is_empty() and sim._frames.back().kind=="card":
		sim._frames.back().b4_first_wu_owner=a
	else:queue(sim,a,String(e.card))

static func queue(sim,a:int,k:String)->void:
	var jobs:Array=sim._v5_state.get("b4_wu_jobs",[])
	jobs.append({"a":a,"k":k});sim._v5_state.b4_wu_jobs=jobs

static func finished(sim,f:Dictionary)->void:
	if f.has("b4_first_wu_owner"):queue(sim,int(f.b4_first_wu_owner),String(f.effect))

static func flush(sim)->bool:
	var jobs:Array=sim._v5_state.get("b4_wu_jobs",[])
	while not jobs.is_empty():
		var job:Dictionary=jobs.pop_front()
		var a:=int(job.a)
		var marks:Array=sim._players[a].get("b4_wu",[])
		if not sim._present(a) or job.k not in marks:continue
		marks.erase(job.k);sim._emit("skill_mark",{"actor":a,"skill":ZEN,"removed":job.k});HP.lose_hp(sim,a,1,ZEN);return true
	return false

static func exempt(sim,a:int,id:int)->bool:
	return id in sim._players[a].get("b4_zen_sha",[])

static func left(sim,a:int,id:int)->void:
	if sim._players[a].has("b4_zen_sha"):sim._players[a].b4_zen_sha.erase(id)

static func end_phase(sim,a:int)->void:
	sim._players[a].erase("b4_zen_sha")

static func swap(sim,t:int,common:Array)->void:
	var outgoing:Array=sim._players[t].hand.filter(func(id:int)->bool:return String(sim._cards[id].type) in common)
	if outgoing.is_empty():return
	# 先从牌堆中保留等量实体杀。库存不足不复制牌、不扣掉未能替换的手牌。
	var incoming:Array=[]
	for id:int in sim._deck:
		if sim._cards[id].type=="sha":incoming.append(id)
		if incoming.size()==outgoing.size():break
	if incoming.is_empty():return
	var p:Dictionary=sim._players[t]
	sim._native_move_begin()
	for i in incoming.size():
		var old:=int(outgoing[i])
		var fresh:=int(incoming[i])
		sim._deck.erase(fresh);sim._ordering.append(fresh)
		sim._take(t,old,true);sim._deck.append(old)
	var tags:Array=p.get("b4_zen_sha",[])
	tags.append_array(incoming);p.b4_zen_sha=tags
	D.gain(sim,t,incoming,ZEN);sim._native_move_end()
	sim._emit("hand_exchange",{"actor":t,"skill":ZEN,"amount":incoming.size()})

static func prevent(sim,f:Dictionary,n:int)->bool:
	var a:=int(f.target)
	var t:=int(f.source)
	if f.get("b4_fei_offered",false) or not sim._has_skill(a,ZEN) or not sim._has_skill(a,FEI):return false
	if F.payables(sim,a).size()<2 and (t<0 or sim._players[t].get("b4_wu",[]).is_empty()):return false
	f.b4_fei_offered=true;f.amount=n;f.step="b69_commit_hp"
	F.start(sim,FRAME,a,FEI,"prevent",{"peer":t,"ref":int(f.id),"paid":[]});return true

static func block(sim,a:int,f:Dictionary)->void:
	var ref:=int(f.ref);F.close(sim)
	for p:Dictionary in sim._frames:
		if p.id==ref:p.step="b4_feili_prevented";break
	L.skill(sim,a,FEI)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):F.close(sim);return
	var t:=int(f.peer)
	var opts:Array[Dictionary]=[]
	var opt:=false
	var hint:=""
	match String(f.step):
		"plan":
			if not sim._present(t):F.close(sim);return
			opts.append(F.choice(sim,f,"slander_use","视为使用两张未拥有牌名的基本牌"))
			opts.append(F.choice(sim,f,"slander_swap","双方依次将共有牌名的牌替换为杀"))
			hint="谮构：你看到的手牌："+D.info(sim,f.looked)
		"cast":
			if f.cast.size()<2:
				for k:String in f.absent:
					if k not in f.cast:opts.append_array(V.options(sim,a,ZEN,k,[],true))
			if opts.is_empty():f.step="mark";return
			hint="谮构：选择下一张视为使用的基本牌"
		"exchange":
			if f.queue.is_empty():f.step="mark";return
			var peer:=int(f.queue.pop_front())
			if sim._present(peer):swap(sim,peer,f.common)
			return
		"mark":
			if not sim._present(t):F.close(sim);return
			for k:String in V.names(sim,"basic"):
				if k in sim._players[t].get("b4_wu",[]):continue
				var o:=F.choice(sim,f,"slander_mark",F.C.card_name(k));o.card_key=k;o.id+=":"+k;opts.append(o)
			hint="谮构：不能叠加已有牌名的诬"
		"prevent":
			opt=true;hint="诽离：支付代价防止伤害，或不发动"
			if t>=0 and not sim._players[t].get("b4_wu",[]).is_empty():opts.append(F.choice(sim,f,"slander_clear","移除伤害来源所有诬并摸两张牌"))
			if F.payables(sim,a).size()>=2:opts.append(F.choice(sim,f,"slander_cost","弃置两张牌"))
		"price":
			opt=true;hint="诽离：选择两张牌，集齐后才支付"
			for id:int in F.payables(sim,a):
				if id not in f.paid:opts.append(F.card_option(sim,f,"slander_pay",id))
	F.ask(sim,f,a,opts,opt,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var t:=int(f.peer)
	if o.action=="pass":F.close(sim);return
	match String(o.action):
		"slander_use":f.step="cast"
		"slander_swap":f.step="exchange"
		"b4_cast":
			f.cast.append(String(o.effective));V.cast(sim,a,ZEN,o,[],true)
		"slander_mark":
			var marks:Array=sim._players[t].get("b4_wu",[])
			if o.card_key not in marks:marks.append(o.card_key)
			sim._players[t].b4_wu=marks;sim._emit("skill_mark",{"actor":a,"target":t,"skill":ZEN,"mark":o.card_key});F.close(sim)
		"slander_clear":
			block(sim,a,f);sim._players[t].erase("b4_wu")
			var bans:Array=sim._players[a].get("b4_fei_ban",[])
			if t not in bans:bans.append(t)
			sim._players[a].b4_fei_ban=bans;sim._draw(a,2,[],FEI)
		"slander_cost":f.step="price"
		"slander_pay":
			f.paid.append(int(o.card))
			if f.paid.size()==2:
				var ids:Array=f.paid.duplicate()
				if not ids.all(func(id:int)->bool:return id in F.payables(sim,a)):F.close(sim);return
				block(sim,a,f);sim._native_move_begin()
				for id:int in ids:sim._discard_held(a,id,FEI)
				sim._native_move_end()
