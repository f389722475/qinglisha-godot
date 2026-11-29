extends RefCounted
## 4.6.1.0: 雄争/乱年、奉迎/征辟、政略/会猎/平戎。用轮号、回合号、出牌阶段序号分别记账。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Cap := preload("res://rules/pc_native_divine_awakening_rules.gd")
const Grant := preload("res://rules/pc_native_turn_rules.gd")
const HP := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b4_round_campaign"
const ASK := "pc_native_sp4_round_campaign_ask"
const PLAY := "pc_native_sp4_round_campaign_play"
const XIONG := "sp4_xiongzheng"
const LUAN := "sp4_luannian"
const FENG := "sp4_fengying"
const BI := "sp4_zhengpi"
const TargetDraft := preload("res://content/pc_target_draft.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const BI_FLAGS := SkillZone.HAND | SkillZone.EQUIP | SkillZone.JUDGE
const BI_MAX := 3
const LUE := "jsrg_zhenglue"
const LIE := "jsrg_huilie"
const RONG := "jsrg_pingrong"

static func live(sim,a:int)->bool:
	return a>=0 and a<sim._seat_count and sim._present(a)

static func has(sim,a:int,key:String)->bool:
	return live(sim,a) and sim._has_skill(a,key)

static func _once(p:Dictionary,k:String,n:int)->bool:
	if p.get(k,-1)==n:return false
	p[k]=n
	return true

static func _marked(sim,t:int)->bool:
	return live(sim,t) and sim._players[t].get("b4_hunt",false)

static func hunt_range(sim,a:int,t:int)->bool:
	return _marked(sim,t) and has(sim,a,LUE)

static func first_hunt(sim,a:int,t:int)->bool:
	return a==sim._active and sim._phase=="play" and hunt_range(sim,a,t) and sim._players[a].get("b4_hunt_first",-1)!=F.epoch(sim)

static func observe(sim,kind:String,e:Dictionary)->void:
	var a:=int(e.get("actor",-1))
	if a<0 or not F.is_use(kind,e) or a!=sim._active or sim._phase!="play":return
	# Track the first use even if the skill was only acquired mid-phase.
	sim._players[a].b4_hunt_first=F.epoch(sim)

static func committed(sim,f:Dictionary,n:int)->void:
	var a:=int(f.source)
	var t:=int(f.target)
	if n<=0 or a<0:return
	sim._players[a].b4_caused_turn=sim._turn
	for p:Dictionary in sim._players:
		if int(p.get("b4_contest_round",-1))!=sim._round or int(p.get("b4_contest",-1))!=t:continue
		if a not in p.b4_attackers:p.b4_attackers.append(a)

static func after_damage(sim,f:Dictionary)->bool:
	if f.get("b4_hunt_offered",false):return false
	f.b4_hunt_offered=true
	var a:=int(f.source)
	# A dying target may already have left play, but the committed damage was to a marked seat.
	if not has(sim,a,LUE) or not sim._players[int(f.target)].get("b4_hunt",false):return false
	if sim._players[a].get("b4_hunt_gain",-1)==sim._turn:return false
	var ids:Array=sim._pending_damage_materials(f)
	if ids.is_empty():return false
	F.start(sim,FRAME,a,LUE,"recover",{"ids":ids})
	return true

static func round_open(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		var p:Dictionary=sim._players[a]
		if has(sim,a,XIONG) and _once(p,"b4_xiong_open",sim._round):
			if L.seats(sim,a).any(func(t:int)->bool:return t not in p.get("b4_contest_used",[])):
				F.start(sim,FRAME,a,XIONG,"mark")
				return true
	return false

static func _sha(sim,a:int,t:int)->bool:
	return live(sim,t) and t!=a and not sim._native_blocked_target(t,"sha") and sim._native_target_allowed(a,t,"sha") and not sim._native_sha_forbidden(a) and not sim._native_no_more_uses(a)

static func _round_peers(sim,a:int,help:bool)->Array:
	var hit:Array=sim._players[a].get("b4_attackers",[])
	return L.seats(sim,a).filter(func(t:int)->bool:return (t in hit) if help else (t not in hit and _sha(sim,a,t)))

static func round_end(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		var p:Dictionary=sim._players[a]
		if has(sim,a,XIONG) and int(p.get("b4_contest_round",-1))==sim._round and _once(p,"b4_xiong_end",sim._round):
			F.start(sim,FRAME,a,XIONG,"branch")
			return true
	return false

static func _zones(sim,a:int,t:int)->Array:
	return sim._zone_choices(t,true,-2).filter(func(z:Dictionary)->bool:return z.action in ["hidden","remove_judgment"] or G.AE.payable(sim,t,int(z.card)))

static func _bi_peers(sim,a:int)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:return not _zones(sim,a,t).is_empty())

static func prepare(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if has(sim,a,LIE) and not p.get("b4_hui_awake",false) and Cap.condition(sim,a,LIE,L.seats(sim,a).filter(func(t:int)->bool:return _marked(sim,t)).size()>2):
		p.b4_hui_awake=true
		L.skill(sim,a,LIE)
		Cap.max_hp(sim,a,-1,LIE)
		if live(sim,a):
			Grant.add_skill(sim,a,RONG,LIE)
			Grant.add_skill(sim,a,"shen_feiying",LIE)
		return true
	if has(sim,a,BI) and _once(p,"b4_bi_prepare",sim._turn) and not _bi_peers(sim,a).is_empty():
		F.start(sim,FRAME,a,BI,"bi_peers",{"picked":[],"limit":1+p.get("b4_bi_three",[]).size()})
		return true
	return false

static func end_phase(sim,t:int)->bool:
	if live(sim,t) and int(sim._players[t].get("b4_ping_debt",-1))==sim._turn:
		sim._players[t].erase("b4_ping_debt")
		if sim._players[t].get("b4_caused_turn",-1)!=sim._turn:
			HP.lose_hp(sim,t,1,RONG)
			return true
	for a:int in L.seats(sim,t):
		var p:Dictionary=sim._players[a]
		if has(sim,a,RONG) and int(p.get("b4_ping_round",-1))!=sim._round and _once(p,"b4_ping_offer",sim._turn):
			if L.seats(sim,a).any(func(s:int)->bool:return _marked(sim,s)):
				F.start(sim,FRAME,a,RONG,"unmark")
				return true
	return false

static func turn_end(sim)->bool:
	if sim._active!=sim._lord:return false
	for a:int in L.seats(sim,sim._active):
		if has(sim,a,LUE) and _once(sim._players[a],"b4_hunt_tail",sim._turn):
			F.start(sim,FRAME,a,LUE,"drawmark",{"limit":1 if sim._players[sim._lord].get("b4_caused_turn",-1)==sim._turn else 2,"count":0})
			return true
	return false

static func _extra(sim,a:int,key:String)->void:
	var q:Array=sim._v5_state.get("b4_campaign_extra",[])
	q.append({"seat":a,"skill":key})
	sim._v5_state.b4_campaign_extra=q

static func take_extra(sim,origin:int)->Dictionary:
	var existing:=int(sim._hero_turn.get("v4_extra_to",-1))
	if live(sim,existing):return {}
	var q:Array=sim._v5_state.get("b4_campaign_extra",[])
	while not q.is_empty():
		var due:Dictionary=q.pop_front()
		var a:=int(due.seat)
		if not live(sim,a):continue
		if sim._hero_extra_origin<0:sim._hero_extra_origin=origin
		sim._emit("extra_turn_selected",{"actor":a,"skill":due.skill})
		return {"next":a,"extra":true}
	return {}

static func _xiong_target(sim,lord:int)->int:
	var p:Dictionary=sim._players[lord]
	return int(p.get("b4_contest",-1)) if p.get("b4_contest_round",-1)==sim._round else -1

static func _luan_cost(sim)->int:
	return 1+(int(sim._v5_state.get("b4_luan_uses",0)) if sim._v5_state.get("b4_luan_round",-1)==sim._round else 0)

static func _pay(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return G.AE.payable(sim,a,id))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if has(sim,a,FENG) and not sim._players[a].get("b4_feng_spent",false):
		opts.append(F.root(sim,PLAY,FENG,"奉迎：指定一名角色接受无中生有"))
	if sim._effective_faction(a)!="群" or sim._players[a].get("b4_luan_phase",-1)==F.epoch(sim) or _pay(sim,a).size()<_luan_cost(sim):return
	var offered:Array=[]
	for lord:int in sim._native_lord_seats(LUAN):
		var t:=_xiong_target(sim,lord)
		if a==lord or not live(sim,t) or t in offered:continue
		offered.append(t)
		var o:=F.root(sim,PLAY,LUAN,"乱年：弃"+str(_luan_cost(sim))+"张牌，对雄争角色造成伤害")
		o.target=t;o.id+=":"+str(t)
		if sim._native_batch05():o.native_skill_owner=lord
		opts.append(o)

static func open(sim,a:int,o:Dictionary)->void:
	if o.skill==FENG:F.start(sim,FRAME,a,FENG,"beneficiary")
	else:
		var fields:={"peer":int(o.target),"limit":_luan_cost(sim),"picked":[]}
		if o.has("native_skill_owner"):fields.native_skill_owner=int(o.native_skill_owner)
		F.start(sim,FRAME,a,LUAN,"payment",fields)

static func _wu_cards(sim,source:int,t:int)->Array:
	if not live(sim,source) or not live(sim,t) or sim._native_no_more_uses(source):return []
	return G.transferable(sim,source,true).filter(func(id:int)->bool:
		return sim._native_material_allowed(source,id) and sim._native_play_allowed(source,sim._opt("use",id,t,"wuzhong",FENG)))

static func _batch_select(sim,f:Dictionary,opts:Array[Dictionary],peers:Array)->void:
	for t:int in peers:
		var selected:bool=t in f.picked
		if not selected and f.picked.size()>=int(f.limit):continue
		var o:=F.peer_option(sim,f,"sp4_campaign_peer",t)
		o.selected=selected
		opts.append(o)
	if not f.picked.is_empty():opts.append(F.choice(sim,f,"sp4_campaign_go","确定所选角色"))

static func _bi_context(f: Dictionary, d: Dictionary, stage: String) -> bool:
	return f.get("kind") == FRAME and f.get("effect") == BI and f.get("step") == stage \
		and d.get("kind") == ASK and d.get("effect") == BI and d.get("stage") == stage \
		and int(d.source) == int(f.source)


static func bi_target_draft(f: Dictionary, d: Dictionary) -> Dictionary:
	if not _bi_context(f, d, "bi_peers") or d.actor != f.source or not f.picked.is_empty():
		return {}
	var spec := TargetDraft.from_options(d, "sp4_campaign_peer", int(f.limit),
			"你可发动征辟，获得至多%d名其他角色的牌然后交给他牌" % int(f.limit))
	if not spec.is_empty():
		spec.zhengpi = true
	return spec


static func _bi_capacity(sim, actor: int, target: int) -> int:
	var count := 0
	for option: Dictionary in _zones(sim, actor, target):
		count += sim._players[target].hand.size() if option.action == "hidden" else 1
	return count


static func _bi_name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func bi_number(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if not _bi_context(f, d, "bi_number") or d.actor != f.peer:
		return {}
	var offers: Array[String] = ["", "", ""]
	for option: Dictionary in d.options:
		var count := int(option.get("quantity", -1))
		if option.action != "sp4_campaign_number" or count < 1 or count > BI_MAX or offers[count - 1] != "":
			return {}
		offers[count - 1] = option.id
	return {"offers": offers, "cancel": "", "quantity_name": "张牌", "zhengpi": true,
		"hint": "%s发动了征辟，你需选择令他获得至多%d张牌" % [_bi_name(sim, int(f.source)), BI_MAX]}


## Derive the neutral zone view and its authority from the same live offer.
## The historical decision had d.target == -1 and a flat wrapper with zone
## text; its command tokens stay unchanged in old replay versions.
static func _bi_raw_request(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if not _bi_context(f, d, "bi_take") or d.actor != f.source or int(f.moved) != 0:
		return {}
	var actor := int(d.actor)
	var target := int(f.peer)
	if actor == target or not live(sim, actor) or not live(sim, target):
		return {}
	var raw: Array = _zones(sim, actor, target)
	if raw.is_empty() or raw.size() != d.options.size():
		return {}
	for i: int in raw.size():
		var old: Dictionary = d.options[i]
		var card: Dictionary = raw[i]
		if old.action != "sp4_campaign_take" or old.target != target or old.zone != card.action or old.card != card.card:
			return {}
	var request := d.duplicate()
	request.target = target
	request.options = raw
	return request


static func bi_take_spec(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	var request := _bi_raw_request(sim, f, d)
	if request.is_empty():
		return {}
	return SkillZone.exact_group(request, sim._players[int(request.target)].hand.size(), 1627, BI_FLAGS, int(f.need))


static func bi_take_view(sim, f: Dictionary, d: Dictionary, players: Array) -> Dictionary:
	var request := _bi_raw_request(sim, f, d)
	if request.is_empty():
		return {}
	var spec := SkillZone.exact_group(request, int(players[int(request.target)].hand_count), 1627, BI_FLAGS, int(f.need))
	if spec.is_empty():
		return {}
	var zone := SkillZone.project(request, players, spec)
	if not zone.is_empty():
		zone.clock = true
		zone.title_asset = "original_pc/skill_zone_titles/game_skill_tittle_1627.png"
		zone.tip = "%s选择令你获得其%d张牌" % [_bi_name(sim, int(f.peer)), int(f.need)]
		zone.equip_order = [0, 1, 3, 2, 4]
	return zone


static func bi_give_spec(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if not _bi_context(f, d, "bi_give") or d.actor != f.source or not f.picked.is_empty() or not live(sim, int(f.peer)):
		return {}
	var cards := MaterialEdit.cards(d, "sp4_campaign_card")
	var count := mini(int(f.moved), cards.size())
	if count < 1:
		return {}
	var spec := MaterialEdit.make(cards, count, count)
	spec.can_cancel = false
	spec.hint = "你需交给%s%d张牌" % [_bi_name(sim, int(f.peer)), count]
	return spec


static func _bi_select(sim, f: Dictionary, actor: int, chosen: Array) -> void:
	f.queue = L.seats(sim, actor).filter(func(seat: int) -> bool: return seat in chosen)
	f.step = "bi_next"
	L.skill(sim, actor, BI)


static func _bi_take_batch(sim, f: Dictionary, actor: int, cards: Array) -> void:
	var peer := int(f.peer)
	# After validating every selection just once, group movement hooks so no
	# intermediate network/local request leaks the result of an anonymous back.
	f.step = "bi_give"
	f.picked = []
	sim._native_move_begin()
	for card: Dictionary in cards:
		if sim._snatch_card(actor, peer, card, BI) >= 0:
			f.moved += 1
	sim._native_move_end()


static func _reset_bi(f:Dictionary)->void:
	f.step="bi_next"
	f.erase("peer")
	f.erase("moved")

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not live(sim,a):F.close(sim);return
	var who:=a
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"mark":
			for t:int in L.seats(sim,a):
				if t not in sim._players[a].get("b4_contest_used",[]):opts.append(F.peer_option(sim,f,"sp4_campaign_mark",t))
			optional=true;hint="雄争：本轮争夺哪名角色？每名角色限一次"
		"branch":
			for help:bool in [false,true]:
				if _round_peers(sim,a,help).is_empty():continue
				var o:=F.choice(sim,f,"sp4_campaign_side","令造成过伤害者摸二" if help else "对未造成伤害的其他角色逐一出杀")
				o.help=help;o.id+=":"+str(int(help));opts.append(o)
			optional=true;hint="雄争：选择本轮的结算方式"
		"horde","bi_peers":
			var b:bool=f.step=="bi_peers"
			_batch_select(sim,f,opts,_bi_peers(sim,a) if b else _round_peers(sim,a,bool(f.help)))
			optional=true;hint="选择征辟的角色" if b else "选择雄争的结算角色"
		"horde_resolve":
			if f.queue.is_empty():F.close(sim);return
			var t:=int(f.queue.pop_front())
			if not live(sim,t):return
			if f.help:sim._draw(t,2,[],XIONG)
			elif _sha(sim,a,t):Gear.begin_sha(sim,a,t,[],XIONG,false,[],false,0,"",-1,{"sp4_virtual_sha":true})
			return
		"payment","bi_give":
			var pool:Array=_pay(sim,a) if f.step=="payment" else G.transferable(sim,a)
			var need:=int(f.limit) if f.step=="payment" else mini(int(f.moved),pool.size())
			if f.step=="bi_give" and (need<1 or not live(sim,int(f.peer))):_reset_bi(f);return
			for id:int in pool:
				if id not in f.picked:opts.append(F.card_option(sim,f,"sp4_campaign_card",id))
			optional=f.step=="payment";hint="乱年：选择足额弃牌" if optional else "征辟：交还与实际获得数等量的牌"
		"beneficiary":
			for t:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"sp4_campaign_benefit",t))
			optional=true;hint="奉迎：选择受益角色"
		"feng_next":
			var t:=int(f.peer)
			if not live(sim,t):F.close(sim);return
			if f.queue.is_empty():
				F.close(sim)
				if not L.seats(sim,t).any(func(s:int)->bool:return int(sim._players[s].max_hp)>int(sim._players[t].max_hp)):_extra(sim,a,FENG)
				return
			who=int(f.queue.pop_front())
			for id:int in _wu_cards(sim,who,t):opts.append(F.card_option(sim,f,"sp4_campaign_wu",id))
			if opts.is_empty():return
			hint="奉迎：将一张手牌当无中生有对指定角色使用"
		"bi_next":
			if f.queue.is_empty():F.close(sim);return
			var t:=int(f.queue.pop_front())
			if not live(sim,t) or _zones(sim,a,t).is_empty():return
			f.peer=t;f.step="bi_number";return
		"bi_number":
			who=int(f.peer)
			var maximum := BI_MAX
			if sim._native_088_skill_cast_rules():
				maximum = mini(BI_MAX, _bi_capacity(sim, a, who)) if live(sim, who) else 0
				if maximum < 1:
					_reset_bi(f)
					return
			for n:int in range(1,maximum+1):
				var o:=F.choice(sim,f,"sp4_campaign_number",str(n)+" 张")
				o.quantity=n;o.id+=":"+str(n);opts.append(o)
			hint="征辟：由你决定对方可获得几张牌"
		"bi_take":
			var t:=int(f.peer)
			var zones:Array=_zones(sim,a,t) if live(sim,t) else []
			if int(f.moved)>=int(f.need) or zones.is_empty():
				f.step="bi_give";f.picked=[];return
			for z:Dictionary in zones:
				var o:=F.choice(sim,f,"sp4_campaign_take","随机手牌" if z.action=="hidden" else ("判定区" if z.action=="remove_judgment" else String(z.effective)),int(z.card),t)
				o.zone=z.action;opts.append(o)
			hint="征辟：选择区域（手牌背面不可辨认）"
		"drawmark","recover":
			opts.append(F.choice(sim,f,"sp4_campaign_accept","发动政略"))
			optional=true;hint="政略：摸一张牌，再分配猎标记" if f.step=="drawmark" else "政略：获得造成此伤害的实体牌"
		"mark_hunt","unmark":
			for t:int in L.seats(sim,a):
				if _marked(sim,t)==(f.step=="unmark"):opts.append(F.peer_option(sim,f,"sp4_campaign_hunt",t))
			optional=f.step=="unmark" or int(f.get("limit",1))==2
			hint="平戎：移去一枚猎，取得额外回合" if f.step=="unmark" else "政略：放置猎标记"
	F.ask(sim,f,who,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var owner:=int(f.source)
	var p:Dictionary=sim._players[owner]
	var t:=int(o.target)
	var id:=int(o.card)
	match String(o.action):
		"pass", TargetDraft.CANCEL: F.close(sim)
		TargetDraft.COMMIT: _bi_select(sim, f, a, o.targets)
		"pc_zone_group": _bi_take_batch(sim, f, a, o.zone_choices)
		MaterialEdit.COMMIT:
			var peer := int(f.peer)
			_reset_bi(f)
			G.send(sim, a, peer, o.materials, BI)
		"sp4_campaign_mark":
			var used:Array=p.get("b4_contest_used",[])
			used.append(t);p.b4_contest_used=used;p.b4_contest=t;p.b4_contest_round=sim._round;p.b4_attackers=[]
			F.close(sim);L.skill(sim,a,XIONG);sim._emit("skill_mark",{"actor":a,"target":t,"skill":XIONG,"round":sim._round})
		"sp4_campaign_side":
			f.help=bool(o.help);f.step="horde";f.picked=[];f.limit=sim._seat_count
		"sp4_campaign_peer":
			if t in f.picked:f.picked.erase(t)
			else:f.picked.append(t)
		"sp4_campaign_go":
			f.queue=L.seats(sim,a).filter(func(s:int)->bool:return s in f.picked)
			f.step="bi_next" if f.step=="bi_peers" else "horde_resolve"
			L.skill(sim,a,String(f.effect))
		"sp4_campaign_card":
			f.picked.append(id)
			if f.step=="payment":
				if f.picked.size()<int(f.limit):return
				var ids:Array=f.picked.duplicate()
				var peer:=int(f.peer)
				var holder:=int(f.get("native_skill_owner",-1))
				F.close(sim)
				if not live(sim,peer) or not ids.all(func(c:int)->bool:return c in _pay(sim,a)):return
				sim._players[a].b4_luan_phase=F.epoch(sim);sim._v5_state.b4_luan_uses=_luan_cost(sim);sim._v5_state.b4_luan_round=sim._round
				# The allied payer deals the damage; the lord supplies the printed skill and voice.
				if holder>=0:sim._emit("skill",{"actor":a,"skill":LUAN,"native_skill_owner":holder})
				else:L.skill(sim,a,LUAN)
				for c:int in ids:sim._discard_held(a,c,LUAN)
				F.damage(sim,a,peer,LUAN)
			else:
				if f.picked.size()<mini(int(f.moved),G.transferable(sim,a).size()):return
				var nums:Array=f.picked.duplicate()
				var peer:=int(f.peer)
				_reset_bi(f)
				G.send(sim,a,peer,nums,BI)
		"sp4_campaign_benefit":
			p.b4_feng_spent=true;f.peer=t;f.step="feng_next"
			f.queue=L.seats(sim,t,false).filter(func(s:int)->bool:return sim._native_attack_contains(t,s,sim._distance(t,s)<=sim._attack_reach(t,sim._equipment(t,"weapon"))))
			L.skill(sim,owner,FENG)
		"sp4_campaign_wu":
			sim._native_virtual_trick(a,"wuzhong",[int(f.peer)],[id],FENG,-1,0,owner,{"b73_final_targets":[int(f.peer)]})
		"sp4_campaign_number":
			var n:=int(o.quantity)
			if n==3:
				var first:Array=p.get("b4_bi_three",[])
				if a not in first:first.append(a);p.b4_bi_three=first
			f.need=n;f.moved=0;f.step="bi_take"
		"sp4_campaign_take":
			if sim._snatch_card(owner,t,{"card":id,"action":o.zone},BI)>=0:f.moved+=1
		"sp4_campaign_accept":
			L.skill(sim,a,LUE)
			if f.step=="recover":
				var ids:Array=f.ids;F.close(sim)
				if D.gain(sim,a,ids,LUE)>0:p.b4_hunt_gain=sim._turn
			else:
				f.step="mark_hunt";sim._draw(a,1,[],LUE)
		"sp4_campaign_hunt":
			if f.step=="unmark":
				F.close(sim);p.b4_ping_round=sim._round;sim._players[t].erase("b4_hunt");p.b4_ping_pending=true;L.skill(sim,a,RONG);_extra(sim,a,RONG)
				sim._emit("skill_mark",{"actor":a,"target":t,"skill":RONG,"hunt":false})
			else:
				sim._players[t].b4_hunt=true;f.count+=1
				sim._emit("skill_mark",{"actor":a,"target":t,"skill":LUE,"hunt":true})
				if int(f.count)>=int(f.limit):F.close(sim)

static func project(sim,a:int,s:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if _marked(sim,a):s.hunt_mark=true
	if int(p.get("b4_contest_round",-1))==sim._round:s.xiongzheng_target=int(p.b4_contest)
	if p.get("b4_feng_spent",false):s.fengying_spent=true
	if p.has("b4_bi_three"):s.zhengpi_limit=1+p.b4_bi_three.size()
