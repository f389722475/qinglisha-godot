extends RefCounted
## 原生 11076 只封同色手牌，不套用其他版本的失效防具／回复摸牌；11210、1126 按实体区域取牌。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "b5_jie_yj_turn"
const ASK := "pc_native_yj5_jiebiao_choice"
const QIAN := "jie_yj_qianxi"
const DANG := "jie_yj_dangxian"
const FU := "jie_yj_fuli"
const PING := "jie_yj_pingkou"

static func prepare(sim,a:int)->bool:
	if not sim._has_skill(a,QIAN) or sim._hero_turn.get("b514_qian_seen",-1)==F.epoch(sim):return false
	sim._hero_turn.b514_qian_seen=F.epoch(sim)
	F.start(sim,FRAME,a,QIAN,"qian_offer");return true

static func allowed(sim,a:int,id:int)->bool:
	if id<0 or not sim._players[a].has("b514_block"):return true
	var blocked:Dictionary=sim._players[a].b514_block
	if not sim._native_is_real_use_hand(a,id):return true
	var color:="red" if F.C.is_red(sim.Wu.suit(sim,a,id)) else "black"
	return int(blocked.get(color,-1))!=sim._turn

static func permits(sim,a:int,o:Dictionary)->bool:
	if not sim._players[a].has("b514_block"):return true
	if not allowed(sim,a,int(o.get("card",-1))):return false
	for id:int in o.get("materials",[]):
		if not allowed(sim,a,id):return false
	return true

static func public_marks(sim,a:int,view:Dictionary)->void:
	var colors:Array=[]
	for color:String in sim._players[a].get("b514_block",{}):
		if sim._players[a].b514_block[color]==sim._turn:colors.append(color)
	if not colors.is_empty():view.qianxi_blocked_hand_colors=colors

static func early_play(sim,a:int)->bool:
	if not sim._has_skill(a,DANG):return false
	L.skill(sim,a,DANG)
	# First matching real Sha in the discard ledger. No made-up Sha, no search/shuffle of the draw pile.
	var matched:=-1
	for id:int in sim._discard:
		if sim._cards[id].type=="sha":matched=id;break
	if matched>=0:
		sim._discard.erase(matched);sim.Conduct6.left_discard(sim,matched)
		sim._gain_hand(a,matched,DANG);sim._native_sp4_after_gain(a)
		sim._emit("gain",{"actor":a,"amount":1,"skill":DANG,"shown":sim._public_card(matched),"from":"discard"})
	sim._hero_turn.b17_play_before_prepare=true;sim._hero_turn.b17_prepare_pending=true
	sim._advance_phase("play")
	return true

static func unique_high(sim,a:int)->bool:
	for t:int in L.seats(sim,a,false):
		if int(sim._players[t].hp)>=int(sim._players[a].hp):return false
	return true

static func ping_reward(sim,a:int)->void:
	if not sim._present(a):return
	var eligible:Array=sim._deck.filter(func(id:int)->bool:return F.Cat.category(sim._cards[id].type)==2)
	if eligible.is_empty():return
	var id:=int(eligible[sim._rng.pick(eligible.size())])
	sim._deck.erase(id);sim._gain_hand(a,id,PING);sim._native_sp4_after_gain(a)
	sim._emit("gain",{"actor":a,"amount":1,"skill":PING,"from":"deck","shown":sim._public_card(id)})

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var opts:Array[Dictionary]=[]
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"qian_failed":F.close(sim)
		"qian_offer":F.ask(sim,f,a,[F.choice(sim,f,"b514_qian_use","摸一张，再弃一张")],true,ASK,"潜袭：可以不发动")
		"qian_pay":
			for id:int in F.payables(sim,a):opts.append(F.card_option(sim,f,"b514_qian_drop",id))
			F.ask(sim,f,a,opts,false,ASK,"潜袭：弃置一张手牌或装备，记录弃置时的颜色")
		"qian_peer":
			for t:int in L.seats(sim,a,false):
				if sim._distance(a,t)==1:opts.append(F.peer_option(sim,f,"b514_qian_peer",t))
			F.ask(sim,f,a,opts,false,ASK,"潜袭：选择一名距离为1的角色，本回合禁用及禁打同色手牌")

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	match String(o.action):
		"pass":F.close(sim)
		"b514_qian_use":
			f.step="qian_pay";L.skill(sim,a,QIAN);sim._draw(a,1,[],QIAN)
		"b514_qian_drop":
			var id:=int(o.card)
			f.color="red" if F.C.is_red(sim.Wu.suit(sim,a,id)) else "black"
			f.step="qian_peer";sim._discard_held(a,id,QIAN)
			if id in L.he(sim,a):f.step="qian_failed"
		"b514_qian_peer":
			var t:=int(o.target);F.close(sim)
			if not sim._players[t].has("b514_block"):sim._players[t].b514_block={}
			sim._players[t].b514_block[f.color]=sim._turn
			sim._emit("skill_status",{"actor":a,"target":t,"skill":QIAN,"color":f.color,"active":true})
