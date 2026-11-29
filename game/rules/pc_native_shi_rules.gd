extends RefCounted
## Native 4.6.1.0: MiaoLue/YingJia, GuanSha/JiYu, XuYe/KuangXiang,
## HongYi, ZhuJi, TanFeng and KaiJi/ShePan.
## No new card zone: transfers use the kernel's physical deck, discard and hand.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const ShiAttack := preload("res://rules/pc_native_shi_attack_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_shi"
const ASK := "pc_native_shi_choice"
const PLAY := "pc_native_shi_play"
const KUANG := "shi_kuangxiang"
const MANTIAN := "mantianguohai"
const MANTIAN_SUITS := ["heart", "diamond", "spade", "club"]
const MIAO := "shi_miaolue"
const TAN := "shi_tanfeng"
const TAN_BRANCH_PREFIX := "pc_tanfeng_branches:"
const TAN_STRIP_PREFIX := "pc_tanfeng_strip:"
const TAN_STRIP_MAX := 2
const TAN_TARGET_HINT := "请选择弃置牌的角色，执行后可能跳过摸牌阶段"
const TAN_FIRE_HINT := "请选择造成伤害的目标角色，执行后可能跳过出牌阶段"
const TargetDraft := preload("res://content/pc_target_draft.gd")
const COUNSEL := ["wuzhong", "guohe", "wuxie"]
const COUNSEL_SPELLS := {"wuzhong": 7, "guohe": 5, "wuxie": 13}
const DAMAGE_CARDS := ["sha", "juedou", "huogong", "nanman", "wanjian", "shandian"]


static func _start(sim, owner: int, key: String, stage: String, fields := {}) -> void:
	var f := {"source": owner, "target": -1, "effect": key, "step": stage}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _opt(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _ask(sim, f: Dictionary, opts: Array[Dictionary], optional := false) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	if opts.is_empty():
		sim._frames.pop_back()
		return
	sim._open(ASK, int(f.source), opts, f)
	sim._choice.stage = f.step


static func initialize(sim) -> void:
	var mint: Array[int] = []
	for owner: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[owner]
		if sim._has_skill(owner, "shi_hongyi"):
			p.b4_yi = 2
			Ledger.skill(sim, owner, "shi_hongyi")
		if not sim._has_skill(owner, "shi_miaolue"):
			continue
		if mint.is_empty() and not sim._v5_state.has("b4_mantian_minted"):
			# Cards.lua 444–447: each suit exactly once, all rank five.
			sim._v5_state.b4_mantian_minted = true
			for i in MANTIAN_SUITS.size():
				var id: int = sim._new_physical_card([MANTIAN_SUITS[i], 5, MANTIAN])
				sim._cards[id].native_card_id = 444 + i
				sim._removed.append(id)
				mint.append(id)
		var gains: Array[int] = []
		for _i in mini(2, mint.size()):
			var id: int = mint.pop_at(sim._rng.pick(mint.size()))
			sim._removed.erase(id)
			gains.append(id)
		if not gains.is_empty():
			Ledger.skill(sim, owner, "shi_miaolue")
			sim._gain_hand_many(owner, gains)
			# The gain is known; particular suits stay in the hand projection.
			sim._emit("skill_gain", {"actor": owner, "skill": "shi_miaolue", "card": MANTIAN, "amount": gains.size()})


static func begin_turn(sim, owner: int) -> void:
	var recipient := int(sim._v5_state.get("b4_extra_draw", -1))
	sim._v5_state.erase("b4_extra_draw")
	if recipient == owner and sim._present(owner):
		sim._draw(owner, 2)


static func project(sim, p: Dictionary, state: Dictionary) -> void:
	ShiAttack.project_portrait(p, state)
	# ShiZhanLie:getDataInfos checks getExtraDead and hasOwnSpell. A
	# suppressed skill is still owned; an old counter after losing it isn't.
	if p.alive and p.has("b4_lie_budget") and sim._has_skill(int(p.id), ShiAttack.LIE, true):
		state.zhanlie = {"marks": p.get("b4_lie", 0),
			"remaining_this_turn": p.b4_lie_budget, "limit": ShiAttack.ZHANLIE_LIMIT}
	if p.has("b4_yi"):
		state.hongyi = {"marks": p.b4_yi}
	if p.has("b4_shield"):
		state.shield = int(p.b4_shield)


static func _shield(sim, seat: int, change: int, reason: String) -> void:
	var p: Dictionary = sim._players[seat]
	var old := int(p.get("b4_shield", 0))
	p.b4_shield = clampi(old + change, 0, 5)
	if p.b4_shield != old:
		sim._emit("shield_change", {"actor": seat, "target": seat, "skill": reason,
			"amount": int(p.b4_shield) - old, "shield": p.b4_shield})


static func absorb(sim, target: int, amount: int) -> int:
	var spent := mini(amount, int(sim._players[target].get("b4_shield", 0)))
	if spent > 0:
		_shield(sim, target, -spent, "")
	return spent


static func _family(type: String) -> String:
	var kind := String(C.definition(type).get("kind", ""))
	return "trick" if kind in ["trick", "delayed"] else ("basic" if kind == "basic" else "equipment")


static func _pool(sim, predicate: Callable, include_discard := false) -> Array[int]:
	var result: Array[int] = sim._deck.filter(predicate)
	if include_discard:
		result.append_array(sim._discard.filter(predicate))
	return result


static func _counsel_pool(sim, key: String) -> Array[int]:
	return _pool(sim, func(id: int) -> bool: return sim._cards[id].type == key, true)


static func project_miaolue(d: Dictionary, f: Dictionary) -> void:
	if d.get("kind") != ASK or d.get("effect") != MIAO or f.get("kind") != FRAME \
			or f.get("step") != "miao_choice" or f.get("source") != d.get("actor"):
		return
	var spec := {"draw": "", "pass": "", "names": [], "hint": "你是否发动妙略，摸2张牌，或获得1张智囊",
		"frame": int(f.id), "feedback": "指定智囊牌数量不足" if f.get("miao_feedback", false) else ""}
	for opt: Dictionary in d.options:
		match String(opt.action):
			"draw": spec.draw = String(opt.id)
			"pass": spec.pass = String(opt.id)
			"counsel":
				var key := String(opt.effective)
				if COUNSEL_SPELLS.has(key):
					spec.names.append({"spell": int(COUNSEL_SPELLS[key]), "sub_type": 0, "id": String(opt.id)})
	d.pc_miaolue = spec
	d.pc_reply_clock = true


static func _pull(sim, id: int) -> void:
	if sim._deck.has(id):
		sim._deck.erase(id)
	else:
		sim._discard.erase(id)


static func _sample(sim, candidates: Array[int], count: int) -> Array[int]:
	var result: Array[int] = []
	for _i in mini(count, candidates.size()):
		var id: int = candidates.pop_at(sim._rng.pick(candidates.size()))
		_pull(sim, id)
		result.append(id)
	return result


static func _gain(sim, owner: int, key: String, ids: Array) -> void:
	if ids.is_empty():
		return
	sim._gain_hand_many(owner, ids)
	sim._emit("skill_gain", {"actor": owner, "skill": key, "amount": ids.size()})


static func _fewest(sim, seat: int) -> bool:
	return Ledger.seats(sim, seat).all(func(peer: int) -> bool:
		return sim._players[seat].hand.size() <= sim._players[peer].hand.size())


static func _most(sim, seat: int) -> bool:
	return Ledger.seats(sim, seat).all(func(peer: int) -> bool:
		return sim._players[seat].hand.size() >= sim._players[peer].hand.size())


static func prepare(sim, owner: int) -> bool:
	if sim._has_skill(owner, "shi_hongyi") and not sim._hero_turn.asked.has("shi_hongyi"):
		sim._hero_turn.asked.shi_hongyi = true
		_start(sim, owner, "shi_hongyi", "hong_prepare", {"x": int(sim._players[owner].get("b4_yi", 0))})
		return true
	if sim._has_skill(owner, "shi_tanfeng") and not sim._hero_turn.asked.has("shi_tanfeng"):
		sim._hero_turn.asked.shi_tanfeng = true
		_start(sim, owner, "shi_tanfeng", "tan_main", {"done": []})
		return true
	if sim._has_skill(owner, "shi_kaiji") and not sim._hero_turn.asked.has("shi_kaiji"):
		sim._hero_turn.asked.shi_kaiji = true
		var n := Ledger.seats(sim, owner).filter(func(peer: int) -> bool:
			return sim._players[peer].get("b4_dying_seen", false)).size()
		_start(sim, owner, "shi_kaiji", "kai_select", {"cap": maxi(1, n), "picked": []})
		return true
	return false


static func kuangxiang_play_entered(sim, owner: int) -> void:
	# The original exchange lasts until this owner starts a new play phase,
	# not until either participant's next turn. Any already earned offer is
	# separate from tracking the two still outstanding physical packets.
	sim._v5_state.get("b4_swaps", {}).erase(owner)


static func play_opening(sim, owner: int) -> void:
	if not sim._native_108_skill_cast_rules() and not sim._hero_turn.get("b4_shi_play_started", false):
		sim._hero_turn.b4_shi_play_started = true
		kuangxiang_play_entered(sim, owner)


static func end_phase(sim, owner: int) -> void:
	var todo: Dictionary = sim._hero_turn.get("b4_hong_end", {})
	sim._hero_turn.erase("b4_hong_end")
	if todo.is_empty() or not sim._present(owner) or not sim._has_skill(owner, "shi_hongyi"):
		return
	Ledger.skill(sim, owner, "shi_hongyi")
	if todo.clear_marks:
		sim._players[owner].b4_yi = 0
	else:
		sim._draw(owner, int(todo.x))


static func _ji_count(sim) -> int:
	return int(sim._hero_turn.get("b4_ji_count", 0))


static func jiyu_marked(sim, actor: int, id: int) -> bool:
	return (actor == sim._active and sim._phase in ["play", "play_end"]
		and id in sim._players[actor].hand and id in sim._hero_turn.get("b4_ji_pending", []))


static func _kuangxiang_spent(sim) -> bool:
	if not sim._native_108_skill_cast_rules():
		return sim._hero_turn.used.has(KUANG)
	return int(sim._hero_turn.used.get(KUANG, -1)) == int(sim._v5_state.get("b9_phase", 0))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var hand: Array = sim._players[actor].hand
	if sim._has_skill(actor, "shi_jiyu") and (_ji_count(sim) == 0 or (
			_ji_count(sim) == 1 and sim._hero_turn.get("b4_ji_earned_all_used", false))):
		for id: int in hand:
			opts.append(sim._opt(PLAY, id, actor, "shi_jiyu", "shi_jiyu"))
	if sim._has_skill(actor, KUANG) and not _kuangxiang_spent(sim):
		for seat: int in Ledger.seats(sim, actor, false):
			var n: int = sim._players[seat].hand.size()
			if n <= hand.size() and (n > 0 or not hand.is_empty()):
				opts.append(sim._opt(PLAY, -1, seat, KUANG, KUANG))


static func on_play(sim, actor: int, op: Dictionary) -> void:
	var key := String(op.skill)
	Ledger.skill(sim, actor, key)
	if key == "shi_jiyu":
		sim._hero_turn.b4_ji_count = _ji_count(sim) + 1
		sim._hero_turn.b4_ji_earned_all_used = false
		var id := int(op.card)
		var omit := _family(String(sim._cards[id].type))
		sim._discard_held(actor, id, key)
		var gained: Array[int] = []
		for category: String in ["basic", "trick", "equipment"]:
			if category != omit:
				gained.append_array(_sample(sim, _pool(sim, func(card: int) -> bool:
					return _family(String(sim._cards[card].type)) == category, true), 1))
		sim._hero_turn.b4_ji_pending = gained.duplicate()
		_gain(sim, actor, key, gained)
	else:
		var peer := int(op.target)
		sim._hero_turn.used[KUANG] = int(sim._v5_state.get("b9_phase", 0)) if sim._native_108_skill_cast_rules() else true
		var left: Array = sim._players[actor].hand.duplicate()
		var right: Array = sim._players[peer].hand.duplicate()
		var atomic: bool = sim._native_113_hand_exchange_rules()
		for id: int in left:
			sim._take(actor, id, false, not atomic)
		for id: int in right:
			sim._take(peer, id, false, not atomic)
		sim._gain_hand_many(actor, right)
		sim._gain_hand_many(peer, left)
		var packets := {}
		if not right.is_empty():
			packets[actor] = right
		if not left.is_empty():
			packets[peer] = left
		if not sim._v5_state.has("b4_swaps"):
			sim._v5_state.b4_swaps = {}
		sim._v5_state.b4_swaps[actor] = packets
		sim._emit("hand_swap", {"actor": actor, "target": peer, "skill": key, "give": left.size(), "take": right.size()})
		if atomic:
			# Check empty-hand triggers against the committed exchange, never
			# against the temporary empty buffers while the cards are detached.
			sim._native_finish_hand_loss(actor, left.size())
			sim._native_finish_hand_loss(peer, right.size())
			for holder: int in [actor, peer]:
				if sim._players[holder].hand.is_empty():
					sim._native_shi_empty_again(holder)


static func kuangxiang_marked(sim, holder: int, id: int) -> bool:
	# GameTableController:10442–10483 selects the self seat's received
	# packet and intersects it with that seat's actual physical hand.
	if holder < 0 or holder >= sim._players.size() or id not in sim._players[holder].hand:
		return false
	var swaps: Dictionary = sim._v5_state.get("b4_swaps", {})
	for source: int in swaps:
		if id in swaps[source].get(holder, []):
			return true
	return false


static func hand_loss(sim, holder: int, id: int) -> void:
	var swaps: Dictionary = sim._v5_state.get("b4_swaps", {})
	for owner: int in swaps:
		var packet: Array = swaps[owner].get(holder, [])
		if not packet.has(id):
			continue
		packet.erase(id)
		if not packet.is_empty():
			continue
		swaps[owner].erase(holder)
		if not sim._v5_state.has("b4_swaps_pending"):
			sim._v5_state.b4_swaps_pending = []
		sim._v5_state.b4_swaps_pending.append(owner)


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b4_swaps_pending", [])
	if queue.is_empty() or (not sim._frames.is_empty() and sim._frames.back().kind in [FRAME, "rescue"]):
		return false
	var owner := int(queue.pop_front())
	if sim._present(owner) and sim._has_skill(owner, "shi_kuangxiang") and sim._has_skill(owner, "shi_xuye"):
		_start(sim, owner, "shi_xuye", "xu_offer", {"target": owner, "swap": true})
	return true


static func on_event(sim, kind: String, row: Dictionary) -> void:
	var actor := int(row.get("actor", -1))
	if kind == "dying":
		sim._players[actor].b4_dying_seen = true
	if kind != "use" and not (kind == "respond" and row.get("card") in ["shan", "tao", "jiu", "wuxie"]):
		return
	var card := String(row.card)
	if actor < 0 or not sim._present(actor):
		return
	if sim._has_skill(actor, "shi_yingjia") and _family(card) == "trick":
		if not sim._hero_turn.has("b4_ying_uses"):
			sim._hero_turn.b4_ying_uses = {}
		if not sim._hero_turn.b4_ying_uses.has(actor):
			sim._hero_turn.b4_ying_uses[actor] = {}
		var counts: Dictionary = sim._hero_turn.b4_ying_uses[actor]
		counts[card] = int(counts.get(card, 0)) + 1
	if actor == sim._active and sim._phase in ["play", "play_end"] and sim._has_skill(actor, "shi_jiyu"):
		var pending: Array = sim._hero_turn.get("b4_ji_pending", [])
		if pending.is_empty():
			return
		for face: Dictionary in row.get("materials", [row.shown] if row.has("shown") else []):
			pending.erase(int(face.id))
		if pending.is_empty():
			sim._hero_turn.b4_ji_earned_all_used = true


static func at_turn_end(sim) -> bool:
	for owner: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[owner]
		var guard := "b4_ying_inquiry_%d" % owner
		if not sim._has_skill(owner, "shi_yingjia") or p.get("b4_ying_done", false) or p.hand.is_empty() or sim._hero_turn.asked.has(guard):
			continue
		var counts: Dictionary = sim._hero_turn.get("b4_ying_uses", {}).get(owner, {})
		if not counts.values().any(func(n: int) -> bool: return n >= 2):
			continue
		sim._hero_turn.asked[guard] = true
		_start(sim, owner, "shi_yingjia", "ying_peer")
		return true
	return false


static func take_extra(sim, origin: int) -> Dictionary:
	var first := int(sim._hero_turn.get("v4_extra_to", -1))
	if first >= 0 and sim._present(first):
		return {}  # Earlier extra turn already scheduled by Fangquan.
	var queue: Array = sim._v5_state.get("b4_ying_extra", [])
	while not queue.is_empty():
		var seat := int(queue.pop_front())
		if not sim._present(seat):
			continue
		if sim._hero_extra_origin < 0:
			sim._hero_extra_origin = origin
		sim._v5_state.b4_extra_draw = seat
		return {"next": seat, "extra": true}
	return {}


static func on_damage(sim, f: Dictionary) -> bool:
	var target := int(f.target)
	if not f.has("b4_damage_noted"):
		f.b4_damage_noted = true
		for owner: int in [int(f.source), target]:
			if owner >= 0 and sim._present(owner) and sim._has_skill(owner, "shi_hongyi"):
				var p: Dictionary = sim._players[owner]
				p.b4_yi = mini(4, int(p.get("b4_yi", 0)) + 1)
				Ledger.skill(sim, owner, "shi_hongyi")
		if sim._present(target) and sim._has_skill(target, "shi_miaolue"):
			_start(sim, target, MIAO, "miao_choice")
			return true
	if not f.has("b4_xuye_candidates"):
		f.b4_xuye_candidates = (Ledger.seats(sim, sim._active).filter(func(owner: int) -> bool:
			return sim._has_skill(owner, "shi_xuye")) if sim._present(target) and _fewest(sim, target) else [])
	while not f.b4_xuye_candidates.is_empty():
		var owner: int = f.b4_xuye_candidates.pop_front()
		if sim._present(owner) and sim._present(target) and sim._players[owner].get("b4_xu_used", -1) != sim._turn:
			_start(sim, owner, "shi_xuye", "xu_offer", {"target": target})
			return true
	return false


static func _eligible_she(sim, source: int, owner: int, effect: String) -> bool:
	if source == owner or not sim._present(owner) or not sim._has_skill(owner, "shi_shepan"):
		return false
	var p: Dictionary = sim._players[owner]
	return p.get("b4_she_turn", -1) != sim._turn and p.get("b4_she_names", {}).get(effect, -1) != sim._round


static func at_targets(sim, f: Dictionary) -> bool:
	if f.get("delay_resolution", false) or f.effect not in DAMAGE_CARDS:
		return false
	if f.step != ("sha_specify" if f.effect == "sha" else "start"):
		return false
	var source := int(f.source)
	var targets: Array = f.get("sha_targets", f.get("targets", [int(f.target)]))
	var cursor := int(f.get("b4_she_cursor", 0))
	while cursor < targets.size():
		var owner := int(targets[cursor])
		cursor += 1
		f.b4_she_cursor = cursor
		if _eligible_she(sim, source, owner, f.effect):
			_start(sim, owner, "shi_shepan", "she_choice", {"target": source, "card_name": f.effect})
			return true
	return false


static func _zone(sim, f: Dictionary, owner: int, tag: String) -> Array[Dictionary]:
	var target := int(f.target)
	var out: Array[Dictionary] = []
	for raw: Dictionary in sim._zone_choices(target, true, owner):
		if raw.action == "hidden" and owner == target:
			for id: int in sim._players[owner].hand:
				out.append(_opt(sim, f, tag + "_self", id, target))
		else:
			var op := _opt(sim, f, String(raw.action), int(raw.card), target)
			op.zone = raw.effective
			out.append(op)
	return out


static func _put_top(sim, f: Dictionary, actor: int, target: int, op: Dictionary) -> void:
	var id := int(op.card)
	var heal := false
	match String(op.action):
		"remove_judgment":
			sim._detach_judgment(target, id)
		"hidden", "top_self":
			if id < 0:
				var hand: Array = sim._players[target].hand
				id = int(hand[sim._rng.pick(hand.size())])
			var _unused: bool = sim._take(target, id)
		_:
			var slot := String(op.action).trim_prefix("remove_")
			id = int(sim._players[target][slot])
			heal = sim._take(target, id)
	sim._deck.push_front(id)
	sim._settle_shown_material(id, &"deck")
	var moved := {"actor": actor, "target": target, "skill": f.effect, "amount": 1}
	if op.action not in ["hidden", "top_self"]:
		moved.shown = sim._public_card(id)
	sim._emit("deck_top", moved)
	if heal:
		sim._heal(target, target, "baiyin")


static func _equip_pool(sim, suit: String) -> Array[int]:
	return _pool(sim, func(id: int) -> bool:
		return sim._cards[id].suit == suit and C.definition(sim._cards[id].type).kind in sim._equip_slots())


static func at_play_end(sim, owner: int) -> bool:
	var p: Dictionary = sim._players[owner]
	if sim._has_skill(owner, "shi_guansha") and not p.get("b4_guan_done", false) and not sim._hero_turn.asked.has("shi_guansha"):
		sim._hero_turn.asked.shi_guansha = true
		var held := Ledger.he(sim, owner)
		var basic := _pool(sim, func(id: int) -> bool: return C.definition(sim._cards[id].type).kind == "basic")
		if not held.is_empty() and basic.size() >= held.size():
			_start(sim, owner, "shi_guansha", "guan_offer")
			return true
	if sim._has_skill(owner, "shi_zhuji") and not sim._hero_turn.asked.has("shi_zhuji"):
		sim._hero_turn.asked.shi_zhuji = true
		if not p.hand.is_empty():
			_start(sim, owner, "shi_zhuji", "zhu_pick")
			return true
	return false


static func hand_limit(sim, actor: int, limit: int) -> int:
	return limit + (int(sim._hero_turn.get("b4_guan_limit", 0)) if actor == sim._active else 0)


static func _finish_tan_strip(sim, f: Dictionary) -> void:
	var target := int(f.target)
	var owner := int(f.source)
	if sim._players[target].hand.size() <= sim._players[owner].hand.size():
		sim._hero_turn.b4_tan_skip_draw = true
	f.target = -1
	f.step = "tan_main"


static func tan_strip_id(seat: int, hidden_count: int, ids: Array[int]) -> String:
	return "%s%d:%d:%s" % [TAN_STRIP_PREFIX, seat, hidden_count, ",".join(ids)]


static func _tan_cards(sim, owner: int, seat: int) -> Dictionary:
	# TanFeng.lua 59, 190–191 / UISelCardDlg 388–391: a=2 is the
	# client default; use the hand/equipment window, not judgment cards.
	var cards: Array[Dictionary] = []
	var hidden := 0
	for op: Dictionary in sim._zone_choices(seat, false, owner):
		if op.action == "hidden":
			if seat == owner:
				for id: int in sim._players[owner].hand:
					if sim._native_sp_discard_allowed(owner, id):
						cards.append({"zone": "hand", "id": id, "face": Wu.face(sim, owner, id)})
			else:
				hidden = int(sim._players[seat].hand.size())
			continue
		var slot := String(op.action).trim_prefix("remove_")
		var id := int(sim._players[seat][slot])
		if seat != owner or sim._native_sp_discard_allowed(owner, id):
			cards.append({"zone": "equip", "slot": slot, "id": id, "face": sim._public_card(id)})
	return {"seat": seat, "hand_count": hidden, "cards": cards} if hidden > 0 or not cards.is_empty() else {}


static func tan_targets(d: Dictionary) -> Dictionary:
	if d.get("effect") != TAN or d.get("stage") != "tan_fire_peer":
		return {}
	var spec := TargetDraft.from_options(d, "choose_peer", 1, TAN_FIRE_HINT)
	if not spec.is_empty(): spec.can_cancel = false
	return spec


static func project_tanfeng(sim, d: Dictionary) -> void:
	if d.get("effect") != TAN: return
	if d.stage == "tan_main":
		d.pc_tanfeng_branches = {"options": [{"id": 1, "label": "弃置一名角色牌"},
			{"id": 2, "label": "造成火属性伤害"}], "hint": "你是否发动【探锋】，选择执行其中的任意项"}
		d.hint = d.pc_tanfeng_branches.hint
		d.pc_reply_clock = true
	elif d.stage == "tan_strip_target":
		var rows: Array[Dictionary] = []
		for op: Dictionary in d.options:
			var row := _tan_cards(sim, int(d.actor), int(op.target))
			if not row.is_empty(): rows.append(row)
		d.pc_tanfeng_strip = {"max": TAN_STRIP_MAX, "targets": rows, "hint": TAN_TARGET_HINT,
			"card_hint": "请选择弃置的牌", "flags": {"hand": true, "equip": true, "judge": false}}
		d.hint = TAN_TARGET_HINT
		d.pc_reply_clock = true


static func tan_strip_receipt(sim, d: Dictionary, wire: String) -> Dictionary:
	if d.get("effect") != TAN or d.get("stage") != "tan_strip_target" or wire.length() > TAN_STRIP_PREFIX.length() + 36:
		return {}
	var fields := wire.trim_prefix(TAN_STRIP_PREFIX).split(":")
	if fields.size() != 3 or not fields[0].is_valid_int() or not fields[1].is_valid_int(): return {}
	var target := int(fields[0])
	var hidden_count := int(fields[1])
	if not d.options.any(func(row: Dictionary) -> bool: return int(row.target) == target): return {}
	var row := _tan_cards(sim, int(d.actor), target)
	if row.is_empty() or hidden_count < 0 or hidden_count > int(row.hand_count): return {}
	var ids: Array[int] = []
	var selected: Array[Dictionary] = []
	for raw: String in fields[2].split(",") if not fields[2].is_empty() else PackedStringArray():
		if not raw.is_valid_int(): return {}
		var id := int(raw)
		if id in ids: return {}
		var slot := int(row.cards.find_custom(func(card: Dictionary) -> bool: return int(card.id) == id))
		if slot < 0: return {}
		ids.append(id)
		selected.append(row.cards[slot])
	var total := hidden_count + ids.size()
	if total < 1 or total > TAN_STRIP_MAX or wire != tan_strip_id(target, hidden_count, ids): return {}
	return {"id": wire, "action": "tan_discard_batch", "target": target, "card": -1,
		"hidden_count": hidden_count, "selected": selected}


static func _tan_after_strip(sim, f: Dictionary, owner: int) -> void:
	var target := int(f.target)
	if target >= 0 and sim._players[target].hand.size() <= sim._players[owner].hand.size():
		sim._hero_turn.b4_tan_skip_draw = true
	f.target = -1
	if f.get("tan_fire", false): f.step = "tan_fire_peer"
	else: sim._frames.pop_back()


static func _step_tanfeng(sim, f: Dictionary, owner: int) -> void:
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"tan_main":
			# Native L238–252 encodes a bit mask, not selection order.
			for mask in [1, 2, 3]:
				var choice := _opt(sim, f, "tan_branches")
				choice.id = TAN_BRANCH_PREFIX + str(mask)
				choice.mask = mask
				opts.append(choice)
			_ask(sim, f, opts, true)
		"tan_strip_target":
			for peer: int in Ledger.seats(sim, owner):
				if not _tan_cards(sim, owner, peer).is_empty():
					opts.append(_opt(sim, f, "choose_peer", -1, peer))
			if opts.is_empty(): _tan_after_strip(sim, f, owner)
			else: _ask(sim, f, opts)
		"tan_after_strip":
			_tan_after_strip(sim, f, owner)
		"tan_fire_peer":
			for peer: int in Ledger.seats(sim, owner):
				opts.append(_opt(sim, f, "choose_peer", -1, peer))
			_ask(sim, f, opts)
		"tan_after_damage":
			if int(sim._players[int(f.target)].hp) <= int(sim._players[owner].hp):
				sim._hero_turn.b4_tan_skip_play = true
			sim._frames.pop_back()


static func _take_tan_strip(sim, actor: int, target: int, op: Dictionary) -> void:
	# Decide anonymous draws without replacement before any card movement.
	var hidden: Array = sim._players[target].hand.duplicate()
	var picked: Array = []
	for _i in int(op.hidden_count):
		picked.append({"zone": "hand", "id": int(hidden.pop_at(sim._rng.pick(hidden.size())))})
	picked.append_array(op.selected)
	var lion := false
	sim._native_move_begin()
	for card: Dictionary in picked:
		var id := int(card.id)
		if card.zone == "hand" and id in sim._players[target].hand:
			lion = sim._discard_held(target, id, TAN, true, false, actor) or lion
		elif card.zone == "equip" and int(sim._players[target].get(card.slot, -1)) == id:
			lion = sim._discard_equipment(target, String(card.slot), TAN, true, actor) or lion
	sim._native_move_end()
	if lion: sim._heal(target, target, "baiyin")


static func _apply_tanfeng(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match String(f.step):
		"tan_main":
			f.tan_fire = bool(int(op.mask) & 2)
			f.step = "tan_strip_target" if bool(int(op.mask) & 1) else "tan_fire_peer"
			Ledger.skill(sim, actor, TAN)
		"tan_strip_target":
			f.target = int(op.target)
			f.step = "tan_after_strip"
			_take_tan_strip(sim, actor, int(f.target), op)
		"tan_fire_peer":
			f.target = int(op.targets[0])
			f.step = "tan_after_damage"
			sim._new_frame("damage", {"source": actor, "target": int(f.target), "material": -1, "effect": TAN, "nature": "fire"})


static func _finish_she(sim, f: Dictionary, owner: int) -> void:
	var source := int(f.target)
	var p: Dictionary = sim._players[owner]
	if not p.has("b4_she_names"):
		p.b4_she_names = {}
	p.b4_she_names[f.card_name] = sim._round
	p.b4_she_turn = sim._turn
	sim._frames.pop_back()
	var parent: Dictionary = sim._frames.back()
	if sim._players[owner].hand.size() == sim._players[source].hand.size():
		if not parent.has("b4_null_targets"):
			parent.b4_null_targets = []
		parent.b4_null_targets.append(owner)
		sim._emit("card_ineffective", {"actor": source, "target": owner, "card": f.card_name, "skill": f.effect})


static func _step_advanced(sim, f: Dictionary, owner: int) -> bool:
	match String(f.step):
		"tan_after_damage":
			if not sim._present(owner):
				sim._frames.pop_back()
			else:
				if int(sim._players[int(f.target)].hp) <= int(sim._players[owner].hp):
					sim._hero_turn.b4_tan_skip_play = true
				f.step = "tan_main"
				f.target = -1
		"zhu_reward":
			var equipped := Ledger.he(sim, owner).size() - int(sim._players[owner].hand.size())
			if int(f.paid) < equipped or not sim._present(owner):
				sim._frames.pop_back()
			else:
				var opts: Array[Dictionary] = [_opt(sim, f, "draw", -1, owner)]
				if sim._can_recover(owner):
					opts.append(_opt(sim, f, "recover", -1, owner))
				if int(sim._players[owner].get("b4_shield", 0)) < 5:
					opts.append(_opt(sim, f, "shield", -1, owner))
				_ask(sim, f, opts)
		_: return false
	return true


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if sim._native_097_skill_cast_rules() and f.effect == TAN:
		_step_tanfeng(sim, f, owner)
		return
	if _step_advanced(sim, f, owner):
		return
	var opts: Array[Dictionary] = []
	var optional := false
	match String(f.step):
		"hong_prepare":
			opts.append(_opt(sim, f, "draw", -1, owner))
			opts.append(_opt(sim, f, "clear_marks", -1, owner))
		"miao_choice":
			opts.append(_opt(sim, f, "draw", -1, owner))
			for key: String in COUNSEL:
				# forms29 and earlier recorded only names with physical inventory.
				if not sim._native_090_skill_cast_rules() and _counsel_pool(sim, key).is_empty():
					continue
				var choice: Dictionary = sim._opt("counsel", -1, owner, key, f.effect)
				opts.append(choice)
			optional = true
		"xu_offer", "guan_offer":
			opts.append(_opt(sim, f, "invoke", -1, int(f.target)))
			optional = true
		"xu_top":
			opts = _zone(sim, f, owner, "top")
		"zhu_pick":
			for id: int in sim._players[owner].hand:
				opts.append(_opt(sim, f, "select", id, owner))
			optional = true
		"tan_main":
			if not f.done.has("strip") and Ledger.seats(sim, owner).any(func(peer: int) -> bool:
					return not sim._zone_choices(peer, true, owner).is_empty()):
				opts.append(_opt(sim, f, "strip"))
			if not f.done.has("fire"):
				opts.append(_opt(sim, f, "fire"))
			optional = not opts.is_empty()
		"tan_strip_peer", "tan_fire_peer", "ying_peer":
			for seat: int in Ledger.seats(sim, owner):
				if f.step != "tan_strip_peer" or not sim._zone_choices(seat, true, owner).is_empty():
					opts.append(_opt(sim, f, "choose_peer", -1, seat))
			optional = true
		"tan_strip":
			opts = _zone(sim, f, owner, "strip")
			if opts.is_empty():
				_finish_tan_strip(sim, f)
				return
			if int(f.paid) > 0:
				opts.append(_opt(sim, f, "commit"))
		"ying_pay":
			for id: int in sim._players[owner].hand:
				opts.append(_opt(sim, f, "discard", id, int(f.target)))
			optional = true
		"kai_select":
			if f.picked.size() < int(f.cap):
				for seat: int in Ledger.seats(sim, owner):
					if not f.picked.has(seat):
						opts.append(_opt(sim, f, "select_peer", -1, seat))
			if not f.picked.is_empty():
				opts.append(_opt(sim, f, "commit"))
			optional = true
		"she_choice":
			opts.append(_opt(sim, f, "draw", -1, owner))
			if not sim._players[int(f.target)].hand.is_empty():
				opts.append(_opt(sim, f, "hidden", -1, int(f.target)))
			optional = true
	_ask(sim, f, opts, optional)


static func _replace_holding(sim, f: Dictionary, owner: int) -> void:
	var held := Ledger.he(sim, owner)
	var gained := _sample(sim, _pool(sim, func(id: int) -> bool:
		return C.definition(sim._cards[id].type).kind == "basic"), held.size())
	sim._players[owner].b4_guan_done = true
	Ledger.skill(sim, owner, f.effect)
	# GuanSha uses USETYPE_ZHIRU, not USETYPE_DISCARD. Exchange
	# into the deck without turning the replaced hand into public discards.
	var heal := false
	for id: int in held:
		heal = sim._take(owner, id) or heal
		sim._deck.insert(sim._rng.pick(sim._deck.size() + 1), id)
		sim._settle_shown_material(id, &"deck")
	sim._emit("deck_replaced", {"actor": owner, "skill": f.effect, "amount": held.size()})
	_gain(sim, owner, f.effect, gained)
	var names := {}
	for id: int in gained:
		names[String(sim._cards[id].type)] = true
	sim._hero_turn.b4_guan_limit = names.size()
	if heal:
		sim._heal(owner, owner, "baiyin")
	sim._frames.pop_back()


static func _zhu_commit(sim, f: Dictionary, owner: int, id: int) -> void:
	var suit := Wu.suit(sim, owner, id)
	var selected: Array = sim._players[owner].hand.filter(func(held: int) -> bool: return Wu.suit(sim, owner, held) == suit)
	Ledger.skill(sim, owner, f.effect)
	for cost: int in selected:
		sim._discard_held(owner, cost, f.effect)
	f.paid = selected.size()
	f.step = "zhu_reward"
	var reward := _sample(sim, _equip_pool(sim, suit), 1)
	if not reward.is_empty():
		var material: int = reward[0]
		var effect := String(sim._cards[material].type)
		_gain(sim, owner, f.effect, reward)
		if (sim._native_material_allowed(owner, material) and not sim._native_no_more_uses(owner)
				and sim._native_play_allowed(owner, sim._opt("use", material, owner, effect))):
			sim._play_card(owner, owner, material, effect, "")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	if sim._native_097_skill_cast_rules() and f.effect == TAN:
		_apply_tanfeng(sim, actor, op, f)
		return
	var id := int(op.card)
	var target := int(f.target)
	match String(f.step):
		"hong_prepare":
			sim._hero_turn.b4_hong_end = {"clear_marks": op.action == "draw", "x": int(f.x)}
			Ledger.skill(sim, actor, f.effect)
			if op.action == "draw":
				sim._draw(actor, int(f.x))
			else:
				sim._players[actor].b4_yi = 0
			sim._frames.pop_back()
		"miao_choice":
			if op.action == "draw":
				Ledger.skill(sim, actor, f.effect)
				sim._draw(actor, 2)
			else:
				var available := _counsel_pool(sim, String(op.effective))
				if sim._native_090_skill_cast_rules() and available.is_empty():
					# Publishing a fresh receipt invalidates duplicate submissions, but the opportunity remains.
					f.miao_feedback = true
					return
				Ledger.skill(sim, actor, f.effect)
				_gain(sim, actor, f.effect, _sample(sim, available, 1))
			sim._frames.pop_back()
		"xu_offer":
			if not f.get("swap", false):
				sim._players[actor].b4_xu_used = sim._turn
			Ledger.skill(sim, actor, "shi_kuangxiang" if f.get("swap", false) else f.effect)
			if f.get("swap", false):
				Ledger.skill(sim, actor, f.effect)
			sim._draw(target, 2)
			if _most(sim, target):
				f.step = "xu_top"
			else:
				sim._frames.pop_back()
		"xu_top":
			_put_top(sim, f, actor, target, op)
			sim._frames.pop_back()
		"guan_offer":
			_replace_holding(sim, f, actor)
		"zhu_pick":
			_zhu_commit(sim, f, actor, id)
		"zhu_reward":
			sim._frames.pop_back()
			match String(op.action):
				"draw": sim._draw(actor, 2)
				"recover": sim._heal(actor, actor, f.effect)
				"shield": _shield(sim, actor, 1, f.effect)
		"tan_main":
			f.done.append(op.action)
			f.step = "tan_strip_peer" if op.action == "strip" else "tan_fire_peer"
		"tan_strip_peer":
			f.target = int(op.target)
			f.paid = 0
			Ledger.skill(sim, actor, f.effect)
			f.step = "tan_strip"
		"tan_strip":
			if op.action == "commit":
				_finish_tan_strip(sim, f)
			else:
				if op.action == "strip_self":
					sim._discard_held(target, id, f.effect)
				else:
					sim._remove_zone_card(target, op, f.effect, actor)
				f.paid = int(f.paid) + 1
				if int(f.paid) >= 2:
					_finish_tan_strip(sim, f)
		"tan_fire_peer":
			f.target = int(op.target)
			f.step = "tan_after_damage"
			Ledger.skill(sim, actor, f.effect)
			sim._new_frame("damage", {"source": actor, "target": int(op.target), "material": -1, "effect": f.effect, "nature": "fire"})
		"ying_peer":
			f.target = int(op.target)
			f.step = "ying_pay"
		"ying_pay":
			Ledger.skill(sim, actor, f.effect)
			sim._players[actor].b4_ying_done = true
			sim._discard_held(actor, id, f.effect)
			if not sim._v5_state.has("b4_ying_extra"):
				sim._v5_state.b4_ying_extra = []
			sim._v5_state.b4_ying_extra.append(target)
			sim._emit("extra_turn", {"actor": actor, "target": target, "skill": f.effect})
			sim._frames.pop_back()
		"kai_select":
			if op.action == "select_peer":
				f.picked.append(int(op.target))
			else:
				var bonus := false
				Ledger.skill(sim, actor, f.effect)
				for peer: int in Ledger.seats(sim, actor):
					if f.picked.has(peer):
						var receipt: Array[int] = []
						sim._draw(peer, 1, receipt)
						bonus = receipt.any(func(card: int) -> bool:
							return _family(String(sim._cards[card].type)) != "basic") or bonus
				if bonus:
					sim._draw(actor, 1)
				sim._frames.pop_back()
		"she_choice":
			Ledger.skill(sim, actor, f.effect)
			if op.action == "draw":
				sim._draw(actor, 1)
			else:
				_put_top(sim, f, actor, target, op)
			_finish_she(sim, f, actor)
