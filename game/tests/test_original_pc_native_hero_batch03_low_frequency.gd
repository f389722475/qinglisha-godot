extends "res://tests/test_original_pc_native_hero_batch03_attendants.gd"
## Scripted, legal five-player military matches for skills rarely chosen by the stock bot.
## No battle state writes, forced grants, fixed outcome playback, or direct calls to a skill resolver.
const AR := ["spade", 2, "renwang"]
const HIT := ["club", 6, "sha"]
const DODGE := ["heart", 2, "shan"]

func _run() -> void:
	_bijing()
	_gaoyuan()
	_rice()
	_ladies()
	_side()
	_scheme()
	_contest()
	_vehicles()
	_awake()
	print("PHASE03_LOW_FREQUENCY ", "PASS" if _failures==0 else "FAIL", " checks=", _checks, " verified=", _proof)
	quit(int(_failures>0))

func _idle(s: K) -> bool:
	var d:=_d(s)
	if d.is_empty():return false
	for a in ["pass","end","discard"]:
		var choices:Array=d.options.filter(func(o:Dictionary)->bool:return o.action==a)
		if not choices.is_empty():
			choices.sort_custom(func(x:Dictionary,y:Dictionary)->bool:return int(x.card)>int(y.card))
			return _send(s,choices[0])
	return _send(s,d.options[0])

func _find_choice(s: K, action:String, seat:int, card:=-1, target:=-1, skill:="", eff:="") -> Dictionary:
	for i in 75:
		var d:=_d(s)
		if d.is_empty():break
		if int(d.actor)==seat:
			var op:=_opt_at(s,action,card,target,skill,eff)
			if not op.is_empty():return op
		if not _idle(s):break
	var last:=_d(s)
	_ok(false,"%s: could not reach %s seat=%d card=%d phase=%s turn=%d options=%s" % [str(_proof.keys()),action,seat,card,s._phase,s._turn,str(last.get("options",[]).slice(0,3).map(func(v:Dictionary)->String:return v.id))])
	return {}

func _take_option(s:K,a:String,seat:int,card:=-1,target:=-1,key:="",eff:="") -> bool:
	var op:=_find_choice(s,a,seat,card,target,key,eff)
	return not op.is_empty() and _send(s,op)

func _play_seat(s:K,seat:int) -> bool:
	for i in 65:
		var d:=_d(s)
		if d.get("kind","")=="play" and d.actor==seat:return true
		if d.is_empty() or not _idle(s):break
	return _ok(false,"did not reach play "+str(seat))

func _bijing() -> void:
	var s:=_fixture([487,3,9,10,214],{0:[DODGE],1:[HIT]})
	if not _take_option(s,"sp_grant_bi_mark",0,0) or not _play_seat(s,1):return
	_ok(s.view_for(0).players[0].bijing_count==1 and not s.view_for(2).players[0].has("bijing_faces"),"闭境 mark: privately known face, public count")
	if not _go(s,"use",4,0,"","sha") or not _take_option(s,"respond",0,0,-1,"","shan") or not _play_seat(s,1) or not _go(s,"end"):return
	var op:=_find_choice(s,"sp_grant_bi_throw",1)
	if op.is_empty():return
	var first:=int(op.card)
	if not _send(s,op):return
	op=_opt_at(s,"sp_grant_bi_throw");if op.is_empty():_ok(false,"second real penalty required");return
	var second:=int(op.card)
	if not _send(s,op):return
	_ok(first!=second and first in s._discard and second in s._discard and s._players[0].hp==s._players[0].max_hp,"off-turn marked Shan loss makes current player discard exactly two distinct cards")
	_verify(s,"bijing")

func _gaoyuan() -> void:
	var s:=_fixture([526,3,9,10,214],{1:[HIT]})
	if not _take_option(s,"sp_acc_peer",0,-1,2,"sp_zhengjian") or not _play_seat(s,1):return
	_ok(s.view_for(3).players[2].get("zhengjian_from",[])==[0],"actual 诤荐 mark exists")
	var before:int=s._players[0].hp
	if not _go(s,"use",4,0,"","sha"):return
	var op:=_find_choice(s,"redirect",0,-1,2,"sp_gaoyuan")
	if op.is_empty():return
	var card:=int(op.card)
	_ok(_opt_at(s,"redirect",-1,1,"sp_gaoyuan").is_empty(),"attacker cannot be the 告援 redirect recipient")
	if not _send(s,op) or not _play_seat(s,1):return
	_ok(card in s._discard and s._players[0].hp==before and s._players[2].hp==3,"marked third party instead of original defender loses HP")
	_verify(s,"gaoyuan")

func _rice() -> void:
	var s:=_fixture([343,3,9,10,214],{0:[["spade",6,"lebu"],DODGE,HIT]})
	if not _play_seat(s,0) or not _go(s,"use",0,1,"","lebu") or not _play_seat(s,0) or not _go(s,"end"):return
	if not _take_option(s,"sp_j_yishe",0) or not _go(s,"sp_j_pick_id",1) or not _go(s,"sp_j_pick_id",2) or not _go(s,"sp_j_commit"):return
	if not _take_option(s,"sp_j_take_rice",0,1,-1,"sp_midao") or not _play_seat(s,1):return
	var records:=_events(s,"judge_replaced").filter(func(e:Dictionary)->bool:return e.skill=="sp_midao")
	_ok(records.size()==1 and records[0].shown.id==1 and records[0].shown.suit=="heart" and 1 in s._discard and 2 not in s._discard,"米 replaces actual judge with stored heart and 乐不思蜀 did not skip play")
	_verify(s,"midao")

func _ladies() -> void:
	var s:=_fixture([3,135,9,10,214],{0:[AR,["club",1,"zhuge"]],1:[HIT]})
	if not _play_seat(s,0) or not _go(s,"use",0,0) or not _play_seat(s,0) or not _go(s,"use",1,0) or not _play_seat(s,0) or not _go(s,"end"):return
	var gear:=_find_choice(s,"sp_phase_mu_take",1,0,0)
	if gear.is_empty():return
	var slots:=s._zone_choices(0,false,1)
	_ok(slots.any(func(o:Dictionary)->bool:return o.action=="hidden" and o.card==-1) and slots.any(func(o:Dictionary)->bool:return o.action=="remove_armor" and o.card==0) and slots.any(func(o:Dictionary)->bool:return o.action=="remove_weapon" and o.card==1),"two publicly equipped physical IDs stay distinct; concealed hands remain anonymous")
	_ok(not _opt_at(s,"sp_phase_mu_discard",1,0).is_empty() and _opt_at(s,"sp_phase_mu_take",1,0).is_empty(),"穆穆 may discard either public piece but may only take armour")
	if not _take_option(s,"sp_phase_mu_take",1,0,0) or not _play_seat(s,1):return
	_ok(0 in s._players[1].hand and s._players[0].armor<0 and _opt_at(s,"use",4,-1,"","sha").is_empty(),"穆穆 takes an actual armor card and bans the taker's Sha")
	_verify(s,"mumu")
	s=_fixture([3,135,9,10,214],{0:[["heart",4,"wuzhong"],HIT]})
	if not _take_option(s,"sp_phase_mei_cost",1,4) or not _play_seat(s,0):return
	_ok(s._has_skill(0,"sp_zhixi") and s.view_for(0).players[0].get("zhixi",false),"魅步 actually confers 止息 upon current player")
	if not _go(s,"use",0,0,"","wuzhong"):return
	for i in 7:
		var d:=_d(s)
		if s._active!=0 or s._phase not in ["play","play_end"]:break
		if d.get("kind","")=="play":break
		if not _idle(s):return
	_ok(not (_d(s).get("kind","")=="play" and s._active==0) and 0 in s._discard,"resolving an actual trick immediately ends 止息 play before the remaining Sha can be offered")
	_verify(s,"zhixi")

func _side() -> void:
	var s:=_fixture([427,3,9,10,214],{0:[HIT,["heart",1,"juedou"],["diamond",5,"lebu"]]})
	if not _play_seat(s,0) or not _go(s,"use",0,1,"","sha") or not _play_seat(s,0) or not _go(s,"use",1,1,"","juedou"):return
	if not _take_option(s,"sp_link_card",0,2,-1,"sp_sidao") or not _go(s,"sp_link_peer",-1,1):return
	var hand:int=s._players[0].hand.size();var victims:Array=s._players[1].hand.duplicate()
	if not _take_option(s,"hidden",0) or not _play_seat(s,0):return
	_ok(2 in s._discard and s._players[0].hand.size()==hand+1 and victims.any(func(id:int)->bool:return id in s._players[0].hand and id not in s._players[1].hand) and _events(s,"use").any(func(e:Dictionary)->bool:return e.get("card","")=="shunshou" and e.target==1),"伺盗 spends an actual hand material, targets the same player and obtains a card")
	_verify(s,"sidao")

func _scheme() -> void:
	var s:=_fixture([372,3,9,10,214],{0:[HIT]})
	if not _play_seat(s,0):return
	var trig:=false
	for cycle in 10:
		if s._has_skill(0,"sp_jingong"):
			trig=true;break
		if not _go(s,"pc_native_sp_schemes_play",-1,-1,"sp_lianji") or not _go(s,"sp_schemes_peer",-1,1):return
		var best:int=2
		for target in [3,4]:
			if s._players[target].hp>s._players[best].hp:best=target
		if not _go(s,"sp_schemes_peer",-1,best) or not _play_seat(s,0):return
		if s._has_skill(0,"sp_jingong"):continue
		if not _go(s,"end") or not _play_seat(s,0):return
	if not _ok(trig and s.view_for(0).players[0].get("lianji_marks",0)>2,"three actual 连计 damage points awakened 谋逞 and granted 矜功"):return
	if not _go(s,"pc_native_sp_schemes_play",-1,-1,"sp_jingong"):return
	var offers:Array=_d(s).options.filter(func(o:Dictionary)->bool:return o.action=="sp_schemes_jin_pick")
	_ok(offers.size()>=1 and offers.size()<=3,"矜功 offers only usable native shapes from the seeded three")
	if offers.is_empty():return
	var preferred:=0
	for i in offers.size():
		if offers[i].shape in ["wuzhong","guohe","shunshou","wugu","taoyuan","tiesuo"]:preferred=i;break
	var shape:String=offers[preferred].shape
	if not _send(s,offers[preferred]):return
	var op:=_opt_at(s,"sp_schemes_jin_use",0)
	if op.is_empty():op=_d(s).options[0]
	var mat:int=op.card
	if not _send(s,op) or not _play_seat(s,0):return
	_ok(mat not in s._players[0].hand and _opt_at(s,"pc_native_sp_schemes_play",-1,-1,"sp_jingong").is_empty() and _events(s,"use").any(func(e:Dictionary)->bool:return e.get("card","")==shape and e.actor==0),"矜功 consumes a legal material and resolves the selected native trick once")
	var limit:int=s._players[0].hp;var dealt:=_events(s,"damage").any(func(e:Dictionary)->bool:return int(e.get("actor",-1))==0)
	if not _go(s,"end") or not _play_seat(s,1):return
	_ok(s._players[0].hp==limit-(0 if dealt else 1),"矜功 end-phase loss is decided by actual damage this turn")
	_verify(s,"jingong")

func _contest() -> void:
	var s:=_fixture([350,3,9,10,214],{0:[["spade",2,"sha"],["diamond",1,"sha"]],1:[["spade",13,"sha"],["spade",12,"sha"]]})
	if not _play_seat(s,0) or not _go(s,"pc_native_sp_contest_play",-1,-1,"sp_gushe") or not _go(s,"sp_cmp_gu_pick",-1,1) or not _go(s,"sp_cmp_commit"):return
	if not _go(s,"sp_cmp_gu_lock",0) or not _go(s,"sp_cmp_gu_lock",4):return
	if not _take_option(s,"sp_cmp_gu_draw",0) or not _play_seat(s,0):return
	_ok(s._players[0].get("b53_gushe",0)==1,"lost real comparison creates one 饶舌")
	if not _go(s,"end") or not _play_seat(s,0) or not _go(s,"pc_native_sp_contest_play",-1,-1,"sp_gushe") or not _go(s,"sp_cmp_gu_pick",-1,1) or not _go(s,"sp_cmp_commit"):return
	if not _go(s,"sp_cmp_gu_lock",1) or not _go(s,"sp_cmp_gu_lock",5) or not _go(s,"sp_cmp_ci_extra") or not _take_option(s,"sp_cmp_gu_draw",0) or not _play_seat(s,0):return
	_ok(not _opt_at(s,"pc_native_sp_contest_play",-1,-1,"sp_gushe").is_empty(),"激词 with reveal rank equal to marks allows a second actual 鼓舌 in the same phase")
	_verify(s,"jici")

func _vehicles() -> void:
	for typ:String in ["ae_jinji","ae_shouyu"]:
		var s:=_fixture([791,3,9,10,214],{0:[HIT],1:[HIT]})
		if not _take_option(s,"forge",0,-1,0,"",typ) or not _play_seat(s,0):return
		var attack:=typ=="ae_jinji";var id:=1291 if attack else 1292
		var me:Dictionary=s.view_for(4).players[0]
		_ok(me.get("vehicle_spell",-1)==id and me.vehicle_durability==(2 if attack else 3) and me.forged_vehicles==1,"张奋 forges correct physical equipment with native spell "+str(id))
		if attack:
			if not _go(s,"use",0,1,"","sha") or not _take_option(s,"invoke",0,-1,-1,"",typ) or not _play_seat(s,0):return
			_ok(s.view_for(0).players[0].vehicle_durability==1 and s._players[1].hp==2,"进击 spends durability to add actual round-one damage")
		else:
			if not _go(s,"end") or not _play_seat(s,1) or not _go(s,"use",4,0,"","sha") or not _play_seat(s,1):return
			_ok(s.view_for(0).players[0].vehicle_durability==2 and s._players[0].hp==me.hp,"守御 spends durability to absorb actual incoming damage")
		_verify(s,typ)

func _awake() -> void:
	var s:=_fixture([129,3,9,10,214],{0:[["spade",7,"nanman"]]},[],[1,1,1,3,6])
	if not _play_seat(s,0) or not _go(s,"use",0) or not _play_seat(s,0) or not _go(s,"end") or not _play_seat(s,0):return
	_ok(s._has_skill(0,"sp_weizhong") and s._has_skill(0,"benghuai"),"诸葛诞 awakens after actual deaths; no force-grant")
	var m:int=s._players[0].max_hp
	if not _go(s,"end"):return
	var loss:=_find_choice(s,"lose_max_hp",0)
	if loss.is_empty():return
	var hand_before:int=s._players[0].hand.size()
	if not _send(s,loss):return
	_ok(s._players[0].max_hp==m-1 and s._players[0].hand.size()==hand_before+1 and _events(s,"skill").any(func(e:Dictionary)->bool:return e.get("skill","")=="sp_weizhong"),"崩坏 changes max HP and 威重 fires on that real change")
	_verify(s,"weizhong")
