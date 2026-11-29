extends RefCounted
## Real HE transfers. BoMing counts gifts in ONE play phase, SheYi commits
## its once-per-round charge only after a sufficient, single transfer.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const R := preload("res://rules/pc_native_zhi_reserves.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const FRAME := "b5_zhi_gifts"
const PLAY := "pc_native_zhi5_gift_play"
const ASK := "pc_native_zhi5_gift_choice"
const BO := "zhi_boming"
const E := "zhi_ejian"
const SHE := "zhi_sheyi"
const TIAN := "zhi_tianyin"

static func costs(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return G.AE.payable(sim,a,id))

static func _given(sim,a:int)->int:
	var p:Dictionary=sim._players[a]
	return int(p.get("b5_bo_given",0)) if p.get("b5_bo_epoch",-1)==F.epoch(sim) else 0

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,BO) and _given(sim,a)<2 and not L.seats(sim,a,false).is_empty() and not G.transferable(sim,a).is_empty():
		opts.append(F.root(sim,PLAY,BO,"博名：交给一名其他角色一张牌"))

static func end_phase(sim,a:int)->bool:
	if sim._hero_turn.get("turned_skip",false):return false
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,BO) and p.get("b5_bo_bonus",-1)==sim._turn:
		p.erase("b5_bo_bonus")
		L.skill(sim,a,BO)
		sim._draw(a,1,[],BO)
		return true
	if sim._has_skill(a,TIAN) and p.get("b5_tian_end",-1)!=F.epoch(sim):
		p.b5_tian_end=F.epoch(sim)
		var missing:Array=[0,1,2].filter(func(cat:int)->bool:return cat not in R.categories(sim,a))
		if missing.is_empty() or not sim._deck.any(func(id:int)->bool:return F.Cat.category(String(sim._cards[id].type)) in missing):return false
		L.skill(sim,a,TIAN)
		R.take_set(sim,a,missing,TIAN)
		return true
	return false

static func prevents(sim,f:Dictionary,amount:int)->bool:
	var t:=int(f.target)
	for a:int in L.seats(sim,t,false):
		var p:Dictionary=sim._players[a]
		var n:=maxi(1,int(p.hp))
		var stamp:="b5_she_offer_"+str(a)
		if f.get(stamp,false) or not sim._has_skill(a,SHE) or int(sim._players[t].hp)>=int(p.hp) or p.get("b5_she_round",-1)==sim._round or G.transferable(sim,a).size()<n:continue
		f[stamp]=true
		f.b5_she_amount=amount
		f.step="b5_she_resume"
		F.start(sim,FRAME,a,SHE,"she_pay",{"target":t,"needed":n,"picked":[],"ref":int(f.id)})
		return true
	return false

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"bo_card":
			for id:int in G.transferable(sim,a):opts.append(F.card_option(sim,f,"b5_bo_card",id))
			F.ask(sim,f,a,opts,true,ASK,"博名：选择交出的牌")
		"bo_peer":
			for peer:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"b5_bo_peer",peer))
			F.ask(sim,f,a,opts,true,ASK,"博名：选择收牌人")
		"evil":
			opts.append(F.choice(sim,f,"b5_e_damage","受到许靖造成的1点伤害"))
			opts.append(F.choice(sim,f,"b5_e_discard","亮出全部手牌，弃置所有同类型的手牌和装备"))
			F.ask(sim,f,t,opts,false,ASK,"恶荐：选择一项")
		"she_pay":
			for id:int in G.transferable(sim,a):
				if id not in f.picked:opts.append(F.card_option(sim,f,"b5_she_card",id))
			if f.picked.size()>=int(f.needed):opts.append(F.choice(sim,f,"b5_she_commit","交牌并防止此次伤害"))
			F.ask(sim,f,a,opts,true,ASK,"舍裔：至少交出%d张牌，已选%d张"%[int(f.needed),f.picked.size()])

static func apply(sim,who:int,op:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var p:Dictionary=sim._players[a]
	match String(op.action):
		"pass":F.close(sim)
		"b5_bo_card":
			f.card=int(op.card)
			f.step="bo_peer"
		"b5_bo_peer":
			var t:=int(op.target)
			var id:=int(f.card)
			var h:=_given(sim,a)
			F.close(sim)
			if id not in G.transferable(sim,a):return
			L.skill(sim,a,BO)
			if G.send(sim,a,t,[id],BO)!=1:return
			p.b5_bo_epoch=F.epoch(sim)
			p.b5_bo_given=h+1
			if h+1>=2:p.b5_bo_bonus=sim._turn
			var cat:=F.Cat.category(String(sim._cards[id].type))
			var used:Array=p.get("b5_e_done",[])
			if sim._has_skill(a,E) and t not in used and L.he(sim,t).any(func(other:int)->bool:return other!=id and F.Cat.category(String(sim._cards[other].type))==cat):
				used.append(t)
				p.b5_e_done=used
				L.skill(sim,a,E)
				F.start(sim,FRAME,a,E,"evil",{"target":t,"category":cat})
		"b5_e_damage":
			F.close(sim)
			F.damage(sim,a,who,E)
		"b5_e_discard":
			F.close(sim)
			G.Deck.reveal(sim,who,E,sim._players[who].hand.duplicate())
			var lion:=false
			sim._native_move_begin()
			for id:int in costs(sim,who):
				if F.Cat.category(String(sim._cards[id].type))==int(f.category):
					if sim._discard_held(who,id,E,true):lion=true
			sim._native_move_end()
			if lion and sim._present(who):sim._heal(who,who,"baiyin")
		"b5_she_card":f.picked.append(int(op.card))
		"b5_she_commit":
			var parent:=H.parent_card(sim,int(f.ref))
			F.close(sim)
			var valid:=G.transferable(sim,a)
			if parent.is_empty() or f.picked.size()<int(f.needed) or not f.picked.all(func(id:int)->bool:return id in valid):return
			if G.send(sim,a,int(f.target),f.picked,SHE)<int(f.needed):return
			p.b5_she_round=sim._round
			parent.b5_prevent_key=SHE
			parent.step="b5_zhi_prevented"
			L.skill(sim,a,SHE)
