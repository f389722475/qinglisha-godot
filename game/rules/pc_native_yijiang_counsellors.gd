extends RefCounted
## 一将陈宫 / 张春华 / 步练师 / 满宠。选择窗口由实际付牌人作答，见证牌按规则公开。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Cat := preload("res://rules/pc_native_sp_recon_rules.gd")
const React := preload("res://rules/pc_native_reaction_rules.gd")
const Life := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b4_yj_counsellors"
const ASK := "pc_native_yj4_counsel_choice"
const PLAY := "pc_native_yj4_counsel_play"
const MING := "yj_mingce"
const ZHI := "yj_zhichi"
const JUE := "yj_jueqing"
const SHANG := "yj_shangshi"
const AN := "yj_anxu"
const ZHUI := "yj_zhuiyi"
const JUN := "yj_junxing"
const YU := "yj_yuce"

static func _kind(sim,id:int)->int:
	return Cat.category(sim._cards[id].type)

static func _hand_cost(sim,a:int)->Array:
	return sim._native_sp_discard_cards(a,sim._players[a].hand)

static func _gifts(sim,a:int)->Array:
	return L.he(sim,a).filter(func(id:int)->bool:
		var face:=String(sim._cards[id].type)
		return (face=="sha" or _kind(sim,id)==2) and (id in sim._players[a].hand or not (F.C.Advanced.VEHICLES.has(face) or face in F.C.Advanced.IMMOBILE)))

static func _receivers(sim,a:int,exclude:int)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:return t!=exclude)

static func _duos(sim,a:int)->Array:
	var out:Array=[]
	for rich:int in L.seats(sim,a,false):
		for poor:int in L.seats(sim,a,false):
			if rich!=poor and sim._players[rich].hand.size()>sim._players[poor].hand.size():out.append([rich,poor])
	return out

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	for key:String in [MING,AN,JUN]:
		if not sim._has_skill(a,key) or sim._hero_turn.get("yj4_once_"+key,-1)==F.epoch(sim):continue
		if key==AN and not _duos(sim,a).is_empty():opts.append(F.root(sim,PLAY,key,"发动安恤"))
		if key==JUN and not _hand_cost(sim,a).is_empty() and not L.seats(sim,a,false).is_empty():opts.append(F.root(sim,PLAY,key,"发动峻刑"))
		if key==MING and not _gifts(sim,a).is_empty() and not L.seats(sim,a,false).is_empty():opts.append(F.root(sim,PLAY,key,"发动明策"))

static func open(sim,a:int,key:String)->void:
	F.start(sim,FRAME,a,key,("gift" if key==MING else ("duo" if key==AN else "jun_cost")),{"picked":[]})

static func _commit(sim,a:int,key:String)->void:
	sim._hero_turn["yj4_once_"+key]=F.epoch(sim)
	L.skill(sim,a,key)

static func _sha_peers(sim,a:int)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:
		return sim._native_sp_raid_target_ok(a,t) and sim._native_attack_contains(a,t,sim._distance(a,t)<=sim._attack_reach(a,sim._equipment(a,"weapon"))))

static func replace_damage(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	var t:=int(f.target)
	if a<0 or t<0 or int(f.get("amount",1))<=0 or not sim._present(t) or not sim._present(a) or not sim._has_skill(a,JUE):return false
	var amount:=int(f.get("amount",1))
	F.close(sim)
	L.skill(sim,a,JUE)
	# This is loss of HP, not damage: no propagation, armor, damage statistics, or damage-triggered reward.
	Life.lose_hp(sim,t,amount,JUE)
	return true

static func ineffective(sim,f:Dictionary)->bool:
	var t:=int(f.get("target",-1))
	if t<0 or sim._players[t].get("yj4_zhi_turn",-1)!=sim._turn:return false
	if not (f.effect=="sha" and f.step=="sha_guard") and not (f.step in ["counter","resolve"] and not f.get("delay_resolution",false) and F.C.definition(f.effect).get("kind","")=="trick"):return false
	sim._emit("card_ineffective",{"actor":f.source,"target":t,"card":f.effect,"skill":ZHI})
	f.step=sim._after_card_target(f)
	return true

static func damaged(sim,f:Dictionary)->bool:
	var t:=int(f.target)
	if not sim._present(t):return false
	if t!=sim._active and sim._has_skill(t,ZHI) and sim._players[t].get("yj4_zhi_turn",-1)!=sim._turn:
		sim._players[t].yj4_zhi_turn=sim._turn
		L.skill(sim,t,ZHI)
	if sim._has_skill(t,YU) and not sim._players[t].hand.is_empty() and not f.get("yj4_yu_asked",false):
		f.yj4_yu_asked=true
		F.start(sim,FRAME,t,YU,"reveal",{"attacker":int(f.source)})
		return true
	return false

static func wake(sim,a:int)->void:
	if a<0 or sim._phase in ["setup","finished"] or not sim._present(a) or not sim._has_skill(a,SHANG):return
	var seats:Array=sim._v5_state.get("yj4_shang_pending",[])
	if a not in seats:seats.append(a)
	sim._v5_state.yj4_shang_pending=seats

static func observe(sim,kind:String,event:Dictionary)->void:
	if kind in ["hp_loss","damage","heal","max_hp"]:wake(sim,int(event.get("target",event.get("actor",-1))))

static func _lack(sim,a:int)->int:
	var p:Dictionary=sim._players[a]
	return maxi(0,int(p.max_hp)-int(p.hp)-p.hand.size())

static func flush(sim)->bool:
	var q:Array=sim._v5_state.get("yj4_shang_pending",[])
	for i in q.size():
		var a:=int(q.pop_front())
		if a==sim._active and sim._phase=="discard" and sim._hero_turn.get("b4_shang_batch",false) and not sim._hero_turn.get("v4_limit_complete",false):
			q.append(a)
			continue
		if sim._present(a) and sim._has_skill(a,SHANG) and _lack(sim,a)>0:
			F.start(sim,FRAME,a,SHANG,"shang")
			return true
	return false

static func death(sim,killer:int,a:int,reason:String)->bool:
	if sim._players[a].get("yj4_zhui_death",false) or not sim._has_skill(a,ZHUI) or _receivers(sim,a,killer).is_empty():return false
	sim._players[a].yj4_zhui_death=true
	F.start(sim,FRAME,a,ZHUI,"zhui",{"killer":killer,"reason":reason})
	return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("target",-1))
	var actor:=a
	var opt:=false
	var opts:Array[Dictionary]=[]
	var tip:=""
	if f.step=="resume_death":
		F.close(sim)
		sim._after_death_skills(int(f.killer),a,String(f.reason))
		return
	if f.step not in ["zhui","zhui_heal"] and not sim._present(a):
		F.close(sim)
		return
	match String(f.step):
		"shang":
			if _lack(sim,a)<=0:
				F.close(sim)
				return
			opt=true
			opts.append(F.choice(sim,f,"yj4_shang","将手牌摸至已损失体力值"))
		"duo":
			opt=true
			for pair:Array in _duos(sim,a):
				var r:=int(pair[0])
				var poor:=int(pair[1])
				var o:=F.peer_option(sim,f,"yj4_an_duo",r)
				o.id+=":"+str(poor)
				o.poor=poor
				o.label+=" → "+String(sim._hero_profile(sim._players[poor].hero).name)
				opts.append(o)
		"rich_give":
			actor=int(f.rich)
			if not sim._present(actor) or not sim._present(int(f.poor)):
				F.close(sim)
				return
			for id:int in sim._players[actor].hand:opts.append(F.card_option(sim,f,"yj4_an_give",id))
		"equal":
			if sim._players[int(f.rich)].hand.size()!=sim._players[int(f.poor)].hand.size():
				F.close(sim)
				return
			opts.append(F.choice(sim,f,"yj4_an_draw","摸一张牌"))
			if sim._can_recover(a):opts.append(F.choice(sim,f,"yj4_an_heal","回复1点体力"))
		"zhui":
			opt=true
			for peer:int in _receivers(sim,a,int(f.killer)):opts.append(F.peer_option(sim,f,"yj4_zhui",peer))
			if opts.is_empty():
				f.step="resume_death"
				return
		"zhui_heal":
			f.step="resume_death"
			if sim._present(t):sim._heal(a,t,ZHUI)
			return
		"gift":
			opt=true
			for id:int in _gifts(sim,a):opts.append(F.card_option(sim,f,"yj4_ming_card",id))
		"recipient","jun_target":
			opt=true
			for peer:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"yj4_counsel_peer",peer))
		"ming_victim":
			if not sim._present(t):
				F.close(sim)
				return
			for peer:int in _sha_peers(sim,t):opts.append(F.peer_option(sim,f,"yj4_ming_victim",peer))
			if opts.is_empty():
				f.step="ming_decide"
				return
		"ming_decide":
			actor=t
			if not sim._present(actor):
				F.close(sim)
				return
			opts.append(F.choice(sim,f,"yj4_ming_draw","摸一张牌"))
			if f.get("victim",-1) in _sha_peers(sim,t):opts.append(F.peer_option(sim,f,"yj4_ming_sha",int(f.victim)))
		"jun_cost":
			opt=true
			for id:int in _hand_cost(sim,a):
				if id not in f.picked:opts.append(F.card_option(sim,f,"yj4_jun_add",id))
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"yj4_jun_commit","确定弃牌（%d）"%f.picked.size()))
		"jun_defend","yu_defend":
			actor=t if f.step=="jun_defend" else int(f.attacker)
			if actor>=0 and sim._present(actor):
				for id:int in _hand_cost(sim,actor):
					if _kind(sim,id) not in f.types:opts.append(F.card_option(sim,f,"yj4_counsel_pay",id))
			elif f.step=="yu_defend":
				F.close(sim)
				sim._heal(a,a,YU)
				return
			else:
				F.close(sim)
				return
			opts.append(F.choice(sim,f,"yj4_counsel_refuse","翻面并摸%d张牌"%int(f.get("paid",0)) if f.step=="jun_defend" else "不弃置，令其回复体力"))
		"reveal":
			opt=true
			for id:int in sim._players[a].hand:opts.append(F.card_option(sim,f,"yj4_yu_reveal",id))
	F.ask(sim,f,actor,opts,opt,ASK,tip)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	var owner:=int(f.source)
	match String(op.action):
		"pass":
			if f.step=="zhui":f.step="resume_death"
			else:F.close(sim)
		"yj4_shang":
			F.close(sim)
			var n:=_lack(sim,a)
			if n>0:
				L.skill(sim,a,SHANG)
				sim._draw(a,n)
		"yj4_an_duo":
			_commit(sim,a,AN)
			f.rich=int(op.target)
			f.poor=int(op.poor)
			f.step="rich_give"
		"yj4_an_give":
			f.step="equal"
			L.give(sim,a,int(f.poor),int(op.card),AN)
		"yj4_an_heal","yj4_an_draw":
			F.close(sim)
			if op.action=="yj4_an_heal":sim._heal(a,a,AN)
			else:sim._draw(a,1)
		"yj4_zhui":
			L.skill(sim,a,ZHUI)
			f.target=int(op.target)
			f.step="zhui_heal"
			sim._draw(int(op.target),3)
		"yj4_ming_card":
			f.material=int(op.card)
			f.step="recipient"
		"yj4_counsel_peer":
			var t:=int(op.target)
			f.target=t
			if f.effect==MING:
				if int(f.material) not in _gifts(sim,a):
					F.close(sim)
					return
				_commit(sim,a,MING)
				f.step="ming_victim"
				L.give(sim,a,t,int(f.material),MING)
			else:
				var paid:Array=f.picked.filter(func(id:int)->bool:return id in _hand_cost(sim,a))
				if paid.is_empty():
					F.close(sim)
					return
				_commit(sim,a,JUN)
				f.step="jun_defend"
				f.types=[]
				f.paid=paid.size()
				sim._native_move_begin()
				for id:int in paid:
					var cat:=_kind(sim,id)
					if cat not in f.types:f.types.append(cat)
					sim._discard_held(a,id,JUN)
				sim._native_move_end()
		"yj4_ming_victim":
			f.victim=int(op.target)
			f.step="ming_decide"
		"yj4_ming_sha":
			F.close(sim)
			sim._native_sp4_virtual_sha(a,[int(op.target)],MING,"",{"sp4_virtual_sha":true})
		"yj4_ming_draw":
			F.close(sim)
			sim._draw(a,1)
		"yj4_jun_add":f.picked.append(int(op.card))
		"yj4_jun_commit":f.step="jun_target"
		"yj4_counsel_pay":
			F.close(sim)
			sim._discard_held(a,int(op.card),String(f.effect))
		"yj4_counsel_refuse":
			F.close(sim)
			if f.effect==JUN:
				React._flip(sim,a,JUN)
				sim._draw(a,int(f.paid))
			else:sim._heal(owner,owner,YU)
		"yj4_yu_reveal":
			L.skill(sim,a,YU)
			f.types=[_kind(sim,int(op.card))]
			sim._emit("skill_reveal",{"actor":a,"skill":YU,"shown":sim._public_card(int(op.card))})
			f.step="yu_defend"
