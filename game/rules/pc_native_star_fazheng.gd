extends RefCounted
## PC 普通模式。藏铗禁止自己使用，不采用移动端“别人必须弃牌”的分支。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "b5_star_fazheng"
const ASK := "pc_native_star5_fazheng_choice"
const PLAY := "pc_native_star5_fazheng_play"
const CANG := "star_cangjia"
const DUO := "star_duohui"
const YUE := "star_yueyuan"
const SUITS := {"heart":"红桃","diamond":"方片","spade":"黑桃","club":"梅花"}

static func gained(sim,a:int,ids:Array)->void:
	if ids.is_empty() or (sim._active==a and sim._phase=="play") or not sim._has_skill(a,CANG):return
	var marks:Array=sim._players[a].get("b11_cang",[]);var before:=marks.size()
	for id:int in ids:
		var suit:=String(sim.Wu.suit(sim,a,id))
		if SUITS.has(suit) and suit not in marks:marks.append(suit)
	if marks.size()==before:return
	sim._players[a].b11_cang=marks
	sim._emit("skill",{"actor":a,"skill":CANG,"native_sound_time":1})
	sim._emit("skill_suits",{"actor":a,"skill":CANG,"suits":marks.duplicate()})

static func allows(sim,a:int,o:Dictionary,reply:=false)->bool:
	if sim._active!=a or sim._phase!="play" or not sim._has_skill(a,CANG):return true
	if not reply and o.action not in ["use","bluff"]:return true
	# CangJia.affectFilter L175–182 checks the effective single physical material;
	# a cost paid to activate a skill is not itself a used card.
	var ids:Array=o.get("materials",[int(o.card)] if int(o.get("card",-1))>=0 else [])
	if ids.size()!=1:return true
	return sim.Wu.suit(sim,a,int(ids[0])) in sim._players[a].get("b11_cang",[])

static func prepare(sim,t:int)->bool:
	if G.transferable(sim,t).is_empty():return false
	for a:int in L.seats(sim,t,false):
		var p:Dictionary=sim._players[a]
		if not sim._has_skill(a,DUO) or p.get("b11_duo_epoch",-1)==F.epoch(sim):continue
		p.b11_duo_epoch=F.epoch(sim);F.start(sim,FRAME,a,DUO,"gift",{"target":t})
		return true
	return false

static func _yue_ready(sim,a:int)->bool:
	if not sim._has_skill(a,YUE) or sim._players[a].get("b11_cang",[]).is_empty() or sim._hero_turn.used.get(YUE,-1)==F.epoch(sim):return false
	# YueYuan.lua:94–106 checks the currently active CangJia spell, not ownership or stale suit data.
	return not sim._native_110_skill_cast_rules() or (sim._active==a and sim._phase=="play" and sim._has_skill(a,CANG))

static func append_play(sim,a:int,opts:Array[Dictionary])->void:
	if _yue_ready(sim,a):
		opts.append(F.root(sim,PLAY,YUE,"跃渊：摸牌并清除一种记录"))

static func play(sim,a:int)->void:
	if sim._native_110_skill_cast_rules():
		if _yue_ready(sim,a):F.start(sim,FRAME,a,YUE,"erase")
		return
	var n:=int(sim._players[a].get("b11_cang",[]).size())
	if n==0:return
	sim._hero_turn.used[YUE]=F.epoch(sim);L.skill(sim,a,YUE)
	F.start(sim,FRAME,a,YUE,"erase");sim._draw(a,n,[],YUE)

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var opts:Array[Dictionary]=[]
	if not sim._present(a) or (t>=0 and not sim._present(t)):F.close(sim);return
	match String(f.step):
		"gift":
			for id:int in G.transferable(sim,t):opts.append(F.card_option(sim,f,"b11_fa_give",id))
			F.ask(sim,f,t,opts,true,ASK,"堕洄：准备阶段，你可交给星法正一张牌")
		"return":
			for id:int in G.transferable(sim,a):
				if id!=int(f.given) and sim.Wu.suit(sim,a,id)==f.suit:opts.append(F.card_option(sim,f,"b11_fa_return",id))
			opts.append(F.choice(sim,f,"b11_fa_draw","令原赠牌者摸一张牌"))
			F.ask(sim,f,a,opts,false,ASK,"堕洄：须交另一张同花色的牌，否则令其摸牌")
		"erase":
			var draft:bool=sim._native_110_skill_cast_rules()
			if draft and not _yue_ready(sim,a):F.close(sim);return
			for suit:String in sim._players[a].get("b11_cang",[]):
				opts.append(F.choice(sim,f,"b11_fa_clear_"+suit,"清除"+SUITS[suit]))
			F.ask(sim,f,a,opts,draft,ASK,"跃渊：清除一种记录，摸牌不产生新记录")

static func apply(sim,_who:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target)
	match String(o.action):
		"pass":F.close(sim)
		"b11_fa_give":
			var id:=int(o.card);f.given=id;f.suit=String(sim.Wu.suit(sim,t,id));f.step="return"
			L.skill(sim,a,DUO)
			if G.send(sim,t,a,[id],DUO)!=1:F.close(sim)
		"b11_fa_return":F.close(sim);G.send(sim,a,t,[int(o.card)],DUO)
		"b11_fa_draw":F.close(sim);sim._draw(t,1,[],DUO)
		_:
			if String(o.action).begins_with("b11_fa_clear_"):
				var suit:=String(o.action).trim_prefix("b11_fa_clear_")
				if sim._native_110_skill_cast_rules():
					if f.effect!=YUE or f.step!="erase" or not _yue_ready(sim,a) or suit not in sim._players[a].b11_cang:
						F.close(sim);return
					var n:=int(sim._players[a].b11_cang.size())
					F.close(sim)
					# The selection, not opening the view, is the single effective cast.
					sim._hero_turn.used[YUE]=F.epoch(sim);L.skill(sim,a,YUE);sim._draw(a,n,[],YUE)
					sim._players[a].b11_cang.erase(suit)
				else:
					sim._players[a].b11_cang.erase(suit);F.close(sim)
				sim._emit("skill_suits",{"actor":a,"skill":CANG,"suits":sim._players[a].b11_cang.duplicate()})

static func project(sim,a:int,state:Dictionary)->void:
	if sim._has_skill(a,CANG,true):state.cangjia=sim._players[a].get("b11_cang",[]).duplicate()
