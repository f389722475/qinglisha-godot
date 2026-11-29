extends RefCounted
## PC 4.6.1.0: ShiDingPin 1657 / ShiFaEn 1658.
## Both read the current turn ledger, not the discard pile or hand-size deltas.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Catalog := preload("res://content/identity_catalog.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_native_shi_chenqun"
const ASK := "pc_native_shi_chenqun_choice"
const DING := "shi_dingpin"
const FA := "shi_faen"


static func _start(sim, actor: int, key: String, stage: String, target := -1) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": target, "effect": key, "step": stage})


static func note_loss(sim, actor: int) -> void:
	if sim._hero_turn.get("turn", -1) != sim._turn:
		return
	var losses: Dictionary = sim._hero_turn.get("b8_actual_losses", {})
	losses[actor] = int(losses.get(actor, 0)) + 1
	sim._hero_turn.b8_actual_losses = losses


static func _most_losses(sim) -> Array[int]:
	var seats := Ledger.seats(sim, sim._active)
	var counts: Dictionary = sim._hero_turn.get("b8_actual_losses", {})
	var peak := 0
	for seat: int in seats:
		peak = maxi(peak, int(counts.get(seat, 0)))
	return seats.filter(func(seat: int) -> bool: return int(counts.get(seat, 0)) == peak) if peak > 0 else []


static func end_turn(sim) -> bool:
	if sim._hero_turn.get("turned_skip", false) or _most_losses(sim).is_empty():
		return false
	for actor: int in Ledger.seats(sim, sim._active):
		var key := "%s:%d" % [DING, actor]
		if sim._has_skill(actor, DING) and not sim._hero_turn.asked.has(key) and sim._players[actor].get("b8_ding_round", -1) != sim._round:
			sim._hero_turn.asked[key] = true
			_start(sim, actor, DING, "ding_peer")
			return true
	return false


static func _push(sim, entry: Dictionary) -> void:
	var pending: Array = sim._v5_state.get("b8_fa_queue", [])
	pending.append(entry)
	sim._v5_state.b8_fa_queue = pending


static func note_card(sim, row: Dictionary) -> void:
	var actor := int(row.get("actor", -1))
	if actor < 0 or sim._hero_turn.get("turn", -1) != sim._turn:
		return
	var opposite: Dictionary = sim._hero_turn.get("b8_fa_next", {})
	if not opposite.is_empty():
		sim._hero_turn.erase("b8_fa_next")
		_push(sim, {"owner": int(opposite.owner), "target": actor, "branch": String(opposite.branch)})
	var prev := int(sim._hero_turn.get("b8_fa_prev", -1))
	sim._hero_turn.b8_fa_prev = actor
	if prev >= 0 and sim._present(prev) and sim._has_skill(prev, FA):
		_push(sim, {"owner": prev, "target": actor})


static func _fa_count(sim, actor: int) -> int:
	var counts: Dictionary = sim._hero_turn.get("b8_fa_count", {})
	return int(counts.get(actor, 0))


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b8_fa_queue", [])
	while not queue.is_empty():
		var ev: Dictionary = queue.pop_front()
		var owner := int(ev.owner)
		var peer := int(ev.target)
		if not sim._present(peer):
			continue
		if ev.has("branch"):
			if ev.branch == "draw":
				sim._draw(peer, 1)
			elif not Ledger.he(sim, peer).is_empty():
				_start(sim, owner, FA, "fa_pay", peer)
				return true
		elif sim._present(owner) and sim._has_skill(owner, FA) and _fa_count(sim, owner) < 2:
			_start(sim, owner, FA, "fa_choice", peer)
			return true
	return false


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"ding_peer":
			for peer: int in _most_losses(sim):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"fa_choice":
			opts.append(Ledger.op(sim, f, "draw", -1, int(f.target)))
			# Stock canPlay(2) requires at least one physical hand/equipment card.
			# Keep old replay offers; for new games the disabled art is not an action.
			if not sim._native_089_skill_cast_rules() or not Ledger.he(sim, int(f.target)).is_empty():
				opts.append(Ledger.op(sim, f, "discard_next", -1, int(f.target)))
		"fa_pay":
			actor = int(f.target)
			for id: int in Ledger.he(sim, actor):
				opts.append(Ledger.op(sim, f, "discard", id, actor))
	Ledger.ask(sim, f, actor, opts, f.step != "fa_pay", ASK)


static func project_ui(d: Dictionary, players: Array) -> void:
	var kind := String(d.get("stage", ""))
	match kind:
		"ding_peer":
			d.pc_portrait_action = "choose_peer"
			d.pc_portrait_self = true
			d.hint = "你可令本回合失去牌最多的1名角色摸2张牌"
		"fa_choice":
			var peer := int(d.target)
			if peer < 0 or peer >= players.size(): return
			var nickname := String(players[peer].get("nickname", ""))
			if nickname.is_empty(): nickname = Catalog.player_name(players[peer])
			if nickname.is_empty(): nickname = "目标角色"
			var captions := {"draw": "%s摸1张牌" % nickname, "discard_next": "%s弃1张牌" % nickname, "pass": "取消"}
			var receipts := {}
			for op: Dictionary in d.options: receipts[op.action] = op.id
			var rows: Array[Dictionary] = []
			for action: String in captions:
				rows.append({"action": action, "label": captions[action], "id": receipts.get(action, "")})
			d.pc_labeled_options = true
			d.pc_labeled_rows = rows
			d.hint = "你已触发【法恩】，可选择1项执行，并触发后续效果"
		"fa_pay":
			var pick := MaterialEdit.make(MaterialEdit.cards(d, "discard"), 1, 1)
			if pick.is_empty(): return
			pick.can_cancel = false
			pick.hint = "你已触发【法恩】，请弃置1张牌"
			d.pc_material_edit = pick
			d.pc_fa_discard = true
			d.hint = pick.hint
		_: return
	d.pc_reply_clock = true


static func project_status(sim, seat: int, player: Dictionary) -> void:
	if not player.get("alive", false) or sim._hero_turn.get("turn", -1) != sim._turn: return
	var pending: Dictionary = sim._hero_turn.get("b8_fa_next", {})
	if pending.get("owner", -1) == seat and pending.get("branch") in ["draw", "discard"]:
		player.faen_pending = String(pending.branch)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"ding_peer":
			sim._frames.pop_back()
			sim._players[actor].b8_ding_round = sim._round
			Ledger.skill(sim, actor, DING)
			sim._draw(int(op.target), 2)
		"fa_choice":
			Ledger.skill(sim, actor, FA)
			var counts: Dictionary = sim._hero_turn.get("b8_fa_count", {})
			counts[actor] = _fa_count(sim, actor) + 1
			sim._hero_turn.b8_fa_count = counts
			sim._hero_turn.b8_fa_next = {"owner": actor, "branch": "discard" if op.action == "draw" else "draw"}
			if op.action == "draw":
				sim._frames.pop_back()
				sim._draw(int(f.target), 1)
			elif Ledger.he(sim, int(f.target)).is_empty():
				sim._frames.pop_back()
			else:
				f.step = "fa_pay"
		"fa_pay":
			sim._frames.pop_back()
			sim._discard_held(actor, int(op.card), FA)
