extends RefCounted
## PC 征建、众斥 / 定镇、攸业 / 令法、治暗：轮次、出牌阶段和实体牌的区域分别记录。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const Front := preload("res://rules/pc_native_batch04_frontline.gd")
const Add := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "b4_decrees"
const ASK := "pc_native_sp4_decrees_ask"
const LAW := "sp4_lingfa"
const ORDER := "sp4_zhian"
const TAX := "sp4_zhengjian"
const MARK := "sp4_zhongchi"
const FORT := "sp4_dingzhen"
const STORE := "sp4_youye"
const PILE := "蓄"

static func live(sim,a:int)->bool:
	return a>=0 and a<sim._seat_count and sim._present(a)

static func has(sim,a:int,k:String)->bool:
	return live(sim,a) and sim._has_skill(a,k)

static func _stamp(f:Dictionary,tag:String)->bool:
	if f.get(tag,false):return false
	f[tag]=true
	return true

static func _once(p:Dictionary,k:String,n:int)->bool:
	if int(p.get(k,-1))==n:return false
	p[k]=n
	return true

static func setup(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		if has(sim,a,TAX) and not sim._players[a].has("b4_tax_rule"):
			F.start(sim,FRAME,a,TAX,"rule")
			return true
	return false

static func round_open(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		var p:Dictionary=sim._players[a]
		if has(sim,a,LAW) and _once(p,"b4_law_asked",sim._round):
			if sim._round>2:
				p.b4_customs_gone=true
				var got:Array=p.get("hero_gained",[])
				got.erase(LAW)
				p.hero_gained=got
				L.skill(sim,a,LAW)
				sim._emit("skills_lost",{"actor":a,"skills":[LAW],"reason":LAW})
				Add.add_skill(sim,a,ORDER,LAW)
				Add.add_skill(sim,a,"jianxiong",LAW)
			else:F.start(sim,FRAME,a,LAW,"law")
			return true
		if has(sim,a,FORT) and _once(p,"b4_fort_round",sim._round):
			var x:=int(p.hp)
			if x>0 and L.seats(sim,a,false).any(func(t:int)->bool:return sim._distance(a,t)<=x):
				F.start(sim,FRAME,a,FORT,"fort",{"x":x,"picked":[]})
				return true
	return false

static func lost(p:Dictionary,k:String)->bool:
	return k==LAW and p.get("b4_customs_gone",false) and LAW not in p.get("hero_gained",[])

static func permits(sim,a:int,t:int,effect:String)->bool:
	if a<0 or t<0 or a!=sim._active or F.Cat.category(effect)!=1:return true
	return int(sim._players[t].get("b4_fort_bans",{}).get(str(a),-1))!=sim._round

static func _queue(sim,a:int,t:int,key:String,stage:String,face:=-1)->void:
	var q:Array=sim._v5_state.get("b4_decree_queue",[])
	q.append({"a":a,"t":t,"k":key,"s":stage,"id":face})
	sim._v5_state.b4_decree_queue=q

static func _laws(sim,t:int,card:String)->void:
	if (card=="sha" and sim._round!=1) or (card=="tao" and sim._round!=2):return
	for a:int in L.seats(sim,t,false):
		if int(sim._players[a].get("b4_law_on",-1))==sim._round:_queue(sim,a,t,LAW,"sha_tax" if card=="sha" else "tao_tax")

static func flush(sim)->bool:
	for f:Dictionary in sim._frames:
		if f.kind==FRAME and f.get("queued",false):return false
	var q:Array=sim._v5_state.get("b4_decree_queue",[])
	while not q.is_empty():
		var job:Dictionary=q.pop_front()
		if not live(sim,int(job.t)) or not has(sim,int(job.a),String(job.k)):continue
		if job.k==ORDER and int(sim._players[int(job.a)].get("b4_order_turn",-1))==sim._turn:continue
		F.start(sim,FRAME,int(job.a),String(job.k),String(job.s),{"peer":int(job.t),"face":int(job.id),"queued":true})
		return true
	return false

static func observe(sim,kind:String,e:Dictionary)->void:
	if not F.is_use(kind,e):return
	var a:=int(e.get("actor",-1))
	if not live(sim,a):return
	var card:=String(e.get("card",""))
	if sim._phase=="play" and a==sim._active and F.Cat.category(card)>0:sim._hero_turn.b4_tax_nonbasic=F.epoch(sim)
	if kind=="use" and card=="sha":_laws(sim,a,card)
	if kind=="respond" and card=="tao":_laws(sim,a,card)

static func gained(sim,a:int,n:int)->void:
	if n>0 and a==sim._active and sim._phase=="play":sim._hero_turn.b4_tax_gained=F.epoch(sim)

static func finished(sim,c:Dictionary)->void:
	if c.get("delay_resolution",false):return
	var a:=int(c.source)
	if not live(sim,a):return
	if c.effect=="tao":_laws(sim,a,"tao")
	if F.Cat.category(String(c.effect))!=2 and F.C.definition(String(c.effect)).get("kind","")!="delayed":return
	for owner:int in L.seats(sim,a,false):
		if has(sim,owner,ORDER) and int(sim._players[owner].get("b4_order_turn",-1))!=sim._turn:_queue(sim,owner,a,ORDER,"order",int(c.get("material",-1)))

static func wants_end(sim,t:int)->bool:
	return L.seats(sim,t,false).any(func(a:int)->bool:return has(sim,a,TAX))

static func play_end(sim,t:int)->bool:
	for a:int in L.seats(sim,t,false):
		var p:Dictionary=sim._players[a]
		if not has(sim,a,TAX) or not p.has("b4_tax_rule") or not _once(p,"b4_tax_end",F.epoch(sim)):continue
		var tag:="b4_tax_gained" if int(p.b4_tax_rule)==1 else "b4_tax_nonbasic"
		if int(sim._hero_turn.get(tag,-1))==F.epoch(sim):continue
		var advanced:=bool(p.get("b4_tax_advanced",false))
		if not advanced and G.transferable(sim,t).is_empty():continue
		F.start(sim,FRAME,a,TAX,"strike" if advanced else "tribute",{"peer":t})
		return true
	return false

static func committed(sim,f:Dictionary,n:int)->void:
	if n>0 and int(f.source)==sim._active:sim._hero_turn["b4_you_hit_"+str(f.target)]=true

static func incoming(sim,f:Dictionary)->void:
	if f.effect=="sha" and f.has("sp4_sha_ref") and sim._players[int(f.target)].get("b4_tax_advanced",false) and _stamp(f,"b4_tax_bonus"):
		# This is a liability of the marked *recipient*. A propagated hit has its own recipient.
		f.amount=int(f.get("amount",1))+1
		sim._emit("damage_bonus",{"actor":f.source,"target":f.target,"skill":MARK,"amount":1})

static func end_phase(sim,t:int)->bool:
	for a:int in L.seats(sim,t,false):
		if not has(sim,a,STORE) or not _once(sim._players[a],"b4_you_end",F.epoch(sim)) or sim._hero_turn.get("b4_you_hit_"+str(a),false):continue
		var pile:=L.pile(sim,a,PILE)
		if pile.size()>=5:continue
		var id:int=sim._pop_draw()
		if id<0:continue
		pile.append(id)
		L._assign(sim,a,PILE,pile)
		L.skill(sim,a,STORE)
		L.pile_changed(sim,true)
		sim._emit("general_store",{"actor":a,"skill":STORE,"pile":PILE,"shown_cards":D.faces(sim,[id])})
		return true
	return false

static func after_damage(sim,f:Dictionary)->bool:
	for a:int in [int(f.source),int(f.target)]:
		if not has(sim,a,STORE) or not _stamp(f,"b4_you_give_"+str(a)) or L.pile(sim,a,PILE).is_empty():continue
		F.start(sim,FRAME,a,STORE,"allot",{"left":L.pile(sim,a,PILE).duplicate(),"pairs":{},"picked":[]})
		return true
	return false

static func _zone(sim,a:int,id:int)->Dictionary:
	if id<0:return {}
	for t:int in L.seats(sim,a):
		for z:Dictionary in sim._zone_choices(t,true,a):
			if z.action!="hidden" and int(z.card)==id:return z
	return {}

static func _hand_price(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return id in sim._players[a].hand and G.AE.payable(sim,a,id))

static func _upgrade(sim,a:int,t:int)->void:
	var p:Dictionary=sim._players[a]
	var paid:Array=p.get("b4_tax_payers",[])
	if t not in paid:paid.append(t)
	p.b4_tax_payers=paid
	if not p.get("b4_tax_advanced",false) and has(sim,a,MARK) and paid.size()*2>=sim._seat_count:
		p.b4_tax_advanced=true
		if sim._native_reaction_hero_rules():
			sim._emit("skill",{"actor":a,"skill":MARK,"native_sound_time":1})
		else:L.skill(sim,a,MARK)
		sim._heal(a,a,MARK,2)
		sim._emit("skill_mark",{"actor":a,"skill":MARK,"amount":1})

static func cleanup(sim,a:int)->void:
	var pile:=L.pile(sim,a,PILE)
	for id:int in pile.duplicate():
		pile.erase(id)
		sim._to_discard(id)

static func project(sim,a:int,s:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b4_tax_rule"):
		s.zhengjian_requirement="gain" if p.b4_tax_rule==1 else "nonbasic"
		s.zhengjian_payers=p.get("b4_tax_payers",[]).size()
		s.zhongchi=bool(p.get("b4_tax_advanced",false))
	if int(p.get("b4_law_on",-1))==sim._round:s.lingfa_round=sim._round
	if p.get("b4_customs_gone",false):s.lost_skills=s.get("lost_skills",[])+[LAW]
	var bans:Array=[]
	for seat:String in p.get("b4_fort_bans",{}):
		if int(p.b4_fort_bans[seat])==sim._round:bans.append(int(seat))
	if not bans.is_empty():s.dingzhen_restricted=bans

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	if not live(sim,a):
		F.close(sim)
		return
	var opts:Array[Dictionary]=[]
	var who:=a
	var optional:=false
	var hint:=""
	match String(f.step):
		"rule","switch":
			for i in 2:
				var op:=F.choice(sim,f,"sp4_ed_rule","要求获得过牌" if i==1 else "要求使用过非基本牌")
				op.id+=":"+str(i)
				op.rule=i
				opts.append(op)
			hint="征建：选择要检查的出牌阶段行为"
		"law":
			opts.append(F.choice(sim,f,"sp4_ed_law","令法：本轮启用"+("用杀弃牌" if sim._round==1 else "用桃交牌")))
			optional=true
			hint="令法"
		"fort":
			for n:int in L.seats(sim,a,false):
				if sim._distance(a,n)<=int(f.x) and (f.picked.size()<int(f.x) or n in f.picked):
					var op:=F.peer_option(sim,f,"sp4_ed_toggle",n)
					op.selected=n in f.picked
					opts.append(op)
			opts.append(F.choice(sim,f,"sp4_ed_fort","确认"))
			hint="定镇：选择距离以内至多 %d 名其他角色"%int(f.x)
		"fort_reply":
			while not f.picked.is_empty() and not live(sim,int(f.picked[0])):f.picked.pop_front()
			if f.picked.is_empty():
				F.close(sim)
				return
			who=int(f.picked[0])
			for id:int in F.payables(sim,who):
				if G.AE.payable(sim,who,id) and Front._physical(sim,who,id)=="sha":opts.append(F.card_option(sim,f,"sp4_ed_drop_sha",id))
			opts.append(F.choice(sim,f,"sp4_ed_bar","本轮自己回合不对张既使用锦囊",-1,a))
			hint="定镇"
		"tribute","sha_tax","tao_tax":
			if not live(sim,t):
				F.close(sim)
				return
			who=t
			var hand:Array=F.payables(sim,t).filter(func(id:int)->bool:return G.AE.payable(sim,t,id)) if f.step=="sha_tax" else G.transferable(sim,t)
			for id:int in hand:
				var op:=F.card_option(sim,f,"sp4_ed_tribute",id)
				op.target=a
				opts.append(op)
			if f.step!="tribute":opts.append(F.choice(sim,f,"sp4_ed_suffer","不支付，受到1点伤害",-1,a))
			hint="征建：将一张牌交给濮阳兴" if f.step=="tribute" else ("令法：弃置一张牌" if f.step=="sha_tax" else "令法：交给发动者一张牌")
		"strike":
			if live(sim,t):opts.append(F.choice(sim,f,"sp4_ed_strike","征建：造成1点伤害",-1,t))
			optional=true
			hint="征建"
		"order":
			if not live(sim,t):
				F.close(sim)
				return
			var zone:=_zone(sim,a,int(f.face))
			if not zone.is_empty():
				opts.append(F.choice(sim,f,"sp4_ed_strip","弃置刚使用的牌",int(f.face),int(zone.target)))
				for id:int in _hand_price(sim,a):opts.append(F.card_option(sim,f,"sp4_ed_buy",id))
			opts.append(F.choice(sim,f,"sp4_ed_hit","对使用者造成1点伤害",-1,t))
			optional=true
			hint="治暗：弃置此牌，弃手牌获得此牌，或对使用者造成伤害"
		"allot":
			for id:int in f.left:
				var op:=F.card_option(sim,f,"sp4_ed_pile",id)
				op.selected=id in f.picked
				opts.append(op)
			if not f.picked.is_empty():
				for n:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"sp4_ed_assign",n))
			hint="攸业：选蓄牌并分给任意角色，直至分完"
	F.ask(sim,f,who,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var owner:=int(f.source)
	var t:=int(o.target)
	var id:=int(o.card)
	match String(o.action):
		"pass":
			if f.step=="strike":f.step="switch"
			else:F.close(sim)
		"sp4_ed_rule":
			F.close(sim)
			sim._players[a].b4_tax_rule=int(o.rule)
			sim._emit("skill_mark",{"actor":a,"skill":TAX,"requirement":"gain" if o.rule==1 else "nonbasic"})
		"sp4_ed_law":F.close(sim);L.skill(sim,a,LAW);sim._players[a].b4_law_on=sim._round
		"sp4_ed_toggle","sp4_ed_pile":
			var n:=t if o.action=="sp4_ed_toggle" else id
			if n in f.picked:f.picked.erase(n)
			else:f.picked.append(n)
		"sp4_ed_fort":
			if not f.picked.is_empty():L.skill(sim,a,FORT)
			f.picked.sort_custom(func(i:int,j:int)->bool:return sim._seat_delta(a,i)<sim._seat_delta(a,j))
			f.step="fort_reply"
		"sp4_ed_drop_sha":f.picked.pop_front();sim._discard_held(a,id,FORT)
		"sp4_ed_bar":
			f.picked.pop_front()
			var bans:Dictionary=sim._players[owner].get("b4_fort_bans",{})
			bans[str(a)]=sim._round
			sim._players[owner].b4_fort_bans=bans
		"sp4_ed_tribute":
			if f.step=="tribute":
				L.skill(sim,owner,TAX)
				if G.send(sim,a,owner,[id],TAX)>0:
					_upgrade(sim,owner,a)
					f.step="switch"
				else:F.close(sim)
			else:
				F.close(sim)
				if f.step=="sha_tax":sim._discard_held(a,id,LAW)
				else:G.send(sim,a,owner,[id],LAW)
		"sp4_ed_suffer":F.close(sim);F.damage(sim,owner,a,LAW)
		"sp4_ed_strike":
			f.step="switch"
			L.skill(sim,a,TAX)
			F.damage(sim,a,t,TAX)
		"sp4_ed_hit","sp4_ed_buy","sp4_ed_strip":
			var zone:=_zone(sim,a,int(f.face))
			F.close(sim)
			sim._players[a].b4_order_turn=sim._turn
			L.skill(sim,a,ORDER)
			if o.action=="sp4_ed_hit":F.damage(sim,a,int(f.peer),ORDER)
			elif not zone.is_empty():
				if o.action=="sp4_ed_strip":sim._remove_zone_card(int(zone.target),zone,ORDER,a)
				elif id in _hand_price(sim,a):
					sim._discard_held(a,id,ORDER)
					sim._snatch_card(a,int(zone.target),zone,ORDER)
		"sp4_ed_assign":
			var pairs:Dictionary=f.pairs
			var group:Array=pairs.get(str(t),[])
			for k:int in f.picked:
				f.left.erase(k)
				group.append(k)
			pairs[str(t)]=group
			f.picked=[]
			if f.left.is_empty():
				F.close(sim)
				var pile:=L.pile(sim,a,PILE)
				for key:String in pairs:
					var dest:=int(key)
					if not live(sim,dest):dest=a
					var batch:Array=[]
					for k:int in pairs[key]:
						if k in pile:
							pile.erase(k)
							batch.append(k)
					if not batch.is_empty():
						sim._gain_hand_many(dest,batch,STORE)
						sim._native_sp4_after_gain(dest,batch.size())
						sim._emit("gain",{"actor":dest,"amount":batch.size(),"skill":STORE,"shown_cards":D.faces(sim,batch)})
				L.pile_changed(sim,false)
