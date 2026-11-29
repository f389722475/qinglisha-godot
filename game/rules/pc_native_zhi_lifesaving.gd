extends RefCounted
## 549/556. Distinguish recovery, loss of HP and actual damage. The old rescue
## frame survives WanWei's price: saving Bian Furen is a new, nested dying event.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const HP := preload("res://rules/pc_card_variant_rules.gd")
const Gear := preload("res://rules/pc_advanced_equipment_rules.gd")
const R := preload("res://rules/pc_native_reaction_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "b5_lifesaving"
const ASK := "pc_native_zhi5_lifesaving_choice"
const PLAY := "pc_native_zhi5_lifesaving_play"
const WAN := "zhi_wanwei"
const YUE := "zhi_yuejian"
const GUI := "zhi_guixiu"
const QING := "zhi_qingyu"
const XUAN := "zhi_xuancun"

static func project(sim, a: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[a]
	if p.has("b5_qing_mission"):state.qingyu = p.b5_qing_mission

static func _cost(sim, a: int) -> Array:
	return F.payables(sim,a).filter(func(id: int) -> bool:return Gear.payable(sim,a,id))

static func _can_wan(sim, a: int) -> bool:
	return sim._present(a) and int(sim._players[a].hp) > 0 and sim._has_skill(a,WAN) and sim._players[a].get("b5_wan_round",-1) != sim._round

static func append_play(sim, a: int, opts: Array[Dictionary]) -> void:
	if not _can_wan(sim,a):return
	for t: int in L.seats(sim,a,false):
		if int(sim._players[t].hp) < int(sim._players[t].max_hp):
			opts.append(F.root(sim,PLAY,WAN,"挽危：回复另一名已受伤角色的体力，然后失去体力"))
			break

static func prepare(sim, a: int) -> void:
	var p: Dictionary = sim._players[a]
	if not sim._has_skill(a,QING) or p.has("b5_qing_mission") or not p.hand.is_empty() or p.hp != p.max_hp:return
	p.b5_qing_mission = "success"
	sim._emit("skill",{"actor":a,"skill":QING,"native_sound_time":201})
	Turn.add_skill(sim,a,XUAN,QING)

static func prevents(sim, f: Dictionary) -> bool:
	var t := int(f.target)
	if not sim._has_skill(t,QING) or sim._players[t].has("b5_qing_mission") or _cost(sim,t).size() < 2:return false
	f.b5_prevent_key = QING
	f.step = "b5_zhi_prevented"
	F.start(sim,FRAME,t,QING,"price",{"selected":[]})
	return true

static func entering_dying(sim,t:int) -> bool:
	var p:Dictionary=sim._players[t]
	if not sim._present(t) or p.hp>0 or not sim._has_skill(t,QING) or p.has("b5_qing_mission"):return false
	p.b5_qing_mission="failure"
	sim._emit("skill",{"actor":t,"skill":QING,"native_sound_time":202})
	R._vital_loss(sim,t,QING)
	return not sim._present(t)

static func dying(sim, f: Dictionary, t: int) -> bool:
	if not sim._present(t) or int(sim._players[t].hp)>0:return false
	if not f.get("b5_yue_asked",false) and sim._has_skill(t,YUE) and _cost(sim,t).size() >= 2:
		f.b5_yue_asked = true
		F.start(sim,FRAME,t,YUE,"price",{"selected":[]})
		return true
	for a: int in L.seats(sim,int(f.origin)):
		var flag := "b5_wan_asked_" + str(a)
		if a == t or f.get(flag,false) or not _can_wan(sim,a):continue
		f[flag] = true
		F.start(sim,FRAME,a,WAN,"rescue",{"target":t})
		return true
	return false

static func end_phase(sim, a: int) -> bool:
	var p: Dictionary = sim._players[a]
	if sim._hero_turn.get("turned_skip",false) or not sim._has_skill(a,GUI) or sim._hero_turn.get("b5_gui_end",-1) == F.epoch(sim):return false
	sim._hero_turn.b5_gui_end = F.epoch(sim)
	L.skill(sim,a,GUI)
	if int(p.hp) % 2 != 0:sim._draw(a,1,[],GUI)
	elif int(p.hp) < int(p.max_hp):sim._heal(a,a,GUI)
	return true

static func end_turn(sim, t: int) -> bool:
	if sim._hero_turn.get("turned_skip",false) or not sim._present(t):return false
	for a: int in L.seats(sim,t,false):
		var p: Dictionary = sim._players[a]
		var n := mini(2, int(p.hp) - p.hand.size())
		if n <= 0 or not sim._has_skill(a,XUAN) or p.get("b5_xuan_offered",-1) == sim._turn:continue
		p.b5_xuan_offered = sim._turn
		F.start(sim,FRAME,a,XUAN,"share",{"target":t,"count":n})
		return true
	return false

static func step(sim, f: Dictionary) -> void:
	var a := int(f.source)
	var opts: Array[Dictionary] = []
	var optional := true
	var tip := ""
	match String(f.step):
		"play":
			for t: int in L.seats(sim,a,false):
				if int(sim._players[t].hp) < int(sim._players[t].max_hp):opts.append(F.peer_option(sim,f,"b5_wan_heal",t))
			tip = "挽危：选择一名其他已受伤角色"
		"rescue":
			opts.append(F.peer_option(sim,f,"b5_wan_heal",int(f.target)))
			tip = "挽危：可救援该濒死角色，随后失去当前体力"
		"price":
			for id: int in _cost(sim,a):
				var o := F.card_option(sim,f,"b5_life_price",id)
				o.selected = id in f.selected
				if not o.selected and f.selected.size() >= 2:continue
				opts.append(o)
			if f.selected.size() == 2:opts.append(F.choice(sim,f,"b5_life_commit","确定弃置两张牌"))
			optional = f.effect == YUE
			tip = "约俭：你可以弃置两张牌，回复1点体力" if optional else "清玉：弃置两张牌，防止此次伤害"
		"share":
			opts.append(F.peer_option(sim,f,"b5_xuan_draw",int(f.target)))
			tip = "悬存：可以令其摸%d张牌" % int(f.count)
	F.ask(sim,f,a,opts,optional,ASK,tip)

static func apply(sim, a: int, op: Dictionary, f: Dictionary) -> void:
	match String(op.action):
		"pass":F.close(sim)
		"b5_life_price":
			if op.card in f.selected:f.selected.erase(op.card)
			else:f.selected.append(int(op.card))
		"b5_life_commit":
			var key := String(f.effect)
			var ids: Array = f.selected.duplicate()
			F.close(sim)
			if key == QING:sim._emit("skill",{"actor":a,"skill":QING,"native_sound_time":0})
			else:L.skill(sim,a,key)
			var lion := false
			sim._native_move_begin()
			for id: int in ids:
				if sim._discard_held(a,id,key,true):lion = true
			sim._native_move_end()
			if lion:sim._heal(a,a,"baiyin")
			if key == YUE:sim._heal(a,a,YUE)
		"b5_wan_heal":
			var t := int(op.target)
			var x := int(sim._players[a].hp)
			F.close(sim)
			sim._players[a].b5_wan_round = sim._round
			L.skill(sim,a,WAN)
			sim._heal(a,t,WAN,maxi(x + 1,1 - int(sim._players[t].hp)))
			HP.lose_hp(sim,a,x,WAN)
		"b5_xuan_draw":
			var t := int(f.target)
			var n := int(f.count)
			F.close(sim)
			L.skill(sim,a,XUAN)
			sim._draw(t,n,[],XUAN)
