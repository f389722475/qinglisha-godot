extends RefCounted
## SP/手杀牌序：PC BingQing / MingCha / JingZhong / XingTu / JueZhi 与 1622/1623 的实体牌追踪。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const Cat := preload("res://rules/pc_native_sp_recon_rules.gd")
const FRAME := "b4_sp_deck_skills"
const ASK := "pc_native_sp4_deck_choice"
const PLAY := "pc_native_sp4_deck_play"
const BING := "sp4_bingqing"
const MING := "sp4_mingcha"
const JING := "sp4_jingzhong"
const XING := "sp4_xingtu"
const JUE := "sp4_juezhi"
const QI := "sp4_qirang"
const YU := "sp4_yuhua"
const SUITS := ["spade","club","heart","diamond"]

static func _later(sim,key:String,a:int,fields:Dictionary={})->void:
	var row:={"key":key,"seat":a}
	row.merge(fields,true)
	var jobs:Array=sim._v5_state.get("sp4_deck_jobs",[])
	jobs.append(row)
	sim._v5_state.sp4_deck_jobs=jobs

static func turn_begin(sim,a:int)->void:
	for peer:Dictionary in sim._players:
		var due:Dictionary=peer.get("sp4_jing_turns",{})
		for who:String in due.keys():
			var mark:Dictionary=due[who]
			if mark.turn>=0 and int(mark.turn)!=sim._turn:due.erase(who)
			elif int(who)==a and int(mark.turn)<0:mark.turn=sim._turn

static func _eligible_jing(sim,a:int)->Array:
	var owners:Array=[]
	for who:int in L.seats(sim,sim._active,false)+[sim._active]:
		var mark:Dictionary=sim._players[who].get("sp4_jing_turns",{}).get(str(a),{})
		if sim._present(who) and not mark.is_empty() and int(mark.turn)==sim._turn:owners.append(who)
	return owners

static func prior_multiple(sim,a:int,id:int,form:String)->bool:
	if id<0 or form!="" or not sim._has_skill(a,XING):return false
	var last:=int(sim._players[a].get("sp4_rank_last",0))
	return last>0 and int(sim._cards[id].rank)%last==0

static func exempt(sim,a:int,id:int)->bool:
	return sim._has_skill(a,YU) and Cat.category(sim._cards[id].type)!=0

static func reach(sim,a:int,id:int,form:String)->bool:
	return id>=0 and form=="" and sim._has_skill(a,QI) and id in sim._players[a].get("sp4_qi_tricks",[])

static func taking(sim,a:int,id:int)->void:
	if reach(sim,a,id,""):
		var pending:Dictionary=sim._v5_state.get("sp4_qi_cast",{})
		pending[str(id)]=a
		sim._v5_state.sp4_qi_cast=pending

static func lost(sim,a:int,id:int)->void:
	sim._players[a].get("sp4_qi_tricks",[]).erase(id)

static func equipped(sim,a:int)->void:
	if sim._present(a) and sim._has_skill(a,QI):_later(sim,QI,a)

static func draw_open(sim,a:int)->bool:
	if not sim._has_skill(a,MING) or sim._hero_turn.get("sp4_ming_epoch",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_ming_epoch=F.epoch(sim)
	var ids:=Deck.lift(sim,3)
	if ids.is_empty():return false
	L.skill(sim,a,MING)
	Deck.reveal(sim,a,MING,ids)
	F.start(sim,FRAME,a,MING,"ming",{"seen":ids})
	return true

static func discard_end(sim,a:int)->bool:
	if not sim._has_skill(a,JING) or sim._hero_turn.get("sp4_jing_asked",-1)==F.epoch(sim) or int(sim._hero_turn.get("sp4_jing_black",0))<2:return false
	sim._hero_turn.sp4_jing_asked=F.epoch(sim)
	if L.seats(sim,a,false).is_empty():return false
	F.start(sim,FRAME,a,JING,"jing")
	return true

static func end_phase(sim,a:int)->bool:
	if not sim._has_skill(a,YU) or sim._players[a].hand.size()<=int(sim._players[a].hp) or sim._hero_turn.get("sp4_yu_end",-1)==F.epoch(sim):return false
	sim._hero_turn.sp4_yu_end=F.epoch(sim)
	var types:Array=[]
	for id:int in sim._players[a].hand:
		var typ:=Cat.category(sim._cards[id].type)
		if typ>=0 and typ not in types:types.append(typ)
	var ids:=Deck.lift(sim,types.size(),true)
	if ids.is_empty():return false
	L.skill(sim,a,YU)
	F.start(sim,FRAME,a,YU,"yu_top",{"seen":ids,"top":[],"bottom":[]})
	return true

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,JUE) and F.payables(sim,a).size()>=2:opts.append(F.root(sim,PLAY,JUE,"爵制：弃置至少两张牌"))

static func open(sim,a:int)->void:
	F.start(sim,FRAME,a,JUE,"price",{"picked":[]})

static func discarded(sim,a:int,id:int,face:Dictionary,reason:String,discarder:int)->void:
	if a==sim._active and sim._phase=="discard" and discarder in [-2,a] and reason not in ["death","replace","recast"] and id in sim._discard and not F.C.is_red(String(face.suit)) and sim._has_skill(a,JING):
		sim._hero_turn.sp4_jing_black=int(sim._hero_turn.get("sp4_jing_black",0))+1

static func _matches(frame:Dictionary,r:Dictionary)->bool:
	if frame.get("kind")!="card" or frame.get("delay_resolution",false) or frame.get("source",-1)!=r.a or frame.get("effect","")!=r.card:return false
	if r.ids.is_empty():return int(frame.get("material",-1))<0
	return int(frame.get("material",-1)) in r.ids or frame.get("materials",[]).any(func(n:int)->bool:return n in r.ids)

static func _attach(frame:Dictionary,r:Dictionary)->void:
	var records:Array=frame.get("sp4_deck_uses",[])
	records.append(r)
	frame.sp4_deck_uses=records

static func opening(sim,frame:Dictionary)->void:
	var records:Array=sim._v5_state.get("sp4_deck_unframed",[])
	for r:Dictionary in records.duplicate():
		if _matches(frame,r):
			records.erase(r)
			_attach(frame,r)

static func observe(sim,kind:String,event:Dictionary)->void:
	if not F.is_use(kind,event):return
	var a:=int(event.get("actor",-1))
	if a<0:return
	var faces:Array=sim._revealed_materials(event)
	var ids:Array=[]
	for obj:Variant in faces:
		if obj is Dictionary and int(obj.get("id",-1))>=0:ids.append(int(obj.id))
	var face:Dictionary=faces[0] if faces.size()==1 and faces[0] is Dictionary else {}
	var rank:=int(face.get("rank",0))
	var suit:=String(face.get("suit",""))
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,XING):
		var last:=int(p.get("sp4_rank_last",0))
		p.sp4_rank_last=rank
		if last>0 and rank>0 and last%rank==0:_later(sim,"xing_draw",a)
	var pending:Dictionary=sim._v5_state.get("sp4_qi_cast",{})
	for id:int in ids:
		if pending.get(str(id),-1)==a:
			pending.erase(str(id))
			if not event.get("virtual",false) and String(event.card)==String(sim._cards[id].type) and sim._has_skill(a,QI):_later(sim,"qi_draw",a)
	if a!=sim._active or sim._phase!="play":return
	var reward:=0
	if sim._has_skill(a,BING) and suit in SUITS:
		if sim._hero_turn.get("sp4_bingqing_epoch",-1)!=F.epoch(sim):
			sim._hero_turn.sp4_bingqing_epoch=F.epoch(sim)
			sim._hero_turn.sp4_bingqing_suits=[]
		var seen:Array=sim._hero_turn.sp4_bingqing_suits
		if suit not in seen:
			seen.append(suit)
			reward=seen.size()
	var owners:=_eligible_jing(sim,a) if not ids.is_empty() else []
	if reward<2 and owners.is_empty():return
	var r:={"a":a,"card":String(event.card),"ids":ids,"epoch":F.epoch(sim),"reward":reward,"jing":owners}
	if kind=="use" and not sim._frames.is_empty() and _matches(sim._frames.back(),r):
		_attach(sim._frames.back(),r)
	elif kind=="respond":
		# A counter's material stays in ordering through the counter-chain. Award it only once it really reaches discard.
		if event.card=="wuxie" and not sim._frames.is_empty() and sim._frames.back().kind=="card":
			var parent:Dictionary=sim._frames.back()
			if reward>=2:
				_later(sim,BING,a,{"mode":reward})
				r.reward=0
			_attach(parent,r)
		else:_settle(sim,r)
	else:
		var unplaced:Array=sim._v5_state.get("sp4_deck_unframed",[])
		unplaced.append(r)
		sim._v5_state.sp4_deck_unframed=unplaced

static func _settle(sim,r:Dictionary)->void:
	if int(r.reward)>=2:_later(sim,BING,int(r.a),{"mode":int(r.reward)})
	for owner:int in r.jing:
		_later(sim,"jing_gain",owner,{"caster":r.a,"ids":r.ids,"epoch":r.epoch})

static func finished(sim,f:Dictionary)->void:
	for r:Dictionary in f.get("sp4_deck_uses",[]):_settle(sim,r)

static func flush(sim)->bool:
	var free:Array=sim._v5_state.get("sp4_deck_unframed",[])
	for r:Dictionary in free.duplicate():
		free.erase(r)
		_settle(sim,r)
	var jobs:Array=sim._v5_state.get("sp4_deck_jobs",[])
	while not jobs.is_empty():
		var job:Dictionary=jobs.pop_front()
		var a:=int(job.seat)
		if not sim._present(a):continue
		match String(job.key):
			QI:
				if not sim._has_skill(a,QI):continue
				F.start(sim,FRAME,a,QI,"qi")
			"qi_draw","xing_draw":
				var key:=QI if job.key=="qi_draw" else XING
				L.skill(sim,a,key)
				sim._draw(a,1)
			BING:
				if not sim._has_skill(a,BING):continue
				F.start(sim,FRAME,a,BING,"bing",{"mode":int(job.mode)})
			"jing_gain":
				var mark:Dictionary=sim._players[a].get("sp4_jing_turns",{}).get(str(job.caster),{})
				if mark.is_empty() or int(mark.turn)!=sim._turn:continue
				if int(mark.get("epoch",-1))!=int(job.epoch):
					mark.epoch=job.epoch
					mark.used=0
				if int(mark.used)>=3 or not job.ids.any(func(id:int)->bool:return id in sim._discard):continue
				mark.used+=1
				L.skill(sim,a,JING)
				Deck.gain(sim,a,job.ids,JING,true)
		return true
	return false

static func _zone_ops(sim,f:Dictionary,t:int,opts:Array[Dictionary])->void:
	for z:Dictionary in sim._zone_choices(t,true,int(f.source)):
		if t==int(f.source) and z.action=="hidden":
			for id:int in sim._native_sp_discard_cards(t,sim._players[t].hand):
				var o:=F.card_option(sim,f,"sp4_bing_own",id)
				o.target=t
				opts.append(o)
		else:
			var o:=F.choice(sim,f,"sp4_bing_strip","一张暗手牌" if z.action=="hidden" else F.C.card_name(z.effective),int(z.card),t)
			o.label=String(sim._hero_profile(sim._players[t].hero).name)+" · "+String(o.label)
			o.id+=":"+String(z.action)
			o.zone=z
			opts.append(o)

static func _finish_yu(sim, top: Array, bottom: Array) -> void:
	Deck.stack(sim, top, true)
	Deck.stack(sim, bottom, false)
	F.close(sim)


static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	var optional:=false
	var tip:=""
	if not sim._present(a):
		if f.step in ["ming","yu_top","yu_bottom"]:Deck.discard(sim,f.seen)
		F.close(sim)
		return
	match String(f.step):
		"ming":
			if f.seen.any(func(id:int)->bool:return int(sim._cards[id].rank)<=8):
				var o:=F.choice(sim,f,"sp4_ming_take","获得亮出牌中所有点数≤8的牌，放弃通常摸牌")
				o.amount=f.seen.filter(func(id:int)->bool:return int(sim._cards[id].rank)<=8).size()
				opts.append(o)
			else:
				Deck.discard(sim,f.seen)
				F.close(sim)
				return
			opts.append(F.choice(sim,f,"sp4_ming_normal","正常摸牌"))
		"ming_peer":
			optional=true
			for t:int in L.seats(sim,a,false):
				if not sim._zone_choices(t,false,a).is_empty():opts.append(F.peer_option(sim,f,"sp4_ming_snatch",t))
		"jing":
			optional=true
			for t:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"sp4_jing_peer",t))
		"qi":
			optional=true
			opts.append(F.choice(sim,f,"sp4_qi_gain","从牌堆中获得一张锦囊牌"))
		"bing":
			optional=true
			for t:int in L.seats(sim,a):
				match int(f.mode):
					2:opts.append(F.peer_option(sim,f,"sp4_bing_draw",t))
					3:_zone_ops(sim,f,t,opts)
					4:
						if t!=a:opts.append(F.peer_option(sim,f,"sp4_bing_hit",t))
		"yu_top","yu_bottom":
			var ids:Array=f.seen.filter(func(id:int)->bool:return id not in f.top and id not in f.bottom)
			if ids.is_empty():
				_finish_yu(sim, f.top, f.bottom)
				return
			for id:int in ids:opts.append(F.card_option(sim,f,"sp4_yu_place",id))
			if f.step=="yu_top":opts.append(F.choice(sim,f,"sp4_yu_switch","其余牌移至堆底"))
			tip=("选择下一张堆顶牌（首选在最上）" if f.step=="yu_top" else "选择下一张堆底牌（最后选的在最下）")+"。仅你可见。"
		"price":
			optional=true
			for id:int in F.payables(sim,a):
				var o:=F.card_option(sim,f,"sp4_jue_toggle",id)
				o.selected=id in f.picked
				if o.selected:o.label="取消 "+o.label
				opts.append(o)
			if f.picked.size()>=2:opts.append(F.choice(sim,f,"sp4_jue_spend","确定弃置 %d 张"%f.picked.size()))
	F.ask(sim,f,a,opts,optional,ASK,tip)

static func apply(sim,a:int,op:Dictionary,f:Dictionary)->void:
	match String(op.action):
		"pass":F.close(sim)
		"sp4_ming_normal":
			Deck.discard(sim,f.seen)
			F.close(sim)
		"sp4_ming_take":
			var valid:Array=f.seen.filter(func(id:int)->bool:return int(sim._cards[id].rank)<=8)
			var n:=Deck.gain(sim,a,valid,MING)
			Deck.discard(sim,f.seen)
			if n>0:
				f.step="ming_peer"
				sim._hero_turn.v4_draw_done=true
				sim._native_yj4_replaced_draw(a)
			else:F.close(sim)
		"sp4_ming_snatch":
			F.close(sim)
			Deck.give_random_zone(sim,a,int(op.target),MING)
		"sp4_jing_peer":
			F.close(sim)
			L.skill(sim,a,JING)
			var marks:Dictionary=sim._players[a].get("sp4_jing_turns",{})
			marks[str(op.target)]={"turn":-1}
			sim._players[a].sp4_jing_turns=marks
		"sp4_qi_gain":
			F.close(sim)
			L.skill(sim,a,QI)
			for id:int in sim._deck:
				if Cat.category(sim._cards[id].type)==1:
					sim._deck.erase(id)
					var marks:Array=sim._players[a].get("sp4_qi_tricks",[])
					marks.append(id)
					sim._players[a].sp4_qi_tricks=marks
					sim._gain_hand(a,id,QI)
					sim._native_sp4_after_gain(a)
					sim._emit("gain",{"actor":a,"skill":QI,"amount":1})
					break
		"sp4_bing_draw","sp4_bing_hit","sp4_bing_strip","sp4_bing_own":
			F.close(sim)
			L.skill(sim,a,BING)
			match String(op.action):
				"sp4_bing_draw":sim._draw(int(op.target),2)
				"sp4_bing_hit":F.damage(sim,a,int(op.target),BING)
				"sp4_bing_own":sim._discard_held(a,int(op.card),BING)
				_:sim._remove_zone_card(int(op.target),op.zone,BING,a)
		"sp4_yu_place":
			if f.step=="yu_top":f.top.append(int(op.card))
			else:f.bottom.append(int(op.card))
		"sp4_yu_switch":f.step="yu_bottom"
		"pc_deck_order":_finish_yu(sim, op.top, op.bottom)
		"sp4_jue_toggle":
			var id:=int(op.card)
			if id in f.picked:f.picked.erase(id)
			else:f.picked.append(id)
		"sp4_jue_spend":
			F.close(sim)
			var legal:=F.payables(sim,a)
			if f.picked.size()<2 or not f.picked.all(func(id:int)->bool:return id in legal):return
			var total:=0
			L.skill(sim,a,JUE)
			sim._native_move_begin()
			for id:int in f.picked:
				total+=int(sim._cards[id].rank)
				sim._discard_held(a,id,JUE)
			sim._native_move_end()
			var rank:=1+(total-1)%13
			var ids:Array=sim._deck.filter(func(id:int)->bool:return int(sim._cards[id].rank)==rank)
			if not ids.is_empty():
				var id:=int(ids[sim._rng.pick(ids.size())])
				sim._deck.erase(id)
				sim._gain_hand(a,id,JUE)
				sim._native_sp4_after_gain(a)
				sim._emit("gain",{"actor":a,"skill":JUE,"amount":1})
