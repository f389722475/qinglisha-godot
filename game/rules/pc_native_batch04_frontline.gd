extends RefCounted
## 原生PC: 伏皇后、吴懿、周仓、程普、霍峻。额外目标不是另一次用牌；每张杀保留自己的材料、伤害记录与响应窗口。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const Classic := preload("res://rules/pc_native_sp4_classics.gd")
const Pin := preload("res://rules/pc_native_pindian.gd")
const Src := preload("res://rules/pc_native_batch04_sha_windows.gd")
const Cap := preload("res://rules/pc_native_divine_awakening_rules.gd")
const View := preload("res://rules/pc_native_yijiang_contests.gd")
const Gear := preload("res://rules/military_equipment.gd")
const FRAME := "b4_frontline"
const ASK := "pc_native_yj4_frontline_choice"
const PLAY := "pc_native_sp4_frontline_play"
const ZHUI := "yj_zhuikong"
const QIU := "yj_qiuyuan"
const BEN := "yj_benxi"
const ZHONG := "yj_zhongyong"
const HUO := "yj_lihuo"
const CHUN := "yj_chunlao"
const SIDAI := "sp4_cidai"
const JIE := "sp4_jieyu"
const BREW := "醇"

static func live(sim,a:int)->bool:
	return a>=0 and a<sim._players.size() and sim._present(a)

static func has(sim,a:int,key:String)->bool:
	return live(sim,a) and sim._has_skill(a,key)

static func _stamp(f:Dictionary,tag:String)->bool:
	if f.get(tag,false):return false
	f[tag]=true
	return true

static func _physical(sim,a:int,id:int)->String:
	return "sha" if not View.forced(sim,a,id).is_empty() else String(sim._cards[id].type)

static func _hand(sim,a:int,name:String)->Array:
	return G.transferable(sim,a,true).filter(func(id:int)->bool:return _physical(sim,a,id)==name)

static func _basics(sim,a:int)->Array:
	return sim._players[a].hand.filter(func(id:int)->bool:return F.Cat.category(String(sim._cards[id].type))==0)

static func distance_delta(sim,a:int)->int:
	if not has(sim,a,BEN) or a!=sim._active:return 0
	return -int(sim._hero_turn.get("b4_ben_uses",0))

static func pierced(sim,a:int)->bool:
	if a!=sim._active or not has(sim,a,BEN):return false
	return L.seats(sim,a,false).all(func(t:int)->bool:return sim._distance(a,t)==1)

static func fixed_one(sim,a:int,t:int)->bool:
	return a>=0 and t>=0 and int(sim._players[a].get("b4_zhui_near",{}).get(str(t),-1))==sim._turn

static func permits(sim,a:int,t:int)->bool:
	return a<0 or t<0 or a==t or int(sim._players[a].get("b4_zhui_bar",-1))!=sim._turn

static func turn_open(sim,t:int)->bool:
	for a:int in L.seats(sim,t,false):
		if not has(sim,a,ZHUI) or int(sim._players[a].get("b4_zhui_turn",-1))==sim._turn:continue
		sim._players[a].b4_zhui_turn=sim._turn
		if int(sim._players[a].hp)>=int(sim._players[a].max_hp) or not Pin._eligible(sim,a,t):continue
		F.start(sim,FRAME,a,ZHUI,"compare",{"peer":t})
		return true
	return false

static func compared(sim,f:Dictionary,win:int)->void:
	if f.effect!=ZHUI:return
	var a:=int(f.source)
	var t:=int(f.target)
	if win==a:sim._players[t].b4_zhui_bar=sim._turn
	else:
		var marks:Dictionary=sim._players[t].get("b4_zhui_near",{})
		marks[str(a)]=sim._turn
		sim._players[t].b4_zhui_near=marks

static func _can_target(sim,a:int,t:int)->bool:
	return a!=t and live(sim,a) and live(sim,t) and sim._native_target_allowed(a,t,"sha") and not sim._native_blocked_target(t,"sha")

static func _addable(sim,card:Dictionary,range_required:bool)->Array:
	var a:=int(card.source)
	return L.seats(sim,a,false).filter(func(t:int)->bool:
		return t not in card.sha_targets and _can_target(sim,a,t) and sim._native_target_allowed(a,t,"sha",bool(card.get("black",false))) and (not card.has("sp4_luan_first") or t in card.sp4_luan_first) and (not range_required or sim._sha_in_range(a,t,sim._equipment(a,"weapon"))))

static func announce(sim,card:Dictionary)->bool:
	var a:=int(card.source)
	if not live(sim,a):return false
	if sim._native_batch05() and has(sim,a,sim.Van18.HUO) and String(card.get("nature","")).is_empty() and _stamp(card,"j18_fire_offer") and sim._native_sha_nature(a,"fire")=="fire":
		F.start(sim,FRAME,a,sim.Van18.HUO,"fire",{"ref":int(card.id)});return true
	if has(sim,a,HUO) and String(card.get("nature","")).is_empty() and _stamp(card,"b4_huo_offer") and sim._native_sha_nature(a,"fire")=="fire":
		F.start(sim,FRAME,a,HUO,"fire",{"ref":int(card.id)})
		return true
	for key:String in [BEN,HUO]:
		if not _stamp(card,"b4_extra_"+key):continue
		if (key==BEN and not pierced(sim,a)) or (key==HUO and (not has(sim,a,HUO) or card.get("nature","")!="fire")):continue
		if _addable(sim,card,true).is_empty():continue
		F.start(sim,FRAME,a,key,"extra",{"ref":int(card.id)})
		return true
	return false

static func designated(sim,card:Dictionary,t:int)->bool:
	if not live(sim,t):return false
	var a:=int(card.source)
	if has(sim,t,QIU) and _stamp(card,"b4_qiu_"+str(t)) and not _addable(sim,card,false).is_empty():
		F.start(sim,FRAME,t,QIU,"helper",{"ref":int(card.id),"caster":a})
		return true
	if card.get("b4_cidai_shan",false) and _stamp(card,"b4_cidai_"+str(t)):
		F.start(sim,FRAME,t,SIDAI,"toll",{"ref":int(card.id)})
		return true
	return false

static func _note_jie(sim,card:Dictionary,targets:Array)->void:
	if card.get("delay_resolution",false):return
	var a:=int(card.get("source",-1))
	if a<0 or (card.effect!="sha" and F.C.card_name(String(card.effect)) not in Classic.DAMAGE_NAMES):return
	for t:int in targets:
		if t!=a and has(sim,t,JIE) and _stamp(card,"b4_jie_seen_"+str(t)):
			sim._players[t].b4_jie_hits=int(sim._players[t].get("b4_jie_hits",0))+1

static func trick_targets(sim,card:Dictionary)->void:
	if card.effect!="sha":_note_jie(sim,card,sim._native_declared_targets(card))

static func sha_target(sim,card:Dictionary,t:int)->bool:
	_note_jie(sim,card,[t])
	return designated(sim,card,t)

static func observe(sim,kind:String,e:Dictionary)->void:
	var a:=int(e.get("actor",-1))
	if F.is_use(kind,e) and a==sim._active and has(sim,a,BEN):sim._hero_turn.b4_ben_uses=int(sim._hero_turn.get("b4_ben_uses",0))+1
	if kind!="respond" or e.get("card","")!="shan":return
	# The final successful response (not a previous target's dodge or Bagua's judgment card).
	for i in range(sim._frames.size()-1,-1,-1):
		var f:Dictionary=sim._frames[i]
		if f.kind!="card":continue
		if f.get("effect")=="sha" and int(f.get("target",-1))==a and f.has("sha_targets"):
			var ids:Array=[]
			for face:Dictionary in sim._revealed_materials(e):
				if int(face.get("id",-1))>=0:ids.append(int(face.id))
			f.b4_dodge_receipt={"t":a,"index":int(f.index),"ids":ids}
			if sim._native_batch05():sim.Van18.dodge(sim,f,a,ids)
		break

static func dodged(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	var t:=int(f.target)
	var row:Dictionary=f.get("b4_dodge_receipt",{})
	f.erase("b4_dodge_receipt")
	if not has(sim,a,ZHONG) or a!=sim._active or sim._phase!="play" or row.get("t",-1)!=t or row.get("index",-1)!=f.index:return false
	var ids:Array=row.ids.filter(func(id:int)->bool:return id in sim._discard)
	if ids.is_empty():return false
	f.step="b4_front_dodged"
	F.start(sim,FRAME,a,ZHONG,"reward",{"foe":t,"ids":ids})
	return true

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if not has(sim,a,SIDAI) or sim._players[a].get("b4_cidai_spent",false) or sim._native_no_more_uses(a) or sim._native_sha_forbidden(a):return
	var ids:=_basics(sim,a)
	if ids.is_empty() or not ids.all(func(id:int)->bool:return sim._native_material_allowed(a,id)):return
	var weapon:String=sim._equipment(a,"weapon")
	var eligible:Array[int]=[]
	for t:int in L.seats(sim,a,false):
		var use:Dictionary=sim._opt("use",-1,t,"sha",SIDAI)
		use.materials=ids
		if sim._native_play_allowed(a,use) and sim._native_free_sha(a,t,weapon) and sim._sha_in_range(a,t,weapon):
			opts.append(sim._opt(PLAY,-1,t,SIDAI,SIDAI))
			eligible.append(t)
	# CiDai.getMagicCardParams (79–105) flags whether the transform consumes
	# every physical hand card. Sha.isTriggerFangTianHuaJi (35–73) and
	# getMaxTargetCnt (166–173) grant two extra targets only in that case.
	if not sim._native_104_skill_cast_rules() or weapon!="fangtian" or ids.size()!=sim._players[a].hand.size():
		return
	for i in eligible.size():
		for j in range(i+1,eligible.size()):
			_append_cidai_targets(sim,opts,[eligible[i],eligible[j]])
			for k in range(j+1,eligible.size()):
				_append_cidai_targets(sim,opts,[eligible[i],eligible[j],eligible[k]])

static func _append_cidai_targets(sim,opts:Array[Dictionary],targets:Array)->void:
	var op:Dictionary=sim._opt(PLAY,-1,int(targets[0]),SIDAI,SIDAI)
	op.targets=targets
	for target:int in targets.slice(1):
		op.id+=":%d"%target
	opts.append(op)

static func attack(sim,a:int,t:int,targets:Array=[])->void:
	var ids:=_basics(sim,a)
	if ids.is_empty():return
	var shan:=ids.any(func(id:int)->bool:return _physical(sim,a,id)=="shan")
	var tao:=ids.any(func(id:int)->bool:return _physical(sim,a,id)=="tao")
	sim._players[a].b4_cidai_spent=true
	L.skill(sim,a,SIDAI)
	Gear.begin_sha(sim,a,t,ids,SIDAI,true,targets if sim._native_104_skill_cast_rules() else [],false,0,"",-1,{"b4_cidai_shan":shan,"b4_cidai_tao":tao,"sp4_virtual_sha":true})

static func after_damage(sim,f:Dictionary)->bool:
	if not f.has("sp4_sha_ref") or not _stamp(f,"b4_cidai_after"):return false
	var card:=Src._frame(sim,int(f.sp4_sha_ref))
	var t:=int(f.target)
	if card.get("b4_cidai_tao",false) and live(sim,t):
		Cap.max_hp(sim,t,-1,SIDAI,int(f.source))
		return true
	return false

static func finished(sim,f:Dictionary)->void:
	if f.get("b4_huo_changed",false) and int(f.get("sp4_dealt",0))>0 and live(sim,int(f.source)):
		F.L.CV.lose_hp(sim,int(f.source),1,HUO)

static func end_phase(sim,a:int)->bool:
	for key:String in [CHUN,JIE]:
		if not has(sim,a,key) or sim._hero_turn.get("b4_end_"+key,-1)==F.epoch(sim):continue
		sim._hero_turn["b4_end_"+key]=F.epoch(sim)
		if key==CHUN:
			if not L.pile(sim,a,BREW).is_empty() or _hand(sim,a,"sha").is_empty():continue
			F.start(sim,FRAME,a,key,"brew",{"picked":[]})
		else:
			if not sim._discard.any(func(id:int)->bool:return String(sim._cards[id].type) in ["sha","shan","tao","jiu"]):continue
			F.start(sim,FRAME,a,key,"stock")
		return true
	return false

static func dying(sim,f:Dictionary,t:int)->bool:
	if not live(sim,t) or int(sim._players[t].hp)>0 or not sim._native_target_allowed(t,t,"jiu") or sim._native_no_more_uses(t):return false
	for a:int in L.seats(sim,sim._active):
		if not has(sim,a,CHUN) or L.pile(sim,a,BREW).is_empty() or a in f.get("b4_brew_declined",[]):continue
		F.start(sim,FRAME,a,CHUN,"save",{"ref":int(f.id),"peer":t})
		return true
	return false

static func cleanup(sim,a:int)->void:
	var pile:=L.pile(sim,a,BREW)
	for id:int in pile.duplicate():pile.erase(id);sim._to_discard(id)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	var card:=Src._frame(sim,int(f.get("ref",-1)))
	if not live(sim,a):
		F.close(sim)
		return
	var opts:Array[Dictionary]=[]
	var who:=a
	var optional:=true
	var hint:=""
	match String(f.step):
		"compare":opts.append(F.choice(sim,f,"yj4_front_pin","惴恐：与当前回合角色拼点",-1,t));hint="惴恐"
		"fire":opts.append(F.choice(sim,f,"yj4_front_fire","疬火：将普通杀改为火杀"));hint="本火杀每造成2点伤害，失去1点体力" if f.effect=="jie5_lihuo" else "此杀造成过伤害则失去1点体力"
		"extra","helper":
			if card.is_empty():
				F.close(sim)
				return
			for seat:int in _addable(sim,card,f.step=="extra"):opts.append(F.peer_option(sim,f,"yj4_front_peer",seat))
			hint="求援：选择协助者" if f.step=="helper" else "可以额外指定一名杀的目标"
		"aid":
			if card.is_empty() or not live(sim,t):
				F.close(sim)
				return
			who=t
			optional=false
			var cards:Array=_hand(sim,t,"shan")
			if f.effect=="jie5_qiuyuan":cards=G.transferable(sim,t,true).filter(func(id:int)->bool:return F.Cat.category(_physical(sim,t,id))==0 and _physical(sim,t,id)!="sha")
			for id:int in cards:opts.append(F.card_option(sim,f,"yj4_front_give",id))
			opts.append(F.choice(sim,f,"yj4_front_join","成为此杀的额外目标",-1,a))
			hint="求援：交一张杀以外的基本牌，或也成为目标" if f.effect=="jie5_qiuyuan" else "求援：交一张闪，或成为额外目标"
		"toll":
			for id:int in F.payables(sim,a):
				if G.AE.payable(sim,a,id) and F.Cat.category(_physical(sim,a,id))==0:opts.append(F.card_option(sim,f,"sp4_front_toll",id))
			opts.append(F.choice(sim,f,"sp4_front_silent","不弃牌，不能响应此杀"))
			optional=false
			hint="伺怠：弃置一张基本牌方可响应"
		"reward":
			for seat:int in L.seats(sim,a):
				if seat!=int(f.foe):opts.append(F.peer_option(sim,f,"yj4_front_reward",seat))
			hint="忠勇：将刚抵消此杀的闪交给一名角色"
		"again":
			t=int(f.foe)
			if _can_target(sim,a,t):
				for source:Dictionary in sim._native_sp_timed_sha_options(a,t):
					var op:Dictionary=source.duplicate()
					op.route=source
					op.action="yj4_front_again"
					op.label="忠勇：对原目标使用杀"
					opts.append(op)
			hint="忠勇"
		"brew":
			var available:=_hand(sim,a,"sha")
			for id:int in available:
				var op:=F.card_option(sim,f,"yj4_front_brew",id)
				op.selected=id in f.picked
				opts.append(op)
			if not f.picked.is_empty():opts.append(F.choice(sim,f,"yj4_front_store","置为醇"))
			hint="醇醪：将任意张手牌中的杀置于武将牌上"
		"save":
			for id:int in L.pile(sim,a,BREW):opts.append(F.card_option(sim,f,"yj4_front_wine",id))
			hint="醇醪：移去一张醇，视为濒死者使用酒"
		"stock":
			opts.append(F.choice(sim,f,"sp4_front_stock","竭御：从弃牌堆随机补充不同牌名的基本牌"))
			hint="竭御：至多 %d 种牌名"%maxi(1,3-int(sim._players[a].get("b4_jie_hits",0)))
	F.ask(sim,f,who,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var t:=int(o.target)
	var id:=int(o.card)
	var source:=int(f.source)
	var card:=Src._frame(sim,int(f.get("ref",-1)))
	match String(o.action):
		"pass":
			if f.step=="save" and not card.is_empty():
				var declined:Array=card.get("b4_brew_declined",[])
				declined.append(a)
				card.b4_brew_declined=declined
			F.close(sim)
		"yj4_front_pin":
			F.close(sim)
			L.skill(sim,a,ZHUI)
			sim._native_sp_compare_start(a,a,int(f.peer),ZHUI)
		"yj4_front_fire":
			F.close(sim)
			if not card.is_empty():
				card.nature="fire"
				if f.effect==HUO:card.b4_huo_changed=true
				else:card.j18_huo_shown=true
				L.skill(sim,a,String(f.effect))
		"yj4_front_peer":
			if f.step=="helper":
				L.skill(sim,a,String(f.effect))
				f.peer=t
				f.step="aid"
			else:
				F.close(sim)
				if not card.is_empty() and t not in card.sha_targets:
					card.sha_targets.append(t)
					if card.has("used"):card.used.targets=card.sha_targets.duplicate()
					L.skill(sim,a,String(f.effect))
		"yj4_front_give":
			F.close(sim)
			G.send(sim,a,source,[id],String(f.effect))
		"yj4_front_join":
			F.close(sim)
			if not card.is_empty() and a not in card.sha_targets:
				card.sha_targets.append(a)
				if f.effect=="jie5_qiuyuan" and card.has("used"):card.used.targets=card.sha_targets.duplicate()
				sim._emit("target_added",{"actor":source,"target":a,"skill":f.effect,"card":"sha"})
		"sp4_front_toll":F.close(sim);sim._discard_held(a,id,SIDAI)
		"sp4_front_silent":
			F.close(sim)
			if not card.is_empty():
				var blocked:Array=card.get("b4_cidai_blocked",[])
				blocked.append(a)
				card.b4_cidai_blocked=blocked
		"yj4_front_reward":
			L.skill(sim,a,ZHONG)
			var moved:=Deck.gain(sim,t,f.ids,ZHONG,true)
			if moved>0 and t!=a:f.step="again"
			else:F.close(sim)
		"yj4_front_again":F.close(sim);sim._native_sp_timed_sha(a,int(f.foe),o.route)
		"yj4_front_brew":
			if id in f.picked:f.picked.erase(id)
			else:f.picked.append(id)
		"yj4_front_store":
			F.close(sim)
			if sim._native_batch05() and sim._has_skill(a,sim.Van18.HUO):sim._emit("skill",{"actor":a,"skill":CHUN,"native_sound_time":1})
			else:L.skill(sim,a,CHUN)
			var ids:Array[int]=[]
			sim._native_move_begin(a)
			for n:int in f.picked:
				if n in _hand(sim,a,"sha"):
					sim._take(a,n,true)
					ids.append(n)
			L._assign(sim,a,BREW,ids)
			sim._native_move_end()
			L.pile_changed(sim,true)
			sim._emit("general_store",{"actor":a,"skill":CHUN,"pile":BREW,"shown_cards":Deck.faces(sim,ids)})
		"yj4_front_wine":
			t=int(f.peer)
			F.close(sim)
			if id not in L.pile(sim,a,BREW) or not live(sim,t):return
			L.pile(sim,a,BREW).erase(id)
			sim._to_discard(id)
			L.pile_changed(sim,false)
			if sim._native_batch05() and sim._has_skill(a,sim.Van18.HUO):sim._emit("skill",{"actor":a,"skill":CHUN,"native_sound_time":2})
			else:L.skill(sim,a,CHUN)
			sim._new_frame("card",{"source":t,"target":t,"effect":"jiu","material":-1,"wine_rescue":true})
			sim._emit("use",{"actor":t,"target":t,"card":"jiu","virtual":true,"materials":[],"skill_owner":a,"skill_form":CHUN,"wine_rescue":true})
		"sp4_front_stock":
			F.close(sim)
			var n:=maxi(1,3-int(sim._players[a].get("b4_jie_hits",0)))
			sim._players[a].b4_jie_hits=0
			L.skill(sim,a,JIE)
			var pool:Dictionary={}
			for k:int in sim._discard:
				var name:=String(sim._cards[k].type)
				if name in ["sha","shan","tao","jiu"]:
					if not pool.has(name):pool[name]=[]
					pool[name].append(k)
			var names:Array=pool.keys()
			var ids:Array=[]
			while not names.is_empty() and ids.size()<n:
				var kind:=String(names.pop_at(sim._rng.pick(names.size())))
				ids.append(pool[kind][sim._rng.pick(pool[kind].size())])
			Deck.gain(sim,a,ids,JIE,true)
