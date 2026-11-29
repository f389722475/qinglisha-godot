extends RefCounted
## Phase windows and move-batch operations for the native standard Wu generals.
const C := preload("res://content/identity_catalog.gd")
const PC := preload("res://rules/pc_country_shu_battle.gd")
const Battle := preload("res://rules/pc_country_wu_battle.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "wu_turn"
const DECISIONS := ["wu_yinghun_peer", "wu_yinghun_branch", "wu_yinghun_pay", "wu_yingzi",
	"wu_haoshi", "wu_haoshi_peer", "wu_haoshi_give", "wu_keji", "wu_fenxun", "wu_fenji",
	"wu_guzheng_return", "wu_guzheng_gain", "wu_xiaoji"]


static func fresh() -> Dictionary:
	return {"turn": {}, "loose_equipment": {}}


static func new_turn(sim) -> void:
	sim._wu.turn = {"suits": {}, "colors": {}, "classes": {}, "discarded": {}, "end_checked": false, "guzheng_checked": false}


static func _new(sim, step: String, seat: int, skill: String, fields: Dictionary = {}) -> void:
	var data := {"step": step, "source": seat, "effect": skill, "target": -1}
	data.merge(fields, true)
	sim._new_frame(FRAME, data)


static func _open(sim, f: Dictionary, opts: Array[Dictionary], seat: int, optional := true) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open("wu_" + f.step, seat, opts, f)


static func _invoke(sim, skill: String) -> Dictionary:
	return sim._opt("invoke", -1, -1, skill, skill)


static func offer_prepare(sim, seat: int) -> bool:
	if sim._wu.turn.get("yinghun_checked", false):
		return false
	sim._wu.turn.yinghun_checked = true
	var p: Dictionary = sim._players[seat]
	if int(p.hp) >= int(p.max_hp) or not sim._has_skill(seat, "yinghun"):
		return false
	_new(sim, "yinghun_peer", seat, "yinghun", {"amount": int(p.max_hp) - int(p.hp)})
	return true


static func offer_draw(sim, seat: int) -> bool:
	for skill: String in ["yingzi", "haoshi"]:
		var key := skill + "_checked"
		if sim._wu.turn.get(key, false):
			continue
		sim._wu.turn[key] = true
		if not sim._has_skill(seat, skill):
			continue
		if skill == "yingzi" and PC.known(sim, seat, skill):
			sim._wu.turn.yingzi = true
			sim._practice_trigger(seat, "yingzi")
			continue
		_new(sim, skill, seat, skill)
		return true
	return false


static func draw_bonus(sim) -> int:
	return int(sim._wu.turn.get("yingzi", false)) + 2 * int(sim._wu.turn.get("haoshi", false))


static func after_draw(sim, seat: int) -> bool:
	var hand: Array = sim._players[seat].hand
	if sim._wu.turn.get("haoshi", false) and not sim._wu.turn.get("haoshi_given", false) and hand.size() > 5:
		sim._wu.turn.haoshi_given = true
		_new(sim, "haoshi_peer", seat, "haoshi", {"amount": hand.size() / 2})
		return true
	return false


static func offer_fenxun(sim, seat: int) -> bool:
	if sim._wu.turn.get("fenxun_checked", false):
		return false
	sim._wu.turn.fenxun_checked = true
	if not sim._has_skill(seat, "fenxun"):
		return false
	_new(sim, "fenxun", seat, "fenxun")
	return true


static func record_used(sim, e: Dictionary) -> void:
	var actor := int(e.actor)
	if actor != sim._active or sim._phase != "play" or not (sim._has_skill(actor, "keji") or sim._has_skill(actor, "mouduan")):
		return
	var all: Array = e.get("materials", []) if not e.has("shown") else [e.shown]
	var palette := {}
	var suits := {}
	for face: Dictionary in all:
		suits[face.suit] = true
		palette[C.is_red(face.suit)] = true
	if palette.size() == 1:
		sim._wu.turn.colors[palette.keys()[0]] = true
	if suits.size() == 1:
		sim._wu.turn.suits[suits.keys()[0]] = true
	var k: String = C.definition(e.card).get("kind", "")
	if not k.is_empty():
		sim._wu.turn.classes["basic" if k == "basic" else ("trick" if k in ["trick", "delayed"] else "equipment")] = true


static func limit(sim, seat: int, basic: int) -> int:
	var p: Dictionary = sim._players[seat]
	var has_yingzi: bool = sim._has_skill(seat, "yingzi") and PC.known(sim, seat, "yingzi")
	var value := int(p.max_hp) if has_yingzi else basic
	if (sim._active == seat and sim._wu.turn.get("colors", {}).size() < 2 and sim._has_skill(seat, "keji")
			and PC.known(sim, seat, "keji")):
		value += 4
	return value


static func offer_limit(sim, seat: int, basic: int) -> bool:
	if int(sim._players[seat].hand.size()) <= basic:
		return false
	for skill: String in ["yingzi", "keji"]:
		var check := skill + "_limit_checked"
		if sim._wu.turn.get(check, false) or (skill == "keji" and sim._wu.turn.colors.size() > 1):
			continue
		sim._wu.turn[check] = true
		if sim._has_skill(seat, skill) and not PC.known(sim, seat, skill):
			_new(sim, skill, seat, skill, {"only_limit": true})
			return true
	return false


static func note_discard(sim, actor: int, id: int, from_hand: bool) -> void:
	if sim._phase == "discard" and actor == sim._active:
		sim._wu.turn.discarded[id] = from_hand


static func _draw_end_pool(sim) -> Array[int]:
	var cards: Array[int] = []
	for id: int in sim._wu.turn.discarded:
		if sim._discard.has(id):
			cards.append(id)
	return cards


static func offer_guzheng(sim, active: int) -> bool:
	if sim._wu.turn.guzheng_checked:
		return false
	sim._wu.turn.guzheng_checked = true
	var pool := _draw_end_pool(sim)
	if not pool.any(func(id: int) -> bool: return sim._wu.turn.discarded[id]):
		return false
	for i in range(1, sim._seat_count):
		var seat: int = (active + i) % sim._seat_count
		if sim._has_skill(seat, "guzheng"):
			_new(sim, "guzheng_return", seat, "guzheng", {"target": active, "pool": pool})
			return true
	return false


static func offer_fenji(sim, active: int) -> bool:
	if sim._wu.turn.end_checked:
		return false
	sim._wu.turn.end_checked = true
	if not sim._present(active) or not sim._players[active].hand.is_empty():
		return false
	for i in sim._seat_count:
		var seat: int = (active + i) % sim._seat_count
		if sim._has_skill(seat, "fenji"):
			_new(sim, "fenji", seat, "fenji", {"target": active})
			return true
	return false


static func note_equip_loss(sim, actor: int) -> void:
	if sim._has_skill(actor, "xiaoji"):
		sim._wu.loose_equipment[actor] = int(sim._wu.loose_equipment.get(actor, 0)) + 1


static func flush(sim) -> void:
	for i in range(sim._seat_count - 1, -1, -1):
		var actor: int = (sim._active + i) % sim._seat_count
		var n := int(sim._wu.loose_equipment.get(actor, 0))
		if n > 0 and sim._has_skill(actor, "xiaoji"):
			_new(sim, "xiaoji", actor, "xiaoji", {"remaining": n})
	sim._wu.loose_equipment.clear()


static func peers(sim, seat: int, skill: String, only_fewest := false) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	var fewest := 1000
	for peer in sim._seat_count:
		if peer == seat or not sim._present(peer):
			continue
		if only_fewest:
			var n: int = sim._players[peer].hand.size()
			if n > fewest:
				continue
			if n < fewest:
				fewest = n
				opts.clear()
		opts.append(sim._opt("wu_target", -1, peer, skill, skill))
	return opts


static func _mark_select(f: Dictionary, id: int) -> void:
	if id in f.picked:
		f.picked.erase(id)
	else:
		f.picked.append(id)


static func _draft(sim, f: Dictionary, seat: int, cards: Array[int]) -> void:
	var opts: Array[Dictionary] = []
	for id: int in cards:
		if f.picked.size() < int(f.amount) or id in f.picked:
			opts.append(sim._opt("select", id, -1, f.effect, f.effect))
	if f.picked.size() == int(f.amount):
		opts.append(sim._opt("wu_commit", -1, -1, f.effect, f.effect))
	_open(sim, f, opts, seat, false)
	sim._choice.selected_ids = f.picked.duplicate()
	sim._choice.amount = f.amount


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"yingzi", "haoshi", "keji", "fenji", "xiaoji":
			_open(sim, f, [_invoke(sim, f.effect)], actor)
			if f.get("only_limit", false):
				sim._choice.wu_only_limit = true
		"yinghun_peer", "fenxun":
			_open(sim, f, peers(sim, actor, f.effect), actor)
		"yinghun_branch":
			opts.append(sim._opt("wu_yinghun_draw", -1, target, f.effect, f.effect))
			if int(f.amount) > 1:
				opts.append(sim._opt("wu_yinghun_discard", -1, target, f.effect, f.effect))
			_open(sim, f, opts, actor, false)
			sim._choice.amount = f.amount
		"yinghun_pay":
			var cards: Array[int] = sim._owned_cards(target)
			if cards.is_empty():
				sim._frames.pop_back()
			else:
				f.amount = mini(int(f.amount), cards.size())
				_draft(sim, f, target, cards)
		"haoshi_peer":
			opts = peers(sim, actor, f.effect, true)
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_open(sim, f, opts, actor, false)
				sim._choice.amount = f.amount
		"haoshi_give":
			var cards: Array[int] = sim._players[actor].hand
			_draft(sim, f, actor, cards)
		"guzheng_return":
			for id: int in f.pool:
				if sim._wu.turn.discarded[id] and sim._discard.has(id):
					var op: Dictionary = sim._opt("wu_public", -1, target, f.effect, f.effect)
					op.face = sim._public_card(id)
					op.id += ":%d" % id
					opts.append(op)
			_open(sim, f, opts, actor)
		"guzheng_gain":
			f.pool = f.pool.filter(func(id: int) -> bool: return sim._discard.has(id))
			if f.pool.is_empty():
				sim._frames.pop_back()
			else:
				_open(sim, f, [_invoke(sim, f.effect)], actor)
				sim._choice.amount = f.pool.size()


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	var accepted: bool = op.action != "pass"
	match kind:
		"wu_yingzi", "wu_haoshi", "wu_keji":
			sim._frames.pop_back()
			if accepted:
				if not f.get("only_limit", false):
					sim._wu.turn[f.effect] = true
				sim._practice_trigger(actor, String(f.effect))
		"wu_fenxun":
			sim._frames.pop_back()
			if accepted:
				sim._practice_trigger(actor, "fenxun")
				sim._wu.turn.fenxun = int(op.target)
				sim._emit("wu_distance", {"actor": actor, "target": op.target, "skill": "fenxun"})
		"wu_fenji":
			sim._frames.pop_back()
			if accepted:
				sim._practice_trigger(actor, "fenji")
				sim._draw(int(f.target), 2)
				CV.lose_hp(sim, actor, 1, "fenji")
		"wu_xiaoji":
			if not accepted:
				sim._frames.pop_back()
			else:
				f.remaining -= 1
				if int(f.remaining) == 0:
					sim._frames.pop_back()
				sim._practice_trigger(actor, "xiaoji")
				sim._draw(actor, 2)
		"wu_yinghun_peer", "wu_haoshi_peer":
			if not accepted:
				sim._frames.pop_back()
			else:
				f.target = int(op.target)
				f.step = "haoshi_give" if kind == "wu_haoshi_peer" else "yinghun_branch"
				f.picked = []
		"wu_yinghun_branch":
			sim._practice_trigger(actor, "yinghun")
			var largerdraw: bool = op.action == "wu_yinghun_draw"
			sim._draw(int(f.target), int(f.amount) if largerdraw else 1)
			f.amount = 1 if largerdraw else int(f.amount)
			f.step = "yinghun_pay"
		"wu_yinghun_pay", "wu_haoshi_give":
			if op.action == "select":
				_mark_select(f, int(op.card))
			else:
				sim._frames.pop_back()
				if kind == "wu_yinghun_pay":
					for id: int in f.picked:
						sim._discard_held(actor, id, "yinghun")
				else:
					for id: int in f.picked:
						sim._take(actor, id)
					sim._shu_give(actor, int(f.target), f.picked, "haoshi")
		"wu_guzheng_return":
			if not accepted:
				sim._frames.pop_back()
			else:
				var id := int(op.face.id)
				sim._practice_trigger(actor, "guzheng")
				sim._discard.erase(id)
				f.pool.erase(id)
				f.step = "guzheng_gain"
				sim._shu_give(actor, int(f.target), [id], "guzheng")
				sim._emit("wu_return_discard", {"actor": actor, "target": f.target, "skill": "guzheng", "shown": op.face})
		"wu_guzheng_gain":
			sim._frames.pop_back()
			if accepted:
				for id: int in f.pool:
					sim._discard.erase(id)
					sim._players[actor].hand.append(id)
				sim._emit("gain", {"actor": actor, "skill": "guzheng", "amount": f.pool.size()})
