extends RefCounted
## 原生 PC 4.6.1.0：界一将成名。沿用军争的费用、选人、伤害、弃置、牌堆和蓄力结算。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const Gifts := preload("res://rules/pc_native_batch04_gifts.gd")
const Charge := preload("res://rules/pc_native_charge_rules.gd")
const FRAME := "b5_jie_hand_table"
const PLAY := "pc_native_jie5_hand_table_play"
const ASK := "pc_native_jie5_hand_table_choice"
const CONG := "jie5_yicong"
const ZONG := "jie5_zongxuan"
const SHEN := "jie5_shenxing"
const BING := "jie5_bingyi"
const JIAN := "jie5_jianying"
const FIRE := "jie5_jianying_fire"
const THUNDER := "jie5_jianying_thunder"
const YAO := "jie5_yaoming"
const SUITS := ["heart","diamond","spade","club"]

static func distance(sim, a:int, b:int)->int:
	var from_bonus:=(int(sim._players[a].hp)-1) if sim._has_skill(a,CONG) else 0
	var to_bonus:=maxi(0,int(sim._players[b].max_hp)-int(sim._players[b].hp)-1) if sim._has_skill(b,CONG) else 0
	return to_bonus-from_bonus # A pure query; inspecting the board must not emit a voice or change a replay.

static func can_shen(sim,a:int)->bool:
	var used:=int(sim._hero_turn.get("j16_shen_n",0)) if sim._hero_turn.get("j16_shen_phase",-1)==F.epoch(sim) else 0
	return sim._has_skill(a,SHEN) and used<int(sim._players[a].hp)

static func paid_shen(sim)->void:
	var n:=int(sim._hero_turn.get("j16_shen_n",0)) if sim._hero_turn.get("j16_shen_phase",-1)==F.epoch(sim) else 0
	sim._hero_turn.j16_shen_n=n+1
	sim._hero_turn.j16_shen_phase=F.epoch(sim)

static func yao_peers(sim,a:int,remove:bool)->Array:
	var n:int=sim._players[a].hand.size()
	return F.L.seats(sim,a,not remove).filter(func(t:int)->bool:
		if not remove:return sim._players[t].hand.size()<=n
		return sim._players[t].hand.size()>=n and not sim._zone_choices(t,false,a).is_empty())

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,ZONG) and sim._hero_turn.get("j16_zong_phase",-1)!=F.epoch(sim):
		opts.append(F.root(sim,PLAY,ZONG,"纵玄 · 摸一张牌，再将一张牌置于牌堆顶"))
	if sim._has_skill(a,YAO) and int(sim._players[a].get("charge",0))>0:
		opts.append(F.root(sim,PLAY,YAO,"邀名 · 选择弃牌或摸牌"))

static func play(sim,a:int,key:String)->void:
	if key==ZONG:
		sim._hero_turn.j16_zong_phase=F.epoch(sim)
		F.start(sim,FRAME,a,ZONG,"put")
		F.L.skill(sim,a,ZONG)
		sim._draw(a,1,[],ZONG)
	elif key==YAO:
		F.start(sim,FRAME,a,YAO,"yao")

static func damaged(sim,f:Dictionary)->bool:
	var a:=int(f.target)
	if f.get("j16_yao_amount",0)<=0 or f.get("j16_yao_seen",false) or not sim._present(a) or not sim._has_skill(a,YAO):return false
	f.j16_yao_seen=true
	Charge.change(sim,a,int(f.j16_yao_amount),YAO)
	if int(sim._players[a].charge)<=0:return false
	F.start(sim,FRAME,a,YAO,"yao")
	return true

static func _yao_after(sim,a:int,remove:bool)->void:
	var p:Dictionary=sim._players[a]
	var key:="remove" if remove else "draw"
	var last:=String(p.get("j16_yao_last",""))
	if not last.is_empty() and last!=key:
		p.erase("j16_yao_last")
		Charge.change(sim,a,1,YAO)
	else:p.j16_yao_last=key

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a) or not sim._has_skill(a,String(f.effect)):
		F.close(sim);return
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"yao_after":
			F.close(sim);_yao_after(sim,a,bool(f.removed));return
		"put":
			for id:int in Gifts.transferable(sim,a):opts.append(F.card_option(sim,f,"j16_put",id))
			hint="将一张手牌或装备牌置于牌堆顶"
		"yao":
			if int(sim._players[a].get("charge",0))>0:
				for remove:bool in [true,false]:
					for t:int in yao_peers(sim,a,remove):
						var o:=F.peer_option(sim,f,"j16_remove" if remove else "j16_draw",t)
						o.label=("弃置一张牌 · " if remove else "摸一张牌 · ")+String(o.label)
						opts.append(o)
			optional=true;hint="邀名：支付1点蓄力；与上次不同则返还1点并清除记录"
		"zone":
			for raw:Dictionary in sim._zone_choices(int(f.target),false,a):
				var o:=F.choice(sim,f,"j16_zone","一张暗手牌" if raw.action=="hidden" else F.C.card_name(raw.effective),int(raw.card),int(f.target))
				o.id+=":"+String(raw.action);o.zone=raw;opts.append(o)
			hint="弃置该角色一张手牌或装备牌"
	F.ask(sim,f,a,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	match String(o.action):
		"pass":F.close(sim)
		"j16_put":
			var id:=int(o.card)
			if id not in Gifts.transferable(sim,a):return
			var public_face:bool=id not in sim._players[a].hand
			F.close(sim)
			sim._native_move_begin()
			var lion:bool=sim._take(a,id,public_face)
			if id not in sim._removed:
				sim._deck.push_front(id)
				var event:={"actor":a,"skill":ZONG,"amount":1}
				if public_face:event.shown=sim._public_card(id)
				sim._emit("deck_top",event)
			sim._native_move_end()
			if lion and sim._present(a):sim._heal(a,a,"baiyin")
		"j16_remove","j16_draw":
			var remove:bool=o.action=="j16_remove"
			var t:=int(o.target)
			if t not in yao_peers(sim,a,remove) or int(sim._players[a].get("charge",0))<=0:return
			if remove:
				f.target=t;f.step="zone"
			else:
				f.step="yao_after";f.removed=false
				F.L.skill(sim,a,YAO);Charge.change(sim,a,-1,YAO);sim._draw(t,1,[],YAO)
		"j16_zone":
			if int(f.target) not in yao_peers(sim,a,true) or int(sim._players[a].get("charge",0))<=0:return
			f.step="yao_after";f.removed=true
			F.L.skill(sim,a,YAO);Charge.change(sim,a,-1,YAO);sim._remove_zone_card(int(f.target),o.zone,YAO,a)

static func form(key:String)->bool:
	return key in [JIAN,FIRE,THUNDER]

static func usable_jian(sim,a:int,id:int)->bool:
	return a==sim._active and sim._phase=="play" and sim._has_skill(a,JIAN) and sim._hero_turn.get("j16_jian_phase",-1)!=F.epoch(sim) and id in F.L.he(sim,a) and Gifts.AE.payable(sim,a,id)

static func form_suit(sim,a:int,id:int,key:String)->String:
	var raw:=Gifts.Wu.suit(sim,a,id)
	if not form(key) or sim._hero_turn.get("yj4_jian_epoch",-1)!=F.epoch(sim):return raw
	var prev:Array=sim._hero_turn.get("yj4_last_face",[])
	return String(prev[0]) if not prev.is_empty() and prev[0] in SUITS else raw

static func declared_face(sim,a:int,id:int,key:String)->Dictionary:
	var face:=Gifts.Wu.face(sim,a,id).duplicate()
	var suit:=form_suit(sim,a,id,key)
	if face.suit!=suit and not face.has("printed_suit"):face.printed_suit=face.suit
	face.suit=suit
	return face

static func variants(sim,a:int,id:int,opts:Array)->void:
	if not usable_jian(sim,a,id):return
	opts.append_array([["sha",JIAN],["tao",JIAN]])
	if sim._pc_wine:opts.append(["jiu",JIAN])
	if sim._pc_elemental_sha:opts.append_array([["sha",FIRE],["sha",THUNDER]])

static func replies(sim,a:int,id:int,card:String,using_card:bool,sha_target:int,opts:Array[Dictionary])->void:
	# The original dialog uses USETYPE_USE at ACTIONPLAY: not a Sha played in a Duel/Barbarian response.
	if not using_card or card not in ["sha","shan","tao","jiu"] or not usable_jian(sim,a,id):return
	if card=="jiu" and not sim._pc_wine:return
	var keys:=[JIAN,FIRE,THUNDER] if card=="sha" and sim._pc_elemental_sha else [JIAN]
	for key:String in keys:
		if card=="sha" and sha_target>=0:
			var p:Dictionary=sim._players[a]
			var spent:bool=id in [p.offensive_mount,p.combined_mount]
			var weapon:String="" if p.weapon==id else sim._equipment(a,"weapon")
			if not sim._sha_in_range(a,sha_target,weapon,spent) or not sim._native_target_allowed(a,sha_target,card,form_suit(sim,a,id,key) in ["spade","club"]):continue
		var o:Dictionary=sim._sha_option("respond",id,-1,key,a) if card=="sha" else sim._opt("respond",id,-1,card,key)
		o.shown=declared_face(sim,a,id,key);opts.append(o)

static func project(sim,a:int,state:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,CONG):state.yicong_distance={"out":maxi(0,int(p.hp)-1),"in":maxi(0,int(p.max_hp)-int(p.hp)-1)}
	if sim._has_skill(a,YAO,true):state.yaoming_last=String(p.get("j16_yao_last",""))
	if a==sim._active and sim._phase=="play" and sim._has_skill(a,JIAN,true) and sim._hero_turn.get("yj4_jian_epoch",-1)==F.epoch(sim):
		state.jianying_last=sim._hero_turn.get("yj4_last_face",[]).duplicate()
