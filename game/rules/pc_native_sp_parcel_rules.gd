extends RefCounted
## PC 4.6.1.0: BiFa/SongCi and XiaShu/KuanShi. Transfers retain the
## physical IDs; only the proper observer can see unopened parcels.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_sp_parcel"
const ASK := "pc_native_sp_parcel_choice"
const PLAY := "pc_native_sp_parcel_play"
const BI := "sp_bifa"
const SONG := "sp_songci"
const XIA := "sp_xiashu"
const KUAN := "sp_kuanshi"
const PEN := "笔伐"


static func _new(sim, actor: int, ability: String, stage: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": ability, "step": stage, "picked": []}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _category(sim, card: int) -> String:
	var kind := String(C.definition(sim._cards[card].type).kind)
	return "trick" if kind == "delayed" else "equip" if kind in sim._equip_slots() else kind


static func _label(sim, id: int) -> String:
	var face: Dictionary = sim._public_card(id)
	return "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]


static func _move(sim, source: int, target: int, ids: Array, ability: String) -> void:
	if ids.is_empty():
		return
	sim._native_move_begin()
	for id: int in ids:
		assert(id in sim._players[source].hand)
		sim._take(source, id)
	sim._gain_hand_many(target, ids, ability)
	sim._native_move_end()
	sim._emit("skill_given", {"actor": source, "target": target, "skill": ability, "amount": ids.size()})
	CV.after_gain(sim, target, ids.size())


static func _pen_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return Ledger.pile(sim, seat, PEN).is_empty())


static func _song_peers(sim, actor: int) -> Array[int]:
	var old: Array = sim._players[actor].get("b62_song_targeted", [])
	return Ledger.seats(sim, actor).filter(func(seat: int) -> bool:
		return seat not in old and sim._players[seat].hand.size() != int(sim._players[seat].hp))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, SONG) or _song_peers(sim, actor).is_empty():
		return
	for seat: int in _song_peers(sim, actor):
		var row: Dictionary = sim._opt(PLAY, -1, seat, SONG, SONG)
		row.label = "颂词 · " + _name(sim, seat)
		opts.append(row)


static func begin_song(sim, actor: int, peer: int) -> void:
	var used: Array = sim._players[actor].get("b62_song_targeted", [])
	used.append(peer)
	sim._players[actor].b62_song_targeted = used
	Ledger.skill(sim, actor, SONG)
	if sim._players[peer].hand.size() < int(sim._players[peer].hp):
		sim._draw(peer, 2)
	else:
		_new(sim, actor, SONG, "song_pay", {"target": peer})


static func _remove_pen(sim, seat: int, reveal: bool) -> int:
	var pile := Ledger.pile(sim, seat, PEN)
	if pile.is_empty():
		return -1
	var id := int(pile.pop_front())
	var p: Dictionary = sim._players[seat]
	p.erase("b62_pen_from")
	Ledger.pile_changed(sim, true)
	var event := {"actor": seat, "skill": BI, "pile": PEN, "amount": 1}
	if reveal:
		event.shown = sim._public_card(id)
	sim._emit("pile_removed", event)
	return id


static func cleanup(sim, seat: int) -> void:
	for peer: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[peer]
		if int(p.get("b62_pen_from", -1)) == seat and not Ledger.pile(sim, peer, PEN).is_empty():
			sim._to_discard(_remove_pen(sim, peer, false))


static func prepare(sim, actor: int) -> bool:
	var pile := Ledger.pile(sim, actor, PEN)
	if not sim._present(actor) or pile.is_empty():
		return false
	var owner := int(sim._players[actor].get("b62_pen_from", -1))
	if owner >= 0 and sim._present(owner):
		_new(sim, owner, BI, "pen_return", {"target": actor, "card": int(pile[0])})
		return true
	sim._to_discard(_remove_pen(sim, actor, false))
	return false


static func play_open(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, XIA)
			or int(sim._hero_turn.get("b62_xia_epoch", -1)) == _epoch(sim)
			or sim._players[actor].hand.is_empty() or Ledger.seats(sim, actor, false).is_empty()):
		return false
	sim._hero_turn.b62_xia_epoch = _epoch(sim)
	_new(sim, actor, XIA, "xia_peer")
	return true


static func offer_end(sim, actor: int) -> bool:
	if not sim._present(actor) or sim._hero_turn.get("turned_skip", false):
		return false
	if (sim._has_skill(actor, BI) and not sim._hero_turn.get("b62_bifa_seen", false)
			and not sim._players[actor].hand.is_empty() and not _pen_peers(sim, actor).is_empty()):
		sim._hero_turn.b62_bifa_seen = true
		_new(sim, actor, BI, "pen_id")
		return true
	if sim._has_skill(actor, KUAN) and not sim._hero_turn.get("b62_kuan_seen", false):
		sim._hero_turn.b62_kuan_seen = true
		_new(sim, actor, KUAN, "kuan_mark")
		return true
	return false


static func turn_open(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if int(p.get("b62_kuan_turn", -1)) == sim._turn:
		return
	p.b62_kuan_turn = sim._turn
	p.erase("b62_kuan_for")
	if p.get("b62_kuan_oath", false):
		p.erase("b62_kuan_oath")
		p.b62_kuan_skip_turn = sim._turn


static func skips_draw(sim, actor: int) -> bool:
	return int(sim._players[actor].get("b62_kuan_skip_turn", -1)) == sim._turn


static func prevent(sim, f: Dictionary, amount: int) -> bool:
	if amount <= 1:
		return false
	var target := int(f.target)
	for seat: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[seat]
		if sim._has_skill(seat, KUAN) and int(p.get("b62_kuan_for", -1)) == target:
			p.erase("b62_kuan_for")
			p.b62_kuan_oath = true
			Ledger.skill(sim, seat, KUAN)
			sim._emit("damage_prevented", {"actor": f.source, "target": target, "amount": amount, "skill": KUAN})
			sim._frames.pop_back()
			return true
	return false


static func project(sim, seat: int, state: Dictionary) -> void:
	var sources: Array[int] = []
	for owner: int in Ledger.seats(sim, sim._active):
		if int(sim._players[owner].get("b62_kuan_for", -1)) == seat:
			sources.append(owner)
	if not sources.is_empty():
		state.kuanshi_from = sources


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, target := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, target)
	op.label = label
	return op


static func _pick(sim, f: Dictionary, id: int, action: String, selecting := false) -> Dictionary:
	var picked: bool = selecting and id in f.picked
	var row := _op(sim, f, action, ("移除 " if picked else "选 ") + _label(sim, id), id)
	row.selected = picked
	row.direct_material = true
	return row


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	if not sim._present(actor) or (peer >= 0 and not sim._present(peer)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"pen_id":
			for id: int in sim._players[actor].hand:
				opts.append(_pick(sim, f, id, "sp_parcel_pen_id"))
			_ask(sim, f, actor, opts, true, "笔伐：扣置一张手牌")
		"pen_seat":
			for seat: int in _pen_peers(sim, actor):
				opts.append(_op(sim, f, "sp_parcel_pen_set", _name(sim, seat), -1, seat))
			_ask(sim, f, actor, opts, true, "笔伐：选择没有笔伐的其他角色")
		"pen_return":
			var kind := _category(sim, int(f.card))
			for id: int in sim._players[peer].hand:
				if _category(sim, id) == kind:
					opts.append(_pick(sim, f, id, "sp_parcel_pen_pay"))
			opts.append(_op(sim, f, "sp_parcel_pen_loss", "移去笔伐并失去1点体力"))
			_ask(sim, f, peer, opts, false, "笔伐：「" + _label(sim, int(f.card)) + "」；可交给对方一张同类手牌并获得笔伐")
			sim._choice.shown = sim._public_card(int(f.card))
		"song_pay":
			var ids: Array[int] = sim._native_sp_discard_cards(peer, Ledger.he(sim, peer))
			var count := mini(2, ids.size())
			for id: int in ids:
				if id in f.picked or f.picked.size() < count:
					opts.append(_pick(sim, f, id, "sp_parcel_toggle", true))
			if f.picked.size() == count:
				opts.append(_op(sim, f, "sp_parcel_song_end", "弃置所选牌"))
			_ask(sim, f, peer, opts, false, "颂词：弃置 %d 张牌" % count)
		"xia_peer":
			for seat: int in Ledger.seats(sim, actor, false):
				opts.append(_op(sim, f, "sp_parcel_xia_give", _name(sim, seat), -1, seat))
			_ask(sim, f, actor, opts, true, "下书：将所有手牌交给一名其他角色")
		"xia_reveal":
			for id: int in sim._players[peer].hand:
				opts.append(_pick(sim, f, id, "sp_parcel_toggle", true))
			opts.append(_op(sim, f, "sp_parcel_show_end", "亮出所选的 %d 张牌" % f.picked.size()))
			_ask(sim, f, peer, opts, false, "下书：任意选择要亮出的手牌，可以不选")
		"xia_collect":
			var shown: Array[String] = []
			for id: int in f.picked:
				shown.append(_label(sim, id))
			opts.append(_op(sim, f, "sp_parcel_take_shown", "获得亮出的牌（%d 张）" % f.picked.size()))
			opts.append(_op(sim, f, "sp_parcel_take_hidden", "获得未亮出的牌（%d 张）" % (sim._players[peer].hand.size() - f.picked.size())))
			opts[0].declared_count = f.picked.size()
			opts[1].declared_count = sim._players[peer].hand.size() - f.picked.size()
			_ask(sim, f, actor, opts, false, "下书：选择一组手牌 · 已亮出 " + ("无" if shown.is_empty() else "、".join(shown)))
		"kuan_mark":
			for seat: int in Ledger.seats(sim, actor):
				opts.append(_op(sim, f, "sp_parcel_kuan", _name(sim, seat), -1, seat))
			_ask(sim, f, actor, opts, true, "宽释：选择一名角色，防止其下次超过1点的伤害")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var source := int(f.source)
	var peer := int(f.target)
	var id := int(op.card)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_parcel_pen_id":
			f.card = id
			f.step = "pen_seat"
		"sp_parcel_pen_set":
			sim._frames.pop_back()
			peer = int(op.target)
			Ledger.skill(sim, actor, BI)
			sim._players[peer].b62_pen_from = actor
			Ledger._park(sim, peer, PEN, [int(f.card)], actor, BI)
		"sp_parcel_pen_pay", "sp_parcel_pen_loss":
			sim._frames.pop_back()
			var pen := _remove_pen(sim, peer, false)
			if op.action == "sp_parcel_pen_pay":
				_move(sim, peer, source, [id], BI)
				sim._gain_hand(peer, pen, BI)
				CV.after_gain(sim, peer, 1)
			else:
				sim._to_discard(pen)
				CV.lose_hp(sim, peer, 1, BI)
		"sp_parcel_toggle":
			if id in f.picked:
				f.picked.erase(id)
			else:
				f.picked.append(id)
		"sp_parcel_song_end":
			sim._frames.pop_back()
			sim._native_move_begin()
			for chosen: int in f.picked:
				sim._discard_held(actor, chosen, SONG)
			sim._native_move_end()
		"sp_parcel_xia_give":
			peer = int(op.target)
			f.target = peer
			f.step = "xia_reveal"
			Ledger.skill(sim, actor, XIA)
			var ids: Array = sim._players[actor].hand.duplicate()
			_move(sim, actor, peer, ids, XIA)
		"sp_parcel_show_end":
			f.step = "xia_collect"
			var cards: Array = f.picked.map(func(card: int) -> Dictionary: return sim._public_card(card))
			sim._emit("hand_revealed", {"actor": actor, "skill": XIA, "cards": cards, "amount": cards.size()})
		"sp_parcel_take_shown", "sp_parcel_take_hidden":
			sim._frames.pop_back()
			var shown: bool = op.action == "sp_parcel_take_shown"
			var ids: Array = sim._players[peer].hand.filter(func(card: int) -> bool: return (card in f.picked) == shown)
			_move(sim, peer, actor, ids, XIA)
		"sp_parcel_kuan":
			sim._frames.pop_back()
			sim._players[source].b62_kuan_for = int(op.target)
			sim._emit("skill", {"actor": source, "target": int(op.target), "skill": KUAN})
