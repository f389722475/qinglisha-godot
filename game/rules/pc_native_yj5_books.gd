extends RefCounted
## 蔡邕 395。书是独立的实体区域，不是手牌；通博以等量交换，再分配整副书。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const SuitReader := preload("res://rules/pc_native_mougong_cooperation_rules.gd")
const PI := "yj5_pizhuan"
const TONG := "yj5_tongbo"
const ASK := "pc_native_yj5_library_choice"
const FRAME := "b5_library"


static func observe(sim, kind: String, event: Dictionary) -> void:
	if not F.is_use(kind, event) or SuitReader._observed_suit(event) != "spade":return
	var source := int(event.actor)
	var target := int(event.get("target", -1))
	var targets: Array = []
	if kind == "use":
		targets = event.get("targets", [target] if target >= 0 else [])
		if not event.has("targets") and not sim._frames.is_empty():
			var frame: Dictionary = sim._frames.back()
			if frame.kind == "card" and frame.source == source and frame.effect == event.card and int(frame.id) == int(event.get("frame", -1)):
				targets = sim._native_declared_targets(frame)
	elif event.card == "tao" and target >= 0:
		targets = [target] # A Dodge or Nullification responds to a card, not to that seat as a new target.
	var q: Array = sim._v5_state.get("b5_book_offers", [])
	for a: int in L.seats(sim, source):
		if (a == source or a in targets) and sim._has_skill(a, PI) and L.pile(sim, a, PI).size() < 4:q.append(a)
	if not q.is_empty():sim._v5_state.b5_book_offers = q


static func flush(sim) -> bool:
	var q: Array = sim._v5_state.get("b5_book_offers", [])
	while not q.is_empty():
		var a := int(q.pop_front())
		if sim._present(a) and sim._has_skill(a, PI) and L.pile(sim, a, PI).size() < 4:
			F.start(sim, FRAME, a, PI, "top")
			return true
	return false


static func _complete(sim, a: int) -> bool:
	var suits := {}
	for id: int in L.pile(sim, a, PI):suits[String(sim._cards[id].suit)] = true
	return ["heart", "spade", "club", "diamond"].all(func(s: String) -> bool: return suits.has(s))


static func draw_end(sim, a: int) -> bool:
	if not sim._present(a) or not sim._has_skill(a, TONG) or sim._hero_turn.get("b5_book_phase", -1) == F.epoch(sim):return false
	sim._hero_turn.b5_book_phase = F.epoch(sim)
	if L.pile(sim, a, PI).is_empty() or (G.transferable(sim, a).is_empty() and not _complete(sim, a)):return false
	F.start(sim, FRAME, a, TONG, "exchange", {"outgoing":[], "incoming":[]})
	return true


static func hand_bonus(sim, a: int) -> int:
	return L.pile(sim, a, PI).size() if sim._has_skill(a, PI) else 0


static func cleanup(sim, a: int) -> void:
	var pile := L.pile(sim, a, PI)
	for id: int in pile:sim._to_discard(id)
	pile.clear()


static func _choose(sim, f: Dictionary, opts: Array[Dictionary], ids: Array, selection: Array, limit: int, act: String) -> void:
	for id: int in ids:
		if id not in selection and selection.size() >= limit:continue
		var op := F.card_option(sim, f, act, id)
		op.selected = id in selection
		opts.append(op)


static func step(sim, f: Dictionary) -> void:
	var a := int(f.source)
	if not sim._present(a):
		F.close(sim)
		return
	var opts: Array[Dictionary] = []
	var hint := ""
	var optional := true
	var book := L.pile(sim, a, PI)
	match String(f.step):
		"top":
			opts.append(F.choice(sim, f, "b5_book_top", "将牌堆顶一张牌置为书"))
			hint = "辟撰"
		"exchange":
			var held := G.transferable(sim, a)
			_choose(sim, f, opts, book, f.outgoing, held.size(), "b5_book_out")
			_choose(sim, f, opts, held, f.incoming, book.size(), "b5_book_in")
			if f.outgoing.size() == f.incoming.size() and (not f.outgoing.is_empty() or _complete(sim, a)):
				opts.append(F.choice(sim, f, "b5_book_swap", "确认等量交换"))
			hint = "通博：分别选择等量的书和自己的牌"
		"distribute":
			optional = false
			for id: int in book:opts.append(F.card_option(sim, f, "b5_book_gift", id))
			hint = "通博：选择要分给其他角色的书"
		"recipient":
			optional = false
			for who: int in L.seats(sim, a, false):opts.append(F.peer_option(sim, f, "b5_book_recipient", who))
			hint = "可以把不同的书交给不同角色"
	F.ask(sim, f, a, opts, optional, ASK, hint)


static func _toggle(items: Array, id: int) -> void:
	if id in items:items.erase(id)
	else:items.append(id)


static func apply(sim, a: int, op: Dictionary, f: Dictionary) -> void:
	var book := L.pile(sim, a, PI)
	var id := int(op.card)
	match String(op.action):
		"pass":F.close(sim)
		"b5_book_top":
			F.close(sim)
			if book.size() >= 4:return
			var top: int = sim._pop_draw()
			if top < 0:return
			L.skill(sim, a, PI)
			book.append(top)
			L._assign(sim, a, PI, book)
			L.pile_changed(sim, false)
			sim._emit("general_store", {"actor":a,"pile":PI,"skill":PI,"amount":1,"shown_cards":[sim._public_card(top)]})
		"b5_book_out":_toggle(f.outgoing, id)
		"b5_book_in":_toggle(f.incoming, id)
		"b5_book_swap":
			if f.outgoing.size() != f.incoming.size():return
			L.skill(sim, a, TONG)
			if not f.outgoing.is_empty():
				var lion := false
				sim._native_move_begin(a)
				for old: int in f.outgoing:book.erase(old)
				for put: int in f.incoming:
					if sim._take(a, put, true):lion = true
					book.append(put)
				L._assign(sim, a, PI, book)
				sim._gain_hand_many(a, f.outgoing, TONG)
				sim._native_move_end()
				sim._native_sp4_after_gain(a, f.outgoing.size())
				L.pile_changed(sim, false)
				L.pile_changed(sim, true)
				sim._emit("general_exchange", {"actor":a,"pile":PI,"skill":TONG,"amount":f.outgoing.size(), "shown_cards":book.map(func(x: int) -> Dictionary:return sim._public_card(x))})
				if lion and sim._present(a):sim._heal(a, a, "baiyin")
			if _complete(sim, a) and not L.seats(sim, a, false).is_empty():f.step = "distribute"
			else:F.close(sim)
		"b5_book_gift":
			f.gift = id
			f.step = "recipient"
		"b5_book_recipient":
			var peer := int(op.target)
			id = int(f.gift)
			book.erase(id)
			sim._gain_hand(peer, id, TONG)
			sim._native_sp4_after_gain(peer)
			L.pile_changed(sim, true)
			sim._emit("general_take", {"actor":a,"target":peer,"pile":PI,"skill":TONG,"amount":1,"shown":sim._public_card(id)})
			if book.is_empty():F.close(sim)
			else:f.step = "distribute"
