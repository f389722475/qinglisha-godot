extends RefCounted
## 蒋济。使用记录与机论已用牌名是两本不同的账；响应限制检查被响应的牌，不是仅禁同名实体。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const V := preload("res://rules/pc_native_batch04_cast.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "b4_strategy_book"
const ASK := "pc_native_sp4_strategy_ask"
const PLAY := "pc_native_sp4_strategy_play"
const JI := "sp4_jichou"
const LUN := "sp4_jilun"
const MENU := "jichou_menu"
const MAGIC := "jichou_magic"
const GIFT := "jichou_gift"
const MENU_HINT := "你可以视为使用1种普通锦囊牌或交出急筹使用过的锦囊牌"
const MAGIC_HINT := "你可以视为使用1种普通锦囊牌"
const GIFT_HINT := "你可将手牌中“急筹”记录过的锦囊牌交给其他角色"

static func records(p:Dictionary)->Array:return p.get("b4_jichou",[])

static func held(sim,a:int,hand_only:=false)->Array:
	return G.transferable(sim,a,hand_only).filter(func(id:int)->bool:return String(sim._cards[id].type) in records(sim._players[a]))

static func barred(sim,a:int,k:String)->bool:
	return a>=0 and sim._present(a) and sim._has_skill(a,JI) and k in records(sim._players[a])

static func literal(sim,a:int,o:Dictionary)->bool:
	var id:=int(o.get("card",-1))
	return o.get("skill","")=="" and id>=0 and String(sim._cards[id].type)==String(o.get("effective","")) and barred(sim,a,String(o.effective))

static func cannot_answer(sim,a:int,f:Dictionary,counter:bool)->bool:
	if f.get("kind")!="card":return false
	return barred(sim,a,"wuxie" if counter and not f.get("counters",[]).is_empty() else String(f.effect))

static func ready(sim,a:int)->bool:
	return sim._has_skill(a,JI) and sim._players[a].get("b4_ji_cast",-1)!=sim._turn and not sim._native_no_more_uses(a)

static func record(sim,a:int,k:String)->void:
	var p:Dictionary=sim._players[a]
	var seen:=records(p)
	if k not in seen:seen.append(k)
	p.b4_jichou=seen;p.b4_ji_cast=sim._turn;L.skill(sim,a,JI)
	sim._emit("skill_mark",{"actor":a,"skill":JI,"recorded":k})

static func counter(sim,a:int,k:String,using:bool,opts:Array[Dictionary])->void:
	if k=="wuxie" and using and ready(sim,a) and k not in records(sim._players[a]) and sim._native_reply_colors(a).is_empty():
		opts.append(sim._opt("respond",-1,-1,k,JI))

static func _cast_available(sim,a:int)->bool:
	return ready(sim,a) and V.names(sim,"trick").any(func(k:String)->bool:
		return k not in records(sim._players[a]) and not V.options(sim,a,JI,k,[]).is_empty())

static func _gift_available(sim,a:int,hand_only:bool)->bool:
	return (sim._has_skill(a,JI) and sim._players[a].get("b4_ji_gift",-1)!=F.epoch(sim)
		and not held(sim,a,hand_only).is_empty() and not L.seats(sim,a,false).is_empty())

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var casting:=_cast_available(sim,a)
	if sim._native_077_skill_cast_rules():
		if casting or _gift_available(sim,a,true):
			var opener:=F.root(sim,PLAY,JI,"急筹")
			opener.pc_jichou_open=true
			opts.append(opener)
		return
	if casting:
		opts.append(F.root(sim,PLAY,JI,"急筹：视为使用一种未记录的普通锦囊"))
	if _gift_available(sim,a,false):
		var o:=F.root(sim,PLAY,JI,"急筹：交给其他角色任意张已记录牌名的牌");o.gift=true;o.id+=":gift";opts.append(o)

static func play(sim,a:int,o:Dictionary)->void:
	if sim._native_077_skill_cast_rules() and o.get("pc_jichou_open",false):
		F.start(sim,FRAME,a,JI,MENU)
	else:
		F.start(sim,FRAME,a,JI,"give" if o.get("gift",false) else "cast",{"picked":[]})

static func gift_edit(sim,a:int,f:Dictionary,d:Dictionary)->Dictionary:
	if not sim._native_077_skill_cast_rules() or f.kind!=FRAME or f.step!=GIFT or f.effect!=JI or d.kind!=ASK:
		return {}
	var cards:Array[int]=[]
	cards.assign(held(sim,a,true))
	var spec:=MaterialEdit.make(cards,1,cards.size(),L.seats(sim,a,false))
	if not spec.is_empty() and not spec.targets.is_empty():
		spec.hint=GIFT_HINT
		return spec
	return {}

static func after_damage(sim,f:Dictionary)->bool:
	var a:=int(f.target)
	if not sim._present(a) or not sim._has_skill(a,JI) or not sim._has_skill(a,LUN) or f.get("b4_lun_offer",false):return false
	f.b4_lun_offer=true;F.start(sim,FRAME,a,LUN,"respond",{"n":clampi(records(sim._players[a]).size(),1,3)});return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):F.close(sim);return
	var opts:Array[Dictionary]=[]
	var hint:=""
	match String(f.step):
		MENU:
			if _cast_available(sim,a):opts.append(F.choice(sim,f,"book_branch_use","使用锦囊牌"))
			if _gift_available(sim,a,true):opts.append(F.choice(sim,f,"book_branch_gift","交出锦囊牌"))
			hint=MENU_HINT
		MAGIC:
			for k:String in V.names(sim,"trick"):
				if k not in records(sim._players[a]):opts.append_array(V.options(sim,a,JI,k,[]))
			opts.append(F.choice(sim,f,"book_back","取消"))
			hint=MAGIC_HINT
		GIFT:
			opts.append(F.choice(sim,f,"book_back","取消"))
			hint=GIFT_HINT
		"cast":
			for k:String in V.names(sim,"trick"):
				if k not in records(sim._players[a]):opts.append_array(V.options(sim,a,JI,k,[]))
			hint="急筹：选择未记录的普通锦囊及目标"
		"give":
			for id:int in held(sim,a):
				var o:=F.card_option(sim,f,"book_toggle",id);o.selected=id in f.picked;opts.append(o)
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"book_send","选择收牌角色"))
			hint="急筹：选择任意张已记录牌名的牌"
		"peer":
			for t:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"book_peer",t))
			hint="急筹：交给一名其他角色"
		"respond":
			opts.append(F.choice(sim,f,"book_draw","机论：摸 %d 张牌"%int(f.n)))
			for k:String in V.names(sim,"basic")+records(sim._players[a]):
				if k not in sim._players[a].get("b4_jilun",[]):
					opts.append_array(V.options(sim,a,LUN,k,[],false,99 if k in V.BASIC else int(f.n)))
			hint="机论：摸牌或使用尚未经机论使用的牌名"
	F.ask(sim,f,a,opts,true,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	match String(o.action):
		"pass":F.close(sim)
		"book_branch_use":f.step=MAGIC
		"book_branch_gift":f.step=GIFT
		"book_back":f.step=MENU
		MaterialEdit.COMMIT:
			if f.step!=GIFT:return
			F.close(sim)
			if G.send(sim,a,int(o.target),o.materials,JI)>0:
				p.b4_ji_gift=F.epoch(sim);L.skill(sim,a,JI)
		"book_toggle":
			if o.card in f.picked:f.picked.erase(o.card)
			else:f.picked.append(int(o.card))
		"book_send":f.step="peer"
		"book_peer":
			var picks:Array=f.picked.duplicate();F.close(sim)
			if G.send(sim,a,int(o.target),picks,JI)>0:p.b4_ji_gift=F.epoch(sim);L.skill(sim,a,JI)
		"book_draw":
			var n:=int(f.n);F.close(sim);L.skill(sim,a,LUN);sim._draw(a,n,[],LUN)
		"b4_cast":
			var k:=String(o.effective);var ability:=String(f.effect);F.close(sim)
			if ability==JI:record(sim,a,k)
			else:
				var used:Array=p.get("b4_jilun",[]);used.append(k);p.b4_jilun=used;L.skill(sim,a,LUN)
			V.cast(sim,a,ability,o,[])

static func project(p:Dictionary,out:Dictionary)->void:
	if p.has("b4_jichou"):out.jichou=p.b4_jichou.duplicate()
	if p.has("b4_jilun"):out.jilun=p.b4_jilun.duplicate()
