extends RefCounted
## Native 1179/1180, 1183/1184, 1220/1221, 1428/1429. Count actual committed moves, not menu previews.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const KU_CAP := 2
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const Classic := preload("res://rules/pc_native_sp4_classics.gd")
const Target := preload("res://rules/pc_native_sp_targets_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const FRAME := "b4_council_records"
const ASK := "pc_native_sp4_council_ask"
const PLAY := "pc_native_sp4_council_play"
const KU := "sp4_kujian"
const RUI := "sp4_ruilian"
const PET := "sp4_yichong"
const BLAME := "sp4_wufei"
const GUI := "sp4_guimou"
const ZHOU := "sp4_zhouxian"
const JI := "sp4_jili"
const SHI := "sp4_shishu"
const SUITS := ["spade","club","heart","diamond"]
const SUIT_LABELS := ["黑桃","梅花","红桃","方片"]
const TYPES := ["基本牌","锦囊牌","装备牌"]

static func live(sim,a:int)->bool:
	return a>=0 and a<sim._seat_count and sim._present(a)

static func has(sim,a:int,k:String)->bool:
	return live(sim,a) and sim._has_skill(a,k)

static func _once(p:Dictionary,k:String,n:int)->bool:
	if p.get(k,-1)==n:return false
	p[k]=n
	return true

static func _queue(sim,job:Dictionary)->void:
	var q:Array=sim._v5_state.get("b4_council_q",[])
	q.append(job);sim._v5_state.b4_council_q=q

static func _pay(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return G.AE.payable(sim,a,id))

static func _note(sim,a:int,metric:int,n:int)->void:
	for p:Dictionary in sim._players:
		if int(p.get("b4_gui_metric",-1))!=metric or int(p.id)==a:continue
		p.b4_gui_counts[str(a)]=int(p.b4_gui_counts.get(str(a),0))+n

static func _measure(sim,a:int,n:int)->void:
	var p:Dictionary=sim._players[a]
	p.b4_gui_metric=n;p.b4_gui_counts={}
	sim._emit("skill_mark",{"actor":a,"skill":GUI,"metric":n})

static func setup(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		var p:Dictionary=sim._players[a]
		if has(sim,a,GUI) and not p.has("b4_gui_init"):
			p.b4_gui_init=true;L.skill(sim,a,GUI);_measure(sim,a,sim._rng.pick(3))
			return true
	return false

static func round_open(sim)->bool:
	for a:int in L.seats(sim,sim._active):
		if has(sim,a,RUI) and _once(sim._players[a],"b4_rui_round",sim._round):
			F.start(sim,FRAME,a,RUI,"rui_peer")
			return true
	return false

static func turn_open(sim,t:int)->bool:
	var p:Dictionary=sim._players[t]
	if _once(p,"b4_pet_enter",sim._turn) and p.has("b4_sparrow"):
		p.erase("b4_sparrow")
		sim._emit("skill_mark",{"actor":t,"skill":PET,"removed":true})
	for a:int in L.seats(sim,t,false):
		var own:Dictionary=sim._players[a]
		if not has(sim,a,JI) or not _once(own,"b4_ji_asked",sim._turn):continue
		if not sim._native_attack_contains(a,t,sim._distance(a,t)<=sim._attack_reach(a,sim._equipment(a,"weapon"))):continue
		if own.get("b4_ji_cycle",-1)!=sim._round:
			own.b4_ji_cycle=sim._round;own.b4_ji_nums=[]
		if own.b4_ji_nums.size()<3:
			F.start(sim,FRAME,a,JI,"guess",{"peer":t})
			return true
	return false

static func prepare(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if has(sim,a,GUI) and p.has("b4_gui_metric") and _once(p,"b4_gui_prepare",sim._turn):
		var others:=L.seats(sim,a,false)
		var counts:Dictionary=p.b4_gui_counts
		p.erase("b4_gui_metric");p.erase("b4_gui_counts")
		if not others.is_empty():
			var low:=2147483647
			for t:int in others:low=mini(low,int(counts.get(str(t),0)))
			var peers:Array=others.filter(func(t:int)->bool:return counts.get(str(t),0)==low and not G.transferable(sim,t,true).is_empty())
			if not peers.is_empty():
				F.start(sim,FRAME,a,GUI,"inspect_peer",{"peers":peers})
				return true
	if has(sim,a,PET) and _once(p,"b4_pet_prepare",sim._turn) and not L.seats(sim,a,false).is_empty():
		F.start(sim,FRAME,a,PET,"pet_peer");return true
	return false

static func _append_after(sim,owner:int,t:int)->bool:
	var p:Dictionary=sim._players[owner]
	var x:=int(p.b4_ji_secret)
	var n:=int(p.get("b4_ji_hits",0))
	p.erase("b4_ji_secret")
	sim._emit("skill_mark",{"actor":owner,"target":t,"skill":JI,"chosen":x,"uses":n})
	if n<x:sim._draw(owner,4-x,[],JI)
	elif n==x:
		var available:=mini(x,G.transferable(sim,owner).size())
		if available>0:F.start(sim,FRAME,owner,JI,"ji_give",{"peer":t,"need":available,"picked":[]})
	elif sim._native_target_allowed(owner,t,"sha") and not sim._native_sha_forbidden(owner) and not sim._native_blocked_target(t,"sha") and not sim._native_no_more_uses(owner):
		F.start(sim,FRAME,owner,JI,"ji_sha",{"peer":t})
	return true

static func end_phase(sim,t:int)->bool:
	for a:int in L.seats(sim,t,false):
		var p:Dictionary=sim._players[a]
		if p.get("b4_ji_turn",-1)==sim._turn and p.has("b4_ji_secret") and live(sim,t):return _append_after(sim,a,t)
	return false

static func turn_end(sim)->bool:
	var t:int=sim._active
	for owner:int in L.seats(sim,t):
		var p:Dictionary=sim._players[owner]
		if int(p.get("b4_rui_peer",-1))!=t:continue
		p.erase("b4_rui_peer")
		var source:Dictionary=sim._players[t]
		var types:Array=source.get("b4_record_types",[]) if source.get("b4_record_when",-1)==sim._turn else []
		types=types.filter(func(k:int)->bool:return sim._discard.any(func(id:int)->bool:return F.Cat.category(String(sim._cards[id].type))==k))
		if not types.is_empty():
			F.start(sim,FRAME,owner,RUI,"rui_kind",{"peer":t,"types":types.duplicate()})
			return true
	if has(sim,t,GUI) and _once(sim._players[t],"b4_gui_end",sim._turn):
		F.start(sim,FRAME,t,GUI,"measure")
		return true
	return false

static func discarded(sim,a:int,id:int,face:Dictionary,reason:String)->void:
	if id not in sim._discard or reason in ["","death","death_judge","replace","possession","recast"]:return
	_note(sim,a,1,1)
	if a!=sim._active:return
	var p:Dictionary=sim._players[a]
	if _once(p,"b4_record_when",sim._turn):p.b4_record_types=[]
	var k:=F.Cat.category(String(face.type))
	if k>=0 and k not in p.b4_record_types:p.b4_record_types.append(k)

static func _pick_discard(sim,a:int,k:int)->void:
	if not live(sim,a):return
	var pool:Array=sim._discard.filter(func(id:int)->bool:return F.Cat.category(String(sim._cards[id].type))==k)
	if not pool.is_empty():D.gain(sim,a,[pool[sim._rng.pick(pool.size())]],RUI,true)

static func kujian_marked(sim, viewer: int, id: int) -> bool:
	var notes: Dictionary = sim._v5_state.get("b4_ku_notes", {})
	return int(notes.get(str(id), {}).get("t", -1)) == viewer


static func left(sim,a:int,id:int,hand:bool)->void:
	# One short-lived origin per physical card. Clear at the next pump or intervening discard;
	# later salvage/draw from a public pile is not receiving a card from Meng Da.
	if has(sim,a,SHI):
		var source:Dictionary=sim._v5_state.get("b4_council_origins",{})
		source[str(id)]=a;sim._v5_state.b4_council_origins=source
	if not hand:return
	var notes:Dictionary=sim._v5_state.get("b4_ku_notes",{})
	if not notes.has(str(id)) or notes[str(id)].t!=a:return
	var note:Dictionary=notes[str(id)]
	notes.erase(str(id))
	_queue(sim,{"k":KU,"a":note.a,"t":a,"id":id,"used":false})

static func abandon_origin(sim,id:int)->void:
	if sim._v5_state.has("b4_council_origins"):sim._v5_state.b4_council_origins.erase(str(id))

static func gained(sim,t:int,ids:Array)->void:
	if ids.is_empty():return
	_note(sim,t,2,ids.size())
	var owners:Dictionary={}
	var source:Dictionary=sim._v5_state.get("b4_council_origins",{})
	for id:int in ids:
		var a:=int(source.get(str(id),-1))
		source.erase(str(id))
		if sim._active==t and t!=a and has(sim,a,SHI):
			if not owners.has(a):owners[a]=[]
			owners[a].append(id)
	for a:int in owners:
		var kinds:Array=[]
		for id:int in owners[a]:
			var k:=F.Cat.category(String(sim._cards[id].type))
			if k not in kinds:kinds.append(k)
		_queue(sim,{"k":SHI,"a":a,"t":t,"ids":owners[a],"kinds":kinds})
	for p:Dictionary in sim._players:
		var mark:Dictionary=p.get("b4_sparrow",{})
		if int(mark.get("t",-1))!=t or mark.get("taken",false) or not live(sim,int(p.id)):continue
		var matches:Array=ids.filter(func(id:int)->bool:return G.Wu.suit(sim,t,id)==mark.suit and G.AE.payable(sim,t,id))
		if not matches.is_empty():
			mark.taken=true
			_queue(sim,{"k":PET,"a":p.id,"t":t,"ids":matches})

static func observe(sim,kind:String,e:Dictionary)->void:
	var a:=int(e.get("actor",-1))
	if a<0 or kind not in ["use","respond"]:return
	if F.is_use(kind,e):_note(sim,a,0,1)
	var faces:Array=sim._revealed_materials(e)
	for job:Dictionary in sim._v5_state.get("b4_council_q",[]):
		if job.k!=KU:continue
		# Borrowed/assisted plays can name a different event actor: the card provider still used their marked material.
		if int(job.t) not in [a,int(e.get("provider",-1))]:continue
		if faces.any(func(v:Dictionary)->bool:return int(v.get("id",-1))==int(job.id)):job.used=true

static func _is_declared_pending(sim,id:int)->bool:
	for frame:Dictionary in sim._frames:
		if frame.kind=="card" and frame.get("step","")=="sha_announce" and id in frame.get("materials",[]):return true
	return false

static func flush(sim)->bool:
	sim._v5_state.erase("b4_council_origins")
	for frame:Dictionary in sim._frames:
		if frame.kind==FRAME and frame.get("settling",false):return false
	var q:Array=sim._v5_state.get("b4_council_q",[])
	for job:Dictionary in q.duplicate():
		if job.k==KU and not job.used and _is_declared_pending(sim,int(job.id)):continue
		q.erase(job)
		var a:=int(job.a)
		var t:=int(job.t)
		if not live(sim,a) or not live(sim,t):continue
		if job.k==PET:
			var held:Array=job.ids.filter(func(id:int)->bool:return id in G.transferable(sim,t,true))
			if not held.is_empty():G.send(sim,t,a,[held[sim._rng.pick(held.size())]],PET)
		elif job.k==SHI:
			if sim._native_reaction_hero_rules():L.skill(sim,a,SHI)
			F.start(sim,FRAME,a,SHI,"shi_reply",{"peer":t,"ids":job.ids,"kinds":job.kinds,"settling":true})
		elif job.used:
			L.skill(sim,a,KU)
			sim._draw(a,2,[],KU);sim._draw(t,2,[],KU)
		else:
			L.skill(sim,a,KU)
			F.start(sim,FRAME,a,KU,"ku_drop",{"queue":[a,t],"settling":true})
		return true
	return false

static func _damage_card(k:String)->bool:
	return k=="sha" or F.C.card_name(k) in Classic.DAMAGE_NAMES

static func blame(sim,f:Dictionary)->void:
	if f.get("b4_blame_check",false):return
	f.b4_blame_check=true
	var a:=int(f.source)
	var k:=String(f.effect)
	if not has(sim,a,BLAME) or not _damage_card(k) or (k!="sha" and F.C.definition(k).get("kind","")!="trick"):return
	var t:=int(sim._players[a].get("b4_sparrow",{}).get("t",-1))
	for i in range(sim._frames.size()-1,-1,-1):
		var use:Dictionary=sim._frames[i]
		if use.kind!="card":continue
		if use.effect!=k or int(use.source)!=a:return
		break
	if live(sim,t):
		f.source=t
		sim._emit("damage_source_changed",{"actor":a,"target":t,"skill":BLAME,"card":k})

static func after_damage(sim,f:Dictionary)->bool:
	if f.get("b4_blamed_offer",false):return false
	f.b4_blamed_offer=true
	var a:=int(f.target)
	if not has(sim,a,BLAME):return false
	var t:=int(sim._players[a].get("b4_sparrow",{}).get("t",-1))
	if not live(sim,t) or int(sim._players[t].hp)<=maxi(3,int(sim._players[a].hp)):return false
	F.start(sim,FRAME,a,BLAME,"blame_hit",{"peer":t})
	return true

static func designated(sim,f:Dictionary)->bool:
	if f.get("delay_resolution",false):return false
	var a:=int(f.source)
	if not live(sim,a):return false
	var targets:Array=sim._native_declared_targets(f)
	if a==sim._active:
		for t:int in targets:
			if not live(sim,t) or t==a:continue
			var p:Dictionary=sim._players[t]
			if p.get("b4_ji_turn",-1)==sim._turn and p.has("b4_ji_secret") and not f.get("b4_ji_hit_"+str(t),false):
				f["b4_ji_hit_"+str(t)]=true;p.b4_ji_hits+=1
	if not _damage_card(String(f.effect)):return false
	for t:int in targets:
		if t==a or not has(sim,t,ZHOU) or f.get("b4_zhou_"+str(t),false):continue
		f["b4_zhou_"+str(t)]=true
		var ids:=D.lift(sim,3)
		var kinds:Array=[]
		for id:int in ids:
			var typ:=F.Cat.category(String(sim._cards[id].type))
			if typ>=0 and typ not in kinds:kinds.append(typ)
		L.skill(sim,t,ZHOU);D.reveal(sim,t,ZHOU,ids);D.discard(sim,ids)
		F.start(sim,FRAME,t,ZHOU,"zhou_pay",{"peer":a,"kinds":kinds,"ref":int(f.id)})
		return true
	return false

static func _cancel(sim,f:Dictionary)->void:
	var t:=int(f.source)
	for card:Dictionary in sim._frames:
		if card.id!=f.ref or card.kind!="card":continue
		var left:Array=sim._native_declared_targets(card).duplicate()
		left.erase(t)
		card.b73_targets=left.duplicate()
		if left.is_empty():card.b73_all_canceled=ZHOU
		else:Target._switch_targets(sim,card,left)
		sim._emit("target_canceled",{"actor":t,"source":f.peer,"skill":ZHOU,"card":card.effect})
		return

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if has(sim,a,KU) and sim._players[a].get("b4_ku_phase",-1)!=F.epoch(sim) and not G.transferable(sim,a,true).is_empty() and not L.seats(sim,a,false).is_empty():
		opts.append(F.root(sim,PLAY,KU,"苦谏：将一至两张手牌标记为谏，交给一名其他角色"))

static func open(sim,a:int)->void:
	F.start(sim,FRAME,a,KU,"ku_cards",{"picked":[]})

static func kujian_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("kind") != FRAME or f.get("effect") != KU or f.get("step") != "ku_cards" \
			or int(f.source) != actor or not f.picked.is_empty() or d.get("kind") != ASK \
			or d.get("effect") != KU or d.get("stage") != "ku_cards" or int(d.actor) != actor:
		return {}
	var peers := L.seats(sim, actor, false)
	if peers.is_empty(): return {}
	var spec := MaterialEdit.make(MaterialEdit.cards(d, "sp4_rec_pick"), 1, KU_CAP, peers)
	if not spec.is_empty():
		# Controller:18122–18190 enables portraits only after the hand minimum.
		spec.targets_after_material = true
	return spec


static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	if not live(sim,a):F.close(sim);return
	var who:=a
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"guess":
			var used:Array=sim._players[a].b4_ji_nums
			for n in 3:
				if n in used:continue
				var o:=F.choice(sim,f,"sp4_rec_guess",str(n))
				o.number=n;o.id+=":"+str(n);opts.append(o)
			optional=true;hint="积戾：秘密选择本轮尚未选择的数字"
		"ji_sha","blame_hit":
			if not live(sim,t):F.close(sim);return
			opts.append(F.choice(sim,f,"sp4_rec_hit","发动",-1,t));optional=true
			hint="积戾：视为对其使用一张无距离限制的普通杀" if f.step=="ji_sha" else "诬诽：令雀受到1点无来源伤害"
		"rui_peer","pet_peer","inspect_peer":
			var peers:Array=f.peers if f.step=="inspect_peer" else L.seats(sim,a,f.step=="rui_peer")
			for s:int in peers:opts.append(F.peer_option(sim,f,"sp4_rec_peer",s))
			optional=f.step!="inspect_peer";hint="睿敛：指定下一回合记录弃牌的角色" if f.step=="rui_peer" else ("易宠：指定雀的持有者" if f.step=="pet_peer" else "诡谋：从并列最少的其他角色中选择一人")
		"pet_suit":
			for i in SUITS.size():
				var o:=F.choice(sim,f,"sp4_rec_suit",SUIT_LABELS[i])
				o.suit=SUITS[i];o.id+=":"+SUITS[i];opts.append(o)
			hint="易宠：指定一种花色，不展示对方手牌"
		"rui_kind","measure":
			var labels:Array=TYPES if f.step=="rui_kind" else ["使用牌最少","弃牌最少","获得牌最少"]
			for i:int in (f.types if f.step=="rui_kind" else [0,1,2]):
				var o:=F.choice(sim,f,"sp4_rec_type",labels[i])
				o.number=i;o.id+=":"+str(i);opts.append(o)
			optional=f.step=="rui_kind";hint="睿敛：各自从弃牌堆随机获得所选类别的一张牌" if optional else "诡谋：选择下次准备阶段前记录的指标"
		"inspect_card":
			if live(sim,t):
				for id:int in G.transferable(sim,t,true):opts.append(F.card_option(sim,f,"sp4_rec_inspect",id))
			hint="诡谋：私下查看手牌并选择一张"
		"disposition":
			if not live(sim,t) or int(f.chosen) not in sim._players[t].hand:F.close(sim);return
			opts.append(F.choice(sim,f,"sp4_rec_drop_seen","弃置这张牌"))
			for s:int in L.seats(sim,a,false):
				if s!=t:opts.append(F.peer_option(sim,f,"sp4_rec_send_seen",s))
			hint="诡谋：弃置，或交给另一名其他角色"
		"ku_cards","ji_give":
			if f.step=="ji_give" and not live(sim,t):F.close(sim);return
			var cap:=KU_CAP if f.step=="ku_cards" else int(f.need)
			var pool:=G.transferable(sim,a,f.step=="ku_cards")
			for id:int in pool:
				if id not in f.picked and f.picked.size()<cap:opts.append(F.card_option(sim,f,"sp4_rec_pick",id))
			if f.step=="ku_cards" and not f.picked.is_empty():
				for s:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"sp4_rec_give",s))
			optional=f.step=="ku_cards";hint="苦谏：选择手牌，再选择接收角色" if optional else "积戾：交给当前角色相应数量的牌"
		"ku_drop":
			if f.queue.is_empty():F.close(sim);return
			who=int(f.queue.pop_front())
			if not live(sim,who):return
			for id:int in _pay(sim,who):opts.append(F.card_option(sim,f,"sp4_rec_discard",id))
			if opts.is_empty():return
			hint="苦谏：弃置一张牌"
		"shi_reply":
			if not live(sim,t):F.close(sim);return
			who=t
			for id:int in G.transferable(sim,t):
				if F.Cat.category(String(sim._cards[id].type)) not in f.kinds:opts.append(F.card_option(sim,f,"sp4_rec_other",id))
			opts.append(F.choice(sim,f,"sp4_rec_drop_batch","弃置本次获得且仍可弃置的牌"))
			hint="恃术：交一张与所得牌各类别均不同的牌，或弃置所得牌"
		"zhou_pay":
			who=t
			if live(sim,t):
				for id:int in _pay(sim,t):
					if F.Cat.category(String(sim._cards[id].type)) in f.kinds:opts.append(F.card_option(sim,f,"sp4_rec_tax",id))
			if opts.is_empty():_cancel(sim,f);F.close(sim);return
			optional=true;hint="州贤：弃置与亮出牌之一类别相同的牌，否则取消陈珪这个目标"
	F.ask(sim,f,who,opts,optional,ASK,hint)

static func apply(sim,who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var p:Dictionary=sim._players[a]
	var t:=int(o.target)
	var peer:=int(f.get("peer",-1))
	var id:=int(o.card)
	match String(o.action):
		"pass":
			if f.step=="zhou_pay":_cancel(sim,f)
			F.close(sim)
		"sp4_rec_guess":
			p.b4_ji_nums.append(int(o.number));p.b4_ji_turn=sim._turn;p.b4_ji_secret=int(o.number);p.b4_ji_hits=0
			F.close(sim);L.skill(sim,a,JI)
		"sp4_rec_hit":
			var sha:bool=f.step=="ji_sha"
			F.close(sim);L.skill(sim,a,JI if sha else BLAME)
			if sha:Gear.begin_sha(sim,a,peer,[],JI,false,[],false,0,"",-1,{"sp4_virtual_sha":true})
			else:F.damage(sim,-1,peer,BLAME)
		"sp4_rec_peer":
			if f.step=="rui_peer":
				F.close(sim);p.b4_rui_peer=t;L.skill(sim,a,RUI);sim._emit("skill_mark",{"actor":a,"target":t,"skill":RUI})
			else:f.peer=t;f.step="pet_suit" if f.step=="pet_peer" else "inspect_card"
		"sp4_rec_suit":
			F.close(sim);L.skill(sim,a,PET)
			var cards:=G.transferable(sim,peer).filter(func(c:int)->bool:return G.Wu.suit(sim,peer,c)==o.suit)
			var hand:Array=cards.filter(func(c:int)->bool:return c in sim._players[peer].hand)
			var moved:Array=cards.filter(func(c:int)->bool:return c not in sim._players[peer].hand)
			if not hand.is_empty():moved.append(hand[sim._rng.pick(hand.size())])
			if not moved.is_empty():G.send(sim,peer,a,moved,PET)
			p.b4_sparrow={"t":peer,"suit":o.suit,"taken":false}
			sim._emit("skill_mark",{"actor":a,"target":peer,"skill":PET,"suit":o.suit})
		"sp4_rec_type":
			if f.step=="measure":F.close(sim);L.skill(sim,a,GUI);_measure(sim,a,int(o.number))
			else:F.close(sim);L.skill(sim,a,RUI);_pick_discard(sim,a,int(o.number));_pick_discard(sim,peer,int(o.number))
		"sp4_rec_inspect":f.chosen=id;f.step="disposition"
		"sp4_rec_drop_seen":F.close(sim);sim._discard_held(peer,int(f.chosen),GUI,false,false,a)
		"sp4_rec_send_seen":F.close(sim);G.send(sim,peer,t,[int(f.chosen)],GUI)
		"sp4_rec_pick":
			f.picked.append(id)
			if f.step=="ji_give" and f.picked.size()>=int(f.need):
				var ids:Array=f.picked.duplicate();F.close(sim);G.send(sim,a,peer,ids,JI)
		"sp4_rec_give", MaterialEdit.COMMIT:
			var ids: Array = o.materials if o.action == MaterialEdit.COMMIT else f.picked.duplicate()
			F.close(sim)
			p.b4_ku_phase=F.epoch(sim);L.skill(sim,a,KU)
			if G.send(sim,a,t,ids,KU)>0:
				var notes:Dictionary=sim._v5_state.get("b4_ku_notes",{})
				for c:int in ids:
					if c in sim._players[t].hand:notes[str(c)]={"a":a,"t":t}
				sim._v5_state.b4_ku_notes=notes
		"sp4_rec_discard":sim._discard_held(who,id,KU)
		"sp4_rec_other":F.close(sim);G.send(sim,who,a,[id],SHI)
		"sp4_rec_drop_batch":
			F.close(sim)
			for c:int in f.ids:
				if c in _pay(sim,who):sim._discard_held(who,c,SHI)
		"sp4_rec_tax":F.close(sim);sim._discard_held(who,id,ZHOU)

static func project(sim,a:int,s:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b4_sparrow"):
		s.sparrow_target=int(p.b4_sparrow.t);s.sparrow_suit=String(p.b4_sparrow.suit)
	if p.has("b4_rui_peer"):s.ruilian_target=int(p.b4_rui_peer)
	if p.has("b4_gui_metric"):s.guimou_metric=int(p.b4_gui_metric)
