extends RefCounted
## PC 4.6.1.0 张恭 11135/1313、陈登 11154/11155。
## Letters follow actual card IDs; private top-of-deck selections never go
## into the public event payload. ZhouXuan consumes the next declaration,
## even if the card's eventual effect is nullified or the guess misses.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_native_sp_posts"
const ASK := "pc_native_sp_posts_choice"
const PLAY := "pc_native_sp_posts_play"
const QIAN := "sp_qianxin_letter"
const MAIL_RANDOM := "mail_random"
const MAIL_CARD := "sp_posts_send_one"
const ZHEN := "sp_zhenxing"
const ZHOU := "sp_zhouxuan"
const FENG := "sp_fengji"
const PREDS := ["sha", "shan", "tao", "jiu", "@trick", "@equip"]
const CAPTIONS := ["杀", "闪", "桃", "酒", "锦囊牌", "装备牌"]


static func _name(sim, peer: int) -> String:
	return String(sim._hero_profile(sim._players[peer].hero).name)


static func _begin(sim, actor: int, skill: String, stage: String, fields := {}) -> void:
	var d := {"source": actor, "target": -1, "effect": skill, "step": stage}
	d.merge(fields, true)
	sim._new_frame(FRAME, d)


static func _op(sim, f: Dictionary, action: String, label: String, card := -1, peer := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, card, peer)
	op.label = label
	op.direct_material = card >= 0
	return op


static func _ask(sim, f: Dictionary, actor: int, options: Array[Dictionary], hint: String, optional := false) -> void:
	if options.is_empty():
		_end(sim, f)
		return
	Ledger.ask(sim, f, actor, options, optional, ASK)
	sim._choice.hint = hint


static func _end(sim, f: Dictionary) -> void:
	# Unselected cards were examined, not drawn. Restore the same top order.
	var hold: Array = f.get("top", [])
	for i in range(hold.size() - 1, -1, -1):
		var id := int(hold[i])
		if id in sim._ordering:
			sim._ordering.erase(id)
			sim._deck.push_front(id)
	sim._frames.pop_back()


static func _reserve_top(sim, count: int) -> Array[int]:
	var hold: Array[int] = []
	for i in range(count):
		var id: int = sim._pop_draw()
		if id < 0:
			break
		sim._ordering.append(id)
		hold.append(id)
	return hold


static func _faces(sim, ids: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in ids:
		out.append(sim._public_card(id))
	return out


static func _card_options(sim, f: Dictionary, ids: Array, action: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in ids:
		var face: Dictionary = sim._cards[id]
		out.append(_op(sim, f, action, "%s · %s %d" % [C.definition(face.type).name, face.suit, face.rank], id))
	return out


static func _letters(sim, actor: int) -> Array:
	return sim._players[actor].get("b75_letters", [])


static func qianxin_marked(sim, seat: int, id: int) -> bool:
	return id in sim._players[seat].hand and _letters(sim, seat).any(
		func(letter: Dictionary) -> bool: return int(letter.card) == id)

static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	var epoch := int(sim._v5_state.get("b9_phase", 0))
	var p: Dictionary = sim._players[actor]
	if Ledger.seats(sim, actor, false).is_empty():
		return
	if sim._has_skill(actor, QIAN) and not p.hand.is_empty() and int(p.get("b75_qian", -1)) != epoch:
		var mail: Dictionary = sim._opt(PLAY, -1, -1, QIAN, QIAN)
		if sim._native_076_skill_cast_rules():
			mail.pc_qianxin_open = true
		options.append(mail)
	if (sim._has_skill(actor, ZHOU) and int(p.get("b75_zhou", -1)) != epoch
			and not sim._native_sp_discard_cards(actor, Recon.he(sim, actor)).is_empty()):
		options.append(sim._opt(PLAY, -1, -1, ZHOU, ZHOU))


static func begin_play(sim, actor: int, skill: String) -> void:
	if skill == QIAN:
		if sim._native_076_skill_cast_rules():
			_begin(sim, actor, QIAN, MAIL_RANDOM)
		else:
			_begin(sim, actor, QIAN, "mail", {"cards": [], "tos": []})
	else:
		_begin(sim, actor, ZHOU, "zhou_pair")


static func _mail_hint(count: int) -> String:
	return "你可将至多%d张手牌随机给其他人各1张，他准备阶段有额外效果" % count


static func mail_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if not sim._native_076_skill_cast_rules() or f.kind != FRAME or f.step != MAIL_RANDOM or f.effect != QIAN:
		return {}
	var cap := mini(2, Ledger.seats(sim, actor, false).size())
	var spec := MaterialEdit.make(MaterialEdit.cards(d, MAIL_CARD), 1, cap)
	if not spec.is_empty():
		spec.hint = _mail_hint(cap)
	return spec


static func _send_mail(sim, actor: int, selected: Array, recipients: Array, f: Dictionary) -> void:
	sim._players[actor].b75_qian = int(sim._v5_state.get("b9_phase", 0))
	Ledger.skill(sim, actor, QIAN)
	sim._rng.shuffle(selected)
	sim._native_move_begin()
	for i in recipients.size():
		var recipient := int(recipients[i])
		var letter := int(selected[i])
		Ledger.give(sim, actor, recipient, letter, QIAN)
		var letters := _letters(sim, recipient)
		letters.append({"author": actor, "card": letter})
		sim._players[recipient].b75_letters = letters
	sim._native_move_end()
	_end(sim, f)


static func _send_random_mail(sim, actor: int, selected: Array, f: Dictionary) -> void:
	var peers := Ledger.seats(sim, actor, false)
	if (selected.is_empty() or selected.size() > mini(2, peers.size())
			or selected.any(func(id: int) -> bool: return id not in sim._players[actor].hand)):
		_end(sim, f)
		return
	sim._rng.shuffle(peers)
	_send_mail(sim, actor, selected, peers.slice(0, selected.size()), f)


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	if not sim._hero_turn.get("b75_feng", false):
		sim._hero_turn.b75_feng = true
		if sim._has_skill(actor, FENG) and p.hand.size() >= int(p.get("b75_prev_hand", 0)):
			sim._hero_turn.b75_feng_cap = actor
			Ledger.skill(sim, actor, FENG)
			Recon.draw(sim, actor, 2, FENG)
			return true
	var letters := _letters(sim, actor)
	while not letters.is_empty():
		var letter: Dictionary = letters.pop_front()
		var author := int(letter.author)
		if int(letter.card) in p.hand and sim._present(author):
			_begin(sim, actor, QIAN, "letter", {"target": author, "letter": letter.card})
			return true
	return false


static func remember_end(sim, actor: int) -> void:
	if sim._present(actor) and sim._has_skill(actor, FENG, true):
		sim._players[actor].b75_prev_hand = sim._players[actor].hand.size()


static func limit_base(sim, actor: int, base: int) -> int:
	return int(sim._players[actor].max_hp) if int(sim._hero_turn.get("b75_feng_cap", -1)) == actor else base


static func limit_delta(sim, actor: int) -> int:
	return int(sim._hero_turn.get("b75_letter_cap", 0)) if actor == sim._active else 0


static func end_tail(sim, actor: int) -> bool:
	if sim._hero_turn.get("b75_end", false):
		return false
	sim._hero_turn.b75_end = true
	if sim._present(actor) and sim._has_skill(actor, ZHEN) and sim._deck.size() + sim._discard.size() > 0:
		_begin(sim, actor, ZHEN, "zhen_offer")
		return true
	return false


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	if (not f.get("b75_zhen_seen", false) and sim._present(actor) and sim._has_skill(actor, ZHEN)
			and sim._deck.size() + sim._discard.size() > 0):
		f.b75_zhen_seen = true
		_begin(sim, actor, ZHEN, "zhen_offer")
		return true
	return false


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind not in ["use", "respond"] or not sim._v5_state.has("b75_predictions"):
		return
	var actor := int(event.get("actor", -1))
	var id := String(event.get("card", ""))
	if actor < 0 or id.is_empty():
		return
	var by_peer: Dictionary = sim._v5_state.b75_predictions
	if not by_peer.has(actor):
		return
	var pending: Dictionary = by_peer[actor]
	by_peer.erase(actor)
	var actual := id
	match Recon.category(id):
		1: actual = "@trick"
		2: actual = "@equip"
	var queue: Array = sim._v5_state.get("b75_post_queue", [])
	for owner in Ledger.seats(sim, sim._active):
		if pending.has(owner) and String(pending[owner]) == actual and sim._has_skill(owner, ZHOU):
			queue.append({"source": owner, "target": actor})
	sim._v5_state.b75_post_queue = queue


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b75_post_queue", [])
	if not sim._frames.is_empty() and sim._frames.back().kind == FRAME:
		return false
	while not queue.is_empty():
		var found: Dictionary = queue.pop_front()
		if sim._present(int(found.source)) and sim._has_skill(int(found.source), ZHOU) and sim._deck.size() + sim._discard.size() > 0:
			Ledger.skill(sim, int(found.source), ZHOU)
			_begin(sim, int(found.source), ZHOU, "zhou_assign", {"target": found.target, "top": _reserve_top(sim, 3)})
			return true
	return false


static func project(sim, actor: int, viewer: int, state: Dictionary) -> void:
	var active := 0
	var private_faces: Array[Dictionary] = []
	for letter: Dictionary in _letters(sim, actor):
		var id := int(letter.card)
		if id in sim._players[actor].hand:
			active += 1
			if viewer == actor:
				private_faces.append(sim._public_card(id))
	if active > 0:
		state.letter_count = active
	if not private_faces.is_empty():
		state.letter_faces = private_faces
	var pending: Dictionary = sim._v5_state.get("b75_predictions", {}).get(actor, {})
	if not pending.is_empty():
		state.zhouxuan_mark = true


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		_end(sim, f)
		return
	var rows: Array[Dictionary] = []
	match String(f.step):
		MAIL_RANDOM:
			var cap := mini(2, Ledger.seats(sim, actor, false).size())
			if cap > 0:
				rows = _card_options(sim, f, sim._players[actor].hand, MAIL_CARD)
			_ask(sim, f, actor, rows, _mail_hint(cap), true)
		"mail":
			var peers := Ledger.seats(sim, actor, false)
			var n := mini(2, peers.size())
			for id: int in sim._players[actor].hand:
				if f.cards.size() >= n and id not in f.cards:
					continue
				var op: Dictionary = _card_options(sim, f, [id], "sp_posts_card")[0]
				op.selected = id in f.cards
				if op.selected:
					op.label = "✓ " + String(op.label)
				rows.append(op)
			if not f.cards.is_empty():
				for peer in peers:
					if f.tos.size() >= f.cards.size() and peer not in f.tos:
						continue
					var selected: bool = peer in f.tos
					var op := _op(sim, f, "sp_posts_mail_target", ("✓ " if selected else "") + _name(sim, peer), -1, peer)
					op.selected = selected
					rows.append(op)
			if not f.cards.is_empty() and f.tos.size() == f.cards.size():
				rows.append(_op(sim, f, "sp_posts_send", "随机发送%d封信" % f.cards.size()))
			_ask(sim, f, actor, rows, "遣信：选择1至2张手牌和等量其他角色", true)
		"letter":
			var author := int(f.target)
			if int(f.letter) not in sim._players[actor].hand or not sim._present(author):
				_end(sim, f)
				return
			if sim._native_076_skill_cast_rules():
				rows = [_op(sim, f, "sp_posts_draw", "摸牌", -1, author),
					_op(sim, f, "sp_posts_cap", "减手牌上限")]
				_ask(sim, f, actor, rows, "选择1项操作，令%s摸2张牌或你本回合手牌上限-2" % _name(sim, author))
				sim._choice.pc_labeled_options = true
				sim._choice.pc_reply_clock = true
				sim._choice.pc_labeled_width = 203 # QianXin:65,72 and SgsConfig:63 (197 + 6).
			else:
				rows = [_op(sim, f, "sp_posts_draw", "令%s摸两张牌" % _name(sim, author), -1, author),
					_op(sim, f, "sp_posts_cap", "本回合手牌上限−2")]
				_ask(sim, f, actor, rows, "遣信：处理你手中这封「信」")
				sim._choice.materials = _faces(sim, [int(f.letter)])
		"zhen_offer":
			_ask(sim, f, actor, [_op(sim, f, "sp_posts_peek", "观看牌堆顶三张牌")], "镇行", true)
		"zhen_take":
			var suit_counts := {}
			for id: int in f.top:
				var suit := String(sim._cards[id].suit)
				suit_counts[suit] = int(suit_counts.get(suit, 0)) + 1
			var selectable: Array = f.top.filter(func(id: int) -> bool: return int(suit_counts[String(sim._cards[id].suit)]) == 1)
			rows = _card_options(sim, f, selectable, "sp_posts_top_take")
			if rows.is_empty():
				rows.append(_op(sim, f, "sp_posts_done", "没有花色独立的牌"))
			_ask(sim, f, actor, rows, "镇行：获得一张花色与其余牌均不同的牌")
			sim._choice.materials = _faces(sim, f.top)
		"zhou_pair":
			rows = _card_options(sim, f, sim._native_sp_discard_cards(actor, Recon.he(sim, actor)), "sp_posts_zhou_pay")
			_ask(sim, f, actor, rows, "周旋：选择要弃置的牌", true)
		"zhou_target":
			for peer in Ledger.seats(sim, actor, false):
				rows.append(_op(sim, f, "sp_posts_zhou_target", _name(sim, peer), -1, peer))
			_ask(sim, f, actor, rows, "周旋：指定另一名角色", true)
		"zhou_predict":
			for i in PREDS.size():
				var op := _op(sim, f, "sp_posts_predict", CAPTIONS[i])
				op.prediction = PREDS[i]
				rows.append(op)
			_ask(sim, f, actor, rows, "周旋：猜测该角色下一次使用或打出的牌")
		"zhou_assign":
			if f.top.is_empty():
				_end(sim, f)
				return
			var id := int(f.top[0])
			for peer in Ledger.seats(sim, actor):
				rows.append(_op(sim, f, "sp_posts_allocate", "交给" + _name(sim, peer), id, peer))
			_ask(sim, f, actor, rows, "周旋：分配第一张所示牌")
			sim._choice.materials = _faces(sim, f.top)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var peer := int(op.target)
	var epoch := int(sim._v5_state.get("b9_phase", 0))
	match String(op.action):
		"pass", "sp_posts_done":
			_end(sim, f)
		"sp_posts_card":
			if id in f.cards:
				f.cards.erase(id)
				if f.tos.size() > f.cards.size():
					f.tos.pop_back()
			else:
				f.cards.append(id)
		"sp_posts_mail_target":
			if peer in f.tos:
				f.tos.erase(peer)
			else:
				f.tos.append(peer)
		"sp_posts_send":
			_send_mail(sim, actor, f.cards, f.tos, f)
		MAIL_CARD:
			_send_random_mail(sim, actor, [id], f)
		MaterialEdit.COMMIT:
			_send_random_mail(sim, actor, op.materials, f)
		"sp_posts_draw":
			Recon.draw(sim, peer, 2, QIAN)
			_end(sim, f)
		"sp_posts_cap":
			sim._hero_turn.b75_letter_cap = int(sim._hero_turn.get("b75_letter_cap", 0)) - 2
			_end(sim, f)
		"sp_posts_peek":
			Ledger.skill(sim, actor, ZHEN)
			f.top = _reserve_top(sim, 3)
			f.step = "zhen_take"
		"sp_posts_top_take":
			f.top.erase(id)
			sim._ordering.erase(id)
			_end(sim, f)
			sim._gain_hand(actor, id, ZHEN)
			sim._emit("deck_gain", {"actor": actor, "skill": ZHEN, "amount": 1})
		"sp_posts_zhou_pay":
			f.cost = id
			f.step = "zhou_target"
		"sp_posts_zhou_target":
			Ledger.skill(sim, actor, ZHOU)
			sim._players[actor].b75_zhou = epoch
			sim._discard_held(actor, int(f.cost), ZHOU)
			f.target = peer
			f.step = "zhou_predict"
		"sp_posts_predict":
			var by_peer: Dictionary = sim._v5_state.get("b75_predictions", {})
			var entries: Dictionary = by_peer.get(int(f.target), {})
			entries[actor] = String(op.prediction)
			by_peer[int(f.target)] = entries
			sim._v5_state.b75_predictions = by_peer
			sim._emit("skill_mark", {"actor": actor, "target": f.target, "skill": ZHOU, "mark": CAPTIONS[PREDS.find(op.prediction)]})
			_end(sim, f)
		"sp_posts_allocate":
			f.top.erase(id)
			sim._ordering.erase(id)
			sim._gain_hand(peer, id, ZHOU)
			sim._emit("deck_gain", {"actor": peer, "source": actor, "skill": ZHOU, "amount": 1})
			if f.top.is_empty():
				_end(sim, f)
