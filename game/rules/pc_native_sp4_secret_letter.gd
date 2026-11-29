extends RefCounted
## PC 蒋干 30018（军争身份分支）；盗书只改变私有展示，不改实体手牌、公开历史或花色点数。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const From := preload("res://rules/pc_native_batch04_sha_windows.gd")
const FRAME := "b4_secret_letter"
const ASK := "pc_native_sp4_letter_choice"
const PLAY := "pc_native_sp4_letter_play"
const LETTER := "sp4_daoshu"
const PARDON := "sp4_daizui"
const PILE := "释"

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if not sim._has_skill(a,LETTER) or int(sim._players[a].get("b4_letter_epoch",-1))==F.epoch(sim):return
	for t:int in L.seats(sim,a,false):
		if sim._players[t].hand.size()>=2:
			var op:Dictionary=sim._opt(PLAY,-1,t,LETTER,LETTER)
			op.label="盗书："+String(sim._hero_profile(sim._players[t].hero).name)
			opts.append(op)

static func open(sim,a:int,t:int)->void:
	var pool:Array=[]
	for face:Dictionary in sim._cards:
		var k:=String(face.type)
		if k not in pool:pool.append(k)
	if pool.size()<2 or sim._players[t].hand.size()<2:return
	var sample:Array=[]
	for i in mini(3,pool.size()):sample.append(pool.pop_at(sim._rng.pick(pool.size())))
	sim._players[a].b4_letter_epoch=F.epoch(sim)
	L.skill(sim,a,LETTER)
	F.start(sim,FRAME,a,LETTER,"mask",{"peer":t,"names":sample})

static func _faces(sim,f:Dictionary)->Array:
	# Resolve only the actual material(s) responsible for this damage, not every card under an ancestor.
	var ids:Array=[]
	for id:int in f.get("materials",[int(f.get("material",-1))]):
		if id>=0 and id not in ids and (id in sim._ordering or id in sim._discard):ids.append(id)
	return ids

static func prevent(sim,f:Dictionary,n:int)->bool:
	var a:=int(f.target)
	var t:=int(f.source)
	var p:Dictionary=sim._players[a]
	if f.get("b4_pardon_asked",false) or not sim._has_skill(a,PARDON) or p.get("b4_pardon_spent",false) or t<0 or not sim._present(t):return false
	if n-mini(n,int(p.get("b4_shield",0)))<int(p.hp) or _faces(sim,f).is_empty():return false
	f.b4_pardon_asked=true
	f.sp4_ji_amount=n
	f.step="b4_jishan_resume"
	F.start(sim,FRAME,a,PARDON,"pardon",{"peer":t,"ref":int(f.id)})
	return true

static func turn_end(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		var pile:=L.pile(sim,a,PILE)
		if pile.is_empty():continue
		var cards:=pile.duplicate()
		pile.clear()
		L.pile_changed(sim,false)
		sim._gain_hand_many(a,cards,PARDON)
		sim._native_sp4_after_gain(a,cards.size())
		sim._emit("gain",{"actor":a,"skill":PARDON,"amount":cards.size(),"shown_cards":D.faces(sim,cards)})
		return true
	return false

static func cleanup(sim,a:int)->void:
	var pile:=L.pile(sim,a,PILE)
	for id:int in pile.duplicate():
		pile.erase(id)
		sim._to_discard(id)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.peer)
	if not sim._present(a) or not sim._present(t):
		F.close(sim)
		return
	var who:=a
	var opts:Array[Dictionary]=[]
	var hint:=""
	match String(f.step):
		"mask":
			who=t
			for id:int in sim._players[t].hand:
				for k:String in f.names:
					if String(sim._cards[id].type)==k:continue
					var op:=F.card_option(sim,f,"sp4_letter_mask",id)
					op.id+=":"+k
					op.alias=k
					op.label+=" → "+F.C.card_name(k)
					opts.append(op)
			hint="盗书：选择一张自己的手牌，用三个随机牌名之一伪装；不能与原牌名相同"
		"guess":
			for i in f.slots.size():
				var show:Dictionary=f.slots[i]
				var op:=F.choice(sim,f,"sp4_letter_guess","%s　%s%d"%[F.C.card_name(show.type),show.suit,show.rank],-1,t)
				# No real card ID, native face ID, ordering or correct-answer bit is ever sent to the guesser.
				op.id+=":"+str(i)
				op.slot=i
				op.display_face=show.duplicate()
				opts.append(op)
			hint="盗书：找出对方伪装的一张牌"
		"pardon":
			opts.append(F.choice(sim,f,"sp4_letter_pardon","消耗限定技，防止这次致命伤害",-1,t))
			hint="戴罪：将造成伤害的实体牌置于来源武将牌上，回合结束后其收回"
	F.ask(sim,f,who,opts,f.step=="pardon",ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var owner:=int(f.source)
	var t:=int(f.peer)
	match String(o.action):
		"pass":F.close(sim)
		"sp4_letter_mask":
			var ids:Array=sim._players[a].hand.duplicate()
			sim._rng.shuffle(ids)
			var slots:Array=[]
			for i in ids.size():
				var c:Dictionary=sim._cards[int(ids[i])]
				var masked:bool=int(ids[i])==int(o.card)
				if masked:f.correct=i
				slots.append({"type":o.alias if masked else c.type,"suit":c.suit,"rank":c.rank})
			f.slots=slots
			f.step="guess"
		"sp4_letter_guess":
			F.close(sim)
			var ok:=int(o.slot)==int(f.correct)
			sim._emit("skill_result",{"actor":owner,"target":t,"skill":LETTER,"correct":ok})
			if ok:F.damage(sim,owner,t,LETTER)
			elif sim._players[owner].hand.size()<2:F.L.CV.lose_hp(sim,owner,1,LETTER)
			else:
				var pool:=F.payables(sim,owner).filter(func(id:int)->bool:return id in sim._players[owner].hand)
				sim._native_move_begin(owner)
				for i in mini(2,pool.size()):sim._discard_held(owner,int(pool.pop_at(sim._rng.pick(pool.size()))),LETTER)
				sim._native_move_end()
		"sp4_letter_pardon":
			var ref:=From._frame(sim,int(f.ref))
			F.close(sim)
			if ref.is_empty() or sim._frames.is_empty() or int(sim._frames.back().id)!=int(ref.id):return
			var ids:=_faces(sim,ref)
			if ids.is_empty():return
			sim._players[owner].b4_pardon_spent=true
			var pile:=L.pile(sim,t,PILE)
			for id:int in ids:
				sim._ordering.erase(id)
				sim._discard.erase(id)
				pile.append(id)
			L._assign(sim,t,PILE,pile)
			L.pile_changed(sim,true)
			L.skill(sim,owner,PARDON)
			sim._emit("general_store",{"actor":t,"skill":PARDON,"pile":PILE,"shown_cards":D.faces(sim,ids)})
			sim._emit("damage_prevented",{"actor":t,"target":owner,"skill":PARDON,"card":ref.effect,"amount":int(ref.sp4_ji_amount)})
			sim._frames.pop_back()
