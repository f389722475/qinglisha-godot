extends RefCounted
## 4.6.1.0: 巧说/纵适、谮毁/骄矜、阻进/节谏、矫诏/殚心。修改真实用牌帧，不再次支付或重新宣告该牌。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const T := preload("res://rules/pc_native_sp_targets_rules.gd")
const Compare := preload("res://rules/pc_native_pindian.gd")
const FRAME := "b4_designations"
const ASK := "pc_native_yj4_designate_ask"
const PLAY := "pc_native_yj4_designate_play"
const QIAO := "yj_qiaoshui"
const ZONG := "yj_zongshi_jianyong"
const ZEN := "yj_zenhui"
const JIN := "yj_jiaojin"
const ZU := "sp4_zujin"
const JIAN := "sp4_jiejian"
const ZHAO := "yj_jiaozhao"
const DAN := "yj_danxin"
const DECLARE_BASICS := ["sha", "shan", "sha:fire", "sha:thunder", "tao", "jiu"]
const DECLARE_TRICKS := ["shunshou", "guohe", "wugu", "wuzhong", "juedou", "nanman",
	"wanjian", "taoyuan", "wuxie", "jiedao", "tiesuo", "huogong"]

static func live(sim,a:int)->bool:
	return a>=0 and a<sim._seat_count and sim._present(a)

static func has(sim,a:int,key:String)->bool:
	return live(sim,a) and sim._has_skill(a,key)

static func _mark(p:Dictionary,k:String,n:int)->bool:
	if p.get(k,-1)==n:return false
	p[k]=n;return true

static func _playable_names(sim,basic:bool)->Array:
	if sim._native_076_skill_cast_rules():
		# JiaoZhao uses the mode's card catalog, not the sampled deck of this match.
		return DECLARE_BASICS if basic else DECLARE_BASICS + DECLARE_TRICKS
	var names:Array=["sha","shan","tao","jiu"]
	if not basic:
		for face:Dictionary in sim._cards:
			var k:=String(face.type)
			if k not in names and F.C.definition(k).get("kind","")=="trick":names.append(k)
	return names

static func _near(sim,a:int)->Array:
	var others:=L.seats(sim,a,false)
	var n:=2147483647
	for s:int in others:n=mini(n,sim._distance(a,s))
	return others.filter(func(t:int)->bool:return sim._distance(a,t)==n)

static func _zu(sim,a:int,k:String)->bool:
	if not has(sim,a,ZU) or sim._players[a].get("b4_zu_"+k,-1)==sim._turn:return false
	var p:Dictionary=sim._players[a]
	if k=="sha":return int(p.hp)>=int(p.max_hp) or L.seats(sim,a,false).any(func(t:int)->bool:return int(sim._players[t].hp)<int(p.hp))
	return k in ["shan","wuxie"] and int(p.hp)<int(p.max_hp)

static func _decree(sim,a:int,id:int)->String:
	var p:Dictionary=sim._players[a]
	if p.get("b4_jiaozhao_turn",-1)==sim._turn and int(p.get("b4_jiaozhao_card",-1))==id and id in p.hand:return String(p.get("b4_jiaozhao_name",""))
	return ""

static func decree_nature(sim, a: int, id: int) -> String:
	if a < 0 or a >= sim._seat_count or id < 0 or not sim._native_076_skill_cast_rules(): return ""
	var p: Dictionary = sim._players[a]
	# Also used when a committed card has already moved to the ordering zone.
	if p.get("b4_jiaozhao_turn", -1) != sim._turn or p.get("b4_jiaozhao_card", -1) != id: return ""
	return String(p.get("b4_jiaozhao_nature", ""))

static func declaration_view(sim, d: Dictionary, f: Dictionary) -> Dictionary:
	if (d.get("kind") != ASK or d.get("effect") != ZHAO or d.get("stage") != "declare"
			or f.get("kind") != FRAME or f.get("effect") != ZHAO or f.get("step") != "declare"
			or d.get("actor") != f.get("speaker", -1)): return {}
	var face: Dictionary = sim._public_card(int(f.face))
	return {"source": int(f.source), "card_label": F.C.card_name(face.type, face.get("nature", "")),
		"basic_only": int(sim._players[int(f.source)].get("b4_dan_level", 1)) == 1}

static func single_play(sim,a:int,id:int,forms:Array)->void:
	if id not in sim._players[a].hand:return
	if _zu(sim,a,"sha") and F.Cat.category(String(sim._cards[id].type))==0:forms.append(["sha",ZU])
	var k:=_decree(sim,a,id)
	if not k.is_empty() and k not in ["shan","wuxie"]:forms.append([k,ZHAO])

static func tag_options(opts:Array[Dictionary],start:int,key:String)->void:
	if key!=ZHAO:return
	for i in range(opts.size()-1,start-1,-1):
		var o:Dictionary=opts[i]
		if o.action!="use":
			opts.remove_at(i)
			continue
		if o.skill!=key:o.skill=key;o.id+=":"+key

static func responses(sim,a:int,k:String,using_card:bool,opts:Array[Dictionary])->void:
	var can_zu:=_zu(sim,a,k)
	var p:Dictionary=sim._players[a]
	if not can_zu and p.get("b4_jiaozhao_turn",-1)!=sim._turn:return
	for id:int in p.hand:
		if not sim._native_material_allowed(a,id,using_card):continue
		if can_zu and F.Cat.category(String(sim._cards[id].type))==0:opts.append(sim._opt("respond",id,-1,k,ZU))
		if not using_card or _decree(sim,a,id)!=k:continue
		# Saving oneself targets oneself. A dodge or nullification has no character target.
		if k in ["tao","jiu"] and (sim._frames.is_empty() or int(sim._frames.back().get("target",a))==a):continue
		opts.append(sim._opt("respond",id,-1,k,ZHAO))

static func barred(sim,a:int,k:String)->bool:
	return a>=0 and sim._players[a].get("b4_qiao_no_trick",-1)==sim._turn and F.Cat.category(k)==1

static func permits(sim,a:int,o:Dictionary)->bool:
	if o.action!="use":return true
	if barred(sim,a,String(o.effective)):return false
	if o.skill!=ZHAO:return true
	if o.has("targets"):return o.targets.any(func(t:int)->bool:return t!=a)
	return (int(o.target)!=a or F.C.has_group_targets(String(o.effective)))

static func simply_used(sim,a:int,k:String,form:String)->void:
	if a>=0 and form==ZU:sim._players[a]["b4_zu_"+k]=sim._turn

static func observe(sim,kind:String,e:Dictionary)->void:
	var a:=int(e.get("actor",-1))
	if not live(sim,a):return
	if kind=="pindian":
		var t:=int(e.target)
		var w:=int(e.winner)
		if e.skill==QIAO:
			if w==a:sim._players[a].b4_qiao_next=F.epoch(sim)
			else:sim._players[a].b4_qiao_no_trick=sim._turn
		for s:int in [a,t]:
			if not has(sim,s,ZONG):continue
			# On ties a participant did not win, so both may recover their own comparison card.
			var index:=1 if (s==a and w==s) or (s==t and w!=s) else 0
			var q:Array=sim._v5_state.get("b4_zong_jobs",[])
			q.append({"seat":s,"id":int(e.cards[index].id)});sim._v5_state.b4_zong_jobs=q
		return
	if not F.is_use(kind,e):return
	if a==sim._active and sim._phase=="play" and sim._players[a].get("b4_qiao_next",-1)==F.epoch(sim) and F.C.definition(String(e.card)).get("kind","") in ["basic","trick"]:
		sim._players[a].erase("b4_qiao_next")
		if kind=="use":
			for i in range(sim._frames.size()-1,-1,-1):
				var f:Dictionary=sim._frames[i]
				if f.kind=="card" and int(f.get("source",-1))==a and f.get("effect")==e.card:
					f.b4_qiao_next=true;break

static func flush(sim)->bool:
	var q:Array=sim._v5_state.get("b4_zong_jobs",[])
	for f:Dictionary in sim._frames:
		if f.kind==FRAME and f.get("effect","")==ZONG:return false
	while not q.is_empty():
		var j:Dictionary=q.pop_front()
		if not has(sim,int(j.seat),ZONG) or int(j.id) not in sim._discard:continue
		F.start(sim,FRAME,int(j.seat),ZONG,"recover",{"face":int(j.id)})
		return true
	return false

static func play_open(sim,a:int)->bool:
	if has(sim,a,QIAO) and _mark(sim._players[a],"b4_qiao_open",F.epoch(sim)):
		if L.seats(sim,a,false).any(func(t:int)->bool:return Compare._eligible(sim,a,t)):
			F.start(sim,FRAME,a,QIAO,"contest")
			return true
	return false

static func prepare(sim,a:int)->bool:
	if has(sim,a,JIAN) and _mark(sim._players[a],"b4_jian_prepare",sim._turn) and not L.seats(sim,a,false).is_empty() and not G.transferable(sim,a,true).is_empty():
		F.start(sim,FRAME,a,JIAN,"gifts",{"picked":[]});return true
	return false

static func turn_end(sim,t:int)->bool:
	for a:int in L.seats(sim,t):
		var book:Dictionary=sim._players[a].get("b4_jian_holders",{})
		if not book.has(str(t)):continue
		var hp:=int(book[str(t)])
		book.erase(str(t))
		sim._emit("skill_mark",{"actor":a,"target":t,"skill":JIAN,"removed":true})
		if live(sim,t) and int(sim._players[t].hp)>=hp:sim._draw(a,2,[],JIAN)
		return true
	return false

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	var p:Dictionary=sim._players[a]
	if has(sim,a,ZHAO) and p.get("b4_jiaozhao_phase",-1)!=F.epoch(sim) and not G.transferable(sim,a,true).is_empty() and (int(p.get("b4_dan_level",1))>=3 or not _near(sim,a).is_empty()):
		opts.append(F.root(sim,PLAY,ZHAO,"矫诏：展示一张手牌，声明牌名（不能对自己使用）"))

static func open(sim,a:int)->void:
	F.start(sim,FRAME,a,ZHAO,"show")

static func jiaozhao_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if (f.get("kind") != FRAME or f.get("effect") != ZHAO or f.get("step") != "show"
			or f.get("source", -1) != actor or d.get("kind") != ASK or d.get("actor", -1) != actor
			or d.get("effect") != ZHAO or d.get("stage") != "show"):
		return {}
	var level := int(sim._players[actor].get("b4_dan_level", 1))
	var speakers: Array[int] = []
	if level < 3:
		speakers.assign(_near(sim, actor))
		if speakers.is_empty(): return {}
	var spec := MaterialEdit.make(MaterialEdit.cards(d, "yj4_des_show"), 1, 1, speakers)
	if spec.is_empty(): return {}
	# Native JiaoZhao:32–58,78–82: Lv3 declares by oneself, not a
	# mandatory portrait of oneself and not a hand/equipment source.
	spec.targets_after_material = level < 3
	spec.hint = ("展示1张手牌，然后你声明1种基本牌或普通锦囊牌" if level >= 3 else (
		"选择1张手牌向1名角色展示，令其声明1种基本牌或普通锦囊牌" if level == 2
		else "选择1张手牌向1名角色展示，令其声明1种基本牌"))
	return spec


static func _show_jiaozhao(sim, owner: int, id: int, speaker: int, f: Dictionary) -> void:
	var p: Dictionary = sim._players[owner]
	p.b4_jiaozhao_phase = F.epoch(sim)
	f.face = id
	L.skill(sim, owner, ZHAO)
	D.reveal(sim, owner, ZHAO, [id])
	if int(p.get("b4_dan_level", 1)) >= 3: speaker = owner
	if speaker >= 0:
		f.speaker = speaker
		f.step = "declare"
	else:
		f.step = "speaker" # retained for previously recorded commands


static func _legal(sim,f:Dictionary,t:int,waive:bool)->bool:
	var a:=int(f.source)
	var k:=String(f.effect)
	if not live(sim,t) or not sim._native_target_allowed(a,t,k,T._black(sim,f)) or sim._native_blocked_target(t,k):return false
	if k in ["tao","wuzhong","jiu"]:
		# 巧说可扩大受益者；谮毁只允许原本能成为该牌目标的角色。
		return waive and (k!="tao" or sim._can_recover(t))
	if k=="jiedao":return t!=a and t!=int(f.get("collateral_victim",-1)) and int(f.get("collateral_victim",-1))>=0 and not sim._equipment(t,"weapon").is_empty() and sim._sha_in_range(t,int(f.collateral_victim),sim._equipment(t,"weapon"))
	return T._legal(sim,f,t,waive,T.WEI if waive else "")

static func _sync(sim,f:Dictionary,rows:Array)->void:
	f.b73_targets=rows.duplicate()
	T._switch_targets(sim,f,rows)
	if rows.is_empty():f.b73_all_canceled=ZHAO

static func designated(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	if not live(sim,a) or f.get("delay_resolution",false):return false
	var k:=String(f.effect)
	var kind:=String(F.C.definition(k).get("kind",""))
	var rows:Array=sim._native_declared_targets(f).duplicate()
	if f.get("hero_played_skill","")==ZHAO and a in rows:
		rows.erase(a);_sync(sim,f,rows)
	if rows.is_empty():return false
	if f.get("b4_qiao_next",false) and not f.get("b4_qiao_offer",false):
		f.b4_qiao_offer=true
		var plus:Array=L.seats(sim,a).filter(func(t:int)->bool:return t not in rows and _legal(sim,f,t,true))
		if not plus.is_empty() or rows.size()>1:
			F.start(sim,FRAME,a,QIAO,"modify",{"ref":int(f.id),"plus":plus,"minus":rows if rows.size()>1 else []})
			return true
	if rows.size()!=1:return false
	var t:=int(rows[0])
	if has(sim,a,ZEN) and a==sim._active and sim._phase=="play" and (k=="sha" or (kind=="trick" and T._black(sim,f))) and sim._players[a].get("b4_zen_epoch",-1)!=F.epoch(sim) and not f.get("b4_zen_offer",false):
		f.b4_zen_offer=true
		var peers:Array=L.seats(sim,a,false).filter(func(s:int)->bool:return s!=t and _legal(sim,f,s,false))
		if not peers.is_empty():
			F.start(sim,FRAME,a,ZEN,"accuse",{"ref":int(f.id),"peers":peers})
			return true
	if F.Cat.category(k)==2:return false
	for s:int in L.seats(sim,a,false):
		if not has(sim,s,JIAN) or not sim._players[s].get("b4_jian_holders",{}).has(str(t)) or s==t:continue
		if sim._players[s].get("b4_guard_turn",-1)==sim._turn or f.get("b4_guard_"+str(s),false):continue
		f["b4_guard_"+str(s)]=true
		F.start(sim,FRAME,s,JIAN,"shield",{"ref":int(f.id),"peer":t});return true
	return false

static func _parent(sim,f:Dictionary)->Dictionary:
	for card:Dictionary in sim._frames:
		if card.id==f.ref:return card
	return {}

static func _equipment(sim,a:int)->Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return G.AE.payable(sim,a,id) and F.Cat.category(String(sim._cards[id].type))==2)

static func prevent(sim,f:Dictionary,n:int)->bool:
	var a:=int(f.target)
	var t:=int(f.source)
	if n<1 or f.get("b4_jin_offer",false) or not has(sim,a,JIN) or t<0 or t>=sim._seat_count or sim._visible_sex(t)!=0 or _equipment(sim,a).is_empty():return false
	f.b4_jin_offer=true;f.step="b4_jin_resume";f.b4_jin_amount=n
	F.start(sim,FRAME,a,JIN,"mitigate",{"ref":int(f.id)})
	return true

static func after_damage(sim,f:Dictionary)->bool:
	var a:=int(f.target)
	if not has(sim,a,DAN) or f.get("b4_dan_offer",false):return false
	f.b4_dan_offer=true
	F.start(sim,FRAME,a,DAN,"upgrade");return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not live(sim,a):F.close(sim);return
	var who:=a
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"contest":
			for t:int in L.seats(sim,a,false):
				if Compare._eligible(sim,a,t):opts.append(F.peer_option(sim,f,"yj4_des_compare",t))
			optional=true;hint="巧说：与一名角色拼点"
		"recover":
			if int(f.face) in sim._discard:opts.append(F.card_option(sim,f,"yj4_des_recover",int(f.face)))
			optional=true;hint="纵适：获得符合拼点结果的那张实体牌"
		"modify":
			for t:int in f.plus:opts.append(F.peer_option(sim,f,"yj4_des_add",t))
			for t:int in f.minus:opts.append(F.peer_option(sim,f,"yj4_des_remove",t))
			optional=true;hint="巧说：为这张牌增加或减少一名目标"
		"accuse","speaker":
			for t:int in (f.peers if f.step=="accuse" else _near(sim,a)):opts.append(F.peer_option(sim,f,"yj4_des_peer",t))
			optional=f.step=="accuse";hint="谮毁：指定另一名合法目标" if optional else "矫诏：由哪一名距离最近的角色声明？"
		"accused":
			who=int(f.peer)
			for id:int in G.transferable(sim,who):opts.append(F.card_option(sim,f,"yj4_des_substitute",id))
			opts.append(F.choice(sim,f,"yj4_des_join","也成为这张牌的目标"))
			hint="谮毁：交给孙鲁班一张牌并成为使用者，或成为额外目标"
		"mitigate":
			for id:int in _equipment(sim,a):opts.append(F.card_option(sim,f,"yj4_des_reduce",id))
			optional=true;hint="骄矜：弃置装备牌，令男性来源造成的此次伤害减少1"
		"gifts":
			for id:int in G.transferable(sim,a,true):
				if id not in f.picked:opts.append(F.card_option(sim,f,"yj4_des_pick",id))
			if not f.picked.is_empty():
				for t:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"yj4_des_give",t))
			optional=true;hint="节谏：选择一个或多个手牌，再选择一名接收者"
		"shield":
			opts.append(F.choice(sim,f,"yj4_des_shield","替代此目标并摸一张牌",-1,int(f.peer)))
			optional=true;hint="节谏：是否保护标记的角色？"
		"show":
			for id:int in G.transferable(sim,a,true):opts.append(F.card_option(sim,f,"yj4_des_show",id))
			optional=true;hint="矫诏：展示并保留这一张手牌，直到用于指定的牌名"
		"declare":
			who=int(f.speaker)
			for key:String in _playable_names(sim,int(sim._players[a].get("b4_dan_level",1))==1):
				var parts := key.split(":", true, 1)
				var nature := parts[1] if parts.size() > 1 else ""
				var o := F.choice(sim,f,"yj4_des_name",F.C.card_name(parts[0], nature))
				o.card_name = parts[0]
				if not nature.is_empty(): o.declared_nature = nature
				o.id += ":" + key
				opts.append(o)
			hint="矫诏：声明牌名"
		"upgrade":
			opts.append(F.choice(sim,f,"yj4_des_draw","摸一张牌"))
			if int(sim._players[a].get("b4_dan_level",1))<3:opts.append(F.choice(sim,f,"yj4_des_upgrade","升级矫诏"))
			optional=true;hint="殚心：摸牌，或永久升级矫诏（至多两次）"
	F.ask(sim,f,who,opts,optional,ASK,hint)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var owner:=int(f.source)
	var p:Dictionary=sim._players[owner]
	var t:=int(o.target)
	var id:=int(o.card)
	match String(o.action):
		"pass":F.close(sim)
		"yj4_des_compare":
			F.close(sim)
			if sim._native_reaction_hero_rules() and Compare._eligible(sim,a,t):L.skill(sim,a,QIAO)
			sim._native_sp_compare_start(a,a,t,QIAO)
		"yj4_des_recover":F.close(sim);L.skill(sim,a,ZONG);D.gain(sim,a,[id],ZONG,true)
		"yj4_des_add","yj4_des_remove","yj4_des_join","yj4_des_shield":
			var parent:=_parent(sim,f)
			var action:=String(o.action)
			F.close(sim)
			if parent.is_empty():return
			var rows:Array=sim._native_declared_targets(parent).duplicate()
			if action=="yj4_des_shield":
				p.b4_guard_turn=sim._turn;rows=[owner];L.skill(sim,owner,JIAN)
			elif action=="yj4_des_join":rows.append(a)
			elif action=="yj4_des_remove":rows.erase(t)
			else:rows.append(t)
			_sync(sim,parent,rows)
			sim._emit("targets_changed",{"actor":owner,"skill":f.effect,"targets":rows.duplicate()})
			if action=="yj4_des_shield":sim._draw(owner,1,[],JIAN)
		"yj4_des_peer":
			if f.step=="accuse":
				p.b4_zen_epoch=F.epoch(sim);f.peer=t;f.step="accused";L.skill(sim,owner,ZEN)
			else:f.speaker=t;f.step="declare"
		"yj4_des_substitute":
			var card:=_parent(sim,f)
			F.close(sim)
			if card.is_empty() or G.send(sim,a,owner,[id],ZEN)!=1:return
			card.source=a
			if card.has("used"):card.used.actor=a
			sim._emit("card_user_changed",{"actor":owner,"target":a,"skill":ZEN,"card":card.effect})
		"yj4_des_reduce":
			var hit:=_parent(sim,f);F.close(sim)
			if hit.is_empty():return
			L.skill(sim,a,JIN);hit.b4_jin_amount-=1;hit.amount=int(hit.b4_jin_amount)
			if int(hit.amount)<=0:hit.step="b4_jin_prevented"
			sim._discard_held(a,id,JIN)
		"yj4_des_pick":f.picked.append(id)
		"yj4_des_give":
			var ids:Array=f.picked.duplicate();var hp:=int(sim._players[t].hp)
			F.close(sim)
			if G.send(sim,a,t,ids,JIAN)>0:
				var book:Dictionary=p.get("b4_jian_holders",{})
				book[str(t)]=hp;p.b4_jian_holders=book
				L.skill(sim,a,JIAN);sim._emit("skill_mark",{"actor":a,"target":t,"skill":JIAN})
		"yj4_des_show":
			_show_jiaozhao(sim, a, id, -1, f)
		MaterialEdit.COMMIT:
			_show_jiaozhao(sim, a, int(o.materials[0]), t, f)
		"yj4_des_name":
			p.b4_jiaozhao_card=int(f.face);p.b4_jiaozhao_name=String(o.card_name);p.b4_jiaozhao_turn=sim._turn
			var declaration := {"actor":a,"target":owner,"skill":ZHAO,"name":o.card_name}
			if sim._native_076_skill_cast_rules():
				p.b4_jiaozhao_nature = String(o.get("declared_nature", ""))
				if not String(p.b4_jiaozhao_nature).is_empty(): declaration.nature = p.b4_jiaozhao_nature
			F.close(sim);sim._emit("skill_declaration",declaration)
		"yj4_des_draw":F.close(sim);L.skill(sim,a,DAN);sim._draw(a,1,[],DAN)
		"yj4_des_upgrade":
			F.close(sim);L.skill(sim,a,DAN);p.b4_dan_level=mini(3,int(p.get("b4_dan_level",1))+1)
			sim._emit("skill_mark",{"actor":a,"skill":DAN,"level":p.b4_dan_level})

static func project(sim,a:int,s:Dictionary)->void:
	var p:Dictionary=sim._players[a]
	if p.has("b4_dan_level"):s.jiaozhao_level=int(p.b4_dan_level)
	if p.has("b4_jian_holders") and not p.b4_jian_holders.is_empty():s.jiejian_targets=p.b4_jian_holders.keys()
