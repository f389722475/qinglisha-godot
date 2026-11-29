extends RefCounted
## Native 873/874/875. Group 15/16 (军争) explicitly disables 合御.
## Material ownership, rather than converted card name, decides 冲垒.
## 陷坚 stores the original Sha in a real equipment slot with a separate tag.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const Phase := preload("res://rules/pc_native_sp_phase_rules.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const FRAME := "pc_native_ji_trio"
const ASK := "pc_native_ji_trio_choice"
const CHONG := "sp_chonglei"
const CHONG_PICK := "chong_pick"
const CHONG_TAKE := "sp_ji_chong_take"
const CHONG_HINT := "你已触发【冲垒】，请获得其中的1张牌"
const DANG := "sp_dangshi"
const DUAN := "sp_duanjin"
const KAI := "sp_kaigong"
const KAI_SELF := "pc_kaigong_self"
const KAI_SELF_PREFIX := KAI_SELF + ":"
const XIAN := "sp_xianjian"
const ZHE := "sp_zherui"
const HEYU := ["sp_heyu_1520", "sp_heyu_1523", "sp_heyu_1526"]
const SLOTS := {"weapon": "武器", "armor": "防具", "offensive_mount": "进攻坐骑",
	"defensive_mount": "防御坐骑", "treasure": "宝物", "combined_mount": "坐骑"}


static func _name(sim, actor: int) -> String:
	return String(sim._hero_profile(sim._players[actor].hero).name)


static func _start(sim, actor: int, key: String, step_name: String, fields := {}) -> void:
	var frame := {"source": actor, "target": -1, "effect": key, "step": step_name}
	frame.merge(fields, true)
	sim._new_frame(FRAME, frame)


static func _op(sim, f: Dictionary, act: String, label: String, id := -1, target := -1) -> Dictionary:
	var row := Ledger.op(sim, f, act, id, target)
	row.label = label
	row.direct_material = id >= 0
	return row


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], hint: String, optional := false) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func _label(sim, id: int) -> String:
	var face: Dictionary = sim._cards[id]
	return "%s · %s %d" % [C.card_name(String(face.type), String(face.get("nature", ""))), face.suit, face.rank]


static func _zones(sim, actor: int, peer: int, act: String, f: Dictionary, judgment: bool) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for zone: Dictionary in sim._zone_choices(peer, judgment, actor if act == "sp_ji_strip" else -2):
		var row := _op(sim, f, act, "暗手牌" if zone.action == "hidden" else _label(sim, int(zone.card)), int(zone.card), peer)
		row.zone = zone
		opts.append(row)
	return opts


static func locked(sim, actor: int, id: int) -> bool:
	if id < 0 or sim._phase != "play" or actor == sim._active or not sim._present(sim._active):
		return false
	var owner: int = sim._native_use_origin(actor, id)
	return (owner != sim._active and id in sim._players[owner].hand
		and Recon.category(String(sim._cards[id].type)) != 0 and sim._has_skill(sim._active, CHONG))


static func option_allowed(sim, actor: int, op: Dictionary) -> bool:
	if op.get("skill") == CHONG and op.get("effective") == "shan" and int(op.card) >= 0:
		return true
	var ids: Array = op.get("materials", [int(op.card)] if int(op.card) >= 0 else [])
	return not ids.any(func(id: int) -> bool: return locked(sim, actor, id))


static func _queue(sim, key: String, who: int, peer: int) -> void:
	var q: Array = sim._v5_state.get("b82_queue", [])
	q.append({"kind": key, "actor": who, "target": peer})
	sim._v5_state.b82_queue = q


static func _used_basic_answer(kind: String, card: String) -> bool:
	return kind == "respond" and card in ["shan", "tao", "jiu"]


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind not in ["use", "respond"]:
		return
	var owner := int(event.get("actor", -1))
	if owner < 0 or not sim._present(owner):
		return
	var card := String(event.get("card", ""))
	if kind == "use" or _used_basic_answer(kind, card) or (kind == "respond" and card == "wuxie"):
		sim._players[owner].b82_used_turn = sim._turn
	if _used_basic_answer(kind, card) and sim._has_skill(owner, DUAN):
		_queue(sim, DUAN, owner, -1)
	if (kind != "respond" or not sim._phase == "play" or sim._frames.is_empty()
			or not sim._present(sim._active) or not sim._has_skill(sim._active, CHONG)):
		return
	var f: Dictionary = sim._frames.back()
	if f.kind != "card":
		return
	var counterpart := int(event.get("target", f.source))
	if f.step == "counter":
		counterpart = int(f.get("b11_last_counter", f.source))
	if f.step == "dodge":
		counterpart = int(f.source)
	var from: int = sim._active
	if owner == from and counterpart >= 0 and counterpart != from and sim._present(counterpart):
		_queue(sim, CHONG, from, counterpart)
	elif owner != from and counterpart == from:
		_queue(sim, CHONG, from, owner)


static func _used_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return int(sim._players[peer].get("b82_used_turn", -1)) == sim._turn and not sim._zone_choices(peer, true, actor).is_empty())


static func flush(sim) -> bool:
	if not sim._frames.is_empty() and sim._frames.back().kind == FRAME:
		return false
	var q: Array = sim._v5_state.get("b82_queue", [])
	while not q.is_empty():
		var row: Dictionary = q.pop_front()
		var actor := int(row.actor)
		var peer := int(row.target)
		if not sim._present(actor) or not sim._has_skill(actor, String(row.kind)):
			continue
		match String(row.kind):
			CHONG:
				var epoch := int(sim._v5_state.get("b9_phase", 0))
				var p: Dictionary = sim._players[actor]
				if actor != sim._active or sim._phase != "play" or not sim._present(peer) or sim._players[peer].hand.is_empty():
					continue
				if int(p.get("b82_chong_epoch", -1)) != epoch:
					p.b82_chong_epoch = epoch
					p.b82_chong_count = 0
				if int(p.b82_chong_count) >= Ledger.seats(sim, actor, false).size():
					continue
				p.b82_chong_count += 1
				Ledger.skill(sim, actor, CHONG)
				if sim._native_104_skill_cast_rules():
					_start(sim, actor, CHONG, CHONG_PICK, {"target": peer})
				else:
					sim._snatch_card(actor, peer, {"action": "hidden", "card": -1}, CHONG)
			DUAN:
				var peers := _used_peers(sim, actor)
				if peers.is_empty():
					continue
				_start(sim, actor, DUAN, "duan_peer", {"peers": peers})
			ZHE:
				if not sim._present(peer):
					continue
				Ledger.skill(sim, actor, ZHE)
				sim._new_frame("damage", {"source": actor, "target": peer, "material": -1, "effect": ZHE, "amount": 1})
		return true
	return false


static func after_card(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if not sim._present(actor) or f.get("delay_resolution", false):
		return false
	var name := String(f.effect)
	if C.definition(name).get("kind", "") == "basic" and sim._has_skill(actor, DUAN):
		_queue(sim, DUAN, actor, -1)
	if (name != "sha" and name not in Recon.DAMAGE_TRICKS) or not sim._has_skill(actor, DANG):
		return false
	var peers: Array[int] = []
	for peer: int in sim._native_declared_targets(f):
		if peer != actor and peer >= 0 and sim._present(peer) and peer not in peers:
			peers.append(peer)
	if peers.is_empty():
		return false
	_start(sim, actor, DANG, "dang_peer", {"peers": peers})
	return true


static func _has_hand_pair(sim, actor: int) -> bool:
	return not sim._players[actor].hand.is_empty()


static func after_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var target := int(f.target)
	if source < 0 or source == target or sim._deck.size() + sim._discard.size() == 0:
		return false
	var checked: Array = f.get("b82_kai_seen", [])
	for owner: int in [source, target]:
		if (owner in checked or not sim._present(owner) or not sim._has_skill(owner, KAI)
				or int(sim._players[owner].get("b82_kai_turn", -1)) == sim._turn):
			continue
		checked.append(owner)
		f.b82_kai_seen = checked
		var peers: Array[int] = []
		for side: int in [source, target]:
			if sim._present(side) and _has_hand_pair(sim, side):
				peers.append(side)
		if peers.is_empty():
			continue
		_start(sim, owner, KAI, "kai_peer", {"peers": peers})
		return true
	return false


static func _swap_bottom(sim, f: Dictionary, actor: int, old: Array) -> void:
	var holder := int(f.target)
	var replacements: Array[int] = []
	var colors := {}
	for id: int in old:
		var card: int = sim._pop_bottom()
		if card >= 0:
			replacements.append(card)
	if replacements.size() != old.size():
		for i in range(replacements.size() - 1, -1, -1):
			sim._deck.push_back(replacements[i])
		sim._frames.pop_back()
		return
	sim._players[actor].b82_kai_turn = sim._turn
	Ledger.skill(sim, actor, KAI)
	sim._native_move_begin()
	for id: int in old:
		sim._take(holder, id, true)
		sim._deck.push_back(id)
		colors[String(sim._cards[id].suit)] = true
	sim._gain_hand_many(holder, replacements, KAI)
	sim._native_move_end()
	for id in replacements:
		colors[String(sim._cards[id].suit)] = true
	sim._emit("bottom_exchange", {"actor": actor, "target": holder, "skill": KAI, "amount": old.size(),
		"materials": old.map(func(id: int) -> Dictionary: return sim._public_card(id))})
	if colors.size() < 3:
		sim._frames.pop_back()
	else:
		f.known = old.duplicate()
		f.known.append_array(replacements)
		f.step = "kai_use"


static func _kai_spell_options(sim, f: Dictionary, actor: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: int in f.known:
		if id not in sim._deck and id not in sim._players[int(f.target)].hand:
			continue
		for raw: Dictionary in sim._play_options(actor, -1, "", id):
			# _play_options with a pile ID already permits only use, not recast.
			var row := raw.duplicate()
			if sim._native_087_skill_cast_rules():
				row.pc_source_card_use = raw.action == "use"
			row.action = "sp_ji_kai_use"
			row.direct_material = true
			row.label = "使用" + _label(sim, id)
			if row.has("targets"):
				var names: Array = row.targets.map(func(seat: int) -> String: return _name(sim, seat))
				row.label += " → " + "、".join(names)
			elif row.target != actor and int(row.target) >= 0:
				row.label += " → " + _name(sim, int(row.target))
			if int(row.get("collateral_victim", -1)) >= 0:
				row.label += " → " + _name(sim, int(row.collateral_victim))
			rows.append(row)
	return rows


static func _kaigong_context(f: Dictionary, d: Dictionary) -> bool:
	return f.get("kind") == FRAME and f.get("effect") == KAI and d.get("kind") == ASK \
		and int(f.source) == int(d.actor) and f.step == d.get("stage", "")


static func kaigong_self_id(cards: Array[int]) -> String:
	return KAI_SELF_PREFIX + ",".join(cards)


static func _kaigong_self_spec(sim, f: Dictionary, d: Dictionary, actor: int) -> Dictionary:
	if not _kaigong_context(f, d) or f.step != "kai_cards" or int(f.target) != actor or int(d.target) != actor \
			or not f.get("cards", []).is_empty():
		return {}
	var cards: Array[Dictionary] = []
	var pass_wire := ""
	for op: Dictionary in d.options:
		var id := int(op.card)
		if op.action == "pass":
			pass_wire = op.id
		elif op.action == "sp_ji_kai_pick" and not op.selected and id in sim._players[actor].hand:
			cards.append({"card": id})
		else:
			return {}
	var limit := mini(2, mini(cards.size(), sim._deck.size() + sim._discard.size()))
	if limit == 0 or pass_wire.is_empty():
		return {}
	return {"stage": "self", "cards": cards, "min": 1, "max": limit, "pass": pass_wire,
		"hint": "请选择至多%d张手牌展示并与牌堆底交换" % limit}


static func input_kaigong_self(sim, f: Dictionary, d: Dictionary, actor: int, id: String) -> Dictionary:
	if id.length() > 40 or not id.begins_with(KAI_SELF_PREFIX):
		return {}
	var spec := _kaigong_self_spec(sim, f, d, actor)
	if spec.is_empty():
		return {}
	var values := id.trim_prefix(KAI_SELF_PREFIX).split(",")
	var eligible: Array = spec.cards.map(func(o: Dictionary) -> int: return int(o.card))
	var chosen: Array[int] = []
	for token: String in values:
		if not token.is_valid_int() or int(token) not in eligible or int(token) in chosen:
			return {}
		chosen.append(int(token))
	if chosen.size() < int(spec.min) or chosen.size() > int(spec.max) or kaigong_self_id(chosen) != id:
		return {}
	return {"id": id, "action": KAI_SELF, "target": actor, "card": -1, "cards": chosen}


## Stock local request has no positive target-hand IDs in kai_cards.
## Anonymous backs therefore choose a count, not the position or a real ID.
static func kaigong_zone(f: Dictionary, d: Dictionary, public_players: Array) -> Dictionary:
	if not _kaigong_context(f, d) or f.step != "kai_cards" or f.target != d.target:
		return {}
	var peer := int(d.target)
	if peer < 0 or peer >= public_players.size() or peer == int(d.actor):
		return {}
	var receipts := {}
	var pass_wire := ""
	var hand_count := int(public_players[peer].hand_count)
	for op: Dictionary in d.options:
		if op.action == "pass":
			pass_wire = op.id
		elif op.action == "sp_ji_kai_hidden" and int(op.card) == -1 and int(op.target) == -1:
			var amount := int(op.count)
			if amount < 1 or amount > hand_count or receipts.has(amount):
				return {}
			receipts[amount] = op.id
		else:
			return {}  # never change the meaning of a later known-ID authority
	var maximum := receipts.size()
	if maximum < 1 or pass_wire.is_empty():
		return {}
	for amount in range(1, maximum+1):
		if not receipts.has(amount):
			return {}
	var backs: Array[Dictionary] = []
	for i in hand_count:
		backs.append({"back": i, "id": "h%d" % i})
	return {"spell": 1522, "target": peer, "flags": SkillZone.HAND, "hand": backs, "equip": {},
		"judge": [], "pass": pass_wire, "clock": true, "group": {"min": 1, "max": maximum}, "receipts_by_count": receipts,
		"title_asset": "original_pc/skill_zone_titles/game_skill_tittle_1522.png",
		"single_row": "手牌", "tip": "请选择至多%d张手牌展示并与牌堆底交换" % maximum}


static func chonglei_zone(f: Dictionary, d: Dictionary, public_players: Array) -> Dictionary:
	# ChongLei:48–50,103–109,127–147. The military spell's affected
	# peer is already fixed, and a hand-back click sends one cardId=0.
	if d.get("kind") != ASK or d.get("effect") != CHONG or d.get("stage") != CHONG_PICK \
			or f.kind != FRAME or f.effect != CHONG or f.step != CHONG_PICK \
			or f.source != d.actor or f.target != d.target or d.options.size() != 1:
		return {}
	var zone := SkillZone.project(d, public_players, {}, [1518, ASK, CHONG_PICK, CHONG_TAKE, SkillZone.HAND])
	if not zone.is_empty():
		zone.tip = CHONG_HINT
		zone.clock = true
		zone.no_cancel = true
	return zone


static func project_kaigong(sim, f: Dictionary, d: Dictionary) -> void:
	if not _kaigong_context(f, d):
		return
	var actor := int(d.actor)
	match String(f.step):
		"kai_peer":
			var targets: Array[Dictionary] = []
			var pass_wire := ""
			var other := -1
			for op: Dictionary in d.options:
				if op.action == "sp_ji_peer" and int(op.target) >= 0:
					var peer := int(op.target)
					targets.append({"seat": peer, "id": op.id})
					if peer != actor:
						other = peer
				elif op.action == "pass":
					pass_wire = op.id
			if targets.is_empty():
				return
			var hint := "你可以发动慨公，将自己的手牌与牌堆底交换" if other < 0 \
					else "你可以发动慨公，将自己或%s的手牌与牌堆底交换" % _name(sim, other)
			d.pc_kaigong = {"stage": "target", "targets": targets, "pass": pass_wire, "hint": hint, "other": other}
			d.hint = hint
			d.pc_reply_clock = true
		"kai_cards":
			if sim._native_087_skill_cast_rules() and int(f.target) == actor:
				var spec := _kaigong_self_spec(sim, f, d, actor)
				if not spec.is_empty():
					d.pc_kaigong = spec
					d.hint = spec.hint
					d.pc_reply_clock = true
		"kai_use":
			# Explicitly revealed exchange candidates only. A card's source
			# is its current zone after the swap, not its source before it.
			var holder := int(f.target)
			var cards: Array[Dictionary] = []
			for id: int in f.known:
				var source := -1
				if id in sim._deck:
					source = 100
				elif id in sim._players[holder].hand:
					source = holder
				if source < 0:
					continue
				var face: Dictionary = sim._public_card(id)
				face.page_source = source
				cards.append(face)
			if cards.is_empty():
				return
			var hint := "请选择并使用1张慨公交换过的牌"
			d.pc_hand_page = {"spell": 1522, "action": "sp_ji_kai_use", "cards": cards, "hint": hint}
			d.hint = hint
			d.pc_reply_clock = true


static func _trap_cards(sim, actor: int) -> Dictionary:
	return sim._players[actor].get("b82_xian_cards", {})


static func _slots(sim, actor: int) -> Array[String]:
	var out: Array[String] = []
	for slot: String in sim._equip_slots():
		if not sim._native_area_closed(actor, slot):
			out.append(slot)
	return out


static func before_sha(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var mats: Array = f.get("materials", [])
	if (mats.size() != 1 or int(mats[0]) < 0 or String(sim._cards[int(mats[0])].type) != "sha"
			or not f.get("b82_literal", false) or f.get("b82_changed_nature", false)):
		return false
	var targets: Array = sim._native_declared_targets(f)
	if targets.size() != 1 or not sim._present(int(targets[0])) or not sim._present(actor):
		return false
	var peer := int(targets[0])
	if not f.get("b82_xian_direct", false) and sim._has_skill(actor, XIAN):
		f.b82_xian_direct = true
		_start(sim, actor, XIAN, "xian_mode", {"target": peer, "attacker": actor})
		return true
	if _trap_cards(sim, actor).is_empty():
		return false
	var scanned: Array = f.get("b82_zhe_scan", [])
	for owner in Ledger.seats(sim, sim._active):
		if owner not in scanned and sim._has_skill(owner, ZHE):
			scanned.append(owner)
			f.b82_zhe_scan = scanned
			_start(sim, owner, ZHE, "zhe_offer", {"target": peer, "attacker": actor})
			return true
	return false


static func equip_finish(sim, f: Dictionary) -> void:
	if not f.has("b82_xian_scheduled") or f.get("b73_all_canceled", "") != "":
		return
	var record: Dictionary = f.b82_xian_scheduled
	f.erase("b82_xian_scheduled")
	var id := int(f.material)
	var holder := int(record.holder)
	var slot := String(record.slot)
	if id not in sim._ordering or not sim._present(holder) or sim._native_area_closed(holder, slot):
		return
	sim._equip_ordered(holder, id, slot)
	if int(sim._players[holder].get(slot, -1)) == id:
		var known := _trap_cards(sim, holder)
		known[id] = slot
		sim._players[holder].b82_xian_cards = known
		sim._emit("skill_mark", {"actor": f.source, "target": holder, "skill": XIAN, "shown": sim._public_card(id), "slot": slot})


static func lost_equipment(sim, actor: int, id: int) -> void:
	var marks := _trap_cards(sim, actor)
	if not marks.erase(id) or not sim._present(actor):
		return
	for owner in Ledger.seats(sim, sim._active):
		if sim._has_skill(owner, ZHE):
			_queue(sim, ZHE, owner, actor)


static func project(sim, actor: int, state: Dictionary) -> void:
	var tags := _trap_cards(sim, actor)
	if not tags.is_empty():
		state.xianjian_slots = tags.values()


static func _take_many_options(sim, f: Dictionary, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in sim._native_sp_discard_cards(actor, Ledger.he(sim, actor)):
		var selected: bool = id in f.cards
		if selected or f.cards.size() < int(f.n):
			var op := _op(sim, f, "sp_ji_pay_pick", ("✓ " if selected else "") + _label(sim, id), id)
			op.selected = selected
			opts.append(op)
	if f.cards.size() == int(f.n):
		opts.append(_op(sim, f, "sp_ji_pay_done", "确认弃置"))
	return opts


static func _dang_count(sim) -> int:
	return int(sim._v5_state.get("b82_dang_count", 0)) if int(sim._v5_state.get("b82_dang_round", -1)) == sim._round else 0


static func _begin_pay(sim, f: Dictionary, n: int) -> void:
	var peer := int(f.target)
	var actual: Array[int] = sim._native_sp_discard_cards(peer, Ledger.he(sim, peer))
	f.n = mini(n, actual.size())
	f.cards = []
	f.step = "pay_many"


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var peer := int(f.target)
	var opts: Array[Dictionary] = []
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	match String(f.step):
		"dang_peer", "duan_peer", "kai_peer":
			for seat: int in f.peers:
				if sim._present(seat):
					opts.append(_op(sim, f, "sp_ji_peer", _name(sim, seat), -1, seat))
			_ask(sim, f, owner, opts, "%s：选择一名角色" % {DANG: "荡势", DUAN: "断津", KAI: "慨公"}[f.effect], true)
		"dang_mode":
			var n := maxi(1, _dang_count(sim))
			opts.append(_op(sim, f, "sp_ji_dang_pay", "弃置%d张牌" % n))
			opts.append(_op(sim, f, "sp_ji_dang_hit", "受到1点伤害"))
			_ask(sim, f, peer, opts, "荡势：请选择一项")
		"duan_strip":
			_ask(sim, f, owner, _zones(sim, owner, peer, "sp_ji_strip", f, true), "断津：弃置其区域里的一张牌")
		CHONG_PICK:
			if sim._present(peer) and not sim._players[peer].hand.is_empty():
				var op := _op(sim, f, CHONG_TAKE, "暗手牌", -1, peer)
				op.zone = {"action": "hidden", "card": -1, "target": peer}
				opts.append(op)
			_ask(sim, f, owner, opts, CHONG_HINT)
		"kai_cards":
			var max_count := mini(2, mini(sim._players[peer].hand.size(), sim._deck.size() + sim._discard.size()))
			if peer != owner:
				for n in range(1, max_count + 1):
					var op := _op(sim, f, "sp_ji_kai_hidden", "展示并交换%d张暗手牌" % n)
					op.count = n
					op.id += ":%d" % n
					opts.append(op)
			else:
				for id: int in sim._players[peer].hand:
					var selected: bool = id in f.cards
					if selected or f.cards.size() < max_count:
						var op := _op(sim, f, "sp_ji_kai_pick", ("✓ " if selected else "") + _label(sim, id), id)
						op.selected = selected
						opts.append(op)
				if not f.cards.is_empty():
					opts.append(_op(sim, f, "sp_ji_kai_swap", "交换所选手牌"))
			_ask(sim, f, owner, opts, "慨公：与牌堆底交换至多两张手牌", true)
		"kai_use":
			_ask(sim, f, owner, _kai_spell_options(sim, f, owner), "慨公：使用一张参与交换的牌", true)
		"zhe_offer":
			_ask(sim, f, owner, [_op(sim, f, "sp_ji_zhe_start", "令该角色执行陷坚")], "折锐", true)
		"xian_mode":
			var fighter := int(f.attacker)
			opts.append(_op(sim, f, "sp_ji_xian_strip", "摸一张牌，令目标弃牌"))
			if not _slots(sim, peer).is_empty() and not sim._frames[-2].has("b82_xian_scheduled"):
				opts.append(_op(sim, f, "sp_ji_xian_gear", "结算后把此杀置入目标装备栏"))
			_ask(sim, f, fighter, opts, "陷坚：选择处理方式", f.effect == XIAN)
		"xian_slot":
			for slot in _slots(sim, peer):
				var op := _op(sim, f, "sp_ji_xian_slot", String(SLOTS.get(slot, slot)))
				op.slot = slot
				op.id += ":" + slot
				opts.append(op)
			_ask(sim, f, int(f.attacker), opts, "选择目标的装备栏")
		"pay_many":
			if int(f.n) <= 0 or not sim._present(peer):
				sim._frames.pop_back()
			else:
				_ask(sim, f, peer, _take_many_options(sim, f, peer), "弃置%d张牌" % int(f.n))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var peer := int(op.target)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_ji_peer":
			f.target = peer
			match String(f.effect):
				DUAN:
					Ledger.skill(sim, actor, DUAN)
					f.step = "duan_strip"
				DANG:
					Ledger.skill(sim, actor, DANG)
					f.step = "dang_mode"
				KAI:
					f.cards = []
					f.step = "kai_cards"
		"sp_ji_strip":
			sim._frames.pop_back()
			sim._remove_zone_card(peer, op.zone, DUAN, actor)
		CHONG_TAKE:
			sim._frames.pop_back()
			if sim._present(peer):
				sim._snatch_card(actor, peer, op.zone, CHONG)
		"sp_ji_dang_pay":
			var old := _dang_count(sim)
			sim._v5_state.b82_dang_round = sim._round
			sim._v5_state.b82_dang_count = old + 1
			_begin_pay(sim, f, maxi(1, old))
		"sp_ji_dang_hit":
			sim._frames.pop_back()
			sim._new_frame("damage", {"source": int(f.source), "target": actor, "material": -1, "effect": DANG, "amount": 1})
		"sp_ji_kai_pick":
			if id in f.cards: f.cards.erase(id)
			else: f.cards.append(id)
		"sp_ji_kai_swap":
			_swap_bottom(sim, f, actor, f.cards)
		KAI_SELF:
			_swap_bottom(sim, f, actor, op.cards)
		"sp_ji_kai_hidden":
			var cards: Array = sim._players[int(f.target)].hand.duplicate()
			sim._rng.shuffle(cards)
			_swap_bottom(sim, f, actor, cards.slice(0, int(op.count)))
		"sp_ji_kai_use":
			var origin := int(f.target)
			sim._frames.pop_back()
			if id in sim._deck:
				sim._deck.erase(id)
			elif id in sim._players[origin].hand:
				sim._take(origin, id, true)
			else:
				return
			sim._ordering.append(id)
			sim._play_card(actor, peer, id, String(op.effective), String(op.skill), int(op.get("collateral_victim", -1)),
				false, op.get("targets", []), false, true)
		"sp_ji_zhe_start":
			Ledger.skill(sim, actor, ZHE)
			f.step = "xian_mode"
		"sp_ji_xian_strip":
			Ledger.skill(sim, actor, XIAN)
			Recon.draw(sim, actor, 1, XIAN)
			var holder := int(f.target)
			var actual := 0
			for slot: String in sim._equip_slots():
				if int(sim._players[holder].get(slot, -1)) >= 0:
					actual += 1
			if sim._pc_delayed:
				actual += sim._players[holder].judgment.size()
			_begin_pay(sim, f, maxi(1, actual))
		"sp_ji_xian_gear":
			Ledger.skill(sim, actor, XIAN)
			f.step = "xian_slot"
		"sp_ji_xian_slot":
			sim._frames.pop_back()
			sim._frames.back().b82_xian_scheduled = {"holder": f.target, "slot": op.slot}
		"sp_ji_pay_pick":
			if id in f.cards: f.cards.erase(id)
			else: f.cards.append(id)
		"sp_ji_pay_done":
			sim._frames.pop_back()
			sim._native_move_begin()
			for card: int in f.cards:
				sim._discard_held(actor, card, String(f.effect))
			sim._native_move_end()
