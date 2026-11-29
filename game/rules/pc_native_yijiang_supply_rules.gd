extends RefCounted
## 一将：督粮/腹鳞、樵拾/燕语。督粮查看的牌不出现在公共日志或其他席的选择视图。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Cat := preload("res://rules/pc_native_sp_recon_rules.gd")
const Policy := preload("res://rules/pc_native_sp_policy_rules.gd")
const FRAME := "b4_yj_supply"
const ASK := "pc_native_yj4_supply_choice"
const PLAY := "pc_native_yj4_supply_play"
const DU := "yj_duliang"
const FU := "yj_fulin"
const QIAO := "yj_qiaoshi"
const YAN := "yj_yanyu"

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,DU) and sim._hero_turn.get("yj4_du_epoch",-1)!=F.epoch(sim):
		for t:int in L.seats(sim,a,false):
			if not sim._players[t].hand.is_empty():
				var o:Dictionary=sim._opt(PLAY,-1,t,DU,DU)
				o.label="督粮："+String(sim._hero_profile(sim._players[t].hero).name)
				opts.append(o)
	if sim._has_skill(a,YAN):
		for id:int in sim._players[a].hand:
			if sim._cards[id].type!="sha":continue
			var o:Dictionary=sim._opt(PLAY,id,-1,YAN,YAN)
			o.shown=sim._public_card(id)
			o.label="燕语：重铸杀 %s %s"%[o.shown.suit,o.shown.rank]
			opts.append(o)

static func open(sim,a:int,o:Dictionary)->void:
	if o.skill==YAN:
		var id:=int(o.card)
		if id not in sim._players[a].hand or sim._cards[id].type!="sha":return
		if sim._hero_turn.get("yj4_yan_epoch",-1)!=F.epoch(sim):
			sim._hero_turn.yj4_yan_epoch=F.epoch(sim)
			sim._hero_turn.yj4_yan_count=0
		sim._hero_turn.yj4_yan_count+=1
		L.skill(sim,a,YAN)
		Policy._recast(sim,a,id,YAN)
		return
	var t:=int(o.target)
	if not sim._present(t) or sim._players[t].hand.is_empty():return
	sim._hero_turn.yj4_du_epoch=F.epoch(sim)
	L.skill(sim,a,DU)
	F.start(sim,FRAME,a,DU,"du_option",{"target":t})
	sim._snatch_card(a,t,sim._opt("hidden",-1,t),DU)

static func gained(sim,a:int,ids:Array)->void:
	if sim._phase in ["setup","finished"] or a!=sim._active:return
	var cards:Array=sim._hero_turn.get("yj4_fulin_cards",[])
	for id:int in ids:
		if id not in cards:cards.append(id)
	sim._hero_turn.yj4_fulin_cards=cards

static func lost(sim,a:int,id:int)->void:
	if a==sim._active:sim._hero_turn.get("yj4_fulin_cards",[]).erase(id)

static func fulin_marked(sim,a:int,id:int)->bool:
	# Native RED refresh reads current hand membership independently of
	# the discard window's separate rule that this card cannot be picked.
	return (a>=0 and a<sim._players.size() and sim._present(a) and a==sim._active
		and sim._hero_turn.get("turn",-1)==sim._turn and sim._has_skill(a,FU)
		and id in sim._players[a].hand and id in sim._hero_turn.get("yj4_fulin_cards",[]))

static func exempt(sim,a:int,id:int)->bool:
	return sim._phase=="discard" and a==sim._active and id in sim._hero_turn.get("yj4_fulin_cards",[]) and sim._has_skill(a,FU)

static func draw_open(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	if sim._hero_turn.get("yj4_du_draw_epoch",-1)!=F.epoch(sim):
		sim._hero_turn.yj4_du_draw_epoch=F.epoch(sim)
		sim._hero_turn.yj4_du_draw_bonus=int(p.get("yj4_du_due",0))
		p.erase("yj4_du_due")

static func male(sim,a:int)->Array:
	return L.seats(sim,a).filter(func(t:int)->bool:return sim._visible_sex(t)==0)

static func wants_end(sim,a:int)->bool:
	return sim._has_skill(a,YAN) and sim._hero_turn.get("yj4_yan_epoch",-1)==F.epoch(sim) and int(sim._hero_turn.get("yj4_yan_count",0))>=2

static func play_end(sim,a:int)->bool:
	if not wants_end(sim,a) or sim._hero_turn.get("yj4_yan_reward",-1)==F.epoch(sim):return false
	sim._hero_turn.yj4_yan_reward=F.epoch(sim)
	if male(sim,a).is_empty():return false
	F.start(sim,FRAME,a,YAN,"yan_reward")
	return true

static func end_phase(sim,a:int)->bool:
	for t:int in L.seats(sim,a,false):
		var tag:="yj4_qiao_"+str(t)
		if not sim._has_skill(t,QIAO) or sim._hero_turn.get(tag,-1)==F.epoch(sim):continue
		sim._hero_turn[tag]=F.epoch(sim)
		if sim._players[t].hand.size()==sim._players[a].hand.size():
			F.start(sim,FRAME,t,QIAO,"qiao",{"target":a})
			return true
	return false

static func _peek(sim)->Array:
	var seen:Array=[]
	for i in 2:
		var id:int=sim._pop_draw()
		if id>=0:seen.append(id)
	for i in range(seen.size()-1,-1,-1):sim._deck.push_front(seen[i])
	return seen

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("target",-1))
	var opts:Array[Dictionary]=[]
	var optional:=false
	var tip:=""
	if not sim._present(a):
		F.close(sim)
		return
	match String(f.step):
		"qiao":
			if not sim._present(t):
				F.close(sim)
				return
			optional=true
			opts.append(F.choice(sim,f,"yj4_qiao_pair","你与结束阶段角色各摸一张牌",-1,t))
		"yan_reward":
			optional=true
			for peer:int in male(sim,a):opts.append(F.peer_option(sim,f,"yj4_yan_draw",peer))
		"du_option":
			if not sim._present(t):
				F.close(sim)
				return
			opts.append(F.choice(sim,f,"yj4_du_top","令其观看牌堆顶两张并获得其中基本牌",-1,t))
			opts.append(F.choice(sim,f,"yj4_du_next","令其下个摸牌阶段多摸一张",-1,t))
		"du_view":
			a=t
			if not sim._present(t):
				F.close(sim)
				return
			var o:=F.choice(sim,f,"yj4_du_claim","看完：获得其中的基本牌")
			o.faces=f.seen.map(func(id:int)->Dictionary:return sim._public_card(id))
			var rows:=PackedStringArray()
			for face:Dictionary in o.faces:rows.append("%s %s %s"%[F.C.card_name(face.type),face.suit,face.rank])
			tip="仅你可见："+"；".join(rows)
			opts.append(o)
	F.ask(sim,f,a,opts,optional,ASK,tip)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	var t:=int(f.get("target",-1))
	match String(op.action):
		"pass":F.close(sim)
		"yj4_qiao_pair":
			F.close(sim)
			L.skill(sim,a,QIAO)
			sim._draw(a,1)
			if sim._present(t):sim._draw(t,1)
		"yj4_yan_draw":
			F.close(sim)
			L.skill(sim,a,YAN)
			sim._draw(int(op.target),2)
		"yj4_du_next":
			F.close(sim)
			sim._players[t].yj4_du_due=int(sim._players[t].get("yj4_du_due",0))+1
		"yj4_du_top":
			f.seen=_peek(sim)
			f.step="du_view"
		"yj4_du_claim":
			F.close(sim)
			var ids:Array=f.seen.filter(func(id:int)->bool:return id in sim._deck and Cat.category(sim._cards[id].type)==0)
			if not ids.is_empty():
				for id:int in ids:sim._deck.erase(id)
				sim._gain_hand_many(a,ids,DU)
				L.CV.after_gain(sim,a,ids.size())
				sim._emit("gain",{"actor":a,"skill":DU,"amount":ids.size()})
