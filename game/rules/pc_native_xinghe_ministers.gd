extends RefCounted
## 原生 1256/1257、1295/1296。选项历史按发动者×伤者保存；得牌和弃牌保留真正的区域／实体编号。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "b5_xinghe_ministers"
const ASK := "pc_native_xinghe5_minister_choice"
const PLAY := "pc_native_xinghe5_minister_play"
const PAN := "xinghe_panxiang"
const CHEN := "xinghe_chenjie"
const BEI := "xinghe_beini"
const DING := "xinghe_dingfa"

static func damage(sim,h:Dictionary)->bool:
	var t:=int(h.target)
	if int(h.get("amount",1))<=0 or not sim._present(t):return false
	for a:int in L.seats(sim,sim._active):
		if not sim._has_skill(a,PAN) or a in h.get("b12_pan_asked",[]):continue
		if not h.has("b12_pan_asked"):h.b12_pan_asked=[]
		h.b12_pan_asked.append(a)
		F.start(sim,FRAME,a,PAN,"adjust",{"target":t,"from_seat":int(h.source),"ref":int(h.id)});return true
	return false

static func death(sim,killer:int,t:int,reason:String)->bool:
	if reason=="possession":return false
	var departed:Dictionary=sim._players[t]
	for a:int in L.seats(sim,t,false):
		if not sim._has_skill(a,PAN) or not sim._has_skill(a,CHEN) or not sim._players[a].get("b12_pan",{}).has(t) or a in departed.get("b12_chen_seen",[]):continue
		if not departed.has("b12_chen_seen"):departed.b12_chen_seen=[]
		departed.b12_chen_seen.append(a)
		F.start(sim,FRAME,a,CHEN,"chen_discard",{"target":t,"killer":killer,"reason":reason});return true
	return false

static func loss(sim,a:int,ids:Array)->void:
	if a==sim._active and sim._has_skill(a,DING):sim._hero_turn.b12_ding_lost=int(sim._hero_turn.get("b12_ding_lost",0))+ids.size()

static func _bei_targets(sim,a:int)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:return sim._players[t].hp>=sim._players[a].hp)

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,BEI) and sim._players[a].get("b12_bei_epoch",-1)!=F.epoch(sim) and not _bei_targets(sim,a).is_empty():
		opts.append(F.root(sim,PLAY,BEI,"悖逆：指定一名体力不低于自己的其他角色"))

static func play(sim,a:int)->void:
	F.start(sim,FRAME,a,BEI,"bei_peer")

static func _can_sha(sim,a:int,t:int)->bool:
	return sim._present(a) and sim._present(t) and not sim._native_no_more_uses(a) and not sim._native_sha_forbidden(a) and sim._sha_in_range(a,t,sim._equipment(a,"weapon"),false,false,true) and sim._native_target_allowed(a,t,"sha")

# Acquire: ej/hej depending on the originating skill. Discard: HE; own hand is visible only to its decision owner.
static func zones(sim,a:int,t:int,key:String,act:String,area:String)->Array[Dictionary]:
	var opts:Array[Dictionary]=[]
	if not sim._present(t):return opts
	for z:Dictionary in sim._zone_choices(t,"j" in area,a):
		if z.action=="hidden":
			if "h" not in area:continue
			if a==t and act=="b12_ding_drop":
				for id:int in sim._native_sp_discard_cards(t,sim._players[t].hand):opts.append(F.card_option(sim,{"effect":key},act,id))
				continue
		elif z.action!="remove_judgment":
			if "e" not in area or not sim.AE.payable(sim,t,int(z.card)):continue
		var opt:Dictionary=sim._opt(act,int(z.card),t,key,key)
		opt.zone=z
		opt.label="一张暗手牌" if z.action=="hidden" else F.C.card_name(String(z.effective))
		opts.append(opt)
	return opts

static func discard_end(sim,a:int)->bool:
	if sim._hero_turn.get("b12_ding_lost",0)<4 or not sim._has_skill(a,DING) or sim._players[a].get("b12_ding_epoch",-1)==F.epoch(sim):return false
	sim._players[a].b12_ding_epoch=F.epoch(sim)
	F.start(sim,FRAME,a,DING,"ding_offer");return true

static func _seats_to_discard(sim,a:int)->Array:
	return L.seats(sim,a).filter(func(t:int)->bool:return not zones(sim,a,t,DING,"b12_ding_drop","he").is_empty())

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var opts:Array[Dictionary]=[]
	if f.step=="chen_resume":
		F.close(sim);sim._after_death_skills(int(f.killer),t,String(f.reason));return
	if not sim._present(a):
		if f.effect==CHEN:f.step="chen_resume"
		else:F.close(sim)
		return
	match String(f.step):
		"adjust":
			var last:=int(sim._players[a].get("b12_pan",{}).get(t,0))
			if last!=1:opts.append(F.choice(sim,f,"b12_pan_less","伤害减一；有来源时其摸两张",-1,t))
			if last!=2:opts.append(F.choice(sim,f,"b12_pan_more","伤害加一；受伤角色摸三张",-1,t))
			F.ask(sim,f,a,opts,true,ASK,"蹒襄：不能选择你上次对这名角色执行的选项")
		"chen_discard":
			f.step="chen_draw";sim._emit("skill",{"actor":a,"target":t,"skill":CHEN});sim._native_move_begin()
			for id:int in F.payables(sim,a):sim._discard_held(a,id,CHEN)
			for row:Dictionary in sim._players[a].judgment.duplicate():sim._remove_judgment(a,int(row.id),CHEN,a)
			sim._native_move_end()
		"chen_draw":
			f.step="chen_resume";sim._draw(a,4,[],CHEN)
		"bei_peer":
			for other:int in _bei_targets(sim,a):opts.append(F.peer_option(sim,f,"b12_bei_peer",other))
			F.ask(sim,f,a,opts,true,ASK,"悖逆：选择另一名角色")
		"who_draw":
			for seat:int in [a,t]:opts.append(F.peer_option(sim,f,"b12_bei_draw",seat))
			F.ask(sim,f,a,opts,true,ASK,"悖逆：选谁摸两张牌")
		"answer":
			var who:=int(f.other);var drawer:=int(f.drawer)
			if not sim._present(who) or not sim._present(drawer):F.close(sim);return
			if _can_sha(sim,who,drawer):opts.append(F.peer_option(sim,f,"b12_bei_sha",drawer))
			if not zones(sim,who,drawer,BEI,"b12_bei_take","ej").is_empty():opts.append(F.choice(sim,f,"b12_bei_gain","获得摸牌者装备区或判定区的一张牌"))
			F.ask(sim,f,who,opts,false,ASK,"悖逆：由未摸牌的角色选择")
		"gain":F.ask(sim,f,int(f.other),zones(sim,int(f.other),int(f.drawer),BEI,"b12_bei_take","ej"),false,ASK,"悖逆：不能获得其手牌")
		"ding_offer":
			if sim._players[a].hp<sim._players[a].max_hp:opts.append(F.choice(sim,f,"b12_ding_heal","回复一点体力"))
			for other:int in _seats_to_discard(sim,a):opts.append(F.peer_option(sim,f,"b12_ding_peer",other))
			F.ask(sim,f,a,opts,true,ASK,"定法：回复体力，或选择一名角色弃其至多两张牌")
		"discard":
			F.ask(sim,f,a,zones(sim,a,t,DING,"b12_ding_drop","he"),int(f.taken)>0,ASK,"定法：第一张之后可以停止")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	match String(o.action):
		"pass":F.close(sim)
		"b12_pan_less","b12_pan_more":
			F.close(sim)
			var h:Dictionary=sim._frames.back()
			if h.id!=f.ref:return
			var n:=1 if o.action=="b12_pan_less" else 2
			if not sim._players[a].has("b12_pan"):sim._players[a].b12_pan={}
			sim._players[a].b12_pan[t]=n
			sim._emit("skill",{"actor":a,"target":t,"skill":PAN,"native_sound_time":n})
			h.amount=int(h.get("amount",1))+(-1 if n==1 else 1)
			if h.amount<=0:h.step="b5_zhi_prevented";h.b5_prevent_key=PAN
			var recipient:=int(h.source) if n==1 else t
			if recipient>=0 and sim._present(recipient):sim._draw(recipient,2 if n==1 else 3,[],PAN)
		"b12_bei_peer":f.target=int(o.target);f.step="who_draw"
		"b12_bei_draw":
			sim._players[a].b12_bei_epoch=F.epoch(sim);f.drawer=int(o.target);f.other=t if f.drawer==a else a;f.step="answer"
			sim._emit("skill",{"actor":a,"target":t,"skill":BEI});sim._draw(int(f.drawer),2,[],BEI)
		"b12_bei_sha":
			var who:=int(f.other);var drawer:=int(f.drawer);F.close(sim)
			if _can_sha(sim,who,drawer):sim.Gear.begin_sha(sim,who,drawer,[],BEI,false,[],false,0,"",-1,{"sp4_virtual_sha":true,"b4_cast_nature":true,"b5_directed_owner":a})
		"b12_bei_gain":f.step="gain"
		"b12_bei_take":F.close(sim);sim._snatch_card(int(f.other),int(f.drawer),o.zone,BEI)
		"b12_ding_heal":F.close(sim);L.skill(sim,a,DING);sim._heal(a,a,DING)
		"b12_ding_peer":f.target=int(o.target);f.taken=0;f.step="discard";sim._emit("skill",{"actor":a,"target":int(o.target),"skill":DING})
		"b12_ding_drop":
			f.taken=int(f.taken)+1
			if f.taken>=2:F.close(sim)
			if o.has("zone"):sim._remove_zone_card(t,o.zone,DING,a)
			else:sim._discard_held(t,int(o.card),DING,false,false,a)

static func project(sim,a:int,state:Dictionary)->void:
	if sim._players[a].has("b12_pan"):state.panxiang=sim._players[a].b12_pan.duplicate()
