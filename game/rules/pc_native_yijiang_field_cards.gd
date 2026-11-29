extends RefCounted
## PC 一将成名：只搬运实际存在的牌。判定结果、判定区里的延时牌、响应牌分别处理。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const S := preload("res://rules/pc_native_batch04_stratagems.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Frame := preload("res://rules/pc_native_batch04_sha_windows.gd")
const R := preload("res://rules/pc_native_reaction_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Zhao := preload("res://rules/pc_native_shi_zhaoyun_rules.gd")
const FRAME := "b4_field_cards"
const ASK := "pc_native_yj4_field_card_ask"
const PLAY := "pc_native_yj4_field_card_play"
const WINE := "yj_jiushi"
const DX_WINE := "dx_jiushi"
const JIE_WINE := "jie_yj_jiushi"
const CHENG := "jie_yj_chengzhang"
const BLOSSOM := "yj_luoying"
const REVERSE := "yj_xiansi"
const SUPPLY := "yj_shenduan"
const RAID := "yj_yonglue"
const PILE := "逆"

static func has(sim,a:int,k:String)->bool:
	return a>=0 and a<sim._seat_count and sim._present(a) and sim._has_skill(a,k)

static func _job(sim,a:int,k:String,id:int)->void:
	var q:Array=sim._v5_state.get("b4_field_queue",[])
	q.append({"seat":a,"ability":k,"face":id})
	sim._v5_state.b4_field_queue=q

static func _is_loss(reason:String)->bool:
	return reason not in ["","replace","death","death_judge","possession","recast"]

static func petals(sim,owner:int,id:int,suit:String)->void:
	if id<0 or id not in sim._discard or suit!="club":return
	for a:int in L.seats(sim,sim._active):
		if a!=owner and has(sim,a,BLOSSOM):_job(sim,a,BLOSSOM,id)

static func discarded(sim,a:int,id:int,face:Dictionary,reason:String)->void:
	if id not in sim._discard or not _is_loss(reason):return
	var suit:=String(face.suit)
	if suit in ["spade","club"] and F.Cat.category(String(face.type))==0 and has(sim,a,SUPPLY):_job(sim,a,SUPPLY,id)
	petals(sim,a,id,suit)

static func _supply_targets(sim,a:int,id:int)->Array:
	if sim._native_no_more_uses(a):return []
	return L.seats(sim,a,false).filter(func(t:int)->bool:
		var op:Dictionary=sim._opt("use",id,t,"bingliang",SUPPLY)
		op.materials=[id]
		return sim._can_place_judgment(a,sim._players[t],"bingliang",true) and sim._native_target_allowed(a,t,"bingliang",true) and sim._native_play_allowed(a,op))

static func flush(sim)->bool:
	# Process competing claimants in order; never put a second claimant above a still-unanswered first claimant.
	for open:Dictionary in sim._frames:
		if open.kind==FRAME and open.get("claim",false):return false
	var q:Array=sim._v5_state.get("b4_field_queue",[])
	while not q.is_empty():
		var row:Dictionary=q.pop_front()
		var a:=int(row.seat)
		var id:=int(row.face)
		var k:=String(row.ability)
		if not has(sim,a,k) or id not in sim._discard:continue
		if k==SUPPLY and _supply_targets(sim,a,id).is_empty():continue
		F.start(sim,FRAME,a,k,"petal" if k==BLOSSOM else "supply",{"face":id,"claim":true})
		return true
	return false

static func _zones(sim,f:Dictionary,a:int,t:int)->Array[Dictionary]:
	var opts:Array[Dictionary]=[]
	for z:Dictionary in sim._zone_choices(t,false,a):
		if z.action=="hidden":
			var ids:=G.transferable(sim,t,true)
			if t==a:
				for id:int in ids:
					var mine:=F.card_option(sim,f,"yj4_field_take",id)
					mine.zone="own_hand"
					mine.target=t
					opts.append(mine)
			elif not ids.is_empty():
				var hidden:=F.choice(sim,f,"yj4_field_take","一张暗手牌",-1,t)
				hidden.zone="hidden"
				opts.append(hidden)
		elif G.AE.payable(sim,t,int(z.card)):
			var gear:=F.card_option(sim,f,"yj4_field_take",int(z.card))
			gear.zone=z.action
			gear.target=t
			opts.append(gear)
	return opts

static func prepare(sim,a:int)->bool:
	if not has(sim,a,REVERSE) or sim._hero_turn.get("b4_reverse_prepare",-1)==F.epoch(sim):return false
	sim._hero_turn.b4_reverse_prepare=F.epoch(sim)
	if not L.seats(sim,a).any(func(t:int)->bool:return not G.transferable(sim,t).is_empty()):return false
	F.start(sim,FRAME,a,REVERSE,"seats",{"picked":[]})
	return true

static func judge_open(sim,t:int)->bool:
	for a:int in L.seats(sim,t,false):
		if not has(sim,a,RAID) or sim._hero_turn.get("b4_yong_"+str(a),-1)==F.epoch(sim):continue
		sim._hero_turn["b4_yong_"+str(a)]=F.epoch(sim)
		if sim._players[t].judgment.is_empty() or not sim._native_attack_contains(a,t,sim._distance(a,t)<=sim._attack_reach(a,sim._equipment(a,"weapon"))):continue
		F.start(sim,FRAME,a,RAID,"raid",{"peer":t})
		return true
	return false

static func _wine_ok(sim,a:int,rescue:bool,key:=WINE)->bool:
	if not sim._pc_wine or not has(sim,a,key) or sim._players[a].get("hero_face_down",false) or sim._native_no_more_uses(a):return false
	return sim._native_play_allowed(a,sim._opt("use",-1,a,"jiu",key)) and (rescue or not sim._wine_used or sim._native_shi_free_count(a) or sim._native_sp_unrestricted(a,a,"jiu") or Zhao.unlimited(sim,a))

static func wine_option(sim,a:int,rescue:bool,opts:Array[Dictionary])->void:
	for key:String in ([WINE,DX_WINE,JIE_WINE] if sim._native_batch05() else [WINE]):
		if not _wine_ok(sim,a,rescue,key):continue
		var op:Dictionary=sim._opt(PLAY,-1,a,"jiu",key)
		op.label="酒诗：翻面，视为对自己使用酒"
		opts.append(op)

static func _reverse_ok(sim,a:int,t:int)->bool:
	return a!=t and has(sim,t,REVERSE) and L.pile(sim,t,PILE).size()>=2 and not sim._native_no_more_uses(a) and not sim._native_sha_forbidden(a) and not sim._native_blocked_target(t,"sha") and sim._native_play_allowed(a,sim._opt("use",-1,t,"sha",REVERSE))

static func response(sim,a:int,t:int,opts:Array[Dictionary])->void:
	if t>=0 and _reverse_ok(sim,a,t):
		var op:Dictionary=sim._opt("respond",-1,t,"sha",REVERSE)
		op.materials=[]
		op.label="陷嗣：移去对方的两张逆，对其使用普通杀"
		opts.append(op)

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	wine_option(sim,a,false,opts)
	var w:String=sim._equipment(a,"weapon")
	for t:int in L.seats(sim,a,false):
		if _reverse_ok(sim,a,t) and sim._native_free_sha(a,t,w) and sim._sha_in_range(a,t,w):
			var op:Dictionary=sim._opt(PLAY,-1,t,"sha",REVERSE)
			op.label="陷嗣：移去两张逆，对其使用普通杀"
			opts.append(op)

static func wine(sim,a:int,rescue:bool,key:=WINE)->void:
	if not _wine_ok(sim,a,rescue,key):return
	if rescue and not sim._frames.is_empty():
		var parent:=Frame._frame(sim,int(sim._frames.back().parent))
		if parent.get("kind","")=="damage" and int(parent.target)==a:parent["b4_wine_here" if key==WINE else key+"_here"]=true
	L.skill(sim,a,key)
	R._flip(sim,a,key)
	sim._new_frame("card",{"source":a,"target":a,"effect":"jiu","material":-1,"wine_rescue":rescue})
	sim._emit("use",{"actor":a,"target":a,"card":"jiu","virtual":true,"skill_form":key,"materials":[],"wine_rescue":rescue})

static func after_damage(sim,f:Dictionary)->bool:
	var a:=int(f.target)
	for key:String in ([WINE,DX_WINE,JIE_WINE] if sim._native_batch05() else [WINE]):
		var stamp:="b4_wine_checked" if key==WINE else key+"_checked"
		if f.get(stamp,false) or (key!=WINE and not has(sim,a,key)):continue
		f[stamp]=true
		if not has(sim,a,key) or not sim._players[a].get("hero_face_down",false) or f.get("b4_wine_here" if key==WINE else key+"_here",false):continue
		F.start(sim,FRAME,a,key,"stand")
		return true
	return false

static func cheng_damage(sim,source:int,target:int,amount:int)->void:
	for seat:int in [source,target]:
		if seat<0 or not sim._present(seat) or not sim._has_skill(seat,CHENG,true):continue
		var p:Dictionary=sim._players[seat]
		if not p.get("jie_cheng_spent",false):p.jie_wine_total=int(p.get("jie_wine_total",0))+amount

static func cheng_prepare(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	if not has(sim,a,CHENG) or p.get("jie_cheng_spent",false) or int(p.get("jie_wine_total",0))<7:return
	p.jie_cheng_spent=true
	L.skill(sim,a,CHENG);sim._heal(a,a,CHENG);sim._draw(a,1,[],CHENG)
	p.jie_wine_awake=true
	sim._emit("skill_status",{"actor":a,"skill":JIE_WINE,"level":2,"origin":CHENG})

static func jie_turned(sim,a:int)->void:
	if has(sim,a,JIE_WINE) and sim._players[a].get("jie_wine_awake",false):F.random_deck(sim,a,1,JIE_WINE)

static func reserve(sim,a:int,t:int,counted:bool,targets:Array,bonus:int,fields:Dictionary)->void:
	# A global choice to use a Sha against Liu Feng is never a legal Sha *response* to a Duel.
	if not _reverse_ok(sim,a,t):return
	var pool:Array=L.pile(sim,t,PILE)
	var args:={"peer":t,"counted":counted,"targets":targets.duplicate(),"bonus":bonus,"fields":fields.duplicate(),"picked":[]}
	if pool.size()==2:
		_pay(sim,a,args,pool.duplicate())
		return
	F.start(sim,FRAME,a,REVERSE,"pay",args)

static func _pay(sim,a:int,f:Dictionary,ids:Array)->void:
	var t:=int(f.peer)
	var left:=L.pile(sim,t,PILE)
	if ids.size()!=2 or ids[0]==ids[1] or not ids.all(func(id:int)->bool:return id in left) or not _reverse_ok(sim,a,t):return
	var faces:=D.faces(sim,ids)
	for id:int in ids:
		left.erase(id)
		sim._to_discard(id)
	L.pile_changed(sim,false)
	L.skill(sim,t,REVERSE)
	sim._emit("general_remove",{"actor":a,"target":t,"skill":REVERSE,"pile":PILE,"shown_cards":faces})
	var flags:Dictionary=f.fields.duplicate()
	flags.b4_reverse_paid=true
	flags.sp4_virtual_sha=true
	Gear.begin_sha(sim,a,t,[],REVERSE,bool(f.counted),f.targets,false,int(f.bonus),"",-1,flags)

static func finished(sim,card:Dictionary)->void:
	if card.get("b4_yong_sha",false) and int(card.get("sp4_dealt",0))==0 and sim._present(int(card.source)):
		sim._draw(int(card.source),1,[],RAID)

static func cleanup(sim,a:int)->void:
	var ids:=L.pile(sim,a,PILE)
	for id:int in ids.duplicate():
		ids.erase(id)
		sim._to_discard(id)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):
		F.close(sim)
		return
	var opts:Array[Dictionary]=[]
	var optional:=true
	var hint:=""
	match String(f.step):
		"petal":
			if int(f.face) in sim._discard:opts.append(F.card_option(sim,f,"yj4_field_petal",int(f.face)))
			hint="落英：可获得这张进入弃牌堆的梅花牌"
		"supply":
			if int(f.face) in sim._discard:
				for t:int in _supply_targets(sim,a,int(f.face)):opts.append(F.peer_option(sim,f,"yj4_field_supply",t))
			hint="慎断：可将此黑色基本牌作为兵粮寸断使用（不限距离）"
		"stand":
			opts.append(F.choice(sim,f,"yj4_field_stand","酒诗：将武将牌翻至正面"))
			hint="酒诗"
		"seats":
			for t:int in L.seats(sim,a):
				if not _zones(sim,f,a,t).is_empty() and (t in f.picked or f.picked.size()<2):
					var op:=F.peer_option(sim,f,"yj4_field_peer",t)
					op.selected=t in f.picked
					opts.append(op)
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"yj4_field_collect","陷嗣：置为逆"))
			hint="陷嗣：选择至多两名角色"
		"collect":
			while not f.picked.is_empty():
				var t:=int(f.picked[0])
				if sim._present(t):opts=_zones(sim,f,a,t)
				if not opts.is_empty():break
				f.picked.pop_front()
			optional=false
			hint="陷嗣：选择置于武将牌上的一张牌"
		"pay":
			var pool:=L.pile(sim,int(f.peer),PILE)
			if not _reverse_ok(sim,a,int(f.peer)):
				F.close(sim)
				return
			for id:int in pool:
				if f.picked.size()<2 or id in f.picked:
					var op:=F.card_option(sim,f,"yj4_field_cost",id)
					op.selected=id in f.picked
					opts.append(op)
			if f.picked.size()==2:opts.append(F.choice(sim,f,"yj4_field_strike","移去所选两张逆，使用杀"))
			hint="选择两张逆"
			optional=false
		"raid":
			for je:Dictionary in sim._players[int(f.peer)].judgment:
				var op:=F.card_option(sim,f,"yj4_field_raid",int(je.id))
				op.target=int(f.peer)
				op.label="勇略：弃置 "+F.C.card_name(sim._pending_effect(je))
				opts.append(op)
			hint="勇略：弃置其判定区的一张牌，然后视为对其使用普通杀"
	F.ask(sim,f,a,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var id:=int(o.card)
	var t:=int(o.target)
	match String(o.action):
		"pass":F.close(sim)
		"yj4_field_petal":
			F.close(sim)
			if id in sim._discard:
				L.skill(sim,a,BLOSSOM)
				D.gain(sim,a,[id],BLOSSOM,true)
		"yj4_field_supply":
			F.close(sim)
			id=int(f.face)
			if id in sim._discard and t in _supply_targets(sim,a,id):
				sim._discard.erase(id)
				sim._ordering.append(id)
				sim._play_card(a,t,id,"bingliang",SUPPLY,-1,false,[],false,true)
		"yj4_field_stand":
			F.close(sim)
			if sim._players[a].get("hero_face_down",false):
				L.skill(sim,a,String(f.effect))
				R._flip(sim,a,String(f.effect))
				# Level one grants a trick here ONLY: never on the initial wine flip or another skill's flip.
				if f.effect==JIE_WINE and not sim._players[a].get("jie_wine_awake",false):F.random_deck(sim,a,1,JIE_WINE)
		"yj4_field_peer","yj4_field_cost":
			var value:=t if o.action=="yj4_field_peer" else id
			if value in f.picked:f.picked.erase(value)
			elif f.picked.size()<2:f.picked.append(value)
		"yj4_field_collect":
			f.step="collect"
			L.skill(sim,a,REVERSE)
		"yj4_field_take":
			t=int(f.picked.pop_front())
			if o.zone=="hidden":
				var legal:=G.transferable(sim,t,true)
				id=-1 if legal.is_empty() else int(legal[sim._rng.pick(legal.size())])
			elif o.zone!="own_hand":id=S._material(sim,t,o)
			if id in G.transferable(sim,t):
				sim._native_move_begin(t)
				var lion:bool=sim._take(t,id,true)
				var pile:=L.pile(sim,a,PILE)
				pile.append(id)
				L._assign(sim,a,PILE,pile)
				sim._native_move_end()
				L.pile_changed(sim,true)
				sim._emit("general_store",{"actor":a,"target":t,"skill":REVERSE,"pile":PILE,"shown_cards":D.faces(sim,[id])})
				if lion:sim._heal(t,t,"baiyin")
		"yj4_field_strike":
			F.close(sim)
			_pay(sim,a,f,f.picked)
		"yj4_field_raid":
			F.close(sim)
			if not sim._players[t].judgment.any(func(je:Dictionary)->bool:return int(je.id)==id):return
			L.skill(sim,a,RAID)
			sim._remove_judgment(t,id,RAID,a)
			if not sim._native_blocked_target(t,"sha") and sim._native_target_allowed(a,t,"sha") and not sim._native_no_more_uses(a):
				Gear.begin_sha(sim,a,t,[],RAID,false,[],false,0,"",-1,{"b4_yong_sha":true,"sp4_virtual_sha":true})
