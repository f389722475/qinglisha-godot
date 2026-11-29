extends RefCounted
## 同名技能并不共享窗口：界潘璋马忠、界周仓、界程普、界高顺的杀帧。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const Src := preload("res://rules/pc_native_batch04_sha_windows.gd")
const FR := preload("res://rules/pc_native_jie5_fields.gd")
const AN := "jie5_anjian"
const DAO := "jie5_duodao"
const ZHONG := "jie5_zhongyong"
const HUO := "jie5_lihuo"
const JIN := "jie5_jinjiu"
const FRAME := "b5_jie_vanguard"
const ASK := "pc_native_jie5_vanguard_choice"

static func designated(sim,f:Dictionary,t:int)->bool:
	var a:=int(f.source)
	if f.get("effect","")!="sha" or not FR.owns(sim,a,AN) or not FR.alive(sim,t) or G._reach(sim,t,a):return false
	var stamp:="j18_an_at_"+str(t)
	if f.get(stamp,false):return false
	f[stamp]=true
	F.start(sim,FRAME,a,AN,"mode",{"peer":t,"ref":int(f.id)})
	return true

static func damaged(sim,f:Dictionary)->bool:
	var a:=int(f.target);var t:=int(f.source)
	if not FR.owns(sim,a,DAO) or not FR.alive(sim,t) or f.get("j18_dao_seen",false):return false
	f.j18_dao_seen=true
	var id:=int(sim._players[t].weapon)
	if id<0 or not sim.AE.payable(sim,t,id):return false
	F.start(sim,FRAME,a,DAO,"weapon",{"peer":t,"weapon":id})
	return true

static func dodge(sim,f:Dictionary,t:int,ids:Array)->void:
	if not f.get("j18_zhong_play",false) or t==int(f.source):return
	var responders:Array=f.get("j18_dodgers",[])
	if t not in responders:responders.append(t)
	f.j18_dodgers=responders
	var shan:Array=f.get("j18_shan",[])
	for id:int in ids:
		if id not in shan:shan.append(id)
	f.j18_shan=shan

static func begin(sim,a:int,f:Dictionary)->void:
	if not FR.alive(sim,a):return
	if FR.owns(sim,a,ZHONG) and sim._active==a and sim._phase=="play":f.j18_zhong_play=true
	if sim._hero_turn.get("j18_power_"+str(a),0)>0:
		f.base_damage=int(f.get("base_damage",1))+int(sim._hero_turn["j18_power_"+str(a)])
		sim._hero_turn.erase("j18_power_"+str(a))

static func extra_uses(sim,a:int)->int:
	return int(sim._hero_turn.get("j18_quota_"+str(a),0))

static func allowed(sim,a:int,id:int)->bool:
	return id<0 or id not in sim._hero_turn.get("j18_unusable_"+str(a),[])

static func zhongyong_marked(sim, a: int, id: int) -> bool:
	# The receipt is held by the player who actually took the resolved card.
	return a >= 0 and a < sim._players.size() and id >= 0 and sim._present(a) \
		and id in sim._players[a].hand and not allowed(sim, a, id)

static func blocked_wine(sim,a:int)->bool:
	return a>=0 and a!=sim._active and FR.owns(sim,sim._active,JIN)

static func wine_damage(sim,f:Dictionary,amount:int)->int:
	if f.effect!="sha" or not FR.owns(sim,int(f.target),JIN) or int(f.get("j18_wines",0))<=0:return amount
	if not f.get("j18_sober",false):
		f.j18_sober=true
		F.L.skill(sim,int(f.target),JIN)
	return maxi(0,amount-int(f.j18_wines))

static func hit(sim,f:Dictionary,t:int,hit:Dictionary)->void:
	if f.get("effect","")!="sha" or not f.has("sha_targets"):return
	if t in f.get("j18_an_damage",[]):hit.amount=int(hit.get("amount",1))+1
	if f.get("nature","")=="fire" and sim._players[t].linked and FR.owns(sim,int(f.source),HUO):
		hit.amount=int(hit.get("amount",1))+1
		if not f.get("j18_huo_shown",false):
			f.j18_huo_shown=true
			F.L.skill(sim,int(f.source),HUO)
	if f.has("j18_wines"):hit.j18_wines=f.j18_wines

static func _available(sim,ids:Array)->Array:
	return ids.filter(func(id:int)->bool:return id>=0 and id in sim._discard)

static func _rest(sim,a:int,excluded:Array)->Array:
	return F.L.seats(sim,a,false).filter(func(p:int)->bool:return p not in excluded)

static func finished(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not FR.alive(sim,a):return
	if f.get("nature","")=="fire" and FR.owns(sim,a,HUO):
		@warning_ignore("integer_division")
		var lost:int=int(f.get("sp4_dealt",0))/2
		if lost>0:
			if not f.get("j18_huo_shown",false):F.L.skill(sim,a,HUO)
			F.L.CV.lose_hp(sim,a,lost,HUO)
	if not f.get("j18_zhong_play",false) or not FR.owns(sim,a,ZHONG):return
	var dodgers:Array=f.get("j18_dodgers",[])
	var sha:Array=_available(sim,f.get("materials",[]))
	var shan:Array=_available(sim,f.get("j18_shan",[]))
	if (dodgers.is_empty() and sha.is_empty()) or (not dodgers.is_empty() and shan.is_empty() and (sha.is_empty() or _rest(sim,a,dodgers).is_empty())):return
	F.start(sim,FRAME,a,ZHONG,"claim",{"sha":sha,"shan":shan,"dodgers":dodgers})

static func _gain(sim,who:int,ids:Array,owner:bool)->void:
	var got:=_available(sim,ids)
	if owner:
		var denied:Array=sim._hero_turn.get("j18_unusable_"+str(who),[])
		for id:int in got:
			if id not in denied:denied.append(id)
		sim._hero_turn["j18_unusable_"+str(who)]=denied
	D.gain(sim,who,got,ZHONG,true)

static func _zhong_card_label(sim, ids: Array, fallback: String) -> String:
	if ids.is_empty(): return fallback
	var face: Dictionary = sim._public_card(int(ids[0]))
	return "【%s】%s" % [F.C.card_name(String(face.type)), "等" if ids.size() > 1 else ""]


static func project_zhongyong(sim, f: Dictionary, d: Dictionary) -> void:
	if f.get("kind") != FRAME or f.get("effect") != ZHONG: return
	# Source: JieZhongYong:87–102,118–166. Keep the authoritative options
	# unchanged for AI, replay and revision-checked confirmation.
	match String(f.step):
		"claim":
			if d.options.any(func(o: Dictionary) -> bool: return o.action == "j18_claim_sha"):
				d.pc_zhongyong_choice = {"mode":"sha"}
				d.hint = "你可以获得%s" % _zhong_card_label(sim, f.sha, "【杀】")
			elif d.options.any(func(o: Dictionary) -> bool: return o.action == "j18_claim_shan"):
				var shown := _zhong_card_label(sim, f.shan, "【闪】")
				d.pc_zhongyong_choice = {
					"mode":"shan", "give_hint":"你可将%s交给1名其他角色" % shown,
					"can_give":d.options.any(func(o: Dictionary) -> bool: return o.action == "j18_share_shan"),
				}
				d.hint = "你可获得或交出%s，并获得其他效果" % shown
		"share":
			d.pc_portrait_action = "j18_share_sha"
			d.hint = "你可将%s交给1名其他角色" % _zhong_card_label(sim, f.sha, "【杀】")
	if d.has("pc_zhongyong_choice") or d.has("pc_portrait_action"):
		d.pc_reply_clock = true


static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.get("peer",-1))
	if not FR.alive(sim,a) or (t>=0 and not FR.alive(sim,t)):F.close(sim);return
	var ops:Array[Dictionary]=[];var optional:=true;var hint:=""
	match String(f.step):
		"mode":
			optional=false;hint="暗箭：这一目标不在反向攻击范围内"
			ops.append(F.choice(sim,f,"j18_silence","令其不能响应此杀",-1,t))
			ops.append(F.choice(sim,f,"j18_bonus","此杀对其伤害+1",-1,t))
		"weapon":
			if int(sim._players[t].weapon)==int(f.weapon):ops.append(F.choice(sim,f,"j18_weapon","获得伤害来源的武器",int(f.weapon),t))
			hint="夺刀：无需弃牌"
		"claim":
			var shan:=_available(sim,f.shan);var sha:=_available(sim,f.sha)
			if f.dodgers.is_empty():
				if not sha.is_empty():ops.append(F.choice(sim,f,"j18_claim_sha","获得此杀"))
			else:
				var other:=_rest(sim,a,f.dodgers)
				if not shan.is_empty() or (not sha.is_empty() and not other.is_empty()):ops.append(F.choice(sim,f,"j18_claim_shan","获得响应的闪，可将杀交给另一人"))
				if not shan.is_empty():
					for p:int in other:ops.append(F.peer_option(sim,f,"j18_share_shan",p))
			hint="忠勇：获得的牌本回合不能使用"
		"share":
			if not _available(sim,f.sha).is_empty():
				for p:int in _rest(sim,a,f.dodgers):ops.append(F.peer_option(sim,f,"j18_share_sha",p))
			hint="忠勇：可以将此杀交给另一名其他角色"
	F.ask(sim,f,a,ops,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var t:=int(o.target)
	match String(o.action):
		"pass":F.close(sim)
		"j18_silence","j18_bonus":
			var parent:=Src._frame(sim,int(f.ref))
			F.close(sim)
			if parent.is_empty():return
			var tag:="j18_an_silence" if o.action=="j18_silence" else "j18_an_damage"
			var peers:Array=parent.get(tag,[]);peers.append(t);parent[tag]=peers
			F.L.skill(sim,a,AN)
		"j18_weapon":
			F.close(sim)
			var id:=int(o.card)
			if int(sim._players[t].weapon)!=id or not sim.AE.payable(sim,t,id):return
			F.L.skill(sim,a,DAO)
			if a==t:
				sim._native_move_begin();sim._take(t,id,true)
				if id not in sim._removed:sim._gain_hand(a,id,DAO);sim._native_sp4_after_gain(a)
				sim._native_move_end()
			else:G.send(sim,t,a,[id],DAO)
		"j18_claim_sha":
			F.close(sim);F.L.skill(sim,a,ZHONG);_gain(sim,a,f.sha,true)
		"j18_claim_shan":
			f.step="share";F.L.skill(sim,a,ZHONG);_gain(sim,a,f.shan,true)
		"j18_share_sha":
			F.close(sim);_gain(sim,t,f.sha,false)
		"j18_share_shan":
			F.close(sim)
			var real:=_available(sim,f.shan)
			if real.is_empty():return
			F.L.skill(sim,a,ZHONG);_gain(sim,t,real,false)
			sim._hero_turn["j18_quota_"+str(a)]=extra_uses(sim,a)+1
			sim._hero_turn["j18_power_"+str(a)]=int(sim._hero_turn.get("j18_power_"+str(a),0))+1
