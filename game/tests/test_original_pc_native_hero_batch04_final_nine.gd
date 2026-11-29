extends "res://tests/test_original_pc_native_hero_batch01.gd"
## All actions use a real, revision-bound seat decision. Fixed decks isolate edge cases; no forced grants.
const Gold := preload("res://rules/pc_native_sp4_gold.gd")
const Seal := preload("res://rules/pc_native_sp4_seals.gd")
const Com := preload("res://rules/pc_native_sp4_commissions.gd")
const Zen := preload("res://rules/pc_native_sp4_slander.gd")
const Book := preload("res://rules/pc_native_sp4_strategy_book.gd")
const Li := preload("res://rules/pc_native_jsrg_testimony.gd")
const Merit := preload("res://rules/pc_native_jsrg_merit.gd")
const Stupa := preload("res://rules/pc_native_sp4_stupa.gd")
const REV := Roster.REVISION_B4_V1
var _proved: Array[String] = []

func _run() -> void:
	_gold()
	_seals()
	_commissions()
	_slander()
	_book()
	_testimony()
	_buddhist_and_merit()
	_stupa_ward()
	_shangshi_batch()
	print("PHASE04_DIRECTED_%s checks=%d cases=%s" % ["PASS" if _failures == 0 else "FAIL", _checks, _proved])
	quit(int(_failures > 0))

func _specific(s: K, action: String, field: String, value: Variant) -> bool:
	var d := _d(s)
	for o: Dictionary in d.get("options", []):
		if o.action == action and o.get(field) == value:
			return _ok(s.submit(d.actor, d.request_id, d.revision, o.id).ok and s.audit_zones().is_empty(), "submit " + str(o.id))
	return _ok(false, "missing %s %s=%s in %s/%s" % [action,field,value,d.get("kind"),d.get("hint")])

func _proof(s: K,title: String) -> void:
	var check := Replay.validate_replay(s.replay_record())
	if _ok(check.ok and check.get("hash","")==s.fingerprint() and s.audit_zones().is_empty(), title + ": independent replay + card conservation"):
		_proved.append(title)

func _gold() -> void:
	var s := _fixture([616,3,9,10,214],{},[],[],REV)
	var offers: Array = []
	for o: Dictionary in _d(s).get("options",[]):
		if o.action=="sp4_gold_token": offers.append(o.token)
	offers.sort()
	if not _ok(offers == [1093,1095,1096,1097,1100,1102], "亿金：按 PC 六金词条列出六项，不含邻近两 ID"):return
	if not _specific(s,"sp4_gold_token","token",1095) or not _act(s,"sp4_gold_gain",-1,2):return
	var before: Dictionary=s.view_for(4).players[2]
	if not _ok(before.gold_token==1095 and s.view_for(0).players[0].gold_stock.size()==5,"已转交通神，库存不重复"):return
	if not _act(s,Gold.PLAY,-1,-1,Gold.UNREAL) or not _act(s,"sp4_gold_peer",-1,1):return
	_ok(not _has(s,"sp4_gold_peer",-1,1) and not _has(s,"sp4_gold_peer",-1,0),"惯纵受伤人不得为自己或伤害来源")
	if not _act(s,"sp4_gold_peer",-1,2):return
	var after:Dictionary=s.view_for(4).players[2]
	_ok(before.hp==after.hp and before.get("shield",0)==after.get("shield",0) and _events(s,"damage").any(func(e:Dictionary)->bool:return e.actor==1 and e.target==2 and e.get("virtual_damage",false) and e.get("hp_loss",-1)==0),"通神不吞惯纵的无体力损失伤害记录")
	_ok(not _has(s,Gold.PLAY,-1,-1,Gold.UNREAL),"惯纵每阶段一次")
	_proof(s,"cao-song")

func _seals() -> void:
	var s:=_fixture([30014,3,9,10,214],{},[],[],REV)
	if not _act(s,"seal_give",-1,1):return
	if not _ok(not _has(s,"seal_give",-1,1),"荐杰起手两印不得同一人") or not _act(s,"seal_give",-1,2):return
	var viewed:Array=s.view_for(4).players
	_ok(Seal.HUO in viewed[1].gained_skills and Seal.LIAN in viewed[2].gained_skills and not Seal.YE in viewed[1].gained_skills and not Seal.YE in viewed[2].gained_skills,"两印分别授火计与连环，单印不授业炎")
	_proof(s,"si-ma-hui")

func _commissions() -> void:
	var s:=_fixture([30007,617,3,9,214],{},[],[],REV)
	var found:=0
	for c:Dictionary in s._cards:
		if c.type=="ec_piliche":found+=1
	_ok(found==1 and s.view_for(4).players[0].weapon.get("type")=="ec_piliche","破橹为刘晔实际装备唯一霹雳车")
	_ok(int(s.view_for(4).players[1].daming)==1,"彭羕的 PC 初始达命为一而非三")
	if not _act(s,Com.PLAY,-1,1,Com.DA) or not _act(s,"mandate_card",0):return
	if not _ok(_d(s).actor==1 and not _has(s,"mandate_peer",-1,0) and not _has(s,"mandate_peer",-1,1),"接受者从另外三座指定第三人"):return
	if not _act(s,"mandate_peer",-1,2):return
	_ok(s._players[1].hand.has(0),"达命送出的真实牌在彭羕手里")
	if not _act(s,"mandate_return",8):return
	_ok(8 in s._players[0].hand and s.view_for(3).players[1].daming==2, "第三人回赠同类别的实体牌后达命才加一")
	_proof(s,"liu-ye-and-peng-yang")

func _slander() -> void:
	var s:=_fixture([829,3,9,10,214],{1:[["spade",7,"sha"]]},[],[],REV)
	if not _act(s,Zen.PLAY,-1,1,Zen.ZEN):return
	_ok(_d(s).get("hint","").contains("手牌") and s.view_for(2).decision.is_empty(),"谮构私看不把选择、手牌提示送到第三人")
	if not _act(s,"slander_swap") or not _specific(s,"slander_mark","card_key","sha"):return
	if not _act(s,"end"):return
	for i in 18:
		if _d(s).get("kind")=="play" and _d(s).actor==1:break
		if _has(s,"discard"):
			if not _act(s,"discard"):return
		elif _has(s,"pass"):
			if not _act(s,"pass"):return
		else:break
	var hp_before:=int(s._players[1].hp)
	if not _act(s,"use",4,2):return
	if _d(s).get("kind")=="dodge" and not _act(s,"pass"):return
	_ok(int(s._players[1].hp)==hp_before-1 and "sha" not in s._players[1].get("b4_wu",[]),"第一张真实杀结算后扣一点体力并清除同名诬")
	_proof(s,"qing-he")

func _book() -> void:
	var s:=_fixture([758,3,9,10,214],{0:[["heart",7,"wuzhong"]]},[],[],REV)
	if not _act(s,Book.PLAY,-1,-1,Book.JI) or not _specific(s,"b4_cast","effective","wuzhong"):return
	_ok(s.view_for(4).players[0].jichou==["wuzhong"] and not _has(s,"use",0),"急筹已记录无中生有；手中同名实体牌不能使用")
	if not _act(s,Book.PLAY,-1,-1,Book.JI) or not _act(s,"book_toggle",0) or not _act(s,"book_send") or not _act(s,"book_peer",-1,1):return
	_ok(s._players[1].hand.has(0) and not s._players[0].hand.has(0),"被禁用的同名实体仍可按急筹送给别人")
	_proof(s,"jiang-ji")

func _testimony() -> void:
	var s:=_fixture([3,810,9,10,214],{0:[["spade",7,"sha"]],1:[["heart",4,"chitu"],["diamond",2,"chitu"],["club",3,"chitu"]]},[],[],REV)
	if not _act(s,"use",0,1) or not _act(s,Li.REPLY,-1,-1,Li.CI):return
	if not _act(s,"test_cost",4) or not _act(s,"test_cost",5):return
	if not _ok(not _has(s,"test_done"),"空弃牌堆辞应不能提前按两张支付") or not _act(s,"test_cost",6) or not _act(s,"test_done"):return
	if not _act(s,"test_collect",4) or not _act(s,"test_collect",5) or not _act(s,"test_collect",6) or not _act(s,"test_confirm"):return
	if not _ok(_has(s,"test_give",-1,0) and not _has(s,"test_give",-1,2),"陈笃于回合外分尽一批时必须包含当前人") or not _act(s,"test_give",-1,0):return
	_ok([4,5,6].all(func(i:int)->bool:return i in s._players[0].hand) and int(s._players[1].hp)==int(s._players[1].max_hp),"同批三个实体均入接受者手中，视为闪确实防杀")
	_proof(s,"xing-li-mi")

func _buddhist_and_merit() -> void:
	var s:=_fixture([812,851,3,9,214],{0:[["spade",7,"sha"]]},[],[],REV)
	if not _act(s,"use",0,1):return
	if _d(s).get("kind")=="dodge" and not _act(s,"pass"):return
	var track:=Merit.book(s)
	_ok(0 in track.cards and 1 in track.targets and 1 in track.hurt,"兴马隆记录造成伤害的实体杀、指定角色与实际受伤者")
	_ok(s._has_skill(1,Stupa.FU) and not Stupa.sect(s,1), "笮融不能提前获得任何佛宗分支")
	if not _act(s,Merit.PLAY,-1,1,Merit.FEN) or not _act(s,"merit_look"):return
	_ok(s.view_for(2).decision.is_empty() and _d(s).get("hint","").length()>0, "奋难仅本人能看到重铸候选")
	if not _act(s,"merit_recast",4) or not _act(s,"merit_done"):return
	_ok(4 in s._discard and s._players[1].hand.size()==4, "奋难重铸所选实体，目标收到相同张数")
	_proof(s,"xing-ma-long-and-ze-rong")

func _to_play(s:K,seat:int)->bool:
	for step in 36:
		var d:=_d(s)
		if d.get("kind")=="play" and int(d.actor)==seat:return true
		if _has(s,"pass"):
			if not _act(s,"pass"):return false
		elif _has(s,"discard"):
			if not _act(s,"discard"):return false
		elif _has(s,"end"):
			if not _act(s,"end"):return false
		else:return _ok(false,"unexpected decision "+str(d.get("kind")))
	return _ok(false,"did not reach play of seat "+str(seat))

func _stupa_ward()->void:
	var s:=_fixture([851,3,9,10,214],{0:[["diamond",5,"sha"]],1:[["heart",2,"sha"]]},[],[],REV)
	if not _act(s,"use",0,1):return
	if _has(s,"pass") and not _act(s,"pass"):return
	if not _to_play(s,1):return
	var ye:Array=Stupa.L.pile(s,0,Stupa.YE).duplicate()
	if not _ok(ye.size()==1 and s._cards[ye[0]].suit in ["spade","club"],"浮图：该回合最大伤害来源拿到黑业，而非凭空生成标记"):return
	var before:=int(s._players[0].hp)
	if not _act(s,"use",4,0):return
	if _d(s).get("kind")=="dodge" and not _act(s,"pass"):return
	if not _act(s,"stupa_shield",int(ye[0])):return
	_ok(before==int(s._players[0].hp) and ye[0] in s._discard and Stupa.L.pile(s,0,Stupa.YE).is_empty(),"受到杀的浮图弃去业、实际防住伤害")
	_proof(s,"ze-rong-stored-ward")

func _shangshi_batch()->void:
	var s:=_fixture([161,3,9,10,214],{},[],[1,4,4,4,4],REV)
	if not _act(s,"end"):return
	var dropped:=0
	while _d(s).get("kind")=="discard" and dropped<10:
		if not _act(s,"discard"):return
		dropped+=1
	if not _ok(dropped>=3 and _has(s,"yj4_shang"),"伤逝的补牌窗口在整批手牌弃完后只开一次"):return
	if not _act(s,"yj4_shang"):return
	_ok(s._active!=0 or s._phase!="discard","伤逝所得的牌不能被同一批弃牌追回")
	_proof(s,"zhang-chun-hua-single-discard-batch")
