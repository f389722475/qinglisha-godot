extends RefCounted
## Retail 1297–1299: 未进入濒死者的救援限制，私下分配，正式乱武失血升级。
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_mougong_jiaxu"
const ASK := "pc_native_mougong_jiaxu_choice"
const WAN := "mou_wansha"
const LUAN := "mou_luanwu"
const WEI := "mou_weimu"


static func _frame(sim, actor: int, skill: String, stage: String, extra := {}) -> void:
	var data := {"source": actor, "target": -1, "effect": skill, "step": stage}
	data.merge(extra, true)
	sim._new_frame(FRAME, data)


static func peach_allowed(sim, actor: int) -> bool:
	var active := int(sim._active)
	if active < 0 or active == actor or not sim._present(active) or not sim._has_skill(active, WAN):
		return true
	return sim._frames.any(func(f: Dictionary) -> bool: return f.kind == "rescue" and int(f.target) == actor and int(sim._players[actor].hp) <= 0)


static func _cards(sim, owner: int, seat: int) -> Array[int]:
	var hand: Array[int] = sim._players[seat].hand.duplicate()
	if not sim._players[owner].get("b31_wan_advanced", false):
		return hand
	var all := Ledger.he(sim, seat)
	for row: Dictionary in sim._players[seat].judgment:
		all.append(int(row.id))
	return all


static func offer_wansha(sim, f: Dictionary) -> bool:
	var dying := int(f.target)
	for owner: int in Ledger.seats(sim, sim._active):
		if not sim._has_skill(owner, WAN):
			continue
		var p: Dictionary = sim._players[owner]
		var asked: Array = f.get("b31_wan_asked", [])
		if int(p.get("b31_wan_round", -1)) == sim._round or asked.has(owner) or _cards(sim, owner, dying).is_empty():
			continue
		asked.append(owner)
		f.b31_wan_asked = asked
		_frame(sim, owner, WAN, "wan_offer", {"target": dying})
		return true
	return false


static func upgrade(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if not sim._present(actor) or (p.get("b31_wan_advanced", false) and p.get("b31_wei_advanced", false)):
		return false
	_frame(sim, actor, LUAN, "jia_upgrade")
	return true


static func _count_target(sim, source: int, target: int) -> void:
	if target < 0 or source == target or not sim._present(target) or not sim._has_skill(target, WEI, true):
		return
	var p: Dictionary = sim._players[target]
	if int(p.get("b31_target_round", -1)) != sim._round:
		p.b31_target_round = sim._round
		p.b31_target_count = 0
	p.b31_target_count = int(p.b31_target_count) + 1


static func observe(sim, kind: String, event: Dictionary) -> void:
	var effect := String(event.get("card", ""))
	var source := int(event.get("actor", -1))
	if kind == "respond" and effect == "tao":
		_count_target(sim, source, int(event.get("target", -1)))
	if kind != "use" or sim._frames.is_empty() or C.definition(effect).get("kind", "") not in ["trick", "delayed"]:
		return
	var f: Dictionary = sim._frames.back()
	if f.kind != "card" or int(f.source) != source or effect != f.effect:
		return
	var faces: Array = [event.shown] if event.has("shown") else event.get("materials", [])
	if not faces.is_empty() and faces.all(func(face: Dictionary) -> bool: return face.get("suit", "") in ["club", "spade"]):
		f.b31_black_trick = true


static func on_declaration(sim, f: Dictionary, declared: Array) -> void:
	if f.get("delay_resolution", false) or f.get("b31_counted", false):
		return
	if (f.step != "sha_specify" if f.effect == "sha" else f.step != "start"):
		return
	var actor := int(f.source)
	for target: int in declared:
		if target != actor and sim._present(target) and sim._has_skill(target, WEI, true):
			f.b31_counted = true
			_count_target(sim, actor, target)


static func cancels(sim, f: Dictionary, target: int) -> bool:
	if (target < 0 or f.get("delay_resolution", false) or not f.get("b31_black_trick", false)
			or not sim._has_skill(target, WEI)):
		return false
	Ledger.skill(sim, target, WEI)
	sim._emit("card_ineffective", {"actor": f.source, "target": target, "card": f.effect, "skill": WEI})
	return true


static func round_open(sim) -> bool:
	if sim._round <= 1:
		return false
	for actor: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[actor]
		if (not p.get("b31_wei_advanced", false) or not sim._has_skill(actor, WEI)
				or int(p.get("b31_weimu_open", -1)) == sim._round):
			continue
		p.b31_weimu_open = sim._round
		var previous := int(p.get("b31_target_count", 0)) if int(p.get("b31_target_round", -1)) == sim._round - 1 else 0
		if previous > 1:
			continue
		var candidates: Array = sim._discard.filter(func(id: int) -> bool:
			var card: Dictionary = sim._cards[id]
			var kind := String(C.definition(card.type).get("kind", ""))
			return kind == "armor" or (kind in ["trick", "delayed"] and card.suit in ["club", "spade"]))
		if not candidates.is_empty():
			var id := int(candidates[sim._rng.pick(candidates.size())])
			sim._discard.erase(id)
			Ledger.skill(sim, actor, WEI)
			sim._gain_hand(actor, id, WEI)
			sim._emit("skill_gain", {"actor": actor, "skill": WEI, "shown": sim._public_card(id), "amount": 1})
			CV.after_gain(sim, actor, 1)
			return true
	return false


static func project(sim, actor: int, projection: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has("b31_wan_advanced"):
		projection.wansha_upgrade = true
	if p.has("b31_wei_advanced"):
		projection.weimu_upgrade = true


static func _discard_rest(sim, f: Dictionary) -> void:
	var dying := int(f.target)
	var remaining: Array = f.pool.filter(func(id: int) -> bool: return not f.selected.has(id))
	sim._frames.pop_back()
	sim._native_move_begin()
	for id: int in remaining:
		var p: Dictionary = sim._players[dying]
		if p.judgment.any(func(row: Dictionary) -> bool: return int(row.id) == id):
			sim._remove_judgment(dying, id, WAN)
		else:
			sim._discard_held(dying, id, WAN)
	sim._native_move_end()


static func _apply_gifts(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var dying := int(f.target)
	sim._frames.pop_back()
	var recover := false
	var receivers := Ledger.seats(sim, owner)
	sim._native_move_begin()
	for peer: int in receivers:
		for id: int in f.gifts.get(peer, []):
			if sim._detach_judgment(dying, id).is_empty():
				recover = sim._take(dying, id) or recover
	sim._native_move_end()
	for peer: int in receivers:
		var ids: Array = f.gifts.get(peer, [])
		if ids.is_empty():
			continue
		sim._gain_hand_many(peer, ids, WAN)
		sim._emit("skill_given", {"actor": dying, "target": peer, "source": owner, "skill": WAN, "amount": ids.size()})
		CV.after_gain(sim, peer, ids.size())
	if recover:
		sim._heal(dying, dying, "baiyin")


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var dying := int(f.target)
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	var actor := owner
	var opts: Array[Dictionary] = []
	var optional := false
	match String(f.step):
		"wan_offer":
			opts.append(Ledger.op(sim, f, "invoke", -1, dying))
			optional = true
		"wan_pick":
			if f.selected.size() < 2:
				for id: int in f.pool:
					if not f.selected.has(id):
						opts.append(Ledger.op(sim, f, "select", id))
			var done: Dictionary = Ledger.op(sim, f, "commit")
			done.label = "确认保留牌（%d/2）" % f.selected.size()
			opts.append(done)
		"wan_branch":
			actor = dying
			var share: Dictionary = Ledger.op(sim, f, "wan_share")
			share.label = "由贾诩将所选牌分给其他角色"
			var keep: Dictionary = Ledger.op(sim, f, "wan_discard")
			keep.label = "弃掉所有未选牌"
			opts = [share, keep]
		"wan_gift_card":
			opts = Ledger._select(sim, f, f.selected)
		"wan_gift_peer":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, owner).filter(func(peer: int) -> bool: return peer != dying))
		"jia_upgrade":
			var p: Dictionary = sim._players[owner]
			# Original MouLuanWu.lua:191–195 sends either upgrade or cancel.
			optional = sim._native_reaction_hero_rules()
			for key: String in [WAN, WEI]:
				if not p.get("b31_wan_advanced" if key == WAN else "b31_wei_advanced", false):
					var op: Dictionary = sim._opt("jia_upgrade", -1, -1, key, LUAN)
					op.label = "升级" + ("完杀" if key == WAN else "帷幕")
					opts.append(op)
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty() and f.step in ["wan_pick", "wan_gift_card"]:
		var cards: Array = f.pool if f.step == "wan_pick" else f.selected
		sim._choice.materials = cards.filter(func(id: int) -> bool: return owner != dying or not sim._players[owner].hand.has(id)).map(
			func(id: int) -> Dictionary: return sim._public_card(id))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"wan_offer":
			sim._players[actor].b31_wan_round = sim._round
			sim._emit("skill", {"actor": actor, "target": f.target, "skill": WAN})
			f.pool = _cards(sim, actor, int(f.target))
			f.selected = []
			f.step = "wan_pick"
		"wan_pick":
			if op.action == "select":
				f.selected.append(int(op.card))
			else:
				f.step = "wan_branch"
		"wan_branch":
			if op.action == "wan_discard":
				_discard_rest(sim, f)
			elif f.selected.is_empty() or Ledger.seats(sim, actor, false).is_empty():
				sim._frames.pop_back()
			else:
				f.gifts = {}
				f.step = "wan_gift_card"
		"wan_gift_card":
			f.giving = int(op.card)
			f.step = "wan_gift_peer"
		"wan_gift_peer":
			var peer := int(op.target)
			var batch: Array = f.gifts.get(peer, [])
			batch.append(int(f.giving))
			f.gifts[peer] = batch
			f.selected.erase(int(f.giving))
			f.step = "wan_gift_card"
			if f.selected.is_empty():
				_apply_gifts(sim, f)
		"jia_upgrade":
			var key := String(op.effective)
			sim._players[actor]["b31_wan_advanced" if key == WAN else "b31_wei_advanced"] = true
			sim._frames.pop_back()
			var event := {"actor": actor, "skill": LUAN, "upgraded": key}
			if sim._native_reaction_hero_rules():event.native_sound_time = 2
			sim._emit("skill", event)
