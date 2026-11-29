extends RefCounted
## 1279 孛明用发给该座次的起手花色而非当前手牌；1280 的增强和闪后取牌均绑定同一杀帧。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const Min := preload("res://rules/pc_native_xinghe_ministers.gd")
const FRAME := "b5_xinghe_wenqin"
const ASK := "pc_native_xinghe5_wenqin_choice"
const MING := "xinghe_beiming"
const MANG := "xinghe_choumang"

static func opening_hand(sim,a:int,ids:Array)->void:
	# Kept off unrelated matches. A hidden hand is never published to a different seat.
	if not sim._players.any(func(p:Dictionary)->bool:return sim._has_skill(int(p.id),MING)):return
	var suits:={}
	for id:int in ids:suits[sim._cards[id].suit]=true
	if not sim._v5_state.has("b12_initial_suits"):sim._v5_state.b12_initial_suits={}
	sim._v5_state.b12_initial_suits[a]=suits.size()

static func setup(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		if not sim._has_skill(a,MING) or sim._players[a].has("b12_ming_open"):continue
		sim._players[a].b12_ming_open=true
		F.start(sim,FRAME,a,MING,"pick",{"picked":[]});return true
	return false

static func designated(sim,c:Dictionary)->bool:
	if c.effect!="sha" or c.step!="sha_specify" or c.get("sha_targets",[]).size()!=1 or c.has("b73_all_canceled"):return false
	var source:=int(c.source);var victim:=int(c.sha_targets[0])
	if source==victim or not sim._present(source) or not sim._present(victim):return false
	for a:int in [source,victim]:
		if not sim._has_skill(a,MANG) or sim._players[a].get("b12_mang_turn",-1)==sim._turn or a in c.get("b12_mang_asked",[]):continue
		if not c.has("b12_mang_asked"):c.b12_mang_asked=[]
		c.b12_mang_asked.append(a)
		F.start(sim,FRAME,a,MANG,"offer",{"ref":int(c.id),"target":victim if a==source else source});return true
	return false

static func _candidates(sim,a:int)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:return sim._distance(a,t)<=1 and not Min.zones(sim,a,t,MANG,"b12_mang_take","hej").is_empty())

static func dodged(sim,c:Dictionary)->bool:
	# Called only after 闪 has actually offset this Sha, not merely when a response was played.
	var pending:Array=c.get("b12_mang_wait",[])
	while not pending.is_empty():
		var a:=int(pending.pop_front())
		if not sim._present(a) or _candidates(sim,a).is_empty():continue
		c.step="b12_mang_resume_dodge"
		F.start(sim,FRAME,a,MANG,"gain_seat");return true
	return false

static func _commit(sim,f:Dictionary)->void:
	f.picked=L.seats(sim,int(sim._active)).filter(func(t:int)->bool:return t in f.picked)
	f.step="deliver";L.skill(sim,int(f.source),MING)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var opts:Array[Dictionary]=[]
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"pick":
			for other:int in L.seats(sim,a):
				if other not in f.picked:opts.append(F.peer_option(sim,f,"b12_ming_pick",other))
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"b12_ming_done","确认所选角色"))
			F.ask(sim,f,a,opts,true,ASK,"孛明：至多两名角色，各按自己的起手花色数检索牌堆中的武器")
		"deliver":
			if f.picked.is_empty():F.close(sim);return
			t=int(f.picked.pop_front())
			if not sim._present(t):return
			var reach:=int(sim._v5_state.get("b12_initial_suits",{}).get(t,0))
			for id:int in sim._deck:
				var k:=String(sim._cards[id].type)
				if F.C.definition(k).get("kind","")!="weapon" or sim._weapon_printed_range(t,k)!=reach:continue
				sim._deck.erase(id);sim._gain_hand(t,id,MING);sim._native_sp4_after_gain(t)
				sim._emit("gain",{"actor":t,"amount":1,"skill":MING,"shown":sim._public_card(id)});break
		"offer":
			opts.append(F.choice(sim,f,"b12_mang_hit","此杀伤害加一",-1,t))
			opts.append(F.choice(sim,f,"b12_mang_wait","若此杀被闪抵消，可取牌",-1,t))
			if int(sim._players[a].weapon)>=0 or int(sim._players[t].weapon)>=0:opts.append(F.choice(sim,f,"b12_mang_both","背水：弃双方武器，执行两项",-1,t))
			F.ask(sim,f,a,opts,true,ASK,"仇铓：每回合一次，且此杀须只有一个目标")
		"gain_seat":
			for other:int in _candidates(sim,a):opts.append(F.peer_option(sim,f,"b12_mang_peer",other))
			F.ask(sim,f,a,opts,true,ASK,"仇铓：你可以选择一名与你距离不超过一的其他角色")
		"gain_card":F.ask(sim,f,a,Min.zones(sim,a,t,MANG,"b12_mang_take","hej"),false,ASK,"仇铓：获得其一张牌")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	match String(o.action):
		"pass":F.close(sim)
		"b12_ming_pick":
			f.picked.append(int(o.target))
			if f.picked.size()>=2:_commit(sim,f)
		"b12_ming_done":_commit(sim,f)
		"b12_mang_hit","b12_mang_wait","b12_mang_both":
			var c:=H.parent_card(sim,int(f.ref));F.close(sim)
			if c.is_empty():return
			sim._players[a].b12_mang_turn=sim._turn
			sim._emit("skill",{"actor":a,"target":t,"skill":MANG})
			if o.action!="b12_mang_wait":c.b12_mang_bonus=int(c.get("b12_mang_bonus",0))+1
			if o.action!="b12_mang_hit":
				if not c.has("b12_mang_wait"):c.b12_mang_wait=[]
				c.b12_mang_wait.append(a)
			if o.action=="b12_mang_both":
				sim._native_move_begin()
				for seat:int in [a,t]:sim._discard_equipment(seat,"weapon",MANG,false,a)
				sim._native_move_end()
		"b12_mang_peer":f.target=int(o.target);f.step="gain_card"
		"b12_mang_take":F.close(sim);sim._snatch_card(a,t,o.zone,MANG)
