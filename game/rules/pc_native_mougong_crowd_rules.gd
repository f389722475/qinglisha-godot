extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
## Native PC 1145–1148 / 1175–1176. Keep trick user, skill owner and damage source distinct.
const C := preload("res://content/identity_catalog.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_mougong_crowd"
const ASK := "pc_native_mougong_crowd_choice"
const PLAY := "pc_native_mougong_crowd_play"
const LI := "mou_lijian"
const BI := "mou_biyue"
const LUAN := "mou_luanji"
const XUE := "mou_xueyi"
const HUO := "mou_huoshou"
const ZAI := "mou_zaiqi"


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _fresh(sim, actor: int, key: String) -> bool:
	return sim._present(actor) and sim._has_skill(actor, key) and int(sim._hero_turn.used.get(key, -1)) != _phase(sim)


static func _hand_materials(sim, actor: int) -> Array[int]:
	var cards: Array[int] = sim._players[actor].hand
	return cards.filter(func(id: int) -> bool: return sim._native_material_allowed(actor, id))


static func _volley_targets(sim, actor: int, materials: Array = []) -> Array[int]:
	if sim._native_no_more_uses(actor):
		return []
	var black := not materials.is_empty() and materials.all(func(id: int) -> bool: return not C.is_red(Wu.suit(sim, actor, id)))
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool:
		return sim._native_target_allowed(actor, seat, "wanjian", black))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if _fresh(sim, actor, LI) and Ledger.seats(sim, actor, false).size() >= 2 and not Ledger.he(sim, actor).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, LI, LI))
	if _fresh(sim, actor, LUAN) and _hand_materials(sim, actor).size() >= 2 and not _volley_targets(sim, actor).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, LUAN, LUAN))


static func start(sim, actor: int, key: String) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": key, "peers": [], "picked": [],
		"step": "lj_peer" if key == LI else "lj_material", "required": 2})


static func material_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if f.effect != LUAN or d.stage != "lj_material" or not f.picked.is_empty():
		return {}
	var legal := MaterialEdit.cards(d, "select")
	var spec := MaterialEdit.make(legal, 2, 2)
	if not spec.is_empty():
		var seconds := {}
		for first: int in legal:
			seconds[first] = legal.filter(func(second: int) -> bool:
				return first != second and not _volley_targets(sim, actor, [first, second]).is_empty())
		spec.seconds = seconds
	return spec


static func play_open(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if not sim._present(actor) or not sim._has_skill(actor, HUO) or int(p.get("b25_huo_open", -1)) == _phase(sim):
		return
	p.b25_huo_open = _phase(sim)
	var candidates: Array = sim._discard.filter(func(id: int) -> bool: return sim._cards[id].type == "nanman")
	if candidates.is_empty():
		return
	var id := int(candidates[sim._rng.pick(candidates.size())])
	Ledger.skill(sim, actor, HUO)
	sim._discard.erase(id)
	sim._gain_hand(actor, id, HUO)
	sim._emit("skill_gain", {"actor": actor, "skill": HUO, "amount": 1, "shown": sim._public_card(id)})
	CV.after_gain(sim, actor, 1)


static func play_allowed(sim, actor: int, effect: String) -> bool:
	return effect != "nanman" or not sim._has_skill(actor, HUO) or int(sim._hero_turn.used.get(HUO, -1)) != _phase(sim)


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind == "damage":
		var heard: int = int(sim._v5_state.get("b25_biyue_turn", -1))
		if heard != sim._turn:
			if not Ledger.seats(sim, sim._active).any(func(seat: int) -> bool: return sim._has_skill(seat, BI, true)):
				return
			sim._v5_state.b25_biyue_turn = sim._turn
			sim._v5_state.b25_biyue_seen = []
		var targets: Array = sim._v5_state.b25_biyue_seen
		if not targets.has(int(event.target)):
			targets.append(int(event.target))
		return
	var actor := int(event.get("actor", -1))
	if kind == "use" and event.get("card") == "nanman" and sim._phase == "play" and actor >= 0 and sim._active == actor and sim._has_skill(actor, HUO):
		sim._hero_turn.used[HUO] = _phase(sim)
	if kind != "respond" or event.get("card") != "shan" or sim._frames.is_empty():
		return
	var f: Dictionary = sim._frames.back()
	if f.kind == "card" and f.effect == "wanjian" and int(f.target) == actor and int(f.source) != actor and sim._present(int(f.source)) and sim._has_skill(int(f.source), LUAN):
		f.b25_volley_pending = int(f.get("b25_volley_pending", 0)) + 1


static func before_card(sim, f: Dictionary, declared: Array) -> void:
	var actor := int(f.source)
	var pending := int(f.get("b25_volley_pending", 0))
	if pending > 0:
		f.erase("b25_volley_pending")
		if sim._present(actor) and sim._has_skill(actor, LUAN):
			for _i in range(pending):
				if _tick(sim, actor, LUAN, 3):
					Ledger.skill(sim, actor, LUAN)
					sim._draw(actor, 1)
	if f.get("delay_resolution", false) or f.get("b25_declared", false) or not sim._present(actor):
		return
	if (f.effect == "sha" and f.step != "sha_specify") or (f.effect != "sha" and f.step != "start"):
		return
	if f.effect == "nanman":
		for seat: int in Ledger.seats(sim, sim._active):
			if seat == actor:
				continue
			if sim._has_skill(seat, HUO):
				f.b25_declared = true
				f.b25_huoshou_source = seat
				f.hero_nanman_checked = true
				Ledger.skill(sim, seat, HUO)
				break
			if sim._has_skill(seat, "huoshou"):
				break # NativeBattle.prepare_group handles the earlier standard holder.
	if sim._native_lord_eligible(actor, XUE):
		f.b25_declared = true
		for seat: int in declared:
			if seat != actor and sim._present(seat) and sim._effective_faction(seat) == "群" and _tick(sim, actor, XUE, 2):
				sim._emit("skill", {"actor": actor, "target": seat, "skill": XUE})
				sim._draw(actor, 1)


static func nanman_guard(sim, f: Dictionary, target: int) -> bool:
	if f.effect != "nanman" or not sim._has_skill(target, HUO):
		return false
	sim._emit("card_ineffective", {"actor": f.source, "target": target, "card": "nanman", "skill": HUO})
	return true


static func damage_source(sim, f: Dictionary, fallback: int) -> int:
	var seat := int(f.get("b25_huoshou_source", -1))
	if seat < 0:
		return fallback
	return seat if sim._present(seat) else -1


static func hand_bonus(sim, actor: int) -> int:
	if not sim._native_lord_eligible(actor, XUE):
		return 0
	return 2 * Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return sim._effective_faction(seat) == "群").size()


static func _tick(sim, actor: int, key: String, limit: int) -> bool:
	var p: Dictionary = sim._players[actor]
	var usage: Dictionary = p.get("b25_turn_uses", {})
	if int(p.get("b25_use_turn", -1)) != sim._turn:
		p.b25_use_turn = sim._turn
		usage = {}
		p.b25_turn_uses = usage
	if int(usage.get(key, 0)) >= limit:
		return false
	usage[key] = int(usage.get(key, 0)) + 1
	return true


static func after_damage(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if actor >= 0 and not f.get("b25_zaiqi_seen", false) and sim._present(actor) and sim._has_skill(actor, ZAI):
		f.b25_zaiqi_seen = true
		if sim._players[actor].has("charge_cap"):
			var p: Dictionary = sim._players[actor]
			if int(p.get("charge", 0)) < int(p.get("charge_cap", 0)) and _tick(sim, actor, ZAI, 1):
				Ledger.skill(sim, actor, ZAI)
				sim._native_mou_charge(actor, 1, ZAI)


static func at_end(sim, actor: int) -> void:
	if not _fresh(sim, actor, BI):
		return
	sim._hero_turn.used[BI] = _phase(sim)
	var seen := int(sim._v5_state.b25_biyue_seen.size()) if int(sim._v5_state.get("b25_biyue_turn", -1)) == sim._turn else 0
	Ledger.skill(sim, actor, BI)
	sim._draw(actor, mini(4, seen + 1))


static func discard_end(sim, actor: int) -> bool:
	var charge := int(sim._players[actor].get("charge", 0))
	if charge <= 0 or not _fresh(sim, actor, ZAI):
		return false
	sim._hero_turn.used[ZAI] = _phase(sim)
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": ZAI, "step": "zai_peer",
		"peers": [], "capacity": charge})
	return true


static func _selected_in_seat_order(sim, owner: int, selected: Array) -> Array:
	return Ledger.seats(sim, owner).filter(func(seat: int) -> bool: return selected.has(seat))


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"lj_peer", "zai_peer":
			var lijian: bool = f.step == "lj_peer"
			var cap := Ledger.he(sim, owner).size() + 1 if lijian else int(f.capacity)
			if f.peers.size() < cap:
				for seat: int in Ledger.seats(sim, owner, not lijian):
					if not f.peers.has(seat):
						opts.append(Ledger.op(sim, f, "choose_peer", -1, seat))
			if f.peers.size() >= (2 if lijian else 1):
				opts.append(Ledger.op(sim, f, "commit"))
			Ledger.ask(sim, f, owner, opts, true, ASK)
			sim._choice.selected_count = f.peers.size()
			sim._choice.pick_limit = cap
		"lj_material":
			var ids := Ledger.he(sim, owner) if f.effect == LI else _hand_materials(sim, owner)
			if f.picked.size() < int(f.required):
				for id: int in ids:
					if f.picked.has(id):
						continue
					if f.effect == LI or f.picked.is_empty() or not _volley_targets(sim, owner, [int(f.picked[0]), id]).is_empty():
						opts.append(Ledger.op(sim, f, "select", id))
			else:
				opts.append(Ledger.op(sim, f, "commit"))
			Ledger.ask(sim, f, owner, opts, true, ASK)
			sim._choice.selected_count = f.picked.size()
			sim._choice.required = f.required
		"lj_duel":
			while int(f.cursor) < f.peers.size():
				var caster := int(f.peers[f.cursor])
				var peer := int(f.peers[(int(f.cursor) + 1) % f.peers.size()])
				f.cursor += 1
				if sim._present(caster) and sim._present(peer) and not sim._native_no_more_uses(caster) and sim._native_target_allowed(caster, peer, "juedou"):
					sim._native_virtual_trick(caster, "juedou", [peer], [], LI, -1, 0, owner)
					return
			sim._frames.pop_back()
		"zai_answer":
			while int(f.cursor) < f.peers.size():
				var seat := int(f.peers[f.cursor])
				if sim._present(seat):
					f.target = seat
					for id: int in Ledger.he(sim, seat):
						opts.append(Ledger.op(sim, f, "zai_pay", id, owner))
					var draw: Dictionary = Ledger.op(sim, f, "zai_draw", -1, owner)
					draw.label = "令发动者摸一张牌"
					opts.append(draw)
					Ledger.ask(sim, f, seat, opts, false, ASK)
					return
				f.cursor += 1
			sim._frames.pop_back()


static func zai_answer(f: Dictionary, d: Dictionary) -> Dictionary:
	if d.get("kind") != ASK or d.get("stage") != "zai_answer" or d.get("effect") != ZAI \
			or f.get("kind") != FRAME or f.get("step") != "zai_answer" or f.get("effect") != ZAI or f.target != d.actor:
		return {}
	# MouZaiQi: L228–242 changes the UI action step locally. Keep the
	# authoritative draw/pay IDs for both replays and the final reply.
	var draw := ""
	for op: Dictionary in d.options:
		if op.action == "zai_draw":
			draw = String(op.id)
			break
	return {"source": int(f.source), "draw": draw,
		"pay": MaterialEdit.make(MaterialEdit.cards(d, "zai_pay"), 1, 1)} if not draw.is_empty() else {}


static func target_draft(f: Dictionary, d: Dictionary) -> Dictionary:
	if d.get("kind") != ASK or d.get("stage") != "zai_peer" or d.get("effect") != ZAI \
			or f.get("kind") != FRAME or f.get("step") != "zai_peer" or f.get("effect") != ZAI \
			or f.source != d.actor or not f.peers.is_empty():
		return {}
	var cap := int(f.capacity)
	return TargetDraft.from_options(d, "choose_peer", cap, "你可指定至多%d名角色，其须令你回复体力或摸牌" % cap)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass" or (op.action == TargetDraft.CANCEL and f.step == "zai_peer"):
		sim._frames.pop_back()
		return
	match String(f.step):
		"lj_peer", "zai_peer":
			if op.action == "choose_peer":
				f.peers.append(int(op.target))
			elif f.effect == LI:
				f.required = f.peers.size() - 1
				f.step = "lj_material"
			elif op.action in [TargetDraft.COMMIT, "commit"]:
				var picked: Array = op.targets if op.action == TargetDraft.COMMIT else f.peers
				f.peers = _selected_in_seat_order(sim, actor, picked)
				f.cursor = 0
				f.step = "zai_answer"
				sim._emit("skill", {"actor": actor, "targets": f.peers.duplicate(), "skill": ZAI})
				sim._native_mou_charge(actor, -f.peers.size(), ZAI)
		"lj_material":
			if op.action == "select":
				f.picked.append(int(op.card))
				return
			if op.action == MaterialEdit.COMMIT:
				f.picked = op.materials
			if f.effect == LUAN:
				var targets := _volley_targets(sim, actor, f.picked)
				sim._frames.pop_back()
				if not targets.is_empty():
					sim._hero_turn.used[LUAN] = _phase(sim)
					sim._native_virtual_trick(actor, "wanjian", targets, f.picked, LUAN)
			else:
				f.peers = _selected_in_seat_order(sim, actor, f.peers)
				f.cursor = 0
				f.step = "lj_duel"
				sim._hero_turn.used[LI] = _phase(sim)
				sim._emit("skill", {"actor": actor, "targets": f.peers.duplicate(), "skill": LI})
				sim._native_move_begin()
				for id: int in f.picked:
					sim._discard_held(actor, id, LI)
				sim._native_move_end()
		"zai_answer":
			f.cursor += 1
			var owner := int(f.source)
			if op.action == "zai_pay":
				sim._discard_held(actor, int(op.card), ZAI)
				sim._heal(actor, owner, ZAI)
			else:
				sim._draw(owner, 1)
