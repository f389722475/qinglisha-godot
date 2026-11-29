extends RefCounted
## 始计·勇：袁涣、宗预。一次拼点、一次实体结算；“其体力”是奉节标记的角色，不是当回合的角色。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const T := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "b5_zhi_deliberation"
const ASK := "pc_native_zhi5_deliberation_choice"
const QING := "zhi_qingjue"
const FENG := "zhi_fengjie"
const ZHI := "zhi_zhibian"
const YU := "zhi_yuyan"

static func turn_open(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b7_feng_target") and p.get("b7_feng_turn",-1)!=sim._turn:p.erase("b7_feng_target")

static func prepare(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	for key:String in [FENG,ZHI]:
		var stamp:="b7_at_"+key
		if not sim._has_skill(a,key) or p.get(stamp,-1)==F.epoch(sim):continue
		p[stamp]=F.epoch(sim)
		if L.seats(sim,a,false).is_empty() or (key==ZHI and not L.seats(sim,a,false).any(func(s:int)->bool:return sim.Pindian._eligible(sim,a,s))):continue
		F.start(sim,FRAME,a,key,"prepare_peer")
		return true
	return false

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b7_feng_target"):state.fengjie_target=p.b7_feng_target

static func end_phase(sim,t:int)->bool:
	for a:int in L.seats(sim,t):
		var p:Dictionary=sim._players[a]
		var peer:=int(p.get("b7_feng_target",-1))
		if peer<0 or not sim._has_skill(a,FENG) or not sim._present(peer) or p.get("b7_feng_end",-1)==F.epoch(sim):continue
		var n:=maxi(0,int(sim._players[peer].hp))
		var hand:int=p.hand.size()
		var draw:=mini(4,n)-hand
		if hand<=n and draw<=0:continue
		p.b7_feng_end=F.epoch(sim)
		L.skill(sim,a,FENG)
		if hand<n:sim._draw(a,draw,[],FENG)
		else:F.start(sim,FRAME,a,FENG,"trim",{"quota":hand-n,"picked":[],"target":peer})
		return true
	return false

static func _field(sim,t:int,a:int)->Array[Dictionary]:
	var opts:Array[Dictionary]=[]
	for o:Dictionary in T._field_moves(sim,ZHI):
		if int(o.from)!=t or int(o.target)!=a:continue
		if o.zone!="judgment" and (not sim.AE.can_target_equipment(sim,int(o.card)) or int(o.card) not in G.transferable(sim,t,false,true)):continue
		opts.append(o)
	return opts

static func designated(sim,card:Dictionary)->bool:
	if card.get("delay_resolution",false) or card.get("b73_all_canceled",false) or card.effect in ["shan","wuxie"]:return false
	if card.effect=="sha" and card.step!="sha_specify":return false
	if card.effect!="sha" and card.step!="start":return false
	var ts:Array=sim._native_declared_targets(card)
	if ts.size()!=1:return false
	var s:=int(card.source)
	var t:=int(ts[0])
	if s<0 or t<0 or s==t or not sim._present(s) or not sim._present(t) or sim._players[t].hp<=0 or sim._players[s].hp<=sim._players[t].hp:return false
	if sim._players[s].hand.is_empty() or sim._has_skill(s,"qianjie"):return false
	for a:int in L.seats(sim,sim._active):
		var stamp:="b7_qing_owner_"+str(a)
		if a in [s,t] or card.has(stamp) or not sim._has_skill(a,QING) or sim._players[a].get("b7_qing_round",-1)==sim._round:continue
		card[stamp]=true
		F.start(sim,FRAME,a,QING,"arbitrate",{"caster":s,"target":t,"ref":int(card.id)})
		return true
	return false

static func _paid_cards(sim,a:int,rank:int)->Array:
	return G.transferable(sim,a).filter(func(id:int)->bool:return int(sim._cards[id].rank)>rank)

static func yuyan(sim,card:Dictionary,t:int,index:int)->bool:
	var s:=int(card.source)
	if t==s or not sim._has_skill(t,YU) or not sim._present(s) or int(sim._players[s].hp)<=int(sim._players[t].hp):return false
	if card.effect!="sha" or not card.has("b7_literal_sha_rank"):return false
	var seen:Array=card.get("b7_yu_seen",[])
	if index in seen:return false
	seen.append(index)
	card.b7_yu_seen=seen
	var rank:=int(card.b7_literal_sha_rank)
	L.skill(sim,t,YU)
	F.start(sim,FRAME,t,YU,"toll",{"target":s,"rank":rank,"ref":int(card.id),"index":index})
	return true

static func compared(sim,f:Dictionary,winner:int)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	if f.effect==QING:
		var card:=H.parent_card(sim,int(f.b7_ref))
		if card.is_empty():return
		if winner==a or not sim._present(a):
			card.b73_all_canceled=QING
			sim._emit("target_cancelled",{"actor":a,"source":t,"target":f.b7_prior,"skill":QING,"card":card.effect})
		else:
			card.b73_targets=[a]
			sim.SPTargets._switch_targets(sim,card,[a])
			sim._emit("redirect",{"actor":a,"source":t,"previous":f.b7_prior,"target":a,"skill":QING,"card":card.effect})
	elif f.effect==ZHI and sim._present(a):
		if winner!=a:L.CV.lose_hp(sim,a,1,ZHI)
		elif sim._can_recover(a) or not _field(sim,t,a).is_empty():F.start(sim,FRAME,a,ZHI,"outcome",{"target":t})

static func skip_draw(sim,a:int)->bool:
	if not sim._players[a].get("b7_zhi_skip",false):return false
	sim._players[a].erase("b7_zhi_skip")
	sim._emit("phase_skipped",{"actor":a,"phase":"draw","skill":ZHI})
	sim._native_skip_draw(a)
	return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var key:=String(f.effect)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"prepare_peer":
			for s:int in L.seats(sim,a,false):
				if key==FENG or sim.Pindian._eligible(sim,a,s):opts.append(F.peer_option(sim,f,"b7_prepare_peer",s))
			F.ask(sim,f,a,opts,key==ZHI,ASK,"奉节：选择体力参照" if key==FENG else "直辩：与一名其他角色拼点？")
		"arbitrate":
			opts.append(F.choice(sim,f,"b7_qing_draw","摸一张，然后与用牌者拼点",-1,int(f.caster)))
			F.ask(sim,f,a,opts,true,ASK,"请决：赢则取消；没赢则改为你")
		"compare":
			F.close(sim)
			if sim.Pindian._eligible(sim,a,int(f.caster)):
				sim.Pindian._start(sim,a,int(f.caster),QING,"first",{"b53_invoker":a,"b7_ref":f.ref,"b7_prior":t})
		"outcome":
			var can_move:=not _field(sim,t,a).is_empty()
			var can_heal:bool=sim._can_recover(a)
			if can_move:opts.append(F.choice(sim,f,"b7_zhi_move","将对方场上一张牌移到你的对应区域"))
			if can_heal:opts.append(F.choice(sim,f,"b7_zhi_heal","回复一点体力"))
			if can_move and can_heal:opts.append(F.choice(sim,f,"b7_zhi_both","背水：移牌并回复；跳过下个摸牌阶段"))
			F.ask(sim,f,a,opts,true,ASK,"直辩：选择拼点奖励")
		"field":F.ask(sim,f,a,_field(sim,t,a),false,ASK,"直辩：选择要移到自己场上的牌")
		"toll":
			for id:int in _paid_cards(sim,t,int(f.rank)):opts.append(F.card_option(sim,f,"b7_yu_give",id))
			opts.append(F.choice(sim,f,"b7_yu_cancel","取消宗预这个目标"))
			F.ask(sim,f,t,opts,false,ASK,"御严：交出点数严格大于此杀的一张牌，或取消目标")
		"trim":
			var payable:Array=F.payables(sim,a).filter(func(id:int)->bool:return id in sim._players[a].hand)
			if f.picked.size()>=mini(int(f.quota),payable.size()):
				F.close(sim)
				sim._native_move_begin(a)
				for id:int in f.picked:
					if id in payable:sim._discard_held(a,id,FENG)
				sim._native_move_end()
				return
			for id:int in payable:
				if id not in f.picked:opts.append(F.card_option(sim,f,"b7_feng_trim",id))
			F.ask(sim,f,a,opts,false,ASK,"奉节：选择应弃的手牌")

static func apply(sim,who:int,op:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	match String(op.action):
		"pass":F.close(sim)
		"b7_prepare_peer":
			F.close(sim)
			t=int(op.target)
			L.skill(sim,a,f.effect)
			if f.effect==FENG:
				sim._players[a].b7_feng_target=t
				sim._players[a].b7_feng_turn=sim._turn
			else:sim._native_sp_compare_start(a,a,t,ZHI)
		"b7_qing_draw":
			f.step="compare"
			sim._players[a].b7_qing_round=sim._round
			L.skill(sim,a,QING)
			sim._draw(a,1,[],QING)
		"b7_zhi_move","b7_zhi_both":
			f.step="field"
			f.both=op.action=="b7_zhi_both"
		"b7_zhi_heal":
			F.close(sim)
			sim._heal(a,a,ZHI)
		"wei_move_field":
			F.close(sim)
			if _field(sim,t,a).any(func(v:Dictionary)->bool:return v.id==op.id):
				T.Board._move_field(sim,a,op)
				if f.both:
					sim._players[a].b7_zhi_skip=true
					sim._heal(a,a,ZHI)
		"b7_yu_give":
			var id:=int(op.card)
			F.close(sim)
			if id in _paid_cards(sim,t,int(f.rank)):G.send(sim,t,a,[id],YU)
		"b7_yu_cancel":
			var parent:=H.parent_card(sim,int(f.ref))
			if not parent.is_empty():
				var hits:Array=parent.get("b5_null_hits",[])
				if f.index not in hits:hits.append(int(f.index))
				parent.b5_null_hits=hits
				var excluded:Array=parent.get("b7_yu_excluded",[])
				excluded.append(int(f.index))
				parent.b7_yu_excluded=excluded
				sim._emit("target_cancelled",{"actor":a,"source":t,"target":a,"skill":YU,"card":"sha"})
			F.close(sim)
		"b7_feng_trim":f.picked.append(int(op.card))
