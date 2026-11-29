extends RefCounted
## 星王朗。负隅比较用牌者而非发动者；瞻势预测的是席位而不是可提前读取的牌面。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const FRAME := "b5_star_wanglang"
const ASK := "pc_native_star5_wang_choice"
const FU := "star_fuyu"
const ZHAN := "star_zhanshi"
const BET := "b11_zhan_bet"
const BET_PREFIX := BET + ":"

static func _directions(sim,a:int,t:int)->Array:
	var owners:Array=[]
	for seat:int in [a,t]:
		if not sim._has_skill(seat,FU):continue
		var key:="b11_fu_out" if seat==a else "b11_fu_in"
		if sim._players[seat].get(key,-1)!=sim._turn and sim.Pindian._eligible(sim,seat,t if seat==a else a):owners.append(seat)
	return owners

static func declared(sim,c:Dictionary)->bool:
	if c.get("delay_resolution",false) or c.get("b11_fu_dead",false) or c.get("b73_all_canceled",false):return false
	if F.C.definition(String(c.effect)).get("kind","") not in ["basic","trick"]:return false
	var a:=int(c.source);var targets:Array=sim._native_declared_targets(c)
	if targets.size()!=1 or a<0:return false
	var t:=int(targets[0])
	if t<0 or t==a or not sim._present(a) or not sim._present(t):return false
	var seen:Array=c.get("b11_fu_asked",[])
	for owner:int in _directions(sim,a,t):
		if owner in seen:continue
		seen.append(owner);c.b11_fu_asked=seen
		F.start(sim,FRAME,owner,FU,"compare",{"caster":a,"target":t if owner==a else a,"ref":c.id})
		return true
	return false

static func compared(sim,f:Dictionary,winner:int)->void:
	if f.effect!=FU:return
	var p:Dictionary=sim._players[int(f.b53_invoker)];var c:=H.parent_card(sim,int(f.b11_ref))
	if c.is_empty():return
	var personal:="tie" if winner<0 else ("win" if winner==int(f.b53_invoker) else "loss")
	if winner==int(f.b11_caster):
		c.b11_fu_extra=int(c.get("b11_fu_extra",0))+1
	else:
		c.b11_fu_dead=true
		sim._emit("card_ineffective",{"actor":int(f.b11_caster),"target":int(f.b11_peer),"card":c.effect,"skill":FU})
	var same:bool=p.get("b11_fu_last","")==personal
	p.b11_fu_last=personal
	if same and sim._present(int(p.id)):sim._draw(int(p.id),2,[],FU)

static func resume_effect(sim,c:Dictionary)->bool:
	if c.get("b11_fu_dead",false):
		c.erase("b11_fu_extra")
		if c.step!="finish":c.step="finish"
		return false
	if int(c.get("b11_fu_extra",0))<=0:return false
	if c.get("b73_all_canceled",false) or c.get("b70_du_canceled",false) or c.get("b22_whole_cancel",false):
		c.erase("b11_fu_extra");return false
	var sha:=c.has("sha_targets");var group:=c.has("targets")
	if sha:
		if c.step!="sha_next" or int(c.index)<c.sha_targets.size():return false
	elif group:
		if c.step!="next_target" or int(c.target_index)<c.targets.size():return false
	elif c.step!="finish":return false
	var ts:Array=sim._native_declared_targets(c)
	c.b11_fu_extra-=1
	if ts.size()!=1 or not sim._present(int(ts[0])):return false
	sim._emit("card_effect_repeat",{"actor":c.source,"card":c.effect,"targets":ts.duplicate(),"skill":FU})
	if sha:
		c.index=0;c.sp4_repeating=true
	else:
		var spent:Array=c.get("b11_spent_counters",[])
		spent.append_array(c.get("counters",[]));c.b11_spent_counters=spent;c.counters=[]
		c.erase("hero_answered");c.erase("pcgz_answered")
		if group:c.target_index=0
		elif F.C.definition(String(c.effect)).get("kind","")=="trick":sim._begin_counter(c)
		else:c.step="resolve"
	return true

static func rescue(sim,r:Dictionary,caster:int)->bool:
	var target:=int(r.target)
	if caster<0 or target<0 or caster==target or _directions(sim,caster,target).is_empty():return false
	var bonuses:={}
	for key:String in ["b38_peach","b77_rescue_bonus","b88_peach","b89_peach"]:
		if r.has(key):bonuses[key]=r[key]
	F.start(sim,FRAME,caster,"tao","rescue",{"target":target,"ref":r.id,"bonuses":bonuses})
	return true

static func _costs(sim,a:int,locked:Array)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return id not in locked and sim.AE.payable(sim,a,id))

static func bets(sim,f:Dictionary,seats:Array,locked:Array)->bool:
	var seen:Array=f.get("b11_bet_seen",[])
	for a:int in L.seats(sim,sim._active):
		if a in seen or not sim._has_skill(a,ZHAN) or _costs(sim,a,locked).is_empty():continue
		seen.append(a);f.b11_bet_seen=seen
		var first_step := "bet_offer" if sim._native_110_skill_cast_rules() else "seats"
		F.start(sim,FRAME,a,ZHAN,first_step,{"ref":f.id,"peers":seats.duplicate(),"locked_ids":locked.duplicate(),"picked":[],"costs":[]})
		return true
	return false


static func bet_edit(sim,f:Dictionary,d:Dictionary)->Dictionary:
	if not sim._native_110_skill_cast_rules() or f.get("kind") != FRAME or d.get("kind") != ASK \
			or f.get("effect") != ZHAN or d.get("effect") != ZHAN or f.get("step") != "seats" \
			or int(d.get("actor",-1)) != int(f.get("source",-1)) or not f.picked.is_empty():
		return {}
	var a := int(f.source)
	var parent := H.parent_card(sim,int(f.ref))
	if parent.is_empty() or not sim._present(a) or not sim._has_skill(a,ZHAN):
		return {}
	var cards := _costs(sim,a,f.locked_ids)
	var peers: Array = f.peers.filter(func(t: int) -> bool: return sim._present(t))
	var cap := mini(cards.size(),peers.size())
	return {} if cap == 0 else {"cards":cards,"targets":peers,"min":1,"max":cap,"can_cancel":true}


static func bet_id(peers: Array[int],cards: Array[int])->String:
	return "%s%s:%s" % [BET_PREFIX,",".join(peers),",".join(cards)]


static func bet_receipt(sim,f:Dictionary,d:Dictionary,wire:String)->Dictionary:
	var spec := bet_edit(sim,f,d)
	if spec.is_empty() or not wire.begins_with(BET_PREFIX) or wire.length() > BET_PREFIX.length() + 24 * int(spec.max):
		return {}
	var fields := wire.trim_prefix(BET_PREFIX).split(":")
	if fields.size() != 2:
		return {}
	var seats := fields[0].split(",")
	var ids := fields[1].split(",")
	if seats.size() < int(spec.min) or seats.size() > int(spec.max) or seats.size() != ids.size():
		return {}
	var peers: Array[int] = []
	var cards: Array[int] = []
	for i in seats.size():
		if not seats[i].is_valid_int() or not ids[i].is_valid_int():
			return {}
		var seat := int(seats[i])
		var id := int(ids[i])
		if seat not in spec.targets or seat in peers or id not in spec.cards or id in cards:
			return {}
		peers.append(seat)
		cards.append(id)
	if wire != bet_id(peers,cards):
		return {}
	return {"id":wire,"action":BET,"targets":peers,"materials":cards,"target":-1,"card":-1}


static func _submit_bet(sim,f:Dictionary,peers:Array,cards:Array)->void:
	var parent := H.parent_card(sim,int(f.ref))
	if not parent.is_empty():
		if not parent.has("b11_predictions"):
			parent.b11_predictions=[]
		parent.b11_predictions.append({"owner":int(f.source),"peers":peers.duplicate(),"cards":cards.duplicate()})
	F.close(sim)

# Pay after all hidden choices are locked. Nothing about an opponent's id, suit or rank is published in the choice.
static func pay(sim,f:Dictionary)->void:
	if not f.has("b11_predictions"):return
	for row:Dictionary in f.b11_predictions:
		var a:=int(row.owner)
		if not sim._present(a) or not row.cards.all(func(id:int)->bool:return id in F.payables(sim,a)):continue
		sim._native_move_begin(a)
		var actual:=0
		for id:int in row.cards:
			sim._discard_held(a,id,ZHAN)
			if id in sim._discard:actual+=1
		sim._native_move_end()
		if actual==row.peers.size():
			row.paid=true
			sim._emit("skill",{"actor":a,"skill":ZHAN,"native_sound_time":1,"targets":row.peers.duplicate()})

static func won(sim,f:Dictionary,winners:Array)->void:
	if not f.has("b11_predictions"):return
	for row:Dictionary in f.b11_predictions:
		var a:=int(row.owner)
		if not row.get("paid",false) or not sim._present(a):continue
		var n:=0
		for t:int in row.peers:
			if t in winners:n+=1
		if n>0:
			if not sim._v5_state.has("b11_predictions_due"):sim._v5_state.b11_predictions_due=[]
			sim._v5_state.b11_predictions_due.append({"a":a,"n":3*n})
	f.erase("b11_predictions")

static func flush(sim)->bool:
	var rows:Array=sim._v5_state.get("b11_predictions_due",[])
	if rows.is_empty():return false
	var r:Dictionary=rows.pop_front()
	if rows.is_empty():sim._v5_state.erase("b11_predictions_due")
	if sim._present(int(r.a)):
		sim._emit("skill",{"actor":int(r.a),"skill":ZHAN,"native_sound_time":2})
		sim._draw(int(r.a),int(r.n),[],ZHAN)
	return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var opts:Array[Dictionary]=[]
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"compare":F.ask(sim,f,a,[F.peer_option(sim,f,"b11_fu_compare",int(f.target))],true,ASK,"负隅：用牌者拼点赢则多结算一次，否则此牌无效")
		"rescue":
			if declared(sim,f):return
			var r:=H.parent_card(sim,int(f.ref))
			if r.is_empty():F.close(sim);return
			if f.get("b11_fu_dead",false):
				for key:String in f.bonuses:r.erase(key)
				F.close(sim);return
			f.step="rescue_extra"
			sim._finish_rescue_peach(r,a,true)
		"rescue_extra":
			if int(f.get("b11_fu_extra",0))<=0 or not sim._present(int(f.target)):F.close(sim);return
			f.b11_fu_extra-=1
			var r:=H.parent_card(sim,int(f.ref))
			if r.is_empty():F.close(sim);return
			r.merge(f.bonuses,true)
			sim._emit("card_effect_repeat",{"actor":a,"card":"tao","targets":[int(f.target)],"skill":FU})
			sim._finish_rescue_peach(r,a,true)
		"bet_offer":
			F.ask(sim,f,a,[F.choice(sim,f,"b11_zhan_begin","发动瞻势")],true,ASK,"瞻势：是否预测拼点结果？")
		"seats":
			var cap:=_costs(sim,a,f.locked_ids).size()
			for t:int in f.peers:
				if t not in f.picked and f.picked.size()<cap:opts.append(F.peer_option(sim,f,"b11_zhan_seat",t))
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"b11_zhan_ready","选好预测的角色"))
			F.ask(sim,f,a,opts,true,ASK,"瞻势：选择任意名拼点角色（未亮牌）")
		"cost":
			for id:int in _costs(sim,a,f.locked_ids):
				if id not in f.costs:opts.append(F.card_option(sim,f,"b11_zhan_cost",id))
			F.ask(sim,f,a,opts,true,ASK,"瞻势：弃置等量牌，不可支付已锁为拼点牌的实体")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	match String(o.action):
		"pass":F.close(sim)
		"b11_fu_compare":
			F.close(sim)
			var peer:=int(f.target);var caster:=int(f.caster)
			if not sim.Pindian._eligible(sim,a,peer):return
			sim._players[a]["b11_fu_out" if a==caster else "b11_fu_in"]=sim._turn
			sim._emit("skill",{"actor":a,"target":peer,"skill":FU,"native_sound_time":1 if a==caster else 2})
			sim.Pindian._start(sim,a,peer,FU,"first",{"b53_invoker":a,"b11_ref":f.ref,"b11_caster":caster,"b11_peer":peer if a==caster else a})
		"b11_zhan_seat":f.picked.append(int(o.target))
		"b11_zhan_begin":f.step="seats"
		BET:_submit_bet(sim,f,o.targets,o.materials)
		"b11_zhan_ready":f.step="cost"
		"b11_zhan_cost":
			f.costs.append(int(o.card))
			if f.costs.size()==f.picked.size():
				_submit_bet(sim,f,f.picked,f.costs)

static func project(sim,a:int,state:Dictionary)->void:
	if sim._has_skill(a,FU,true) and sim._players[a].has("b11_fu_last"):state.fuyu_last=sim._players[a].b11_fu_last
