extends RefCounted
## 辛毗／刘巴。指定目标、改判、暂存费用、重铸与真实弃置各用各自的结算窗口。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const FRAME := "b5_zhi_envoys"
const ASK := "pc_native_zhi5_envoy_choice"
const PLAY := "pc_native_zhi5_envoy_play"
const YIN := "zhi_yinju_xin"
const CHI := "zhi_chijie_xin"
const DUAN := "zhi_duanbi"
const TONG := "zhi_tongdu"
const JUDGE := "b8_chijie_judge"

static func _mass(sim,a:int)->bool:
	var seats:=L.seats(sim,a)
	var total:=0
	for t:int in seats:total+=sim._players[t].hand.size()
	return total>2*seats.size()

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,YIN) and sim._hero_turn.used.get(YIN,-1)!=F.epoch(sim):
		for t:int in L.seats(sim,a,false):opts.append(sim._opt(PLAY,-1,t,YIN,YIN))
	if sim._has_skill(a,DUAN) and not sim._players[a].get("b8_duan_spent",false) and _mass(sim,a):
		opts.append(F.root(sim,PLAY,DUAN,"锻币"))

static func play(sim,a:int,o:Dictionary)->void:
	if o.skill==YIN:
		sim._hero_turn.used[YIN]=F.epoch(sim)
		L.skill(sim,a,YIN)
		F.start(sim,FRAME,a,YIN,"ultimatum",{"target":int(o.target)})
	elif o.skill==DUAN and _mass(sim,a) and not sim._players[a].get("b8_duan_spent",false):
		sim._players[a].b8_duan_spent=true
		L.skill(sim,a,DUAN)
		F.start(sim,FRAME,a,DUAN,"levy_next",{"seats":L.seats(sim,a,false),"cursor":0,"paid":[]})

static func prepare(sim,t:int)->void:
	var p:Dictionary=sim._players[t]
	if int(p.get("b8_yin_due",sim._turn))>=sim._turn:return
	p.erase("b8_yin_due")
	p.b8_yin_play=true
	p.b8_yin_discard=true

static func skipped(sim,t:int,phase:String)->void:
	if phase in ["play","discard"]:sim._players[t].erase("b8_yin_"+phase)

static func skip(sim,t:int,phase:String)->bool:
	if not sim._players[t].get("b8_yin_"+phase,false):return false
	skipped(sim,t,phase)
	sim._emit("phase_skipped",{"actor":t,"phase":phase,"skill":YIN})
	return true

static func _recast_ids(sim,t:int)->Array:
	# A recast is not a discard cost. A prohibition on discarding a hand card alone does not ban it.
	return G.transferable(sim,t)

static func declared(sim,c:Dictionary)->bool:
	if c.get("delay_resolution",false) or c.has("b73_all_canceled") or c.effect in ["shan","wuxie"]:return false
	if (c.effect=="sha" and c.step!="sha_specify") or (c.effect!="sha" and c.step!="start"):return false
	var ts:Array=sim._native_declared_targets(c)
	if ts.size()!=1:return false
	var a:=int(ts[0])
	if a<0 or not sim._present(a) or a==int(c.source):return false
	for key:String in [CHI,TONG]:
		if not sim._has_skill(a,key) or sim._players[a].get("b8_turn_"+key,-1)==sim._turn:continue
		var stamp:="b8_offer_"+key+str(a)
		if c.has(stamp):continue
		c[stamp]=true
		if key==TONG and not L.seats(sim,a).any(func(t:int)->bool:return not _recast_ids(sim,t).is_empty()):continue
		F.start(sim,FRAME,a,key,"judge_offer" if key==CHI else "recast_peer",{"ref":int(c.id),"issuer":int(c.source)})
		return true
	return false

static func judged(sim,par:Dictionary,t:int,face:int,taken:bool)->void:
	var c:=H.parent_card(sim,int(par.ref))
	F.close(sim)
	if face<0:return
	var shown:Dictionary=sim.Wu.face(sim,t,face,true)
	sim._emit("judgment",{"actor":t,"card":CHI,"shown":shown})
	if not taken:sim._to_discard(face,String(shown.suit),true)
	if int(shown.rank)>6 and not c.is_empty():c.b73_all_canceled=CHI

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"ultimatum":
			opts.append(F.choice(sim,f,"b8_yin_skip","下个准备阶段起跳过接下来的出牌与弃牌阶段"))
			if sim._native_sp_raid_target_ok(t,a):
				for r:Dictionary in sim._native_sp_timed_sha_options(t,a):
					var op:Dictionary=r.duplicate()
					op.route=r;op.action="b8_yin_sha";op.label="对辛毗使用杀"
					opts.append(op)
			F.ask(sim,f,t,opts,false,ASK,"引裾：由你决定，不是辛毗代选")
		"judge_offer":
			opts.append(F.choice(sim,f,"b8_chi_judge","判定：大于六时取消此牌"))
			F.ask(sim,f,a,opts,true,ASK,"持节：是否进行判定？")
		"recast_peer":
			for s:int in L.seats(sim,a):
				if not _recast_ids(sim,s).is_empty():opts.append(F.peer_option(sim,f,"b8_tong_peer",s))
			F.ask(sim,f,a,opts,true,ASK,"统度：令一名角色重铸一张牌")
		"recast":
			for id:int in _recast_ids(sim,t):opts.append(F.card_option(sim,f,"b8_tong_card",id))
			F.ask(sim,f,t,opts,false,ASK,"由你选择重铸哪张牌")
		"levy_next":
			while int(f.cursor)<f.seats.size():
				t=int(f.seats[f.cursor]);f.cursor+=1
				if not sim._present(t):continue
				var hand:Array=sim._players[t].hand
				var payable:Array=sim._native_sp_discard_cards(t,hand)
				var n:=mini(payable.size(),mini(3,floori(hand.size()/2.0)))
				if n<1:continue
				f.target=t;f.picked=[];f.quota=n;f.step="levy_cards"
				return
			f.step="distribute"
		"levy_cards":
			for id:int in sim._native_sp_discard_cards(t,sim._players[t].hand):
				if id not in f.picked:opts.append(F.card_option(sim,f,"b8_duan_card",id))
			F.ask(sim,f,t,opts,false,ASK,"锻币：只从自己的手牌中选足%d张"%int(f.quota))
		"distribute":
			if f.paid.any(func(i:int)->bool:return i in sim._discard) and sim._present(a):
				for s:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"b8_duan_give",s))
			F.ask(sim,f,a,opts,true,ASK,"选一名角色获得弃牌中随机至多三张，或取消")

static func apply(sim,who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var id:=int(o.get("card",-1))
	match String(o.action):
		"pass":F.close(sim)
		"b8_yin_skip":
			F.close(sim)
			sim._players[t].b8_yin_due=sim._turn
		"b8_yin_sha":
			F.close(sim)
			if sim._native_sp_raid_target_ok(t,a):sim._native_sp_timed_sha(t,a,o.route)
		"b8_chi_judge":
			sim._players[a]["b8_turn_"+CHI]=sim._turn
			L.skill(sim,a,CHI)
			sim.Skills.begin_judge(sim,a,JUDGE)
		"b8_tong_peer":
			f.target=int(o.target);f.step="recast"
			sim._players[a]["b8_turn_"+TONG]=sim._turn
			L.skill(sim,a,TONG)
		"b8_tong_card":
			F.close(sim)
			if id not in _recast_ids(sim,t):return
			var shown:Dictionary=sim.Wu.face(sim,t,id)
			var lion:bool=sim._take(t,id,true)
			if id not in sim._removed:sim._to_discard(id,String(shown.suit))
			sim._emit("recast",{"actor":t,"source":a,"skill":TONG,"shown_cards":[shown]})
			sim._draw(t,1,[],TONG)
			if lion:sim._heal(t,t,"baiyin")
		"b8_duan_card":
			f.picked.append(id)
			if f.picked.size()>=int(f.quota):
				f.step="levy_next"
				sim._native_move_begin(t)
				for n:int in f.picked:
					if n in sim._players[t].hand:
						sim._discard_held(t,n,DUAN)
						if n in sim._discard and n not in f.paid:f.paid.append(n)
				sim._native_move_end()
		"b8_duan_give":
			var held:Array=f.paid.filter(func(i:int)->bool:return i in sim._discard)
			var ids:Array[int]=[]
			while not held.is_empty() and ids.size()<3:ids.append(int(held.pop_at(sim._rng.pick(held.size()))))
			F.close(sim)
			D.gain(sim,int(o.target),ids,DUAN,true)

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,DUAN):state.duanbi_spent=p.get("b8_duan_spent",false)
	if p.has("b8_yin_due") or p.has("b8_yin_play") or p.has("b8_yin_discard"):
		state.yinju={"pending_prepare":p.has("b8_yin_due"),"play":p.get("b8_yin_play",false),"discard":p.get("b8_yin_discard",false)}
