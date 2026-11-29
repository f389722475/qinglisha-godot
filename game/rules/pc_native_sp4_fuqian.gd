extends RefCounted
## 578 傅佥. CharacterData + SpellData 890/891 and PC sp/JueYong; resolution lives at the card frame, not at HP loss.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Life := preload("res://rules/pc_card_variant_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const FRAME := "b4_sp_jue"
const ASK := "pc_native_sp4_fuqian_choice"
const PLAY := "pc_native_sp4_fuqian_play"
const PO := "sp4_pojiang"
const JUE := "sp4_jueyong"

static func _available(sim,a:int)->Array:
	return L.he(sim,a).filter(func(id:int)->bool:
		var name:=String(sim._cards[id].type)
		return id in sim._players[a].hand or not (C.Advanced.VEHICLES.has(name) or name in C.Advanced.IMMOBILE))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,PO) and sim._hero_turn.get("sp4_po_epoch",-1)!=F.epoch(sim) and not _available(sim,a).is_empty() and not L.seats(sim,a,false).is_empty():
		opts.append(F.root(sim,PLAY,PO,"发动破降"))

static func open(sim,a:int)->void:
	F.start(sim,FRAME,a,PO,"give")

static func capture(sim,f:Dictionary)->bool:
	if not f.get("sp4_literal",false) or f.get("sp4_jue_replay",false) or f.get("sp4_jue_canceled",false) or f.get("delay_resolution",false):return false
	var id:=int(f.material)
	if id<0 or id not in sim._ordering or f.effect in ["tao","jiu"] or sim._cards[id].type!=f.effect:return false
	if f.get("materials",[id]).size()!=1:return false
	var seats:Array=sim._native_declared_targets(f)
	if seats.size()!=1:return false
	var t:=int(seats[0])
	if t<0 or not sim._present(t) or not sim._has_skill(t,JUE):return false
	var pile:=L.pile(sim,t,JUE)
	if pile.size()>=int(sim._players[t].hp):return false
	sim._ordering.erase(id)
	pile.append(id)
	L._assign(sim,t,JUE,pile)
	var p:Dictionary=sim._players[t]
	if not p.has("sp4_jue_sources"):p.sp4_jue_sources={}
	p.sp4_jue_sources[str(id)]=int(f.source)
	f.sp4_jue_canceled=true
	f.step="finish"
	if sim._native_reaction_hero_rules():L.skill(sim,t,JUE)
	sim._emit("target_canceled",{"actor":t,"target":t,"source":f.source,"card":f.effect,"skill":JUE})
	sim._emit("general_store",{"actor":t,"source":f.source,"pile":JUE,"amount":1,"skill":JUE,"shown":sim._public_card(id)})
	L.pile_changed(sim,false)
	return true

static func ignore_limit(sim,a:int,id:int)->bool:
	return a==sim._active and id in sim._hero_turn.get("sp4_po_cards",[])

static func lost(sim,a:int,id:int)->void:
	if a==sim._active and sim._hero_turn.has("sp4_po_cards"):
		sim._hero_turn.sp4_po_cards.erase(id)

static func _clear(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	p.erase("sp4_jue_sources")
	var pile:=L.pile(sim,a,JUE)
	if pile.is_empty():return
	var ids:=pile.duplicate()
	pile.clear()
	for id:int in ids:sim._to_discard(id)
	L.pile_changed(sim,true)
	sim._emit("general_clear",{"actor":a,"pile":JUE,"amount":ids.size()})

static func end_phase(sim,a:int)->bool:
	if not sim._has_skill(a,JUE) or L.pile(sim,a,JUE).is_empty() or sim._hero_turn.get("sp4_jue_end",false):return false
	sim._hero_turn.sp4_jue_end=true
	# Snapshot only the ordered IDs due now; a new independent use never enters the middle of this queue.
	F.start(sim,FRAME,a,JUE,"replay",{"due":L.pile(sim,a,JUE).duplicate()})
	return true

static func _can_replay(sim,caster:int,t:int,id:int)->bool:
	if caster<0 or not sim._present(caster) or not sim._present(t) or sim._native_no_more_uses(caster):return false
	var card:=String(sim._cards[id].type)
	var p:Dictionary=sim._players[t]
	var k:=String(C.definition(card).get("kind",""))
	var black:=not C.is_red(String(sim._cards[id].suit))
	if not sim._native_target_allowed(caster,t,card,black) or sim._native_blocked_target(t,card):return false
	if k in sim._equip_slots():return caster==t and not sim._native_area_closed(t,k)
	if k=="delayed":
		if C.DELAYED.has(card):return sim._can_place_judgment(caster,p,card,true)
		return not sim._native_area_closed(t,"judgment") and not sim._has_judgment(p,card)
	match card:
		"sha":return caster!=t and not sim._native_sha_forbidden(caster)
		"guohe","shunshou":return caster!=t and not sim._zone_choices(t,true,caster).is_empty()
		"huogong":return not p.hand.is_empty()
		"juedou":return caster!=t
		"jiedao":return caster!=t and int(p.weapon)>=0 and not _victims(sim,t).is_empty()
	return true

static func _victims(sim,t:int)->Array:
	return L.seats(sim,t,false).filter(func(b:int)->bool:return sim._sha_in_range(t,b,sim._equipment(t,"weapon"),false,true))

static func _withdraw(sim,a:int,id:int)->void:
	L.pile(sim,a,JUE).erase(id)
	sim._players[a].get("sp4_jue_sources",{}).erase(str(id))
	L.pile_changed(sim,true)

static func _use(sim,owner:int,caster:int,id:int,victim:=-1)->void:
	_withdraw(sim,owner,id)
	sim._ordering.append(id)
	sim._emit("general_take",{"actor":caster,"target":owner,"pile":JUE,"shown":sim._public_card(id),"amount":1,"skill":JUE})
	sim._play_card(caster,owner,id,sim._cards[id].type,"",victim,false,[owner],false,true,false,true)

static func pojiang_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("kind") != FRAME or f.get("effect") != PO or f.get("step") != "give" \
			or int(f.source) != actor or d.get("kind") != ASK or d.get("effect") != PO \
			or d.get("stage") != "give" or int(d.actor) != actor:
		return {}
	var peers := L.seats(sim, actor, false)
	if peers.is_empty(): return {}
	var spec := MaterialEdit.make(MaterialEdit.cards(d, "sp4_po_give"), 1, 1, peers)
	if not spec.is_empty():
		# One owned hand/equipped card is needed before portraits can light.
		spec.targets_after_material = true
	return spec


static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):
		F.close(sim)
		return
	var actor:=a
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"give":
			for id:int in _available(sim,a):opts.append(F.card_option(sim,f,"sp4_po_give",id))
		"peer":
			for t:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"sp4_po_peer",t))
		"replay":
			while not f.due.is_empty():
				var id:=int(f.due.pop_front())
				if id not in L.pile(sim,a,JUE):continue
				var caster:=int(sim._players[a].get("sp4_jue_sources",{}).get(str(id),-1))
				if not _can_replay(sim,caster,a,id):
					_withdraw(sim,a,id)
					sim._to_discard(id)
					sim._emit("general_discard",{"actor":a,"pile":JUE,"shown":sim._public_card(id),"skill":JUE})
					return
				if sim._cards[id].type=="jiedao":
					f.card_due=id
					f.caster=caster
					f.step="collateral"
					return
				_use(sim,a,caster,id)
				return
			F.close(sim)
			return
		"collateral":
			actor=int(f.caster)
			var id:=int(f.card_due)
			if not _can_replay(sim,actor,a,id):
				f.due.push_front(id)
				f.step="replay"
				return
			for t:int in _victims(sim,a):opts.append(F.peer_option(sim,f,"sp4_jue_collateral",t))
	F.ask(sim,f,actor,opts,f.step!="collateral",ASK,"绝勇：原使用者选择借刀出杀目标" if f.step=="collateral" else "破降：交给一名其他角色一张牌")

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	match String(op.action):
		"pass":F.close(sim)
		"sp4_po_give":
			f.material=int(op.card)
			f.step="peer"
		"sp4_po_peer", MaterialEdit.COMMIT:
			var t := int(op.target)
			var id := int(op.materials[0]) if op.action == MaterialEdit.COMMIT else int(f.material)
			F.close(sim)
			if id not in _available(sim,a):return
			sim._hero_turn.sp4_po_epoch=F.epoch(sim)
			if sim._native_reaction_hero_rules():L.skill(sim,a,PO)
			L.give(sim,a,t,id,PO)
			var receipt:Array[int]=[]
			sim._draw(a,3,receipt,PO)
			var exempt:Array=sim._hero_turn.get("sp4_po_cards",[])
			for drawn:int in receipt:
				if drawn not in exempt:exempt.append(drawn)
			sim._hero_turn.sp4_po_cards=exempt
			_clear(sim,a)
			Life.lose_hp(sim,a,1,PO)
		"sp4_jue_collateral":
			f.step="replay"
			_use(sim,int(f.source),a,int(f.card_due),int(op.target))
