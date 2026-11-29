extends RefCounted
## 羊祜、崔琰。比较固定牌号；区分印刷点数、拼点有效点数以及改判后的点数／花色。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const T := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "b5_zhi_appraisal"
const ASK := "pc_native_zhi5_appraisal_choice"
const PLAY := "pc_native_zhi5_appraisal_play"
const MING := "zhi_mingfa"
const RONG := "zhi_rongbei"
const YA := "zhi_yajun"
const ZUN := "zhi_zundi"
const JUDGE := "b8_zundi_judge"

static func _empty(sim,t:int)->Array:
	return sim._equip_slots().filter(func(slot:String)->bool:return int(sim._players[t][slot])<0 and not sim._native_area_closed(t,slot))

static func use_equipment(sim,t:int,id:int)->bool:
	if not sim._present(t) or sim._native_no_more_uses(t):return false
	var k:=String(sim._cards[id].type)
	if F.C.definition(k).get("kind","") not in _empty(sim,t):return false
	return sim._native_play_allowed(t,sim._opt("use",id,t,k)) and sim._native_target_allowed(t,t,k)

static func _moves(sim)->Array[Dictionary]:
	return T._field_moves(sim,ZUN).filter(func(o:Dictionary)->bool:
		return o.zone=="judgment" or (sim.AE.can_target_equipment(sim,int(o.card)) and int(o.card) in G.transferable(sim,int(o.from),false,true)))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,RONG) and not sim._players[a].get("b8_rong_spent",false):
		for s:int in L.seats(sim,a):
			if not _empty(sim,s).is_empty():opts.append(sim._opt(PLAY,-1,s,RONG,RONG))
	if sim._has_skill(a,ZUN) and sim._hero_turn.used.get(ZUN,-1)!=F.epoch(sim) and not sim._native_sp_discard_cards(a,sim._players[a].hand).is_empty():
		opts.append(F.root(sim,PLAY,ZUN,"尊嫡"))

static func play(sim,a:int,o:Dictionary)->void:
	if o.skill==RONG:
		var t:=int(o.target)
		if _empty(sim,t).is_empty() or sim._players[a].get("b8_rong_spent",false):return
		sim._players[a].b8_rong_spent=true
		L.skill(sim,a,RONG)
		F.start(sim,FRAME,a,RONG,"slots",{"target":t,"slots":sim._equip_slots().duplicate(),"cursor":0})
	elif o.skill==ZUN:F.start(sim,FRAME,a,ZUN,"cost")

static func turn_open(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	if not p.has("b8_ming_shown") or p.get("b8_ming_ended",-1)==sim._turn:return
	if p.has("b8_ming_due") and p.b8_ming_due!=sim._turn:p.erase("b8_ming_shown");p.erase("b8_ming_due")
	else:p.b8_ming_due=sim._turn

static func end_phase(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,MING) or p.get("b8_ming_end",-1)==F.epoch(sim) or L.he(sim,a).is_empty():return false
	p.b8_ming_end=F.epoch(sim)
	F.start(sim,FRAME,a,MING,"show")
	return true

static func play_open(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	var peers:=L.seats(sim,a,false).filter(func(t:int)->bool:return sim.Pindian._eligible(sim,a,t))
	if sim._has_skill(a,MING) and p.get("b8_ming_due",-1)==sim._turn and p.has("b8_ming_shown"):
		var fixed:=int(p.b8_ming_shown)
		p.erase("b8_ming_shown");p.erase("b8_ming_due")
		if fixed in L.he(sim,a) and not peers.is_empty():
			F.start(sim,FRAME,a,MING,"peer",{"fixed":fixed})
			return true
	if sim._has_skill(a,YA) and p.get("b8_ya_phase",-1)!=F.epoch(sim):
		p.b8_ya_phase=F.epoch(sim)
		if not peers.is_empty() and p.hand.any(func(id:int)->bool:return sim.Wild7.fresh(sim,a,id)):
			F.start(sim,FRAME,a,YA,"fresh")
			return true
	return false

static func effective_rank(sim,a:int,face:Dictionary)->Dictionary:
	if not sim._has_skill(a,MING):return face
	var shown:=face.duplicate()
	shown.printed_rank=shown.get("printed_rank",int(shown.rank))
	shown.rank=mini(13,int(shown.rank)+2)
	return shown

static func draw_bonus(sim,a:int)->int:
	if not sim._has_skill(a,YA):return 0
	L.skill(sim,a,YA)
	return 1

static func hand_delta(sim,a:int)->int:
	var p:Dictionary=sim._players[a]
	return -int(p.get("b8_ya_loss",0)) if p.get("b8_ya_turn",-1)==sim._turn else 0

static func barred(sim,a:int,t:int)->bool:
	return a>=0 and t>=0 and a!=t and sim._players[a].get("b8_ming_block",-1)==sim._turn

static func prune_group(sim,c:Dictionary)->void:
	if not c.has("targets") or c.has("b8_ming_checked") or c.get("delay_resolution",false):return
	c.b8_ming_checked=true
	var rows:Array=c.targets.filter(func(t:int)->bool:return not barred(sim,int(c.source),t))
	if rows.size()==c.targets.size():return
	if rows.is_empty():c.b73_all_canceled=MING
	else:sim.SPTargets._switch_targets(sim,c,rows)

static func compared(sim,f:Dictionary,winner:int)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	if not sim._present(a):return
	if f.effect==MING:
		if winner==a:
			F.start(sim,FRAME,a,MING,"take",{"target":t,"printed":int(sim._cards[int(f.b8_left)].rank)})
		else:sim._players[a].b8_ming_block=sim._turn
	elif f.effect==YA:
		if winner==a:
			var cards:Array=[int(f.b8_left),int(f.b8_right)]
			F.start(sim,FRAME,a,YA,"on_top",{"cards":cards})
		else:
			var p:Dictionary=sim._players[a]
			p.b8_ya_loss=1+(int(p.get("b8_ya_loss",0)) if p.get("b8_ya_turn",-1)==sim._turn else 0)
			p.b8_ya_turn=sim._turn

static func judged(sim,f:Dictionary,a:int,face:int,taken:bool)->void:
	if face<0:F.close(sim);return
	var shown:Dictionary=sim.Wu.face(sim,a,face,true)
	sim._emit("judgment",{"actor":a,"card":ZUN,"shown":shown})
	if not taken:sim._to_discard(face,String(shown.suit),true)
	var t:=int(f.target)
	if F.C.is_red(String(shown.suit)) and sim._present(t):
		f.step="board"
	else:
		F.close(sim)
		if sim._present(t):sim._draw(t,3,[],ZUN)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	match String(f.step):
		"show":
			for id:int in L.he(sim,a):opts.append(F.card_option(sim,f,"b8_ming_show",id))
			F.ask(sim,f,a,opts,true,ASK,"明伐：可展示一张自己的牌")
		"fresh":
			for id:int in sim._players[a].hand:
				if sim.Wild7.fresh(sim,a,id):opts.append(F.card_option(sim,f,"b8_ya_fix",id))
			F.ask(sim,f,a,opts,true,ASK,"雅俊：只可选本回合获得的手牌")
		"peer":
			for s:int in L.seats(sim,a,false):
				if sim.Pindian._eligible(sim,a,s):opts.append(F.peer_option(sim,f,"b8_appraise_duel",s))
			F.ask(sim,f,a,opts,true,ASK,"用选定的实体牌与一名其他角色拼点")
		"take":
			opts=H._zone(sim,f,a,t,"b8_ming_take",false) if sim._present(t) else []
			if opts.is_empty():f.step="small";return
			F.ask(sim,f,a,opts,false,ASK,"明伐：获得对方的一张牌")
		"small":
			F.close(sim)
			var pool:Array=sim._deck.filter(func(id:int)->bool:return int(sim._cards[id].rank)==int(f.printed)-1)
			if not pool.is_empty():
				var id:=int(pool[sim._rng.pick(pool.size())])
				sim._deck.erase(id);sim._gain_hand(a,id,MING);sim._native_sp4_after_gain(a)
				sim._emit("gain",{"actor":a,"amount":1,"skill":MING})
		"on_top":
			for id:int in f.cards:
				if id in sim._discard:opts.append(F.card_option(sim,f,"b8_ya_top",id))
			F.ask(sim,f,a,opts,true,ASK,"将其中一张仍在弃牌堆的拼点牌放在牌堆顶")
		"cost":
			for id:int in sim._native_sp_discard_cards(a,sim._players[a].hand):opts.append(F.card_option(sim,f,"b8_zun_card",id))
			F.ask(sim,f,a,opts,true,ASK,"尊嫡：弃置一张手牌")
		"beneficiary":
			for s:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"b8_zun_peer",s))
			F.ask(sim,f,a,opts,true,ASK,"判定者是崔琰，选择摸牌或移动场上牌的受益人")
		"judge":sim.Skills.begin_judge(sim,a,JUDGE)
		"board":F.ask(sim,f,t,_moves(sim),true,ASK,"尊嫡：由受益人选择移动场上的一张牌")
		"slots":
			while int(f.cursor)<f.slots.size() and sim._present(t):
				var slot:=String(f.slots[f.cursor]);f.cursor+=1
				if slot not in _empty(sim,t):continue
				var cards:Array=sim._deck.filter(func(id:int)->bool:return F.C.definition(sim._cards[id].type).get("kind","")==slot and use_equipment(sim,t,id))
				if cards.is_empty():continue
				var id:=int(cards[sim._rng.pick(cards.size())])
				f.step="equip";f.gear=id
				sim._deck.erase(id);sim._gain_hand(t,id,RONG);sim._native_sp4_after_gain(t)
				sim._emit("gain",{"actor":t,"source":a,"amount":1,"skill":RONG})
				return
			F.close(sim)
		"equip":
			f.step="slots"
			var id:=int(f.gear)
			if id in sim._players[t].hand and use_equipment(sim,t,id) and sim._native_material_allowed(t,id):
				sim._play_card(t,t,id,String(sim._cards[id].type),"")

static func apply(sim,who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var id:=int(o.get("card",-1))
	match String(o.action):
		"pass":F.close(sim)
		"b8_ming_show":
			F.close(sim)
			sim._players[a].b8_ming_shown=id;sim._players[a].b8_ming_ended=sim._turn
			sim._players[a].erase("b8_ming_due")
			L.skill(sim,a,MING);D.reveal(sim,a,MING,[id])
		"b8_ya_fix":f.fixed=id;f.step="peer"
		"b8_appraise_duel":
			F.close(sim)
			var t:=int(o.target)
			if not sim.Pindian._eligible(sim,a,t) or int(f.fixed) not in L.he(sim,a):return
			L.skill(sim,a,f.effect)
			sim.Pindian._start(sim,a,t,f.effect,"second",{"first":int(f.fixed),"b53_invoker":a})
		"b8_ming_take":
			f.step="small"
			sim._snatch_card(a,int(f.target),{"action":o.zone,"card":id},MING)
		"b8_ya_top":
			F.close(sim)
			if id in sim._discard:
				D.stack(sim,[id],true,true)
				sim._emit("pile_top",{"actor":a,"skill":YA,"shown":sim._public_card(id)})
		"b8_zun_card":f.cost=id;f.step="beneficiary"
		"b8_zun_peer":
			if int(f.cost) not in sim._native_sp_discard_cards(a,sim._players[a].hand):F.close(sim);return
			f.target=int(o.target);f.step="judge"
			sim._hero_turn.used[ZUN]=F.epoch(sim);L.skill(sim,a,ZUN)
			sim._discard_held(a,int(f.cost),ZUN)
		"wei_move_field":
			F.close(sim)
			if _moves(sim).any(func(v:Dictionary)->bool:return v.id==o.id):T.Board._move_field(sim,who,o)

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b8_ming_shown"):state.mingfa_shown=sim._public_card(int(p.b8_ming_shown))
	if sim._has_skill(a,RONG):state.rongbei_spent=p.get("b8_rong_spent",false)
	if hand_delta(sim,a)<0:state.yajun_hand_delta=hand_delta(sim,a)
