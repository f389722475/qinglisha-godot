extends RefCounted
## Original SP 615 王濬, 756 吴班, 757 李遗, 762 胡班 (PC 4.6.1.0).
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Life := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b4_sp_command"
const ASK := "pc_native_sp4_command_choice"
const PLAY := "pc_native_sp4_command_play"
const ZHU := "sp4_zhujian"
const DUAN := "sp4_duansuo"
const JIN := "sp4_jintao"
const JIAO := "sp4_jiaohua"
const YI := "sp4_yilie"
const TYPES := ["基本牌","锦囊牌","装备牌"]

static func _start(sim, owner:int, key:String, stage:String, extra:={}) -> void:
	F.start(sim,FRAME,owner,key,stage,extra)

static func setup(sim) -> bool:
	for seat:int in L.seats(sim,sim._active):
		if sim._has_skill(seat,YI) and not sim._players[seat].has("sp4_protected") and not L.seats(sim,seat,false).is_empty():
			_start(sim,seat,YI,"protect")
			return true
	return false

static func _eligible(sim, owner:int, key:String) -> Array:
	return L.seats(sim,owner).filter(func(seat:int)->bool:
		return bool(sim._players[seat].get("linked",false)) if key==DUAN else sim._equip_slots().any(func(slot:String)->bool:return int(sim._players[seat][slot])>=0))

static func append_play(sim, owner:int, opts:Array[Dictionary]) -> void:
	for key:String in [ZHU,DUAN]:
		if sim._has_skill(owner,key) and sim._hero_turn.get("sp4_used_"+key,-1)!=F.epoch(sim) and _eligible(sim,owner,key).size()>=(2 if key==ZHU else 1):
			opts.append(F.root(sim,PLAY,key,"发动筑舰" if key==ZHU else "发动断索"))
	if sim._has_skill(owner,JIAO) and (sim._hero_turn.get("sp4_jiao_epoch",-1)!=F.epoch(sim) or int(sim._hero_turn.get("sp4_jiao_count",0))<2):
		opts.append(F.root(sim,PLAY,JIAO,"发动教化"))

static func open(sim, owner:int, skill:String) -> void:
	_start(sim,owner,skill,"jiao_type" if skill==JIAO else "choose",{"picked":[]})

static func project(sim, owner:int, state:Dictionary) -> void:
	var p:Dictionary=sim._players[owner]
	if p.has("sp4_protected"):
		state.yilie_protects=p.sp4_protected
		state.yilie_tokens=int(p.get("sp4_lie",0))
	if p.has("sp4_jiao_types"):
		state.jiaohua_types=p.sp4_jiao_types.duplicate()

static func sha_declared(sim, frame:Dictionary) -> int:
	var actor:=int(frame.source)
	if actor!=sim._active or sim._phase!="play" or not sim._has_skill(actor,JIN):
		return 0
	if sim._hero_turn.get("sp4_jin_epoch",-1)!=F.epoch(sim):
		sim._hero_turn.sp4_jin_epoch=F.epoch(sim)
		sim._hero_turn.sp4_jin_count=0
	sim._hero_turn.sp4_jin_count+=1
	match int(sim._hero_turn.sp4_jin_count):
		1:
			frame.v4_no_response=true
			L.skill(sim,actor,JIN)
		2:
			L.skill(sim,actor,JIN)
			return 1
	return 0

static func protect(sim,f:Dictionary,target:int,amount:int) -> bool:
	if amount<=0:
		return false
	for seat:int in L.seats(sim,sim._active):
		var body:Dictionary=sim._players[seat]
		if int(body.get("sp4_protected",-1))!=target or int(body.get("sp4_lie",0))>0 or not sim._has_skill(seat,YI):
			continue
		body.sp4_lie=amount
		L.skill(sim,seat,YI)
		sim._emit("damage_prevented",{"actor":f.source,"target":target,"skill":YI,"card":f.effect,"amount":amount})
		F.close(sim)
		return true
	return false

static func after_damage(sim,f:Dictionary) -> void:
	if f.get("sp4_yi_healed",false) or int(f.source)<0 or f.source==f.target:
		return
	f.sp4_yi_healed=true
	for seat:int in L.seats(sim,sim._active):
		if sim._has_skill(seat,YI) and int(sim._players[seat].get("sp4_protected",-1))==int(f.source) and sim._can_recover(seat):
			L.skill(sim,seat,YI)
			sim._heal(seat,seat,YI)

static func end_phase(sim,owner:int) -> bool:
	if not sim._has_skill(owner,YI) or int(sim._players[owner].get("sp4_lie",0))<=0 or sim._hero_turn.get("sp4_yi_end",false):
		return false
	sim._hero_turn.sp4_yi_end=true
	_start(sim,owner,YI,"repay")
	return true

static func step(sim,f:Dictionary) -> void:
	var owner:=int(f.source)
	# A committed sequence still addresses the remaining seats if its owner dies mid-resolution.
	if f.step=="burn":
		while not f.todo.is_empty():
			var peer:=int(f.todo.pop_front())
			if sim._present(peer):
				F.damage(sim,owner,peer,DUAN,"fire")
				return
		F.close(sim)
		return
	if f.step=="clear":
		sim._players[owner].sp4_lie=0
		F.close(sim)
		return
	if not sim._present(owner):
		F.close(sim)
		return
	var opts:Array[Dictionary]=[]
	var optional:=false
	var tip:=""
	match String(f.step):
		"protect","jiao_peer":
			for t:int in L.seats(sim,owner,f.step=="jiao_peer"):
				opts.append(F.peer_option(sim,f,"sp4_protect" if f.step=="protect" else "sp4_jiao_give",t))
			optional=f.step=="jiao_peer"
			tip="义烈：选择保护的其他角色" if f.step=="protect" else "教化：获得该类牌的角色"
		"choose":
			for t:int in _eligible(sim,owner,String(f.effect)):
				var o:=F.peer_option(sim,f,"sp4_toggle",t)
				o.selected=t in f.picked
				if o.selected:o.label="取消 "+String(o.label)
				opts.append(o)
			if f.picked.size()>=(2 if f.effect==ZHU else 1):
				opts.append(F.choice(sim,f,"sp4_commit","确定（%d）"%f.picked.size()))
			optional=true
			tip="筑舰：至少两名装备区有牌的角色" if f.effect==ZHU else "断索：选择处于连环状态的角色"
		"jiao_type":
			for i in 3:
				if i not in sim._players[owner].get("sp4_jiao_types",[]):
					var o:=F.choice(sim,f,"sp4_jiao_type",TYPES[i])
					o.id+=":"+str(i)
					o.category=i
					opts.append(o)
			optional=true
		"repay":
			var n:=int(sim._players[owner].get("sp4_lie",0))
			f.step="clear"
			if n>0:
				L.skill(sim,owner,YI)
				sim._draw(owner,1)
				Life.lose_hp(sim,owner,n,YI)
			return
	F.ask(sim,f,owner,opts,optional,ASK,tip)

static func apply(sim, actor:int, op:Dictionary, f:Dictionary) -> void:
	var key:=String(f.effect)
	match String(op.action):
		"pass": F.close(sim)
		"sp4_protect":
			sim._players[actor].sp4_protected=int(op.target)
			F.close(sim)
			sim._emit("skill",{"actor":actor,"target":op.target,"skill":YI})
		"sp4_toggle":
			var seat:=int(op.target)
			if seat in f.picked:f.picked.erase(seat)
			else:f.picked.append(seat)
		"sp4_commit":
			var ordered:=L.seats(sim,actor).filter(func(seat:int)->bool:return seat in f.picked)
			sim._hero_turn["sp4_used_"+key]=F.epoch(sim)
			sim._emit("skill",{"actor":actor,"targets":ordered.duplicate(),"skill":key})
			if key==ZHU:
				F.close(sim)
				for seat:int in ordered:
					if sim._present(seat):sim._draw(seat,1)
			else:
				f.todo=ordered
				f.step="burn"
				for seat:int in ordered:
					sim._set_linked(seat,false,DUAN)
		"sp4_jiao_type":
			f.category=int(op.category)
			f.step="jiao_peer"
		"sp4_jiao_give":
			var cat:=int(f.category)
			if sim._hero_turn.get("sp4_jiao_epoch",-1)!=F.epoch(sim):
				sim._hero_turn.sp4_jiao_epoch=F.epoch(sim)
				sim._hero_turn.sp4_jiao_count=0
			sim._hero_turn.sp4_jiao_count+=1
			F.close(sim)
			L.skill(sim,actor,JIAO)
			if F.random_deck(sim,int(op.target),cat,JIAO):
				var marked:Array=sim._players[actor].get("sp4_jiao_types",[])
				if cat not in marked:marked.append(cat)
				sim._players[actor].sp4_jiao_types=[] if marked.size()==3 else marked
