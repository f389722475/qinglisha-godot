extends RefCounted
## 原生 790 避锋／宿望；537 胆守共用真实用牌的指定目标历史，而不是用伤害或可见日志猜测。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "b5_sima_zhou"
const ASK := "pc_native_xinghe5_history_choice"
const BI := "lxxh_bifeng"
const SU := "lxxh_suwang"
const DAN := "jie_yj_danshou"
const PILE := "lxxh_suwang"

static func _counts(sim)->Dictionary:
	if not sim._hero_turn.has("b513_targets"):sim._hero_turn.b513_targets={}
	return sim._hero_turn.b513_targets

static func _targets(sim,source:int,rows:Array,c:Dictionary)->void:
	if source!=sim._active or sim._phase in ["setup","opening_hand","hero_setup","finished"]:return
	var seen:Array=c.get("b513_used_targets",[])
	var counts:=_counts(sim)
	for t:int in rows:
		if t<0 or t in seen:continue
		seen.append(t);counts[t]=int(counts.get(t,0))+1
	c.b513_used_targets=seen

static func observe(sim,kind:String,e:Dictionary)->void:
	var a:=int(e.actor);var card:=String(e.card)
	var c:Dictionary={} if sim._frames.is_empty() else sim._frames.back()
	if kind=="use":
		# Military group-card events need not publish .targets; the committed card frame always has them.
		if c.get("kind")=="card" and c.effect==card and int(c.source)==a:
			var rows:Array=sim._native_declared_targets(c)
			if not c.has("b513_count"):c.b513_count=rows.size()
			_targets(sim,a,rows,c)
		else:_targets(sim,a,e.get("targets",[int(e.get("target",-1))]),{})
		return
	# A Peach used in a dying response really targets the dying seat, but not the card that caused the damage.
	if card=="tao":_targets(sim,a,[int(e.get("target",-1))],{})
	# A linked skill may have started an unrelated frame: never attribute a response by merely scanning ancestors.
	if c.get("kind")!="card" or not c.has("b513_choices") or not c.has("b513_window"):return
	var win:Dictionary=c.b513_window
	if int(win.actor)!=a:return
	match String(win.kind):
		"counter":
			if card!="wuxie" or c.has("b11_last_counter"):return
		"dodge":
			if card!="shan":return
		"duel","aoe_sha":
			if card!="sha":return
		"sp_respond":
			if c.effect!="qizhengxiangsheng" or card not in ["sha","shan"]:return
		_:return
	direct_response(c,a)

static func window(c:Dictionary,kind:String,a:int)->void:
	if not c.has("b513_choices"):return
	if kind in ["counter","dodge","duel","aoe_sha","sp_respond"]:c.b513_window={"kind":kind,"actor":a}
	else:c.erase("b513_window")

static func direct_response(c:Dictionary,a:int)->void:
	if not c.has("b513_choices"):return
	if not c.has("b513_answers"):c.b513_answers=[]
	if a not in c.b513_answers:c.b513_answers.append(a)

static func designated(sim,c:Dictionary)->bool:
	if c.get("delay_resolution",false) or (c.effect=="sha")!=(c.step=="sha_specify") or c.has("b73_all_canceled"):return false
	var rows:Array=sim._native_declared_targets(c)
	_targets(sim,int(c.source),rows,c)
	c.b513_count=maxi(rows.size(),int(c.get("b513_count",0)))
	if int(c.b513_count)>4 or F.C.definition(c.effect).get("kind","") not in ["trick","basic"]:return false
	for a:int in rows:
		if not sim._present(a) or not sim._has_skill(a,BI) or a in c.get("b513_asked",[]):continue
		if not c.has("b513_asked"):c.b513_asked=[]
		c.b513_asked.append(a)
		F.start(sim,FRAME,a,BI,"bi_offer",{"ref":int(c.id),"target":int(c.source),"b513_origin":String(c.effect)});return true
	return false

static func finished(sim,c:Dictionary)->void:
	var owners:Array=c.get("b513_choices",[]).duplicate()
	owners.reverse()
	for a:int in owners:
		if not sim._present(a):continue
		var answered:bool=c.get("b513_answers",[]).any(func(who:int)->bool:return who!=a)
		F.start(sim,FRAME,a,BI,"bi_finish",{"answered":answered})

static func damage(sim,t:int,n:int)->void:
	if not sim._hero_turn.has("b513_damage"):sim._hero_turn.b513_damage={}
	var hurts:Dictionary=sim._hero_turn.b513_damage
	hurts[t]=int(hurts.get(t,0))+n

static func turn_end(sim)->void:
	var tolerance:=int(sim.Front12.mode_number(sim) in sim.Front12.FREE_YIN)
	for a:int in L.seats(sim,sim._active):
		if not sim._has_skill(a,SU) or int(_counts(sim).get(a,0))==0 or int(sim._hero_turn.get("b513_damage",{}).get(a,0))>tolerance:continue
		if sim._players[a].get("b513_store",-1)==sim._turn:continue
		sim._players[a].b513_store=sim._turn
		var id:=int(sim._pop_draw())
		if id<0:continue
		var ids:=L.pile(sim,a,PILE).duplicate();ids.append(id)
		L._assign(sim,a,PILE,ids);L.pile_changed(sim,false)
		sim._emit("skill",{"actor":a,"skill":SU,"native_sound_time":1})
		sim._emit("general_store",{"actor":a,"skill":SU,"pile":PILE,"amount":1,"shown":sim._public_card(id)})

static func draw_open(sim,a:int)->bool:
	if not sim._has_skill(a,SU) or L.pile(sim,a,PILE).is_empty() or sim._hero_turn.get("b513_draw",-1)==F.epoch(sim):return false
	sim._hero_turn.b513_draw=F.epoch(sim)
	F.start(sim,FRAME,a,SU,"su_draw");return true

static func end_phase(sim,t:int)->bool:
	for a:int in L.seats(sim,t,false):
		if not sim._has_skill(a,DAN) or sim._players[a].get("b513_dan",-1)==F.epoch(sim):continue
		sim._players[a].b513_dan=F.epoch(sim)
		var n:=int(_counts(sim).get(a,0))
		if n==0:
			sim._emit("skill",{"actor":a,"skill":DAN});sim._draw(a,1,[],DAN);return true
		if F.payables(sim,a).size()>=n:
			F.start(sim,FRAME,a,DAN,"dan_cost",{"target":t,"price":n,"picked":[]});return true
	return false

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var opts:Array[Dictionary]=[]
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"bi_offer":
			var option:=F.choice(sim,f,"b513_bi_cancel","取消自己成为「%s」的目标" % F.C.card_name(f.b513_origin),-1,int(f.target))
			option.origin_card=f.b513_origin
			F.ask(sim,f,a,[option],true,ASK,"避锋：是否取消自己成为此牌的目标？")
		"bi_finish":
			F.close(sim)
			sim._emit("skill",{"actor":a,"skill":BI,"native_sound_time":3 if f.answered else 2})
			if f.answered:sim._draw(a,2,[],BI)
			else:L.CV.lose_hp(sim,a,1,BI)
		"su_draw":F.ask(sim,f,a,[F.choice(sim,f,"b513_su_take","以获得全部宿望牌代替正常摸牌")],true,ASK,"宿望：不发动则正常摸牌")
		"su_peer":
			for t:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"b513_su_peer",t))
			if opts.is_empty():F.close(sim);sim._native_yj4_replaced_draw(a)
			else:F.ask(sim,f,a,opts,true,ASK,"宿望：可令一名其他角色摸两张牌")
		"dan_cost":
			for id:int in F.payables(sim,a):
				if id not in f.picked:opts.append(F.card_option(sim,f,"b513_dan_pay",id))
			F.ask(sim,f,a,opts,true,ASK,"胆守：弃足 %d 张牌，对当前回合角色造成1点伤害" % f.price)

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	match String(o.action):
		"pass":
			F.close(sim)
			if f.step=="su_peer":sim._native_yj4_replaced_draw(a)
		"b513_bi_cancel":
			F.close(sim)
			if sim._frames.is_empty():return
			var c:Dictionary=sim._frames.back()
			if c.kind!="card" or c.id!=f.ref:return
			var remaining:Array=sim._native_declared_targets(c).duplicate()
			if a not in remaining:return
			remaining.erase(a)
			if not c.has("b513_choices"):c.b513_choices=[]
			c.b513_choices.append(a)
			c.b73_targets=remaining.duplicate()
			sim.SPTargets._switch_targets(sim,c,remaining)
			if remaining.is_empty():c.b73_all_canceled=BI
			sim._emit("skill",{"actor":a,"target":int(c.source),"skill":BI,"native_sound_time":1})
		"b513_su_take":
			var ids:=L.pile(sim,a,PILE).duplicate()
			if ids.is_empty():F.close(sim);return
			f.step="su_peer";sim._hero_turn.v4_draw_done=true
			L._assign(sim,a,PILE,[]);sim._gain_hand_many(a,ids,SU)
			L.pile_changed(sim,true);sim._native_sp4_after_gain(a,ids.size())
			sim._emit("skill",{"actor":a,"skill":SU,"native_sound_time":2})
			sim._emit("general_take",{"actor":a,"pile":PILE,"skill":SU,"amount":ids.size()})
		"b513_su_peer":F.close(sim);sim._draw(int(o.target),2,[],SU);sim._native_yj4_replaced_draw(a)
		"b513_dan_pay":
			f.picked.append(int(o.card))
			if f.picked.size()!=f.price:return
			var t:=int(f.target);var ids:Array=f.picked.duplicate();F.close(sim)
			if not sim._present(t) or not ids.all(func(id:int)->bool:return id in F.payables(sim,a)):return
			sim._emit("skill",{"actor":a,"target":t,"skill":DAN})
			sim._native_move_begin()
			for id:int in ids:sim._discard_held(a,id,DAN)
			sim._native_move_end();F.damage(sim,a,t,DAN)
