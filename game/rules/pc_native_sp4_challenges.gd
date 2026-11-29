extends RefCounted
## 连讨/镇军跟踪具体使用帧；无关技能的嵌套伤害不计入这张决斗/杀。止戈要求目标到发动者的反向攻击范围。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Cap := preload("res://rules/pc_native_divine_awakening_rules.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const D := preload("res://rules/pc_native_yijiang_draw_rules.gd")
const FRAME := "b4_challenge"
const ASK := "pc_native_sp4_challenge_choice"
const PLAY := "pc_native_sp4_challenge_play"
const LIAN := "sp4_liantao"
const ZHEN := "jsrg_zhenjun"
const ZHI := "yj_zhige"
const ZONG := "yj_zongzuo"

static func _live(sim,a:int)->bool:
	return a>=0 and sim._present(a)

static func _reaches(sim,a:int,t:int)->bool:
	return a!=t and _live(sim,t) and sim._native_attack_contains(a,t,sim._distance(a,t)<=sim._attack_reach(a,sim._equipment(a,"weapon")))

static func _transferable(sim,a:int,equip_only:=false)->Array:
	return L.he(sim,a).filter(func(id:int)->bool:return (not equip_only or id not in sim._players[a].hand) and AE.payable(sim,a,id))

static func setup(sim)->void:
	for a:int in L.seats(sim,sim._active):
		var p:Dictionary=sim._players[a]
		if p.get("yj4_zong_initial",false) or not sim._has_skill(a,ZONG):continue
		p.yj4_zong_initial=true
		var n:=D.groups(sim)
		L.skill(sim,a,ZONG)
		Cap.max_hp(sim,a,n,ZONG)
		sim._heal(a,a,ZONG,n)

static func death(sim,t:int,reason:String)->void:
	if reason=="possession":return
	var group:String=sim._effective_faction(t)
	for p:Dictionary in sim._players:
		if _live(sim,int(p.id)) and sim._effective_faction(int(p.id))==group:return
	# The caller runs exactly once immediately after recording a real death (not on resumed death continuations).
	for a:int in L.seats(sim,sim._active):
		if _live(sim,a) and sim._has_skill(a,ZONG):
			L.skill(sim,a,ZONG)
			Cap.max_hp(sim,a,-1,ZONG)

static func barred(sim,a:int)->bool:
	return a>=0 and int(sim._players[a].get("sp4_lian_penalty",-1))==sim._turn

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,ZHI) or p.hand.size()<=int(p.hp) or int(p.get("yj4_zhige_play",-1))==F.epoch(sim):return
	for t:int in L.seats(sim,a,false):
		if _reaches(sim,t,a):opts.append(sim._opt(PLAY,-1,t,ZHI,ZHI))

static func open(sim,a:int,t:int)->void:
	sim._players[a].yj4_zhige_play=F.epoch(sim)
	L.skill(sim,a,ZHI)
	F.start(sim,FRAME,a,ZHI,"attack",{"peer":t})

static func play_open(sim,a:int)->bool:
	if not _live(sim,a) or L.seats(sim,a,false).is_empty():return false
	for key:String in [LIAN,ZHEN]:
		if not sim._has_skill(a,key) or sim._hero_turn.get("sp4_challenge_"+key,-1)==F.epoch(sim):continue
		sim._hero_turn["sp4_challenge_"+key]=F.epoch(sim)
		if key==ZHEN and _transferable(sim,a).is_empty():continue
		F.start(sim,FRAME,a,key,"select_peer",{"total":0,"hit":false,"stop":false})
		return true
	return false

static func _find(sim,id:int)->Dictionary:
	for frame:Dictionary in sim._frames:
		if int(frame.id)==id and frame.kind==FRAME:return frame
	return {}

static func created(sim,kind:String,f:Dictionary)->void:
	if sim._frames.is_empty():return
	var parent:Dictionary=sim._frames.back()
	if kind=="card" and f.effect=="sha":
		# The real Sha is created by the shared response pipeline (including genuine conversion cards).
		for i in range(sim._frames.size()-1,-1,-1):
			var root:Dictionary=sim._frames[i]
			if root.kind=="card":break
			if root.kind==FRAME and root.effect==ZHEN and root.step=="sha_reward" and not root.get("attached",false) and int(root.peer)==int(f.source) and int(f.target)==int(root.shot):
				root.attached=true
				f.sp4_challenge_ref=int(root.id)
				break
	if kind!="damage":return
	if parent.kind=="card" and parent.effect==f.effect and parent.has("sp4_challenge_ref"):
		f.sp4_challenge_ref=int(parent.sp4_challenge_ref)
	elif f.has("chain_from") and parent.kind=="damage" and parent.has("sp4_challenge_ref"):
		f.sp4_challenge_ref=int(parent.sp4_challenge_ref)

static func committed(sim,f:Dictionary,n:int)->void:
	if not f.has("sp4_challenge_ref"):return
	var root:=_find(sim,int(f.sp4_challenge_ref))
	if root.is_empty():return
	if root.effect==ZHEN:root.total=int(root.total)+n
	elif root.effect==LIAN:
		if int(f.source)==int(root.source):root.total=int(root.total)+n
		if int(f.target)==int(root.peer):root.hit=true

static func dying(sim,t:int)->void:
	for f:Dictionary in sim._frames:
		if f.kind==FRAME and f.effect==LIAN and f.step=="duels" and t in [int(f.source),int(f.peer)]:f.stop=true

static func _duels(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.peer)
	if not f.stop and _live(sim,a) and _live(sim,t):
		while not f.materials_left.is_empty():
			var id:=int(f.materials_left.pop_front())
			if id not in sim._players[a].hand or not sim._native_material_allowed(a,id):continue
			if not sim._native_target_allowed(a,t,"juedou",not F.C.is_red(Wu.suit(sim,a,id))) or sim._native_no_more_uses(a):break
			sim._native_virtual_trick(a,"juedou",[t],[id],LIAN,-1,0,a,{"sp4_challenge_ref":int(f.id)})
			return
	F.close(sim)
	if not _live(sim,a):return
	if int(f.total)>0:sim._draw(a,int(f.total))
	if not f.hit:
		sim._players[a].sp4_lian_penalty=sim._turn
		sim._draw(a,1)
		sim._emit("skill_mark",{"actor":a,"skill":LIAN,"hand_limit_bonus":1,"sha_forbidden":true})

static func _attack_opts(sim,who:int,nonblack:bool)->Array[Dictionary]:
	var opts:Array[Dictionary]=[]
	for t:int in L.seats(sim,who,false):
		for opt:Dictionary in sim._native_sp_timed_sha_options(who,t):
			var owner:=int(opt.get("provider",-1))
			if owner<0:owner=who
			var id:=int(opt.card)
			var ids:Array=opt.get("materials",[id] if id>=0 else [])
			var black:bool=not ids.is_empty() and ids.all(func(v:int)->bool:return v>=0 and not F.C.is_red(Wu.suit(sim,owner,v)))
			if nonblack and black:continue
			var p:Dictionary=sim._players[who]
			var weapon:="" if owner==who and int(p.get("weapon",-1)) in ids else String(sim._equipment(who,"weapon"))
			var horse:bool=owner==who and (int(p.get("offensive_mount",-1)) in ids or int(p.get("combined_mount",-1)) in ids)
			var free:bool=id>=0 and sim._native_sha_range_exempt(who,id,String(opt.skill))
			var reach:=int(sim._native_sha_rank_range(who,id)) if id>=0 else 0
			if not sim._sha_in_range(who,t,weapon,horse,false,free,reach) or not sim._native_target_allowed(who,t,"sha",black):continue
			var op:=opt.duplicate()
			op.action="sp4_challenge_sha"
			op.id+=":ch4:"+str(t)
			op.label="使用杀 → "+String(sim._hero_profile(sim._players[t].hero).name)
			opts.append(op)
	return opts

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	var owner:=a
	var optional:=false
	var opts:Array[Dictionary]=[]
	var hint:=""
	match String(f.step):
		"select_peer":
			optional=true
			for who:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"sp4_challenge_peer",who))
			hint="连讨：令其他角色选颜色" if f.effect==LIAN else "镇军：将一张牌交给其他角色"
		"color":
			owner=t
			opts.append(F.choice(sim,f,"sp4_challenge_red","红色"))
			opts.append(F.choice(sim,f,"sp4_challenge_black","黑色"))
			hint="连讨：选择对方用于决斗的颜色"
		"duels":
			_duels(sim,f)
			return
		"payment":
			for id:int in _transferable(sim,a):opts.append(F.card_option(sim,f,"sp4_challenge_give",id))
			optional=true
			hint="镇军：选择交出的牌"
		"attack":
			owner=t
			opts=_attack_opts(sim,t,f.effect==ZHEN)
			opts.append(F.choice(sim,f,"sp4_challenge_refuse","不使用杀"))
			hint="可使用非黑色杀，或不使用" if f.effect==ZHEN else "止戈：可使用杀，否则交出装备"
		"sha_reward":
			F.close(sim)
			if _live(sim,a):sim._draw(a,mini(5,1+int(f.total)))
			return
		"equipment":
			owner=t
			for id:int in _transferable(sim,t,true):opts.append(F.card_option(sim,f,"sp4_challenge_equip",id))
			hint="止戈：将装备区的一张牌交给技能使用者"
		"punish":
			optional=true
			for who:int in L.seats(sim,t):
				if t==who or _reaches(sim,t,who):opts.append(F.peer_option(sim,f,"sp4_challenge_hurt",who))
			hint="镇军：可对该角色或其攻击范围内的一人造成1点伤害"
	F.ask(sim,f,owner,opts,optional,ASK,hint)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	var t:=int(op.target)
	var owner:=int(f.source)
	match String(op.action):
		"pass":F.close(sim)
		"sp4_challenge_peer":
			f.peer=t
			if f.effect==LIAN:
				L.skill(sim,a,LIAN)
				f.step="color"
			else:f.step="payment"
		"sp4_challenge_red","sp4_challenge_black":
			var red:bool=op.action=="sp4_challenge_red"
			var cards:Array=sim._players[owner].hand.duplicate()
			sim._emit("skill_reveal",{"actor":owner,"skill":LIAN,"color":"red" if red else "black","shown_cards":cards.map(func(id:int)->Dictionary:return sim._public_card(id))})
			f.materials_left=cards.filter(func(id:int)->bool:return F.C.is_red(Wu.suit(sim,owner,id))==red)
			f.step="duels"
		"sp4_challenge_give":
			f.step="attack"
			L.skill(sim,a,ZHEN)
			L.give(sim,a,int(f.peer),int(op.card),ZHEN)
		"sp4_challenge_sha":
			if f.effect==ZHEN:
				f.step="sha_reward"
				f.shot=t
			else:F.close(sim)
			sim._native_sp_timed_sha(a,t,op)
		"sp4_challenge_refuse":f.step="punish" if f.effect==ZHEN else "equipment"
		"sp4_challenge_hurt":
			F.close(sim)
			F.damage(sim,a,t,ZHEN)
		"sp4_challenge_equip":
			F.close(sim)
			L.give(sim,a,owner,int(op.card),ZHI)
