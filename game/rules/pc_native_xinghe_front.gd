extends RefCounted
## 龙血玄黄（原生 ExType 24）1244–1249。出牌窗口用阶段序号，武器区用公共区域状态，转换支线不二次发动主技能。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "b5_xinghe_front"
const ASK := "pc_native_xinghe5_front_choice"
const PLAY := "pc_native_xinghe5_front_play"
const KUANG := "xinghe_kuangli"
const XIONG := "xinghe_xiongsi"
const CUI := "xinghe_cuizhen"
const KUI := "xinghe_kuili"
const ZUO := "xinghe_zuoyou"
const SHOU := "xinghe_shishou"
# SpellData.DescList 是规则编号，不把菜单名字猜成规则；未覆盖编号回落到原生 Desc。
const ONE_PROC := [58,71,72,86,87,88,90,8905]
const FREE_YIN := [12,21,33,39,50,59,63,65,67,69,73,74,79]

static func mode_number(sim)->int:
	return int(sim.Army.MODES.get(sim._military_mode,{}).get("source_mode",-1))

static func setup(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		var p:Dictionary=sim._players[a]
		if not sim._has_skill(a,CUI) or p.has("b12_cui_open"):continue
		p.b12_cui_open=true
		if L.seats(sim,a,false).any(func(t:int)->bool:return not sim._native_area_closed(t,"weapon")):
			F.start(sim,FRAME,a,CUI,"opening",{"picked":[]});return true
	return false

static func play_open(sim,a:int)->void:
	if not sim._has_skill(a,KUANG):return
	var p:Dictionary=sim._players[a]
	if p.get("b12_kuang_epoch",-1)==F.epoch(sim):return
	p.b12_kuang_epoch=F.epoch(sim);p.b12_kuang_count=0;p.b12_kuang_marking=true
	var seats:=L.seats(sim,a,false)
	if seats.is_empty():return
	sim._rng.shuffle(seats)
	var n:=1+int(sim._rng.pick(seats.size()))
	for t:int in seats.slice(0,n):
		var owners:Array=sim._players[t].get("b12_kuang",[])
		if a not in owners:owners.append(a);sim._players[t].b12_kuang=owners
	L.skill(sim,a,KUANG)

static func clear_marks(sim,a:int)->void:
	if not sim._players[a].erase("b12_kuang_marking"):return
	for p:Dictionary in sim._players:
		var owners:Array=p.get("b12_kuang",[])
		owners.erase(a)
		if owners.is_empty():p.erase("b12_kuang")

static func designated(sim,c:Dictionary)->bool:
	var a:=int(c.source)
	if a<0 or a!=sim._active or sim._phase!="play" or c.get("delay_resolution",false) or c.has("b73_all_canceled"):return false
	if (c.effect=="sha")!=(c.step=="sha_specify"):return false
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,KUANG) and not sim._has_skill(a,CUI):return false
	var targets:Array=sim._native_declared_targets(c)
	for t:int in targets:
		if t==a or not sim._present(t):continue
		var once:="b12_kuang_"+str(t)
		if sim._has_skill(a,KUANG) and not c.has(once) and not sim._players[t].get("b12_kuang",[]).is_empty() and p.get("b12_kuang_epoch",-1)==F.epoch(sim) and int(p.get("b12_kuang_count",0))<(1 if mode_number(sim) in ONE_PROC else 2):
			c[once]=true
			if not F.payables(sim,a).is_empty() or not F.payables(sim,t).is_empty():
				p.b12_kuang_count=int(p.get("b12_kuang_count",0))+1
				sim._emit("skill",{"actor":a,"target":t,"skill":KUANG})
				sim._native_move_begin()
				for seat:int in [a,t]:
					var ids:=F.payables(sim,seat)
					if not ids.is_empty():sim._discard_held(seat,ids[sim._rng.pick(ids.size())],KUANG,false,false,a)
				sim._native_move_end();sim._draw(a,2,[],KUANG)
				return true
		once="b12_cui_"+str(t)
		if sim._has_skill(a,CUI) and not c.has(once) and sim.Records4._damage_card(String(c.effect)) and not sim._native_area_closed(t,"weapon") and sim._players[t].hand.size()>=sim._players[t].hp:
			c[once]=true;F.start(sim,FRAME,a,CUI,"hit_offer",{"target":t});return true
	return false

static func drawn(sim,a:int)->int:
	if not sim._has_skill(a,CUI):return 0
	var n:=1
	for t:int in L.seats(sim,a):
		if sim._native_area_closed(t,"weapon"):n+=1
	var p:Dictionary=sim._players[a]
	if p.get("b12_cui_draw",-1)!=F.epoch(sim):
		p.b12_cui_draw=F.epoch(sim);L.skill(sim,a,CUI)
	return mini(n,3)

static func committed(sim,a:int,t:int)->void:
	if a<0 or not sim._present(a) or not sim._has_skill(t,KUI) or not sim._native_area_closed(a,"weapon"):return
	sim._players[a].v5_closed.erase("weapon")
	sim._emit("skill",{"actor":t,"target":a,"skill":KUI})
	sim._emit("area_restored",{"actor":a,"slot":"weapon","skill":KUI})

static func _hand(sim,a:int)->Array:
	return sim._native_sp_discard_cards(a,sim._players[a].hand)

static func _targets(sim,a:int,yin:bool)->Array:
	return L.seats(sim,a).filter(func(t:int)->bool:
		return not yin or (int(sim._players[t].get("b4_shield",0))<5 and (mode_number(sim) in FREE_YIN or not sim._players[t].hand.is_empty())))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,XIONG) and not p.has("b12_xiong_used") and p.hand.size()>=3:
		opts.append(F.root(sim,PLAY,XIONG,"凶肆：弃置全部手牌，其他角色依次失去体力"))
	if sim._has_skill(a,ZUO) and p.get("b12_zuo_epoch",-1)!=F.epoch(sim) and not _targets(sim,a,p.get("b12_zuo_yin",false)).is_empty():
		opts.append(F.root(sim,PLAY,ZUO,"佐佑：选择角色执行"+("阴" if p.get("b12_zuo_yin",false) else "阳")+"效果"))

static func play(sim,a:int,op:Dictionary)->void:
	if op.skill==ZUO:
		F.start(sim,FRAME,a,ZUO,"target",{"yin":bool(sim._players[a].get("b12_zuo_yin",false))});return
	var p:Dictionary=sim._players[a]
	if p.has("b12_xiong_used") or p.hand.size()<3:return
	p.b12_xiong_used=true
	F.start(sim,FRAME,a,XIONG,"drain",{"peers":L.seats(sim,a,false)})
	L.skill(sim,a,XIONG);sim._native_move_begin()
	for id:int in _hand(sim,a):sim._discard_held(a,id,XIONG)
	sim._native_move_end()

static func _next_side(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var yin:=bool(f.yin)
	if f.get("mirror",false) or t==a or not sim._present(a) or not sim._has_skill(a,SHOU):F.close(sim);return
	f.mirror=true;f.yin=not yin;f.target=a;f.step="effect"
	L.skill(sim,a,SHOU)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var opts:Array[Dictionary]=[]
	if f.step=="drain":
		if f.peers.is_empty():F.close(sim);return
		var other:=int(f.peers.pop_front())
		if sim._present(other):L.CV.lose_hp(sim,other,1,XIONG)
		return
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"opening":
			for other:int in L.seats(sim,a,false):
				if other not in f.picked and not sim._native_area_closed(other,"weapon"):opts.append(F.peer_option(sim,f,"b12_cui_peer",other))
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"b12_cui_done","确定废除所选角色的武器区"))
			F.ask(sim,f,a,opts,true,ASK,"摧阵：选择至多三名其他角色；取消不废除任何区域")
		"close_slots":
			if f.picked.is_empty():F.close(sim);return
			t=int(f.picked.pop_front())
			if sim._present(t):sim.Restrict._abolish(sim,t,["weapon"],CUI)
		"hit_offer":F.ask(sim,f,a,[F.peer_option(sim,f,"b12_cui_hit",t)],true,ASK,"摧阵：废除该伤害牌目标的武器区")
		"target":
			for other:int in _targets(sim,a,bool(f.yin)):opts.append(F.peer_option(sim,f,"b12_zuo_target",other))
			F.ask(sim,f,a,opts,true,ASK,"佐佑：可选自己；选自己不触发侍守")
		"effect":
			if not sim._present(t):_next_side(sim,f);return
			var cost:=0 if mode_number(sim) in FREE_YIN else 1
			f.left=cost if f.yin else 2;f.step="discard";f.picked=[]
			if not f.yin:sim._draw(t,3,[],SHOU if f.get("mirror",false) else ZUO)
		"discard":
			var key:=SHOU if f.get("mirror",false) else ZUO
			var cards:=_hand(sim,t) if sim._present(t) else []
			if f.left<=f.picked.size() or cards.size()<=f.left:
				var pay:Array=cards if cards.size()<=f.left else f.picked
				f.step="after_pay"
				sim._native_move_begin()
				for id:int in pay:
					if id in cards:sim._discard_held(t,id,key)
				sim._native_move_end();return
			for id:int in cards:
				if id not in f.picked:opts.append(F.card_option(sim,f,"b12_zuo_discard",id))
			F.ask(sim,f,t,opts,false,ASK,"佐佑：由执行效果的角色选择自己的手牌")
		"after_pay":
			if sim._present(t) and f.yin:sim.Shi._shield(sim,t,1,SHOU if f.get("mirror",false) else ZUO)
			_next_side(sim,f)

static func _commit_open(sim,f:Dictionary)->void:
	f.picked=L.seats(sim,int(f.source),false).filter(func(t:int)->bool:return t in f.picked)
	f.step="close_slots";L.skill(sim,int(f.source),CUI)

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	match String(o.action):
		"pass":F.close(sim)
		"b12_cui_peer":
			f.picked.append(int(o.target))
			if f.picked.size()==3:_commit_open(sim,f)
		"b12_cui_done":_commit_open(sim,f)
		"b12_cui_hit":
			var t:=int(f.target);F.close(sim);sim._emit("skill",{"actor":a,"target":t,"skill":CUI});sim.Restrict._abolish(sim,t,["weapon"],CUI)
		"b12_zuo_target":
			f.target=int(o.target);f.step="effect"
			sim._players[a].b12_zuo_epoch=F.epoch(sim);sim._players[a].b12_zuo_yin=not f.yin
			sim._emit("skill",{"actor":a,"target":int(o.target),"skill":ZUO})
		"b12_zuo_discard":f.picked.append(int(o.card))

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if not p.get("b12_kuang",[]).is_empty():state.kuangli=p.b12_kuang.duplicate()
	if sim._has_skill(a,ZUO,true):state.zuoyou="阴" if p.get("b12_zuo_yin",false) else "阳"
	if p.has("b12_xiong_used"):state.xiongsi_used=true
