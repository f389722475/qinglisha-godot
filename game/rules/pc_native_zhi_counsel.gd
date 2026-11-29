extends RefCounted
## Xun Chen (845..847) and Fei Yi (12056/985). Match tokens, not client UI
## selections, own the marks. A canceled or prevented hit never becomes the previous damaging card.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const Deck := preload("res://rules/pc_native_batch04_deck.gd")
const Stock := preload("res://rules/pc_native_zhi_supplies.gd")
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const Targets := preload("res://content/pc_target_draft.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const H := preload("res://rules/pc_native_yj5_household.gd")
const FRAME := "b5_zhi_counsel"
const ASK := "pc_native_zhi5_counsel_choice"
const PLAY := "pc_native_zhi5_counsel_play"
const WEI := "zhi_weipo"
const CHEN := "zhi_chenshi"
const MOU := "zhi_moushi"
const JIAN := "zhi_jianyu"
const JIAN_PAIR := "pc_jianyu_pair"
const JIAN_HINT := "你可选择2名角色，令2人中被对方用牌的角色摸1张牌"
const SHENG := "zhi_shengxi"
const REDEEM := "zhi_weipo_redeem"
const WEIPO_DECLARE := "pc_weipo_declare"
const WEIPO_PAY := "pc_weipo_pay"
const WEIPO_NOTICE := "pc_weipo_stock_missing"
const WEIPO_HINT := "你可令1名角色弃置【杀】，以获得一张指定的牌"
const WEIPO_CHOOSER_HINT := "选择一个牌名，其可弃置【杀】获得你指定的牌"

static func project(sim, t: int, state: Dictionary, owned := false) -> void:
	var p: Dictionary = sim._players[t]
	if sim._native_092_skill_cast_rules():
		# Only the recipient is known to receive the declaration. This DTO
		# carries the badge text, never source eligibility or an inventory lookup.
		var badges: Array[Dictionary] = []
		if owned and p.alive:
			for mark: Dictionary in p.get("b5_weipo", []):
				badges.append({"card": String(mark.card)})
		if not badges.is_empty():state.pc_weipo_badges = badges
		var suit := String(p.get("b5_last_hurt_suit", ""))
		if p.alive and suit in F.C.SUITS and sim._has_skill(t, MOU, true):
			state.pc_moushi_suit = suit
	elif not p.get("b5_weipo",[]).is_empty():
		state.weipo = p.b5_weipo.duplicate(true)
	if p.has("b5_jian_pair"):state.jianyu = p.b5_jian_pair.duplicate()
	if sim._native_091_skill_cast_rules() and p.alive:
		var sources: Array[int] = []
		for source: int in range(sim._players.size()):
			var pair: Array = sim._players[source].get("b5_jian_pair", [])
			if pair.size() == 2 and t in pair and sim._present(source):
				sources.append(source)
		if not sources.is_empty():state.pc_jianyu_sources = sources

static func project_shengxi(d: Dictionary, f: Dictionary) -> void:
	if (d.get("kind") != ASK or d.get("effect") != SHENG or f.get("kind") != FRAME
			or f.get("effect") != SHENG or f.get("source") != d.get("actor")
			or d.get("stage") != f.get("step") or d.get("stage") not in ["prepare", "end"]):
		return
	var prepare: bool = f.step == "prepare"
	var spec := {"spell": 985, "stage": String(f.step), "frame": int(f.id), "pass": "",
		"hint": "你可发动生息，获得1张调剂盐梅" if prepare else "你可发动生息，选择一项发动"}
	if prepare:
		spec.invoke = ""
	else:
		spec.draw = ""
		spec.names = []
		spec.chooser_hint = "你可发动生息，获得1张指定的智囊牌"
	for opt: Dictionary in d.options:
		match String(opt.action):
			"pass": spec.pass = String(opt.id)
			"b5_sheng_salt":
				if prepare: spec.invoke = String(opt.id)
			"b5_sheng_draw":
				if not prepare: spec.draw = String(opt.id)
			"b5_sheng_name":
				var key := String(opt.effective)
				if not prepare and Shi.COUNSEL_SPELLS.has(key):
					# The retail dialog clones the announced list, never the deck.
					spec.names.append({"spell": int(Shi.COUNSEL_SPELLS[key]), "sub_type": 0, "id": String(opt.id)})
	d.pc_counsel_offer = spec
	d.pc_reply_clock = true

static func turn_start(sim, a: int) -> void:
	var p: Dictionary = sim._players[a]
	# This hook is entered before face-down turn skipping. No actual turn
	# begins in that case; an ordinary extra turn, on the other hand, counts.
	if not sim._present(a) or p.get("hero_face_down",false) or p.get("b5_counsel_start",-1) == sim._turn:return
	p.b5_counsel_start = sim._turn
	p.erase("b5_jian_pair")
	if sim._has_skill(a,WEI):
		for recipient: Dictionary in sim._players:recipient.erase("b5_weipo")

static func _sha(sim, a: int) -> Array:
	return F.payables(sim,a).filter(func(id: int) -> bool:return id in sim._players[a].hand and sim._cards[id].type == "sha")

static func append_play(sim, a: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[a]
	if sim._native_092_skill_cast_rules():
		var marks: Array = p.get("b5_weipo", [])
		if _weipo_declare_available(sim, a):
			opts.append(F.root(sim, PLAY, WEI, WEIPO_HINT))
		elif not marks.is_empty() and not sim._weipo_payment_cards(a).is_empty():
			for mark: Dictionary in marks:
				var binding := weipo_binding(int(mark.giver))
				var op := F.root(sim, PLAY, WEI, _weipo_pay_hint(mark))
				op.id += ":" + binding
				op.ui_key = binding
				op.skill_key = binding
				opts.append(op)
	else:
		if sim._has_skill(a,WEI) and p.get("b5_wei_turn",-1) != sim._turn:opts.append(F.root(sim,PLAY,WEI,"危迫：指定角色及牌名"))
		if not p.get("b5_weipo",[]).is_empty() and not _sha(sim,a).is_empty():opts.append(F.root(sim,PLAY,REDEEM,"移去危迫并弃置一张杀"))
	if sim._has_skill(a,JIAN) and p.get("b5_jian_round",-1) != sim._round and L.seats(sim,a).size() >= 2:
		opts.append(F.root(sim,PLAY,JIAN,"谏喻：选择两名不同的角色"))


static func weipo_binding(source: int) -> String:
	return "%s:%d" % [REDEEM, source]


static func weipo_declare_id(target: int, spell: int, sub_type: int) -> String:
	return "%s:%d:%d:%d" % [WEIPO_DECLARE, target, spell, sub_type]


static func weipo_pay_id(source: int, card: int) -> String:
	return "%s:%d:%d" % [WEIPO_PAY, source, card]


static func weipo_handles(id: String) -> bool:
	return id.begins_with(WEIPO_DECLARE + ":") or id.begins_with(WEIPO_PAY + ":")


static func _weipo_key(spell: int, sub_type: int) -> String:
	# The current local rules catalogue has these three ordinary 智囊
	# faces and 兵临城下※, each in its printed (0) subtype only.
	if sub_type != 0:
		return ""
	return Stock.SIEGE if spell == 848 else String(Shi.COUNSEL_SPELLS.find_key(spell) if spell in Shi.COUNSEL_SPELLS.values() else "")


static func _weipo_names(sim) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if sim._setup.has("weipo_zhinang"):
		rows.assign(sim._setup.weipo_zhinang.duplicate(true))
	else:
		# Standalone authored match default, not a claim about online queues.
		for key: String in Shi.COUNSEL:
			rows.append({"spell": int(Shi.COUNSEL_SPELLS[key]), "sub_type": 0})
	# Retail copies the announced list and appends 848; never query inventory.
	rows.append({"spell": 848, "sub_type": 0})
	return rows


static func valid_weipo_names(raw: Variant) -> bool:
	if not raw is Array or raw.size() > Shi.COUNSEL.size():
		return false
	var seen := {}
	for row: Variant in raw:
		if not row is Dictionary or row.size() != 2 or not row.has("spell") or not row.has("sub_type"):
			return false
		if not (row.spell is int or row.spell is float) or not (row.sub_type is int or row.sub_type is float):
			return false
		if not (row.spell >= 5 and row.spell <= 13) or row.spell != int(row.spell):
			return false
		var spell := int(row.spell)
		if spell not in Shi.COUNSEL_SPELLS.values() or row.sub_type != 0 or seen.has(spell):
			return false
		seen[spell] = true
	return true


static func _weipo_declare_available(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	return sim._active == actor and sim._phase == "play" and sim._present(actor) and sim._has_skill(actor, WEI) \
		and p.get("b5_weipo", []).is_empty() and p.get("b5_wei_turn", -1) != sim._turn


static func _weipo_pay_hint(mark: Dictionary) -> String:
	return "你可弃置一张【杀】，随机获得一张【%s】" % F.C.card_name(String(mark.card))


static func weipo_buttons(sim, actor: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not sim._present(actor):
		return rows
	for mark: Dictionary in sim._players[actor].get("b5_weipo", []):
		rows.append({"spell": 845, "key": WEI, "ui_key": weipo_binding(int(mark.giver)),
			"name": "危迫", "variant": "default", "enabled": true})
	return rows


static func _weipo_play_draft(sim, actor: int, d: Dictionary) -> Dictionary:
	if d.get("kind") != "play" or d.get("actor") != actor or not _weipo_declare_available(sim, actor):
		return {}
	if not d.options.any(func(op: Dictionary) -> bool: return op.action == PLAY and op.get("skill") == WEI and not op.has("ui_key")):
		return {}
	return {"seats": L.seats(sim, actor), "min": 1, "max": 1, "can_cancel": true, "hint": WEIPO_HINT,
		"names": _weipo_names(sim), "chooser_hint": WEIPO_CHOOSER_HINT, "weipo": true}


static func _weipo_pay_draft(sim, actor: int, d: Dictionary, binding: String, mark: Dictionary, cards: Array[int]) -> Dictionary:
	if d.get("kind") != "play" or d.get("actor") != actor or sim._active != actor or sim._phase != "play" or not sim._present(actor):
		return {}
	if not d.options.any(func(op: Dictionary) -> bool: return op.action == PLAY and op.get("ui_key") == binding):
		return {}
	var spec := MaterialEdit.make(cards, 1, 1)
	if not spec.is_empty():
		spec.merge({"weipo": true, "source": int(mark.giver), "hint": _weipo_pay_hint(mark), "can_cancel": true})
	return spec


static func project_weipo_play(sim, actor: int, d: Dictionary) -> void:
	var target := _weipo_play_draft(sim, actor, d)
	if not target.is_empty():
		if not d.has("pc_target_play"):d.pc_target_play = {}
		d.pc_target_play[WEI] = target
	var marks: Array = sim._players[actor].get("b5_weipo", [])
	if marks.is_empty():
		return
	var cards: Array[int] = sim._weipo_payment_cards(actor)
	for mark: Dictionary in marks:
		var binding := weipo_binding(int(mark.giver))
		var spec := _weipo_pay_draft(sim, actor, d, binding, mark, cards)
		if not spec.is_empty():
			if not d.has("pc_material_play"):d.pc_material_play = {}
			d.pc_material_play[binding] = spec


static func checked_weipo(sim, actor: int, d: Dictionary, id: String) -> Dictionary:
	if id.length() > 72 or d.get("kind") != "play" or d.get("actor") != actor:
		return {}
	var f := id.split(":")
	for i in range(1, f.size()):
		if not f[i].is_valid_int():
			return {}
	if f.size() == 4 and f[0] == WEIPO_DECLARE:
		var target := int(f[1])
		var spell := int(f[2])
		var sub := int(f[3])
		var spec := _weipo_play_draft(sim, actor, d)
		if spec.is_empty() or id != weipo_declare_id(target, spell, sub):
			return {}
		var peers: Array[int] = [target]
		if Targets.valid(spec, peers) and {"spell": spell, "sub_type": sub} in spec.names:
			var key := _weipo_key(spell, sub)
			if not key.is_empty():
				return {"id": id, "action": WEIPO_DECLARE, "skill": WEI, "target": target,
					"spell": spell, "sub_type": sub, "effective": key, "card": -1}
	elif f.size() == 3 and f[0] == WEIPO_PAY:
		var giver := int(f[1])
		var card := int(f[2])
		if id != weipo_pay_id(giver, card):
			return {}
		for mark: Dictionary in sim._players[actor].get("b5_weipo", []):
			if mark.giver != giver:
				continue
			var spec := _weipo_pay_draft(sim, actor, d, weipo_binding(giver), mark, sim._weipo_payment_cards(actor))
			var ids: Array[int] = [card]
			if not spec.is_empty() and MaterialEdit.can_submit(spec, ids, -1):
				return {"id": id, "action": WEIPO_PAY, "skill": WEI, "target": -1, "giver": giver, "card": card}
	return {}


static func commit_weipo(sim, actor: int, op: Dictionary) -> void:
	if op.action == WEIPO_DECLARE:
		var holder: Dictionary = sim._players[int(op.target)]
		var marks: Array = holder.get("b5_weipo", [])
		marks.append({"giver": actor, "card": String(op.effective), "spell": int(op.spell), "sub_type": int(op.sub_type)})
		holder.b5_weipo = marks
		sim._players[actor].b5_wei_turn = sim._turn
		L.skill(sim, actor, WEI)
		return
	var holder: Dictionary = sim._players[actor]
	var marks: Array = holder.b5_weipo
	for index in marks.size():
		if int(marks[index].giver) != int(op.giver):
			continue
		var mark: Dictionary = marks.pop_at(index)
		if marks.is_empty():holder.erase("b5_weipo")
		sim._discard_held(actor, int(op.card), WEI)
		# There is no Sha cast or guaranteed reward. A failed random lookup
		# still consumes both the real discard and this one attached state.
		if not Stock.take(sim, actor, String(mark.card), WEI, true):
			sim._emit(WEIPO_NOTICE, {"actor": actor, "skill": WEI, "declared": String(mark.card)})
		sim._emit("mark_spent", {"actor": actor, "target": actor, "skill": WEI})
		return


static func jian_play_targets(sim, actor: int, d: Dictionary) -> Dictionary:
	if (d.get("kind") != "play" or d.get("actor") != actor or sim._active != actor
			or sim._phase != "play" or not sim._present(actor) or not sim._has_skill(actor,JIAN)
			or sim._players[actor].get("b5_jian_round",-1) == sim._round):
		return {}
	if not d.options.any(func(opt: Dictionary) -> bool: return opt.action == PLAY and opt.get("skill") == JIAN):
		return {}
	var seats := L.seats(sim,actor)
	if seats.size() < 2:return {}
	return {"seats": seats, "min": 2, "max": 2, "can_cancel": false, "hint": JIAN_HINT}

static func checked_jian_pair(sim, actor: int, d: Dictionary, wire: String) -> Dictionary:
	var choice := Targets.checked_choice(jian_play_targets(sim,actor,d),wire)
	if not choice.is_empty():
		choice.action = JIAN_PAIR
		choice.skill = JIAN
	return choice

static func set_jian_pair(sim, actor: int, pair: Array) -> void:
	sim._players[actor].b5_jian_pair = pair.duplicate()
	sim._players[actor].b5_jian_round = sim._round
	L.skill(sim,actor,JIAN)

static func open(sim, a: int, key: String) -> void:
	var stages := {WEI:"wei_peer",REDEEM:"redeem_mark",JIAN:"jian_a"}
	F.start(sim,FRAME,a,key,stages[key])

static func prepare(sim, a: int) -> bool:
	if not sim._has_skill(a,SHENG) or sim._hero_turn.get("b5_sheng_pre",-1) == F.epoch(sim):return false
	sim._hero_turn.b5_sheng_pre = F.epoch(sim)
	F.start(sim,FRAME,a,SHENG,"prepare")
	return true

static func end_phase(sim, a: int) -> bool:
	var p: Dictionary = sim._players[a]
	if sim._hero_turn.get("turned_skip",false) or not sim._has_skill(a,SHENG) or p.get("b5_used_turn",-1) != sim._turn or p.get("b5_hit_turn",-1) == sim._turn or sim._hero_turn.get("b5_sheng_end",-1) == F.epoch(sim):return false
	sim._hero_turn.b5_sheng_end = F.epoch(sim)
	F.start(sim,FRAME,a,SHENG,"end")
	return true

static func observe(sim, kind: String, e: Dictionary) -> void:
	var a := int(e.actor)
	if a == sim._active and F.is_use(kind,e):sim._players[a].b5_used_turn = sim._turn
	if kind != "use" or sim._frames.is_empty():return
	var c: Dictionary = sim._frames.back()
	if c.kind != "card" or c.source != a or c.effect != e.card:return
	# Use the announced face (e.g. HongYan), before movement changes ownership.
	var faces: Array = [e.shown] if e.has("shown") else e.get("materials",[])
	var s := ""
	for face: Dictionary in faces:
		if s == "":s = String(face.get("suit",""))
		elif s != face.get("suit",""):
			s = ""
			break
	c.b5_use_suit = s

static func stamp_damage(sim, hit: Dictionary) -> void:
	var parent: Dictionary = {} if sim._frames.is_empty() else sim._frames.back()
	if not parent.is_empty() and parent.kind == "damage" and hit.has("chain_from"):
		if parent.has("b5_card_suit"):hit.b5_card_suit = parent.b5_card_suit
		if parent.has("b5_usage_ref"):hit.b5_usage_ref=parent.b5_usage_ref
		return
	var id := int(hit.get("material",-1))
	if hit.effect == "shandian" and id >= 0:
		hit.b5_card_suit = String(sim._cards[id].suit)
		return
	var c := H.parent_card(sim,int(hit.sp4_sha_ref)) if hit.has("sp4_sha_ref") else parent
	if c.is_empty() or c.kind != "card" or c.effect != hit.effect:return
	hit.b5_usage_ref=int(c.id)
	if c.has("b5_use_suit"):
		hit.b5_card_suit = c.b5_use_suit
	else:
		# Some forced card uses have no public 'use' face. Apply the printed
		# material only for a true single-card use; no-suit is not a matching suit.
		var ids: Array = c.get("materials",[id] if id >= 0 else [])
		hit.b5_card_suit = String(sim._cards[int(ids[0])].suit) if ids.size() == 1 and int(ids[0]) >= 0 else ""

static func committed(sim, hit: Dictionary, source: int, target: int) -> void:
	if hit.has("b5_usage_ref"):
		var card:=H.parent_card(sim,int(hit.b5_usage_ref))
		if not card.is_empty():card.b5_caused_damage=true
	if source>=0 and source == sim._active:sim._players[source].b5_hit_turn = sim._turn
	if hit.has("b5_card_suit"):sim._players[target].b5_last_hurt_suit = hit.b5_card_suit

static func prevents(sim, hit: Dictionary) -> bool:
	var t := int(hit.target)
	var s := String(hit.get("b5_card_suit",""))
	if s.is_empty() or not sim._has_skill(t,MOU) or sim._players[t].get("b5_last_hurt_suit","") != s:return false
	L.skill(sim,t,MOU)
	hit.b5_prevent_key = MOU
	hit.step = "b5_zhi_prevented"
	return true

static func designated(sim, c: Dictionary) -> bool:
	if c.get("delay_resolution",false) or (c.effect == "sha" and c.step != "sha_specify"):return false
	var a := int(c.source)
	var targets: Array = sim._native_declared_targets(c)
	if sim._phase == "play" and a == sim._active:
		for owner: int in L.seats(sim,a):
			var pair: Array = sim._players[owner].get("b5_jian_pair",[])
			if a not in pair:continue
			var peer := int(pair[1 - pair.find(a)])
			if peer not in targets or not sim._present(peer):continue
			var stamp := "b5_jian_" + str(owner)
			if c.get(stamp,false):continue
			c[stamp] = true
			L.skill(sim,owner,JIAN)
			sim._draw(peer,1,[],JIAN)
			return true
	if c.effect != Stock.SIEGE or targets.is_empty():return false
	# The user's gift is considered before the target's; the second inspects
	# the *new* top three. More than one ChenShi owner has separate choices.
	for role in 2:
		var givers: Array = [a] if role == 0 else targets
		for giver: int in givers:
			if giver < 0 or not sim._present(giver):continue
			for owner: int in L.seats(sim,a):
				if owner == giver or not sim._has_skill(owner,CHEN):continue
				var stamp := "b5_chen_%d_%d_%d" % [role,giver,owner]
				if c.get(stamp,false):continue
				c[stamp] = true
				if G.transferable(sim,giver).is_empty():continue
				F.start(sim,FRAME,owner,CHEN,"chen_gift",{"giver":giver,"role":role})
				return true
	return false

## ChenShi.lua 23–71 is a reply from the source or target of the ordinary
## Siege card. Reuse the material selector; the single-card legal op remains
## authoritative, including an optional pass on the same request.
static func project_chenshi(sim, d: Dictionary, f: Dictionary) -> void:
	if (d.get("kind") != ASK or d.get("effect") != CHEN or d.get("stage") != "chen_gift"
			or f.get("kind") != FRAME or f.get("effect") != CHEN or f.get("step") != "chen_gift"
			or int(d.get("actor", -1)) != int(f.get("giver", -2))):
		return
	var role := int(f.get("role", -1))
	if role not in [0, 1]:
		return
	var spec := MaterialEdit.make(MaterialEdit.cards(d, "b5_zhi_gift"), 1, 1)
	if spec.is_empty():
		return
	var owner := int(f.get("source", -1))
	var owner_name := "其"
	if owner >= 0 and owner < sim._players.size() and sim._present(owner):
		var hero := String(sim._players[owner].hero)
		owner_name = String(sim._hero_profile(hero).get("name", "其"))
	var hint := "你可将1张牌给予%s，可能%s杀的数量" % [owner_name, "提高" if role == 0 else "减少"]
	spec.hint = hint
	d.hint = hint
	d.pc_material_edit = spec
	d.pc_chenshi_gift = true
	d.pc_chenshi_owner = owner_name
	d.pc_reply_clock = true

static func _filter(sim, owner: int, want_sha: bool) -> void:
	var top := Deck.lift(sim,3)
	var thrown: Array = []
	var kept: Array = []
	for id: int in top:
		if (sim._cards[id].type == "sha") == want_sha:thrown.append(id)
		else:kept.append(id)
	Deck.stack(sim,kept,true)
	Deck.reveal(sim,owner,CHEN,thrown)
	Deck.discard(sim,thrown)

static func step(sim, f: Dictionary) -> void:
	var a := int(f.source)
	var who := a
	var opts: Array[Dictionary] = []
	var optional := false
	var tip := ""
	match String(f.step):
		"wei_peer","jian_a","jian_b":
			for t: int in L.seats(sim,a):
				if f.step == "jian_b" and t == int(f.first):continue
				opts.append(F.peer_option(sim,f,"b5_zhi_peer",t))
			tip = "指定一名角色" if f.step != "jian_b" else "谏喻：指定另一名不同的角色"
			optional = true
		"wei_name":
			opts = Stock.names(sim,f,"b5_zhi_name",true)
			tip = "危迫：为该角色指定牌名"
		"redeem_mark":
			var marks: Array = sim._players[a].get("b5_weipo",[])
			for i in marks.size():
				var o: Dictionary = sim._opt("b5_zhi_mark",-1,-1,str(i),REDEEM)
				o.label = "移去危迫：%s" % F.C.card_name(String(marks[i].card))
				opts.append(o)
			tip = "选择要移去的危迫标记"
			optional = true
		"redeem_sha":
			for id: int in _sha(sim,a):opts.append(F.card_option(sim,f,"b5_zhi_sha",id))
			tip = "弃置一张杀"
			optional = true
		"chen_gift":
			who = int(f.giver)
			for id: int in G.transferable(sim,who):opts.append(F.card_option(sim,f,"b5_zhi_gift",id))
			tip = "陈势：可以交出一张牌，改变牌堆顶的杀"
			optional = true
		"prepare":
			opts.append(F.choice(sim,f,"b5_sheng_salt","获得调剂盐梅"))
			tip = "生息：可从游戏外或牌堆中获得调剂盐梅"
			optional = true
		"end":
			opts = Stock.names(sim,f,"b5_sheng_name")
			opts.append(F.choice(sim,f,"b5_sheng_draw","摸一张牌"))
			tip = "生息：可从牌堆中获得指定智囊或摸一张牌"
			optional = true
	F.ask(sim,f,who,opts,optional,ASK,tip)

static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var a := int(f.source)
	match String(op.action):
		"pass":F.close(sim)
		"b5_zhi_peer":
			if f.step == "jian_a":
				f.first = int(op.target)
				f.step = "jian_b"
			elif f.step == "jian_b":
				set_jian_pair(sim,a,[int(f.first),int(op.target)])
				F.close(sim)
			else:
				f.target = int(op.target)
				f.step = "wei_name"
		"b5_zhi_name":
			var p: Dictionary = sim._players[int(f.target)]
			var marks: Array = p.get("b5_weipo",[])
			marks.append({"giver":a,"card":String(op.effective)})
			p.b5_weipo = marks
			sim._players[a].b5_wei_turn = sim._turn
			L.skill(sim,a,WEI)
			F.close(sim)
		"b5_zhi_mark":
			f.mark = int(op.effective)
			f.step = "redeem_sha"
		"b5_zhi_sha":
			var marks: Array = sim._players[a].b5_weipo
			var mark: Dictionary = marks.pop_at(int(f.mark))
			F.close(sim)
			sim._discard_held(a,int(op.card),WEI)
			Stock.take(sim,a,String(mark.card),WEI,true)
			sim._emit("mark_spent",{"actor":a,"target":a,"skill":WEI,"declared":String(mark.card)})
		"b5_zhi_gift":
			var role := int(f.role)
			F.close(sim)
			if G.send(sim,actor,a,[int(op.card)],CHEN) > 0:
				L.skill(sim,a,CHEN)
				_filter(sim,a,role == 1)
		"b5_sheng_salt","b5_sheng_name","b5_sheng_draw":
			F.close(sim)
			var current: bool = sim._native_091_skill_cast_rules()
			if not current:
				L.skill(sim,a,SHENG)
			var gained := false
			if op.action == "b5_sheng_draw":
				var receipt: Array = []
				sim._draw(a,1,receipt,SHENG)
				gained = not receipt.is_empty()
			else:
				gained = Stock.take(sim,a,Stock.SALT if op.action == "b5_sheng_salt" else String(op.effective),
					SHENG,op.action == "b5_sheng_salt")
			if current and gained:
				L.skill(sim,a,SHENG)
