extends RefCounted
## PC 4.6.1.0: 谋荀彧 1231/1232. Quhu commits seat choices privately;
## hand sizes and equipment are unchanged until all three commitments exist.
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_native_mougong_xunyu"
const ASK := "pc_native_mougong_xunyu_choice"
const PLAY := "pc_native_mougong_quhu"
const QU := "mou_quhu"
const MING := "mou_jieming"


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _others(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return not Ledger.he(sim, seat).is_empty())


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, QU) and not Ledger.he(sim, actor).is_empty()
			and int(sim._hero_turn.used.get(QU, -1)) != _phase(sim) and _others(sim, actor).size() >= 2):
		opts.append(sim._opt(PLAY, -1, -1, QU, QU))


static func start(sim, actor: int) -> void:
	var stage := "quhu_pair" if sim._native_111_skill_cast_rules() else "quhu_first"
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": QU, "step": stage})


static func quhu_target_open(d: Dictionary) -> bool:
	return d.get("kind") == ASK and d.get("effect") == QU and d.get("stage") == "quhu_pair"


static func quhu_target_draft(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	var owner := int(f.get("source", -1))
	if not quhu_target_open(d) or f.get("kind") != FRAME or f.get("step") != "quhu_pair" \
			or f.get("effect") != QU or int(d.get("actor", -1)) != owner or not sim._present(owner):
		return {}
	# MouQuHu.lua 149–157,258–273: exactly two targets in a single cast.
	var spec := TargetDraft.from_options(d, "choose_peer", 2, "驱虎：选择两名其他角色")
	if spec.is_empty() or spec.seats.size() < 2:
		return {}
	spec.min = 2
	return spec


static func quhu_seal_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if d.get("kind") != ASK or d.get("effect") != QU or d.get("stage") != "quhu_seal" \
			or int(d.get("actor", -1)) != actor or f.get("kind") != FRAME or f.get("effect") != QU \
			or f.get("step") != "quhu_seal" or int(f.participants[int(f.cursor)]) != actor \
			or not f.choices[actor].is_empty() or not sim._present(actor):
		return {}
	var cards := Ledger.he(sim, actor)
	# MouQuHu.lua 94–106,274–284: one private group, at least one hand/equipment card.
	var spec := MaterialEdit.make(cards, 1, cards.size())
	if not spec.is_empty():
		spec.can_cancel = false
		spec.hint = "驱虎：扣置至少一张自己的牌"
	return spec


static func _quhu_begin(sim, f: Dictionary, actor: int, chosen: Array) -> void:
	var peers := Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return seat in chosen)
	f.participants = [actor]
	f.participants.append_array(peers)
	f.choices = {}
	for seat: int in f.participants:
		f.choices[seat] = []
	f.cursor = 0
	f.step = "quhu_seal"
	sim._hero_turn.used[QU] = _phase(sim)
	Ledger.skill(sim, actor, QU)


static func after_damage(sim, hit: Dictionary) -> bool:
	var actor := int(hit.target)
	if hit.get("b21_jm_seen", false) or not sim._present(actor) or not sim._has_skill(actor, MING):
		return false
	hit.b21_jm_seen = true
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": MING, "step": "jm_peer"})
	return true


static func _reserve(sim, f: Dictionary) -> void:
	f.hero_private = []
	var lion: Array[int] = []
	var sizes := {}
	for seat: int in f.participants:
		var chosen: Array = f.choices[seat]
		sizes[seat] = chosen.size()
		for id: int in chosen:
			if sim._take(seat, id) and not lion.has(seat):
				lion.append(seat)
			f.hero_private.append(id)
	sim._emit("skill_commit_counts", {"actor": f.source, "skill": QU, "counts": sizes})
	f.step = "quhu_compare"
	for seat: int in lion:
		sim._heal(seat, seat, "baiyin")


static func _to_hand(sim, f: Dictionary, source: int, target: int) -> void:
	var cards: Array = f.choices[source]
	for id: int in cards:
		f.hero_private.erase(id)
		if not sim._present(target):
			sim._to_discard(id)
	if sim._present(target):
		sim._gain_hand_many(target, cards)
		sim._emit("skill_given", {"actor": source, "target": target, "skill": QU, "amount": cards.size()})
		CV.after_gain(sim, target, cards.size())


static func _compare(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var a := int(f.participants[1])
	var b := int(f.participants[2])
	# Seat increase is normal action order (counter-clockwise). The list
	# was filtered in that order even if B was the first selected target.
	var a_n: int = f.choices[a].size()
	var b_n: int = f.choices[b].size()
	f.larger = a if a_n >= b_n else b
	f.smaller = b if a_n >= b_n else a
	if f.choices[owner].size() < mini(a_n, b_n):
		sim._frames.pop_back()
		_to_hand(sim, f, owner, int(f.larger))
		_to_hand(sim, f, a, a)
		_to_hand(sim, f, b, b)
	else:
		f.step = "quhu_after_damage"
		if sim._present(int(f.larger)) and sim._present(int(f.smaller)):
			sim._new_frame("damage", {"source": int(f.larger), "target": int(f.smaller),
				"effect": QU, "material": -1, "amount": 1})


static func _quhu_after_damage(sim, f: Dictionary) -> void:
	sim._frames.pop_back()
	_to_hand(sim, f, int(f.source), int(f.larger))
	for seat: int in [int(f.larger), int(f.smaller)]:
		for id: int in f.choices[seat]:
			f.hero_private.erase(id)
			sim._to_discard(id)
			sim._emit("discard", {"actor": seat, "card": sim._cards[id].type,
				"shown": sim._public_card(id), "reason": QU})


static func _settle_jm(sim, f: Dictionary, actor: int, discard: bool) -> void:
	var source := int(f.source)
	var count := 0
	if discard:
		var lion := false
		for id: int in f.selected:
			if Ledger.he(sim, actor).has(id):
				lion = sim._discard_held(actor, id, MING, true) or lion
				count += 1
		if lion:
			sim._heal(actor, actor, "baiyin")
	sim._frames.pop_back()
	if sim._present(source) and count < int(f.required):
		CV.lose_hp(sim, source, 1, MING)


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var opts: Array[Dictionary] = []
	var actor := owner
	var optional := true
	match String(f.step):
		"quhu_first", "quhu_pair":
			opts = Ledger._peers(sim, f, _others(sim, owner))
		"quhu_second":
			var peers := _others(sim, owner)
			peers.erase(int(f.first))
			opts = Ledger._peers(sim, f, peers)
		"quhu_seal":
			actor = int(f.participants[int(f.cursor)])
			optional = false
			var selected: Array = f.choices[actor]
			for id: int in Ledger.he(sim, actor):
				if not selected.has(id):
					opts.append(Ledger.op(sim, f, "select", id))
			if not selected.is_empty():
				var opt := Ledger.op(sim, f, "commit")
				opt.label = "扣置%d张" % selected.size()
				opts.append(opt)
		"quhu_compare":
			_compare(sim, f)
			return
		"quhu_after_damage":
			_quhu_after_damage(sim, f)
			return
		"jm_peer":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, owner))
		"jm_pay":
			if not f.has("required"):
				var p: Dictionary = sim._players[owner]
				f.required = maxi(1, int(p.max_hp) - int(p.hp))
			actor = int(f.target)
			if not sim._present(actor) or Ledger.he(sim, actor).is_empty():
				_settle_jm(sim, f, actor, false)
				return
			for id: int in Ledger.he(sim, actor):
				if not f.selected.has(id):
					opts.append(Ledger.op(sim, f, "select", id))
			if not f.selected.is_empty():
				var opt := Ledger.op(sim, f, "commit")
				opt.label = "弃置%d张" % f.selected.size()
				opts.append(opt)
		_:
			sim._frames.pop_back()
			return
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if sim._choice.is_empty():
		return
	if f.step == "quhu_seal":
		sim._choice.selected_count = f.choices[actor].size()
	elif f.step == "jm_pay":
		sim._choice.selected_count = f.selected.size()
		sim._choice.required = int(f.required)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action in ["pass", TargetDraft.CANCEL]:
		if f.step == "jm_pay":
			_settle_jm(sim, f, actor, false)
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"quhu_pair":
			if op.action == TargetDraft.COMMIT:
				_quhu_begin(sim, f, actor, op.targets)
		"quhu_first":
			f.first = int(op.target)
			f.step = "quhu_second"
		"quhu_second":
			_quhu_begin(sim, f, actor, [int(f.first), int(op.target)])
		"quhu_seal":
			if op.action == "select":
				f.choices[actor].append(int(op.card))
			else:
				if op.action == MaterialEdit.COMMIT:
					f.choices[actor] = op.materials.duplicate()
				f.cursor += 1
				if int(f.cursor) == f.participants.size():
					_reserve(sim, f)
		"jm_peer":
			f.target = int(op.target)
			f.selected = []
			f.step = "jm_pay"
			Ledger.skill(sim, actor, MING)
			sim._draw(int(op.target), 4)
		"jm_pay":
			if op.action == "select":
				f.selected.append(int(op.card))
			else:
				_settle_jm(sim, f, actor, true)
