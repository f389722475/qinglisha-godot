extends RefCounted
## 星甘宁 523。铃是武将牌上的公开实体，不增加手牌数；只有使用／打出的材料视图会把它列进来。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "b5_star_bells"
const ASK := "pc_native_star5_bell_choice"
const JIN := "star_jinfan"
const SHE := "star_sheque"
const PILE := "star_ling"
const SHE_SPEAR := "b10_bell_spear"

static func bell(sim,a:int,id:int)->bool:
	return id>=0 and id in L.pile(sim,a,PILE)

static func usable(sim,a:int,id:int)->bool:
	return bell(sim,a,id) and sim._has_skill(a,JIN)

static func add_usable(sim,a:int,ids:Array[int])->void:
	var saved:=L.pile(sim,a,PILE)
	if saved.is_empty() or not sim._has_skill(a,JIN):return
	for id:int in saved:
		if id not in ids:ids.append(id)

static func release(sim,a:int,id:int)->bool:
	var saved:=L.pile(sim,a,PILE)
	if id not in saved:return false
	# 使用或打出不是把牌置上武将牌，也不是有角色从该区获得牌（良姻 160/1596）。
	saved.erase(id)
	if sim._present(a) and sim._has_skill(a,JIN):
		var rows:Array=sim._v5_state.get("b10_bell_due",[])
		rows.append({"owner":a,"suit":String(sim._cards[id].suit)})
		sim._v5_state.b10_bell_due=rows
	return true

static func flush(sim)->bool:
	var rows:Array=sim._v5_state.get("b10_bell_due",[])
	if rows.is_empty():return false
	sim._v5_state.erase("b10_bell_due")
	var recipients:Dictionary={}
	for row:Dictionary in rows:
		var a:=int(row.owner)
		if not sim._present(a):continue
		if not recipients.has(a):recipients[a]=[]
		for id:int in sim._deck:
			if sim._cards[id].suit==row.suit:
				sim._deck.erase(id);recipients[a].append(id);break
	for a:int in recipients:
		var gained:Array=recipients[a]
		L.skill(sim,a,JIN)
		if not gained.is_empty():
			sim._gain_hand_many(a,gained,JIN);sim._native_sp4_after_gain(a,gained.size())
			sim._emit("gain",{"actor":a,"skill":JIN,"amount":gained.size()})
	return true

static func _available(sim,a:int,picked:Array)->Array:
	var suits:Array=[]
	for id:int in L.pile(sim,a,PILE)+picked:
		if sim._cards[id].suit not in suits:suits.append(sim._cards[id].suit)
	return G.transferable(sim,a,true).filter(func(n:int)->bool:return sim._cards[n].suit not in suits)

static func discard_phase(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,JIN) or p.get("b10_jin_epoch",-1)==F.epoch(sim):return false
	p.b10_jin_epoch=F.epoch(sim)
	if _available(sim,a,[]).is_empty():return false
	F.start(sim,FRAME,a,JIN,"store",{"picked":[]});return true

static func jinfan_edit(sim,a:int,f:Dictionary,d:Dictionary)->Dictionary:
	if not sim._native_110_skill_cast_rules() or d.get("kind")!=ASK or d.get("effect")!=JIN or d.get("actor")!=a:
		return {}
	if f.get("step")!="store" or f.get("effect")!=JIN or f.get("source")!=a \
		or a!=sim._active or sim._phase!="discard" or not sim._present(a) or not sim._has_skill(a,JIN):
		return {}
	# JinFan:65–87 checks both existing bells and every card in the local draft.
	var cards:Array[int]=[]
	cards.assign(_available(sim,a,[]))
	var spec:=MaterialEdit.make(cards,1,4)
	if spec.is_empty():return {}
	var groups:Dictionary={}
	for id:int in cards:groups[id]=sim._cards[id].suit
	spec.distinct_groups=groups
	return spec

static func prepare(sim,t:int)->bool:
	var p:Dictionary=sim._players[t]
	if p.get("b10_she_epoch",-1)==F.epoch(sim):return false
	if not sim._equip_slots().any(func(slot:String)->bool:return int(p[slot])>=0):return false
	var owners:=L.seats(sim,t,false).filter(func(a:int)->bool:return sim._has_skill(a,SHE))
	if owners.is_empty():return false
	p.b10_she_epoch=F.epoch(sim)
	F.start(sim,FRAME,t,SHE,"next",{"target":t,"owners":owners,"cursor":0});return true

static func _spear_cards(sim,a:int,t:int)->Array[int]:
	if not sim._present(a) or not sim._has_skill(a,SHE) or sim._equipment(a,"weapon")!="zhangba" or not sim._native_sp_raid_target_ok(a,t):
		return []
	return sim.Gear._spear_materials(sim,a)

static func _spear_pair(sim,a:int,t:int,left:int,right:int)->bool:
	if left==right:return false
	if not sim._native_reply_materials(a,[left,right],sim._native_reply_colors(a)):return false
	var probe:Dictionary=sim._opt("use",-1,t,"sha","zhangba")
	probe.materials=[left,right]
	return sim._native_play_allowed(a,probe)

static func spear_edit(sim,a:int,f:Dictionary)->Dictionary:
	if f.get("step")!="shoot_spear" or int(f.get("she_owner",-1))!=a:return {}
	var t:=int(f.target);var ids:=_spear_cards(sim,a,t)
	var seconds:={}
	for i in ids.size():
		for j in range(i+1,ids.size()):
			var left:=ids[i];var right:=ids[j]
			if not _spear_pair(sim,a,t,left,right):continue
			if not seconds.has(left):seconds[left]=[]
			if not seconds.has(right):seconds[right]=[]
			seconds[left].append(right);seconds[right].append(left)
	var legal:Array[int]=[]
	for id:int in ids:
		if seconds.has(id):legal.append(id)
	var spec:=MaterialEdit.make(legal,2,2)
	if not spec.is_empty():spec.seconds=seconds
	return spec

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var opts:Array[Dictionary]=[]
	if f.step=="shoot_spear":
		L.ask(sim,f,int(f.she_owner),opts,true,ASK)
		sim._choice.hint="射却：选择两张牌发动丈八蛇矛，目标为进入准备阶段的角色"
		return
	if f.step=="store":
		if not sim._present(a):F.close(sim);return
		if sim._native_110_skill_cast_rules():
			if not sim._has_skill(a,JIN) or _available(sim,a,[]).is_empty():F.close(sim);return
			L.ask(sim,f,a,opts,true,ASK)
			sim._choice.hint="锦帆：选择任意张不同花色的手牌置于武将牌上作为铃"
			return
		for id:int in _available(sim,a,f.picked):opts.append(F.card_option(sim,f,"b10_bell_card",id))
		if not f.picked.is_empty():opts.append(F.choice(sim,f,"b10_bell_store","放置已选的铃"))
		F.ask(sim,f,a,opts,true,ASK,"锦帆：选择不同花色的手牌，或放弃")
		return
	var t:=int(f.target)
	while sim._present(t) and int(f.cursor)<f.owners.size():
		a=int(f.owners[f.cursor]);f.cursor+=1
		if not sim._present(a) or not sim._has_skill(a,SHE) or not sim._native_sp_raid_target_ok(a,t):continue
		for r:Dictionary in sim._native_sp_timed_sha_options(a,t):
			var o:=r.duplicate();o.action="b10_bell_sha";o.route=r;opts.append(o)
		# SheQue.lua:31–38 delegates to the native, distance-free USE of Sha;
		# ZhangBaSheMao.lua:48–50,65–73 can answer it as a two-material Sha.
		if sim._native_106_skill_cast_rules():
			var ids:=_spear_cards(sim,a,t)
			if ids.any(func(left:int)->bool:
					return ids.any(func(right:int)->bool:return _spear_pair(sim,a,t,left,right))):
				opts.append(F.choice(sim,f,SHE_SPEAR,"丈八蛇矛",-1,t))
		if not opts.is_empty():F.ask(sim,f,a,opts,true,ASK,"射却：对准备阶段角色使用无距离且无视防具的杀");return
	F.close(sim)

static func apply(sim,who:int,o:Dictionary,f:Dictionary)->void:
	if f.step=="shoot_spear":
		match String(o.action):
			"pass":f.step="next";f.cursor-=1
			MaterialEdit.COMMIT:
				# submit() already validated the exact pair against spear_edit.
				f.step="next"
				L.skill(sim,who,SHE)
				sim._native_sp_timed_sha(who,int(f.target),{"skill":"zhangba","materials":o.materials},{"b53_ignore_armor":true})
		return
	if f.step=="store":
		match String(o.action):
			"pass":F.close(sim)
			MaterialEdit.COMMIT:
				# Current decisions expose no per-card receipt; the kernel checked the full draft.
				F.close(sim);L.skill(sim,who,JIN);L._park(sim,who,PILE,o.materials,who,JIN)
			"b10_bell_card":f.picked.append(int(o.card))
			"b10_bell_store":
				F.close(sim);L.skill(sim,who,JIN);L._park(sim,who,PILE,f.picked,who,JIN)
		return
	if o.action==SHE_SPEAR:
		f.step="shoot_spear";f.she_owner=who
		return
	if o.action=="b10_bell_sha":
		L.skill(sim,who,SHE);sim._native_sp_timed_sha(who,int(f.target),o.route,{"b53_ignore_armor":true})
