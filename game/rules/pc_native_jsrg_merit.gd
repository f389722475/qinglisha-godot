extends RefCounted
## 兴马隆。真实区域移动按实体牌记账；观看手牌仅通过发给发动者的私有决策。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const R := preload("res://rules/pc_native_reaction_rules.gd")
const FRAME := "b4_campaign_merit"
const ASK := "pc_native_jsrg_merit_ask"
const PLAY := "pc_native_jsrg_merit_play"
const FEN := "jsrg_fennan"
const XUN := "jsrg_xunji"

static func book(sim)->Dictionary:
	if sim._v5_state.get("b4_merit",{}).get("turn",-1)!=sim._turn:
		sim._v5_state.b4_merit={"turn":sim._turn,"moved":[],"cards":[],"targets":[],"hurt":[]}
	return sim._v5_state.b4_merit

static func add_once(rows:Array,id:int)->void:
	if id>=0 and id not in rows:rows.append(id)

static func observe(sim,kind:String,e:Dictionary)->void:
	if kind in ["wei_field_moved","wu_field_moved"]:
		add_once(book(sim).moved,int(e.get("shown",{}).get("id",-1)))
	elif kind=="board_move":
		# 评才的迁装事件不携带 id；移动已结算，取接收方对应栏位上的实体。
		var t:=int(e.get("target",-1))
		if t<0:return
		for slot:String in sim._equip_slots():
			var id:=int(sim._players[t].get(slot,-1))
			if id>=0 and String(sim._cards[id].type)==e.get("card",""):add_once(book(sim).moved,id)

static func designated(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if a!=sim._active or not sim._has_skill(a,XUN) or f.get("delay_resolution",false):return
	var b:=book(sim)
	for t:int in sim._native_declared_targets(f):
		if t!=a:add_once(b.targets,t)

static func committed(sim,f:Dictionary,n:int)->void:
	if n<=0:return
	var b:=book(sim)
	if int(f.source)==sim._active:add_once(b.hurt,int(f.target))
	# Only a card's own damage can provide material. A skill's nested damage may share an ancestor card.
	var ids:Array=f.get("materials",[]).duplicate()
	add_once(ids,int(f.get("material",-1)))
	for i in range(sim._frames.size()-2,-1,-1):
		var parent:Dictionary=sim._frames[i]
		if parent.kind!="card":continue
		if String(parent.effect)==String(f.effect) and not f.get("b4_unreal",false):
			for id:int in parent.get("materials",[]):add_once(ids,id)
			add_once(ids,int(parent.get("material",-1)))
		break
	for id:int in ids:add_once(b.cards,id)

static func available(sim,from:int)->Array[Dictionary]:
	var legal:Array[Dictionary]=[]
	for to:int in L.seats(sim,from,false):
		var moves:Array[Dictionary]=[]
		G.Wei._push_moves(sim,moves,from,to,FEN)
		for op:Dictionary in moves:
			if op.card in book(sim).moved:continue
			if op.zone!="judgment" and not G.AE.payable(sim,from,int(op.card)):continue
			legal.append(op)
	return legal

static func append_play(sim,a:int,ops:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,FEN) or (p.get("b4_fen_epoch",-1)==F.epoch(sim) and int(p.get("b4_fen_used",0))>=2):return
	for t:int in L.seats(sim,a):
		if not sim._players[t].hand.is_empty() or not available(sim,t).is_empty():
			var op:Dictionary=sim._opt(PLAY,-1,t,FEN,FEN)
			op.label="奋难："+String(sim._hero_profile(sim._players[t].hero).name)
			ops.append(op)

static func play(sim,a:int,o:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.get("b4_fen_epoch",-1)!=F.epoch(sim):p.b4_fen_epoch=F.epoch(sim);p.b4_fen_used=0
	p.b4_fen_used+=1
	L.skill(sim,a,FEN);F.start(sim,FRAME,a,FEN,"method",{"peer":int(o.target),"chosen":[]})

static func end_phase(sim,a:int)->bool:
	if not sim._present(a) or not sim._has_skill(a,XUN) or sim._players[a].get("b4_merit_end",-1)==F.epoch(sim):return false
	sim._players[a].b4_merit_end=F.epoch(sim)
	var b:=book(sim)
	if b.targets.is_empty() or not b.targets.all(func(t:int)->bool:return t in b.hurt):return false
	var cards:Array=b.cards.filter(func(id:int)->bool:return id in sim._discard)
	if cards.is_empty():return false
	F.start(sim,FRAME,a,XUN,"prize",{"cards":cards,"receivers":[]});return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	if not sim._present(a) or (t>=0 and not sim._present(t)):F.close(sim);return
	var opts:Array[Dictionary]=[]
	var who:=a
	var opt:=false
	var hint:=""
	match String(f.step):
		"method":
			who=t;hint="奋难：请选择由对方执行的效果"
			if not available(sim,t).is_empty():opts.append(F.choice(sim,f,"merit_flip","令发动者翻面并移动你场上一张牌"))
			if not sim._players[t].hand.is_empty():opts.append(F.choice(sim,f,"merit_look","令发动者观看并重铸你的至多三张手牌"))
		"board":
			hint="奋难：选择实体牌和接收座位";opts=available(sim,t)
			for o:Dictionary in opts:o.label="将"+F.C.card_name(o.effective)+"移至"+String(sim._hero_profile(sim._players[o.target].hero).name)
		"recast":
			hint="奋难：仅你可见；选择零至三张，确认后同时重铸"
			for id:int in sim._players[t].hand:
				var selected:bool=id in f.chosen
				if not selected and f.chosen.size()>=3:continue
				var o:=F.card_option(sim,f,"merit_recast",id)
				o.selected=selected;opts.append(o)
			opts.append(F.choice(sim,f,"merit_done","确认重铸 %d 张"%f.chosen.size()))
		"prize":
			hint="勋济：选择弃牌堆中本回合造成伤害的实体牌（每人至多一张）";opt=true
			if L.seats(sim,a).all(func(peer:int)->bool:return peer in f.receivers):F.close(sim);return
			for id:int in f.cards:
				if id in sim._discard:opts.append(F.card_option(sim,f,"merit_prize",id))
		"receiver":
			hint="勋济：选择尚未分配过的角色"
			for peer:int in L.seats(sim,a):
				if peer not in f.receivers:opts.append(F.peer_option(sim,f,"merit_gain",peer))
	F.ask(sim,f,who,opts,opt,ASK,hint)

static func apply(sim,actor:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	match String(o.action):
		"pass":F.close(sim)
		"merit_flip":f.step="board";R._flip(sim,a,FEN)
		"merit_look":f.step="recast"
		"wei_move_field":
			F.close(sim)
			if actor==a and int(o.from)==t and available(sim,t).any(func(v:Dictionary)->bool:return v.id==o.id):G.Wei._move_field(sim,a,o)
		"merit_recast":
			var id:=int(o.card)
			if id in f.chosen:f.chosen.erase(id)
			elif f.chosen.size()<3 and id in sim._players[t].hand:f.chosen.append(id)
		"merit_done":
			var cards:Array=f.chosen.duplicate()
			F.close(sim)
			var gone:Array[int]=[]
			sim._native_move_begin()
			for id:int in cards:
				if id in sim._players[t].hand:
					sim._take(t,id,true);sim._to_discard(id);gone.append(id)
			sim._native_move_end()
			if not gone.is_empty():
				sim._emit("recast",{"actor":t,"source":a,"skill":FEN,"shown_cards":D.faces(sim,gone)})
				sim._draw(t,gone.size(),[],FEN)
		"merit_prize":f.prize=int(o.card);f.step="receiver"
		"merit_gain":
			var to:=int(o.target)
			if to not in f.receivers and int(f.prize) in sim._discard:
				if f.receivers.is_empty():L.skill(sim,a,XUN)
				f.cards.erase(int(f.prize));f.receivers.append(to);f.step="prize";D.gain(sim,to,[int(f.prize)],XUN,true)
			else:f.step="prize"
