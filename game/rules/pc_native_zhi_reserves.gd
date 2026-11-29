extends RefCounted
## Wang Ling's “备” are effective card NAMES, never stored cards. Used categories
## are scoped to the named player and turn; a Sha supplied to Duel is not a use.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const FRAME := "b5_zhi_reserves"
const ASK := "pc_native_zhi5_reserve_choice"
const PLAY := "pc_native_zhi5_reserve_play"
const XING := "zhi_xingqi"
const ZI := "zhi_zifu"
const MI := "zhi_mibei"
const MOU := "zhi_mouli"

static func categories(sim, a: int) -> Array:
	var p: Dictionary = sim._players[a]
	return p.get("b5_used_categories",[]) if p.get("b5_category_turn",-1)==sim._turn else []

static func observe(sim, kind: String, e: Dictionary) -> void:
	if not F.is_use(kind,e):return
	var a := int(e.get("actor",-1))
	if a<0 or not sim._present(a):return
	var key := String(e.card)
	var cat := F.Cat.category(key)
	if cat < 0:return
	var p: Dictionary = sim._players[a]
	if p.get("b5_category_turn",-1)!=sim._turn:
		p.b5_category_turn = sim._turn
		p.b5_used_categories = []
	if cat not in p.b5_used_categories:p.b5_used_categories.append(cat)
	if a==sim._active and sim._phase=="play":p.b5_used_in_play = F.epoch(sim)
	if not sim._has_skill(a,XING) or F.C.definition(key).get("kind","")=="delayed":return
	var reserve: Array=p.get("b5_reserve",[])
	if key in reserve:return
	reserve.append(key)
	p.b5_reserve=reserve
	L.skill(sim,a,XING)

static func take_set(sim, a: int, groups: Array, key: String) -> Array[int]:
	# Take at most one real print per type, in a single gain batch, without refreshing the deck.
	var needed:=groups.duplicate()
	var out:Array[int]=[]
	for id:int in sim._deck:
		var cat:=F.Cat.category(String(sim._cards[id].type))
		if cat in needed:
			needed.erase(cat)
			out.append(id)
			if needed.is_empty():break
	gain(sim,a,out,key)
	return out

static func gain(sim, a: int, ids: Array, key: String) -> void:
	if ids.is_empty():return
	for id:int in ids:sim._deck.erase(id)
	sim._gain_hand_many(a,ids,key)
	sim._native_sp4_after_gain(a,ids.size())
	sim._emit("gain",{"actor":a,"skill":key,"amount":ids.size()})

static func finished(sim, a: int) -> void:
	if a < 0 or not sim._present(a) or not sim._has_skill(a,MI):return
	var p: Dictionary=sim._players[a]
	if p.has("b5_mibei"):return
	var count: Array[int]=[0,0,0]
	for key:String in p.get("b5_reserve",[]):
		var cat:=F.Cat.category(key)
		if cat>=0:count[cat]+=1
	if count.min()<2:return
	p.b5_mibei="success"
	sim._emit("skill",{"actor":a,"skill":MI,"native_sound_time":201})
	take_set(sim,a,[0,1,2],MI)
	Turn.add_skill(sim,a,MOU,MI)

static func left_prepare(sim, a: int) -> void:
	if sim._present(a) and sim._has_skill(a,MI) and not sim._players[a].has("b5_mibei"):
		sim._players[a].b5_mibei_empty_turn = sim._turn if sim._players[a].get("b5_reserve",[]).is_empty() else -1

static func discard_done(sim, a: int) -> bool:
	var p:Dictionary=sim._players[a]
	if not sim._has_skill(a,MI) or p.has("b5_mibei") or p.get("b5_mibei_empty_turn",-1)!=sim._turn or not p.get("b5_reserve",[]).is_empty():return false
	p.b5_mibei="failure"
	sim._emit("skill",{"actor":a,"skill":MI,"native_sound_time":202})
	Reaction._vital_loss(sim,a,MI)
	return true

static func play_end(sim, a: int) -> bool:
	var p:Dictionary=sim._players[a]
	var epoch:=F.epoch(sim)
	if not sim._has_skill(a,ZI) or p.get("b5_used_in_play",-1)==epoch or p.get("b5_zifu_phase",-1)==epoch:return false
	p.b5_zifu_phase=epoch
	p.b5_zifu_loss=int(p.get("b5_zifu_loss",0))+1 if p.get("b5_zifu_turn",-1)==sim._turn else 1
	p.b5_zifu_turn=sim._turn
	p.erase("b5_reserve")
	L.skill(sim,a,ZI)
	return true

static func cap_loss(sim, a: int) -> int:
	var p: Dictionary=sim._players[a]
	return int(p.get("b5_zifu_loss",0)) if p.get("b5_zifu_turn",-1)==sim._turn else 0

static func end_phase(sim, a: int) -> bool:
	var p:Dictionary=sim._players[a]
	if sim._hero_turn.get("turned_skip",false) or not sim._has_skill(a,XING) or p.get("b5_reserve",[]).is_empty() or p.get("b5_xing_end",-1)==F.epoch(sim):return false
	p.b5_xing_end=F.epoch(sim)
	F.start(sim,FRAME,a,XING,"name",{"target":a})
	return true

static func append_play(sim, a: int, opts: Array[Dictionary]) -> void:
	var p:Dictionary=sim._players[a]
	if sim._has_skill(a,MOU) and not p.get("b5_reserve",[]).is_empty() and p.get("b5_mouli_phase",-1)!=F.epoch(sim) and L.seats(sim,a,false).size()>0:
		opts.append(F.root(sim,PLAY,MOU,"谋立：令其他角色选择并移除你的一个备"))

static func project(sim, a: int, out: Dictionary) -> void:
	var p:Dictionary=sim._players[a]
	if p.has("b5_reserve"):out.xingqi_names=p.b5_reserve.duplicate()
	if p.has("b5_mibei"):out.mibei=p.b5_mibei

static func step(sim, f: Dictionary) -> void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	if f.step=="peer":
		for t:int in L.seats(sim,a,false):opts.append(F.peer_option(sim,f,"b5_res_peer",t))
		F.ask(sim,f,a,opts,true,ASK,"谋立：选择另一名角色，由其选择移除的备")
		return
	for key:String in sim._players[a].get("b5_reserve",[]):
		var op:Dictionary=sim._opt("b5_res_name",-1,-1,key,f.effect)
		op.label=F.C.card_name(key)
		opts.append(op)
	F.ask(sim,f,int(f.target),opts,f.effect==XING,ASK,"移除一项牌名，从牌堆获得一张同名牌")

static func apply(sim, who:int, op:Dictionary, f:Dictionary)->void:
	var a:=int(f.source)
	match String(op.action):
		"pass":F.close(sim)
		"b5_res_peer":
			f.target=int(op.target)
			f.step="name"
		"b5_res_name":
			var key:=String(op.effective)
			var skill:=String(f.effect)
			sim._players[a].b5_reserve.erase(key)
			if skill==MOU:sim._players[a].b5_mouli_phase=F.epoch(sim)
			F.close(sim)
			L.skill(sim,a,skill)
			for id:int in sim._deck:
				if sim._cards[id].type==key:
					gain(sim,who,[id],skill)
					break
