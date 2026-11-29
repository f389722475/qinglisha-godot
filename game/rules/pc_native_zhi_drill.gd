extends RefCounted
## 整军 / 严纪 / 厚俸 share the three ZhengSu conditions, NOT their owners,
## reward recipients, usage limits or sound times. Frozen PC UIZhengSuDlg:20–22,123.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "b5_zhi_drill"
const ASK := "pc_native_zhi5_drill_choice"
const JUN := "zhi_zhengjun"
const YAN := "zhi_yanji"
const HOU := "zhi_houfeng"
const FORMS := ["擂进","变阵","鸣止"]

static func _list(sim)->Array:
	return sim._hero_turn.get("b5_drills",[])

static func _modes(sim)->Array[int]:
	var modes:Array[int]=[0,1,2]
	for c:Dictionary in _list(sim):modes.erase(int(c.mode))
	return modes

static func reach(sim,a:int,t:int)->bool:
	return a!=t and sim._native_attack_contains(a,t,sim._distance(a,t)<=sim._attack_reach(a,sim._equipment(a,"weapon")))

static func play_open(sim,t:int)->bool:
	if _modes(sim).is_empty():return false
	var epoch:=F.epoch(sim)
	for a:int in L.seats(sim,t):
		for key:String in [JUN,YAN,HOU]:
			if not sim._has_skill(a,key):continue
			if key==HOU:
				if not reach(sim,a,t) or sim._players[a].get("b5_hou_round",-1)==sim._round:continue
			elif a!=t:continue
			var stamp:=key+"_"+str(a)
			if sim._hero_turn.get(stamp,-1)==epoch:continue
			sim._hero_turn[stamp]=epoch
			F.start(sim,FRAME,a,key,"condition",{"target":t})
			return true
	return false

static func discarded(sim,a:int,face:Dictionary,reason:String,discarder:int)->void:
	if reason in ["","replace","death","ox_lost","recast","possession"] or discarder not in [a,-2]:return
	observe(sim,"discard",{"actor":a,"shown":face})

static func observe(sim,kind:String,e:Dictionary)->void:
	var rows:=_list(sim)
	if rows.is_empty() or int(e.get("actor",-1))!=sim._active:return
	var play:bool=sim._phase=="play" and F.is_use(kind,e)
	var discard:bool=sim._phase=="discard" and kind=="discard"
	if not play and not discard:return
	var faces:Array=[e.shown] if e.has("shown") else e.get("materials",[])
	var face:Dictionary=faces[0] if faces.size()==1 and faces[0] is Dictionary else {}
	var rank:=int(face.get("rank",0))
	var suit:=String(face.get("suit",""))
	for c:Dictionary in rows:
		var mode:=int(c.mode)
		if c.failed or (mode!=2 and (not play or c.epoch!=F.epoch(sim))) or (mode==2 and not discard):continue
		c.count=int(c.count)+1
		match mode:
			0:
				if rank<=int(c.last):c.failed=true
				c.last=rank
			1:
				if suit=="" or (not c.suits.is_empty() and suit!=c.suits[0]):c.failed=true
				c.suits.append(suit)
			2:
				if suit=="" or suit in c.suits:c.failed=true
				c.suits.append(suit)

static func project(sim,t:int,out:Dictionary)->void:
	if t!=sim._active:return
	var hints:Array=[]
	for c:Dictionary in _list(sim):
		hints.append({"owner":c.owner,"condition":FORMS[c.mode],"count":c.count,"failed":c.failed})
	if not hints.is_empty():out.zhengsu=hints

static func discard_done(sim,t:int)->bool:
	var rows:=_list(sim)
	while not rows.is_empty():
		var c:Dictionary=rows.pop_front()
		var a:=int(c.owner)
		var key:=String(c.skill)
		var success:bool=not c.failed and int(c.count)>=(3 if c.mode==0 else 2)
		sim._emit("skill_mark",{"actor":a,"target":t,"skill":key,"mark":FORMS[c.mode],"amount":int(c.count),"success":success})
		# The named skill belongs to the instructor even when its condition was carried out by a different hero.
		sim._emit("skill",{"actor":a,"target":t,"skill":key,"native_sound_time":1 if success else 2})
		if not success:continue
		var beneficiaries:Array[int]=[]
		if sim._present(t):beneficiaries.append(t)
		if key==HOU and a!=t and sim._present(a):beneficiaries.append(a)
		F.start(sim,FRAME,a,key,"reward",{"target":t,"beneficiaries":beneficiaries,"may_share":key==JUN and sim._present(a)})
		return true
	return false

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"condition":
			for mode:int in _modes(sim):
				var op:Dictionary=sim._opt("b5_drill_mode",-1,int(f.target),str(mode),f.effect)
				op.label=FORMS[mode]
				opts.append(op)
			F.ask(sim,f,a,opts,true,ASK,"选择本次整肃条件，或不发动")
		"reward":
			while not f.beneficiaries.is_empty() and not sim._present(int(f.beneficiaries[0])):f.beneficiaries.pop_front()
			if f.beneficiaries.is_empty():
				if not f.may_share or not sim._present(a):
					F.close(sim)
					return
				f.step="share"
				return
			var t:=int(f.beneficiaries[0])
			opts.append(F.choice(sim,f,"b5_drill_draw","摸两张牌",-1,t))
			var can_heal:bool=f.beneficiaries.any(func(s:int)->bool:return sim._present(s) and sim._can_recover(s)) if f.effect==HOU else sim._can_recover(t)
			if can_heal:opts.append(F.choice(sim,f,"b5_drill_heal","回复一点体力",-1,t))
			# In the shared ZhengJun branch the caster chooses the benefit for the additional recipient.
			F.ask(sim,f,a if f.get("instructor_chooses",false) else t,opts,false,ASK,"选择整肃奖励")
		"share":
			for t:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"b5_drill_share",t))
			F.ask(sim,f,a,opts,true,ASK,"整军：是否令另一名角色也获奖？")

static func apply(sim,who:int,op:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var key:=String(f.effect)
	match String(op.action):
		"pass":F.close(sim)
		"b5_drill_mode":
			F.close(sim)
			var mode:=int(op.effective)
			if mode not in _modes(sim):return
			var rows:=_list(sim)
			rows.append({"owner":a,"skill":key,"mode":mode,"epoch":F.epoch(sim),"failed":false,"count":0,"last":0,"suits":[]})
			sim._hero_turn.b5_drills=rows
			if key==HOU:sim._players[a].b5_hou_round=sim._round
			sim._emit("skill",{"actor":a,"target":int(f.target),"skill":key,"native_sound_time":0})
			sim._emit("skill_mark",{"actor":a,"target":int(f.target),"skill":key,"mark":FORMS[mode],"amount":0})
		"b5_drill_share":
			f.beneficiaries.append(int(op.target))
			f.may_share=false
			f.instructor_chooses=true
			f.step="reward"
		"b5_drill_draw","b5_drill_heal":
			# HouFeng is ONE decision by the executor. Both receive the SAME item, not two independent menus.
			var recipients:Array=f.beneficiaries.duplicate() if key==HOU else [f.beneficiaries[0]]
			if key==HOU:F.close(sim)
			else:f.beneficiaries.pop_front()
			for t:int in recipients:
				if not sim._present(t):continue
				if op.action=="b5_drill_heal":sim._heal(t,t,key)
				else:sim._draw(t,2,[],key)
