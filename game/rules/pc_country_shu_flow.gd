extends RefCounted
## Phase, transfer and private-zone portions of the original PC Shu rehearsal.
## Never expose personal deck order, draft gifts, or the hidden origin of an ally.

const D := preload("res://content/pc_country_practice.gd")
const C := preload("res://content/identity_catalog.gd")
const Battle := preload("res://rules/pc_country_shu_battle.gd")
const FRAME := "shu_flow"
const PLAY := ["shu_rende", "shu_fangquan"]
const DECISIONS := ["shu_guanxing", "shu_stargaze", "shu_shenzhi", "shu_zaiqi", "shu_rende_peer",
	"shu_rende_gift", "shu_rende_basic", "shu_fangquan_pay", "shu_fangquan_peer", "shu_stash", "shu_shushen", "shu_limit"]


static func fresh() -> Dictionary:
	return {"extra": [], "normal_anchor": -1, "loss": {}, "recover": {}, "phase": {}}


static func prepare(sim) -> void:
	sim._shu.phase = {"rende_peers": [], "rende_total": 0, "fangquan": false}


static func _new(sim, step: String, seat: int, skill: String, fields: Dictionary = {}) -> void:
	var data := {"step": step, "source": seat, "effect": skill, "target": -1}
	data.merge(fields, true)
	sim._new_frame(FRAME, data)


static func _open(sim, f: Dictionary, opts: Array[Dictionary], seat: int, optional := true) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open("shu_" + f.step, seat, opts, f)


static func _invoke(sim, key: String) -> Dictionary:
	return sim._opt("invoke", -1, -1, key, key)


static func append_play(sim, opts: Array[Dictionary], seat: int) -> void:
	if sim._has_skill(seat, "rende") and not sim._players[seat].hand.is_empty() and not _rende_peers(sim, seat).is_empty():
		opts.append(sim._opt("shu_rende", -1, -1, "rende", "rende"))


static func offer_prepare(sim, seat: int) -> bool:
	var state: Dictionary = sim._shu.phase
	for skill in ["guanxing", "shenzhi"]:
		if state.get(skill, false):
			continue
		state[skill] = true
		if not sim._has_skill(seat, skill):
			continue
		if skill == "guanxing" and sim._deck.is_empty() and sim._discard.is_empty():
			continue
		if skill == "shenzhi" and sim._players[seat].hand.is_empty():
			continue
		_new(sim, skill, seat, skill)
		return true
	return false


static func offer_draw(sim, seat: int) -> bool:
	var p: Dictionary = sim._players[seat]
	if not p.get("shu_kongcheng", []).is_empty():
		var cards: Array = p.shu_kongcheng
		p.hand.append_array(cards)
		p.erase("shu_kongcheng")
		sim._emit("gain", {"actor": seat, "skill": "kongcheng", "amount": cards.size()})
	if sim._shu.phase.get("zaiqi", false):
		return false
	sim._shu.phase.zaiqi = true
	if (sim._can_recover(seat) and sim._has_skill(seat, "zaiqi")
			and not (sim._deck.is_empty() and sim._discard.is_empty())):
		_new(sim, "zaiqi", seat, "zaiqi")
		return true
	return false


static func offer_play_skip(sim, seat: int) -> bool:
	if sim._shu.phase.get("fangquan_asked", false) or not sim._has_skill(seat, "fangquan"):
		return false
	sim._shu.phase.fangquan_asked = true
	var opts: Array[Dictionary] = [sim._opt("shu_fangquan", -1, -1, "fangquan", "fangquan"), sim._opt("pass")]
	sim._open("play", seat, opts)
	sim._choice.shu_play_skip = true
	return true


static func play(sim, seat: int, op: Dictionary) -> void:
	if op.action == "shu_rende":
		_new(sim, "rende_peer", seat, "rende")
	elif op.action == "shu_fangquan":
		sim._practice_trigger(seat, "fangquan")
		sim._shu.phase.fangquan = true
		sim._emit("phase_skipped", {"actor": seat, "phase": "play", "card": "fangquan"})
		sim._advance_phase("discard")


static func offer_end(sim, seat: int) -> bool:
	if not sim._shu.phase.get("fangquan", false):
		return false
	sim._shu.phase.fangquan = false
	if not sim._present(seat) or sim._players[seat].hand.is_empty() or _others(sim, seat, "fangquan").is_empty():
		return false
	_new(sim, "fangquan_pay", seat, "fangquan")
	return true


static func next_turn(sim) -> Dictionary:
	var anchor: int = sim._shu.normal_anchor if int(sim._shu.normal_anchor) >= 0 else sim._active
	while not sim._shu.extra.is_empty():
		var seat := int(sim._shu.extra.pop_front())
		if sim._present(seat):
			sim._shu.normal_anchor = anchor
			return {"next": seat, "from": anchor, "extra": true}
	sim._shu.normal_anchor = -1
	return {"next": sim._next_alive(anchor), "from": anchor, "extra": false}


static func note_loss(sim, seat: int) -> void:
	if Battle.enabled(sim) and sim._has_skill(seat, "shushen"):
		var row: Dictionary = sim._shu.loss.get(seat, {"count": 0})
		row.count += 1
		row.hp = int(sim._players[seat].hp)
		sim._shu.loss[seat] = row


static func note_recover(sim, seat: int, count: int) -> void:
	if Battle.enabled(sim) and sim._has_skill(seat, "shushen"):
		sim._shu.recover[seat] = int(sim._shu.recover.get(seat, 0)) + count


static func flush(sim) -> void:
	# A single committed operation or kernel step is a zone-move batch.
	# Drafting a set, selecting a target, or viewing a card emits no loss.
	for i in range(sim._seat_count - 1, -1, -1):
		var seat: int = (sim._active + i) % sim._seat_count
		var hp := int(sim._players[seat].hp)
		var n := int(sim._shu.recover.get(seat, 0))
		var loss: Dictionary = sim._shu.loss.get(seat, {"count": 0, "hp": hp})
		if int(loss.count) > maxi(0, int(loss.hp)):
			n += 1
		if n > 0 and hp > 0 and sim._has_skill(seat, "shushen") and not _allies(sim, seat).is_empty():
			_new(sim, "shushen", seat, "shushen", {"remaining": n})
	sim._shu.loss.clear()
	sim._shu.recover.clear()


static func needs_flush(sim) -> bool:
	return not sim._shu.loss.is_empty() or not sim._shu.recover.is_empty()


static func start_limit(sim, seat: int, n: int) -> void:
	_new(sim, "limit", seat, "", {"count": n, "picked": []})


static func project_player(p: Dictionary, view: Dictionary) -> void:
	var n: int = p.get("shu_kongcheng", []).size()
	if n > 0:
		view.shu_kongcheng = n
	if p.has("shu_sealed"):
		view.shu_sealed = p.shu_sealed


static func give(sim, actor: int, target: int, cards: Array, skill: String) -> void:
	# Only cards explicitly given by another player are subject to 空城.
	# A draw, acquisition, or a card assigned to oneself is not a gift.
	if actor != target and target != sim._active and sim._players[target].hand.is_empty() and sim._has_skill(target, "kongcheng"):
		if Battle.known(sim, target, "kongcheng"):
			_receive(sim, actor, target, cards, skill, true)
		else:
			_new(sim, "stash", actor, skill, {"target": target, "shu_private": cards.duplicate()})
	else:
		_receive(sim, actor, target, cards, skill, false)


static func _receive(sim, actor: int, target: int, cards: Array, skill: String, stash: bool) -> void:
	var p: Dictionary = sim._players[target]
	if stash:
		sim._practice_trigger(target, "kongcheng")
		if not p.has("shu_kongcheng"):
			p.shu_kongcheng = []
		p.shu_kongcheng.append_array(cards)
	else:
		p.hand.append_array(cards)
	if skill != "jiedao": # Collateral keeps its existing, public, displayed weapon movement.
		sim._emit("skill_given", {"actor": actor, "target": target, "skill": skill, "amount": cards.size()})
	if stash:
		sim._emit("shu_stashed", {"actor": target, "source": actor, "amount": cards.size()})


static func cleanup_death(sim, seat: int) -> void:
	var p: Dictionary = sim._players[seat]
	for id: int in p.get("shu_kongcheng", []):
		sim._discard.append(id)
		sim._emit("discard", {"actor": seat, "shown": sim._public_card(id), "card": sim._cards[id].type, "reason": "death"})
	p.erase("shu_kongcheng")


static func _others(sim, actor: int, skill: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for target in sim._seat_count:
		if target != actor and sim._present(target):
			opts.append(sim._opt("shu_target", -1, target, skill, skill))
	return opts


static func _rende_peers(sim, seat: int) -> Array[Dictionary]:
	return _others(sim, seat, "rende").filter(func(op: Dictionary) -> bool: return op.target not in sim._shu.phase.rende_peers)


static func _allies(sim, seat: int) -> Array[Dictionary]:
	var p: Dictionary = sim._players[seat]
	var camp: String = p.gz_origin if int(p.gz_revealed) == 0 else p.role
	if camp.is_empty() or camp.begins_with("wild_"):
		return []
	if int(p.gz_revealed) == 0 and (1 + sim._players.filter(func(q: Dictionary) -> bool: return q.role == camp).size()) * 2 > sim._seat_count:
		return [] # Revealing now would make this seat a lone 野心家.
	return _others(sim, seat, "shushen").filter(func(op: Dictionary) -> bool: return sim._players[int(op.target)].role == camp)


static func _pick_hand(sim, seat: int, skill: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in sim._players[seat].hand:
		opts.append(sim._opt("select", id, -1, skill, skill))
	return opts


static func _rende_basic(sim, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	if sim._can_recover(actor) and not sim._gz_fierce:
		opts.append(sim._opt("shu_basic", -1, actor, "tao", "rende"))
	if not sim._wine_used:
		opts.append(sim._opt("shu_basic", -1, actor, "jiu", "rende"))
	var weapon: String = sim._equipment(actor, "weapon")
	if sim._sha_used < 1 + int(sim._practice.extra_sha) or sim._has_skill(actor, "paoxiao") or weapon == "zhuge":
		for seat in sim._seat_count:
			if not sim._sha_in_range(actor, seat, weapon):
				continue
			for nature in ["", "fire", "thunder"]:
				var op: Dictionary = sim._opt("shu_basic", -1, seat, "sha", "rende")
				if not nature.is_empty():
					op.nature = nature
					op.id += ":" + nature
				opts.append(op)
	return opts


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"guanxing", "shenzhi", "zaiqi":
			_open(sim, f, [_invoke(sim, f.effect)], actor)
		"stargaze":
			for id: int in f.remaining_cards:
				for side: String in ["top", "bottom"]:
					var op: Dictionary = sim._opt("shu_star_" + side, -1, -1, "guanxing", "guanxing")
					op.face = sim._public_card(id)
					op.id += ":%d" % id
					opts.append(op)
			opts.append(sim._opt("shu_star_done", -1, -1, "guanxing", "guanxing"))
			_open(sim, f, opts, actor, false)
			sim._choice.shu_top = f.top.size()
			sim._choice.shu_bottom = f.bottom.size()
		"rende_peer":
			_open(sim, f, _rende_peers(sim, actor), actor)
		"rende_gift", "limit":
			opts = _pick_hand(sim, actor, f.effect)
			if f.step == "limit" and f.picked.size() >= int(f.count):
				opts = opts.filter(func(op: Dictionary) -> bool: return op.card in f.picked)
			if (f.step == "limit" and f.picked.size() == int(f.count)) or (f.step == "rende_gift" and not f.picked.is_empty()):
				opts.append(sim._opt("shu_commit", -1, -1, f.effect, f.effect))
			_open(sim, f, opts, actor, f.step != "limit")
			sim._choice.selected_ids = f.picked.duplicate()
			sim._choice.amount = f.get("count", 0)
		"rende_basic":
			opts = _rende_basic(sim, actor)
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_open(sim, f, opts, actor)
		"fangquan_pay":
			for id: int in sim._players[actor].hand:
				opts.append(sim._opt("discard", id, -1, "fangquan", "fangquan"))
			_open(sim, f, opts, actor)
		"fangquan_peer":
			_open(sim, f, _others(sim, actor, "fangquan"), actor, false)
		"stash":
			_open(sim, f, [_invoke(sim, "kongcheng")], int(f.target))
			sim._choice.amount = f.shu_private.size()
		"shushen":
			opts = _allies(sim, actor) if sim._has_skill(actor, "shushen") else []
			if opts.is_empty() or int(f.remaining) < 1:
				sim._frames.pop_back()
			else:
				_open(sim, f, opts, actor)
				sim._choice.amount = f.remaining


static func _stargaze(sim, f: Dictionary, actor: int) -> void:
	sim._practice_trigger(actor, "guanxing")
	f.shu_private = []
	for _i in mini(5, sim._players.filter(func(p: Dictionary) -> bool: return p.alive).size()):
		var id: int = sim._pop_draw()
		if id >= 0:
			f.shu_private.append(id)
	f.remaining_cards = f.shu_private.duplicate()
	f.top = []
	f.bottom = []
	f.step = "stargaze"


static func _regrow(sim, actor: int) -> void:
	sim._practice_trigger(actor, "zaiqi")
	var p: Dictionary = sim._players[actor]
	var revealed: Array[Dictionary] = []
	var gain: Array[int] = []
	var hearts: Array[int] = []
	for _i in int(p.max_hp) - int(p.hp):
		var id: int = sim._pop_draw()
		if id >= 0:
			revealed.append(sim._public_card(id))
			if sim._cards[id].suit == "heart":
				hearts.append(id)
			else:
				gain.append(id)
	if not revealed.is_empty():
		sim._emit("shu_regrow", {"actor": actor, "skill": "zaiqi", "cards": revealed, "hearts": hearts.size()})
	p.hand.append_array(gain)
	sim._discard.append_array(hearts)
	for _id: int in hearts:
		sim._heal(actor, actor, "zaiqi")
	sim._emit("gain", {"actor": actor, "skill": "zaiqi", "amount": gain.size()})
	sim._enter_play_or_discard()


static func _commit_gift(sim, f: Dictionary, actor: int) -> void:
	sim._practice_trigger(actor, "rende")
	var state: Dictionary = sim._shu.phase
	state.rende_peers.append(int(f.target))
	var before := int(state.rende_total)
	state.rende_total += f.picked.size()
	for id: int in f.picked:
		sim._take(actor, id)
	if before < 2 and int(state.rende_total) >= 2:
		f.step = "rende_basic"
	else:
		sim._frames.pop_back()
	give(sim, actor, int(f.target), f.picked, "rende")


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	var used: bool = op.action != "pass"
	var id := int(op.card)
	match kind:
		"shu_guanxing":
			if used:
				_stargaze(sim, f, actor)
			else:
				sim._frames.pop_back()
		"shu_stargaze":
			if op.action == "shu_star_done":
				f.bottom.append_array(f.remaining_cards)
				sim._deck.assign(f.top + sim._deck + f.bottom)
				sim._frames.pop_back()
				sim._emit("shu_stargazed", {"actor": actor, "skill": "guanxing", "top": f.top.size(), "bottom": f.bottom.size()})
			else:
				var face := int(op.face.id)
				f.remaining_cards.erase(face)
				if op.action == "shu_star_top":
					f.top.append(face)
				else:
					f.bottom.append(face)
		"shu_shenzhi":
			sim._frames.pop_back()
			if used:
				sim._practice_trigger(actor, "shenzhi")
				var hand: Array = sim._players[actor].hand.duplicate()
				for card: int in hand:
					sim._discard_held(actor, card, "shenzhi")
				if hand.size() >= int(sim._players[actor].hp):
					sim._heal(actor, actor, "shenzhi")
		"shu_zaiqi":
			sim._frames.pop_back()
			if used:
				_regrow(sim, actor)
		"shu_rende_peer":
			if not used:
				sim._frames.pop_back()
			else:
				f.target = int(op.target)
				f.step = "rende_gift"
				f.picked = []
		"shu_rende_gift", "shu_limit":
			if op.action == "select":
				if id in f.picked:
					f.picked.erase(id)
				else:
					f.picked.append(id)
			elif used:
				if kind == "shu_rende_gift":
					_commit_gift(sim, f, actor)
				else:
					sim._frames.pop_back()
					for card: int in f.picked:
						sim._discard_held(actor, card, "limit")
			else:
				sim._frames.pop_back()
		"shu_rende_basic":
			sim._frames.pop_back()
			if used:
				sim._shu_basic_use(actor, int(op.target), String(op.effective), String(op.get("nature", "")))
		"shu_fangquan_pay":
			if not used:
				sim._frames.pop_back()
			else:
				f.paid = id
				f.step = "fangquan_peer"
		"shu_fangquan_peer":
			sim._frames.pop_back()
			sim._discard_held(actor, int(f.paid), "fangquan")
			sim._shu.extra.append(int(op.target))
			sim._emit("shu_extra_turn", {"actor": actor, "target": int(op.target), "skill": "fangquan"})
		"shu_stash":
			sim._frames.pop_back()
			_receive(sim, int(f.source), actor, f.shu_private, f.effect, used)
		"shu_shushen":
			if not used:
				sim._frames.pop_back()
			else:
				f.remaining -= 1
				sim._practice_trigger(actor, "shushen")
				sim._draw(int(op.target), 1)
