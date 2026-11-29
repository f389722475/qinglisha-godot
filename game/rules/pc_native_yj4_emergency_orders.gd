extends RefCounted
## 4.6.1.0: 战绝/勤王、急攻/饰非、活墨/佐定。求助、弃置、代出及回复成功是不同窗口。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const Lords := preload("res://rules/pc_native_lord_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const FRAME := "b4_emergency_orders"
const ASK := "pc_native_yj4_orders_ask"
const PLAY := "pc_native_yj4_orders_play"
const REPLY := "pc_native_yj4_shifei_reply"
const ZHAN := "yj_zhanjue"
const QIN := "yj_qinwang"
const GONG := "yj_jigong"
const FEI := "yj_shifei"
const INK := "yj_huomo"
const DING := "yj_zuoding"

static func live(sim,a:int)->bool:
	return a>=0 and a<sim._seat_count and sim._present(a)

static func has(sim,a:int,k:String)->bool:
	return live(sim,a) and sim._has_skill(a,k)

static func ink_form(s:String)->bool:
	return s in [INK,INK+"_fire",INK+"_thunder"]

static func _inks(sim,a:int)->Array:
	return G.transferable(sim,a).filter(func(id:int)->bool:return F.Cat.category(String(sim._cards[id].type)) in [1,2] and G.Wu.suit(sim,a,id) in ["spade","club"])

static func _ink_usable(sim,a:int,k:String)->bool:
	return has(sim,a,INK) and sim._players[a].get("b4_ink_"+k,-1)!=sim._turn and not sim._native_no_more_uses(a)

static func ink_pay(sim,a:int,material:int,k:String)->bool:
	if not _ink_usable(sim,a,k) or material not in _inks(sim,a):return false
	sim._players[a]["b4_ink_"+k]=sim._turn
	var shown:Dictionary=sim._public_card(material)
	var lion:bool=sim._take(a,material,true)
	sim._ordering.append(material)
	D.stack(sim,[material],true)
	L.skill(sim,a,INK);sim._emit("deck_top",{"actor":a,"skill":INK,"shown":shown,"amount":1})
	if lion:sim._heal(a,a,"baiyin")
	return true

static func ink_basic(sim,a:int,t:int,k:String,id:int,rescue:bool)->void:
	if not ink_pay(sim,a,id,k):return
	sim._new_frame("card",{"source":a,"target":t,"effect":k,"material":-1,"materials":[],"hero_played_skill":INK,"wine_rescue":rescue})
	sim._emit("use",{"actor":a,"target":t,"card":k,"virtual":true,"skill_form":INK,"materials":[]})

static func ink_sha(sim,a:int,t:int,id:int,form:String,counted:bool,targets:Array,fields:Dictionary)->void:
	if not ink_pay(sim,a,id,"sha"):return
	var send:=fields.duplicate();send.sp4_virtual_sha=true;send.b4_ink_paid=true
	Gear.begin_sha(sim,a,t,[],INK,counted,targets,false,0,"fire" if form.ends_with("_fire") else "thunder" if form.ends_with("_thunder") else "",-1,send)

static func _root(sim,a:int,key:String,t:int,k:String,id:=-1,form:="")->Dictionary:
	var o:Dictionary=sim._opt(PLAY,id,t,k,key)
	o.label=F.C.card_name(k) if key==INK else "战绝：将全部手牌当决斗"
	if not form.is_empty():o.form=form;o.id+=":"+form
	return o

static func _cost(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return G.AE.payable(sim,a,id))

static func _qin(sim,a:int)->bool:
	return live(sim,a) and sim._native_lord_eligible(a,QIN) and not Lords._helpers(sim,a,QIN).is_empty() and not _cost(sim,a).is_empty()

static func _can_offensive_sha(sim,a:int,t:int,w:String)->bool:
	return t!=a and sim._native_free_sha(a,t,w) and not sim._native_sha_forbidden(a) and sim._sha_in_range(a,t,w) and not sim._native_no_more_uses(a) and sim._native_play_allowed(a,sim._opt("use",-1,t,"sha"))

static func _qin_op(sim,id:int,t:int)->Dictionary:
	var o:Dictionary=sim._opt(Lords.REQUEST,id,t,"sha",QIN)
	o.label="勤王：弃一张牌，请求其他蜀势力角色打出杀"
	return o

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	var w:String=sim._equipment(a,"weapon")
	if has(sim,a,ZHAN) and (int(p.get("b4_zhan_phase",-1))!=F.epoch(sim) or int(p.get("b4_zhan_draw",0))<2) and not p.hand.is_empty() and not sim._native_no_more_uses(a):
		var all_hand:bool=p.hand.all(func(id:int)->bool:return sim._native_material_allowed(a,id) and G.AE.payable(sim,a,id))
		if all_hand:
			for t:int in L.seats(sim,a,false):
				var test:Dictionary=sim._opt("use",-1,t,"juedou",ZHAN)
				test.materials=p.hand.duplicate()
				if sim._native_play_allowed(a,test) and not sim._native_blocked_target(t,"juedou"):
					opts.append(_root(sim,a,ZHAN,t,"juedou"))
	if _qin(sim,a) and not sim._hero_turn.used.get("jijiang_failed",false):
		for s:int in L.seats(sim,a,false):
			if _can_offensive_sha(sim,a,s,w):
				for id:int in _cost(sim,a):opts.append(_qin_op(sim,id,s))
	if not has(sim,a,INK) or sim._native_no_more_uses(a):return
	var costs:=_inks(sim,a)
	if costs.is_empty():return
	for k:String in ["sha","tao","jiu"]:
		if not _ink_usable(sim,a,k):continue
		if k=="sha":
			for t:int in L.seats(sim,a,false):
				if not _can_offensive_sha(sim,a,t,w):continue
				for id:int in costs:
					for form:String in [INK,INK+"_fire",INK+"_thunder"]:opts.append(_root(sim,a,INK,t,k,id,form))
		elif sim._native_sp_zhiyi_basic_ok(a,k) and (k!="jiu" or not sim._wine_used or sim._native_shi_free_count(a) or sim._native_first_hunt_sha(a,a,[])):
			for id:int in costs:opts.append(_root(sim,a,INK,a,k,id))

static func play(sim,a:int,o:Dictionary)->void:
	var t:=int(o.target)
	var k:=String(o.effective)
	if o.skill==ZHAN:
		var cards:Array=sim._players[a].hand.duplicate()
		if cards.is_empty():return
		sim._native_virtual_trick(a,"juedou",[t],cards,ZHAN,-1,0,-1,{"b4_zhan_owner":a,"b4_zhan_hits":[],"b4_zhan_phase":F.epoch(sim)})
	elif k=="sha":ink_sha(sim,a,t,int(o.card),String(o.form),true,[],{})
	else:ink_basic(sim,a,t,k,int(o.card),false)

static func qin_reply(sim,a:int,t:int,original:String,f:Dictionary,opts:Array[Dictionary])->void:
	if original=="dodge" or f.get("hero_loan_failed",[])==[original,a] or not _qin(sim,a):return
	for id:int in _cost(sim,a):opts.append(_qin_op(sim,id,t))

static func qin_pay(sim,a:int,id:int)->void:
	sim._discard_held(a,id,QIN)

static func qin_success(sim,caller:int,helper:int,conversion:String)->void:
	# Paid after a helper successfully supplied Sha, never when merely called or when everyone passes.
	var q:Array=sim._v5_state.get("b4_qin_rewards",[])
	q.append(helper);sim._v5_state.b4_qin_rewards=q
	sim._native_yj4_commit_form(helper,"sha",conversion)
	sim._emit("lord_assist",{"actor":helper,"target":caller,"skill":QIN,"card":"sha"})

static func flush(sim)->bool:
	var q:Array=sim._v5_state.get("b4_qin_rewards",[])
	if q.is_empty():return false
	var t:=int(q.pop_front())
	if live(sim,t):sim._draw(t,1,[],QIN)
	return true

static func _sig(f:Dictionary,a:int)->String:
	return str(a)+":"+str(f.get("target",-1))+":"+str(f.get("index",-1))+":"+str(f.get("target_index",-1))+":"+str(f.get("b4_fei_round",0))

static func responses(sim,a:int,k:String,using:bool,opts:Array[Dictionary])->void:
	if sim._frames.is_empty():return
	var f:Dictionary=sim._frames.back()
	if k=="shan" and has(sim,a,FEI) and live(sim,sim._active) and sim._native_reply_colors(a).is_empty() and not f.get("b4_fei_tried",{}).has(_sig(f,a)):
		if f.kind=="card" or (f.kind==Lords.LOAN and f.effect=="hujia"):
			opts.append(sim._opt(REPLY,-1,-1,k,FEI))
	if not using or f.kind==Lords.LOAN or k not in ["sha","shan","tao","jiu"] or not _ink_usable(sim,a,k) or not sim._native_reply_colors(a).is_empty():return
	for id:int in _inks(sim,a):
		var o:Dictionary=sim._opt("respond",id,-1,k,INK)
		o.ink_cost=id # Keep the selection ID for forced-use callers. The paid use itself has materials=[].
		opts.append(o)

static func _leaders(sim)->Array:
	var candidates:=L.seats(sim,sim._active)
	var best:=0
	for t:int in candidates:best=maxi(best,sim._players[t].hand.size())
	return candidates.filter(func(t:int)->bool:return sim._players[t].hand.size()==best)

static func try_fei(sim,a:int,orig:String,f:Dictionary)->void:
	var record:Dictionary=f.get("b4_fei_tried",{})
	var key:=_sig(f,a)
	if record.has(key):return
	record[key]=true;f.b4_fei_tried=record
	L.skill(sim,a,FEI)
	F.start(sim,FRAME,a,FEI,"leaders",{"ref":int(f.id),"orig":orig})
	sim._draw(sim._active,1,[],FEI)

static func play_open(sim,a:int)->bool:
	if has(sim,a,GONG) and sim._players[a].get("b4_gong_offer",-1)!=F.epoch(sim):
		sim._players[a].b4_gong_offer=F.epoch(sim)
		F.start(sim,FRAME,a,GONG,"draw");return true
	return false

static func hand_limit(sim,a:int,current:int)->int:
	var p:Dictionary=sim._players[a]
	return int(p.get("b4_gong_damage",0)) if p.get("b4_gong_turn",-1)==sim._turn else current

static func committed(sim,f:Dictionary,n:int)->void:
	if n<=0:return
	var a:=int(f.source)
	var t:=int(f.target)
	sim._players[t].b4_hurt_phase=F.epoch(sim)
	if a>=0 and a==sim._active and sim._phase=="play" and sim._players[a].get("b4_gong_phase",-1)==F.epoch(sim):sim._players[a].b4_gong_damage+=n
	if f.effect!="juedou":return
	for i in range(sim._frames.size()-1,-1,-1):
		var card:Dictionary=sim._frames[i]
		if card.kind!="card":continue
		if card.has("b4_zhan_owner") and t not in card.b4_zhan_hits:card.b4_zhan_hits.append(t)
		break

static func finished(sim,f:Dictionary)->void:
	if not f.has("b4_zhan_owner") or f.get("b4_zhan_done",false):return
	f.b4_zhan_done=true
	var a:=int(f.b4_zhan_owner)
	var peers:Array=f.b4_zhan_hits
	if live(sim,a):
		var p:Dictionary=sim._players[a]
		if p.get("b4_zhan_phase",-1)!=int(f.b4_zhan_phase):p.b4_zhan_phase=int(f.b4_zhan_phase);p.b4_zhan_draw=0
		var earned:Array[int]=[]
		sim._draw(a,1,earned,ZHAN)
		p.b4_zhan_draw+=earned.size()
	for t:int in peers:
		if not live(sim,t):continue
		var got:Array[int]=[]
		sim._draw(t,1,got,ZHAN)
		if t==a:sim._players[a].b4_zhan_draw+=got.size()

static func designated(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	if a<0 or a!=sim._active or sim._phase!="play" or f.get("delay_resolution",false):return false
	var ids:Array=f.get("materials",[int(f.get("material",-1))])
	if ids.size()!=1 or int(ids[0])<0 or G.Wu.suit(sim,a,int(ids[0]))!="spade":return false
	var seats:Array=sim._native_declared_targets(f).filter(func(t:int)->bool:return live(sim,t))
	if seats.is_empty():return false
	for owner:int in L.seats(sim,a,false):
		if not has(sim,owner,DING) or f.get("b4_ding_"+str(owner),false):continue
		f["b4_ding_"+str(owner)]=true
		if sim._players[owner].get("b4_hurt_phase",-1)==F.epoch(sim) and seats.all(func(t:int)->bool:return sim._players[t].get("b4_hurt_phase",-1)==F.epoch(sim)):continue
		F.start(sim,FRAME,owner,DING,"assist",{"seats":seats});return true
	return false

static func _zones(sim,a:int,t:int)->Array:
	if t==a:
		var rows:Array=[]
		for id:int in _cost(sim,a):rows.append({"card":id,"action":"self","effective":String(sim._cards[id].type)})
		return rows
	return sim._zone_choices(t,false,a).filter(func(z:Dictionary)->bool:return z.action=="hidden" or G.AE.payable(sim,t,int(z.card)))

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"draw":
			opts.append(F.choice(sim,f,"yj4_ord_draw","摸两张牌"));optional=true
			hint="急攻：本回合手牌上限改为本出牌阶段造成的实际伤害"
		"assist":
			for t:int in f.seats:
				if live(sim,t):opts.append(F.peer_option(sim,f,"yj4_ord_assist",t))
			optional=true;hint="佐定：令这张黑桃牌的一名目标摸一张牌"
		"failed":F.close(sim);return
		"deliver":
			var parent:Dictionary={}
			for c:Dictionary in sim._frames:
				if c.id==f.ref:parent=c;break
			var orig:=String(f.orig)
			F.close(sim)
			if parent.is_empty():return
			# Reuse the original response path including second dodge, cancellation and group-target advancement.
			if parent.kind==Lords.LOAN:
				Lords._commit_loan(sim,parent,a,[],FEI,"")
			else:
				sim._apply(orig,a,sim._opt("respond",-1,-1,"shan",FEI))
			return
		"leaders":
			var seats:=_leaders(sim)
			if sim._active in seats:F.close(sim);return
			for t:int in seats:
				if not _zones(sim,a,t).is_empty():opts.append(F.peer_option(sim,f,"yj4_ord_leader",t))
			hint="饰非：由你选择当前手牌最多的一名角色"
		"strip":
			var t:=int(f.peer)
			for z:Dictionary in _zones(sim,a,t):
				var o:=F.choice(sim,f,"yj4_ord_strip","随机手牌" if z.action=="hidden" else F.C.card_name(String(z.effective)),int(z.card),t)
				o.zone=z.action;opts.append(o)
			hint="饰非：弃置其一张牌，成功后才视为使用或打出闪"
	F.ask(sim,f,a,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var t:=int(o.target)
	match String(o.action):
		"pass":F.close(sim)
		"yj4_ord_draw":
			F.close(sim);L.skill(sim,a,GONG)
			var p:Dictionary=sim._players[a]
			p.b4_gong_phase=F.epoch(sim);p.b4_gong_turn=sim._turn;p.b4_gong_damage=0
			sim._draw(a,2,[],GONG)
		"yj4_ord_assist":F.close(sim);L.skill(sim,a,DING);sim._draw(t,1,[],DING)
		"yj4_ord_leader":f.peer=t;f.step="strip"
		"yj4_ord_strip":
			if o.zone=="self":
				var id:=int(o.card);sim._discard_held(t,id,FEI)
				if id in L.he(sim,t):f.step="failed";return
			else:
				var lost:int=sim._remove_zone_card(t,{"action":o.zone,"card":int(o.card)},FEI,a)
				if lost<0 or lost in L.he(sim,t):f.step="failed";return
			f.step="deliver"
