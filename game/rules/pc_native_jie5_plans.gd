extends RefCounted
## 原生 PC 4.6.1.0：界安恤、窃听、怃戎。秘密选择仅在所属座位的请求内可见。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const FRAME := "b5_jie_exchange"
const PLAY := "pc_native_jie5_exchange_play"
const ASK := "pc_native_jie5_exchange_choice"
const AN := "jie5_anxu"
const TING := "jie5_qieting"
const WU := "jie5_wurong"
const SIDES := {"press":"镇压","soothe":"安抚","resist":"反抗","submit":"归顺"}

static func _peers(sim,a:int)->Array:
	return F.L.seats(sim,a,false)

static func _sources(sim,a:int,receiver:int)->Array:
	return _peers(sim,a).filter(func(t:int)->bool:return t!=receiver and not G.transferable(sim,t).is_empty())

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,AN) and sim._hero_turn.get("j17_an_epoch",-1)!=F.epoch(sim) and _peers(sim,a).any(func(t:int)->bool:return not _sources(sim,a,t).is_empty()):
		opts.append(F.root(sim,PLAY,AN,"安恤 · 选择获牌者与出牌者"))
	if sim._has_skill(a,WU) and sim._hero_turn.get("j17_wu_epoch",-1)!=F.epoch(sim) and not _peers(sim,a).is_empty():
		opts.append(F.root(sim,PLAY,WU,"怃戎 · 与一名其他角色谋弈"))

static func open(sim,a:int,key:String)->void:
	F.start(sim,FRAME,a,key,"an_gainer" if key==AN else "wu_peer")

static func damage(sim,source:int,target:int,amount:int)->void:
	if source==sim._active and source>=0 and target!=source and amount>0:
		sim._hero_turn.j17_dealt_to_other=true

static func turn_end(sim,active:int)->bool:
	if not sim._present(active) or sim._hero_turn.get("j17_dealt_to_other",false):return false
	for a:int in _peers(sim,active):
		if not sim._has_skill(a,TING) or sim._players[a].get("j17_ting_turn",-1)==sim._turn:continue
		sim._players[a].j17_ting_turn=sim._turn
		F.start(sim,FRAME,a,TING,"ting",{"target":active});return true
	return false

static func skip_draw(sim,a:int)->bool:
	if not sim._players[a].get("j17_wu_skip_draw",false):return false
	sim._players[a].erase("j17_wu_skip_draw")
	sim._emit("phase_skipped",{"actor":a,"phase":"draw","skill":WU})
	sim._native_skip_draw(a)
	return true

# The chooser can take a random anonymous hand card OR a named public equipment card. Not a discard.
static func _takes(sim,f:Dictionary,t:int)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	if not G.transferable(sim,t,true).is_empty():out.append(F.choice(sim,f,"j17_hidden","获得一张暗手牌",-1,t))
	for id:int in G.transferable(sim,t,false,true):
		var o:=F.card_option(sim,f,"j17_equip",id);o.target=t;out.append(o)
	return out

static func _gain_one(sim,f:Dictionary,source:int,receiver:int,o:Dictionary)->bool:
	var hand:bool=o.action=="j17_hidden"
	var ids:=G.transferable(sim,source,hand,not hand)
	if ids.is_empty():return false
	var id:int=ids[sim._rng.pick(ids.size())] if hand else int(o.card)
	if id not in ids:return false
	return G.send(sim,source,receiver,[id],String(f.effect))==1

static func _pick_two(sim,f:Dictionary,t:int)->void:
	var pool:Array=sim._players[t].hand.duplicate()
	f.sample=[]
	for n:int in mini(2,pool.size()):
		var ix:int=sim._rng.pick(pool.size())
		f.sample.append(pool.pop_at(ix))

static func _moves(sim,a:int,t:int)->Array[Dictionary]:
	var all:Array[Dictionary]=[]
	G.Wei._push_moves(sim,all,t,a,TING)
	return all.filter(func(z:Dictionary)->bool:return z.zone!="judgment" and z.card in G.transferable(sim,t,false,true))

static func _few(sim,a:int,b:int)->int:
	if not sim._present(a) or not sim._present(b):return -1
	var x:int=sim._players[a].hand.size();var y:int=sim._players[b].hand.size()
	return a if x<y else (b if y<x else -1)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.get("target",-1));var who:=a
	var opts:Array[Dictionary]=[];var optional:=false;var hint:=""
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"an_gainer","wu_peer":
			for p:int in _peers(sim,a):
				if f.effect==WU or not _sources(sim,a,p).is_empty():opts.append(F.peer_option(sim,f,"j17_peer",p))
			optional=true;hint="选择获牌者" if f.effect==AN else "选择谋弈对手"
		"an_source":
			for p:int in _sources(sim,a,t):opts.append(F.peer_option(sim,f,"j17_peer",p))
			optional=true;hint="选择另一名有牌的其他角色"
		"an_take":
			if sim._present(t) and sim._present(int(f.donor)):opts=_takes(sim,f,int(f.donor))
			who=t;hint="安恤：由获牌者选择一张牌"
		"an_few":
			var p:=_few(sim,t,int(f.donor))
			if p>=0:opts.append(F.choice(sim,f,"j17_few","令手牌较少的角色摸一张",-1,p))
			optional=true;hint="安恤：可令二者中手牌较少者摸一张"
		"ting":
			if not sim._present(t):F.close(sim);return
			opts.append(F.choice(sim,f,"j17_draw","自己摸一张"))
			if not sim._players[t].hand.is_empty():opts.append(F.choice(sim,f,"j17_read","观看至多两张手牌并获得一张",-1,t))
			for z:Dictionary in _moves(sim,a,t):
				var o:=F.card_option(sim,f,"j17_move",int(z.card));o.move=z;opts.append(o)
			optional=true;hint="窃听：观看手牌、移动装备或摸牌"
		"ting_pick":
			var current:=G.transferable(sim,t,true)
			for id:int in f.sample:
				if id in current:opts.append(F.card_option(sim,f,"j17_take_read",id))
			if opts.is_empty():F.close(sim);return
			F.ask(sim,f,a,opts,false,ASK,"窃听：获得看过的一张手牌")
			sim._choice.private_read=G.Deck.faces(sim,f.sample)
			sim._choice.private_read_owner=t;sim._choice.private_card_action="j17_take_read"
			return
		"wu_side","wu_answer":
			if not sim._present(t):F.close(sim);return
			var answering:bool=f.step=="wu_answer"
			who=t if answering else a
			for key:String in (["resist","submit"] if answering else ["press","soothe"]):
				opts.append(F.choice(sim,f,"j17_"+key,SIDES[key]))
			hint="怃戎：秘密选择应对之策" if answering else "怃戎：秘密选择戍边之策"
		"wu_draw":
			F.close(sim)
			if sim._present(a):sim._draw(a,1,[],WU)
			return
		"wu_take":
			if not sim._present(t):F.close(sim);return
			opts=_takes(sim,f,t);hint="镇压／归顺：获得其一张牌"
			if opts.is_empty():f.step="wu_give";return
		"wu_give","wu_pay":
			if not sim._present(t):F.close(sim);return
			who=a if f.step=="wu_give" else t
			var available:=G.transferable(sim,who)
			if f.step=="wu_pay" and F.L.he(sim,who).size()<2:
				sim._players[t].j17_wu_skip_draw=true
				sim._emit("skill_status",{"actor":a,"target":t,"skill":WU,"mark":"skip_next_draw","active":true})
				F.close(sim);return
			var need:=mini(2,available.size())
			if need==0:F.close(sim);return
			for id:int in available:
				if id not in f.picked:opts.append(F.card_option(sim,f,"j17_give",id))
			hint="交给对方两张牌" if need==2 else "交给对方剩余可移动的牌"
	F.ask(sim,f,who,opts,optional,ASK,hint)

static func apply(sim,actor:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.get("target",-1));var action:=String(o.action)
	match action:
		"pass":F.close(sim)
		"j17_peer":
			var p:=int(o.target)
			if f.step=="an_gainer":f.target=p;f.step="an_source"
			elif f.step=="an_source":
				if p not in _sources(sim,a,t):return
				sim._hero_turn.j17_an_epoch=F.epoch(sim);f.donor=p;f.step="an_take";F.L.skill(sim,a,AN)
			else:
				f.target=p;f.step="wu_side"
				sim._hero_turn.j17_wu_epoch=F.epoch(sim)
				sim._emit("skill",{"actor":a,"target":p,"skill":WU,"native_sound_time":1})
		"j17_hidden","j17_equip":
			if f.step=="an_take":
				if not _gain_one(sim,f,int(f.donor),t,o):F.close(sim);return
				f.step="an_few"
				if action=="j17_hidden" and sim._present(a):sim._draw(a,1,[],AN)
			else:
				f.step="wu_give";f.picked=[]
				_gain_one(sim,f,t,a,o)
		"j17_few":
			var p:=_few(sim,t,int(f.donor));F.close(sim)
			if p>=0 and p==int(o.target):sim._draw(p,1,[],AN)
		"j17_draw":
			F.close(sim);F.L.skill(sim,a,TING);sim._draw(a,1,[],TING)
		"j17_move":
			if not _moves(sim,a,t).any(func(z:Dictionary)->bool:return z.card==o.card):return
			F.close(sim);F.L.skill(sim,a,TING);G.Wei._move_field(sim,a,o.move)
		"j17_read":
			F.L.skill(sim,a,TING);_pick_two(sim,f,t);f.step="ting_pick"
		"j17_take_read":
			var id:=int(o.card)
			if id not in f.sample or id not in G.transferable(sim,t,true):return
			F.close(sim);G.send(sim,t,a,[id],TING)
		"j17_press","j17_soothe":
			f.side=action.trim_prefix("j17_");f.step="wu_answer" # Do not replicate the first choice into the other seat's view.
		"j17_resist","j17_submit":
			var side:=String(f.side);var reply:=action.trim_prefix("j17_")
			var clips:Dictionary={"press":{"resist":"play3","submit":"play4"},"soothe":{"resist":"play1","submit":"play2"}}
			sim._emit("strategy_result",{"actor":a,"target":t,"skill":WU,"native_spell_id":1186,"native_sound_time":3 if reply=="resist" else 2,"native_effect":"ui/anim/spell/mouyi/SS_zhangni_sb_jineng","native_clip":clips[side][reply],"first":side,"second":reply})
			if reply=="resist":
				f.step="wu_draw";F.damage(sim,a if side=="press" else -1,t if side=="press" else a,WU)
			else:
				f.picked=[];f.step="wu_take" if side=="press" else "wu_pay"
		"j17_give":
			var giver:=a if f.step=="wu_give" else t;var id:=int(o.card)
			var pool:=G.transferable(sim,giver)
			if actor!=giver or id in f.picked or id not in pool:return
			f.picked.append(id)
			if f.picked.size()==mini(2,pool.size()):
				F.close(sim);G.send(sim,giver,t if giver==a else a,f.picked,WU)
