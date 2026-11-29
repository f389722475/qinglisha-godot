extends RefCounted
## PC 731..740: target/judgment/compare/card-move windows. Choices carry real physical IDs
## only to their owner; the public event records no hand inspected by 窥机.
const C := preload("res://content/identity_catalog.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Pin := preload("res://rules/pc_native_pindian.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const FRAME := "b89_attendant"
const ASK := "pc_native_attendant_choice"
const PLAY := "pc_native_attendant_play"
const YAN := "scs_chiyan"
const ZI := "scs_zimou"
const PI := "scs_picai"
const YAO := "scs_yaozhuo"
const XIAO := "scs_xiaolu"
const KUI := "scs_kuiji"
const HE := "scs_chihe"
const NI := "scs_niqu"
const MIAO := "scs_miaoyu"
const PILE := "b89_chiyan"
const JUDGE := "pc_attendant_picai_judge"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _row(actor: int, key: String, step_name: String, target := -1, extra := {}) -> Dictionary:
	var f := {"source": actor, "target": target, "effect": key, "step": step_name}
	f.merge(extra, true)
	return f


static func _op(sim, f: Dictionary, a: String, label: String, id := -1, seat := -1, suffix := "") -> Dictionary:
	var op: Dictionary = sim._opt(a, id, seat, String(f.effect), String(f.effect))
	op.label = label
	op.id += suffix
	return op


static func _face(sim, id: int) -> String:
	var card: Dictionary = sim._public_card(id)
	return "%s %s %s" % [C.definition(String(card.type)).get("name", card.type), card.suit, card.rank]


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).get("name", str(seat + 1)))


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], hint: String, optional := false) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open(ASK, actor, opts, f)
	sim._choice.stage = f.step
	sim._choice.hint = hint


static func _queued(sim, f: Dictionary) -> void:
	var q: Array = sim._v5_state.get("b89_jobs", [])
	q.append(f)
	sim._v5_state.b89_jobs = q


static func flush(sim) -> bool:
	var q: Array = sim._v5_state.get("b89_jobs", [])
	while not q.is_empty():
		var f: Dictionary = q.pop_front()
		if sim._present(int(f.source)):
			sim._new_frame(FRAME, f)
			return true
	return false


static func observe(sim, kind: String, e: Dictionary) -> void:
	var actor := int(e.get("actor", -1))
	if kind != "use" or actor != sim._active or actor < 0 or sim._phase != "play" or not sim._has_skill(actor, ZI):
		return
	var p: Dictionary = sim._players[actor]
	if int(p.get("b89_zi_epoch", -1)) != _epoch(sim):
		p.b89_zi_epoch = _epoch(sim)
		p.b89_zi_count = 0
	p.b89_zi_count += 1
	var want := {2: "jiu", 4: "sha", 6: "juedou"}
	if want.has(p.b89_zi_count):
		_queued(sim, _row(actor, ZI, "deck_gain", -1, {"want": want[p.b89_zi_count]}))


static func compared(sim, f: Dictionary, winner: int) -> void:
	if f.effect != YAO:
		return
	var seat := int(f.source)
	if winner == seat:
		var p: Dictionary = sim._players[int(f.target)]
		# Multiple independent skips expiring on the same draw phase do not skip later draws.
		p.b89_skip_draw = true
		sim._emit("skill_mark", {"actor": seat, "target": int(f.target), "skill": YAO, "mark": "skip_next_draw"})
	elif sim._present(seat):
		sim._new_frame(FRAME, _row(seat, YAO, "penalty", -1, {"left": 2}))


static func skip_draw(sim, seat: int) -> bool:
	var p: Dictionary = sim._players[seat]
	if not p.get("b89_skip_draw", false):
		return false
	p.erase("b89_skip_draw")
	return true


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	for key: String in [PI, YAO, XIAO, KUI, NI]:
		if not sim._has_skill(actor, key) or int(sim._hero_turn.used.get(key, -1)) == _epoch(sim):
			continue
		if key == PI and sim._deck.is_empty() and sim._discard.is_empty():
			continue
		var peers: Array = L.seats(sim, actor, key == NI) if key in [YAO, KUI, NI] else [-1]
		for peer: int in peers:
			if key == YAO and not Pin._eligible(sim, actor, peer):
				continue
			if key == KUI and sim._players[peer].hand.is_empty():
				continue
			var op: Dictionary = sim._opt(PLAY, -1, peer, key, key)
			op.label = {PI:"庀材 · 判定", YAO:"谣诼 · 拼点", XIAO:"宵赂 · 摸牌", KUI:"窥机 · 观看手牌", NI:"逆取 · 火焰伤害"}[key]
			if peer >= 0:
				op.label += " · " + _name(sim, peer)
			options.append(op)


static func start_play(sim, seat: int, op: Dictionary) -> void:
	var key := String(op.skill)
	var peer := int(op.target)
	sim._hero_turn.used[key] = _epoch(sim)
	L.skill(sim, seat, key)
	match key:
		PI:
			sim._new_frame(FRAME, _row(seat, key, "judge", -1, {"suits": [], "hero_private": []}))
		YAO:
			sim._native_sp_compare_start(seat, seat, peer, key)
		XIAO:
			sim._new_frame(FRAME, _row(seat, key, "xiaolu_mode", -1, {"picked": []}))
			sim._draw(seat, 2)
		KUI:
			sim._new_frame(FRAME, _row(seat, key, "kuiji", peer, {"picked": [], "suits": []}))
		NI:
			sim._new_frame("damage", {"source": seat, "target": peer, "effect": NI, "material": -1, "nature": "fire", "amount": 1})


static func judged(sim, f: Dictionary, seat: int, id: int, taken: bool) -> void:
	f.step = "distribute"
	if id < 0:
		return
	var face: Dictionary = Wu.face(sim, seat, id, true)
	sim._emit("judge", {"actor": seat, "effect": PI, "shown": face})
	# All final judgment cards still available (including the last repeated suit);
	# replacements and cards already taken by a judgment skill are not duplicated.
	if not taken:
		f.hero_private.append(id)
	if face.suit not in f.suits:
		f.suits.append(face.suit)
		if not sim._deck.is_empty() or not sim._discard.is_empty():
			f.step = "repeat"


static func _zones(sim, target: int, source: int, allow_own := false) -> Array[Dictionary]:
	var rows: Array[Dictionary] = sim._zone_choices(target, false, source)
	if target == source and allow_own:
		rows = rows.filter(func(op: Dictionary) -> bool: return op.action != "hidden")
		for id: int in sim._players[target].hand:
			if sim._native_sp_discard_allowed(target, id):
				rows.append(sim._opt("own_hand", id, target))
	return rows


static func _can_park(sim, source: int, target: int) -> bool:
	return not _zones(sim, target, source).is_empty()


static func sha_target(sim, f: Dictionary, target: int) -> bool:
	var seat := int(f.source)
	var seen: Dictionary = f.get("b89_declared", {})
	for key: String in [YAN, HE]:
		var token := "%s:%s" % [key, target]
		if seen.has(token) or not sim._has_skill(seat, key):
			continue
		if key == YAN and not _can_park(sim, seat, target):
			continue
		if key == HE and (f.sha_targets.size() != 1 or sim._deck.is_empty() and sim._discard.is_empty()):
			continue
		seen[token] = true
		f.b89_declared = seen
		sim._new_frame(FRAME, _row(seat, key, "park" if key == YAN else "show_two", target))
		return true
	return false


static func _equip_count(sim, seat: int) -> int:
	var n := 0
	for slot: String in sim._equip_slots():
		n += int(int(sim._players[seat][slot]) >= 0)
	return n


static func sha_bonus(sim, f: Dictionary, target: int) -> int:
	var seat := int(f.source)
	var n := int(f.get("b89_hit_bonus", 0))
	if sim._has_skill(seat, YAN) and sim._players[seat].hand.size() >= sim._players[target].hand.size() and _equip_count(sim, seat) >= _equip_count(sim, target):
		n += 1
	return n


static func _restore_parked(sim, seat: int) -> void:
	var cards: Array = L.pile(sim, seat, PILE).duplicate()
	if cards.is_empty():
		return
	L._assign(sim, seat, PILE, [])
	if sim._present(seat):
		sim._gain_hand_many(seat, cards, YAN)
		sim._emit("gain", {"actor": seat, "skill": YAN, "amount": cards.size()})
	else:
		for id: int in cards:
			sim._to_discard(id)


static func return_parked(sim) -> void:
	for p: Dictionary in sim._players:
		_restore_parked(sim, int(p.id))


static func _wrap_zones(sim, f: Dictionary, target: int, seat: int, a: String, own: bool) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for raw: Dictionary in _zones(sim, target, seat, own):
		var label := "一张手牌" if raw.action == "hidden" else (_face(sim, int(raw.card)) if raw.action == "own_hand" else String(C.definition(String(raw.effective)).get("name", raw.effective)))
		var item := _op(sim, f, a, label, -1, target, ":" + String(raw.id))
		item.zone_op = raw
		rows.append(item)
	return rows


static func _park(sim, seat: int, peer: int, raw: Dictionary) -> void:
	var p: Dictionary = sim._players[peer]
	var id := -1
	if raw.action == "hidden":
		if p.hand.is_empty():
			return
		id = int(p.hand[sim._rng.pick(p.hand.size())])
	else:
		id = int(p.get(String(raw.action).trim_prefix("remove_"), -1))
	if id < 0 or sim._native_sp_vehicle_stays(peer, id, YAN):
		return
	var lion: bool = sim._take(peer, id, not p.hand.has(id))
	var cards := L.pile(sim, peer, PILE).duplicate()
	cards.append(id)
	L._assign(sim, peer, PILE, cards)
	sim._emit("general_pile", {"actor": peer, "source": seat, "skill": YAN, "amount": cards.size()})
	if lion:
		sim._heal(peer, peer, "baiyin")


static func _show_two(sim, f: Dictionary, sha: Dictionary) -> void:
	var source := int(f.source)
	var ids: Array = sha.get("materials", [])
	var suit := ""
	if not ids.is_empty():
		suit = Wu.suit(sim, source, int(ids[0]))
		for id: int in ids:
			if Wu.suit(sim, source, id) != suit:
				suit = ""
				break
	var shown: Array[Dictionary] = []
	var suits: Array = []
	var revealed: Array[int] = []
	for _i in 2:
		var id: int = sim._pop_draw()
		if id < 0:
			break
		revealed.append(id)
		var face: Dictionary = sim._public_card(id)
		shown.append(face)
		if face.suit not in suits:
			suits.append(face.suit)
		if face.suit == suit:
			sha.b89_hit_bonus = int(sha.get("b89_hit_bonus", 0)) + 1
	sha.b89_block_target = int(f.target)
	sha.b89_block_suits = suits
	sim._emit("reveal_cards", {"actor": source, "skill": HE, "shown_cards": shown})
	for id: int in revealed:
		sim._to_discard(id)


static func queue_black(sim, actor: int) -> void:
	if sim._present(sim._active) and sim._present(actor) and not _zones(sim, sim._active, actor, true).is_empty():
		_queued(sim, _row(actor, MIAO, "black", sim._active))


static func _allowed_cost(sim, seat: int, hand_only := false) -> Array[int]:
	var rows: Array[int] = []
	for id: int in (sim._players[seat].hand if hand_only else L.he(sim, seat)):
		if sim._native_sp_discard_allowed(seat, id) and AE.payable(sim, seat, id):
			rows.append(id)
	return rows


static func step(sim, f: Dictionary) -> void:
	var seat := int(f.source)
	var peer := int(f.target)
	var p: Dictionary = sim._players[seat]
	var opts: Array[Dictionary] = []
	if not sim._present(seat) and f.step != "distribute":
		for id: int in f.get("hero_private", []):
			sim._to_discard(id)
		sim._frames.pop_back()
		return
	match String(f.step):
		"deck_gain":
			sim._frames.pop_back()
			var idx: int = sim._deck.find_custom(func(id: int) -> bool: return sim._cards[id].type == f.want)
			if idx >= 0:
				var id: int = sim._deck.pop_at(idx)
				sim._gain_hand(seat, id, ZI)
				sim._emit("gain", {"actor": seat, "skill": ZI, "amount": 1, "shown": sim._public_card(id)})
		"judge":
			f.step = "await_judge"
			sim._begin_variant_judge(seat, JUDGE)
		"repeat":
			opts.append(_op(sim, f, "att_repeat", "继续判定"))
			_ask(sim, f, seat, opts, "庀材 · 是否再次判定？", true)
		"distribute":
			if not f.hero_private.is_empty() and sim._present(seat):
				for dest: int in L.seats(sim, seat):
					opts.append(_op(sim, f, "att_gift_judges", _name(sim, dest), -1, dest))
				_ask(sim, f, seat, opts, "庀材 · 将判定牌交给一名角色", true)
			else:
				for id: int in f.hero_private:
					sim._to_discard(id)
				sim._frames.pop_back()
		"penalty":
			for id: int in _allowed_cost(sim, seat):
				opts.append(_op(sim, f, "att_discard", _face(sim, id), id, seat))
			if opts.is_empty() or int(f.left) <= 0:
				sim._frames.pop_back()
			else:
				_ask(sim, f, seat, opts, "谣诼 · 弃置两张牌")
		"xiaolu_mode":
			if not _allowed_cost(sim, seat, true).is_empty():
				opts.append(_op(sim, f, "att_x_drop", "弃置两张手牌"))
			if p.hand.size() >= 2:
				for t: int in L.seats(sim, seat, false):
					opts.append(_op(sim, f, "att_x_give", "给" + _name(sim, t) + "两张手牌", -1, t))
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_ask(sim, f, seat, opts, "宵赂 · 选择处理方式")
		"xiaolu_cards":
			var pool: Array = p.hand if int(f.target) >= 0 else _allowed_cost(sim, seat, true)
			for id: int in pool:
				if id not in f.picked:
					opts.append(_op(sim, f, "att_x_card", _face(sim, id), id, seat))
			if f.picked.size() >= 2 or opts.is_empty():
				sim._frames.pop_back()
				if int(f.target) < 0:
					for id: int in f.picked:
						sim._discard_held(seat, id, XIAO)
				elif f.picked.size() == 2 and sim._present(peer):
					sim._native_move_begin()
					for id: int in f.picked:
						sim._take(seat, id)
					sim._gain_hand_many(peer, f.picked, XIAO)
					sim._native_move_end()
					sim._emit("skill_given", {"actor": seat, "target": peer, "skill": XIAO, "amount": 2})
			else:
				_ask(sim, f, seat, opts, "宵赂 · 选择两张手牌")
		"kuiji":
			if not sim._present(peer):
				sim._frames.pop_back()
				return
			for owner: int in [seat, peer]:
				for id: int in sim._players[owner].hand:
					var suit := String(sim._cards[id].suit)
					if suit in f.suits or not sim._native_sp_discard_allowed(owner, id):
						continue
					opts.append(_op(sim, f, "att_k_card", _name(sim, owner) + " · " + _face(sim, id), id, owner))
			if f.picked.size() == 4:
				sim._frames.pop_back()
				sim._native_move_begin()
				for row: Array in f.picked:
					sim._discard_held(int(row[0]), int(row[1]), KUI, false, false, seat)
				sim._native_move_end()
			else:
				_ask(sim, f, seat, opts, "窥机 · 可弃置合计四张不同花色的手牌；取消不支付", true)
				sim._choice.inspected_hand = sim._players[peer].hand.map(sim._public_card)
		"park", "black":
			if not sim._present(peer):
				sim._frames.pop_back()
				return
			opts = _wrap_zones(sim, f, peer, seat, "att_park" if f.step == "park" else "att_black", f.step == "black")
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_ask(sim, f, seat, opts, "鸱咽 · 扣置一张牌" if f.step == "park" else "妙语 · 弃置当前回合角色一张牌", f.step == "park")
		"show_two":
			opts.append(_op(sim, f, "att_show_two", "亮出牌堆顶两张牌"))
			_ask(sim, f, seat, opts, "叱吓 · 是否亮牌？", true)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match String(op.action):
		"pass":
			match String(f.step):
				"repeat": f.step = "distribute"
				"distribute":
					sim._frames.pop_back()
					for id: int in f.hero_private:
						sim._to_discard(id)
				_: sim._frames.pop_back()
		"att_repeat":
			f.step = "judge"
		"att_gift_judges":
			sim._frames.pop_back()
			var dest := int(op.target)
			sim._gain_hand_many(dest, f.hero_private, PI)
			sim._emit("gain", {"actor": dest, "skill": PI, "amount": f.hero_private.size()})
		"att_discard":
			f.left -= 1
			sim._discard_held(actor, int(op.card), YAO)
		"att_x_drop", "att_x_give":
			f.target = -1 if op.action == "att_x_drop" else int(op.target)
			f.step = "xiaolu_cards"
		"att_x_card":
			f.picked.append(int(op.card))
		"att_k_card":
			f.picked.append([int(op.target), int(op.card)])
			f.suits.append(String(sim._cards[int(op.card)].suit))
		"att_park":
			sim._frames.pop_back()
			L.skill(sim, actor, YAN)
			_park(sim, actor, int(f.target), op.zone_op)
		"att_show_two":
			sim._frames.pop_back()
			L.skill(sim, actor, HE)
			_show_two(sim, f, sim._frames.back())
		"att_black":
			sim._frames.pop_back()
			if op.zone_op.action == "own_hand":
				sim._discard_held(int(f.target), int(op.zone_op.card), MIAO)
			else:
				sim._remove_zone_card(int(f.target), op.zone_op, MIAO, actor)
