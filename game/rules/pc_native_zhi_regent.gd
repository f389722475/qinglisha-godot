extends RefCounted
## 蒋琬。换位只交换座位环位置，不交换玩家、控制者、标记、体力或手牌。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const FRAME := "b5_zhi_regent"
const ASK := "pc_native_zhi5_regent_choice"
const PLAY := "pc_native_zhi5_regent_play"
const ZHEN := "zhi_zhenting"
const SHORT := "zhi_zhenting_1511"
const JIN := "zhi_jincui"

static func lost(p:Dictionary,key:String)->bool:
	return key==ZHEN and p.get("b9_zhen_short",false)

static func _form(sim,a:int)->String:
	if sim._has_skill(a,SHORT):return SHORT
	return ZHEN if sim._has_skill(a,ZHEN) else ""

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if not sim._has_skill(a,JIN) or sim._players[a].get("b9_jin_spent",false):return
	for t:int in L.seats(sim,a,false):opts.append(sim._opt(PLAY,-1,t,JIN,JIN))

static func play(sim,a:int,o:Dictionary)->void:
	var p:Dictionary=sim._players[a];var t:=int(o.target)
	if p.get("b9_jin_spent",false) or t==a or not sim._present(t):return
	p.b9_jin_spent=true
	var debit:=maxi(0,int(p.hp)-int(p.get("b9_zhen_total",0)))
	# The native client consumes a server spellIndex here. Native sound rows have two separate groups.
	sim._emit("skill",{"actor":a,"target":t,"skill":JIN,"native_sound_time":1 if debit>0 else 2})
	sim.ShanLi._exchange(sim,a,t)
	sim._emit("seat_swap",{"actor":a,"target":t,"skill":JIN,"seating":sim._v5_state.b45_seating.duplicate()})
	if debit>0:
		L.CV.lose_hp(sim,a,debit,JIN)
	else:
		sim.DivineAwake.max_hp(sim,a,1,JIN)
		p.b9_zhen_short=true
		sim._emit("skill_lost",{"actor":a,"skill":ZHEN,"reason":JIN})
		sim.NativeTurn.add_skill(sim,a,SHORT,JIN)

static func designated(sim,c:Dictionary)->bool:
	if c.get("delay_resolution",false) or c.has("b73_all_canceled") or (c.effect!="sha" and F.C.definition(c.effect).get("kind","")!="delayed"):return false
	if (c.effect=="sha" and c.step!="sha_specify") or (c.effect!="sha" and c.step!="start"):return false
	var s:=int(c.source)
	for t:int in sim._native_declared_targets(c):
		if not sim._present(t):continue
		for a:int in L.seats(sim,sim._active):
			if s==a or sim._players[a].get("b9_zhen_turn",-1)==sim._turn or (a!=t and not sim.Drill6.reach(sim,a,t)):continue
			var form:=_form(sim,a)
			if form.is_empty():continue
			var key:="b9_zhen_%d_%d"%[a,t]
			if c.has(key):continue
			c[key]=true
			F.start(sim,FRAME,a,form,"mode",{"ref":int(c.id),"target":t,"issuer":s})
			return true
	return false

static func _redirect(sim,f:Dictionary)->void:
	var c:=H.parent_card(sim,int(f.ref));var a:=int(f.source);var t:=int(f.target)
	if c.is_empty() or t==a:return
	var ts:Array=sim._native_declared_targets(c).duplicate()
	if a in ts or t not in ts:return
	ts[ts.find(t)]=a
	c.b73_targets=ts.duplicate();sim.SPTargets._switch_targets(sim,c,ts)
	sim._emit("redirect",{"actor":a,"source":c.source,"previous":t,"target":a,"skill":f.effect,"card":c.effect})

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var s:=int(f.issuer)
	if f.step=="draw":
		f.step="finish"
		sim._draw(a,1,[],String(f.effect))
		return
	if f.step=="finish":
		F.close(sim)
		if f.get("both",false):_redirect(sim,f)
		return
	var opts:Array[Dictionary]=[]
	if not sim._players[s].hand.is_empty():opts.append(F.choice(sim,f,"b9_zhen_discard","弃置用牌者的一张手牌"))
	opts.append(F.choice(sim,f,"b9_zhen_draw","摸一张牌"))
	if f.effect==ZHEN:opts.append(F.choice(sim,f,"b9_zhen_both","背水：执行两项并代替原目标"))
	F.ask(sim,f,a,opts,true,ASK,"镇庭：保护自己或自己攻击范围内的角色")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	if o.action=="pass":F.close(sim);return
	var a:=int(f.source);var s:=int(f.issuer)
	var p:Dictionary=sim._players[a]
	p.b9_zhen_turn=sim._turn;p.b9_zhen_total=int(p.get("b9_zhen_total",0))+1
	f.both=o.action=="b9_zhen_both"
	f.step="finish" if o.action=="b9_zhen_discard" else "draw"
	sim._emit("skill",{"actor":a,"target":f.target,"skill":f.effect,"native_sound_time":2 if f.both else 1})
	if o.action!="b9_zhen_draw" and not sim._players[s].hand.is_empty():sim._remove_zone_card(s,{"action":"hidden","card":-1},String(f.effect),a)

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b9_zhen_total"):state.zhenting_uses=p.b9_zhen_total
	if p.get("b9_zhen_short",false):state.lost_skills=state.get("lost_skills",[])+[ZHEN]
	if sim._has_skill(a,JIN):state.jincui_spent=p.get("b9_jin_spent",false)
