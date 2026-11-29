extends RefCounted
## 吴景。保留印刷实体；“流兵”的方块属于本次用牌，不改写数据表、手牌或之后的使用。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const FRAME := "b5_zhi_pursuit"
const ASK := "pc_native_zhi5_pursuit_choice"
const HE := "zhi_heji"
const LIU := "zhi_liubing"

static func first_material_sha(sim,a:int,ids:Array)->bool:
	return a>=0 and not ids.is_empty() and sim._phase=="play" and sim._active==a and sim._has_skill(a,LIU) and sim._players[a].get("b8_liu_epoch",-1)!=F.epoch(sim)

static func stamp_sha(sim,a:int,c:Dictionary,e:Dictionary,ids:Array,faces:Array)->void:
	# The temporary announcement dictionary is erased *before* target specification. Freeze the original
	# card identity and actual rank here so Yuyan, LiuBing etc never consult missing/stale presentation data.
	if not e.get("virtual",true) and faces.size()==1 and faces[0].type=="sha":c.b7_literal_sha_rank=int(faces[0].rank)
	c.b8_red_sha=not faces.is_empty() and faces.all(func(face:Dictionary)->bool:return F.C.is_red(String(face.suit)))
	if sim._active==a and sim._phase=="play":c.b8_issuer_play=true
	if not first_material_sha(sim,a,ids):return
	sim._players[a].b8_liu_epoch=F.epoch(sim)
	c.b8_liu_diamond=true;c.b8_red_sha=true;c.black=false
	c.hero_red_sha=true;c.v5_heart_sha=false
	if sim._native_force_red_range(a):c.v4_red_no_dodge=true
	if c.has("b4_ganjue_suit"):c.b4_ganjue_suit="diamond"
	e.effective_suit="diamond"
	if e.has("shown"):
		var copied:Dictionary=e.shown.duplicate()
		if copied.suit!="diamond":
			copied.printed_suit=copied.get("printed_suit",copied.suit)
			copied.suit="diamond"
		e.shown=copied

static func stamp_use(sim,c:Dictionary)->void:
	var a:=int(c.source)
	if a<0:return
	var p:Dictionary=sim._players[a]
	var pending:Dictionary=p.get("b8_he_pending",{})
	if pending.is_empty() or pending.effect!=c.effect or int(c.target)!=int(pending.target):return
	var ids:Array=c.get("materials",[int(c.get("material",-1))])
	if ids==pending.ids:
		c.b8_from_he=true
		p.erase("b8_he_pending")

static func observe(sim,e:Dictionary)->void:
	if sim._frames.is_empty():return
	var c:Dictionary=sim._frames.back()
	var a:=int(e.actor)
	if c.kind!="card" or c.source!=a or c.effect!=e.card:return
	if c.get("b8_liu_diamond",false):
		c.b5_use_suit="diamond"
		L.skill(sim,a,LIU)
	if not c.get("b8_from_he",false) or e.get("virtual",false) or e.get("shown",{}).get("type","")!=e.card:return
	var deck:Array=sim._deck.filter(func(id:int)->bool:return F.C.is_red(sim._cards[id].suit))
	if deck.is_empty():return
	var id:=int(deck[sim._rng.pick(deck.size())])
	sim._deck.erase(id);sim._gain_hand(a,id,HE);sim._native_sp4_after_gain(a)
	sim._emit("gain",{"actor":a,"skill":HE,"amount":1})

static func finished(sim,c:Dictionary)->void:
	if c.effect not in ["sha","juedou"] or c.get("delay_resolution",false):return
	var s:=int(c.source)
	var sha:bool=c.effect=="sha"
	if sha and c.get("b8_issuer_play",false) and c.has("b7_literal_sha_rank") and c.get("black",false) and not c.get("b5_caused_damage",false):
		for a:int in L.seats(sim,sim._active):
			if a==s or not sim._has_skill(a,LIU):continue
			var ids:Array=c.get("materials",[]).filter(func(i:int)->bool:return i in sim._discard)
			if not ids.is_empty():L.skill(sim,a,LIU);D.gain(sim,a,ids,LIU,true)
	if c.has("b73_all_canceled") or (sha and not c.get("b8_red_sha",false)):return
	var targets:Array=sim._native_declared_targets(c)
	if targets.size()!=1:return
	var t:=int(targets[0])
	if s==t or not sim._present(t):return
	var owners:=L.seats(sim,sim._active).filter(func(n:int)->bool:return n!=t and sim._has_skill(n,HE))
	if not owners.is_empty():F.start(sim,FRAME,s,HE,"next",{"target":t,"owners":owners,"cursor":0})

static func _ids(o:Dictionary)->Array:
	return o.get("materials",[int(o.card)] if int(o.card)>=0 else [])

static func options(sim,a:int,t:int)->Array[Dictionary]:
	var opts:Array[Dictionary]=[]
	if not sim._present(t) or sim._native_no_more_uses(a):return opts
	var hand:Array=sim._players[a].hand
	if hand.is_empty():return opts
	if sim._native_sp_raid_target_ok(a,t):
		for r:Dictionary in sim._native_sp_timed_sha_options(a,t):
			var ids:=_ids(r)
			if ids.is_empty() or not ids.all(func(i:int)->bool:return i in hand):continue
			var o:Dictionary=r.duplicate();o.route=r;o.action="b8_he_sha";o.label="合击：对原目标使用杀"
			opts.append(o)
	# The normal hand-card provider knows authorized Duel transformations. Use its actual form and
	# real material; exclude borrowed, equipment and target-altering special options.
	if sim._native_target_allowed(a,t,"juedou"):
		for r:Dictionary in sim._play_options(a):
			if r.action!="use" or r.effective!="juedou" or int(r.target)!=t or r.get("targets",[t])!=[t]:continue
			var ids:=_ids(r)
			if ids.size()!=1 or int(ids[0]) not in hand:continue
			var o:Dictionary=r.duplicate();o.route=r;o.action="b8_he_duel";o.label="合击：对原目标使用决斗"
			opts.append(o)
	return opts

static func step(sim,f:Dictionary)->void:
	var t:=int(f.target)
	while sim._present(t) and int(f.cursor)<f.owners.size():
		var a:=int(f.owners[f.cursor]);f.cursor+=1
		if not sim._present(a) or not sim._has_skill(a,HE):continue
		var opts:=options(sim,a,t)
		if opts.is_empty():continue
		F.ask(sim,f,a,opts,true,ASK,"合击：可以用合法手牌继续对同一目标使用杀或决斗")
		return
	F.close(sim)

static func apply(sim,who:int,o:Dictionary,f:Dictionary)->void:
	if o.action=="pass":return # continue scanning the remaining owners, not just the local seat
	var t:=int(f.target)
	var r:Dictionary=o.route
	var ids:=_ids(r)
	if not sim._present(t) or not ids.all(func(i:int)->bool:return i in sim._players[who].hand):return
	L.skill(sim,who,HE)
	sim._players[who].b8_he_pending={"ids":ids.duplicate(),"target":t,"effect":"sha" if o.action=="b8_he_sha" else "juedou"}
	if o.action=="b8_he_sha":sim._native_sp_timed_sha(who,t,r)
	else:sim._play_card(who,t,int(r.card),"juedou",String(r.skill),-1,false,[t])
	sim._players[who].erase("b8_he_pending")
