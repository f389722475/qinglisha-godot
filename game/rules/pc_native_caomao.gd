extends RefCounted
## Native PC 4.6.1.0 783: config5 qianlong1250/fangzhu1253/juejin1254, config4 chihengji.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "b5_caomao"
const PLAY := "pc_native_caomao_play"
const ASK := "pc_native_caomao_choice"
const QIAN := "dx_qianlong"
const WEI := "dx_weitong"
const QING := "dx_qingzheng"
const WINE := "dx_jiushi"
const FANG := "dx_fangzhu"
const JUE := "dx_juejin"
const AURA := "dx_xiangsi_cunwei"
const LEVELS := [[25,QING],[50,WINE],[75,FANG],[99,JUE]]
const SUITS := {"spade":"黑桃","heart":"红桃","club":"梅花","diamond":"方块"}
const FIELD_CARDS := ["shan","tao","jiu"]

static func setup(sim)->void:
	if sim._v5_state.get("dx_started",false):return
	sim._v5_state.dx_started=true
	for a:int in L.seats(sim,sim._active):
		if not sim._has_skill(a,QIAN):continue
		var boosted:bool=sim._native_lord_eligible(a,WEI) and L.seats(sim,a,false).any(func(t:int)->bool:return sim._effective_faction(t)=="魏")
		if boosted:L.skill(sim,a,WEI)
		_mark(sim,a,60 if boosted else 20,0)

static func _mark(sim,a:int,delta:int,moment:int)->void:
	if a<0 or not sim._present(a) or not sim._has_skill(a,QIAN) or delta<=0:return
	var p:Dictionary=sim._players[a]
	var old:=int(p.get("dx_heart",0));var value:=mini(99,old+delta)
	if old==value:return
	p.dx_heart=value
	# Original base SoundCfg has no opening (time 0) take for 1250. Do not borrow a gain line.
	sim._emit("skill",{"actor":a,"skill":QIAN,"native_sound_time":moment})
	sim._emit("skill_mark",{"actor":a,"skill":QIAN,"mark":"daoxin","amount":value-old,"count":value})
	for r:Array in LEVELS:
		if old<int(r[0]) and int(r[0])<=value:
			if not p.has("hero_gained"):p.hero_gained=[]
			if r[1] not in p.hero_gained:p.hero_gained.append(r[1])
			sim._emit("skill_status",{"actor":a,"target":a,"skill":r[1],"origin":QIAN,"active":true,"threshold":r[0]})

static func gain(sim,a:int,ids:Array)->void:
	if not ids.is_empty() and sim._phase not in ["opening_hand","finished"] and sim._v5_state.get("dx_started",false):_mark(sim,a,5,4)

static func damage(sim,a:int,t:int,n:int)->void:
	_mark(sim,t,10*n,2)
	_mark(sim,a,15*n,3)

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("dx_heart"):state.daoxin=int(p.dx_heart)
	if p.get("dx_spent",false):state.juejin_used=true
	if p.has("dx_locks"):state.dx_fangzhu=p.dx_locks.keys()

static func _suits(sim,a:int)->Dictionary:
	var out:={}
	for id:int in sim._players[a].hand:
		var suit:=str(sim.Wu.suit(sim,a,id))
		if not SUITS.has(suit):continue
		if not out.has(suit):out[suit]=[]
		out[suit].append(id)
	return out

static func _can_pay(sim,a:int,suit_ids:Array)->bool:
	return not suit_ids.is_empty() and suit_ids.all(func(id:int)->bool:return sim._native_sp_discard_allowed(a,id))

static func _peers(sim,a:int)->Array:
	return L.seats(sim,a,false).filter(func(t:int)->bool:return not sim._players[t].hand.is_empty())

static func play_open(sim,a:int)->bool:
	var p:Dictionary=sim._players[a];var epoch:=F.epoch(sim)
	if int(p.get("dx_play_epoch",-1))==epoch:return false
	if not p.has("dx_previous") and not sim._has_skill(a,QIAN) and not sim._has_skill(a,FANG) and not sim._has_skill(a,QING):return false
	p.dx_play_epoch=epoch;p.dx_previous=int(p.get("dx_this",-1));p.dx_this=-1
	if not sim._has_skill(a,QING) or _peers(sim,a).is_empty():return false
	var suits:=_suits(sim,a)
	if not suits.values().any(func(ids:Array)->bool:return _can_pay(sim,a,ids)):return false
	F.start(sim,FRAME,a,QING,"offer")
	return true

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,FANG) and int(p.get("dx_fang_epoch",-1))!=F.epoch(sim):
		for t:int in L.seats(sim,a,false):
			if t==int(p.get("dx_previous",-1)):continue
			var o:Dictionary=sim._opt(PLAY,-1,t,FANG,FANG)
			o.label="放逐 · "+String(sim._hero_profile(sim._players[t].hero).name)
			opts.append(o)
	if sim._has_skill(a,JUE) and not p.get("dx_spent",false):opts.append(F.root(sim,PLAY,JUE,"决进 · 限定技"))

static func play(sim,a:int,o:Dictionary)->void:
	if o.skill==FANG:F.start(sim,FRAME,a,FANG,"fang",{"target":int(o.target)})
	elif o.skill==JUE:F.start(sim,FRAME,a,JUE,"jue_confirm")

static func blocks(p:Dictionary,key:String)->bool:
	return p.get("dx_locks",{}).has("skills") and not persistent(key)

static func persistent(key:String)->bool:
	# Config4 describes immunity to skill INVALIDATION, not immunity to actually losing a granted skill.
	return key in [QIAN,WEI,QING,WINE,FANG,JUE]

static func permitted(sim,a:int,o:Dictionary)->bool:
	if not sim._players[a].get("dx_locks",{}).has("hand"):return true
	var materials:Array=o.get("materials",[]).duplicate()
	var id:=int(o.get("card",-1))
	if id>=0 and id not in materials:materials.append(id)
	if not materials.any(func(i:int)->bool:return i>=0 and sim._native_is_real_use_hand(a,i)):return true
	# DXFangZhu: FORBID_USE_HAND_CARD, getCardTypeForServer(cardType). Judge the declared form, not the colour/cost.
	var effect:=str(o.get("effective",""))
	if effect.is_empty() and id>=0:effect=str(sim._cards[id].type)
	return F.Cat.category(effect)==1

static func expire(sim,a:int)->void:
	var p:Dictionary=sim._players[a]
	if not p.has("dx_locks"):return
	for k:String in p.dx_locks.keys():
		var info:Dictionary=p.dx_locks[k]
		if int(info.at)>=sim._turn:continue
		p.dx_locks.erase(k)
		sim._emit("skill_status",{"actor":int(info.caster),"target":a,"skill":FANG,"status":k,"active":false})
	if p.dx_locks.is_empty():p.erase("dx_locks")

static func turned(sim,a:int)->void:
	if a>=0 and sim._present(a) and sim._has_skill(a,WINE):F.random_deck(sim,a,1,WINE)

static func _suit_actions(sim,f:Dictionary,a:int,target:int,cost:bool)->Array[Dictionary]:
	var opts:Array[Dictionary]=[];var suits:=_suits(sim,target)
	for suit:String in SUITS:
		if not suits.has(suit):continue
		if cost:
			if not _can_pay(sim,a,suits[suit]):continue
			var o:Dictionary=sim._opt("dx_cost",-1,-1,suit,QING)
			o.label="%s · %d张"%[SUITS[suit],suits[suit].size()];opts.append(o)
		else:
			for id:int in suits[suit]:
				var o:=F.card_option(sim,f,"dx_strip",id);o.effective=suit
				o.label+=" · 弃置所有"+String(SUITS[suit])
				opts.append(o)
	return opts

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var opts:Array[Dictionary]=[]
	if not sim._present(a):F.close(sim);return
	match String(f.step):
		"offer":F.ask(sim,f,a,_suit_actions(sim,f,a,a,true),true,ASK,"清正：可弃置手牌中一种花色的所有牌")
		"peer":
			for t:int in _peers(sim,a):opts.append(F.peer_option(sim,f,"dx_peer",t))
			F.ask(sim,f,a,opts,false,ASK,"清正：观看一名其他角色的手牌")
		"inspect":
			var t:=int(f.target)
			if sim._present(t):opts=_suit_actions(sim,f,a,t,false)
			if opts.is_empty():_compare(sim,f,0);return
			F.ask(sim,f,a,opts,false,ASK,"清正：观看以下手牌，选择要弃置的一种花色")
			sim._choice.private_read_owner=t;sim._choice.private_card_action="dx_strip"
			sim._choice.private_read=sim._players[t].hand.map(func(id:int)->Dictionary:return sim._public_card(id))
		"compare":_compare(sim,f,int(f.stripped))
		"fang":
			for k:String in ["hand","skills"]:
				var o:Dictionary=sim._opt("dx_restrict",-1,int(f.target),k,FANG)
				o.label="只能使用锦囊类手牌" if k=="hand" else "技能失效（持恒技除外）";opts.append(o)
			F.ask(sim,f,a,opts,true,ASK,"放逐：选择一项限制")
		"jue_confirm":F.ask(sim,f,a,[F.choice(sim,f,"dx_advance","发动决进")],true,ASK,"决进：所有角色调整体力至1并获得护甲，此局获得向死存魏")
		"jue_seats":
			if int(f.cursor)<f.seats.size():
				var t:=int(f.seats[f.cursor]);f.cursor+=1
				if sim._present(t):_adjust(sim,a,t)
			else:
				F.close(sim);_activate_field(sim,a)

static func _discard_suit(sim,owner:int,suit:String,caster:int)->int:
	var ids:Array=_suits(sim,owner).get(suit,[]).duplicate();var lost:=0
	# Snapshot before moving cards: loss triggers must not change how many existing cards are of that suit.
	sim._native_move_begin()
	for id:int in ids:
		if id not in sim._players[owner].hand:continue
		sim._discard_held(owner,id,QING,false,false,caster)
		if id not in sim._players[owner].hand:lost+=1
	sim._native_move_end()
	return lost

static func _compare(sim,f:Dictionary,n:int)->void:
	var a:=int(f.source);var t:=int(f.target);var damage_ok:bool=n<int(f.paid) and sim._present(t)
	F.close(sim)
	if damage_ok:F.damage(sim,a,t,QING)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	match String(o.action):
		"pass":F.close(sim)
		"dx_cost":
			f.step="peer";L.skill(sim,a,QING);f.paid=_discard_suit(sim,a,str(o.effective),a)
		"dx_peer":f.target=int(o.target);f.step="inspect"
		"dx_strip":
			# Keep this frame underneath any triggered frames while discarding; compare only after they unwind.
			f.step="compare";f.stripped=_discard_suit(sim,int(f.target),str(o.effective),a)
		"dx_restrict":
			var t:=int(f.target);var k:=str(o.effective);F.close(sim)
			if not sim._present(t):return
			var p:Dictionary=sim._players[a];p.dx_this=t;p.dx_fang_epoch=F.epoch(sim)
			L.skill(sim,a,FANG)
			var other:Dictionary=sim._players[t]
			if not other.has("dx_locks"):other.dx_locks={}
			other.dx_locks[k]={"caster":a,"at":sim._turn}
			sim._emit("skill_status",{"actor":a,"target":t,"skill":FANG,"status":k,"active":true})
		"dx_advance":
			sim._players[a].dx_spent=true;L.skill(sim,a,JUE)
			f.step="jue_seats";f.seats=L.seats(sim,a);f.cursor=0

static func _adjust(sim,a:int,t:int)->void:
	var p:Dictionary=sim._players[t];var before:=int(p.hp)
	if before>1:
		p.hp=1
		# Adjustment is not damage, a hit, or a lose-HP cost; trigger neither 潜龙 nor damage/HP-loss skills.
		sim._emit("hp_adjust",{"actor":a,"target":t,"skill":JUE,"from":before,"to":1})
	elif before<1:sim._heal(a,t,JUE,1-before)
	var add:=maxi(0,before-1)+(2 if t==a else 0)
	if add>0:sim.Shi._shield(sim,t,add,JUE)

static func removes(sim,id:int)->bool:
	return sim._v5_state.has("dx_aura") and id>=0 and id<sim._cards.size() and sim._cards[id].type in FIELD_CARDS

static func exile(sim,id:int)->void:
	if id in sim._removed:return
	sim._removed.append(id)
	sim._settle_shown_material(id,&"removed")

static func _activate_field(sim,a:int)->void:
	# This mark belongs to the table, not the caster. A dead caster cannot turn it off.
	sim._v5_state.dx_aura=a
	sim._emit("skill_status",{"actor":a,"skill":AURA,"native_spell_id":10021,"active":true,"scope":"field"})
	var count:=0
	for ledger:String in ["deck","discard"]:
		var zone:Array=sim._deck if ledger=="deck" else sim._discard
		for id:int in zone.duplicate():
			if not removes(sim,id):continue
			zone.erase(id)
			if ledger=="discard":sim.Conduct6.left_discard(sim,id)
			exile(sim,id);count+=1
	for t:int in L.seats(sim,a):
		var p:Dictionary=sim._players[t];var revealed:Array=[]
		sim._native_move_begin()
		for id:int in L.he(sim,t).duplicate():
			if not removes(sim,id):continue
			sim._take(t,id,true);exile(sim,id);revealed.append(sim._public_card(id));count+=1
		for j:Dictionary in p.get("judgment",[]).duplicate():
			var id:=int(j.id)
			if removes(sim,id) and not sim._detach_judgment(t,id).is_empty():exile(sim,id);revealed.append(sim._public_card(id));count+=1
		sim._native_move_end()
		if not revealed.is_empty():sim._emit("field_exile_reveal",{"actor":a,"target":t,"skill":AURA,"shown_cards":revealed})
	# 武将牌上的“牌”和处理区不是装备区／判定区；离开这些暂存区进入弃牌堆时才由光环处理。
	sim._emit("field_exile",{"actor":a,"skill":AURA,"amount":count})
