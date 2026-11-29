extends RefCounted
## 秦宓：同一张杀可有多个独立的拼点结果，索引属于该张牌，不写进玩家的全局免疫表。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Gift := preload("res://rules/pc_native_batch04_gifts.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const House := preload("res://rules/pc_native_yj5_household.gd")
const FRAME := "b5_yj_debate"
const ASK := "pc_native_yj5_debate_choice"
const JIAN := "yj5_jianzheng"
const ZHUAN := "yj5_zhuandui"
const TIAN := "yj5_tianbian"

static func redirect(sim, f: Dictionary) -> bool:
	if int(f.declare_index)!=0 or f.sha_targets.is_empty():return false
	var src:=int(f.source)
	if not sim._present(src):return false
	var seen: Array=f.get("b5_jian_asked",[])
	for a: int in L.seats(sim,sim._active):
		if a==src or a in seen or a in f.sha_targets or not sim._has_skill(a,JIAN):continue
		if Gift.transferable(sim,a,true).is_empty() or not sim._native_attack_contains(src,a,sim._distance(src,a)<=sim._attack_reach(src,sim._equipment(src,"weapon"))):continue
		seen.append(a)
		f.b5_jian_asked=seen
		F.start(sim,FRAME,a,JIAN,"redirect",{"ref":int(f.id),"target":src})
		return true
	return false

static func duel(sim, f: Dictionary, t: int, index: int) -> bool:
	var src:=int(f.source)
	for a: int in [src,t]:
		var other:=t if a==src else src
		var tag:="b5_duel_%d_%d"%[index,a]
		if f.has(tag) or not sim._has_skill(a,ZHUAN) or not sim.Pindian._eligible(sim,a,other):continue
		f[tag]=true
		F.start(sim,FRAME,a,ZHUAN,"challenge",{"ref":int(f.id),"target":other,"slot":index,"attacker":a==src})
		return true
	return false

static func step(sim, f: Dictionary) -> void:
	var a:=int(f.source)
	var opts: Array[Dictionary]=[]
	if f.step=="redirect":
		for id: int in Gift.transferable(sim,a,true):opts.append(F.card_option(sim,f,"b5_jian_top",id))
	else:opts.append(F.choice(sim,f,"b5_duel_begin","发动专对，与其拼点"))
	F.ask(sim,f,a,opts,true,ASK,"谏征：可将一张手牌暗置于牌堆顶" if f.step=="redirect" else "专对：可与其拼点")

static func apply(sim, a: int, op: Dictionary, f: Dictionary) -> void:
	F.close(sim)
	if op.action=="pass":return
	var card:=House.parent_card(sim,int(f.ref))
	if card.is_empty():return
	if op.action=="b5_duel_begin":
		var other:=int(f.target)
		if sim.Pindian._eligible(sim,a,other):
			sim._emit("skill",{"actor":a,"target":other,"skill":ZHUAN})
			sim.Pindian._start(sim,a,other,ZHUAN,"first",{"b53_invoker":a,"b5_ref":int(f.ref),"b5_slot":int(f.slot),"b5_attacker":bool(f.attacker)})
		return
	var id:=int(op.card)
	if id not in Gift.transferable(sim,a,true):return
	sim._take(a,id)
	sim._deck.push_front(id)
	var old: Array=card.sha_targets.duplicate()
	card.sha_targets=[] if card.get("black",false) else [a]
	if card.sha_targets.is_empty():card.step="finish"
	else:card.target=a
	sim._emit("skill",{"actor":a,"skill":JIAN,"source":card.source,"previous_targets":old,"targets":card.sha_targets.duplicate()})

static func compared(sim, f: Dictionary, winner: int) -> void:
	if f.effect!=ZHUAN or winner!=int(f.b53_invoker):return
	var parent:=House.parent_card(sim,int(f.b5_ref))
	if parent.is_empty():return
	var key:="b5_unanswered_hits" if f.b5_attacker else "b5_null_hits"
	var hits: Array=parent.get(key,[])
	if f.b5_slot not in hits:hits.append(int(f.b5_slot))
	parent[key]=hits

static func top_legal(sim, f: Dictionary, a: int) -> bool:
	return sim._has_skill(a,TIAN) and sim._deck.size()+sim._discard.size()>int(f.get("b5_left_top",false))

static func effective_rank(sim, seat: int, face: Dictionary) -> Dictionary:
	if not sim._has_skill(seat,TIAN) or String(face.suit)!="heart":return face
	L.skill(sim,seat,TIAN)
	var result:=face.duplicate()
	result.printed_rank=result.get("printed_rank",int(face.rank))
	result.rank=13
	return result
