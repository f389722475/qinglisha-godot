extends RefCounted
## 彭羕（达命/嚣逆）和刘晔（破橹/筹略）。与初始军争牌堆分离的唯一霹雳车只在需要时实例化。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const V := preload("res://rules/pc_native_batch04_cast.gd")
const Classic := preload("res://rules/pc_native_sp4_classics.gd")
const EC := preload("res://rules/pc_event_rules.gd")
const FRAME := "b4_commissions"
const PLAY := "pc_native_sp4_commission_play"
const ASK := "pc_native_sp4_commission_ask"
const DA := "sp4_daming"
const XIAO := "sp4_xiaoni"
const PO := "sp4_liuye_polu"
const CHOU := "sp4_choulue"

static func setup(sim)->void:
	for p:Dictionary in sim._players:
		if sim._has_skill(int(p.id),DA) and not p.has("b4_mandate"):p.b4_mandate=1

static func mark(sim,a:int,delta:int)->void:
	var p:Dictionary=sim._players[a]
	p.b4_mandate=int(p.get("b4_mandate",0))+delta
	sim._emit("skill_mark",{"actor":a,"skill":DA,"value":int(p.b4_mandate)})

static func limit(sim,a:int,current:int)->int:
	if sim._has_skill(a,XIAO) and sim._has_skill(a,DA):return mini(int(sim._players[a].hp),int(sim._players[a].get("b4_mandate",0)))
	return current

static func names(sim)->Array:
	var keys:Array=["sha"]
	for k:String in V.names(sim,"trick")+V.names(sim,"delayed"):
		if F.C.card_name(k) in Classic.DAMAGE_NAMES:keys.append(k)
	return keys

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,XIAO) and int(sim._players[a].get("b4_mandate",0))>0 and sim._players[a].get("b4_xiao_used",-1)!=F.epoch(sim) and not sim._native_no_more_uses(a):
		if G.transferable(sim,a).any(func(id:int)->bool:return sim._native_material_allowed(a,id)):
			opts.append(F.root(sim,PLAY,XIAO,"嚣逆：将一张牌当伤害牌使用"))
	if G.transferable(sim,a).is_empty() or L.seats(sim,a,false).size()<2:return
	for t:int in L.seats(sim,a,false):
		if sim._has_skill(t,DA) and sim._players[t].get("b4_da_received",-1)!=F.epoch(sim):
			var o:Dictionary=sim._opt(PLAY,-1,t,DA,DA);o.label="达命：交给"+String(sim._hero_profile(sim._players[t].hero).name)+"一张牌";opts.append(o)

static func play(sim,a:int,o:Dictionary)->void:
	F.start(sim,FRAME,a,String(o.skill),"gift" if o.skill==DA else "material",{"owner":int(o.target)})

static func turn_open(sim,a:int)->bool:
	if not sim._present(a) or not sim._has_skill(a,PO) or sim._players[a].get("b4_polu_turn",-1)==sim._turn:return false
	sim._players[a].b4_polu_turn=sim._turn
	var id:=-1
	for card:Dictionary in sim._cards:
		if card.type==EC.PILICHE:id=int(card.id);break
	if id<0:id=sim._new_physical_card(["diamond",9,EC.PILICHE])
	elif id in sim._deck:sim._deck.erase(id)
	elif id in sim._discard:sim._discard.erase(id)
	elif id in sim._removed:sim._removed.erase(id)
	else:return false
	F.start(sim,FRAME,a,PO,"equip",{"weapon":id})
	_gain(sim,a,id);return true

static func _gain(sim,a:int,id:int)->void:
	L.skill(sim,a,PO)
	sim._gain_hand(a,id,PO);sim._native_sp4_after_gain(a)
	sim._emit("gain",{"actor":a,"skill":PO,"amount":1,"shown":sim._public_card(id)})

static func committed(sim,f:Dictionary,n:int)->void:
	if n<1 or f.get("b4_unreal",false):return
	var t:=int(f.target)
	var effect:=String(f.effect)
	if not sim._has_skill(t,CHOU) or F.C.definition(effect).get("kind","") not in ["basic","trick"]:return
	# 非牌技能、延时判定绝不能取其外层触发牌来冒充伤害牌。
	for i in range(sim._frames.size()-2,-1,-1):
		var card:Dictionary=sim._frames[i]
		if card.kind=="card":
			if card.effect==effect:
				sim._players[t].b4_chou_last={"key":effect,"nature":String(card.get("nature","")) if effect=="sha" else "*"}
			break

static func after_damage(sim,f:Dictionary)->bool:
	var t:=int(f.target)
	if not sim._present(t) or not sim._has_skill(t,PO) or sim._equipment(t,"weapon")==EC.PILICHE:return false
	if not f.has("b4_polu_points"):f.b4_polu_points=int(f.get("sp4_damage_committed",0))
	if int(f.b4_polu_points)<=0:return false
	f.b4_polu_points-=1
	F.start(sim,FRAME,t,PO,"arm")
	L.skill(sim,t,PO);sim._draw(t,1,[],PO);return true

static func play_open(sim,a:int)->bool:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,CHOU) or p.get("b4_chou_epoch",-1)==F.epoch(sim) or not p.has("b4_chou_last"):return false
	p.b4_chou_epoch=F.epoch(sim)
	if not L.seats(sim,a,false).any(func(t:int)->bool:return not G.transferable(sim,t).is_empty()):return false
	F.start(sim,FRAME,a,CHOU,"request",{"last":p.b4_chou_last.duplicate()});return true

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):F.close(sim);return
	var who:=a
	var opts:Array[Dictionary]=[]
	var opt:=false
	var hint:=""
	var t:=int(f.get("owner",-1))
	match String(f.step):
		"gift","material":
			opt=true;hint="选择一张实体牌"
			for id:int in G.transferable(sim,a):
				if f.step=="gift" or (sim._native_material_allowed(a,id) and names(sim).any(func(k:String)->bool:return not V.options(sim,a,XIAO,k,[id]).is_empty())):
					opts.append(F.card_option(sim,f,"mandate_card",id))
		"cast":
			opt=true;hint="嚣逆：选择伤害牌、属性与合法目标"
			for k:String in names(sim):opts.append_array(V.options(sim,a,XIAO,k,[int(f.cost)]))
		"broker":
			who=t;hint="达命：指定赠牌者与你以外的一名角色"
			for peer:int in L.seats(sim,t,false):
				if peer!=a:opts.append(F.peer_option(sim,f,"mandate_peer",peer))
		"return":
			who=int(f.broker);hint="达命：将一张同类别的牌交给最初的赠牌者"
			for id:int in G.transferable(sim,who):
				if F.Cat.category(String(sim._cards[id].type))==int(f.category):opts.append(F.card_option(sim,f,"mandate_return",id))
			if opts.is_empty():
				F.close(sim)
				if int(f.gift) in G.transferable(sim,t):G.send(sim,t,a,[int(f.gift)],DA)
				return
		"request":
			opt=true;hint="筹略：选择一名可以赠牌的角色"
			for peer:int in L.seats(sim,a,false):
				if not G.transferable(sim,peer).is_empty():opts.append(F.peer_option(sim,f,"commission_peer",peer))
		"contribute":
			opt=true;who=int(f.peer);hint="筹略：你可以交给刘晔一张牌"
			for id:int in G.transferable(sim,who):opts.append(F.card_option(sim,f,"commission_card",id))
		"repeat":
			opts=V.options(sim,a,CHOU,String(f.last.key),[],false,99,String(f.last.nature));hint="筹略：使用上次对你造成伤害的非延时牌"
		"arm":
			var pool:Array=sim._deck.filter(func(id:int)->bool:return F.C.definition(sim._cards[id].type).get("kind","")=="weapon")
			if pool.is_empty():F.close(sim);return
			var id:=int(pool[sim._rng.pick(pool.size())])
			sim._deck.erase(id);f.weapon=id;f.step="equip";_gain(sim,a,id);return
		"equip":
			var id:=int(f.weapon)
			F.close(sim)
			if id in sim._players[a].hand:
				var k:=String(sim._cards[id].type)
				if sim._native_material_allowed(a,id) and sim._native_play_allowed(a,sim._opt("use",id,a,k)):sim._play_card(a,a,id,k,"")
			return
	F.ask(sim,f,who,opts,opt,ASK,hint)

static func apply(sim,actor:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("owner",-1))
	if o.action=="pass":F.close(sim);return
	match String(f.step):
		"gift":
			var id:=int(o.card);f.gift=id;f.category=F.Cat.category(String(sim._cards[id].type));f.step="broker"
			if G.send(sim,a,t,[id],DA)==1:sim._players[t].b4_da_received=F.epoch(sim);L.skill(sim,t,DA)
			else:f.step="abort"
		"broker":f.broker=int(o.target);f.step="return"
		"return":
			var peer:=int(f.broker)
			F.close(sim)
			if G.send(sim,peer,a,[int(o.card)],DA)==1:mark(sim,t,1)
		"material":f.cost=int(o.card);f.step="cast"
		"cast":
			var id:=int(f.cost)
			F.close(sim);sim._players[a].b4_xiao_used=F.epoch(sim)
			mark(sim,a,-o.targets.size());L.skill(sim,a,XIAO);V.cast(sim,a,XIAO,o,[id])
		"request":f.peer=int(o.target);f.step="contribute"
		"contribute":
			f.step="repeat" if G.send(sim,int(f.peer),a,[int(o.card)],CHOU)==1 else "abort"
			if f.step=="repeat":L.skill(sim,a,CHOU)
		"repeat":F.close(sim);V.cast(sim,a,CHOU,o,[])

static func project(p:Dictionary,out:Dictionary)->void:
	if p.has("b4_mandate"):out.daming=int(p.b4_mandate)
	if p.has("b4_chou_last"):out.choulue=p.b4_chou_last.duplicate()
