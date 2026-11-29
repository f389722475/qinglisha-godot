extends RefCounted
## 星董卓 820：一次移动是一批，不用同一帧／同一回合代替一次移动。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "b5_star_dongzhuo"
const ASK := "pc_native_star5_dong_choice"
const XIONG := "star_xiongjin"
const ZHEN := "star_zhenbian"
const BAO := "star_baoxi"
const X_DISCARD := "x_discard"
const X_CONFIRM := "b11_x_confirm_discard"

static func _round_key(sim,a:int,key:String)->bool:
	return int(sim._players[a].get(key,-1))==sim._round

static func play_open(sim,t:int)->bool:
	for a:int in L.seats(sim,t):
		if not sim._has_skill(a,XIONG):continue
		var p:Dictionary=sim._players[a];var key:="b11_x_own" if t==a else "b11_x_other"
		if _round_key(sim,a,key) or p.get("b11_x_asked",-1)==F.epoch(sim):continue
		p.b11_x_asked=F.epoch(sim)
		F.start(sim,FRAME,a,XIONG,"draw",{"target":t,"quota":key})
		return true
	return false

static func discard_phase(sim,t:int)->bool:
	var dues:Array=sim._hero_turn.get("b11_x_dues",[])
	if dues.is_empty():return false
	var row:Dictionary=dues.pop_front()
	if row.target!=t or row.turn!=sim._turn:return true
	var own:bool=row.owner==t
	var ids:=_xiongjin_cards(sim,t,own)
	if sim._native_111_skill_cast_rules():
		if not ids.is_empty():F.start(sim,FRAME,t,XIONG,X_DISCARD,{"x_owner":int(row.owner),"x_turn":sim._turn})
	else:
		_discard_xiongjin(sim,t,ids)
	return true

static func _xiongjin_cards(sim,t:int,own:bool)->Array[int]:
	var ids:Array[int]=[]
	for id:int in F.payables(sim,t):
		if _basic(sim,id)!=own:ids.append(id)
	return ids

static func _discard_xiongjin(sim,t:int,ids:Array)->void:
	sim._native_move_begin(t)
	for id:int in ids:sim._discard_held(t,id,XIONG)
	sim._native_move_end()

static func xiongjin_edit(sim,a:int,f:Dictionary,d:Dictionary)->Dictionary:
	if not sim._native_111_skill_cast_rules() or d.get("kind")!=ASK or d.get("effect")!=XIONG or d.get("actor")!=a:
		return {}
	if f.get("step")!=X_DISCARD or f.get("effect")!=XIONG or f.get("source")!=a \
		or f.get("x_turn")!=sim._turn or sim._active!=a or sim._phase!="discard" or not sim._present(a):
		return {}
	var ids:=_xiongjin_cards(sim,a,int(f.x_owner)==a)
	if ids.is_empty():return {}
	var spec:=MaterialEdit.make(ids,ids.size(),ids.size())
	spec.can_cancel=false
	return spec

static func _basic(sim,id:int)->bool:
	return F.Cat.category(String(sim._cards[id].type))==0

static func movement(sim,begin:bool)->void:
	var state:Dictionary=sim._v5_state
	var depth:=int(state.get("b11_move_depth",0))+(1 if begin else -1)
	if depth>0:state.b11_move_depth=depth;return
	state.erase("b11_move_depth")
	var rows:Array=state.get("b11_moving",[])
	state.erase("b11_moving")
	_settle(sim,rows)

static func entered(sim,id:int,used:bool,limit:bool)->void:
	if not sim._players.any(func(p:Dictionary)->bool:return p.alive and (sim._has_skill(int(p.id),ZHEN) or sim._has_skill(int(p.id),BAO))):return
	var row:=[id,used]
	if limit:
		if not sim._hero_turn.has("b11_limit_rows"):sim._hero_turn.b11_limit_rows=[]
		sim._hero_turn.b11_limit_rows.append(row)
	elif int(sim._v5_state.get("b11_move_depth",0))>0:
		if not sim._v5_state.has("b11_moving"):sim._v5_state.b11_moving=[]
		sim._v5_state.b11_moving.append(row)
	else:_settle(sim,[row])

static func limit_done(sim)->bool:
	var rows:Array=sim._hero_turn.get("b11_limit_rows",[])
	if rows.is_empty():return false
	sim._hero_turn.erase("b11_limit_rows");_settle(sim,rows)
	return true

static func _settle(sim,rows:Array)->void:
	if rows.is_empty():return
	var basic:=0;var other:=0;var suits:Array=[];var seen:={}
	for row:Array in rows:
		var id:=int(row[0])
		if seen.has(id):continue
		seen[id]=true
		if _basic(sim,id):basic+=1
		else:other+=1
		var suit:=String(sim._cards[id].suit)
		if not row[1] and suit in ["heart","diamond","spade","club"] and suit not in suits:suits.append(suit)
	for a:int in L.seats(sim,sim._active):
		var p:Dictionary=sim._players[a]
		if sim._has_skill(a,ZHEN) and not suits.is_empty():
			var marks:Array=p.get("b11_zhen",[]);var before:=marks.size()
			for suit:String in suits:
				if suit not in marks:marks.append(suit)
			p.b11_zhen=marks
			var grow:=marks.size()==4 and int(p.max_hp)<8
			if marks.size()!=before or grow:L.skill(sim,a,ZHEN)
			if grow:
				p.erase("b11_zhen");sim.DivineAwake.max_hp(sim,a,1,ZHEN)
		if not sim._has_skill(a,BAO):continue
		var forms:Array=[]
		if basic>=2 and not _round_key(sim,a,"b11_bao_juedou"):forms.append("juedou")
		if other>=2 and not _round_key(sim,a,"b11_bao_sha"):forms.append("sha")
		if not forms.is_empty():
			if not sim._v5_state.has("b11_bao_due"):sim._v5_state.b11_bao_due=[]
			sim._v5_state.b11_bao_due.append({"a":a,"forms":forms,"round":sim._round})

static func flush(sim)->bool:
	var rows:Array=sim._v5_state.get("b11_bao_due",[])
	if rows.is_empty():return false
	var r:Dictionary=rows.pop_front()
	if rows.is_empty():sim._v5_state.erase("b11_bao_due")
	if sim._present(int(r.a)) and sim._has_skill(int(r.a),BAO) and r.round==sim._round:
		F.start(sim,FRAME,int(r.a),BAO,"form",{"forms":r.forms})
	return true

static func _targets(sim,a:int,form:String)->Array:
	if sim._native_no_more_uses(a) or (form=="sha" and sim._native_sha_forbidden(a)):return []
	var w:=String(sim._equipment(a,"weapon"))
	return L.seats(sim,a,false).filter(func(t:int)->bool:
		return sim._sha_in_range(a,t,w,false,false,sim._native_sha_range_exempt(a,-1,BAO)) if form=="sha" else (sim._native_target_allowed(a,t,form) and not sim.NativeHero.blocks_target(sim,t,form)))

static func _hand(sim,a:int,form:String)->Array:
	return sim._players[a].hand.filter(func(id:int)->bool:return sim._native_material_allowed(a,id) and sim.MouMartial.material_form_allowed(sim,a,id,form))

static func baoxi_edit(sim,a:int,f:Dictionary)->Dictionary:
	if f.get("step")!="joint" or int(f.get("source",-1))!=a or not sim._present(a) or not sim._has_skill(a,BAO):return {}
	var form:=String(f.form)
	if not form in f.forms or _round_key(sim,a,"b11_bao_"+form):return {}
	var peers:Array[int]=[];peers.assign(_targets(sim,a,form))
	if peers.is_empty():return {}
	var cards:Array[int]=[];cards.assign(_hand(sim,a,form))
	return MaterialEdit.make(cards,1,1,peers)

static func _declare(sim,f:Dictionary,t:int)->void:
	var a:=int(f.source)
	f.target=t;f.forms.erase(f.form);f.step="dispatch"
	sim._players[a]["b11_bao_"+String(f.form)]=sim._round
	L.skill(sim,a,BAO);sim.DivineAwake.max_hp(sim,a,-1,BAO)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var opts:Array[Dictionary]=[]
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"draw":F.ask(sim,f,a,[F.choice(sim,f,"b11_x_draw","摸牌并于此回合弃牌阶段弃置指定类别")],true,ASK,"雄进：自己和其他角色的出牌阶段分别每轮限一次")
		X_DISCARD:
			var own:=int(f.x_owner)==a
			var n:=_xiongjin_cards(sim,a,own).size()
			if n==0:F.close(sim);return
			var label:="弃置%d张%s基本牌" % [n,"非" if own else ""]
			# Everyone has a reachable confirm path, even when the discarder has
			# no XiongJin skill button. The eligible full set is unique.
			F.ask(sim,f,a,[F.choice(sim,f,X_CONFIRM,label)],false,ASK,"雄进："+label)
		"form":
			for form:String in f.forms:
				if not _round_key(sim,a,"b11_bao_"+form) and not _hand(sim,a,form).is_empty() and not _targets(sim,a,form).is_empty():
					opts.append(F.choice(sim,f,"b11_bao_"+form,"减体力上限，将手牌当"+F.C.card_name(form)))
			F.ask(sim,f,a,opts,true,ASK,"暴袭：同一次入弃牌堆内至少两张同类别牌")
		"card":
			for id:int in _hand(sim,a,f.form):opts.append(F.card_option(sim,f,"b11_bao_card",id))
			F.ask(sim,f,a,opts,true,ASK,"暴袭：选择一张自己的手牌")
		"target":
			for t:int in _targets(sim,a,f.form):opts.append(F.peer_option(sim,f,"b11_bao_target",t))
			F.ask(sim,f,a,opts,true,ASK,"暴袭：选择合法目标，确认后才支付")
		"joint":
			# XingBaoXi.lua:153–154,157–171 selects one physical own hand
			# card and a target before sending a single combined spell reply.
			L.ask(sim,f,a,opts,true,ASK)
			sim._choice.hint="暴袭：选一张手牌和一名目标，确定后减1点体力上限并使用"+F.C.card_name(String(f.form))
		"dispatch":
			var t:=int(f.target);var id:=int(f.cost);var form:=String(f.form)
			f.step="form"
			if id not in _hand(sim,a,form) or t not in _targets(sim,a,form):return
			if form=="sha":
				sim.Gear.begin_sha(sim,a,t,[id],BAO,false,[],false,0,"",-1,{"sp4_virtual_sha":true,"b4_cast_nature":true})
			else:sim._native_virtual_trick(a,form,[t],[id],BAO,-1,0,a)

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	match String(o.action):
		"pass":F.close(sim)
		X_CONFIRM:
			if f.step!=X_DISCARD:return
			var ids:=_xiongjin_cards(sim,a,int(f.x_owner)==a)
			F.close(sim);_discard_xiongjin(sim,a,ids)
		"b11_x_draw":
			F.close(sim);sim._players[a][f.quota]=sim._round
			if not sim._hero_turn.has("b11_x_dues"):sim._hero_turn.b11_x_dues=[]
			sim._hero_turn.b11_x_dues.append({"turn":sim._turn,"owner":a,"target":t})
			sim._emit("skill",{"actor":a,"target":t,"skill":XIONG,"native_sound_time":1 if t==a else 2})
			sim._draw(t,clampi(int(sim._players[a].max_hp)-int(sim._players[a].hp),1,3),[],XIONG)
		"b11_bao_sha","b11_bao_juedou":
			f.form=String(o.action).trim_prefix("b11_bao_")
			f.step="joint" if sim._native_107_skill_cast_rules() else "card"
		"b11_bao_card":f.cost=int(o.card);f.step="target"
		"b11_bao_target":_declare(sim,f,int(o.target))
		MaterialEdit.COMMIT:
			if f.step==X_DISCARD:
				# The spec requires every candidate. Use the same card order as
				# the fallback path regardless of how the local draft was ordered.
				var ids:=_xiongjin_cards(sim,a,int(f.x_owner)==a)
				F.close(sim);_discard_xiongjin(sim,a,ids)
				return
			if f.step!="joint":return
			# The shared submit path checked both parts in one receipt.
			f.cost=int(o.materials[0]);_declare(sim,f,int(o.target))

static func project(sim,a:int,state:Dictionary)->void:
	if sim._players[a].has("b11_zhen"):state.zhenbian=sim._players[a].b11_zhen.duplicate()
