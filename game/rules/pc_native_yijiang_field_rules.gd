extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
## PC 一将成名 field rules: 韩当、潘璋马忠、公孙瓒、曹休、朱治; never borrow the different 谋 versions.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const Cat := preload("res://rules/pc_native_sp_recon_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "b4_yj_field"
const ASK := "pc_native_yj4_field_choice"
const PLAY := "pc_native_yj4_field_play"
const GONG := "yj_gongqi"
const JIE := "yj_jiefan"
const DUO := "yj_duodao"
const AN := "yj_anjian"
const QIAO := "yj_qiaomeng"
const CONG := "yj_yicong"
const QIAN := "yj_qianju"
const QING := "yj_qingxi"
const GUO := "yj_anguo"

static func _reach(sim, a:int, b:int) -> bool:
	return a!=b and sim._present(a) and sim._present(b) and sim._native_attack_contains(a,b,sim._distance(a,b)<=sim._attack_reach(a,sim._equipment(a,"weapon")))

static func _reach_count(sim,a:int) -> int:
	return L.seats(sim,a,false).filter(func(b:int)->bool:return _reach(sim,a,b)).size()

static func wide(sim,a:int) -> bool:
	return a==sim._active and sim._phase=="play" and sim._hero_turn.get("yj4_gong",-1)==F.epoch(sim)

static func distance(sim,a:int,b:int) -> int:
	return (int(sim._has_skill(b,CONG) and int(sim._players[b].hp)<=2)
		-int(sim._has_skill(a,CONG) and int(sim._players[a].hp)>2)
		-(maxi(0,int(sim._players[a].max_hp)-int(sim._players[a].hp)) if sim._has_skill(a,QIAN) else 0))

static func _zones(sim,owner:int,peer:int,gear:bool) -> Array[Dictionary]:
	return sim._zone_choices(peer,false,owner).filter(func(o:Dictionary)->bool:return not gear or o.action!="hidden")

static func _gear_peers(sim,owner:int,gear:bool) -> Array:
	return L.seats(sim,owner,false).filter(func(t:int)->bool:return not _zones(sim,owner,t,gear).is_empty())

static func _weapon_cards(sim,a:int) -> Array:
	return F.payables(sim,a).filter(func(id:int)->bool:return C.definition(sim._cards[id].type).kind=="weapon")

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if sim._has_skill(a,GONG) and sim._hero_turn.get("yj4_gong",-1)!=F.epoch(sim) and not F.payables(sim,a).is_empty():
		opts.append(F.root(sim,PLAY,GONG,"发动弓骑"))
	if sim._has_skill(a,JIE) and not sim._players[a].get("yj4_jiefan_used",false):
		opts.append(F.root(sim,PLAY,JIE,"解烦 · 限定技"))
	if sim._has_skill(a,GUO) and sim._hero_turn.get("yj4_anguo",-1)!=F.epoch(sim) and not _gear_peers(sim,a,true).is_empty():
		opts.append(F.root(sim,PLAY,GUO,"发动安国"))

static func open(sim,a:int,s:String)->void:
	F.start(sim,FRAME,a,s,"gong" if s==GONG else ("jiefan_target" if s==JIE else "anguo_target"))

static func _direct(f:Dictionary)->bool:
	return f.get("direct_sha",false) and f.get("effect","")=="sha" and not f.has("chain_from") and not f.get("hero_damage_transfer",false)

static func outgoing(sim,f:Dictionary)->bool:
	var a:=int(f.source)
	var t:=int(f.target)
	if a<0 or not sim._present(a) or not _direct(f):return false
	if not f.get("yj4_an_seen",false) and sim._has_skill(a,AN):
		f.yj4_an_seen=true
		if not _reach(sim,t,a):
			f.amount=int(f.get("amount",1))+1
			L.skill(sim,a,AN)
	var weapon:=int(sim._players[a].weapon)
	if weapon>=0 and not f.get("yj4_qing_seen",false) and sim._has_skill(a,QING):
		f.yj4_qing_seen=true
		F.start(sim,FRAME,a,QING,"qing_offer",{"target":t,"weapon":weapon,"cost":sim._weapon_printed_range(a,sim._equipment(a,"weapon")),"damage_id":f.id,"picked":[]})
		return true
	return false

static func _black(sim,f:Dictionary) -> bool:
	if f.has("j16_black"):return f.j16_black
	var ids:Array=f.get("materials",[])
	if ids.is_empty() and int(f.get("material",-1))>=0:ids=[int(f.material)]
	return not ids.is_empty() and ids.all(func(id:int)->bool:
		return id>=0 and Wu.suit(sim,int(f.source),id) in ["spade","club"])

static func after_damage(sim,f:Dictionary)->bool:
	if not _direct(f):return false
	var a:=int(f.source)
	var t:=int(f.target)
	if a<0 or not sim._present(a) or not sim._present(t):return false
	if not f.get("yj4_duo_seen",false) and sim._has_skill(t,DUO) and int(sim._players[a].weapon)>=0 and not F.payables(sim,t).is_empty():
		f.yj4_duo_seen=true
		F.start(sim,FRAME,t,DUO,"duo",{"target":a})
		return true
	if not f.get("yj4_qiao_seen",false) and sim._has_skill(a,QIAO) and _black(sim,f) and not _zones(sim,a,t,true).is_empty():
		f.yj4_qiao_seen=true
		F.start(sim,FRAME,a,QIAO,"qiao",{"target":t})
		return true
	return false

static func _damage(sim,f:Dictionary)->Dictionary:
	for fr:Dictionary in sim._frames:
		if fr.kind=="damage" and int(fr.id)==int(f.damage_id):return fr
	return {}

static func _return_gear(sim,owner:int,receiver:int,id:int,s:String)->bool:
	if id<0 or sim._native_sp_vehicle_stays(owner,id,s):return false
	var lion:bool=sim._take(owner,id,true)
	sim._gain_hand(receiver,id,s)
	sim._emit("skill_taken",{"actor":receiver,"target":owner,"skill":s,"zone":"equipment","shown":sim._public_card(id),"amount":1})
	sim._native_sp4_after_gain(receiver)
	if lion:sim._heal(owner,owner,"baiyin")
	return true

static func step(sim,f:Dictionary)->void:
	var owner:=int(f.source)
	if not sim._present(owner) and f.step!="jiefan_queue":
		F.close(sim)
		return
	var actor:=owner
	var t:=int(f.target)
	var opts:Array[Dictionary]=[]
	var optional:=true
	var tip:=""
	match String(f.step):
		"gong","duo":
			for id:int in F.payables(sim,owner):opts.append(F.card_option(sim,f,"yj4_gong_cost" if f.step=="gong" else "yj4_duo_cost",id))
			tip="弃置一张牌发动"+("弓骑" if f.step=="gong" else "夺刀")
		"gong_target","anguo_target","jiefan_target":
			var candidates:Array=L.seats(sim,owner) if f.step=="jiefan_target" else _gear_peers(sim,owner,f.step=="anguo_target")
			for p:int in candidates:opts.append(F.peer_option(sim,f,"yj4_field_peer",p))
		"gong_zone","anguo_zone","qiao":
			for raw:Dictionary in _zones(sim,owner,t,f.step!="gong_zone"):
				var o:=F.choice(sim,f,"yj4_field_zone","一张暗手牌" if raw.action=="hidden" else C.card_name(raw.effective),int(raw.card),t)
				o.id+=":"+String(raw.action)
				o.zone=raw
				opts.append(o)
		"jiefan_queue":
			if not sim._present(t):
				F.close(sim)
				return
			while not f.todo.is_empty() and not sim._present(int(f.todo[0])):f.todo.pop_front()
			if f.todo.is_empty():
				F.close(sim)
				return
			actor=int(f.todo[0])
			for id:int in _weapon_cards(sim,actor):opts.append(F.card_option(sim,f,"yj4_jie_weapon",id))
			opts.append(F.choice(sim,f,"yj4_jie_draw","令其摸一张牌",-1,t))
			optional=false
		"qing_offer":
			opts.append(F.choice(sim,f,"yj4_qing_ask","要求对方弃%d张手牌，否则伤害+1"%int(f.cost),-1,t))
		"qing_cost":
			actor=t
			var pay:Array=sim._native_sp_discard_cards(t,sim._players[t].hand)
			if pay.size()>=int(f.cost):
				for id:int in pay:
					if id not in f.picked:opts.append(F.card_option(sim,f,"yj4_qing_pay",id))
			opts.append(F.choice(sim,f,"yj4_qing_damage","令这次伤害+1"))
			optional=false
	F.ask(sim,f,actor,opts,optional,ASK,tip)
	if f.step=="qing_cost" and sim._choice.get("kind","")==ASK:sim._choice.price=int(f.cost)

static func material_edit(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.effect != GONG or d.stage != "gong":
		return {}
	return MaterialEdit.make(MaterialEdit.cards(d, "yj4_gong_cost"), 1, 1)


static func project_picker(f: Dictionary, d: Dictionary) -> void:
	if f.effect == GONG and d.stage == "gong_target":
		d.pc_portrait_action = "yj4_field_peer"
		d.hint = "请选择1名角色，弃置其1张牌"


static func apply(sim,actor:int,op:Dictionary,f:Dictionary)->void:
	if op.action == MaterialEdit.COMMIT:
		var pick := op.duplicate()
		pick.action = "yj4_gong_cost"
		pick.card = int(op.materials[0])
		apply(sim, actor, pick, f)
		return
	var owner:=int(f.source)
	var t:=int(f.target)
	match String(op.action):
		"pass":F.close(sim)
		"yj4_gong_cost":
			var equip:=Cat.category(String(sim._cards[int(op.card)].type))==2
			sim._hero_turn.yj4_gong=F.epoch(sim)
			L.skill(sim,owner,GONG)
			if equip:f.step="gong_target"
			else:F.close(sim)
			sim._discard_held(owner,int(op.card),GONG)
		"yj4_duo_cost":
			F.close(sim)
			L.skill(sim,owner,DUO)
			sim._discard_held(owner,int(op.card),DUO)
			if sim._present(t):_return_gear(sim,t,owner,int(sim._players[t].weapon),DUO)
		"yj4_field_peer":
			t=int(op.target)
			f.target=t
			if f.effect==JIE:
				f.todo=L.seats(sim,sim._active).filter(func(p:int)->bool:return _reach(sim,p,t))
				sim._players[owner].yj4_jiefan_used=true
				sim._emit("skill",{"actor":owner,"target":t,"skill":JIE})
				f.step="jiefan_queue"
			else:f.step="anguo_zone" if f.effect==GUO else "gong_zone"
		"yj4_field_zone":
			F.close(sim)
			if f.effect==GUO:
				sim._hero_turn.yj4_anguo=F.epoch(sim)
				sim._emit("skill",{"actor":owner,"target":t,"skill":GUO})
				var was:=_reach_count(sim,t)
				var taken:=_return_gear(sim,t,t,int(op.card),GUO)
				if taken and _reach_count(sim,t)<was:sim._draw(owner,1)
			else:
				if f.effect==QIAO:sim._emit("skill",{"actor":owner,"target":t,"skill":QIAO})
				var id:int=sim._remove_zone_card(t,op.zone,String(f.effect),owner)
				if f.effect==QIAO and id>=0 and id in sim._discard and C.definition(sim._cards[id].type).kind in ["offensive_mount","defensive_mount","combined_mount"]:
					if sim._native_batch05():sim.Conduct6.left_discard(sim,id)
					sim._discard.erase(id)
					sim._gain_hand(owner,id,QIAO)
					sim._emit("skill_taken",{"actor":owner,"target":t,"skill":QIAO,"shown":sim._public_card(id),"amount":1})
					sim._native_sp4_after_gain(owner)
		"yj4_jie_weapon","yj4_jie_draw":
			f.todo.pop_front()
			if op.action=="yj4_jie_weapon":sim._discard_held(actor,int(op.card),JIE)
			else:sim._draw(t,1)
		"yj4_qing_ask":
			f.step="qing_cost"
			sim._emit("skill",{"actor":owner,"target":t,"skill":QING})
		"yj4_qing_damage":
			F.close(sim)
			var hit:=_damage(sim,f)
			if not hit.is_empty():hit.amount=int(hit.get("amount",1))+1
		"yj4_qing_pay":
			f.picked.append(int(op.card))
			if f.picked.size()<int(f.cost):return
			F.close(sim)
			sim._native_move_begin()
			for id:int in f.picked:sim._discard_held(actor,id,QING)
			sim._native_move_end()
			if sim._present(owner) and int(sim._players[owner].weapon)==int(f.weapon):
				sim._discard_equipment(owner,"weapon",QING,false,actor)
