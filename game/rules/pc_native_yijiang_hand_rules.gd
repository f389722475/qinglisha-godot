extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
## PC 4.6.1.0, native IDs 236,443,462–463,489–492,759. Original Yijiang versions, not their Jie variants.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const Vital := preload("res://rules/pc_native_reaction_rules.gd")
const Life := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b4_yj_hand"
const ASK := "pc_native_yj4_hand_choice"
const PLAY := "pc_native_yj4_hand_play"
const SAN := "yj_sanyao"
const JING := "yj_jingce"
const WU := "yj_wuyan"
const JU := "yj_jujian"
const SHEN := "yj_shenxing"
const BING := "yj_bingyi"
const JIAN := "yj_jianying"
const SHI := "yj_shibei"
const YAO := "yj_yaoming"

static func _start(sim, actor: int, key: String, stage: String, fields := {}) -> void:
	F.start(sim,FRAME,actor,key,stage,fields)

static func _nonbasic(sim, actor: int) -> Array:
	return F.payables(sim,actor).filter(func(id: int) -> bool: return C.definition(sim._cards[id].type).kind != "basic")

static func _richest_hp(sim, actor: int) -> Array:
	var peers := L.seats(sim,actor)
	var highest := 0
	for s: int in peers:
		highest = maxi(highest,int(sim._players[s].hp))
	return peers.filter(func(s: int) -> bool: return int(sim._players[s].hp) == highest)

static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	if sim._has_skill(actor,SAN) and sim._hero_turn.get("yj4_san",-1) != F.epoch(sim) and not F.payables(sim,actor).is_empty():
		options.append(F.root(sim,PLAY,SAN,"发动散谣"))
	if sim._has_skill(actor,SHEN) and F.payables(sim,actor).size() >= 2:
		options.append(F.root(sim,PLAY,SHEN,"发动慎行"))
	if sim._native_batch05() and sim.Hand16.can_shen(sim,actor) and F.payables(sim,actor).size()>=2:
		options.append(F.root(sim,PLAY,sim.Hand16.SHEN,"慎行 · 弃两张牌"))

static func open(sim, actor: int, key: String) -> void:
	_start(sim,actor,key,"cost",{"picked":[]})


static func material_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if d.stage != "cost" or not f.picked.is_empty():
		return {}
	var legal := MaterialEdit.cards(d, "yj4_cost")
	if f.effect in [SHEN, sim.Hand16.SHEN]:
		return MaterialEdit.make(legal, 2, 2)
	if f.effect == SAN:
		var peers := _richest_hp(sim, actor)
		var targets: Array[int] = []
		targets.assign(peers)
		return MaterialEdit.make(legal, 1, 1, targets) if not targets.is_empty() else {}
	return {}

static func _queue(sim, owner: int, key: String) -> void:
	var rows: Array = sim._v5_state.get("yj4_hand_queue",[])
	rows.append([owner,key])
	sim._v5_state.yj4_hand_queue = rows

static func observe(sim, kind: String, event: Dictionary) -> void:
	var a := int(event.get("actor",-1))
	if kind == "damage":
		if sim._native_batch05():return # The committing damage frame records the hit before nested observers.
		# Count applied instances in their actual order; post-damage reactions wait for dying/rescue to settle.
		var target := int(event.target)
		if sim._has_skill(target,SHI) and int(event.get("amount",0))>0 and not sim._frames.is_empty():
			var f: Dictionary = sim._frames.back()
			if f.kind=="damage" and int(f.target)==target:
				var p: Dictionary = sim._players[target]
				f.yj4_first_hit = int(p.get("yj4_hit_turn",-1)) != sim._turn
				p.yj4_hit_turn = sim._turn
		return
	if not F.is_use(kind,event) or a!=sim._active or a<0:
		return
	if sim._has_skill(a,JING):
		sim._hero_turn.yj4_used=int(sim._hero_turn.get("yj4_used",0))+1
	if sim._phase!="play" or (not sim._native_batch05() and not sim._has_skill(a,JIAN)):
		return
	var face: Dictionary=event.get("j16_effective_face",event.get("shown",{}))
	if face.is_empty() and event.get("materials",[]).size()==1 and event.materials[0] is Dictionary:
		face=event.materials[0]
	var suit:=String(event.get("effective_suit",face.get("suit",""))) if sim._native_batch05() else String(face.get("suit",""))
	var now:=[suit, int(face.get("rank",0))]
	var last: Array=sim._hero_turn.get("yj4_last_face",[]) if sim._hero_turn.get("yj4_jian_epoch",-1)==F.epoch(sim) else []
	sim._hero_turn.yj4_jian_epoch=F.epoch(sim)
	sim._hero_turn.yj4_last_face=now
	if not last.is_empty() and ((now[0] in ["club","spade","heart","diamond"] and now[0]==last[0]) or (now[1]>0 and now[1]==last[1])):
		for key:String in ([JIAN,sim.Hand16.JIAN] if sim._native_batch05() else [JIAN]):
			if sim._has_skill(a,key):_queue(sim,a,key)

static func flush(sim) -> bool:
	var q: Array=sim._v5_state.get("yj4_hand_queue",[])
	while not q.is_empty():
		var x: Array=q.pop_front()
		if sim._present(x[0]) and sim._has_skill(x[0],x[1]):
			_start(sim,x[0],x[1],"draw_offer")
			return true
	return false

static func wants_play_end(sim, actor: int) -> bool:
	return sim._has_skill(actor,JING) and int(sim._hero_turn.get("yj4_used",0))>=int(sim._players[actor].hp)

static func play_end(sim, actor: int) -> bool:
	if wants_play_end(sim,actor) and sim._hero_turn.get("yj4_jing_epoch",-1)!=F.epoch(sim):
		sim._hero_turn.yj4_jing_epoch=F.epoch(sim)
		_start(sim,actor,JING,"draw_offer")
		return true
	return false

static func end_phase(sim, actor: int) -> bool:
	for key: String in ([JU,BING,sim.Hand16.BING] if sim._native_batch05() else [JU,BING]):
		if not sim._has_skill(actor,key) or sim._hero_turn.get("yj4_end_"+key,false):
			continue
		sim._hero_turn["yj4_end_"+key]=true
		if key==JU and not _nonbasic(sim,actor).is_empty() and not L.seats(sim,actor,false).is_empty():
			_start(sim,actor,key,"cost",{"picked":[]})
			return true
		if key in [BING,sim.Hand16.BING] and not sim._players[actor].hand.is_empty():
			_start(sim,actor,key,"reveal")
			return true
	return false

static func prevent_trick(sim, f: Dictionary) -> bool:
	if F.Cat.category(String(f.effect))!=1:
		return false
	var source:=int(f.source)
	var target:=int(f.target)
	var owner:=source if source>=0 and sim._has_skill(source,WU) else target
	if not sim._has_skill(owner,WU):
		return false
	L.skill(sim,owner,WU)
	sim._emit("damage_prevented",{"actor":source,"target":target,"card":f.effect,"skill":WU})
	F.close(sim)
	return true

static func after_damage(sim, f: Dictionary) -> bool:
	var target:=int(f.target)
	if f.has("yj4_first_hit") and not f.get("yj4_shi_done",false) and sim._present(target) and sim._has_skill(target,SHI):
		f.yj4_shi_done=true
		if sim._native_batch05():
			# The client selects sounds from the HP change, not from the damage notification alone.
			if not f.yj4_first_hit or sim._can_recover(target):
				sim._emit("skill",{"actor":target,"skill":SHI,"native_sound_time":1 if f.yj4_first_hit else 2})
		else:L.skill(sim,target,SHI)
		if f.yj4_first_hit:
			sim._heal(target,target,SHI)
		else:
			Life.lose_hp(sim,target,1,SHI)
		return true
	var seen: Array=f.get("yj4_yao_seen",[])
	for seat: int in [int(f.source),target]:
		if seat<0 or seat in seen or not sim._present(seat) or not sim._has_skill(seat,YAO) or sim._players[seat].get("yj4_yao_turn",-1)==sim._turn:
			continue
		seen.append(seat)
		f.yj4_yao_seen=seen
		if L.seats(sim,seat,false).any(func(t:int)->bool:return sim._players[t].hand.size()!=sim._players[seat].hand.size()):
			_start(sim,seat,YAO,"hand_peer")
			return true
	return false

static func step(sim, f: Dictionary) -> void:
	var owner:=int(f.source)
	if not sim._present(owner):
		F.close(sim)
		return
	var actor:=owner
	var opts: Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"draw_offer":
			opts.append(F.choice(sim,f,"yj4_draw","摸两张牌" if f.effect==JING else "摸一张牌"))
			optional=true
		"cost":
			var ids: Array=_nonbasic(sim,owner) if f.effect==JU else F.payables(sim,owner)
			for id: int in ids:
				if id not in f.picked:
					opts.append(F.card_option(sim,f,"yj4_cost",id))
			hint="慎行：选择两张牌" if f.effect in [SHEN,sim.Hand16.SHEN] else "选择要弃置的牌"
			optional=true
		"target":
			var peers: Array=_richest_hp(sim,owner) if f.effect==SAN else L.seats(sim,owner,false)
			for seat: int in peers:
				opts.append(F.peer_option(sim,f,"yj4_target",seat))
			optional=true
		"remedy":
			actor=int(f.target)
			if not sim._present(actor):
				F.close(sim)
				return
			opts.append(F.choice(sim,f,"yj4_rem_draw","摸两张牌"))
			if sim._can_recover(actor):
				opts.append(F.choice(sim,f,"yj4_rem_heal","回复1点体力"))
			if sim._players[actor].get("hero_face_down",false) or sim._players[actor].get("linked",false):
				opts.append(F.choice(sim,f,"yj4_rem_restore","复原武将牌"))
		"reveal":
			opts.append(F.choice(sim,f,"yj4_reveal","展示所有手牌"))
			optional=true
		"beneficiaries":
			for p: int in L.seats(sim,owner):
				if p not in f.chosen and f.chosen.size()<int(f.limit):
					opts.append(F.peer_option(sim,f,"yj4_bing_peer",p))
			opts.append(F.choice(sim,f,"yj4_bing_done","完成选择（%d）"%f.chosen.size()))
		"hand_peer":
			for p: int in L.seats(sim,owner,false):
				var delta:int=sim._players[p].hand.size()-sim._players[owner].hand.size()
				if delta!=0:
					var o:=F.peer_option(sim,f,"yj4_strip" if delta>0 else "yj4_help",p)
					o.label=("弃置手牌 · " if delta>0 else "令其摸牌 · ")+String(o.label)
					opts.append(o)
			optional=true
	F.ask(sim,f,actor,opts,optional,ASK,hint)

static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var key:=String(f.effect)
	if op.action == MaterialEdit.COMMIT:
		var result := op.duplicate()
		if key == SAN:
			f.picked = op.materials
			result.action = "yj4_target"
		else:
			f.picked = [op.materials[0]]
			result.action = "yj4_cost"
			result.card = int(op.materials[1])
		apply(sim, actor, result, f)
		return
	match String(op.action):
		"pass": F.close(sim)
		"yj4_draw":
			F.close(sim)
			L.skill(sim,actor,key)
			sim._draw(actor,2 if key==JING else 1)
		"yj4_cost":
			f.picked.append(int(op.card))
			if key in [SHEN,sim.Hand16.SHEN]:
				if f.picked.size()==2:
					F.close(sim)
					if key==sim.Hand16.SHEN and not f.picked.all(func(id:int)->bool:return id in F.payables(sim,actor)):return
					var n:=1
					if key==sim.Hand16.SHEN:
						if not sim.Hand16.can_shen(sim,actor):return
						sim.Hand16.paid_shen(sim)
						if C.is_red(sim.Wu.suit(sim,actor,int(f.picked[0])))!=C.is_red(sim.Wu.suit(sim,actor,int(f.picked[1]))):n=2
					L.skill(sim,actor,key)
					sim._native_move_begin()
					for id: int in f.picked:
						sim._discard_held(actor,id,key)
					sim._native_move_end()
					if sim._present(actor):
						if key==sim.Hand16.SHEN:sim._draw(actor,n,[],key)
						else:sim._draw(actor,1)
			else:
				f.step="target"
		"yj4_target":
			var target:=int(op.target)
			f.target=target
			if key==SAN:
				sim._hero_turn.yj4_san=F.epoch(sim)
				F.close(sim)
			else:
				f.step="remedy"
			L.skill(sim,actor,key)
			sim._discard_held(actor,int(f.picked[0]),key)
			if key==SAN and sim._present(target):
				F.damage(sim,actor,target,key)
		"yj4_rem_draw","yj4_rem_heal","yj4_rem_restore":
			F.close(sim)
			if op.action=="yj4_rem_draw":
				sim._draw(actor,2)
			elif op.action=="yj4_rem_heal":
				sim._heal(int(f.source),actor,key)
			else:
				if sim._players[actor].get("hero_face_down",false):
					Vital._flip(sim,actor,key)
				if sim._players[actor].get("linked",false):
					sim._set_linked(actor,false,key)
		"yj4_reveal":
			var faces: Array=sim._players[actor].hand.map(func(id:int)->Dictionary:return sim._public_card(id))
			L.skill(sim,actor,key)
			sim._emit("reveal_hand_cards",{"actor":actor,"skill":key,"shown_cards":faces,"amount":faces.size()})
			var uniform_color:=not faces.is_empty() and faces.all(func(face:Dictionary)->bool:return C.is_red(face.suit)==C.is_red(faces[0].suit))
			if key==sim.Hand16.BING and not faces.is_empty():
				var first:int=sim._players[actor].hand[0]
				uniform_color=sim._players[actor].hand.all(func(id:int)->bool:return C.is_red(sim.Wu.suit(sim,actor,id))==C.is_red(sim.Wu.suit(sim,actor,first)))
			var uniform_kind:bool=key==sim.Hand16.BING and not faces.is_empty() and faces.all(func(face:Dictionary)->bool:return F.Cat.category(face.type)==F.Cat.category(faces[0].type))
			if not uniform_color and not uniform_kind:
				F.close(sim)
			else:
				f.chosen=[]
				f.limit=faces.size()
				f.step="beneficiaries"
		"yj4_bing_peer": f.chosen.append(int(op.target))
		"yj4_bing_done":
			F.close(sim)
			for seat: int in L.seats(sim,actor):
				if seat in f.chosen:
					sim._draw(seat,1)
		"yj4_strip","yj4_help":
			var peer:=int(op.target)
			F.close(sim)
			L.skill(sim,actor,key)
			sim._players[actor].yj4_yao_turn=sim._turn
			if op.action=="yj4_strip" and not sim._players[peer].hand.is_empty():
				sim._remove_zone_card(peer,{"action":"hidden"},key,actor)
			elif op.action=="yj4_help":
				sim._draw(peer,1)
