extends RefCounted
## Revision-bound play commands and field movement for standard Wu. Drafts
## and the first comparison pledge do not touch card ownership.
const C := preload("res://content/identity_catalog.gd")
const Turn := preload("res://rules/pc_country_wu_turn.gd")
const Battle := preload("res://rules/pc_country_wu_battle.gd")
const Field := preload("res://rules/pc_country_wei_completion_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "wu_play"
const PLAY := ["wu_fanjian", "wu_jieyin", "wu_tianyi", "wu_dimeng", "wu_zhijian"]
const DECISIONS := ["wu_fanjian_pay", "wu_fanjian_peer", "wu_fanjian_effect", "wu_jieyin_peer", "wu_jieyin_pay",
	"wu_tianyi_peer", "wu_tianyi_first", "wu_tianyi_second", "wu_dimeng_first", "wu_dimeng_second",
	"wu_dimeng_pay", "wu_zhijian_pay", "wu_zhijian_peer", "wu_mouduan_first", "wu_mouduan_second", "wu_mouduan_board"]
const START := {"fanjian": "fanjian_pay", "jieyin": "jieyin_peer", "tianyi": "tianyi_peer",
	"dimeng": "dimeng_first", "zhijian": "zhijian_pay"}


static func _new(sim, step: String, seat: int, skill: String) -> void:
	sim._new_frame(FRAME, {"step": step, "source": seat, "effect": skill, "target": -1})


static func _open(sim, f: Dictionary, opts: Array[Dictionary], seat: int, optional := true) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open("wu_" + f.step, seat, opts, f)


static func append_play(sim, opts: Array[Dictionary], actor: int) -> void:
	var hand: Array = sim._players[actor].hand
	for key: String in START:
		if not sim._has_skill(actor, key) or sim._wu.turn.get(key, false):
			continue
		var fits := false
		match key:
			"fanjian": fits = not hand.is_empty()
			"jieyin": fits = hand.size() >= 2 and not _jieyin_targets(sim, actor).is_empty()
			"tianyi": fits = not hand.is_empty() and not _tianyi_peers(sim, actor).is_empty()
			"dimeng": fits = not _dimeng_first(sim, actor).is_empty()
			"zhijian": fits = not _zhijian_cards(sim, actor).is_empty()
		if fits:
			opts.append(sim._opt("wu_" + key, -1, -1, key, key))


static func start(sim, actor: int, skill: String) -> void:
	_new(sim, START[skill], actor, skill)


static func offer_mouduan(sim, actor: int) -> bool:
	if sim._wu.turn.get("mouduan_checked", false):
		return false
	sim._wu.turn.mouduan_checked = true
	if (sim._wu.turn.suits.size() >= 4 or sim._wu.turn.classes.size() >= 3) and sim._has_skill(actor, "mouduan") and not _mouduan_first(sim).is_empty():
		_new(sim, "mouduan_first", actor, "mouduan")
		return true
	return false


static func _jieyin_targets(sim, actor: int) -> Array[Dictionary]:
	return Turn.peers(sim, actor, "jieyin").filter(func(op: Dictionary) -> bool:
		return sim._visible_sex(int(op.target)) == 0 and sim._can_recover(int(op.target)))


static func _tianyi_peers(sim, actor: int) -> Array[Dictionary]:
	return Turn.peers(sim, actor, "tianyi").filter(func(op: Dictionary) -> bool:
		return not sim._players[int(op.target)].hand.is_empty())


static func _dimeng_cost(sim, a: int, b: int) -> int:
	return absi(sim._players[a].hand.size() - sim._players[b].hand.size())


static func _dimeng_peers(sim, actor: int, first: int) -> Array[Dictionary]:
	var n: int = sim._owned_cards(actor).size()
	return Turn.peers(sim, actor, "dimeng").filter(func(op: Dictionary) -> bool:
		return int(op.target) != first and _dimeng_cost(sim, first, int(op.target)) <= n)


static func _dimeng_first(sim, actor: int) -> Array[Dictionary]:
	return Turn.peers(sim, actor, "dimeng").filter(func(op: Dictionary) -> bool:
		return not _dimeng_peers(sim, actor, int(op.target)).is_empty())


static func _mouduan_first(sim) -> Array[int]:
	var ids: Array[int] = []
	for p: Dictionary in sim._players:
		var seat := int(p.id)
		if not Field._field_peers(sim, seat).is_empty():
			ids.append(seat)
	return ids


static func _zhijian_peers(sim, actor: int, id: int) -> Array[Dictionary]:
	var slot: String = C.definition(sim._cards[id].type).get("kind", "")
	var opts: Array[Dictionary] = []
	if slot in sim._equip_slots():
		opts = Turn.peers(sim, actor, "zhijian").filter(func(op: Dictionary) -> bool: return int(sim._players[int(op.target)][slot]) < 0)
	return opts


static func _zhijian_cards(sim, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in sim._players[actor].hand:
		if not _zhijian_peers(sim, actor, id).is_empty():
			opts.append(sim._opt("select", id, -1, "zhijian", "zhijian"))
	return opts


static func _cost_selection(sim, f: Dictionary, actor: int, cards: Array[int]) -> void:
	var opts: Array[Dictionary] = []
	for id: int in cards:
		if f.picked.size() < int(f.amount) or id in f.picked:
			opts.append(sim._opt("select", id, -1, f.effect, f.effect))
	if f.picked.size() == int(f.amount):
		opts.append(sim._opt("wu_commit", -1, -1, f.effect, f.effect))
	_open(sim, f, opts, actor)
	sim._choice.selected_ids = f.picked.duplicate()
	sim._choice.amount = f.amount


static func project(sim, view: Dictionary, viewer: int) -> void:
	if sim._frames.is_empty():
		return
	var f: Dictionary = sim._frames.back()
	if f.kind == FRAME and (f.step == "tianyi_second" or f.step == "tianyi_first" and int(f.source) == viewer):
		view.pindian = {"actor": f.source, "target": f.target, "locked": f.step == "tianyi_second", "skill": "tianyi"}


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"fanjian_pay":
			for id: int in sim._players[actor].hand:
				opts.append(sim._opt("select", id, -1, f.effect, f.effect))
			_open(sim, f, opts, actor)
		"fanjian_peer":
			_open(sim, f, Turn.peers(sim, actor, f.effect), actor)
		"fanjian_effect":
			opts.append(sim._opt("wu_fanjian_show", -1, peer, f.effect, f.effect))
			opts.append(sim._opt("wu_fanjian_lose", -1, peer, f.effect, f.effect))
			_open(sim, f, opts, peer, false)
			sim._choice.suit = f.suit
		"jieyin_peer":
			_open(sim, f, _jieyin_targets(sim, actor), actor)
		"jieyin_pay":
			var hand: Array[int] = sim._players[actor].hand
			_cost_selection(sim, f, actor, hand)
		"tianyi_peer":
			_open(sim, f, _tianyi_peers(sim, actor), actor)
		"tianyi_first", "tianyi_second":
			var seat := actor if f.step == "tianyi_first" else peer
			for id: int in sim._players[seat].hand:
				opts.append(sim._opt("wei_pindian_lock", id, -1, f.effect, f.effect))
			_open(sim, f, opts, seat, seat == actor)
		"dimeng_first":
			_open(sim, f, _dimeng_first(sim, actor), actor)
		"dimeng_second":
			opts = _dimeng_peers(sim, actor, peer)
			_open(sim, f, opts, actor)
			sim._choice.selected_targets = [peer]
		"dimeng_pay":
			_cost_selection(sim, f, actor, sim._owned_cards(actor))
		"zhijian_pay":
			_open(sim, f, _zhijian_cards(sim, actor), actor)
		"zhijian_peer":
			_open(sim, f, _zhijian_peers(sim, actor, int(f.paid)), actor)
		"mouduan_first":
			for seat: int in _mouduan_first(sim):
				opts.append(sim._opt("wu_target", -1, seat, f.effect, f.effect))
			_open(sim, f, opts, actor)
		"mouduan_second":
			for seat: int in Field._field_peers(sim, peer):
				opts.append(sim._opt("wu_target", -1, seat, f.effect, f.effect))
			_open(sim, f, opts, actor)
			sim._choice.selected_targets = [peer]
		"mouduan_board":
			opts = Field._moves(sim, peer, int(f.second), "mouduan")
			_open(sim, f, opts, actor)
			sim._choice.field_seats = [peer, int(f.second)]


static func _do_fanjian(sim, f: Dictionary, actor: int, target: int) -> void:
	var id := int(f.paid)
	f.suit = Battle.suit(sim, actor, id)
	f.target = target
	f.step = "fanjian_effect"
	sim._wu.turn.fanjian = true
	sim._practice_trigger(actor, "fanjian")
	var card := Battle.face(sim, actor, id)
	sim._emit("wu_public_show", {"actor": actor, "target": target, "skill": "fanjian", "cards": [card]})
	sim._take(actor, id)
	sim._shu_give(actor, target, [id], "fanjian")


static func _finish_fanjian(sim, f: Dictionary, seat: int, show: bool) -> void:
	sim._frames.pop_back()
	if not show:
		CV.lose_hp(sim, seat, 1, "fanjian")
		return
	var shown: Array[Dictionary] = []
	for id: int in sim._players[seat].hand:
		shown.append(Battle.face(sim, seat, id))
	sim._emit("wu_public_show", {"actor": seat, "target": f.source, "skill": "fanjian", "cards": shown})
	for id: int in sim._owned_cards(seat):
		if Battle.suit(sim, seat, id) == f.suit:
			sim._discard_held(seat, id, "fanjian")


static func _compare(sim, f: Dictionary, second: int) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var first := int(f.paid)
	sim._take(actor, first)
	sim._take(peer, second)
	sim._discard.append_array([first, second])
	var rank_a := int(sim._cards[first].rank)
	var rank_b := int(sim._cards[second].rank)
	var winner := actor if rank_a > rank_b else (peer if rank_b > rank_a else -1)
	sim._wu.turn.tianyi_result = 1 if winner == actor else -1
	sim._emit("wu_pindian", {"actor": actor, "target": peer, "skill": "tianyi", "winner": winner,
		"cards": [Battle.face(sim, actor, first), Battle.face(sim, peer, second)]})
	sim._frames.pop_back()


static func _swap(sim, f: Dictionary, actor: int) -> void:
	sim._frames.pop_back()
	sim._wu.turn.dimeng = true
	sim._practice_trigger(actor, "dimeng")
	for id: int in f.picked:
		sim._discard_held(actor, id, "dimeng")
	var a := int(f.target)
	var b := int(f.second)
	var left: Array = sim._players[a].hand.duplicate()
	var right: Array = sim._players[b].hand.duplicate()
	# Both hands are replaced in one move. Do not signal transient empty hands.
	for id: int in left:
		sim._take(a, id, false, false)
	for id: int in right:
		sim._take(b, id, false, false)
	sim._players[a].hand.append_array(right)
	sim._players[b].hand.append_array(left)
	if not left.is_empty() and right.is_empty():
		sim._qun_note_hand_empty(a)
	if not right.is_empty() and left.is_empty():
		sim._qun_note_hand_empty(b)
	sim._emit("wu_hand_swap", {"actor": actor, "target": a, "second": b, "first_count": right.size(), "second_count": left.size(),
		"skill": "dimeng"})


static func _equip(sim, actor: int, peer: int, id: int) -> void:
	sim._practice_trigger(actor, "zhijian")
	sim._take(actor, id)
	sim._ordering.append(id)
	sim._equip_ordered(peer, id)
	sim._emit("wu_place_equip", {"actor": actor, "target": peer, "skill": "zhijian", "shown": sim._public_card(id)})
	sim._draw(actor, 1)


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	var id := int(op.card)
	var peer := int(op.target)
	match kind:
		"wu_fanjian_pay", "wu_zhijian_pay":
			f.paid = id
			f.step = "fanjian_peer" if kind == "wu_fanjian_pay" else "zhijian_peer"
		"wu_fanjian_peer":
			_do_fanjian(sim, f, actor, peer)
		"wu_fanjian_effect":
			_finish_fanjian(sim, f, actor, op.action == "wu_fanjian_show")
		"wu_jieyin_peer":
			f.target = peer
			f.picked = []
			f.amount = 2
			f.step = "jieyin_pay"
		"wu_dimeng_first", "wu_mouduan_first", "wu_tianyi_peer":
			f.target = peer
			f.step = {"wu_dimeng_first": "dimeng_second", "wu_mouduan_first": "mouduan_second", "wu_tianyi_peer": "tianyi_first"}[kind]
		"wu_dimeng_second":
			f.second = peer
			f.picked = []
			f.amount = _dimeng_cost(sim, int(f.target), peer)
			if int(f.amount) == 0:
				_swap(sim, f, actor)
			else:
				f.step = "dimeng_pay"
		"wu_dimeng_pay", "wu_jieyin_pay":
			if op.action == "select":
				if id in f.picked:
					f.picked.erase(id)
				else:
					f.picked.append(id)
			elif kind == "wu_dimeng_pay":
				_swap(sim, f, actor)
			else:
				sim._frames.pop_back()
				sim._wu.turn.jieyin = true
				sim._practice_trigger(actor, "jieyin")
				for card: int in f.picked:
					sim._discard_held(actor, card, "jieyin")
				sim._heal(actor, actor, "jieyin")
				sim._heal(actor, int(f.target), "jieyin")
		"wu_mouduan_second":
			f.second = peer
			f.step = "mouduan_board"
		"wu_mouduan_board":
			sim._frames.pop_back()
			sim._practice_trigger(actor, "mouduan")
			Field._move_field(sim, actor, op)
		"wu_zhijian_peer":
			sim._frames.pop_back()
			_equip(sim, actor, peer, int(f.paid))
		"wu_tianyi_first":
			sim._wu.turn.tianyi = true
			sim._practice_trigger(actor, "tianyi")
			f.paid = id
			f.step = "tianyi_second"
		"wu_tianyi_second":
			_compare(sim, f, id)
