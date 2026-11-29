extends RefCounted
## 804 何进、809 诸葛诞、839 吴珂。实体牌付款，伤害与流失分开，死亡光环不是遗产技能。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const Front := preload("res://rules/pc_native_batch04_frontline.gd")
const SHA := preload("res://rules/pc_native_batch04_sha_windows.gd")
const FRAME := "b4_mobilization"
const ASK := "pc_native_sp4_mobilize_ask"
const PLAY := "pc_native_sp4_mobilize_play"
const CALL := "jsrg_zhaobing"
const PURGE := "jsrg_zhuhuan"
const LEGACY := "jsrg_yanhuo"
const AURA := "jsrg_yanhuowuqiong_10022"
const CIRCLE := "jsrg_zuozhan"
const ICE := "jsrg_cuibing"
const FALL := "jsrg_langan"
const AID := "sp4_anda"
const STATE := "sp4_zhuguo"

static func live(sim,a:int)->bool:
	return a>=0 and a<sim._seat_count and sim._present(a)

static func has(sim,a:int,key:String)->bool:
	return live(sim,a) and sim._has_skill(a,key)

static func _once(f:Dictionary,key:String)->bool:
	if f.get(key,false):return false
	f[key]=true
	return true

static func _phase(sim,a:int,key:String)->bool:
	var p:Dictionary=sim._players[a]
	var tag:="b4_mob_"+key
	if int(p.get(tag,-1))==F.epoch(sim):return false
	p[tag]=F.epoch(sim)
	return true

static func setup(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		if has(sim,a,CIRCLE) and not sim._players[a].has("b4_circle"):
			F.start(sim,FRAME,a,CIRCLE,"setup",{"picked":[]})
			return true
	return false

static func reach(sim,a:int)->int:
	var p:Dictionary=sim._players[a]
	return (int(p.get("b4_circle_bonus",0)) if has(sim,a,CIRCLE) else 0) - (int(p.get("b4_fall_loss",0)) if has(sim,a,FALL) else 0)

static func project(sim,a:int,s:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b4_circle"):
		s.zuozhan_seats=p.b4_circle.duplicate()
		s.zuozhan_range=int(p.b4_circle_bonus)
	if p.has("b4_fall_loss"):s.langan_range_loss=int(p.b4_fall_loss)
	if sim._v5_state.get("b4_yanhuo_aura",false):s.yanhuo_aura=true

static func outgoing(sim,f:Dictionary)->void:
	if sim._v5_state.get("b4_yanhuo_aura",false) and f.effect=="sha" and not f.has("chain_from") and f.has("sp4_sha_ref") and _once(f,"b4_yanhuo_added"):
		f.amount=int(f.get("amount",1))+1
		sim._emit("damage_bonus",{"actor":f.source,"target":f.target,"skill":AURA,"amount":1})

static func death(sim,killer:int,t:int,reason:String)->bool:
	if reason=="possession":return false
	var victim:Dictionary=sim._players[t]
	if not victim.has("b4_mob_dead"):
		victim.b4_mob_dead=[]
		if sim._has_skill(t,LEGACY) and not sim._v5_state.get("b4_yanhuo_aura",false):
			sim._v5_state.b4_yanhuo_aura=true
			L.skill(sim,t,LEGACY)
			sim._emit("aura_started",{"actor":t,"skill":AURA,"source_skill":LEGACY,"native_id":10022})
		for a:int in L.seats(sim,sim._active):
			if a!=t and has(sim,a,FALL):
				var p:Dictionary=sim._players[a]
				p.b4_fall_loss=mini(3,1+int(p.get("b4_fall_loss",0)))
				L.skill(sim,a,FALL)
				sim._draw(a,1,[],FALL)
	var ordered:=L.seats(sim,sim._active)
	ordered.append(t)
	for a:int in ordered:
		if a in victim.b4_mob_dead:continue
		victim.b4_mob_dead.append(a)
		var circle:Array=sim._players[a].get("b4_circle",[])
		if t not in circle or not sim._has_skill(a,CIRCLE):continue
		var recipients:Array=circle.filter(func(n:int)->bool:return live(sim,n))
		if recipients.is_empty() or _basic_discard(sim).is_empty():continue
		F.start(sim,FRAME,a,CIRCLE,"inherit",{"peers":recipients,"fallen":t,"killer":killer,"reason":reason})
		return true
	return false

static func _basic_discard(sim)->Array:
	return sim._discard.filter(func(id:int)->bool:return F.Cat.category(String(sim._cards[id].type))==0)

static func prepare(sim,a:int)->bool:
	if not has(sim,a,PURGE) or not _phase(sim,a,PURGE) or sim._players[a].hand.is_empty() or L.seats(sim,a,false).is_empty():return false
	F.start(sim,FRAME,a,PURGE,"purge")
	return true

static func end_phase(sim,a:int)->bool:
	if not has(sim,a,CALL) or not _phase(sim,a,CALL) or sim._players[a].hand.is_empty() or L.seats(sim,a,false).is_empty():return false
	if not sim._players[a].hand.all(func(id:int)->bool:return id in F.payables(sim,a)):return false
	F.start(sim,FRAME,a,CALL,"call")
	return true

static func play_end(sim,a:int)->bool:
	if not has(sim,a,ICE) or not _phase(sim,a,ICE):return false
	L.skill(sim,a,ICE)
	if sim._players[a].hand.size()<=4:
		sim._draw(a,4-sim._players[a].hand.size(),[],ICE)
		sim._hero_turn.b4_ice_skip=true
		return true
	F.start(sim,FRAME,a,ICE,"drop",{"who":a,"left":sim._players[a].hand.size()-4,"paid":0,"hand_only":true,"after":"board","used":[]})
	return true

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if not has(sim,a,STATE) or sim._players[a].get("b4_mob_state",-1)==F.epoch(sim):return
	for t:int in L.seats(sim,a):
		var op:Dictionary=sim._opt(PLAY,-1,t,STATE,STATE)
		op.label="助国："+String(sim._hero_profile(sim._players[t].hero).name)
		opts.append(op)

static func open(sim,a:int,t:int)->void:
	sim._players[a].b4_mob_state=F.epoch(sim)
	L.skill(sim,a,STATE)
	var n:=maxi(0,mini(5,int(sim._players[t].max_hp)))
	var have:int=sim._players[t].hand.size()
	if have>n:
		F.start(sim,FRAME,a,STATE,"drop",{"peer":t,"who":t,"left":have-n,"paid":0,"hand_only":true,"after":"care"})
	else:
		var got:Array[int]=[]
		if n>have:sim._draw(t,n-have,got,STATE)
		if got.is_empty():sim._heal(a,t,STATE)
		elif _most(sim,t):F.start(sim,FRAME,a,STATE,"foe",{"peer":t})

static func _most(sim,t:int)->bool:
	return live(sim,t) and L.seats(sim,t,false).all(func(n:int)->bool:return sim._players[n].hand.size()<=sim._players[t].hand.size())

static func dying(sim,save:Dictionary,t:int)->bool:
	if not live(sim,t) or int(sim._players[t].hp)>0:return false
	var parent:=SHA._frame(sim,int(save.parent))
	if parent.get("kind","")!="damage" or not live(sim,int(save.source)):return false
	for a:int in L.seats(sim,sim._active):
		if not has(sim,a,AID) or int(sim._players[a].get("b4_aid_round",-1))==sim._round or not _once(save,"b4_mob_aid_"+str(a)):continue
		F.start(sim,FRAME,a,AID,"aid",{"peer":t,"giver":int(save.source),"picked":[]})
		return true
	return false

static func _colour(sim,a:int,id:int)->bool:
	return F.C.is_red(G.Wu.suit(sim,a,id))

static func _board(sim,a:int,t:int)->Array:
	return sim._zone_choices(t,true,a).filter(func(z:Dictionary)->bool:return z.action!="hidden" and (z.action=="remove_judgment" or G.AE.payable(sim,t,int(z.card))))

static func _drop_done(sim,f:Dictionary)->void:
	if f.after=="board" and int(f.paid)>0:
		f.step="board"
		return
	var a:=int(f.source)
	F.close(sim)
	if f.after=="care" and live(sim,int(f.peer)):sim._heal(a,int(f.peer),STATE)
	elif f.after=="board":sim._hero_turn.b4_ice_skip=true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if f.step=="resume":
		F.close(sim)
		sim._after_death_skills(int(f.killer),int(f.fallen),String(f.reason))
		return
	if f.step!="inherit" and not live(sim,a):
		F.close(sim)
		return
	var t:=int(f.get("peer",-1))
	var who:=a
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"setup","call_seats":
			var max_choices:=2 if f.step=="setup" else int(f.paid)
			for n:int in L.seats(sim,a,false):
				if f.picked.size()<max_choices or n in f.picked:
					var op:=F.peer_option(sim,f,"sp4_mob_toggle",n)
					op.selected=n in f.picked
					opts.append(op)
			opts.append(F.choice(sim,f,"sp4_mob_commit","确认所选角色"))
			hint="坐瞻：自己与至多两名其他角色" if f.step=="setup" else "诏兵：可选择至多 %d 名其他角色"%max_choices
		"inherit":
			for n:int in f.peers:
				if live(sim,n):opts.append(F.peer_option(sim,f,"sp4_mob_inherit",n))
			if opts.is_empty() or _basic_discard(sim).is_empty():
				f.step="resume"
				return
			hint="坐瞻：令另一名坐瞻角色从弃牌堆获得一张基本牌"
		"purge","call","aid":
			opts.append(F.choice(sim,f,"sp4_mob_start",{"purge":"诛宦：展示手牌并弃置其中所有的杀","call":"诏兵：弃置全部手牌","aid":"谙达：令伤害来源交牌或令濒死角色回复体力"}[f.step],-1,t))
			optional=true
			hint=String(opts[0].label)
		"purge_peer":
			for n:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"sp4_mob_purge_peer",n))
			hint="诛宦：指定作出选择的其他角色"
		"purge_reply":
			if not live(sim,t):
				F.close(sim)
				return
			who=t
			opts.append(F.choice(sim,f,"sp4_mob_hurt","受到1点伤害，然后弃置 %d 张牌"%int(f.paid),-1,a))
			opts.append(F.choice(sim,f,"sp4_mob_replenish","令发动者回复1点体力，然后摸 %d 张牌"%int(f.paid),-1,a))
			hint="诛宦"
		"drop":
			who=int(f.who)
			if not live(sim,who) or int(f.left)<=0:
				_drop_done(sim,f)
				return
			for id:int in F.payables(sim,who):
				if G.AE.payable(sim,who,id) and (not f.hand_only or id in sim._players[who].hand):opts.append(F.card_option(sim,f,"sp4_mob_drop",id))
			if opts.is_empty():
				_drop_done(sim,f)
				return
			hint="还须弃置 %d 张牌"%int(f.left)
		"board":
			for n:int in L.seats(sim,a):
				if n in f.used:continue
				for z:Dictionary in _board(sim,a,n):
					var op:=F.card_option(sim,f,"sp4_mob_board",int(z.card))
					op.target=n
					op.route=z
					opts.append(op)
			optional=true
			hint="摧冰：可再弃置 %d 名不同角色场上的各一张牌"%int(f.paid)
		"call_reply":
			while not f.picked.is_empty() and not live(sim,int(f.picked[0])):f.picked.pop_front()
			if f.picked.is_empty():
				F.close(sim)
				return
			who=int(f.picked[0])
			for id:int in Front._hand(sim,who,"sha"):opts.append(F.card_option(sim,f,"sp4_mob_give_sha",id))
			opts.append(F.choice(sim,f,"sp4_mob_lose","失去1点体力",-1,a))
			hint="诏兵：展示并交给何进一张杀，否则失去1点体力"
		"aid_pay":
			who=int(f.giver)
			var all_cards:Array=G.transferable(sim,who) if live(sim,who) and who!=t else []
			for id:int in all_cards:
				if id in f.picked or (f.picked.is_empty() and all_cards.any(func(j:int)->bool:return _colour(sim,who,j)!=_colour(sim,who,id))) or (f.picked.size()==1 and _colour(sim,who,id)!=_colour(sim,who,int(f.picked[0]))):
					var op:=F.card_option(sim,f,"sp4_mob_aid_card",id)
					op.selected=id in f.picked
					opts.append(op)
			if f.picked.size()==2:opts.append(F.choice(sim,f,"sp4_mob_pair","交给濒死角色所选的两张牌",-1,t))
			if not live(sim,who) or opts.is_empty():
				F.close(sim)
				if live(sim,t):sim._heal(a,t,AID)
				return
			opts.append(F.choice(sim,f,"sp4_mob_heal","改为令濒死角色回复1点体力",-1,t))
			hint="谙达：两张牌的颜色须不同"
		"foe":
			if live(sim,t):
				for n:int in L.seats(sim,t,false):
					if not sim._native_blocked_target(n,"sha") and sim._native_target_allowed(t,n,"sha"):opts.append(F.peer_option(sim,f,"sp4_mob_foe",n))
			optional=true
			hint="助国：指定其可使用杀的目标（不计次数，无距离限制）"
		"attack":
			if not live(sim,t):
				F.close(sim)
				return
			who=t
			for row:Dictionary in sim._native_sp_timed_sha_options(t,int(f.foe)):
				var op:Dictionary=row.duplicate()
				op.route=row
				op.action="sp4_mob_attack"
				opts.append(op)
			optional=true
			hint="助国：你可对指定目标使用一张杀"
	F.ask(sim,f,who,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var t:=int(o.target)
	var id:=int(o.card)
	var owner:=int(f.source)
	match String(o.action):
		"pass":F.close(sim)
		"sp4_mob_toggle","sp4_mob_aid_card":
			var v:=t if o.action=="sp4_mob_toggle" else id
			if v in f.picked:f.picked.erase(v)
			else:f.picked.append(v)
		"sp4_mob_commit":
			if f.step=="setup":
				F.close(sim)
				var marks:Array=[a]+f.picked
				var n:=0
				for seat:int in marks:n=maxi(n,int(sim._players[seat].hp))
				sim._players[a].b4_circle=marks
				sim._players[a].b4_circle_bonus=mini(5,n)
				L.skill(sim,a,CIRCLE)
				sim._emit("skill_mark",{"actor":a,"skill":CIRCLE,"targets":marks,"amount":mini(5,n)})
			else:
				f.picked.sort_custom(func(i:int,j:int)->bool:return sim._seat_delta(a,i)<sim._seat_delta(a,j))
				f.step="call_reply"
		"sp4_mob_inherit":
			f.step="resume"
			var pool:=_basic_discard(sim)
			if not pool.is_empty():
				L.skill(sim,a,CIRCLE)
				D.gain(sim,t,[pool[sim._rng.pick(pool.size())]],CIRCLE,true)
		"sp4_mob_start":
			L.skill(sim,a,String(f.effect))
			if f.step=="aid":
				sim._players[a].b4_aid_round=sim._round
				f.step="aid_pay"
				return
			var hand:Array=sim._players[a].hand.duplicate()
			if f.step=="purge":D.reveal(sim,a,PURGE,hand)
			f.paid=0
			f.picked=[]
			var pay:Array=hand.filter(func(k:int)->bool:return k in F.payables(sim,a) and G.AE.payable(sim,a,k) and (f.step=="call" or Front._physical(sim,a,k)=="sha"))
			sim._native_move_begin(a)
			for k:int in pay:
				sim._discard_held(a,k,String(f.effect))
				if k not in sim._players[a].hand:f.paid+=1
			sim._native_move_end()
			f.step="call_seats" if f.step=="call" else "purge_peer"
		"sp4_mob_purge_peer":f.peer=t;f.step="purge_reply"
		"sp4_mob_hurt":
			f.step="drop"
			f.who=a
			f.left=int(f.paid)
			f.hand_only=false
			f.after="done"
			F.damage(sim,owner,a,PURGE)
		"sp4_mob_replenish":
			F.close(sim)
			if live(sim,owner):
				sim._heal(owner,owner,PURGE)
				sim._draw(owner,int(f.paid),[],PURGE)
		"sp4_mob_drop":
			sim._discard_held(a,id,String(f.effect))
			if id not in L.he(sim,a):
				f.left-=1
				if f.after=="board":f.paid+=1
		"sp4_mob_board":
			sim._remove_zone_card(t,o.route,ICE,a)
			f.used.append(t)
			f.paid-=1
			if int(f.paid)<=0:F.close(sim)
		"sp4_mob_give_sha":
			f.picked.pop_front()
			D.reveal(sim,a,CALL,[id])
			G.send(sim,a,owner,[id],CALL)
		"sp4_mob_lose":
			f.picked.pop_front()
			F.L.CV.lose_hp(sim,a,1,CALL)
		"sp4_mob_pair":
			F.close(sim)
			if G.send(sim,a,t,f.picked,AID)<2 and live(sim,t):sim._heal(owner,t,AID)
		"sp4_mob_heal":F.close(sim);sim._heal(owner,int(f.peer),AID)
		"sp4_mob_foe":f.foe=t;f.step="attack"
		"sp4_mob_attack":F.close(sim);sim._native_sp_timed_sha(a,int(f.foe),o.route)
