extends RefCounted
## 4.6.1.0 笮融。业属于武将牌，不冒充手牌；佛宗三个 PC id 具有相同名但不同颜色豁免。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const D := preload("res://rules/pc_native_batch04_deck.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const Duel := preload("res://rules/pc_native_pindian.gd")
const Cap := preload("res://rules/pc_native_divine_awakening_rules.gd")
const FRAME := "b4_stupa"
const ASK := "pc_native_sp4_stupa_ask"
const PLAY := "pc_native_sp4_stupa_play"
const FU := "sp4_futu"
const JING := "sp4_jingtu"
const JIE := "sp4_jiebian"
const BLACK := "sp4_fozong_black"
const RED := "sp4_fozong_red"
const BOTH := "sp4_fozong_both"
const YE := "业"
const JIE_ID := 1442
const JIE_REWARD_MAX := 2

static func has(sim,a:int,key:String)->bool:
	return a>=0 and a<sim._seat_count and sim._present(a) and sim._has_skill(a,key)

static func color(s:String)->String:
	return "red" if s in ["heart","diamond"] else ("black" if s in ["club","spade"] else "")

static func sect(sim,a:int)->bool:
	return has(sim,a,BLACK) or has(sim,a,RED) or has(sim,a,BOTH)

static func sect_id(sim,a:int)->int:
	if has(sim,a,BLACK):return 1444
	if has(sim,a,RED):return 1445
	if has(sim,a,BOTH):return 1446
	return 0

static func project_portrait(sim, p: Dictionary, public: Dictionary) -> void:
	if p.hero != "pc_hero_851": return
	var a := int(p.id)
	# Retail 85101 motionMode tests active spells; 85102 spineMode tests ownership
	# and swaps the first two indices. Neither depends on the pending dialog branch.
	public.stupa_face = 1 if sim._has_skill(a, BLACK) else (2 if sim._has_skill(a, RED) else (3 if sim._has_skill(a, BOTH) else 0))
	public.stupa_spine = 1 if sim._has_skill(a, RED, true) else (2 if sim._has_skill(a, BLACK, true) else (3 if sim._has_skill(a, BOTH, true) else 0))


static func project_library(key: String) -> Dictionary:
	# FuTu:getRemoveZoneInfos and ClickCardLibrary. Only 1440 is public;
	# do not extend this policy to arbitrary faces stored on general cards.
	return {"label": YE, "tag": 1440, "public_faces": true} if key == YE else {}


static func project_choice(sim, d: Dictionary, f: Dictionary) -> void:
	if d.get("kind") != ASK or f.get("kind") != FRAME: return
	# FuTu/JingTu:getOptTips and the client card-page switch. Saved requests stay unchanged.
	match d.get("stage"):
		"shield":
			d.pc_hand_page = {"pile": YE, "tag": 1440, "action": "stupa_shield"}
			d.hint = "你可以发动浮图，将1张“业”置入弃牌堆，防止此伤害"
		"colour":
			d.pc_hand_page = {"pile": YE, "tag": 1440}
			d.hint = "你可以发动净土，选择一项执行"
		"hurt": d.hint = "请对1名角色造成%d点伤害" % int(f.black)
		"restore": d.hint = "请令1名角色加%d点体力上限并回复%d点体力" % [int(f.red), int(f.red)]

	if f.effect != JIE or not sim._native_stupa_jiebian(): return
	# JieBian:59–79,98–145,266–296. These are client view contracts;
	# the table never has to derive legal targets or cards from a tooltip.
	d.pc_reply_clock = true
	match d.stage:
		"challenge":
			d.pc_portrait_action = "stupa_compare"
			d.hint = "你可以发动劫辨，与满足条件的其他角色拼点"
		"first", "second":
			d.pc_hand_page = {"action": "stupa_face"}
			if d.stage == "first": d.pc_hand_page.merge({"pile": YE, "tag": 1440, "append": true})
			d.pc_compare = true
			var peer := String(sim._hero_profile(sim._players[int(f.peer)].hero).name)
			var source := String(sim._hero_profile(sim._players[int(f.source)].hero).name)
			d.hint = "若你赢，你对%s造成伤害或获得%s的牌" % [peer, peer] if d.stage == "first" else "若%s赢，%s对你造成伤害或获得你的牌" % [source, source]
		"reward":
			d.pc_labeled_options = true
			d.hint = "请选择一项执行"
		"take":
			d.target = int(f.peer)
			d.pc_zone_multi = {"spell": JIE_ID, "title": "劫辨", "max": JIE_REWARD_MAX, "treasure": sim._equip_slots().has("treasure")}
			d.hint = "请选择获得至多%d张牌" % JIE_REWARD_MAX


static func project_compare(f: Dictionary) -> Dictionary:
	# This projection has seats and commit status only. It is safe for every
	# viewer, including before either side has revealed any physical card.
	if f.get("kind") != FRAME or f.get("effect") != JIE or f.get("step") not in ["first", "second"]: return {}
	return {"actor": int(f.source), "target": int(f.peer), "skill": JIE, "spell": JIE_ID, "locked": f.step == "second"}


static func exempt(sim,a:int,id:int)->bool:
	var c:=color(G.Wu.suit(sim,a,id))
	return not c.is_empty() and (has(sim,a,BOTH) or (has(sim,a,BLACK) if c=="black" else has(sim,a,RED)))

static func lost(p:Dictionary,k:String)->bool:
	return k==FU and p.get("b4_stupa_replaced",false) and FU not in p.get("hero_gained",[])

static func outgoing(sim,f:Dictionary)->void:
	if f.get("b4_sect_added",false) or f.has("chain_from") or f.get("hero_damage_transfer",false):return
	f.b4_sect_added=true
	if sect(sim,int(f.source)):
		f.amount=int(f.get("amount",1))+1
		if sim._native_form_rules():f.b34_sect=sect_id(sim,int(f.source))

static func stats(sim)->Dictionary:
	if sim._v5_state.get("b4_stupa_book",{}).get("turn",-1)!=sim._turn:
		sim._v5_state.b4_stupa_book={"turn":sim._turn,"black":{},"red":{},"hurt_play":-1}
	return sim._v5_state.b4_stupa_book

static func observe(sim,kind:String,e:Dictionary)->void:
	if kind not in ["damage","heal"] or int(e.amount)<=0:return
	var b:=stats(sim)
	if kind=="damage" and sim._phase=="play":b.hurt_play=F.epoch(sim)
	if int(e.actor)<0:return
	var row:Dictionary=b.black if kind=="damage" else b.red
	var seat:=str(e.actor)
	row[seat]=int(row.get(seat,0))+int(e.amount)

static func _award(sim, a: int, requested: Array[String]) -> void:
	if requested.is_empty(): return
	var found := {}
	for id:int in sim._deck:
		var c := color(String(sim._cards[id].suit))
		if c not in requested or found.has(c): continue
		found[c] = id
		if found.size() == requested.size(): break
	# FuTu's colour enum and the authored play1 (red), play2 (black),
	# play3 (both). Emit one cue on the last actual store, not another
	# activation or a cue for a colour absent from the deck.
	var moment := (1 if found.has("red") else 0) + (2 if found.has("black") else 0)
	for c: String in requested:
		if not found.has(c): continue
		var id := int(found[c])
		sim._deck.erase(id)
		var ids:Array=L.pile(sim,a,YE).duplicate();ids.append(id);L._assign(sim,a,YE,ids)
		sim._native_pile_changed(true)
		var e: Dictionary = {"actor":a, "skill":FU, "pile":YE, "shown":sim._public_card(id)}
		if c == "red" or moment == 2:
			e.merge({"native_skill_cue": true, "native_spell_id": 1440, "skill_label": "浮图",
				"native_spell_index": moment, "native_sound_time": moment})
		sim._emit("general_store",e)

static func turn_end(sim)->void:
	var b:=stats(sim)
	for a:int in L.seats(sim,sim._active):
		if not has(sim,a,FU) or sim._players[a].get("b4_stupa_award",-1)==sim._turn:continue
		sim._players[a].b4_stupa_award=sim._turn
		var requested: Array[String] = []
		for c:String in ["black","red"]:
			var row:Dictionary=b[c]
			var n:=int(row.get(str(a),0))
			if n>0 and not L.seats(sim,a).any(func(t:int)->bool:return int(row.get(str(t),0))>n):requested.append(c)
		_award(sim, a, requested)

static func remove(sim,a:int,id:int)->bool:
	var ids:Array=L.pile(sim,a,YE)
	if id not in ids:return false
	ids.erase(id);sim._native_pile_changed(false);return true

static func cleanup(sim,a:int)->void:
	for id:int in L.pile(sim,a,YE).duplicate():
		if remove(sim,a,id):sim._to_discard(id)

static func prevent(sim,f:Dictionary,n:int)->bool:
	var a:=int(f.target)
	if n<=0 or f.get("b4_stupa_asked",false) or not has(sim,a,FU) or L.pile(sim,a,YE).is_empty():return false
	f.b4_stupa_asked=true;f.amount=n;f.step="b69_commit_hp"
	F.start(sim,FRAME,a,FU,"shield",{"ref":int(f.id)});return true

static func append_play(sim,a:int,ops:Array[Dictionary])->void:
	if has(sim,a,JING) and not sim._players[a].get("b4_jing_used",false) and not L.pile(sim,a,YE).is_empty():
		ops.append(F.root(sim,PLAY,JING,"净土：选择要获得的业并结算限定技"))

static func play(sim,a:int)->void:
	F.start(sim,FRAME,a,JING,"colour")

static func peers(sim,a:int,active:int)->Array:
	if sim._players[a].hand.is_empty() and L.pile(sim,a,YE).is_empty():return []
	var minimum:int=L.seats(sim,a).map(func(t:int)->int:return int(sim._players[t].hp)).min()
	return L.seats(sim,a,false).filter(func(t:int)->bool:return (t==active or int(sim._players[t].hp)==minimum) and not sim._players[t].hand.is_empty() and not sim._has_skill(t,"qianjie"))

static func wants_end(sim)->bool:
	return L.seats(sim,sim._active).any(func(a:int)->bool:return has(sim,a,JIE))

static func play_end(sim,active:int)->bool:
	if stats(sim).hurt_play==F.epoch(sim):return false
	for a:int in L.seats(sim,active):
		if not has(sim,a,JIE) or sim._players[a].get("b4_jie_epoch",-1)==F.epoch(sim):continue
		sim._players[a].b4_jie_epoch=F.epoch(sim)
		if not peers(sim,a,active).is_empty():F.start(sim,FRAME,a,JIE,"challenge",{"active":active});return true
	return false

static func colour_ids(sim,a:int,c:String)->Array:
	return L.pile(sim,a,YE).filter(func(id:int)->bool:return color(String(sim._cards[id].suit))==c)

static func _locked(sim,f:Dictionary,a:int,t:int,id:int)->void:
	var left:=int(f.first)
	if sim._native_batch05() and sim.Wang11.bets(sim,f,[a,t],[left,id]):return
	var from_pile:bool=left in L.pile(sim,a,YE)
	if id not in sim._players[t].hand or (not from_pile and left not in sim._players[a].hand):F.close(sim);return
	sim._native_move_begin()
	if from_pile:remove(sim,a,left)
	else:sim._take(a,left,true)
	sim._take(t,id,true)
	sim._to_discard(left);sim._to_discard(id)
	if sim._native_batch05():sim.Wang11.pay(sim,f)
	var presentation := {}
	if sim._native_stupa_jiebian(): presentation.native_compare_spell = JIE_ID
	var winner := Duel.public_result(sim, a, t, left, id, JIE, presentation)
	f.step="reward" if winner==a else "lost"
	if sim._native_batch05():sim.Wang11.won(sim,f,[winner])
	sim._native_move_end()

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	if not sim._present(a):F.close(sim);return
	var t:=int(f.get("peer",-1))
	var opts:Array[Dictionary]=[]
	if f.step=="b11_stupa_locked":_locked(sim,f,a,t,int(f.b11_right));return
	var who:=a
	var optional:=false
	var hint:=""
	match String(f.step):
		"shield":
			optional=true;hint="浮图：可以将一张业置入弃牌堆，防止全部伤害"
			for id:int in L.pile(sim,a,YE):opts.append(F.card_option(sim,f,"stupa_shield",id))
		"colour":
			var nb:=colour_ids(sim,a,"black").size()
			var nr:=colour_ids(sim,a,"red").size()
			if nb:opts.append(F.choice(sim,f,"stupa_black","获得所有黑业并造成 %d 点伤害"%nb))
			if nr:opts.append(F.choice(sim,f,"stupa_red","获得所有红业并增加 %d 点上限、回复体力"%nr))
			if nb==nr and nb>1:opts.append(F.choice(sim,f,"stupa_both","背水：依次执行两项"))
			optional=true;hint="净土：选定后才消耗限定技"
		"hurt","restore":
			for peer:int in L.seats(sim,a):opts.append(F.peer_option(sim,f,"stupa_target",peer))
			hint="净土：选择伤害目标" if f.step=="hurt" else "净土：选择提高上限并回复的目标"
		"grant":
			var k:String=f.sect
			var p:Dictionary=sim._players[a]
			p.b4_stupa_replaced=true
			var gained:Array=p.get("hero_gained",[])
			gained.erase(FU)
			if k not in gained:gained.append(k)
			p.hero_gained=gained
			sim._emit("skill_gained",{"actor":a,"old_skill":FU,"skill":k,"source_skill":JING})
			F.close(sim);return
		"challenge":
			for peer:int in peers(sim,a,int(f.active)):opts.append(F.peer_option(sim,f,"stupa_compare",peer))
			optional=true;hint="劫辨：选择当前角色或体力最低的其他角色拼点"
		"first","second":
			who=a if f.step=="first" else t
			if not sim._present(who):F.close(sim);return
			for id:int in sim._players[who].hand:opts.append(F.card_option(sim,f,"stupa_face",id))
			if who==a:
				for id:int in L.pile(sim,a,YE):
					var o:=F.card_option(sim,f,"stupa_face",id);o.label="业 · "+String(o.label);opts.append(o)
			hint="劫辨：秘密选定拼点牌"
		"reward":
			if not sim._present(t):F.close(sim);return
			var name := String(sim._hero_profile(sim._players[t].hero).name)
			var native: bool = sim._native_stupa_jiebian()
			opts.append(F.choice(sim, f, "stupa_hit", "对%s造成伤害" % name if native else "对方受到1点伤害"))
			opts.append(F.choice(sim, f, "stupa_help", "令%s回复体力并获得其牌" % name if native else "令其回复1点并摸一张，然后获得其两张牌"))
		"draw_after":
			f.step="take"
			if sim._present(t):sim._draw(t,1,[],JIE)
			return
		"take":
			if not sim._present(t) or int(f.left)<=0:F.close(sim);return
			var zones: Array[Dictionary] = _reward_zones(sim, t)
			opts = _reward_sets(sim, f, zones) if sim._native_stupa_jiebian() else zones
			hint="劫辨：获得对方的一张手牌或装备（剩余%d张）"%int(f.left)
	F.ask(sim,f,who,opts,optional,ASK,hint)

static func _reward_zones(sim, target: int) -> Array[Dictionary]:
	return sim._zone_choices(target, false, -2).filter(func(z: Dictionary) -> bool:
		return z.action == "hidden" or G.AE.payable(sim, target, int(z.card)))


# Native multi-select replies carry total count and only the known cards.
# Offer canonical combinations of public slots and anonymous counts; no
# hidden ordinal, card ID or hand order is a recorded or selectable option.
static func _reward_sets(sim, f: Dictionary, zones: Array[Dictionary]) -> Array[Dictionary]:
	var target := int(f.peer)
	var hand_count := 0
	var visible_slots: Array[String] = []
	for z: Dictionary in zones:
		if z.action == "hidden": hand_count = int(sim._players[target].hand.size())
		else: visible_slots.append(String(z.action).trim_prefix("remove_"))
	var result: Array[Dictionary] = []
	for hidden_count in range(1, mini(hand_count, JIE_REWARD_MAX) + 1):
		result.append(_reward_option(sim, f, hidden_count, []))
	for i in visible_slots.size():
		var slot := visible_slots[i]
		result.append(_reward_option(sim, f, 0, [slot]))
		if hand_count > 0: result.append(_reward_option(sim, f, 1, [slot]))
		for j in range(i + 1, visible_slots.size()):
			result.append(_reward_option(sim, f, 0, [slot, visible_slots[j]]))
	return result


static func _reward_option(sim, f: Dictionary, hidden: int, slots: Array) -> Dictionary:
	slots.sort()
	var o := F.choice(sim, f, "stupa_take_set", "获得%d张牌" % (hidden + slots.size()), -1, int(f.peer))
	o.id += ":%d:%s" % [hidden, ",".join(slots)]
	o.zone_selection = {"hand": hidden, "slots": slots, "count": hidden + slots.size()}
	return o


static func _take_reward(sim, actor: int, target: int, selection: Dictionary) -> void:
	# Only submit's offered options reach here, as a single transaction.
	var zones := _reward_zones(sim, target)
	sim._native_move_begin()
	for z: Dictionary in zones:
		if z.action == "hidden":
			for _i in int(selection.hand): sim._snatch_card(actor, target, z, JIE)
		elif String(z.action).trim_prefix("remove_") in selection.slots:
			sim._snatch_card(actor, target, z, JIE)
	sim._native_move_end()


static func apply(sim,actor:int,o:Dictionary,f:Dictionary)->void:
	var a:=int(f.source)
	var t:=int(f.get("peer",-1))
	var id:=int(o.get("card",-1))
	if o.action=="pass":F.close(sim);return
	match String(f.step):
		"shield":
			var ref:=int(f.ref)
			F.close(sim)
			if remove(sim,a,id):
				for parent:Dictionary in sim._frames:
					if parent.id==ref:parent.step="b4_stupa_prevented";break
				sim._to_discard(id)
				# Trigger index 4. SoundCfg has this voice pool, but the FuTu
				# rig in this build has no play4 to present on a prevention.
				sim._emit("skill", {"actor": a, "skill": FU, "native_sound_time": 4})
		"colour":
			var cb:Array=colour_ids(sim,a,"black") if o.action!="stupa_red" else []
			var cr:Array=colour_ids(sim,a,"red") if o.action!="stupa_black" else []
			var ids:Array=cb+cr
			if ids.is_empty():F.close(sim);return
			sim._players[a].b4_jing_used=true
			f.black=cb.size();f.red=cr.size();f.sect=BOTH if not cb.is_empty() and not cr.is_empty() else (BLACK if not cb.is_empty() else RED)
			f.step="hurt" if not cb.is_empty() else "restore"
			# JingTu:getPlaySkillSoundIndex returns the accepted branch index.
			var sound_time := 1 if o.action == "stupa_black" else (2 if o.action == "stupa_red" else 3)
			sim._emit("skill", {"actor": a, "skill": JING, "native_sound_time": sound_time})
			for card:int in ids:
				if remove(sim,a,card):sim._ordering.append(card)
			D.gain(sim,a,ids,JING)
		"hurt":
			f.step="restore" if int(f.red)>0 else "grant"
			sim._new_frame("damage",{"source":a,"target":int(o.target),"effect":JING,"material":-1,"amount":int(f.black)})
		"restore":
			f.step="grant";Cap.max_hp(sim,int(o.target),int(f.red),JING,a);sim._heal(a,int(o.target),JING,int(f.red))
		"challenge":
			f.peer=int(o.target);f.step="first"
			sim._emit("skill", {"actor": a, "skill": JIE, "native_sound_time": 0})
		"first":f.first=id;f.step="second"
		"second":
			if sim._native_batch05():f.b11_right=id;f.step="b11_stupa_locked"
			_locked(sim,f,a,t,id)
		"reward":
			if o.action=="stupa_hit":F.close(sim);F.damage(sim,a,t,JIE)
			else:f.step="draw_after";f.left=2;sim._heal(a,t,JIE)
		"take":
			if o.action == "stupa_take_set":
				F.close(sim)
				_take_reward(sim, a, t, o.zone_selection)
			else:
				f.left-=1;sim._snatch_card(a,t,o,JIE)
