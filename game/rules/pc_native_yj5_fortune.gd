extends RefCounted
## 吴苋（PC 389）：上个自己的回合，不是上一个座次；两次相异后复原，不无限叠加。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const HP := preload("res://rules/pc_card_variant_rules.gd")
const T := preload("res://rules/pc_native_sp_targets_rules.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const FRAME := "b5_yj_fortune"
const ASK := "pc_native_yj5_fortune_choice"
const FU := "yj5_fumian"
const DAI := "yj5_daiyan"
# PC FuMian.canSelPlayer (L180-245); not arbitrary red AOE, delayed tricks, equipment, or a Shan supplied in a response.
const EXTRA := ["tao","jiu","sha","juedou","guohe","shunshou","huogong","wuzhong"]

static func turn_begin(sim, a: int) -> void:
	var p: Dictionary=sim._players[a]
	if not p.has("b5_fu_choice") and not p.has("b5_dai_target") and not sim._has_skill(a,FU) and not sim._has_skill(a,DAI):return
	if p.get("b5_fortune_turn",-1)==sim._turn:return
	p.b5_fortune_turn=sim._turn
	p.b5_fu_prev=int(p.get("b5_fu_choice",0))
	p.b5_fu_choice=0
	p.b5_dai_prev=int(p.get("b5_dai_target",-1))
	p.b5_dai_target=-1

static func prepare(sim, a: int) -> bool:
	if not sim._has_skill(a,FU) or sim._hero_turn.get("b5_fu_prepare",-1)==F.epoch(sim):return false
	sim._hero_turn.b5_fu_prepare=F.epoch(sim)
	F.start(sim,FRAME,a,FU,"prepare")
	return true

static func draw_bonus(sim, a: int) -> int:
	return int(sim._hero_turn.get("b5_fu_draw",0)) if a==sim._active else 0

static func end_phase(sim, a: int) -> bool:
	if not sim._has_skill(a,DAI) or sim._hero_turn.get("b5_dai_end",-1)==F.epoch(sim) or L.seats(sim,a,false).is_empty():return false
	sim._hero_turn.b5_dai_end=F.epoch(sim)
	F.start(sim,FRAME,a,DAI,"dai")
	return true

static func _extra(sim, card: Dictionary) -> Array:
	var a:=int(card.source)
	var original: Array=sim._native_declared_targets(card)
	if original.is_empty():return []
	return L.seats(sim,a).filter(func(s: int) -> bool:
		if s in original or not T._legal(sim,card,s,true,T.WEI):return false
		return card.effect!="jiu" or not sim._players[s].get("wine_ready",false))

static func before(sim, card: Dictionary) -> bool:
	var a:=int(card.source)
	if a<0 or a!=sim._active or card.effect not in EXTRA or card.get("delay_resolution",false) or card.get("b5_fu_asked",false) or sim._hero_turn.get("b5_fu_extra",0)<=0:return false
	if not T._red(sim,card) or _extra(sim,card).is_empty():return false
	card.b5_fu_asked=true
	F.start(sim,FRAME,a,FU,"extra",{"ref":int(card.id),"selected":[],"maximum":int(sim._hero_turn.b5_fu_extra)})
	return true

static func step(sim, f: Dictionary) -> void:
	var a:=int(f.source)
	var opts: Array[Dictionary]=[]
	var tip:=""
	match String(f.step):
		"prepare":
			opts.append(F.choice(sim,f,"b5_fu_draw","摸牌阶段增加摸牌数"))
			opts.append(F.choice(sim,f,"b5_fu_extra","本回合一次为红牌增加目标"))
			tip="福绵：选择一项，与上回合不同则数值增加并复原"
		"extra":
			var card:=H.parent_card(sim,int(f.ref))
			if card.is_empty():
				F.close(sim)
				return
			for t: int in _extra(sim,card):
				if t not in f.selected and f.selected.size()>=f.maximum:continue
				var op:=F.peer_option(sim,f,"b5_fu_target",t)
				op.selected=t in f.selected
				opts.append(op)
			if not f.selected.is_empty():opts.append(F.choice(sim,f,"b5_fu_commit","确定额外目标"))
			tip="福绵：可选择至多%d名额外目标，不限距离"%int(f.maximum)
		"dai":
			for t: int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"b5_dai_peer",t))
			tip="怠宴：令其他角色获得一张红桃基本牌"
	F.ask(sim,f,a,opts,true,ASK,tip)

static func apply(sim, a: int, op: Dictionary, f: Dictionary) -> void:
	var t:=int(op.target)
	var p: Dictionary=sim._players[a]
	match String(op.action):
		"pass":F.close(sim)
		"b5_fu_draw","b5_fu_extra":
			var which:=1 if op.action=="b5_fu_draw" else 2
			var prior:=int(p.get("b5_fu_prev",0))
			var boosted:=prior!=0 and prior!=which
			p.b5_fu_choice=0 if boosted else which
			sim._hero_turn.b5_fu_draw=(2 if boosted else 1) if which==1 else 0
			sim._hero_turn.b5_fu_extra=(2 if boosted else 1) if which==2 else 0
			F.close(sim)
			sim._emit("skill",{"actor":a,"skill":FU,"option":which,"amount":2 if boosted else 1})
		"b5_fu_target":
			if t in f.selected:f.selected.erase(t)
			else:f.selected.append(t)
		"b5_fu_commit":
			var card:=H.parent_card(sim,int(f.ref))
			F.close(sim)
			if card.is_empty():return
			var legal:=_extra(sim,card)
			var extra: Array=f.selected.filter(func(s: int)->bool:return s in legal)
			if extra.is_empty():return
			sim._hero_turn.b5_fu_extra=0
			var all: Array=sim._native_declared_targets(card).duplicate()
			all.append_array(extra)
			T._switch_targets(sim,card,all)
			if card.has("b73_targets"):card.b73_targets=all.duplicate()
			sim._emit("skill",{"actor":a,"skill":FU,"card":card.effect,"targets":extra})
		"b5_dai_peer":
			F.close(sim)
			var repeat:=t==int(p.get("b5_dai_prev",-1))
			p.b5_dai_target=t
			sim._emit("skill",{"actor":a,"target":t,"skill":DAI})
			var eligible: Array=sim._deck.filter(func(id: int)->bool:
				return sim._cards[id].suit=="heart" and F.C.definition(String(sim._cards[id].type)).get("kind","")=="basic")
			if not eligible.is_empty():
				var id:=int(eligible[sim._rng.pick(eligible.size())])
				sim._deck.erase(id)
				sim._gain_hand(t,id,DAI)
				sim._native_sp4_after_gain(t)
				sim._emit("gain",{"actor":t,"amount":1,"skill":DAI})
			if repeat and sim._present(t):HP.lose_hp(sim,t,1,DAI)
