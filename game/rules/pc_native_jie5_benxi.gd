extends RefCounted
## 605 / 1133 JieBenXi_413, PC 4.6.1.0. The distance grant is phase-wide;
## the additional targets and the damage reward belong to exactly one card-use frame.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const X := preload("res://rules/pc_native_yj4_designations.gd")
const Council := preload("res://rules/pc_native_jie5_council.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const KEY := "jie5_benxi"
const FRAME := "jie5_benxi"
const ASK := "pc_native_jie5_benxi_choice"

# MediaPlayer.playSkillSound: native spellIndex 2 is silent, not SoundCfg time 2.
static func sound_time(index:int)->int:
	return 2 if index==4 else (index if index in [1,3] else -1)

static func cue(sim,a:int,index:int)->void:
	var time:=sound_time(index)
	if time>0:sim._emit("skill",{"actor":a,"skill":KEY,"native_spell_index":index,"native_sound_time":time})

static func payables(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return AE.payable(sim,a,id))

static func play_open(sim,a:int)->bool:
	if not X.has(sim,a,KEY) or sim._players[a].get("j21_offer",-1)==F.epoch(sim):return false
	sim._players[a].j21_offer=F.epoch(sim)
	if payables(sim,a).is_empty():return false
	F.start(sim,FRAME,a,KEY,"pay",{"picked":[]})
	return true

static func reduction(sim,a:int)->int:
	if a!=sim._active or sim._phase!="play":return 0
	var p:Dictionary=sim._players[a]
	return int(p.get("j21_paid",0)) if p.get("j21_phase",-1)==F.epoch(sim) else 0

static func observe(sim,kind:String,e:Dictionary)->void:
	if not F.is_use(kind,e):return
	var a:=int(e.get("actor",-1))
	if not X.live(sim,a) or reduction(sim,a)==0:return
	var p:Dictionary=sim._players[a]
	if not p.get("j21_next",false) or F.C.definition(String(e.card)).get("kind","") not in ["basic","trick"]:return
	p.j21_next=false
	# A response-only use (e.g. Shan/Nullification) consumes the grant but has no
	# free-standing targeting window. Never attach it to the enclosing attack/trick.
	if kind!="use":return
	for i in range(sim._frames.size()-1,-1,-1):
		var c:Dictionary=sim._frames[i]
		if c.kind=="card" and c.get("source")==a and c.get("effect")==e.card and not c.get("delay_resolution",false):
			c.j21_ben_owner=a;c.j21_ben_cost=int(p.j21_paid)
			return

static func candidates(sim,c:Dictionary)->Array:
	var a:=int(c.source)
	var existing:Array=sim._native_declared_targets(c)
	return F.L.seats(sim,a,false).filter(func(t:int)->bool:return t not in existing and sim._distance(a,t)==1 and Council.additional(sim,c,t,true))

static func designated(sim,c:Dictionary)->bool:
	if not c.has("j21_ben_owner") or c.get("j21_offered",false):return false
	c.j21_offered=true
	if not X.live(sim,int(c.j21_ben_owner)) or sim._native_declared_targets(c).is_empty() or candidates(sim,c).is_empty():return false
	F.start(sim,FRAME,int(c.j21_ben_owner),KEY,"targets",{"ref":c.id,"picked":[],"pairs":{},"cap":int(c.j21_ben_cost)})
	return true

# Follow physical/effective card identity and explicit chain propagation only.
# In particular, secondary skill damage nested under a damage window is not this card.
static func stamp(sim,hit:Dictionary)->void:
	if sim._frames.is_empty():return
	var p:Dictionary=sim._frames.back()
	if p.kind=="damage" and hit.has("chain_from") and p.has("j21_card_ref"):
		hit.j21_card_ref=p.j21_card_ref
	elif p.kind=="card" and p.has("j21_ben_owner") and p.effect==hit.effect and int(p.get("material",-1))==int(hit.get("material",-1)):
		hit.j21_card_ref=p.id

static func landed(sim,hit:Dictionary)->void:
	if not hit.has("j21_card_ref"):return
	for c:Dictionary in sim._frames:
		if c.id==hit.j21_card_ref:
			c.j21_ben_hit=true
			return

static func finished(sim,c:Dictionary)->void:
	if not c.get("j21_ben_hit",false):return
	var a:=int(c.j21_ben_owner)
	if X.live(sim,a):
		cue(sim,a,4)
		sim._draw(a,5,[],KEY)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not X.live(sim,a):F.close(sim);return
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"pay":
			var legal:=payables(sim,a)
			f.picked=f.picked.filter(func(id:int)->bool:return id in legal)
			for id:int in legal:
				var o:=F.card_option(sim,f,"j21_cost",id)
				o.selected=id in f.picked;opts.append(o)
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"j21_pay","弃置所选的%d张牌"%f.picked.size()))
			F.ask(sim,f,a,opts,true,ASK,"奔袭：可弃置任意张牌，本出牌阶段与其他角色的距离相应减少")
		"targets","victim":
			var c:=X._parent(sim,f)
			if c.is_empty():F.close(sim);return
			if f.step=="victim":
				for t:int in Council.victims(sim,c,int(f.holder)):opts.append(F.peer_option(sim,f,"j21_victim",t))
				F.ask(sim,f,a,opts,true,ASK,"借刀杀人：为新选的持刀者指定出杀对象")
				return
			var legal:=candidates(sim,c)
			f.picked=f.picked.filter(func(t:int)->bool:return t in legal)
			for t:int in legal:
				if f.picked.size()>=int(f.cap) and t not in f.picked:continue
				var o:=F.peer_option(sim,f,"j21_target",t)
				o.selected=t in f.picked;opts.append(o)
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"j21_commit","确定追加%d名目标"%f.picked.size()))
			F.ask(sim,f,a,opts,true,ASK,"奔袭：可额外指定至多%d名距离为1的其他角色"%int(f.cap))

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var id:=int(o.card)
	var t:=int(o.target)
	match String(o.action):
		"pass":
			if f.step=="victim":f.step="targets"
			else:F.close(sim)
		"j21_cost":
			if id in f.picked:f.picked.erase(id)
			else:f.picked.append(id)
		"j21_pay":
			var legal:=payables(sim,a)
			var picked:Array=f.picked.duplicate()
			F.close(sim)
			if picked.is_empty() or not picked.all(func(k:int)->bool:return k in legal):return
			var lion:=false
			var paid:=0
			sim._native_move_begin(a)
			for k:int in picked:
				if k not in payables(sim,a):continue
				if sim._discard_held(a,k,KEY,true):lion=true
				if k not in F.L.he(sim,a):paid+=1
			sim._native_move_end()
			if paid>0 and X.live(sim,a):
				var p:Dictionary=sim._players[a]
				p.j21_phase=F.epoch(sim);p.j21_paid=paid;p.j21_next=true
				cue(sim,a,1)
			if lion and X.live(sim,a):sim._heal(a,a,"baiyin")
		"j21_target":
			if t in f.picked:
				f.picked.erase(t);f.pairs.erase(str(t))
			elif X._parent(sim,f).get("effect","")=="jiedao":
				f.holder=t;f.step="victim"
			else:f.picked.append(t)
		"j21_victim":
			f.pairs[str(int(f.holder))]=t;f.picked.append(int(f.holder));f.step="targets"
		"j21_commit":
			var c:=X._parent(sim,f)
			F.close(sim)
			if c.is_empty():return
			var srcs:=candidates(sim,c)
			var rows:Array=sim._native_declared_targets(c).duplicate()
			var pairs:Dictionary=c.get("j19_collateral",{})
			var count:=0
			for seat:int in f.picked:
				if count>=int(f.cap) or seat not in srcs or seat in rows:continue
				if c.effect=="jiedao":
					var peer:=int(f.pairs.get(str(seat),-1))
					if peer not in Council.victims(sim,c,seat):continue
					pairs[str(seat)]=peer
				rows.append(seat);count+=1
			if count>0:
				if c.effect=="jiedao":c.j19_collateral=pairs
				X._sync(sim,c,rows)
				cue(sim,a,3)
				sim._emit("targets_changed",{"actor":a,"skill":KEY,"targets":rows.duplicate()})
