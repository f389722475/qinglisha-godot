extends RefCounted
## 薛综使用 PC FuNanNew / JieXunNew；不复制旧版「把原牌送给对方」或固定方块的规则。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const FRAME := "b5_yj_admonition"
const ASK := "pc_native_yj5_admonition_choice"
const FUN := "yj5_funan"
const JIE := "yj5_jiexun"
const SUITS := {"heart":"红桃","diamond":"方块","spade":"黑桃","club":"梅花"}

static func funan_marked(sim, holder: int, id: int) -> bool:
	if id < 0 or holder < 0 or holder >= sim._players.size() or not sim._present(holder): return false
	var p: Dictionary = sim._players[holder]
	return id in p.hand and id in p.get("b5_fun_got", [])


static func project_funan_collect(sim, d: Dictionary) -> void:
	if d.get("kind") != ASK or d.get("effect") != FUN or d.get("stage") != "collect":
		return
	var target := int(d.get("target", -1))
	var who := "目标角色"
	if target >= 0 and target < sim._players.size():
		who = String(sim._hero_profile(sim._players[target].hero).name)
	d.pc_funan_collect = true
	d.pc_reply_clock = true
	d.hint = "你是否发动【复难】，获得%s用于响应的牌" % who


static func _ids(e: Dictionary) -> Array[int]:
	var out: Array[int]=[]
	for item: Variant in e.get("materials",[])+[e.get("shown",{})]:
		var id:=int(item.get("id",-1)) if item is Dictionary else (int(item) if item is int else -1)
		if id>=0 and id not in out:out.append(id)
	return out

static func _job(sim, job: Dictionary) -> void:
	var jobs: Array=sim._v5_state.get("b5_fun_jobs",[])
	jobs.append(job)
	sim._v5_state.b5_fun_jobs=jobs

static func _offer(sim, owner: int, responder: int, ids: Array) -> void:
	if owner>=0 and owner!=responder and sim._present(owner) and sim._has_skill(owner,FUN) and not ids.is_empty():
		_job(sim,{"owner":owner,"responder":responder,"cards":ids.duplicate()})

static func _tracked(sim, a: int, ids: Array, e: Dictionary) -> bool:
	var p: Dictionary=sim._players[a]
	if ids.is_empty() or not e.get("native_hand",false) or not p.has("b5_fun_got"):return false
	var marks: Array=p.b5_fun_got
	var found:=false
	for id: int in ids:
		if id in marks:
			found=true
			marks.erase(id)
	return found and p.get("b5_fun_upgraded",false) and sim._has_skill(a,FUN)

static func gained(sim, a: int, ids: Array, key: String) -> void:
	var p: Dictionary=sim._players[a]
	if key!=FUN and not p.has("b5_fun_got"):return
	var marks: Array=p.get("b5_fun_got",[])
	for id: int in ids:
		marks.erase(id)
		if key==FUN:marks.append(id)
	if marks.is_empty():p.erase("b5_fun_got")
	else:p.b5_fun_got=marks

static func _active_card(sim) -> Dictionary:
	for i in range(sim._frames.size()-1,-1,-1):
		var frame: Dictionary=sim._frames[i]
		if frame.kind=="card":return frame
		# A card used to rescue a dying player is not a response to the damaging card below it.
		if frame.kind in ["dying","damage"]:break
	return {}

static func observe(sim, kind: String, e: Dictionary) -> void:
	if kind not in ["use","respond"]:return
	var a:=int(e.get("actor",-1))
	if a<0:return
	if not sim._players.any(func(p: Dictionary)->bool:return p.alive and sim._has_skill(int(p.id),FUN)):return
	var ids:=_ids(e)
	var card:=_active_card(sim)
	var name:=String(e.get("card",""))
	var paid:=_tracked(sim,a,ids,e) if F.is_use(kind,e) else false
	if kind=="use":
		if card.is_empty() or int(card.source)!=a or card.effect!=name:return
		if paid:card.b5_fun_paid=a
		if name=="sha":
			for i in range(sim._frames.size()-1,-1,-1):
				var parent: Dictionary=sim._frames[i]
				if parent.id==card.id:continue
				if parent.kind!="card":continue
				if parent.effect=="jiedao" and parent.get("b5_fun_obey",-1)==a:
					parent.erase("b5_fun_obey")
					if int(parent.source)!=a:
						parent.b5_fun_answered=true
						card.b5_fun_return={"owner":int(parent.source),"responder":a,"cards":ids}
				break
		return
	if paid and name!="wuxie":_job(sim,{"owner":a,"draw":true})
	if card.is_empty():return
	var owner:=int(card.source)
	var effect:=String(card.effect)
	if name=="wuxie" and card.step=="counter":
		var last:=int(card.get("b11_last_counter",-1))
		if last>=0:
			owner=last
			for prior: Dictionary in card.get("b5_fun_counters",[]):
				if prior.seq==int(card.get("b5_fun_last",-1)) and owner!=a:prior.answered=true
		elif owner!=a:card.b5_fun_answered=true
		card.b5_fun_new=int(e.seq)
		if paid:
			var rs: Array=card.get("b5_fun_counters",[])
			rs.append({"seq":int(e.seq),"owner":a,"answered":false})
			card.b5_fun_counters=rs
	elif (name=="shan" and effect in ["sha","wanjian"]) or (name=="sha" and effect in ["nanman","juedou"]):
		if owner!=a:card.b5_fun_answered=true
	else:return
	_offer(sim,owner,a,ids)

static func counter_done(f: Dictionary, canceled: bool) -> void:
	if not canceled:f.b5_fun_last=int(f.get("b5_fun_new",-1))
	f.erase("b5_fun_new")

static func close_counters(sim, f: Dictionary) -> void:
	for row: Dictionary in f.get("b5_fun_counters",[]):
		if not row.answered:_job(sim,{"owner":int(row.owner),"draw":true})
	f.erase("b5_fun_counters")
	f.erase("b5_fun_last")

static func finished(sim, f: Dictionary) -> void:
	close_counters(sim,f)
	if f.has("b5_fun_paid") and not f.get("b5_fun_answered",false):_job(sim,{"owner":int(f.b5_fun_paid),"draw":true})
	if f.has("b5_fun_return"):
		var back: Dictionary=f.b5_fun_return
		_offer(sim,int(back.owner),int(back.responder),back.cards)

static func available(sim, ids: Array) -> Array:
	return ids.filter(func(id: int)->bool:return id in sim._ordering or id in sim._discard)

static func flush(sim) -> bool:
	if not sim._v5_state.has("b5_fun_jobs"):return false
	var q: Array=sim._v5_state.b5_fun_jobs
	while not q.is_empty():
		var j: Dictionary=q.pop_front()
		var a:=int(j.owner)
		if not sim._present(a) or not sim._has_skill(a,FUN):continue
		if j.get("draw",false):
			if sim._players[a].get("b5_fun_upgraded",false):
				L.skill(sim,a,FUN)
				sim._draw(a,1,[],FUN+"_draw")
			return true
		var ids:=available(sim,j.cards)
		if not ids.is_empty():
			F.start(sim,FRAME,a,FUN,"collect",{"target":int(j.responder),"cards":ids})
			return true
	sim._v5_state.erase("b5_fun_jobs")
	return false

static func board_count(sim, a: int, suit: String) -> int:
	var n:=0
	for seat: int in L.seats(sim,a):
		var p: Dictionary=sim._players[seat]
		for slot: String in sim._equip_slots():
			var id:=int(p.get(slot,-1))
			if id>=0 and Wu.suit(sim,seat,id)==suit:n+=1
		for item: Dictionary in p.judgment:
			if Wu.suit(sim,seat,int(item.id),false,true)==suit:n+=1
	return mini(5,n)

static func end_phase(sim, a: int) -> bool:
	if not sim._has_skill(a,JIE) or sim._hero_turn.get("b5_jie_end",-1)==F.epoch(sim) or L.seats(sim,a,false).is_empty():return false
	sim._hero_turn.b5_jie_end=F.epoch(sim)
	F.start(sim,FRAME,a,JIE,"suit",{"drop":int(sim._players[a].get("b5_jie_uses",0))})
	return true

static func step(sim, f: Dictionary) -> void:
	var a:=int(f.source)
	var owner:=a
	var opts: Array[Dictionary]=[]
	var optional:=true
	var tip:=""
	match String(f.step):
		"collect":
			if not available(sim,f.cards).is_empty():opts.append(F.choice(sim,f,"b5_fun_take","获得对方用于响应的牌"))
			tip="复难：获得响应牌，不交出自己的原牌"
		"suit":
			for suit: String in SUITS:
				var o: Dictionary=sim._opt("b5_jie_suit",-1,-1,suit,JIE)
				o.amount=board_count(sim,a,suit)
				o.label="%s：摸%d张，弃%d张"%[SUITS[suit],o.amount,int(f.drop)]
				opts.append(o)
			tip="诫训：选择场上装备区和判定区的一种花色"
		"seat":
			for t: int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"b5_jie_seat",t))
			tip="诫训：选择一名其他角色"
		"pay":
			owner=int(f.target)
			optional=false
			var payable:=F.payables(sim,owner)
			var n:=mini(int(f.drop),payable.size())
			if not sim._present(owner) or n<=0:
				F.close(sim)
				return
			for id: int in payable:
				if id not in f.paid and f.paid.size()>=n:continue
				var o:=F.card_option(sim,f,"b5_jie_card",id)
				o.selected=id in f.paid
				opts.append(o)
			if f.paid.size()==n:opts.append(F.choice(sim,f,"b5_jie_pay","确定弃置"))
			tip="诫训：弃置%d张牌"%n
	F.ask(sim,f,owner,opts,optional,ASK,tip)

static func apply(sim, owner: int, op: Dictionary, f: Dictionary) -> void:
	var a:=int(f.source)
	var t:=int(op.target)
	var id:=int(op.card)
	match String(op.action):
		"pass":F.close(sim)
		"b5_fun_take":
			F.close(sim)
			var ids:=available(sim,f.cards)
			if ids.is_empty():return
			sim._emit("skill",{"actor":a,"target":int(f.target),"skill":FUN})
			var from_order: Array=ids.filter(func(c: int)->bool:return c in sim._ordering)
			var from_discard: Array=ids.filter(func(c: int)->bool:return c in sim._discard)
			Deck.gain(sim,a,from_order,FUN)
			Deck.gain(sim,a,from_discard,FUN,true)
		"b5_jie_suit":
			f.suit=op.effective
			f.step="seat"
		"b5_jie_seat":
			f.target=t
			f.step="pay"
			f.paid=[]
			sim._players[a].b5_jie_uses=int(f.drop)+1
			var n:=board_count(sim,a,f.suit)
			sim._emit("skill",{"actor":a,"target":t,"skill":JIE,"suit":f.suit,"draw":n,"discard":f.drop})
			sim._draw(t,n,[],JIE)
		"b5_jie_card":
			if id in f.paid:f.paid.erase(id)
			else:f.paid.append(id)
		"b5_jie_pay":
			var hand: Array=sim._players[owner].hand.duplicate()
			F.close(sim)
			var all:=not hand.is_empty() and hand.all(func(c: int)->bool:return c in f.paid)
			sim._native_move_begin()
			var lion:=false
			for c: int in f.paid:
				if sim._discard_held(owner,c,JIE,true):lion=true
			sim._native_move_end()
			if lion:sim._heal(owner,owner,"baiyin")
			if all and hand.all(func(c: int)->bool:return c not in sim._players[owner].hand) and not sim._players[a].get("b5_fun_upgraded",false):
				sim._players[a].b5_fun_upgraded=true
				sim._emit("skill_upgrade",{"actor":a,"skill":FUN,"level":2,"reason":JIE})
