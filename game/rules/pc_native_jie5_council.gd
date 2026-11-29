extends RefCounted
## Native PC 4.6.1.0: QiaoShuo1 / ZongShi1, JieZhuiKong / JieQiuYuan, JieZenHui / JieJiaoJin.
## Physical comparison cards and privately inspected deck tops are never reconstructed from their ranks.
const X := preload("res://rules/pc_native_yj4_designations.gd")
const F := preload("res://rules/pc_native_batch04_choices.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const Front := preload("res://rules/pc_native_batch04_frontline.gd")
const FRAME := "jie5_council"
const ASK := "pc_native_jie5_council_choice"
const PLAY := "pc_native_jie5_council_play"
const QIAO := "jie5_qiaoshui"
const ZONG := "jie5_zongshi_jianyong"
const ZHUI := "jie5_zhuikong"
const QIU := "jie5_qiuyuan"
const ZEN := "jie5_zenhui"
const JIN := "jie5_jiaojin"

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if X.has(sim,a,QIAO) and sim._phase=="play" and a==sim._active and sim._players[a].get("j19_qiao",-1)!=F.epoch(sim):
		for t:int in F.L.seats(sim,a,false):
			if X.Compare._eligible(sim,a,t):
				var o:Dictionary=sim._opt(PLAY,-1,t,QIAO,QIAO)
				o.label="巧说：与%s拼点"%sim._hero_profile(sim._players[t].hero).name
				opts.append(o)

static func contest(sim,a:int,t:int,key:String)->void:
	if not X.Compare._eligible(sim,a,t):return
	if key==QIAO:sim._players[a].j19_qiao=F.epoch(sim)
	else:sim._players[a].j19_zhui_round=sim._round
	F.L.skill(sim,a,key)
	sim._native_sp_compare_start(a,a,t,key)

static func turn_open(sim,t:int)->bool:
	for a:int in F.L.seats(sim,t,false):
		var p:Dictionary=sim._players[a]
		if not X.has(sim,a,ZHUI) or p.get("j19_zhui_round",-1)==sim._round or p.get("j19_zhui_offer",-1)==sim._turn:continue
		if int(sim._players[t].hp)<int(p.hp) or not X.Compare._eligible(sim,a,t):continue
		p.j19_zhui_offer=sim._turn
		F.start(sim,FRAME,a,ZHUI,"contest",{"peer":t})
		return true
	return false

static func barred(sim,a:int,k:String)->bool:
	return a>=0 and a==sim._active and sim._phase=="play" and sim._players[a].get("j19_no_trick",-1)==F.epoch(sim) and F.Cat.category(k)==1

static func observe(sim,kind:String,e:Dictionary)->void:
	var a:=int(e.get("actor",-1))
	if not X.live(sim,a):return
	if kind=="pindian":
		var t:=int(e.target)
		if e.skill==QIAO:
			if int(e.winner)==a:sim._players[a].j19_qiao_next=F.epoch(sim)
			else:sim._players[a].j19_no_trick=F.epoch(sim)
		for s:int in [a,t]:
			if not X.has(sim,s,ZONG):continue
			var left:Dictionary=e.cards[0]
			var right:Dictionary=e.cards[1]
			var lower:=int(left.id) if int(left.rank)<int(right.rank) else (int(right.id) if int(right.rank)<int(left.rank) else -1)
			var jobs:Array=sim._v5_state.get("j19_zong",[])
			jobs.append({"seat":s,"lower":lower})
			sim._v5_state.j19_zong=jobs
		return
	if a!=sim._active or sim._phase!="play" or not F.is_use(kind,e):return
	var p:Dictionary=sim._players[a]
	if p.get("j19_qiao_next",-1)!=F.epoch(sim) or F.C.definition(String(e.card)).get("kind","") not in ["basic","trick"]:return
	p.erase("j19_qiao_next")
	if kind=="use":
		for i in range(sim._frames.size()-1,-1,-1):
			var c:Dictionary=sim._frames[i]
			if c.kind=="card" and c.get("source")==a and c.get("effect")==e.card:
				c.j19_qiao_next=true
				break

static func compared(sim,f:Dictionary,winner:int)->void:
	if f.effect!=ZHUI:return
	var a:=int(f.source)
	var t:=int(f.target)
	if winner==a:sim._players[t].b4_zhui_bar=sim._turn
	else:
		D.gain(sim,a,[int(f.j19_right)],ZHUI,true)
		if Front._can_target(sim,t,a):
			sim._native_sp4_virtual_sha(t,[a],ZHUI,"",{"sp4_virtual_sha":true,"b4_cast_nature":true})

static func flush(sim)->bool:
	var jobs:Array=sim._v5_state.get("j19_zong",[])
	if jobs.is_empty():return false
	for f:Dictionary in sim._frames:
		if f.kind==FRAME and f.effect==ZONG:return false
	while not jobs.is_empty():
		var j:Dictionary=jobs.pop_front()
		if not X.has(sim,int(j.seat),ZONG):continue
		# Mandatory private look, optional gain (ZongShi1:32). Do not publish the top face.
		sim._replenish_deck()
		F.start(sim,FRAME,int(j.seat),ZONG,"top",{"lower":int(j.lower),"top":-1 if sim._deck.is_empty() else int(sim._deck[0])})
		F.L.skill(sim,int(j.seat),ZONG)
		return true
	return false

static func victims(sim,f:Dictionary,holder:int)->Array:
	var a:=int(f.source)
	if holder==a or sim._equipment(holder,"weapon").is_empty() or not sim._native_target_allowed(a,holder,"jiedao",X.T._black(sim,f)) or sim._native_blocked_target(holder,"jiedao"):return []
	return F.L.seats(sim,holder,false).filter(func(t:int)->bool:return Front._can_target(sim,holder,t) and sim._sha_in_range(holder,t,sim._equipment(holder,"weapon")))

static func additional(sim,f:Dictionary,t:int,waive:bool)->bool:
	if f.effect=="jiedao":return not victims(sim,f,t).is_empty()
	return X._legal(sim,f,t,waive)

static func designated(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	if not X.live(sim,a) or f.get("delay_resolution",false):return false
	var rows:Array=sim._native_declared_targets(f).duplicate()
	if rows.is_empty():return false
	if f.get("j19_qiao_next",false) and not f.get("j19_qiao_offer",false):
		f.j19_qiao_offer=true
		var plus:Array=F.L.seats(sim,a).filter(func(t:int)->bool:return t not in rows and additional(sim,f,t,true))
		if not plus.is_empty() or rows.size()>1:
			F.start(sim,FRAME,a,QIAO,"modify",{"ref":f.id,"plus":plus,"minus":rows if rows.size()>1 else []})
			return true
	if rows.size()==1 and a==sim._active and sim._phase=="play" and X.has(sim,a,ZEN) and (f.effect=="sha" or (F.C.definition(f.effect).get("kind","")=="trick" and X.T._black(sim,f))) and sim._players[a].get("j19_zen",-1)!=F.epoch(sim) and not f.get("j19_zen_offer",false):
		f.j19_zen_offer=true
		var peers:Array=F.L.seats(sim,a,false).filter(func(t:int)->bool:return t not in rows and X._legal(sim,f,t,false))
		if not peers.is_empty():
			F.start(sim,FRAME,a,ZEN,"accuse",{"ref":f.id,"peers":peers})
			return true
	return false

static func sha_target(sim,f:Dictionary,t:int)->bool:
	if X.has(sim,t,QIU) and Front._stamp(f,"j19_qiu_"+str(t)) and not Front._addable(sim,f,false).is_empty():
		F.start(sim,Front.FRAME,t,QIU,"helper",{"ref":f.id,"caster":f.source})
		return true
	return false

static func prevent(sim,f:Dictionary,n:int)->bool:
	var a:=int(f.target)
	var t:=int(f.source)
	if n<1 or not X.has(sim,a,JIN) or f.get("j19_jin_offer",false) or t<0 or t>=sim._seat_count or sim._visible_sex(t)!=0 or X._equipment(sim,a).is_empty():return false
	f.j19_jin_offer=true;f.step="b4_jin_resume";f.b4_jin_amount=n
	F.start(sim,FRAME,a,JIN,"prevent",{"ref":f.id})
	return true

static func change(sim,f:Dictionary,peer:int,add:bool)->void:
	var parent:=X._parent(sim,f)
	F.close(sim)
	if parent.is_empty():return
	var rows:Array=sim._native_declared_targets(parent).duplicate()
	if add:
		if peer not in rows:rows.append(peer)
	else:rows.erase(peer)
	X._sync(sim,parent,rows)
	sim._emit("targets_changed",{"actor":f.source,"skill":f.effect,"targets":rows.duplicate()})

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not X.live(sim,a):F.close(sim);return
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"contest":
			opts.append(F.peer_option(sim,f,"j19_contest",int(f.peer)));optional=true;hint="惴恐：与回合角色拼点"
		"top":
			if int(f.top)>=0 and not sim._deck.is_empty() and sim._deck[0]==f.top:opts.append(F.card_option(sim,f,"j19_top",int(f.top)))
			if int(f.lower) in sim._discard:opts.append(F.card_option(sim,f,"j19_lower",int(f.lower)))
			optional=true;hint="纵适：可获得所看的牌，或点数较小的拼点牌"
		"modify":
			for t:int in f.plus:opts.append(F.peer_option(sim,f,"j19_add",t))
			for t:int in f.minus:opts.append(F.peer_option(sim,f,"j19_remove",t))
			optional=true;hint="巧说：可增加或减少一个目标"
		"victim":
			for t:int in victims(sim,X._parent(sim,f),int(f.holder)):opts.append(F.peer_option(sim,f,"j19_victim",t))
			hint="借刀杀人：新增持刀者对谁出杀？"
		"accuse":
			for t:int in f.peers:opts.append(F.peer_option(sim,f,"j19_accuse",t))
			optional=true;hint="谮毁：选择另一名合法目标"
		"accused":
			for z:Dictionary in sim._zone_choices(int(f.peer),false,a):
				var o:=F.choice(sim,f,"j19_take","获得一张手牌（牌面不可见）" if z.action=="hidden" else "获得装备："+F.C.card_name(z.effective),int(z.card),int(f.peer))
				o.zone_action=z.action;o.id+=":"+str(z.action);opts.append(o)
			opts.append(F.peer_option(sim,f,"j19_join",int(f.peer)));hint="谮毁：获得其牌并令其成为使用者，或增加其为目标"
		"prevent":
			for id:int in X._equipment(sim,a):opts.append(F.card_option(sim,f,"j19_prevent",id))
			optional=true;hint="骄矜：弃置一张装备牌，防止此次伤害"
	F.ask(sim,f,a,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var t:=int(o.target)
	var id:=int(o.card)
	match String(o.action):
		"pass":F.close(sim)
		"j19_contest":F.close(sim);contest(sim,a,t,ZHUI)
		"j19_top":
			F.close(sim)
			if not sim._deck.is_empty() and id==sim._deck[0]:
				sim._pop_draw();sim._gain_hand(a,id,ZONG);sim._native_sp4_after_gain(a)
				sim._emit("gain",{"actor":a,"amount":1,"skill":ZONG})
		"j19_lower":F.close(sim);D.gain(sim,a,[id],ZONG,true)
		"j19_remove":change(sim,f,t,false)
		"j19_add":
			if X._parent(sim,f).get("effect","")=="jiedao":f.holder=t;f.step="victim"
			else:change(sim,f,t,true)
		"j19_victim":
			var c:=X._parent(sim,f)
			var pairs:Dictionary=c.get("j19_collateral",{})
			pairs[str(int(f.holder))]=t;c.j19_collateral=pairs
			change(sim,f,int(f.holder),true)
		"j19_accuse":
			sim._players[a].j19_zen=F.epoch(sim);f.peer=t;f.step="accused";F.L.skill(sim,a,ZEN)
		"j19_join":change(sim,f,t,true)
		"j19_take":
			var card:=X._parent(sim,f)
			var z:={"action":o.zone_action,"card":id,"target":t}
			F.close(sim)
			if not card.is_empty() and sim._snatch_card(a,t,z,ZEN)>=0:
				card.source=t
				if card.has("used"):card.used.actor=t
				sim._emit("card_user_changed",{"actor":a,"target":t,"skill":ZEN,"card":card.effect})
		"j19_prevent":
			var hit:=X._parent(sim,f);F.close(sim)
			if not hit.is_empty():
				hit.step="b4_jin_prevented";hit.b4_jin_reason=JIN;hit.b4_jin_amount=0;hit.amount=0
				F.L.skill(sim,a,JIN);sim._discard_held(a,id,JIN)
