extends "res://tests/test_original_pc_native_hero_batch03_attendants.gd"
## Passives can change legal options, distance or hand limits without emitting a skill event.
## All scenarios start from legal setup/deck and only mutate by submitting match commands.


func _run() -> void:
	_thresholds()
	_geometry()
	_capacities()
	_delayed_and_counters()
	_awake_and_convert()
	_formation()
	_wu_lord()
	_gear_grants()
	_flame()
	_double_hearts_and_departure()
	print("PHASE03_PASSIVES ", "PASS" if _failures == 0 else "FAIL", " checks=", _checks, " verified=", _proof)
	quit(int(_failures > 0))


func _thresholds() -> void:
	for hp in [4, 3, 2, 1]:
		var s := _fixture([3,116,9,10,214],{},[],[4,hp,4,4,6])
		_ok(s._has_skill(1,"tiaoxin") == (hp <= 3) and s._has_skill(1,"paoxiao") == (hp <= 2) and s._has_skill(1,"shensu") == (hp == 1), "豹变 grants exactly at 3/2/1, not permanent")
		_verify(s,"baobian_%d"%hp)


func _geometry() -> void:
	var s := _fixture([107,3,9,10,214],{0:[["spade",9,"sha"]]},[],[3,4,3,4,6])
	_ok(s._distance(0,2)==1 and s._distance(0,3)==2 and s._distance(2,0)==2, "追击 only outgoing against current HP <= owner")
	if not _until(s,"play",0) or not _go(s,"use",0,1,"","sha"): return
	if not _go(s,"sp_extra_pick",-1,2) or not _go(s,"sp_extra_commit"): return
	if not _until(s,"play",0): return
	_ok(s._players[1].hp==3 and s._players[2].hp==2, "誓仇 original and selected extra both resolve, not a second card")
	_verify(s,"zhuiji_shichou")
	s = _fixture([3,540,9,10,214])
	_ok(s._distance(0,1)==3 and s._distance(1,0)==1,"据辽 only incoming: three live factions add exactly two")
	s = _fixture([349,361,484,9,3])
	_ok(s._distance(0,2)==1 and s._distance(0,3)==1 and s._distance(3,0)==2,"撷芳 counts living female characters for outgoing distance")


func _capacities() -> void:
	var s := _fixture([3,365,484,9,214],{},[],[4,3,2,3,6])
	_ok(s._players[1].hand.size()==4+s._players[1].max_hp and s._native_hand_limit(1,3)==6, "巨贾 starts with additional physical cards; same maximum in hand limit")
	_ok(s._native_hand_limit(2,2)==s._players[2].max_hp and s._native_hand_limit(3,3)==3, "怀子 uses maximum HP, not current HP or all seats")
	s = _fixture([361,3,9,10,214])
	if not _until(s,"play",0): return
	var hp := int(s._players[0].hp)
	_ok(s._has_skill(0,"qicai") and s._effect_armor(0)=="bagua" and s._native_hand_limit(0,hp)==hp+1, "玲珑 empty armor and empty mounts")
	if not _go(s,"use",0,0,"","chitu") or not _until(s,"play",0): return
	_ok(s._native_hand_limit(0,hp)==hp and s._effect_armor(0)=="bagua", "real mount removes only the extra hand slot")
	_verify(s,"linglong")


func _delayed_and_counters() -> void:
	var s := _fixture([3,110,30013,9,214],{0:[["heart",6,"lebu"]]})
	if not _until(s,"play",0): return
	_ok(_opt_at(s,"use",0,1,"","lebu").is_empty() and _opt_at(s,"use",0,2,"","lebu").is_empty() and not _opt_at(s,"use",0,3,"","lebu").is_empty(), "缜略/隐世 exclude only protected delayed targets")
	s = _fixture([110,3,9,10,214],{0:[["heart",7,"wuzhong"],["spade",1,"shandian"]],1:[["club",4,"wuxie"]]})
	if not _until(s,"play",0): return
	_ok(_opt_at(s,"use",1,0,"","shandian").is_empty(), "缜略 protects self from placing lightning as well")
	var n: int = s._players[0].hand.size()
	if not _go(s,"use",0,0,"","wuzhong"): return
	_ok(_d(s).get("kind")=="play" and s._players[0].hand.size()==n+1 and 4 in s._players[1].hand,"缜略 ordinary trick resolves despite real enemy counter")
	_verify(s,"zhenlue_yinshi")


func _awake_and_convert() -> void:
	var s := _fixture([106,3,9,10,214],{0:[["heart",7,"wuzhong"],["diamond",6,"chitu"]]},[],[2,4,4,4,6])
	if not _until(s,"play",0): return
	_ok(s._has_skill(0,"sp_nuzhan") and s._has_skill(0,"mashu") and s._players[0].max_hp==4,"单骑 lowers lord maximum and grants both skills")
	if not _go(s,"use",0,1,"wusheng","sha") or not _until(s,"play",0): return
	_ok(s._sha_used==0 and s._players[1].hp==3,"锦囊武圣杀不计次数")
	if not _go(s,"use",1,1,"wusheng","sha") or not _until(s,"play",0): return
	_ok(s._sha_used==1 and s._players[1].hp==1,"装备武圣杀计一次、伤害二")
	_verify(s,"danqi_nuzhan")


func _formation() -> void:
	var s := _fixture([374,3,9,10,214],{0:[["spade",9,"sha"]],1:[["heart",6,"shan"]]})
	if not _until(s,"play",0) or not _go(s,"use",0,1,"","sha"): return
	_ok(_d(s).get("kind")!="dodge","伏骑 adjacent holder cannot respond with a real dodge")
	if not _until(s,"play",0): return
	_ok(4 in s._players[1].hand and s._players[1].hp<4,"未打出闪，实际受到伤害")
	_verify(s,"fuqi")


func _wu_lord() -> void:
	var s := _fixture([137,117,368,3,214])
	if not _until(s,"pc_native_sp_vitals_choice",0): return
	if int(_d(s).get("draw_count",-1)) != 2:
		print("CAN_WINDOW ", _d(s), " HP ", s._players.map(func(p:Dictionary)->Array:return [p.hero,p.hp,p.max_hp,s._effective_faction(int(p.id))]))
	_ok(int(_d(s).get("draw_count",-1))==2, "归命：主公摸牌阶段另两名满体力吴将视作已受伤")
	if not _go(s,"sp_vit_canshi"): return
	if not _until(s,"play",0): return
	_verify(s,"guiming")


func _gear_grants() -> void:
	var s := _fixture([368,3,9,10,214],{0:[["heart",5,"chitu"],["club",7,"bagua"],["spade",2,"bagua"],["diamond",4,"zhuge"]]},[["diamond",6,"bagua"]])
	if not _until(s,"play",0): return
	_ok(not s._has_skill(0,"yingzi"),"绮胄 no suits means no grants")
	for id in [0,1,3]:
		var kind := String(s._cards[id].type)
		if not _go(s,"use",id,0,"",kind) or not _until(s,"play",0): return
		_ok(s._has_skill(0,"yingzi") and s._has_skill(0,"qixi")==(id!=0) and s._has_skill(0,"sp_xuanfeng")==(id==3), "绮胄 follows 1/2/3 actual equipment colors")
	if not _go(s,"use",2,0,"","bagua"): return
	var d := _d(s)
	if d.get("effect","") != "sp_xuanfeng":
		print("WHIRL_WINDOW ", d.kind, " ", d.get("stage",""), " ", d.options.map(func(o:Dictionary)->String:return o.action).slice(0,10), " last events ", s._events.slice(-7))
	_ok(d.get("effect","") == "sp_xuanfeng" or d.options.any(func(o:Dictionary)->bool:return o.skill=="sp_xuanfeng"), "旋风 sees real replacement loss")
	if not _go(s,"sp_ward_whirl",-1,1) or not _go(s,"sp_ward_whirl",-1,2) or not _until(s,"play",0): return
	_ok(s._players[1].hand.size()==3 and s._players[2].hand.size()==3, "旋风 actually discards one physical card per chosen seat")
	if not _go(s,"use",20,0,"","bagua"):return
	_ok(_d(s).get("kind")=="play" and not s._has_skill(0,"sp_xuanfeng"),"two final suits do not retain a replacement trigger")
	_verify(s,"qizhou_xuanfeng")


func _flame() -> void:
	var s := _fixture([3,140,9,10,214],{0:[["heart",4,"sha","fire"]]})
	if not _until(s,"play",0) or not _go(s,"use",0,1,"","sha") or not _until(s,"play",0): return
	_ok(s.view_for(0).players[1].get("ranshang",0)==1,"燃殇 records actual fire damage, not normal Sha")
	if not _go(s,"end") or not _until(s,"play",1): return
	var old := int(s._players[1].hp)
	if not _go(s,"end") or not _until(s,"play",2): return
	_ok(s._players[1].hp==old-1 and s._players[1].max_hp==15,"一枚燃标仅失去一点体力，不扣上限")
	_verify(s,"ranshang")


func _double_hearts_and_departure() -> void:
	var s := _room(740,{0:[["spade",5,"sha"]],2:[["heart",2,"chitu"],["heart",3,"chitu"]]},[],2,[4,1,1,4,6])
	if s == null or not _go(s,"use",0,1,"","sha") or not _until(s,"rescue",2): return
	if not _go(s,"respond",8,-1,Form.MIAO,"tao",[8,9]) or not _until(s,"play",0): return
	_ok(s._players[1].hp==2 and 8 in s._discard and 9 in s._discard,"两张红桃救濒死他人：0回复至2，并弃置两张实际素材")
	_verify(s,"miaoyu_hearts")
	s = _room(739,{0:[["spade",5,"sha"]]},[],1,[4,1,4,4,6])
	if s == null or not _go(s,"use",0,1,"","sha") or not _until(s,"play",0):return
	var seen:Dictionary=s.view_for(2).players[1]
	_ok(seen.attendant_resting and seen.role == "" and not s._present(1) and not s.finished(),"他人回合受到致命伤的非主公休整，不翻身份、不成为目标")
	if not _go(s,"end") or not _until(s,Court.ASK,1):return
	_ok(s._players[1].alive and s._players[1].hand.is_empty(),"复归改选组合之前尚未补摸")
	if not _send(s,_d(s).options[0]) or not _until(s,"play",1): return
	_ok(s._players[1].hand.size()==3,"空手复归补1张，与正常摸牌2张分别结算")
	_verify(s,"offturn_mowang")
