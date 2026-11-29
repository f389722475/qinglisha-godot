extends RefCounted
## Separate the declaration of one Sha, the resolution of each target, and damage from that particular use.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Life := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b4_native_sha_windows"
const ASK := "pc_native_sp4_sha_window"
const PLAY := "pc_native_sp4_pingtao"
const LONG := "yj_longyin"
const CUI := "sp4_cuijin"
const PING := "jsrg_pingtao"
const JUE := "jsrg_juelie"
const ZHEN := "jsrg_zhenqiao"
const SHAN := "jsrg_jishan"
const FU := "jsrg_fuzhen"

static func _legal(sim,a:int,t:int)->bool:
	return a!=t and sim._present(a) and sim._present(t) and sim._native_sp_raid_target_ok(a,t)

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if not sim._has_skill(a,PING) or sim._hero_turn.get("sp4_ping_used",-1)==F.epoch(sim):return
	for t:int in L.seats(sim,a,false):
		# The other seat may hand a card over even when a Sha is currently prohibited.
		var o:Dictionary=sim._opt(PLAY,-1,t,PING,PING)
		o.label="平讨："+String(sim._hero_profile(sim._players[t].hero).name)
		opts.append(o)

static func open(sim,a:int,t:int)->void:
	if not sim._present(t):return
	sim._hero_turn.sp4_ping_used=F.epoch(sim)
	L.skill(sim,a,PING)
	F.start(sim,FRAME,a,PING,"ping",{"target":t})

static func extra(sim,a:int)->int:
	return int(sim._hero_turn.get("sp4_ping_bonus",0)) if a==sim._active and sim._phase=="play" and sim._hero_turn.get("sp4_ping_epoch",-1)==F.epoch(sim) else 0

static func _seen(f:Dictionary,tag:String)->bool:
	if f.get(tag,false):return true
	f[tag]=true
	return false

static func at_use(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	for t:int in L.seats(sim,sim._active):
		for key:String in [LONG,CUI]:
			if not sim._has_skill(t,key) or _seen(f,key+"_"+str(t)):continue
			if key==LONG and (a!=sim._active or sim._phase!="play"):continue
			if key==CUI and a!=t and not sim._native_attack_contains(t,a,sim._distance(t,a)<=sim._attack_reach(t,sim._equipment(t,"weapon"))):continue
			if F.payables(sim,t).is_empty():continue
			F.start(sim,FRAME,t,key,"discard",{"caster":a,"ref":int(f.id)})
			return true
	return false

static func at_target(sim,f:Dictionary,t:int)->bool:
	var a:=int(f.source)
	if not sim._present(a) or not sim._present(t):return false
	if sim._has_skill(a,ZHEN) and not _seen(f,"sp4_zhen_checked") and int(sim._players[a].weapon)<0:
		f.sp4_repeat_due=true
		L.skill(sim,a,ZHEN)
	if not sim._has_skill(a,JUE) or _seen(f,"sp4_jue_index_"+str(f.declare_index)) or F.payables(sim,a).is_empty():return false
	F.start(sim,FRAME,a,JUE,"discard",{"target":t,"ref":int(f.id)})
	return true

static func repeat_effect(sim,f:Dictionary)->void:
	if int(f.index)<f.sha_targets.size() or not f.get("sp4_repeat_due",false):return
	f.sp4_repeat_due=false
	f.sp4_repeating=true
	# Do not play/consume the physical card a second time or re-open target declaration skills.
	f.index=0
	sim._emit("card_effect_repeat",{"actor":f.source,"card":"sha","skill":ZHEN,"targets":f.sha_targets.duplicate()})

static func prepare(sim,a:int)->bool:
	if not sim._has_skill(a,FU) or sim._hero_turn.get("sp4_fu_prep",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_fu_prep=F.epoch(sim)
	if not L.seats(sim,a,false).any(func(t:int)->bool:return _legal(sim,a,t)):return false
	F.start(sim,FRAME,a,FU,"fu_targets",{"picked":[]})
	return true

static func _frame(sim,id:int)->Dictionary:
	for f:Dictionary in sim._frames:
		if int(f.id)==id:return f
	return {}

static func _smallest(sim,a:int,health:bool)->bool:
	var n:int=sim._players[a].hp if health else sim._players[a].hand.size()
	for t:int in L.seats(sim,a,false):
		var k:int=sim._players[t].hp if health else sim._players[t].hand.size()
		if k<n:return false
	return true

static func outgoing(sim,f:Dictionary)->void:
	if not f.has("sp4_sha_ref") or f.has("chain_from") or _seen(f,"sp4_sha_adjusted"):return
	var parent:=_frame(sim,int(f.sp4_sha_ref))
	if parent.is_empty():return
	var a:=int(f.source)
	# Chain damage uses the committed original amount. Never add the bonus twice.
	f.amount=int(f.get("amount",1))+parent.get("sp4_cui_owners",[]).size()
	if a==int(parent.source) and a>=0 and sim._present(a) and sim._has_skill(a,JUE) and (_smallest(sim,a,true) or _smallest(sim,a,false)):
		f.amount+=1
		L.skill(sim,a,JUE)

static func committed(sim,f:Dictionary,amount:int)->void:
	if not f.has("sp4_sha_ref") or amount<=0:return
	var card:=_frame(sim,int(f.sp4_sha_ref))
	if card.is_empty():return
	card.sp4_dealt=int(card.get("sp4_dealt",0))+amount
	var hit:Array=card.get("sp4_dealt_to",[])
	if int(f.target) not in hit:hit.append(int(f.target))
	card.sp4_dealt_to=hit

static func prevent(sim,f:Dictionary,amount:int)->bool:
	if amount<=0:return false
	for a:int in L.seats(sim,sim._active):
		if not sim._has_skill(a,SHAN) or sim._players[a].hp<=0 or sim._players[a].get("sp4_ji_save_turn",-1)==sim._turn or _seen(f,"sp4_ji_asked_"+str(a)):continue
		f.step="b4_jishan_resume"
		f.sp4_ji_amount=amount
		F.start(sim,FRAME,a,SHAN,"save",{"target":int(f.target),"ref":int(f.id)})
		return true
	return false

static func after_damage(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	if a<0 or not sim._present(a) or not sim._has_skill(a,SHAN) or sim._players[a].get("sp4_ji_heal_turn",-1)==sim._turn or _seen(f,"sp4_ji_after"):return false
	var peers:Array=sim._players[a].get("sp4_ji_saved",[]).filter(func(t:int)->bool:return sim._present(t) and sim._can_recover(t) and _smallest(sim,t,true))
	if peers.is_empty():return false
	F.start(sim,FRAME,a,SHAN,"heal",{"peers":peers})
	return true

static func finished(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var owners:Array=f.get("sp4_cui_owners",[]) if int(f.get("sp4_dealt",0))==0 else []
	if not owners.is_empty():
		F.start(sim,FRAME,a,CUI,"recoil",{"owners":owners.duplicate()})
	if f.has("sp4_secret"):
		F.start(sim,FRAME,a,FU,"fu_after",{"secret":f.sp4_secret,"hit":int(f.sp4_secret) in f.get("sp4_dealt_to",[]),"targets":f.sp4_initial.duplicate()})

static func _declare_fu(sim,a:int,targets:Array,secret:int)->void:
	var seats:Array=L.seats(sim,sim._active).filter(func(t:int)->bool:return t in targets and _legal(sim,a,t))
	if seats.is_empty():return
	var fields:Dictionary={"sp4_virtual_sha":true}
	if secret>=0:
		fields.sp4_secret=secret
		fields.sp4_initial=seats.duplicate()
	# Seat order never encodes the hidden choice.
	sim._native_sp4_virtual_sha(a,seats,FU,"thunder",fields)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("target",-1))
	var actor:=a
	var opt:=false
	var opts:Array[Dictionary]=[]
	var hint:=""
	match String(f.step):
		"recoil":
			if f.owners.is_empty():
				F.close(sim)
				return
			var who:=int(f.owners.pop_front())
			if sim._present(who):
				sim._draw(who,1)
				if sim._present(a):F.damage(sim,who,a,CUI)
			return
		"fu_after":
			F.close(sim)
			if not sim._present(a):return
			sim._draw(a,1)
			sim._emit("skill_target_revealed",{"actor":a,"skill":FU,"target":f.secret})
			if not f.hit:_declare_fu(sim,a,f.targets,-1)
			return
		"reward":
			F.close(sim)
			if sim._present(a):sim._draw(a,1)
			if sim._present(t):sim._draw(t,1)
			return
		"fu_cast":
			F.close(sim)
			if sim._present(a):_declare_fu(sim,a,f.picked,int(f.secret))
			return
	if not sim._present(a):
		F.close(sim)
		return
	match String(f.step):
		"ping":
			if not sim._present(t):
				F.close(sim)
				return
			actor=t
			for id:int in L.he(sim,t):
				if id not in sim._players[t].hand and (F.C.Advanced.VEHICLES.has(sim._cards[id].type) or sim._cards[id].type in F.C.Advanced.IMMOBILE):continue
				opts.append(F.card_option(sim,f,"sp4_ping_give",id))
			opts.append(F.choice(sim,f,"sp4_ping_sha","不交牌（若合法，其视为对你使用杀）"))
		"discard":
			opt=true
			for id:int in F.payables(sim,a):opts.append(F.card_option(sim,f,"sp4_sha_pay",id))
			hint="弃置一张牌发动技能"
		"strip":
			if not sim._present(t):
				F.close(sim)
				return
			for z:Dictionary in sim._zone_choices(t,false,a):
				var o:=F.choice(sim,f,"sp4_sha_strip","一张暗手牌" if z.action=="hidden" else F.C.card_name(z.effective),int(z.card),t)
				o.id+=":"+String(z.action)
				o.zone=z
				opts.append(o)
		"save":
			opt=true
			opts.append(F.choice(sim,f,"sp4_ji_save","失去2点体力，防止该伤害",-1,t))
		"heal":
			opt=true
			for seat:int in f.peers:opts.append(F.peer_option(sim,f,"sp4_ji_heal",seat))
		"fu_targets":
			opt=true
			for seat:int in L.seats(sim,a,false):
				if seat not in f.picked and _legal(sim,a,seat):opts.append(F.peer_option(sim,f,"sp4_fu_pick",seat))
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"sp4_fu_commit","确定目标"))
		"secret":
			for seat:int in f.picked:opts.append(F.peer_option(sim,f,"sp4_fu_secret",seat))
			hint="仅你可见：选择秘密目标"
	F.ask(sim,f,actor,opts,opt,ASK,hint)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	var owner:=int(f.source)
	var t:=int(f.get("target",-1))
	match String(op.action):
		"pass":F.close(sim)
		"sp4_ping_give":
			var id:=int(op.card)
			F.close(sim)
			L.give(sim,a,owner,id,PING)
			if sim._hero_turn.get("sp4_ping_epoch",-1)!=F.epoch(sim):
				sim._hero_turn.sp4_ping_epoch=F.epoch(sim)
				sim._hero_turn.sp4_ping_bonus=0
			sim._hero_turn.sp4_ping_bonus+=1
		"sp4_ping_sha":
			F.close(sim)
			if _legal(sim,owner,a):sim._native_sp4_virtual_sha(owner,[a],PING,"",{"sp4_virtual_sha":true})
		"sp4_sha_pay":
			var key:=String(f.effect)
			var parent:=_frame(sim,int(f.ref))
			var id:=int(op.card)
			if parent.is_empty() or id not in F.payables(sim,a):
				F.close(sim)
				return
			if key==JUE:
				f.step="strip"
			else:F.close(sim)
			L.skill(sim,a,key)
			if key==LONG:
				if parent.get("b81_counted",false):
					sim._sha_used=maxi(0,int(sim._sha_used)-1)
					parent.b81_counted=false
					parent.b26_sha_counted=false
				sim._discard_held(a,id,LONG)
				if parent.get("hero_red_sha",false):sim._draw(a,1)
			elif key==CUI:
				var owners:Array=parent.get("sp4_cui_owners",[])
				owners.append(a)
				parent.sp4_cui_owners=owners
				sim._discard_held(a,id,CUI)
			else:sim._discard_held(a,id,JUE)
		"sp4_sha_strip":
			F.close(sim)
			sim._remove_zone_card(int(op.target),op.zone,JUE,a)
		"sp4_ji_save":
			F.close(sim)
			var parent:Dictionary=sim._frames.back()
			if int(parent.id)!=int(f.ref):return
			F.close(sim)
			sim._players[a].sp4_ji_save_turn=sim._turn
			var saved:Array=sim._players[a].get("sp4_ji_saved",[])
			if t not in saved:saved.append(t)
			sim._players[a].sp4_ji_saved=saved
			L.skill(sim,a,SHAN)
			sim._emit("damage_prevented",{"actor":parent.source,"target":t,"skill":SHAN,"card":parent.effect,"amount":parent.sp4_ji_amount})
			F.start(sim,FRAME,a,SHAN,"reward",{"target":t})
			Life.lose_hp(sim,a,2,SHAN)
		"sp4_ji_heal":
			F.close(sim)
			sim._players[a].sp4_ji_heal_turn=sim._turn
			L.skill(sim,a,SHAN)
			sim._heal(a,int(op.target),SHAN)
		"sp4_fu_pick":
			f.picked.append(int(op.target))
			if f.picked.size()==3:f.step="secret"
		"sp4_fu_commit":f.step="secret"
		"sp4_fu_secret":
			f.secret=int(op.target)
			f.step="fu_cast"
			L.skill(sim,a,FU)
			Life.lose_hp(sim,a,1,FU)
