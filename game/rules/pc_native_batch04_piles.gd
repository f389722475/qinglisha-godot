extends RefCounted
## 马元义 (935–938), 钟会 (438–440), 曹真 (477). General piles are not hand cards.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const T := preload("res://rules/pc_native_turn_rules.gd")
const Cap := preload("res://rules/pc_native_divine_awakening_rules.gd")
const D := preload("res://rules/pc_native_yijiang_draw_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const FRAME := "b4_stored"
const ASK := "pc_native_sp4_piles_choice"
const PLAY := "pc_native_sp4_piles_play"
const JI := "sp4_jibing"
const WANG := "sp4_wangjing"
const MOU := "sp4_moucuan"
const HUO := "sp4_binghuo"
const JUDGE := "sp4_binghuo_judge"
const QUAN := "yj_quanji"
const JIE_QUAN := "jie5_quanji"
const ZI := "yj_zili"
const PAI := "yj_paiyi"
const SI := "yj_sidi"

static func _top(sim,a:int,key:String,n:int)->void:
	var ids:=L.pile(sim,a,key)
	var faces:Array=[]
	for i in n:
		var id:int=sim._pop_draw()
		if id<0:break
		ids.append(id)
		faces.append(sim._public_card(id))
	if not faces.is_empty():
		L._assign(sim,a,key,ids)
		L.pile_changed(sim,false)
		if key==SI and sim._native_reaction_hero_rules():
			sim._emit("skill",{"actor":a,"skill":SI,"native_sound_time":1})
		sim._emit("general_store",{"actor":a,"pile":key,"skill":key,"amount":faces.size(),"shown_cards":faces})

static func cleanup(sim,a:int)->void:
	for key:String in [JI,QUAN,SI]:
		var ids:=L.pile(sim,a,key)
		for id:int in ids:sim._to_discard(id)
		ids.clear()

static func consume(sim,a:int,id:int,key:String,to_discard:bool)->bool:
	var pile:=L.pile(sim,a,key)
	if id not in pile:return false
	pile.erase(id)
	if to_discard:sim._to_discard(id)
	sim._emit("general_take",{"actor":a,"pile":key,"skill":key,"shown":sim._public_card(id),"amount":1})
	L.pile_changed(sim,true)
	return true

static func draw_open(sim,a:int)->bool:
	if not sim._has_skill(a,JI) or sim._hero_turn.get("sp4_ji_draw",-1)==F.epoch(sim) or L.pile(sim,a,JI).size()>=D.groups(sim):return false
	sim._hero_turn.sp4_ji_draw=F.epoch(sim)
	F.start(sim,FRAME,a,JI,"army")
	return true

static func prepare(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,MOU) and not p.get("sp4_mou_woke",false) and L.pile(sim,a,JI).size()>=D.groups(sim):
		p.sp4_mou_woke=true
		L.skill(sim,a,MOU)
		Cap.max_hp(sim,a,-1,MOU)
		if sim._present(a):T.add_skill(sim,a,HUO,MOU)
		return true
	if sim._has_skill(a,ZI) and not p.get("yj4_zi_woke",false) and L.pile(sim,a,QUAN).size()>=3:
		p.yj4_zi_woke=true
		F.start(sim,FRAME,a,ZI,"awaken")
		return true
	return false

static func play_open(sim,a:int)->bool:
	var epoch:=F.epoch(sim)
	if sim._hero_turn.get("yj4_si_epoch",-1)!=epoch:
		sim._hero_turn.yj4_si_epoch=epoch
		sim._hero_turn.yj4_si_seen=[]
		sim._hero_turn.yj4_si_penalty=0
	var seen:Array=sim._hero_turn.yj4_si_seen
	for seat:int in L.seats(sim,a,false):
		if seat not in seen and sim._has_skill(seat,SI) and not L.pile(sim,seat,SI).is_empty():
			seen.append(seat)
			F.start(sim,FRAME,seat,SI,"block",{"target":a})
			return true
	return false

static func end_phase(sim,a:int)->bool:
	for seat:int in L.seats(sim,a):
		var p:Dictionary=sim._players[seat]
		if sim._has_skill(seat,HUO) and p.get("sp4_bing_used_turn",-1)==sim._turn and p.get("sp4_huo_phase",-1)!=F.epoch(sim):
			p.sp4_huo_phase=F.epoch(sim)
			F.start(sim,FRAME,seat,HUO,"judge")
			return true
	return false

static func jie_play_end(sim, a: int) -> bool:
	if not sim._has_skill(a, JIE_QUAN) or sim._hero_turn.get("b5_quan_phase", -1) == F.epoch(sim):return false
	sim._hero_turn.b5_quan_phase = F.epoch(sim)
	if sim._players[a].hand.size() <= int(sim._players[a].hp):return false
	F.start(sim, FRAME, a, JIE_QUAN, "quan_offer", {"left":1,"from_play_end":true})
	return true

static func after_damage(sim,f:Dictionary)->bool:
	var t:=int(f.target)
	if not sim._present(t):return false
	for key: String in [QUAN, JIE_QUAN]:
		if key == JIE_QUAN and not sim._native_batch05():continue
		var flag := "yj4_quan_offered" if key == QUAN else "b5_quan_offered"
		if not sim._has_skill(t, key) or f.get(flag, false):continue
		f[flag] = true
		F.start(sim,FRAME,t,key,"quan_offer",{"left":int(f.sp4_damage_committed)})
		return true
	return false

static func hand_bonus(sim,a:int)->int:
	return L.pile(sim,a,QUAN).size() if sim._has_skill(a,QUAN) or (sim._native_batch05() and sim._has_skill(a,JIE_QUAN)) else 0

static func sha_penalty(sim,a:int)->int:
	return int(sim._hero_turn.get("yj4_si_penalty",0)) if a==sim._active and sim._hero_turn.get("yj4_si_epoch",-1)==F.epoch(sim) else 0

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,PAI) and sim._hero_turn.get("yj4_pai_epoch",-1)!=F.epoch(sim) and not L.pile(sim,a,QUAN).is_empty():
		opts.append(F.root(sim,PLAY,PAI,"发动排异"))
	if sim._has_skill(a,JI) and not sim._native_sha_forbidden(a) and not sim._native_no_more_uses(a):
		var weapon:String=sim._equipment(a,"weapon")
		var limit:bool=sim._sha_used>=sim._standard_sha_limit(a,weapon) and not sim._native_unlimited_sha(a) and not sim._native_shi_free_count(a) and weapon not in ["zhuge",C.Midautumn.CROSSBOW]
		for id:int in L.pile(sim,a,JI):
			if sim._native_material_allowed(a,id):
				Gear.play_sha_options(sim,opts,a,id,JI,weapon,false,limit)

static func responses(sim,a:int,card:String,opts:Array[Dictionary],using_card:bool)->void:
	if card not in ["sha","shan"] or not sim._has_skill(a,JI):return
	for id:int in L.pile(sim,a,JI):
		if not sim._native_material_allowed(a,id,using_card):continue
		var o:Dictionary=sim._sha_option("respond",id,-1,JI,a) if card=="sha" else sim._opt("respond",id,-1,card,JI)
		o.shown=sim._public_card(id)
		o.label="集兵 · "+("杀" if card=="sha" else "闪")+"（"+C.card_name(sim._cards[id].type)+"）"
		opts.append(o)

static func _queue(sim,row:Dictionary)->void:
	var q:Array=sim._v5_state.get("sp4_pile_events",[])
	q.append(row)
	sim._v5_state.sp4_pile_events=q

static func observe(sim,kind:String,event:Dictionary)->void:
	if kind not in ["use","respond"]:return
	var actor:=int(event.get("actor",-1))
	if actor<0:return
	if event.get("skill_form","")==JI:
		sim._players[actor].sp4_bing_used_turn=sim._turn
		var who:=int(event.get("target",-1))
		if event.get("targets",[]).size()>0:who=int(event.targets[0])
		if who>=0 and sim._present(who) and sim._has_skill(actor,WANG) and L.seats(sim,actor).all(func(t:int)->bool:return int(sim._players[t].hp)<=int(sim._players[who].hp)):
			_queue(sim,{"owner":actor,"skill":WANG})
	if event.get("card","")=="shan":
		for owner:int in L.seats(sim,sim._active):
			if sim._has_skill(owner,SI) and (owner==actor or owner==sim._active):_queue(sim,{"owner":owner,"skill":SI})

static func flush(sim)->bool:
	var q:Array=sim._v5_state.get("sp4_pile_events",[])
	while not q.is_empty():
		var e:Dictionary=q.pop_front()
		var a:=int(e.owner)
		if not sim._present(a) or not sim._has_skill(a,e.skill):continue
		if e.skill==WANG:
			L.skill(sim,a,WANG)
			sim._draw(a,1)
		else:F.start(sim,FRAME,a,SI,"store_top")
		return true
	return false

static func judged(sim,f:Dictionary,seat:int,id:int,taken:bool)->void:
	F.close(sim)
	if id<0:return
	var suit:=Wu.suit(sim,seat,id,true,true)
	sim._emit("judge",{"actor":seat,"effect":HUO,"shown":Wu.face(sim,seat,id,true)})
	if not taken:sim._to_discard(id,suit,true)
	if suit in ["spade","club"]:F.damage(sim,int(f.source),seat,HUO,"thunder")

static func open(sim,a:int)->void:
	F.start(sim,FRAME,a,PAI,"pai_card")

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):
		F.close(sim)
		return
	var opts:Array[Dictionary]=[]
	var optional:=true
	var tip:=""
	match String(f.step):
		"army":opts.append(F.choice(sim,f,"sp4_bing_store","改为把牌堆顶两张牌置为兵"))
		"store_top":opts.append(F.choice(sim,f,"yj4_si_store","将牌堆顶一张牌置为司敌"))
		"block","pai_card":
			for id:int in L.pile(sim,a,SI if f.step=="block" else QUAN):
				opts.append(F.card_option(sim,f,"yj4_si_block" if f.step=="block" else "yj4_pai_card",id))
		"judge","pai_peer":
			for seat:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"sp4_bing_judge" if f.step=="judge" else "yj4_pai_peer",seat))
		"quan_offer":
			if int(f.left)<=0:
				F.close(sim)
				return
			opts.append(F.choice(sim,f,"yj4_quan_draw","摸一张牌，然后置一张手牌为权"))
			opts.append(F.choice(sim,f,"yj4_quan_skip","放弃本次权计" if f.get("from_play_end", false) else "放弃这一点伤害的权计"))
			optional=false
		"quan_park":
			for id:int in sim._players[a].hand:opts.append(F.card_option(sim,f,"yj4_quan_store",id))
			if opts.is_empty():
				f.step="quan_offer"
				return
			optional=false
		"awaken":
			opts.append(F.choice(sim,f,"yj4_zi_draw","摸两张牌"))
			if sim._can_recover(a):opts.append(F.choice(sim,f,"yj4_zi_heal","回复1点体力"))
			optional=false
	F.ask(sim,f,a,opts,optional,ASK,tip)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	match String(op.action):
		"pass":F.close(sim)
		"sp4_bing_store":
			F.close(sim)
			_top(sim,a,JI,2)
			sim._hero_turn.v4_draw_done=true
			sim._native_yj4_replaced_draw(a)
		"yj4_si_store":
			F.close(sim)
			_top(sim,a,SI,1)
		"yj4_si_block":
			F.close(sim)
			if consume(sim,a,int(op.card),SI,true):
				if sim._native_reaction_hero_rules():
					sim._emit("skill",{"actor":a,"target":f.target,"skill":SI,"native_sound_time":2})
				sim._hero_turn.yj4_si_penalty=int(sim._hero_turn.get("yj4_si_penalty",0))+1
		"yj4_quan_draw","yj4_quan_skip":
			f.left=int(f.left)-1
			if op.action=="yj4_quan_draw":
				if sim._native_batch05():L.skill(sim, a, String(f.effect))
				f.step="quan_park"
				sim._draw(a,1)
		"yj4_quan_store":
			L._park(sim,a,QUAN,[int(op.card)],a,String(f.effect))
			f.step="quan_offer"
		"yj4_zi_draw","yj4_zi_heal":
			F.close(sim)
			L.skill(sim,a,ZI)
			if op.action=="yj4_zi_heal":sim._heal(a,a,ZI)
			else:sim._draw(a,2)
			Cap.max_hp(sim,a,-1,ZI)
			if sim._present(a):T.add_skill(sim,a,PAI,ZI)
		"yj4_pai_card":
			f.picked=int(op.card)
			f.step="pai_peer"
		"yj4_pai_peer":
			F.close(sim)
			var t:=int(op.target)
			sim._hero_turn.yj4_pai_epoch=F.epoch(sim)
			if not consume(sim,a,int(f.picked),QUAN,true):return
			# Only after committing the physical 权, not when opening/cancelling the selector.
			# Keep previous replay revisions frozen.
			if sim._native_batch05():L.skill(sim,a,PAI)
			sim._draw(t,2)
			if sim._players[t].hand.size()>sim._players[a].hand.size():F.damage(sim,a,t,PAI)
		"sp4_bing_judge":
			f.step="judging"
			f.target=int(op.target)
			if sim._native_succession_hero_rules():L.skill(sim,a,HUO)
			sim._begin_variant_judge(int(op.target),JUDGE)
