extends "res://tests/test_original_pc_native_hero_batch04_final_nine.gd"
## Low-frequency and untagged passives in an actual five-seat kernel. No grants by hand.
func _run()->void:
	_geometry4()
	_limits4()
	_chenghao_and_lianhuo()
	_double_ink()
	_slander_second_card()
	_black_and_four_stupa()
	_range_and_capacity()
	_tagged_uses()
	_reactions_and_borrow()
	_lords_and_discard()
	_deaths4()
	_round_and_skill_damage()
	print("PHASE04_TIMING_%s checks=%d cases=%s" % ["PASS" if _failures == 0 else "FAIL", _checks, _proved])
	quit(int(_failures>0))

func _geometry4()->void:
	for variant:Array in [[320,4,1,2],[320,2,2,3],[333,5,2,2],[333,2,1,2]]:
		var s:=_fixture([variant[0],3,9,10,214],{0:[["spade",5,"sha"]]},[],[variant[1],4,4,4,4],REV)
		if not _to_play(s,0):return
		var prefix:String="distance-%s-hp%s"%[variant[0],variant[1]]
		_ok(s._distance(0,2)==int(variant[2]) and s._distance(2,0)==int(variant[3]),prefix+": 方向独立的五人距离")
		_ok(_has(s,"use",0,2)==(int(variant[2])==1),prefix+": 实际无武器杀目标与距离一致")
		_proof(s,prefix)

func _limits4()->void:
	var s:=_fixture([172,3,9,10,214],{},[],[],REV)
	if not _to_play(s,0):return
	var clans:Dictionary={}
	for a:int in 5:clans[s._effective_faction(a)]=true
	_ok(s.view_for(0).players[0].hand_limit==int(s._players[0].hp)+clans.size(),"宗室只计不同势力，不按人数叠加")
	_proof(s,"liu-biao-zongshi")
	s=_fixture([381,3,9,10,214],{},[],[2,4,4,4,4],REV)
	if not _to_play(s,0) or not _act(s,"end"):return
	if not _ok(_d(s).get("kind")=="discard","腹鳞进入弃牌窗口"):return
	_ok(_has(s,"discard",0) and not _has(s,"discard",20) and not _has(s,"discard",21),"本回合摸入的实体牌免弃，原始四张不免弃")
	if not _act(s,"discard",0) or not _act(s,"discard",1):return
	_ok(20 in s._players[0].hand and 21 in s._players[0].hand and s._players[0].hand.size()==4,"弃牌阶段结束时保存两张腹鳞牌")
	_proof(s,"li-yan-fulin")

func _chenghao_and_lianhuo()->void:
	var s:=_fixture([3,384,30014,10,214],{0:[["club",6,"tiesuo"],["heart",4,"sha","fire"]]},[],[],REV)
	if not _act(s,"use",0,1) or not _ok(s._players[1].linked,"铁索接通岑昏") or not _act(s,"use",1,1):return
	if _d(s).get("kind")=="dodge" and not _act(s,"pass"):return
	if not _ok(_events(s,"damage").any(func(e:Dictionary)->bool:return e.get("target")==1 and e.get("nature")=="fire" and e.amount==2),"链祸：非传导火焰伤害由一增至二"):return
	if not _act(s,"seal_look"):return
	var cards:Array=_d(s).get("options",[]).filter(func(o:Dictionary)->bool:return o.action=="seal_select")
	_ok(cards.size()==2 and s.view_for(4).decision.is_empty(),"称好私看，非传导一名横置时观看并分配两张")
	if cards.size()!=2:return
	for o:Dictionary in cards:
		if not _act(s,"seal_select",o.card):return
	if not _act(s,"seal_commit") or not _act(s,"seal_peer",-1,4):return
	_ok(cards.all(func(o:Dictionary)->bool:return o.card in s._players[4].hand),"获分配者收到原来两张牌")
	_proof(s,"chenghao-and-lianhuo")
	s=_fixture([3,30014,9,10,214],{0:[["diamond",4,"sha","fire"]]},[],[],REV)
	var hp:=int(s._players[1].hp)
	if not _act(s,"use",0,1):return
	if _d(s).get("kind")=="dodge" and not _act(s,"pass"):return
	_ok(s._players[1].hp==hp and _emitted(s,"damage_prevented",Seal.YIN),"隐士：无印无防具时防止属性伤害")
	_proof(s,"si-ma-hui-yinshi")

func _double_ink()->void:
	var s:=_fixture([851,3,9,10,214],{0:[["heart",5,"sha"],["heart",7,"tao"]]},[["club",8,"chitu"],["diamond",6,"chitu"],["club",4,"chitu"],["diamond",7,"chitu"]],[2,4,4,4,4],REV)
	if not _act(s,"use",0,1):return
	if _d(s).get("kind")=="dodge" and not _act(s,"pass"):return
	if not _act(s,"use",1,0) or not _act(s,"end") or not _to_play(s,0):return
	var pile:Array=Stupa.L.pile(s,0,Stupa.YE).duplicate()
	if not _ok(pile.size()==2 and Stupa.colour_ids(s,0,"red").size()==1 and Stupa.colour_ids(s,0,"black").size()==1,"浮图分别按本回合伤害和回复统计取得红黑业"):return
	if not _act(s,Stupa.PLAY,-1,-1,Stupa.JING):return
	_ok(not _has(s,"stupa_both") and _has(s,"stupa_red") and _has(s,"stupa_black"),"红黑一比一不足背水所需的分别大于一")
	var cap:=int(s._players[3].max_hp)
	if not _act(s,"stupa_red") or not _act(s,"stupa_target",-1,3):return
	_ok(s._players[3].max_hp==cap+1 and s._has_skill(0,Stupa.RED) and not s._has_skill(0,Stupa.FU) and not s._has_skill(0,Stupa.BLACK),"净土红支提升上限、以红佛宗替代浮图，不能预获其他分支")
	_proof(s,"jingtu-red-and-fozong")

func _slander_second_card()->void:
	var s:=_fixture([829,3,9,10,214],{1:[["spade",7,"sha"],["club",5,"chitu"]]},[],[],REV)
	if not _act(s,Zen.PLAY,-1,1,Zen.ZEN) or not _act(s,"slander_swap") or not _specific(s,"slander_mark","card_key","sha"):return
	if not _act(s,"end") or not _to_play(s,1):return
	var hp:=int(s._players[1].hp)
	if not _act(s,"use",5,1) or not _act(s,"use",4,2):return
	if _d(s).get("kind")=="dodge" and not _act(s,"pass"):return
	_ok(s._players[1].hp==hp and "sha" in s._players[1].get("b4_wu",[]),"先用不匹配装备，再用同名杀，不追扣体力或清除诬")
	_proof(s,"slander-second-does-not-retroactively-trigger")

func _black_and_four_stupa()->void:
	for both:bool in [false,true]:
		var tail:Array=[]
		for i in 46:tail.append(["club" if i%2==0 else "diamond",4,"chitu"])
		var s:=_fixture([851,3,9,10,214],{0:[["heart",5,"sha"],["heart",7,"tao"],["heart",9,"sha"],["heart",8,"tao"]]},tail,[2,4,4,4,4],REV)
		for epoch in (2 if both else 1):
			if not _act(s,"use",2*epoch,1):return
			if _d(s).get("kind")=="dodge" and not _act(s,"pass"):return
			if not _act(s,"use",2*epoch+1,0) or not _act(s,"end"):return
			while _d(s).get("kind")=="discard":
				var spare:Array=_d(s).options.filter(func(o:Dictionary)->bool:return int(o.card)>3 and o.action=="discard")
				if spare.is_empty() or not _act(s,"discard",spare[0].card):return
			if not _to_play(s,0):return
		var black:=Stupa.colour_ids(s,0,"black").size()
		var red:=Stupa.colour_ids(s,0,"red").size()
		if not _ok(black==red and black==(2 if both else 1), "净土真实回合取得相应数量的两色业") or not _act(s,Stupa.PLAY,-1,-1,Stupa.JING):return
		if not _act(s,"stupa_both" if both else "stupa_black") or not _act(s,"stupa_target",-1,3):return
		if both and not _act(s,"stupa_target",-1,4):return
		var key:=Stupa.BOTH if both else Stupa.BLACK
		var cap:int=s.view_for(0).players[0].hand_limit
		var count:=0
		for id:int in s._players[0].hand:
			if both or s._cards[id].suit in ["spade","club"]:count+=1
		_ok(s._has_skill(0,key) and not s._has_skill(0,Stupa.FU) and cap==int(s._players[0].hp)+count, "佛宗黑/双色授技，真实手牌上限只排除相应颜色")
		_proof(s,"fozong-both" if both else "fozong-black")

func _range_and_capacity()->void:
	var s:=_fixture([338,3,14,10,214],{2:[["diamond",6,"sha"]]},[],[],REV)
	if not _to_play(s,2):return
	_ok(s._effective_faction(2)=="吴" and s._distance(2,4)==2 and s._distance(0,4)==1 and _has(s,"use",8,4),"诏缚：吴将确实可选择超出自身距离、在主公邻位的目标")
	_proof(s,"sun-xiu-zhaofu")
	s=_fixture([383,3,9,10,214],{},[],[1,4,4,4,4],REV)
	if not _to_play(s,0):return
	var camps:Dictionary={}
	for seat:int in 5:camps[s._effective_faction(seat)]=true
	var base:=int(Roster.profile("pc_hero_383").get("hp",0))
	_ok(base>0 and s._players[0].max_hp==base+1+camps.size() and s._players[0].hp==1+camps.size(),"宗祚：开局按不同在场势力加上限与体力")
	_ok(_has(s,"pc_native_sp4_challenge_play",-1,1,"yj_zhige") and not _has(s,"pc_native_sp4_challenge_play",-1,2,"yj_zhige"),"止戈以对方攻击范围可达发动者为条件")
	_proof(s,"liu-yu-zhige-zongzuo")
	s=_fixture([30001,3,9,10,214],{0:[["heart",6,"sha"],["spade",1,"wuzhong"]]},[],[],REV)
	if not _to_play(s,0):return
	_ok(s.view_for(0).players[0].hand_limit==int(s._players[0].hp)+5,"羽化：手中五张非基本牌不占基本手牌额度")
	_proof(s,"zhuge-guo-yuhua")

func _tagged_uses()->void:
	var s:=_fixture([330,3,9,10,214],{0:[["club",2,"chitu"],["club",7,"bagua"]]},[],[],REV)
	if not _to_play(s,0) or not _act(s,"use",0,0) or not _act(s,"use",1,0):return
	var old:int=s._players[0].hand.size()
	if not _act(s,"yj4_draw"):return
	_ok(s._players[0].hand.size()==old+1 and _emitted(s,"skill","yj_jianying"),"渐营：相邻同花色的两次真实使用只奖励一次摸牌")
	_proof(s,"ju-shou-jianying")
	s=_fixture([337,3,9,10,214],{0:[["heart",5,"shan"]]},[],[1,4,4,4,4],REV)
	if not _to_play(s,0):return
	var op:=_find(s,"use",0,1,"yj_shizhi")
	if not _ok(not op.is_empty() and op.effective=="sha" and String(op.get("nature","")).is_empty(),"矢志：1体力的闪只能作普通杀使用") or not _act(s,"use",0,1,"yj_shizhi"):return
	if _d(s).get("kind")=="dodge" and not _act(s,"pass"):return
	_ok(0 in s._discard and _events(s,"damage").any(func(e:Dictionary)->bool:return e.target==1 and e.card=="sha"),"矢志实体流转并实际造成杀伤害")
	_proof(s,"zhang-ni-shizhi")

func _ready(s:K,action:String)->bool:
	for i in 26:
		if _has(s,action):return true
		if _has(s,"pass"):
			if not _act(s,"pass"):return false
		elif _has(s,"discard"):
			if not _act(s,"discard"):return false
		else:break
	return _ok(false,"never offered "+action+"; reached "+str(_d(s).get("kind"))+"/"+str(_d(s).get("stage")))

func _reactions_and_borrow()->void:
	var s:=_fixture([335,3,9,10,214],{1:[["heart",3,"sha","fire"]]},[],[],REV)
	if not _to_play(s,0) or not _act(s,"pc_lord_request",0,1,"yj_qinwang") or not _act(s,"respond",4):return
	if _d(s).get("kind")=="dodge" and not _act(s,"pass"):return
	_ok(_events(s,"use").any(func(e:Dictionary)->bool:return e.get("actor")==0 and e.get("provider")==1 and e.get("nature")=="fire") and 0 in s._discard and 4 in s._discard and s._players[1].hand.size()==4,"勤王弃自己一张、蜀将打出实体火杀，奖励由供杀者摸")
	_proof(s,"liu-chen-qinwang")
	s=_fixture([3,342,9,10,214],{0:[["heart",5,"sha"]]},[],[],REV)
	# Spend three ordinary equipment cards to keep the turn player below all other hands after Shifei's draw.
	for id in [1,2,3]:
		if not _act(s,"use",id,0):return
	var hp:=int(s._players[1].hp)
	if not _act(s,"use",0,1) or not _act(s,"pc_native_yj4_shifei_reply"):return
	if not _ready(s,"yj4_ord_leader") or not _act(s,"yj4_ord_leader",-1,2) or not _act(s,"yj4_ord_strip",-1,2):return
	_ok(hp==int(s._players[1].hp) and s._players[2].hand.size()==3 and _emitted(s,"skill","yj_shifei"),"饰非：当前人先摸，另选最高者并实弃一张，然后视为闪")
	_proof(s,"guo-tu-shi-fei")
	s=_fixture([808,829,9,10,214],{0:[["heart",6,"sha"]],1:[["diamond",2,"shan"]]},[],[],REV)
	var before:=int(s._players[1].hp)
	if not _to_play(s,0) or not _act(s,"use",0,1):return
	# Feili prevention is a separate optional skill, not a dodge response.
	if _has(s,"pass") and _d(s).get("kind")!= "play" and not _act(s,"pass"):return
	_ok(4 in s._players[1].hand and s._players[1].hp==before-1,"烈妒：女性即使持有闪也不能响应，独立防伤技可以放弃")
	_proof(s,"jia-nan-feng-liedu")

func _lords_and_discard()->void:
	var s:=_fixture([802,320,3,9,214],{},[],[],REV)
	if not _to_play(s,0) or not _act(s,"end") or not _ready(s,"sp4_court_collect"):return
	var own:=s._players[0].hand.size() as int
	var other2:Array=s._players[2].hand.duplicate()
	if not _act(s,"sp4_court_collect"):return
	_ok(s._players[0].hand.size()==own+2 and _events(s,"skill_taken").filter(func(e:Dictionary)->bool:return e.get("skill")=="jsrg_julian").size()==2,"聚敛实得群势力公孙瓒、华雄各一张牌")
	_ok(s._players[2].hand==other2,"聚敛不会拿蜀势力座位的手牌")
	_proof(s,"liu-hong-julian")
	s=_fixture([385,3,9,10,214],{0:[["heart",4,"chitu"],["spade",5,"chitu"],["club",3,"chitu"]]},[],[3,4,4,4,4],REV)
	if not _to_play(s,0) or not _act(s,"end"):return
	for id in [0,1,2]:
		if not _act(s,"discard",id):return
	if not _act(s,"yj4_ruler_heal"):return
	_ok(s._players[0].hp==4 and _emitted(s,"skill","yj_guizao"),"瑰藻：三张花色各异的弃牌在阶段结束时换来回复")
	_proof(s,"sun-zi-liu-fang-guizao")
	s=_fixture([614,3,9,10,214],{},[],[3,4,4,4,4],REV)
	if not _act(s,"sp4_ming_take"):return
	if not _to_play(s,0) or not _act(s,"end") or not _ready(s,"sp4_jing_peer") or not _act(s,"sp4_jing_peer",-1,1):return
	_ok(_emitted(s,"skill","sp4_jingzhong") and s._players[0].get("sp4_jing_turns",{}).has("1"),"敬重：真实弃牌至少两张黑色后指定下回合的受监角色")
	_proof(s,"ruan-hui-jingzhong")

func _deaths4()->void:
	var s:=_fixture([3,168,30006,9,214],{0:[["spade",5,"sha"]]},[],[4,1,3,2,4],REV)
	var tao_cap:=int(s._players[2].max_hp)
	var tao_hand:=s._players[2].hand.size() as int
	if not _act(s,"use",0,1) or not _ready(s,"yj4_zhui"):return
	_ok(s._players[2].max_hp==1 and s._players[2].hand.size()==tao_hand+tao_cap-1,"招祸在其他人濒死时将上限降为一，并按实际减少量摸牌")
	_ok(not _has(s,"yj4_zhui",-1,0),"追忆不可选杀人者")
	if not _act(s,"yj4_zhui",-1,3):return
	_ok(s._players[3].hp==3 and s._players[3].hand.size()==7,"追忆指定角色实际摸三、回复一")
	_proof(s,"tao-qian-and-bu-lian-shi")
	s=_fixture([3,804,9,10,214],{0:[["spade",5,"sha"]]},[],[4,1,4,4,4],REV)
	if not _act(s,"use",0,1):return
	for i in 10:
		if s.view_for(4).players[0].get("yanhuo_aura",false):break
		if not _has(s,"pass") or not _act(s,"pass"):break
	_ok(not s._players[1].alive and _events(s,"aura_started").any(func(e:Dictionary)->bool:return e.get("native_id")==10022 and e.get("source_skill")=="jsrg_yanhuo"),"起何进阵亡后建立全场光环，原生辅助技能编号10022")
	_proof(s,"he-jin-yanhuo")

func _round_and_skill_damage()->void:
	var s:=_fixture([849,320,9,10,214],{},[],[],REV)
	if not _ready(s,"sp4_campaign_mark") or not _act(s,"sp4_campaign_mark",-1,2) or not _to_play(s,1):return
	var start:=int(s._players[2].hp)
	if not _act(s,"pc_native_sp4_round_campaign_play",-1,2,"sp4_luannian") or not _act(s,"sp4_campaign_card",4):return
	_ok(s._players[2].hp==start-1 and 4 in s._discard and not _has(s,"pc_native_sp4_round_campaign_play",-1,2,"sp4_luannian"),"乱年：群角色当轮首次付一张，对雄争标记角色造成一点，每阶段一次")
	if not _act(s,"end") or not _to_play(s,4):return
	if not _act(s,"pc_native_sp4_round_campaign_play",-1,2,"sp4_luannian") or not _act(s,"sp4_campaign_card",16):return
	_ok(s._players[2].hp==start-1 and 16 in s._players[4].hand,"同轮第二位群角色选一张尚未扣牌或伤害")
	if not _act(s,"sp4_campaign_card",17):return
	_ok(s._players[2].hp==start-2 and 16 in s._discard and 17 in s._discard,"第二次足额弃二才结算")
	_proof(s,"luan-nian-round-price")
	s=_fixture([615,786,9,10,214],{0:[["club",5,"tiesuo"]]},[],[],REV)
	if not _to_play(s,0) or not _act(s,"use",0,1) or not _act(s,"pc_native_sp4_command_play",-1,-1,"sp4_duansuo"):return
	var hp:=int(s._players[1].hp)
	if not _act(s,"sp4_toggle",-1,1) or not _act(s,"sp4_commit"):return
	if not _ok(s._players[1].hp==hp-1 and not s._players[1].linked,"断索先解连环，再由该技能造成火焰伤害"):return
	var old:=s._players[1].hand.size() as int
	if not _act(s,"sp4_wang_draw"):return
	_ok(s._players[1].hand.size()==old+1 and _events(s,"skills_disabled").any(func(e:Dictionary)->bool:return e.get("skill")=="sp4_wangzhuan" and e.target==0),"妄专对非牌伤害触发；摸一张且禁用当前角色非锁定技")
	_proof(s,"duansuo-and-wangzhuan")
