extends RefCounted
## 原生 PC 将星：势敌的所有者方向、孤厉的实体整手、慧夭的两次独立伤害。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const Drill := preload("res://rules/pc_native_zhi_drill.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
const FRAME := "b5_star_frontiers"
const ASK := "pc_native_star5_frontier_choice"
const PLAY := "pc_native_star5_frontier_play"
const SHI := "star_shidi"
const YI := "star_yishi"
const QI := "star_qishe"
const GU := "star_guli"
const AO := "star_aosi"
const HUI := "star_huiyao"
const QUE := "star_quesong"

static func phase_side(sim,a:int,yin:bool)->void:
	if not sim._has_skill(a,SHI) or bool(sim._players[a].get("b11_yin",false))==yin:return
	sim._players[a].b11_yin=yin
	sim._emit("skill",{"actor":a,"skill":SHI,"native_sound_time":2 if yin else 1})

static func distance(sim,a:int,t:int)->int:
	return int(sim._has_skill(t,SHI) and sim._players[t].get("b11_yin",false))-int(sim._has_skill(a,SHI) and not sim._players[a].get("b11_yin",false))

static func sha_declared(sim,a:int,c:Dictionary,faces:Array)->void:
	var black: bool = c.black
	if sim._native_112_shidi_materials():
		# ShiDi.lua:39–70 tests each selected physical card, not the Sha's
		# aggregate color. Snapshot effective material suits before the ask.
		black = faces.any(func(face: Dictionary)->bool:return face.suit in ["spade","club"])
		if faces.any(func(face: Dictionary)->bool:return face.suit in ["heart","diamond"]):
			c.b112_shidi_red_material = true
	if black and sim._has_skill(a,SHI) and not sim._players[a].get("b11_yin",false):
		c.v4_no_response=true
		sim._emit("skill",{"actor":a,"skill":SHI,"native_sound_time":1})

static func cannot_dodge(sim,c:Dictionary,t:int)->bool:
	if t==int(c.source) or not sim._has_skill(t,SHI) or not sim._players[t].get("b11_yin",false):return false
	var red_key := "b112_shidi_red_material" if sim._native_112_shidi_materials() else "hero_red_sha"
	if not c.get(red_key,false):return false
	sim._emit("skill",{"actor":t,"skill":SHI,"native_sound_time":2})
	return true

static func equip_count(sim,a:int)->int:
	return sim._equip_slots().filter(func(slot:String)->bool:return int(sim._players[a][slot])>=0).size()

static func is_wine(sim,a:int,id:int)->bool:
	return id>=0 and sim._has_skill(a,QI) and id in G.transferable(sim,a) and F.C.definition(sim._cards[id].type).get("kind","") in sim._equip_slots()

static func take_before(sim,h:Dictionary)->bool:
	var a:=int(h.source);var t:=int(h.target)
	if h.has("b11_yi_asked") or a<0 or t==a or not sim._present(a) or not sim._present(t) or not sim._has_skill(a,YI) or int(h.get("amount",1))<=0 or G.transferable(sim,t,false,true).is_empty():return false
	h.b11_yi_asked=true;h.step="damage_apply"
	F.start(sim,FRAME,a,YI,"gear",{"target":t,"ref":h.id})
	return true

static func free_count(sim,a:int,t:int)->bool:
	var p:Dictionary=sim._players[a]
	return sim._phase=="play" and sim._active==a and sim._has_skill(a,AO) and p.get("b11_ao_phase",-1)==F.epoch(sim) and t in p.get("b11_ao_peers",[])

static func spear_quota_target(sim,a:int)->bool:
	# AoShi.lua:18–30 applies the no-count impact to each marked destination.
	# ZhangBaSheMao.lua:65–73 asks ordinary Sha.canUse with isTran=true.
	if sim._equipment(a,"weapon")!="zhangba":return false
	for t:int in sim._players[a].get("b11_ao_peers",[]):
		if free_count(sim,a,t) and sim._sha_in_range(a,t,"zhangba",false,false,sim._native_sha_range_exempt(a,-1,"zhangba")):return true
	return false

static func _guli_targets(sim,a:int)->Array:
	var hand:Array=sim._players[a].hand
	if hand.is_empty() or sim._native_no_more_uses(a) or sim._native_sha_forbidden(a) or not hand.all(func(id:int)->bool:return sim._native_material_allowed(a,id) and sim.MouMartial.material_form_allowed(sim,a,id,"sha")):return []
	var weapon:String=sim._equipment(a,"weapon")
	return L.seats(sim,a,false).filter(func(t:int)->bool:return sim._native_free_sha(a,t,weapon) and sim._sha_in_range(a,t,weapon,false,false,sim._native_sha_range_exempt(a,-1,GU)))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,GU) and sim._hero_turn.used.get(GU,-1)!=F.epoch(sim):
		var eligible := _guli_targets(sim,a)
		for t:int in eligible:opts.append(sim._opt(PLAY,-1,t,GU,GU))
		# GuLi.lua:112,120 declares TranAllHandCard; Sha.lua:38–55,166–168
		# gives Halberd two extra targets for that entire-hand transformation.
		if sim._native_105_skill_cast_rules() and not sim._pc_shibei and sim._equipment(a,"weapon")=="fangtian":
			for i in eligible.size():
				for j in range(i+1,eligible.size()):
					_append_guli_group(sim,opts,[eligible[i],eligible[j]])
					for k in range(j+1,eligible.size()):
						_append_guli_group(sim,opts,[eligible[i],eligible[j],eligible[k]])
	if sim._has_skill(a,HUI) and sim._hero_turn.used.get(HUI,-1)!=F.epoch(sim) and not L.seats(sim,a,false).is_empty():
		opts.append(F.root(sim,PLAY,HUI,"慧夭：先受到1点无来源伤害"))

static func _append_guli_group(sim,opts:Array[Dictionary],targets:Array)->void:
	var op:Dictionary=sim._opt(PLAY,-1,int(targets[0]),GU,GU)
	op.targets=targets
	for t:int in targets.slice(1):op.id+=":%d"%t
	opts.append(op)

static func play(sim,a:int,o:Dictionary)->void:
	var key:=String(o.skill)
	sim._hero_turn.used[key]=F.epoch(sim);L.skill(sim,a,key)
	if key==GU:
		var targets:Array=o.get("targets",[]) if sim._native_105_skill_cast_rules() else []
		sim.Gear.begin_sha(sim,a,int(o.target),sim._players[a].hand.duplicate(),GU,true,targets,false,0,"",-1,{"b11_guli":true,"sp4_virtual_sha":true,"b4_cast_nature":true})
	elif key==HUI:
		F.start(sim,FRAME,a,HUI,"phantom_pair" if sim._native_108_skill_cast_rules() else "phantom_source")
		sim._new_frame("damage",{"source":-1,"target":a,"material":-1,"effect":HUI,"amount":1,"b11_pay_ref":sim._frames.back().id})

static func committed(sim,h:Dictionary,a:int,t:int,unreal:bool)->void:
	if sim._has_skill(t,QUE):sim._players[t].b11_que_turn=sim._turn
	if not unreal and h.has("b11_pay_ref"):
		for p:Dictionary in sim._frames:
			if p.id==h.b11_pay_ref and p.source==t and p.effect==HUI:p.paid=true;break
	if not unreal and h.has("sp4_sha_ref"):
		var c:=H.parent_card(sim,int(h.sp4_sha_ref))
		if c.get("b11_guli",false) and int(c.source)==a:c.b11_guli_hit=true
	if a<0 or t==a or sim._phase!="play" or sim._active!=a or not sim._present(a) or not sim._has_skill(a,AO) or not Drill.reach(sim,a,t):return
	var p:Dictionary=sim._players[a]
	if p.get("b11_ao_phase",-1)!=F.epoch(sim):p.b11_ao_phase=F.epoch(sim);p.b11_ao_peers=[]
	if t not in p.b11_ao_peers:
		p.b11_ao_peers.append(t);L.skill(sim,a,AO)

static func after_card(sim,c:Dictionary)->bool:
	if not c.get("b11_guli_hit",false) or c.has("b11_guli_done") or not sim._present(int(c.source)):return false
	c.b11_guli_done=true
	F.start(sim,FRAME,int(c.source),GU,"refill_offer")
	return true

static func end_phase(sim,active:int)->bool:
	phase_side(sim,active,true)
	for a:int in L.seats(sim,active):
		var p:Dictionary=sim._players[a]
		if not sim._has_skill(a,QUE) or p.get("b11_que_turn",-1)!=sim._turn or p.get("b11_que_seen",-1)==F.epoch(sim):continue
		p.b11_que_seen=F.epoch(sim)
		F.start(sim,FRAME,a,QUE,"recipient")
		return true
	return false

static func huiyao_draft(sim,f:Dictionary,d:Dictionary)->Dictionary:
	if f.get("step")!="phantom_pair" or not f.get("paid",false) or d.get("kind")!=ASK or d.get("effect")!=HUI or int(d.get("actor",-1))!=int(f.source):return {}
	return _huiyao_pair_spec(sim,int(f.source))

static func _huiyao_pair_spec(sim,a:int)->Dictionary:
	if not sim._present(a):return {}
	var sources:=L.seats(sim,a,false)
	if sources.is_empty():return {}
	# HuiYao.canCancel (137–143) permits declining the post-damage prompt.
	return {"seats":L.seats(sim,a),"first_seats":sources,"min":2,"max":2,"can_cancel":true,
		"hint":"慧夭：先选视为来源的其他角色，再选视为受到伤害的角色"}

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var opts:Array[Dictionary]=[]
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"gear":
			for id:int in G.transferable(sim,t,false,true):opts.append(F.card_option(sim,f,"b11_yi_take",id))
			F.ask(sim,f,a,opts,true,ASK,"义释：伤害减一并取其一件装备")
		"refill_offer":F.ask(sim,f,a,[F.choice(sim,f,"b11_gu_pay","失去1点体力，摸至体力上限")],true,ASK,"孤厉：仅在此杀造成过伤害后可发动")
		"refill":
			F.close(sim)
			var n:=int(sim._players[a].max_hp)-int(sim._players[a].hand.size())
			if n>0:sim._draw(a,n,[],GU)
		"phantom_source":
			if not f.get("paid",false):F.close(sim);return
			for other:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"b11_hui_from",other))
			F.ask(sim,f,a,opts,false,ASK,"慧夭：选择一名其他角色作为虚拟伤害来源")
		"phantom_target":
			for other:int in L.seats(sim,int(f.from_seat),false):opts.append(F.peer_option(sim,f,"b11_hui_to",other))
			F.ask(sim,f,a,opts,false,ASK,"慧夭：选择不同于来源的受伤角色，可以是自己")
		"phantom_pair":
			if not f.get("paid",false):F.close(sim);return
			var draft:=_huiyao_pair_spec(sim,a)
			if draft.is_empty():F.close(sim);return
			# HuiYao.lua:95–114,195–201: a source and a victim are ordered, and
			# only the final pair is sent after the separately committed self-damage.
			for source:int in draft.first_seats:
				for victim:int in draft.seats:
					if victim==source:continue
					var pair:Array[int]=[source,victim]
					var option:Dictionary=sim._opt("b11_hui_pair",-1,victim,HUI,HUI)
					option.id=TargetDraft.option_id(pair);option.targets=pair;opts.append(option)
			F.ask(sim,f,a,opts,true,ASK,draft.hint)
		"recipient":
			for other:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"b11_que_to",other))
			F.ask(sim,f,a,opts,true,ASK,"雀颂：令一名角色选择摸牌复原或回复体力")
		"benefit":
			if not sim._present(t):F.close(sim);return
			opts.append(F.choice(sim,f,"b11_que_draw","摸牌并复原武将牌"))
			if sim._players[t].hp<sim._players[t].max_hp:opts.append(F.choice(sim,f,"b11_que_heal","回复1点体力"))
			F.ask(sim,f,t,opts,false,ASK,"雀颂：由受益角色选择")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	match String(o.action):
		"pass":F.close(sim)
		"b11_yi_take":
			var id:=int(o.card)
			F.close(sim)
			var h:Dictionary=sim._frames.back()
			if h.id!=f.ref or id not in G.transferable(sim,t,false,true):return
			h.amount=int(h.get("amount",1))-1
			if h.amount<=0:h.step="b5_zhi_prevented";h.b5_prevent_key=YI
			L.skill(sim,a,YI)
			for slot:String in sim._equip_slots():
				if int(sim._players[t][slot])==id:sim._snatch_card(a,t,{"action":"remove_"+slot,"card":id},YI);break
		"b11_gu_pay":
			f.step="refill";L.CV.lose_hp(sim,a,1,GU)
		"b11_hui_from":
			f.from_seat=int(o.target);f.step="phantom_target"
		"b11_hui_to":
			F.close(sim)
			sim._new_frame("damage",{"source":int(f.from_seat),"target":int(o.target),"material":-1,"effect":HUI,"amount":1,"b4_unreal":true})
		TargetDraft.COMMIT:
			if f.step!="phantom_pair":return
			# Kernel validated the ordered pair, including the non-self source.
			F.close(sim)
			sim._new_frame("damage",{"source":int(o.targets[0]),"target":int(o.targets[1]),"material":-1,"effect":HUI,"amount":1,"b4_unreal":true})
		TargetDraft.CANCEL:
			if f.step=="phantom_pair":F.close(sim)
		"b11_que_to":
			f.target=int(o.target);f.step="benefit";L.skill(sim,a,QUE)
		"b11_que_draw":
			F.close(sim);sim._draw(t,2 if equip_count(sim,t)>=3 else 3,[],QUE)
			if sim._players[t].get("hero_face_down",false):L.Reaction._flip(sim,t,QUE)
			if sim._players[t].get("linked",false):sim._set_linked(t,false,QUE)
		"b11_que_heal":
			F.close(sim);sim._heal(a,t,QUE)

static func project(sim,a:int,state:Dictionary)->void:
	if sim._has_skill(a,SHI,true):state.shidi="阴" if sim._players[a].get("b11_yin",false) else "阳"
	if sim._has_skill(a,AO,true) and sim._players[a].get("b11_ao_phase",-1)==F.epoch(sim) and sim._phase=="play":state.aosi=sim._players[a].get("b11_ao_peers",[]).duplicate()
