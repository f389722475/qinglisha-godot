extends RefCounted
## 桥公：保留遗珠实体，只公开牌名；共患只属于当前姻标记持有者，而不是给桥公永久加技能。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const FRAME := "b5_zhi_heirloom"
const ASK := "pc_native_zhi5_heirloom_choice"
const PLAY := "pc_native_zhi5_heirloom_play"
const YI := "zhi_yizhu_qiao"
const LUAN := "zhi_luanchou"
const GONG := "zhi_gonghuan"

static func grants(p:Dictionary,skill:String)->bool:
	return skill==GONG and p.has("b9_bond")

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,LUAN) and sim._hero_turn.used.get(LUAN,-1)!=F.epoch(sim) and L.seats(sim,a).size()>=2:opts.append(F.root(sim,PLAY,LUAN,"鸾俦：选择两名角色"))

static func play(sim,a:int,_o:Dictionary)->void:
	F.start(sim,FRAME,a,LUAN,"mates",{"picked":[]})

static func end_phase(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,YI) or p.get("b9_yi_end",-1)==F.epoch(sim):return false
	p.b9_yi_end=F.epoch(sim)
	L.skill(sim,a,YI)
	F.start(sim,FRAME,a,YI,"bury",{"picked":[]})
	sim._draw(a,2,[],YI)
	return true

static func _bury(sim,a:int,picked:Array)->void:
	var kept:Array=[]
	var lion:=false
	sim._native_move_begin()
	for id:int in picked:
		if id not in G.transferable(sim,a):continue
		lion=sim._take(a,id) or lion
		if id not in sim._removed:kept.append(id)
	var space:int=mini(2*L.seats(sim,a).size(),sim._deck.size()+kept.size())
	var free:=range(space);var places:Dictionary={}
	for id:int in kept:
		var idx:=int(free.pop_at(sim._rng.pick(free.size())))
		places[idx]=id
	var ordered:=places.keys();ordered.sort()
	var p:Dictionary=sim._players[a];var saved:Array=p.get("b9_yi_ids",[])
	for pos:int in ordered:
		var id:=int(places[pos])
		sim._deck.insert(pos,id)
		if id not in saved:saved.append(id)
	p.b9_yi_ids=saved
	sim._native_move_end()
	# Public reconstruction sees neither exact insertion order nor identity of identical printed copies.
	if not kept.is_empty():sim._emit("pile_insert",{"actor":a,"skill":YI,"amount":kept.size(),"names":_names(sim,kept)})
	if lion:sim._heal(a,a,"baiyin")

static func _names(sim,ids:Array)->Array:
	var names:Array=[]
	for id:int in ids:
		var name:=String(sim._cards[id].type)
		if name not in names:names.append(name)
	return names

static func designated(sim,c:Dictionary)->bool:
	if c.get("delay_resolution",false) or c.has("b73_all_canceled") or (c.effect=="sha" and c.step!="sha_specify") or (c.effect!="sha" and c.step!="start"):return false
	var ts:Array=sim._native_declared_targets(c)
	if ts.size()!=1:return false
	var mats:Array=c.get("materials",[int(c.get("material",-1))])
	for a:int in L.seats(sim,sim._active):
		if a==int(c.source) or not sim._has_skill(a,YI):continue
		var key:="b9_yi_offer_"+str(a)
		if c.has(key):continue
		var left:Array=sim._players[a].get("b9_yi_ids",[])
		var matched:Array=mats.filter(func(id:int)->bool:return id>=0 and id in left)
		if matched.is_empty():continue
		c[key]=true
		F.start(sim,FRAME,a,YI,"cancel",{"ref":int(c.id),"matches":matched,"target":int(ts[0])})
		return true
	return false

static func redirect(sim,h:Dictionary)->void:
	if h.has("b9_bond_checked"):return
	h.b9_bond_checked=true
	var old:=int(h.target)
	if not sim._present(old) or not sim._players[old].has("b9_bond"):return
	var pair:=int(sim._players[old].b9_bond)
	for a:int in L.seats(sim,old,false):
		var p:Dictionary=sim._players[a]
		if int(p.get("b9_bond",-1))!=pair or not sim._has_skill(a,GONG) or p.get("b9_gong_turn",-1)==sim._turn or int(p.hp)<=int(sim._players[old].hp):continue
		p.b9_gong_turn=sim._turn
		h.b9_pair_ref=pair;h.b9_pair_from=old;h.b9_pair_to=a;h.target=a
		sim._emit("skill",{"actor":a,"target":old,"skill":GONG,"native_spell_id":1031,"skill_label":"共患","native_voice_unmapped":true})
		sim._emit("damage_transfer",{"actor":a,"source":h.source,"previous":old,"target":a,"skill":GONG,"card":h.effect})
		return

static func committed(sim,h:Dictionary)->void:
	if not h.has("b9_pair_ref") or int(h.target)!=int(h.b9_pair_to):return
	for t:int in [int(h.target),int(h.b9_pair_from)]:
		if sim._players[t].get("b9_bond",-1)==h.b9_pair_ref:sim._players[t].erase("b9_bond")
	sim._emit("mark_removed",{"actor":h.target,"other":h.b9_pair_from,"skill":GONG})

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var opts:Array[Dictionary]=[]
	match String(f.step):
		"mates":
			for t:int in L.seats(sim,a):
				if t not in f.picked:opts.append(F.peer_option(sim,f,"b9_mate",t))
			F.ask(sim,f,a,opts,true,ASK,"鸾俦：选择两名不同角色")
		"bury":
			var held:=G.transferable(sim,a)
			var n:=mini(2,held.size())
			if f.picked.size()>=n:
				F.close(sim);_bury(sim,a,f.picked);return
			for id:int in held:
				if id not in f.picked:opts.append(F.card_option(sim,f,"b9_pearl",id))
			F.ask(sim,f,a,opts,false,ASK,"遗珠：私下选择两张牌")
		"cancel":
			opts.append(F.choice(sim,f,"b9_pearl_cancel","取消此牌的唯一目标"))
			F.ask(sim,f,a,opts,true,ASK,"遗珠：是否取消这张遗珠牌？")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	match String(o.action):
		"pass":F.close(sim)
		"b9_pearl":f.picked.append(int(o.card))
		"b9_pearl_cancel":
			var c:=H.parent_card(sim,int(f.ref));F.close(sim)
			if c.is_empty():return
			c.b73_all_canceled=YI
			for id:int in f.matches:sim._players[a].b9_yi_ids.erase(id)
			L.skill(sim,a,YI)
			sim._emit("target_cancelled",{"actor":a,"source":c.source,"target":f.target,"card":c.effect,"skill":YI})
		"b9_mate":
			f.picked.append(int(o.target))
			if f.picked.size()<2:return
			F.close(sim)
			for p:Dictionary in sim._players:p.erase("b9_bond")
			for t:int in f.picked:sim._players[t].b9_bond=int(f.id)
			sim._hero_turn.used[LUAN]=F.epoch(sim)
			L.skill(sim,a,LUAN);sim._emit("bond",{"actor":a,"skill":LUAN,"targets":f.picked.duplicate()})

static func project(sim,a:int,state:Dictionary,owned:bool)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b9_bond"):
		state.yin_mark=true
		state.gained_skills=state.get("gained_skills",[])+[GONG] if GONG not in state.get("gained_skills",[]) else state.gained_skills
	if not p.get("b9_yi_ids",[]).is_empty():
		state.yizhu_names=_names(sim,p.b9_yi_ids)
		if owned:state.yizhu_cards=D.faces(sim,p.b9_yi_ids)
