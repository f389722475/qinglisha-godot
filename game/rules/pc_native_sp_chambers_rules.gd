extends RefCounted
## PC 4.6.1.0: DaiGong/ZhaoXin and AnDong/YingShi.
## Private hand review is a decision for one seat, never a public reveal.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Parcel := preload("res://rules/pc_native_sp_parcel_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_sp_chambers"
const ASK := "pc_native_sp_chambers_choice"
const PLAY := "pc_native_sp_chambers_play"
const DAI := "sp_daigong"
const ZHAO := "sp_zhaoxin"
const AN := "sp_andong"
const YING := "sp_yingshi"
const WATCH := "望"
const CHOU := "酬"


static func _new(sim, actor: int, key: String, stage: String, fields := {}) -> void:
	var f := {"source": actor, "effect": key, "target": -1, "step": stage, "picked": []}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func append_play(sim, owner: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(owner, ZHAO) and Ledger.pile(sim, owner, WATCH).size() < 3 and not Ledger.he(sim, owner).is_empty()
			and int(sim._hero_turn.used.get(ZHAO, -1)) != _epoch(sim)):
		var row: Dictionary = sim._opt(PLAY, -1, -1, ZHAO, ZHAO)
		row.label = "昭心 · 放置至多三张望，摸等量牌"
		opts.append(row)


static func begin_play(sim, owner: int) -> void:
	_new(sim, owner, ZHAO, "watch_store")


static func _hearts(sim, owner: int, equipment: bool) -> Array[int]:
	var ids: Array[int] = Ledger.he(sim, owner) if equipment else sim._players[owner].hand
	return ids.filter(func(id: int) -> bool: return Wu.suit(sim, owner, id) == "heart")


static func play_open(sim, owner: int) -> bool:
	if (not sim._has_skill(owner, YING) or int(sim._hero_turn.get("b69_yingshi_seen", -1)) == _epoch(sim)
			or _hearts(sim, owner, true).is_empty() or Ledger.seats(sim, owner, false).is_empty()):
		return false
	for peer: int in Ledger.seats(sim, owner):
		if not Ledger.pile(sim, peer, CHOU).is_empty():
			return false
	sim._hero_turn.b69_yingshi_seen = _epoch(sim)
	_new(sim, owner, YING, "chou_peer")
	return true


static func prevent(sim, f: Dictionary, amount: int) -> bool:
	var owner := int(f.target)
	var dealer := int(f.source)
	if amount <= 0 or dealer < 0 or not sim._present(dealer):
		return false
	if (not f.get("b69_dai_seen", false) and not sim._players[owner].hand.is_empty() and sim._has_skill(owner, DAI)
			and int(sim._players[owner].get("b69_dai_turn", -1)) != sim._turn):
		f.b69_dai_seen = true
		_new(sim, owner, DAI, "dai_reveal", {"target": dealer, "damage": f})
		return true
	if dealer != owner and not f.get("b69_andong_seen", false) and sim._has_skill(owner, AN):
		f.b69_andong_seen = true
		Ledger.skill(sim, owner, AN)
		_new(sim, owner, AN, "and_choice", {"target": dealer, "damage": f})
		return true
	return false


static func heart_exempt(sim, actor: int, id: int) -> bool:
	return int(sim._players[actor].get("b69_heart_exempt_turn", -1)) == sim._turn and Wu.suit(sim, actor, id) == "heart"


static func hand_bonus(sim, actor: int) -> int:
	if int(sim._players[actor].get("b69_heart_exempt_turn", -1)) != sim._turn:
		return 0
	return _hearts(sim, actor, false).filter(func(id: int) -> bool: return not sim._native_sp_prior_limit_exempt(actor, id)).size()


static func draw_end(sim, active: int) -> bool:
	if not sim._present(active):
		return false
	var seen: Array = sim._hero_turn.get("b69_watch_seen", [])
	for owner: int in Ledger.seats(sim, active):
		if owner in seen or Ledger.pile(sim, owner, WATCH).is_empty() or not sim._has_skill(owner, ZHAO):
			continue
		if owner != active and not sim._sha_in_range(owner, active, sim._equipment(owner, "weapon"), false, true):
			continue
		seen.append(owner)
		sim._hero_turn.b69_watch_seen = seen
		_new(sim, owner, ZHAO, "watch_take", {"target": active})
		return true
	return false


static func after_damage(sim, f: Dictionary) -> bool:
	var dealer := int(f.source)
	var receiver := int(f.target)
	if (f.effect != "sha" or f.has("chain_from") or f.get("b69_chou_seen", false) or dealer < 0
			or not sim._present(dealer) or not sim._present(receiver) or Ledger.pile(sim, receiver, CHOU).is_empty()):
		return false
	f.b69_chou_seen = true
	_new(sim, dealer, YING, "chou_take", {"target": receiver})
	return true


static func on_death(sim, receiver: int) -> void:
	var owner := int(sim._players[receiver].get("b69_chou_owner", -1))
	sim._players[receiver].erase("b69_chou_owner")
	if owner >= 0 and sim._present(owner):
		var ids := Ledger.pile(sim, receiver, CHOU)
		if not ids.is_empty():
			Ledger.skill(sim, owner, YING)
			Ledger._redeem(sim, receiver, CHOU, ids.duplicate(), owner)


static func _name(sim, peer: int) -> String:
	return String(sim._hero_profile(sim._players[peer].hero).name)


static func _opt(sim, f: Dictionary, action: String, label: String, id := -1, peer := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, peer)
	op.label = label
	return op


static func _face_label(sim, id: int) -> String:
	var face: Dictionary = sim._public_card(id)
	return "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]


static func _card(sim, f: Dictionary, action: String, id: int, own: bool) -> Dictionary:
	var selected: bool = id in f.picked
	var op := _opt(sim, f, action, ("移除 " if selected else "选 ") + _face_label(sim, id), id)
	op.direct_material = own
	op.selected = selected
	return op


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var peer := int(f.target)
	if not sim._present(owner) or (peer >= 0 and not sim._present(peer)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"dai_reveal":
			opts.append(_opt(sim, f, "sp_room_show", "展示全部手牌"))
			_ask(sim, f, owner, opts, true, "怠攻：是否展示手牌？")
		"dai_choice":
			for id: int in Ledger.he(sim, peer):
				if not f.suits.has(Wu.suit(sim, peer, id)):
					opts.append(_card(sim, f, "sp_room_give", id, true))
			opts.append(_opt(sim, f, "sp_room_prevent", "防止此次伤害", -1, owner))
			_ask(sim, f, peer, opts, false, "怠攻：交出其展示中没有的花色，或防止伤害")
		"and_choice":
			opts.append(_opt(sim, f, "sp_room_allow", "令其私看手牌并取走所有红桃"))
			opts.append(_opt(sim, f, "sp_room_prevent", "防止伤害，本回合红桃手牌不计上限", -1, owner))
			_ask(sim, f, peer, opts, false, "安东：选择防止伤害或允许对方看牌")
		"and_view":
			var names: Array[String] = []
			for id: int in sim._players[peer].hand:
				names.append(_face_label(sim, id))
			opts.append(_opt(sim, f, "sp_room_hearts", "获得其中所有红桃手牌"))
			_ask(sim, f, owner, opts, false, "安东 · 仅你可见：" + "、".join(names))
		"watch_store":
			var capacity := 3 - Ledger.pile(sim, owner, WATCH).size()
			for id: int in Ledger.he(sim, owner):
				if id in f.picked or f.picked.size() < capacity:
					opts.append(_card(sim, f, "sp_room_toggle", id, true))
			if not f.picked.is_empty():
				opts.append(_opt(sim, f, "sp_room_store", "置为「望」并摸等量牌"))
			_ask(sim, f, owner, opts, true, "昭心：选择要存放的一至%d张牌" % capacity)
		"watch_take", "chou_take":
			var is_watch: bool = f.step == "watch_take"
			var from := owner if is_watch else peer
			for id: int in Ledger.pile(sim, from, WATCH if is_watch else CHOU):
				opts.append(_card(sim, f, "sp_room_watch" if is_watch else "sp_room_chou_take", id, false))
			_ask(sim, f, peer if is_watch else owner, opts, true, "是否获得一张「%s」？" % (WATCH if is_watch else CHOU))
		"watch_hit":
			opts.append(_opt(sim, f, "sp_room_hit", "对%s造成1点伤害" % _name(sim, peer), -1, peer))
			_ask(sim, f, owner, opts, true, "昭心：是否造成伤害？")
		"chou_peer":
			for seat: int in Ledger.seats(sim, owner, false):
				opts.append(_opt(sim, f, "sp_room_chou_peer", _name(sim, seat), -1, seat))
			_ask(sim, f, owner, opts, true, "应势：选择承载「酬」的其他角色")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var owner := int(f.source)
	var peer := int(f.target)
	var id := int(op.card)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_room_show":
			f.step = "dai_choice"
			sim._players[owner].b69_dai_turn = sim._turn
			Ledger.skill(sim, owner, DAI)
			var cards: Array = sim._players[owner].hand.duplicate()
			f.suits = {}
			for card: int in cards:
				f.suits[Wu.suit(sim, owner, card)] = true
			sim._emit("hand_revealed", {"actor": owner, "skill": DAI,
				"cards": cards.map(func(card: int) -> Dictionary: return Wu.face(sim, owner, card))})
		"sp_room_give":
			sim._frames.pop_back()
			Ledger.give(sim, actor, owner, id, DAI)
		"sp_room_prevent":
			sim._frames.pop_back()
			sim._frames.pop_back()
			if f.effect == AN:
				sim._players[peer].b69_heart_exempt_turn = sim._turn
			sim._emit("damage_prevented", {"actor": peer, "target": owner, "skill": f.effect, "amount": f.damage.get("amount", 1)})
		"sp_room_allow":
			f.step = "and_view"
		"sp_room_hearts":
			sim._frames.pop_back()
			Parcel._move(sim, peer, owner, _hearts(sim, peer, false), AN)
		"sp_room_toggle":
			if id in f.picked:
				f.picked.erase(id)
			else:
				f.picked.append(id)
		"sp_room_store":
			sim._frames.pop_back()
			sim._hero_turn.used[ZHAO] = _epoch(sim)
			Ledger.skill(sim, owner, ZHAO)
			Ledger._park(sim, owner, WATCH, f.picked, owner, ZHAO)
			sim._draw(owner, f.picked.size())
		"sp_room_watch":
			f.step = "watch_hit"
			Ledger.skill(sim, owner, ZHAO)
			Ledger._redeem(sim, owner, WATCH, [id], peer)
		"sp_room_chou_take":
			sim._frames.pop_back()
			Ledger._redeem(sim, peer, CHOU, [id], owner)
		"sp_room_hit":
			sim._frames.pop_back()
			sim._new_frame("damage", {"source": owner, "target": peer, "effect": ZHAO, "material": -1, "amount": 1})
		"sp_room_chou_peer":
			sim._frames.pop_back()
			peer = int(op.target)
			Ledger.skill(sim, owner, YING)
			sim._players[peer].b69_chou_owner = owner
			Ledger._park(sim, peer, CHOU, _hearts(sim, owner, true), owner, YING)
