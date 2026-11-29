extends RefCounted
## PC 4.6.1.0: 忠鉴/才识、问卦/伏诛、守玺/惠民。所有暗手牌选择均在持有者自己的决策窗口内。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Gift := preload("res://rules/pc_native_batch04_gifts.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const FRAME := "b5_yj_household"
const ASK := "pc_native_yj5_household_choice"
const PLAY := "pc_native_yj5_household_play"
const ZHONG := "yj5_zhongjian"
const CAI := "yj5_caishi"
const WEN := "yj5_wengua"
const FU := "yj5_fuzhu"
const SHOU := "yj5_shouxi"
const HUI := "yj5_huimin"

static func _live(sim, a: int) -> bool:
	return a >= 0 and sim._present(a)

static func _zhong_peers(sim, a: int) -> Array:
	return L.seats(sim,a,false).filter(func(t: int) -> bool: return sim._players[t].hand.size() > int(sim._players[t].hp))

static func _zhong_count(sim, a: int) -> int:
	var p: Dictionary = sim._players[a]
	return int(p.get("b5_zhong_count",0)) if p.get("b5_zhong_phase",-1) == F.epoch(sim) else 0

static func _wen_owners(sim, a: int) -> Array:
	return L.seats(sim,a).filter(func(t: int) -> bool: return sim._has_skill(t,WEN))

static func append_play(sim, a: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[a]
	if sim._has_skill(a,ZHONG) and not p.hand.is_empty() and not _zhong_peers(sim,a).is_empty():
		if _zhong_count(sim,a) < (2 if p.get("b5_zhong_twice",-1)==sim._turn else 1):
			opts.append(F.root(sim,PLAY,ZHONG,"忠鉴：展示手牌，与其他角色比较"))
	if p.get("b5_wen_phase",-1)!=F.epoch(sim) and not _wen_owners(sim,a).is_empty() and not Gift.transferable(sim,a).is_empty():
		opts.append(F.root(sim,PLAY,WEN,"问卦：交给徐氏一张牌"))

static func draw_open(sim, a: int) -> bool:
	if not sim._has_skill(a,CAI) or sim._hero_turn.get("b5_cai_phase",-1)==F.epoch(sim):return false
	sim._hero_turn.b5_cai_phase=F.epoch(sim)
	F.start(sim,FRAME,a,CAI,"cai")
	return true

static func barred(sim, a: int, t: int) -> bool:
	if a<0 or t<0 or a!=sim._active:return false
	var p: Dictionary = sim._players[a]
	if p.get("b5_cai_turn",-1)!=sim._turn:return false
	return (p.b5_cai_self and a!=t) or (not p.b5_cai_self and a==t)

static func hand_delta(sim, a: int) -> int:
	return int(sim._players[a].get("b5_cai_limit",0))

static func _fu_cards(sim, a: int, t: int) -> Array:
	if not _live(sim,a) or not _live(sim,t) or sim._native_sha_forbidden(a) or not sim._sha_in_range(a,t,sim._equipment(a,"weapon"),false,false,true):return []
	return sim._deck.filter(func(id: int) -> bool:
		return sim._cards[id].type=="sha" and sim._native_target_allowed(a,t,"sha",not F.C.is_red(Wu.suit(sim,a,id))))

static func _hui_peers(sim, a: int) -> Array:
	return L.seats(sim,a).filter(func(t: int) -> bool:return sim._players[t].hand.size()<int(sim._players[t].hp))

static func end_phase(sim, t: int) -> bool:
	for a: int in L.seats(sim,t):
		for key: String in [FU,HUI]:
			if not sim._has_skill(a,key):continue
			var mark:=key+"_end_"+str(a)
			if sim._hero_turn.get(mark,-1)==F.epoch(sim):continue
			sim._hero_turn[mark]=F.epoch(sim)
			if key==HUI:
				var peers:=_hui_peers(sim,a)
				if t!=a or peers.is_empty():continue
				F.start(sim,FRAME,a,key,"hui_offer",{"peers":peers})
			else:
				if t==a or sim._trait_sex(t)==1 or sim._deck.size()>10*int(sim._players[a].hp):continue
				F.start(sim,FRAME,a,key,"fu_offer",{"target":t,"left":int(sim._seat_count)})
			return true
	return false

static func _names(sim, a: int) -> Array:
	var used: Array=sim._players[a].get("b5_shou_names",[])
	return Recon._pool(sim).filter(func(key: String) -> bool:return key not in used)

static func specified(sim, card: Dictionary, a: int, index: int) -> bool:
	var seen: Array=card.get("b5_shou_asked",[])
	if not _live(sim,a) or not sim._has_skill(a,SHOU) or index in seen or _names(sim,a).is_empty():return false
	seen.append(index)
	card.b5_shou_asked=seen
	F.start(sim,FRAME,a,SHOU,"name",{"caster":int(card.source),"ref":int(card.id),"index":index})
	return true

static func parent_card(sim, ref: int) -> Dictionary:
	for frame: Dictionary in sim._frames:
		if int(frame.id)==ref:return frame
	return {}

static func _nullify(sim, f: Dictionary) -> void:
	var parent:=parent_card(sim,int(f.ref))
	if not parent.is_empty():
		var cancelled: Array=parent.get("b5_null_hits",[])
		if f.index not in cancelled:cancelled.append(int(f.index))
		parent.b5_null_hits=cancelled
	F.close(sim)

static func _show(sim, a: int, ids: Array, skill: String) -> void:
	var faces: Array=[]
	for id: int in ids:faces.append(sim._public_card(id))
	sim._emit("skill_reveal",{"actor":a,"skill":skill,"shown_cards":faces,"amount":faces.size()})

static func _zone(sim, f: Dictionary, a: int, t: int, act: String, discard: bool) -> Array[Dictionary]:
	var opts: Array[Dictionary]=[]
	for z: Dictionary in sim._zone_choices(t,false,a if discard else -2):
		var o:=F.choice(sim,f,act,"一张暗手牌" if z.action=="hidden" else F.C.card_name(z.effective),int(z.card),t)
		o.zone=z.action
		opts.append(o)
	return opts

static func _flip(values: Array, id: int) -> void:
	if values.has(id):values.erase(id)
	else:values.append(id)

static func _commit_zhong(sim, f: Dictionary, a: int, t: int) -> void:
	var id:=int(f.price)
	var p: Dictionary=sim._players[a]
	var n:=_zhong_count(sim,a)
	p.b5_zhong_phase=F.epoch(sim)
	p.b5_zhong_count=n+1
	var pool: Array=sim._players[t].hand.duplicate()
	sim._rng.shuffle(pool)
	var shown:=pool.slice(0,mini(pool.size(),pool.size()-int(sim._players[t].hp)))
	var same_color:=false
	var same_rank:=false
	for other: int in shown:
		if F.C.is_red(Wu.suit(sim,a,id))==F.C.is_red(Wu.suit(sim,t,other)):same_color=true
		if int(sim._cards[id].rank)==int(sim._cards[other].rank):same_rank=true
	sim._emit("skill",{"actor":a,"target":t,"skill":ZHONG})
	_show(sim,a,[id],ZHONG)
	_show(sim,t,shown,ZHONG)
	if same_rank:p.b5_zhong_twice=sim._turn
	if not same_rank and not same_color:p.b5_cai_limit=int(p.get("b5_cai_limit",0))-1
	f.target=t
	if same_color:f.step="zhong_reward"
	else:F.close(sim)

static func _wen_place(sim, f: Dictionary, bottom: bool) -> void:
	var a:=int(f.source)
	var t:=int(f.target)
	var id:=int(f.price)
	F.close(sim)
	if not _live(sim,t) or id not in Gift.transferable(sim,t):return
	var lion:bool=sim._take(t,id,id not in sim._players[t].hand)
	if id in sim._removed:return
	if bottom:sim._deck.append(id)
	else:sim._deck.push_front(id)
	sim._emit("deck_place",{"actor":t,"skill":WEN,"end":"bottom" if bottom else "top","amount":1})
	if lion:sim._heal(t,t,"baiyin")
	for seat: int in ([t] if t==a else [t,a]):
		if _live(sim,seat):sim._draw(seat,1,[],WEN,0 if bottom else 1)

static func _fu_step(sim, f: Dictionary) -> void:
	var a:=int(f.source)
	var t:=int(f.target)
	var cards:=_fu_cards(sim,a,t)
	if f.get("washed",false) or int(f.left)<=0 or cards.is_empty() or sim._deck.size()>10*int(sim._players[a].hp):
		F.close(sim)
		sim._rng.shuffle(sim._deck)
		sim._emit("shuffle",{"actor":a,"skill":FU})
		return
	var id:=int(cards[0])
	f.left-=1
	sim._deck.erase(id)
	sim._ordering.append(id)
	Gear.begin_sha(sim,a,t,[id],"",false,[t],true,0,sim._natural_sha(id,"sha",""),-1,{"b5_fuzhu_source":a})

static func step(sim, f: Dictionary) -> void:
	var a:=int(f.source)
	var owner:=a
	var opts: Array[Dictionary]=[]
	var optional:=false
	var hint: String=F.C.card_name(String(f.effect))
	match String(f.step):
		"zhong_show","wen_card":
			optional=true
			for id: int in (sim._players[a].hand if f.step=="zhong_show" else Gift.transferable(sim,a)):
				opts.append(F.card_option(sim,f,"b5_h_price",id))
			hint="选择自己的一张手牌" if f.step=="zhong_show" else "选择要交付或置入牌堆的牌"
		"zhong_peer","wen_peer":
			optional=true
			for t: int in (_zhong_peers(sim,a) if f.step=="zhong_peer" else _wen_owners(sim,a)):
				opts.append(F.peer_option(sim,f,"b5_h_peer",t))
			hint="选择忠鉴的角色" if f.step=="zhong_peer" else "选择一名拥有问卦的角色"
		"zhong_reward":
			opts.append(F.choice(sim,f,"b5_zhong_draw","摸一张牌"))
			opts.append_array(_zone(sim,f,a,int(f.target),"b5_zhong_drop",true))
			hint="忠鉴：摸一张牌或弃置其一张牌"
		"cai":
			optional=true
			opts.append(F.choice(sim,f,"b5_cai_limit","手牌上限+1，本回合只能对自己使用牌"))
			if sim._can_recover(a):opts.append(F.choice(sim,f,"b5_cai_heal","回复1点体力，本回合不能对自己使用牌"))
			hint="才识：选择一项或跳过"
		"wen_end":
			owner=int(f.target)
			if not _live(sim,owner) or int(f.price) not in Gift.transferable(sim,owner):
				F.close(sim)
				return
			optional=owner!=a
			opts.append(F.choice(sim,f,"b5_wen_top","置于牌堆顶，从牌堆底摸牌"))
			opts.append(F.choice(sim,f,"b5_wen_bottom","置于牌堆底，从牌堆顶摸牌"))
			hint="问卦：选择牌堆的一端"
		"fu_offer","hui_offer":
			optional=true
			opts.append(F.choice(sim,f,"b5_h_start","发动伏诛" if f.step=="fu_offer" else "发动惠民"))
			hint="伏诛：依次使用牌堆中的杀" if f.step=="fu_offer" else "惠民：摸牌并分配等量手牌"
		"fu_resolve":
			_fu_step(sim,f)
			return
		"name":
			optional=true
			for key: String in _names(sim,a):
				var op: Dictionary=sim._opt("b5_shou_name",-1,-1,key,SHOU)
				op.label=F.C.card_name(key)
				opts.append(op)
			hint="守玺：声明本局尚未声明的一种非装备牌名"
		"payment":
			owner=int(f.caster)
			if _live(sim,owner):
				for id: int in F.payables(sim,owner):
					if id in sim._players[owner].hand and sim._cards[id].type==f.declared:opts.append(F.card_option(sim,f,"b5_shou_pay",id))
			if opts.is_empty():
				_nullify(sim,f)
				return
			optional=true
			hint="守玺：弃置所声明的牌，或令此目标的杀无效"
		"take":
			owner=int(f.caster)
			opts=_zone(sim,f,owner,a,"b5_shou_take",false)
			hint="守玺：获得其一张牌"
		"hui_show":
			for id: int in sim._players[a].hand:
				if id not in f.selected and f.selected.size()>=f.amount:continue
				var o:=F.card_option(sim,f,"b5_hui_toggle",id)
				o.selected=id in f.selected
				opts.append(o)
			if f.selected.size()==f.amount:opts.append(F.choice(sim,f,"b5_hui_publish","展示所选的手牌"))
			hint="惠民：选择并展示等量的手牌"
		"hui_first":
			for t: int in f.peers:
				if _live(sim,t):opts.append(F.peer_option(sim,f,"b5_hui_first",t))
			hint="惠民：选择第一名领取者"
		"hui_take":
			while not f.queue.is_empty() and not _live(sim,int(f.queue[0])):f.queue.pop_front()
			if f.queue.is_empty() or f.selected.is_empty() or not _live(sim,a):
				F.close(sim)
				return
			owner=int(f.queue[0])
			for id: int in f.selected:
				if id in sim._players[a].hand:opts.append(F.card_option(sim,f,"b5_hui_take",id))
			hint="惠民：从展示的牌中获得一张"
	F.ask(sim,f,owner,opts,optional,ASK,hint)

static func apply(sim, owner: int, op: Dictionary, f: Dictionary) -> void:
	var a:=int(f.source)
	var t:=int(op.target)
	var id:=int(op.card)
	match String(op.action):
		"pass":
			if f.step=="payment":_nullify(sim,f)
			else:F.close(sim)
		"b5_h_price":
			f.price=id
			f.step="zhong_peer" if f.effect==ZHONG else "wen_peer"
		"b5_h_peer":
			if f.effect==ZHONG:
				_commit_zhong(sim,f,a,t)
				return
			f.target=t
			sim._players[a].b5_wen_phase=F.epoch(sim)
			sim._emit("skill",{"actor":t,"target":a,"skill":WEN})
			f.step="wen_end"
			if t!=a and Gift.send(sim,a,t,[int(f.price)],WEN)!=1:f.step="wen_missing"
		"b5_zhong_draw":
			F.close(sim)
			sim._draw(a,1,[],ZHONG)
		"b5_zhong_drop":
			F.close(sim)
			sim._remove_zone_card(t,{"action":op.zone,"card":id},ZHONG,a)
		"b5_cai_limit","b5_cai_heal":
			var gain: bool=op.action=="b5_cai_limit"
			var p: Dictionary=sim._players[a]
			p.b5_cai_turn=sim._turn
			p.b5_cai_self=gain
			F.close(sim)
			L.skill(sim,a,CAI)
			if gain:p.b5_cai_limit=int(p.get("b5_cai_limit",0))+1
			else:sim._heal(a,a,CAI)
		"b5_wen_top","b5_wen_bottom":_wen_place(sim,f,op.action=="b5_wen_bottom")
		"b5_h_start":
			L.skill(sim,a,String(f.effect))
			if f.effect==FU:f.step="fu_resolve"
			else:
				f.step="hui_show"
				f.selected=[]
				sim._draw(a,f.peers.size(),[],HUI)
				f.amount=mini(f.peers.size(),sim._players[a].hand.size())
				if int(f.amount)==0:f.step="hui_empty"
		"b5_shou_name":
			f.declared=String(op.effective)
			var used: Array=sim._players[a].get("b5_shou_names",[])
			used.append(f.declared)
			sim._players[a].b5_shou_names=used
			sim._emit("skill",{"actor":a,"target":f.caster,"skill":SHOU,"declared":f.declared})
			f.step="payment"
		"b5_shou_pay":
			f.step="take"
			sim._discard_held(owner,id,SHOU)
		"b5_shou_take":
			F.close(sim)
			sim._snatch_card(owner,a,{"action":op.zone,"card":id},SHOU)
		"b5_hui_toggle":_flip(f.selected,id)
		"b5_hui_publish":
			_show(sim,a,f.selected,HUI)
			f.step="hui_first"
		"b5_hui_first":
			f.queue=L.seats(sim,t).filter(func(seat: int) -> bool:return seat in f.peers)
			f.step="hui_take"
		"b5_hui_take":
			f.selected.erase(id)
			f.queue.pop_front()
			if owner!=a and id in sim._players[a].hand:Gift.send(sim,a,owner,[id],HUI)
