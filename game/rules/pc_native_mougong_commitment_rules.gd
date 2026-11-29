extends RefCounted
## Native PC 4.6.1.0: 谋朱然 1540/1541 and 谋郭攸之 1633/1634.
## 镇围 only publishes real discards after every participant has committed.

const CV := preload("res://rules/pc_card_variant_rules.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
const FRAME := "pc_native_mougong_commitment"
const ASK := "pc_native_mougong_commitment_choice"
const PLAY := "pc_native_mougong_commitment_play"
const ZW := "mou_zhenwei"
const ZW_EFFECTS := "pc_zhenwei_effects"
const ZW_EFFECT_PREFIX := ZW_EFFECTS + ":"
const ZW_SHOW := "pc_zhenwei_compare"
const ZW_COLORS := {"heart": 0, "diamond": 1, "spade": 2, "club": 3}
const ZW_PRINT_TYPES := {"basic": 0, "trick": 1, "delayed": 1, "weapon": 3, "armor": 4,
	"offensive_mount": 5, "defensive_mount": 6, "treasure": 7}
const HY := "mou_heyuan"
const HY_JOINT := "hy_joint"
const BQ := "mou_bique"
const VIEW_DONE := "bq_view_done"
const ZC := "mou_zhongchun"


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _frame(sim, actor: int, target: int, skill: String, stage: String, fields := {}) -> void:
	var data := {"source": actor, "target": target, "effect": skill, "step": stage}
	data.merge(fields, true)
	sim._new_frame(FRAME, data)


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	for key: String in [ZW, BQ]:
		if sim._has_skill(actor, key) and int(sim._hero_turn.used.get(key, -1)) != _phase(sim):
			for peer: int in Ledger.seats(sim, actor, false):
				if key == BQ and sim._native_082_skill_cast_rules() and sim._players[peer].hand.is_empty():
					continue
				opts.append(sim._opt(PLAY, -1, peer, key, key))


static func start(sim, actor: int, target: int, key: String) -> void:
	sim._hero_turn.used[key] = _phase(sim)
	sim._emit("skill", {"actor": actor, "target": target, "skill": key})
	if key == ZW:
		var participants: Array[int] = [actor, target]
		for seat: int in sim._players[actor].get("b35_helpers", []):
			if seat != actor and seat != target and sim._present(seat):
				participants.append(seat)
		_frame(sim, actor, target, ZW, "zw_seal", {
			"participants": participants, "index": 0, "sealed": {}, "picked": [], "effects": [],
		})
	else:
		var faces: Array[Dictionary] = []
		var known := {}
		var modern: bool = sim._native_082_skill_cast_rules()
		for id: int in sim._players[target].hand:
			# FLAG1 instantiates ordinary physical card faces, without showChangeCard.
			var face: Dictionary = sim._public_card(id) if modern else Wu.face(sim, target, id)
			faces.append(face)
			known[String(face.type)] = true
		_frame(sim, actor, target, BQ, "bq_view" if modern else "bq_give",
			{"known": known, "faces": faces, "picked": []})


## Narrow private view; call only on a copy of the signed-in decision.
static func project_bique(f: Dictionary, d: Dictionary) -> void:
	if d.get("kind") != ASK or d.get("effect") != BQ or int(f.get("source", -1)) != int(d.get("actor", -2)):
		return
	match String(f.step):
		"bq_view":
			d.pc_bique_view = true
			d.private_read_owner = int(f.target)
			d.private_read = f.faces.duplicate(true)
		"bq_give", "bq_trim":
			d.pc_bique_material = "give" if f.step == "bq_give" else "trim"
		"bq_adjust":
			d.pc_bique_adjust = true


static func zhenwei_targets(d: Dictionary) -> Dictionary:
	if d.get("kind") != "play":
		return {}
	var seats: Array[int] = []
	for row: Dictionary in d.options:
		if row.action == PLAY and row.skill == ZW:
			seats.append(int(row.target))
	if seats.is_empty():
		return {}
	return {"seats": seats, "min": 1, "max": 1, "can_cancel": true,
		"hint": "你可以发动【镇围】，与一名其他角色同时弃置牌"}


static func zhenwei_target_receipt(d: Dictionary, wire: String) -> Dictionary:
	var opt := TargetDraft.checked_choice(zhenwei_targets(d), wire)
	if opt.is_empty() or opt.get("targets", []).size() != 1:
		return {}
	for row: Dictionary in d.options:
		if row.action == PLAY and row.skill == ZW and int(row.target) == int(opt.targets[0]):
			return row
	return {}


static func zhenwei_effect_id(picks: Array[int]) -> String:
	return ZW_EFFECT_PREFIX + ",".join(picks)


static func _zhenwei_effects(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if (d.get("kind") != ASK or d.get("effect") != ZW or d.get("stage") != "zw_effects"
			or f.get("effect") != ZW or f.get("step") != "zw_effects" or d.get("actor", -1) != f.source
			or int(f.get("max_effects", 0)) < 1):
		return {}
	var rows: Array[Dictionary] = []
	if sim._present(int(f.target)):
		rows.append({"key": 1, "label": "对对方造成伤害"})
	rows.append({"key": 2, "label": "摸3张牌"})
	return {"effects": rows, "min": 1, "max": mini(int(f.max_effects), rows.size())}


static func zhenwei_effect_receipt(sim, f: Dictionary, d: Dictionary, wire: String) -> Dictionary:
	var plan := _zhenwei_effects(sim, f, d)
	if plan.is_empty() or not wire.begins_with(ZW_EFFECT_PREFIX) or wire.length() > ZW_EFFECT_PREFIX.length() + 3:
		return {}
	var keys := wire.trim_prefix(ZW_EFFECT_PREFIX).split(",")
	if keys.size() < int(plan.min) or keys.size() > int(plan.max):
		return {}
	var picked: Array[int] = []
	var effects: Array[String] = []
	for key: String in keys:
		if key not in ["1", "2"] or int(key) in picked or not plan.effects.any(func(row: Dictionary) -> bool:
				return int(row.key) == int(key)):
			return {}
		picked.append(int(key))
		effects.append("damage" if key == "1" else "draw")
	var op := Ledger.op(sim, f, ZW_EFFECTS)
	op.id = zhenwei_effect_id(picked)
	op.effects = effects
	return op


static func zhenwei_discard_edit(f: Dictionary, d: Dictionary) -> Dictionary:
	if (d.get("kind") != ASK or d.get("effect") != ZW or d.get("stage") != "zw_seal"
			or f.get("effect") != ZW or f.get("step") != "zw_seal"
			or int(d.get("actor", -1)) != int(f.participants[int(f.index)])):
		return {}
	var ids := MaterialEdit.cards(d, "select")
	return MaterialEdit.make(ids, 1, ids.size())


static func project_zhenwei(sim, f: Dictionary, d: Dictionary) -> void:
	if d.get("kind") != ASK or d.get("effect") != ZW or f.get("effect") != ZW:
		return
	if d.get("stage") == "zw_seal":
		d.pc_zhenwei_seal = true
		d.pc_reply_clock = true
		var actor := int(d.actor)
		var name := String(sim._hero_profile(String(sim._players[int(f.source)].hero)).get("name", "谋朱然"))
		if actor == int(f.source):
			d.hint = "请选择弃置的牌，若花色或数量大于等于对方可执行额外效果"
		elif actor == int(f.target):
			d.hint = "请选择弃置的牌，若花色或数量更多可避免被执行额外效果"
		else:
			d.hint = "你可以协助%s弃置牌，总花色或数量大于等于对方可执行额外效果" % name
	elif d.get("stage") == "zw_effects":
		var plan := _zhenwei_effects(sim, f, d)
		if not plan.is_empty():
			d.pc_zhenwei_effects = plan
			d.pc_reply_clock = true
			d.hint = "你可以依次执行以上至多%d项" % int(plan.max)


static func project_zhenwei_show(sim, seat: int, view: Dictionary) -> void:
	if not sim._frames.is_empty():
		var f: Dictionary = sim._frames.back()
		if f.get("kind") == FRAME and f.get("effect") == ZW and f.get("step") == "zw_seal" and seat in f.sealed:
			# Selection identities, sizes and remaining participants are never projected.
			view.pc_zhenwei_wait = true
	view.events = view.events.filter(func(e: Dictionary) -> bool:
		if e.kind != ZW_SHOW:
			return true
		# Original FLAG3 plays for anyone actually sent it. The standalone
		# room provides this extra view to the caster only. Public discard
		# records for all seats are unchanged.
		if int(e.actor) == seat and int(e.revision) == int(view.revision):
			view.pc_zhenwei_show = {"frame": int(e.frame), "source": int(e.actor),
				"target": int(e.target), "rows": e.rows}
		return false)


static func material_edit(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("effect") != BQ or d.get("kind") != ASK or d.get("effect") != BQ \
			or int(f.get("source", -1)) != int(d.get("actor", -2)):
		return {}
	if not f.has("legal_materials") or f.step not in ["bq_give", "bq_trim"]:
		return {}
	var legal: Array[int] = f.legal_materials
	if f.step == "bq_give":
		# The default offline allocation remains unlimited as before. The
		# native server can send a positive role-data cap; none is synthesized.
		var spec := MaterialEdit.make(legal, 0, legal.size())
		spec.allow_empty = true
		return spec
	var cut := MaterialEdit.make(legal, int(f.cost), int(f.cost))
	if not cut.is_empty():
		cut.can_cancel = false
	return cut


static func _bique_material_receipt(sim, f: Dictionary, picked: Array[int]) -> Dictionary:
	var opt: Dictionary = Ledger.op(sim, f, MaterialEdit.COMMIT)
	opt.id = MaterialEdit.option_id(picked, -1)
	return opt


static func note_discard(sim, seat: int, id: int) -> void:
	# Ordinary resolution into the discard pile isn't a discard by a player.
	if not sim._discard.has(id):
		return
	var turns: Dictionary = sim._hero_turn.get("b35_discards", {})
	var ids: Array = turns.get(seat, [])
	if id not in ids:
		ids.append(id)
	turns[seat] = ids
	sim._hero_turn.b35_discards = turns


static func _helpers(sim, actor: int) -> Array[int]:
	var used: Array = sim._players[actor].get("b35_helpers", [])
	return Ledger.seats(sim, actor).filter(func(seat: int) -> bool: return seat not in used and sim._can_recover(seat))


static func _help_spec(sim, owner: int, cost: int) -> Dictionary:
	var peers := _helpers(sim, owner)
	if peers.is_empty() or cost < 0:
		return {}
	# HeYuan L144–163 accepts the owner's hand/equipment, never judgment.
	# The zero-cost path still requires a target, but must expose no card picks.
	var legal: Array[int] = []
	if cost > 0:
		for id: int in Ledger.he(sim, owner):
			if sim._native_sp_discard_allowed(owner, id) and AE.payable(sim, owner, id):
				legal.append(id)
	var spec := MaterialEdit.make(legal, cost, cost, peers)
	if not spec.is_empty():
		spec.allow_empty = cost == 0
		spec.can_cancel = true
	return spec


static func heyuan_edit(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if d.get("kind") != ASK or d.get("effect") != HY or d.get("stage") != HY_JOINT \
			or f.get("effect") != HY or f.get("step") != HY_JOINT or int(d.get("actor", -1)) != int(f.source):
		return {}
	return _help_spec(sim, int(f.source), int(f.cost))


static func heyuan_hint(cost: int) -> String:
	return "可以发动【合援】，弃%d张牌，令1名满足条件的角色执行记录效果" % cost if cost > 0 \
		else "你可以发动【合援】，令1名满足条件的角色执行记录效果"


static func at_end(sim, active: int) -> bool:
	if not sim._present(active):
		return false
	var player: Dictionary = sim._players[active]
	if (sim._has_skill(active, HY) and not sim._hero_turn.get("b35_hy_seen", false)
			and not String(player.get("b35_zw_last", "")).is_empty()):
		sim._hero_turn.b35_hy_seen = true
		var cost := int(player.get("b35_zw_paid", 0))
		if sim._native_099_skill_cast_rules():
			if not _help_spec(sim, active, cost).is_empty():
				_frame(sim, active, -1, HY, HY_JOINT, {"cost": cost, "picked": [], "last": player.b35_zw_last})
				return true
		elif Ledger.he(sim, active).size() >= cost and not _helpers(sim, active).is_empty():
			_frame(sim, active, -1, HY, "hy_peer", {"cost": cost, "picked": [], "last": player.b35_zw_last})
			return true
	var discards: Dictionary = sim._hero_turn.get("b35_discards", {})
	var pool: Array = discards.get(active, []).filter(func(id: int) -> bool: return sim._discard.has(id))
	if pool.is_empty():
		return false
	var seen: Array = sim._hero_turn.get("b35_zc_seen", [])
	for owner: int in Ledger.seats(sim, active):
		if owner not in seen and sim._has_skill(owner, ZC):
			seen.append(owner)
			sim._hero_turn.b35_zc_seen = seen
			_frame(sim, owner, active, ZC, "zc_give", {"pool": pool})
			return true
	return false


static func _choice_cards(sim, f: Dictionary, cards: Array) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in cards:
		if id not in f.picked:
			opts.append(Ledger.op(sim, f, "select", id))
	if not f.picked.is_empty():
		var undo: Dictionary = Ledger.op(sim, f, "undo")
		undo.label = "撤销上次选牌"
		opts.append(undo)
	return opts


static func _pay(sim, ids_by_seat: Dictionary, skill: String, shown := {}) -> Dictionary:
	var paid := {}
	var heals: Array[int] = []
	sim._native_move_begin()
	for seat: int in ids_by_seat:
		var suits: Array[String] = []
		var faces: Array[Dictionary] = []
		for id: int in ids_by_seat[seat]:
			if id not in Ledger.he(sim, seat):
				continue
			var suit: String = Wu.suit(sim, seat, id)
			if sim._discard_held(seat, id, skill, true) and seat not in heals:
				heals.append(seat)
			if id not in Ledger.he(sim, seat):
				suits.append(suit)
				if skill == ZW and sim._native_095_skill_cast_rules():
					# A committed discard already published its real printed ID.
					faces.append(sim._public_card(id))
		paid[seat] = suits
		if skill == ZW and sim._native_095_skill_cast_rules():
			shown[seat] = faces
	sim._native_move_end()
	for seat: int in heals:
		if sim._present(seat):
			sim._heal(seat, seat, "baiyin")
	return paid


static func _seal(sim, f: Dictionary, seat: int, picked: Array) -> void:
	f.sealed[seat] = picked.duplicate()
	f.picked = []
	f.index = int(f.index) + 1
	if int(f.index) < f.participants.size():
		return
	var owner := int(f.source)
	var target := int(f.target)
	var shown := {}
	var paid := _pay(sim, f.sealed, ZW, shown)
	var friendly: Array[String] = []
	for other: int in f.participants:
		if other != target:
			friendly.append_array(paid[other])
	var opposing: Array = paid[target]
	var left := {}
	var right := {}
	for suit: String in friendly:
		left[suit] = true
	for suit: String in opposing:
		right[suit] = true
	var p: Dictionary = sim._players[owner]
	p.b35_zw_paid = paid[owner].size()
	p.erase("b35_zw_last")
	f.max_effects = int(friendly.size() >= opposing.size()) + int(left.size() >= right.size())
	f.step = "zw_effects"
	if sim._native_095_skill_cast_rules():
		var friends: Array[Dictionary] = []
		for other: int in f.participants:
			if other != target:
				friends.append_array(shown[other])
		var foes: Array = shown[target]
		_sort_zhenwei_faces(friends)
		_sort_zhenwei_faces(foes)
		var rows: Array[Dictionary] = []
		for side_seat: int in [target, owner]:
			var profile: Dictionary = sim._hero_profile(String(sim._players[side_seat].hero))
			rows.append({"seat": side_seat, "label": String(profile.get("name", "")),
				"cards": foes if side_seat == target else friends})
		sim._emit(ZW_SHOW, {"actor": owner, "target": target, "revision": sim._revision, "rows": rows})


static func _sort_zhenwei_faces(faces: Array) -> void:
	# ZhenWei1540 L114–126 / Cards.lua compares printed Color, TypeID,
	# then physical print id. Only fixture decks can lack the latter.
	faces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var left := int(ZW_COLORS.get(a.suit, 4))
		var right := int(ZW_COLORS.get(b.suit, 4))
		if left != right:
			return left < right
		left = int(ZW_PRINT_TYPES.get(Ledger.C.definition(String(a.type)).get("kind", ""), 8))
		right = int(ZW_PRINT_TYPES.get(Ledger.C.definition(String(b.type)).get("kind", ""), 8))
		if left != right:
			return left < right
		return int(a.get("native_card_id", a.id)) < int(b.get("native_card_id", b.id)))


static func _branch(sim, owner: int, target: int, key: String, effect: String) -> void:
	if not sim._present(target):
		return
	if effect == "draw":
		sim._draw(target, 3)
	elif effect == "damage":
		sim._new_frame("damage", {"source": owner, "target": target, "material": -1, "effect": key, "amount": 1})


static func _help(sim, f: Dictionary, owner: int) -> void:
	var peer := int(f.target)
	var partners: Array = sim._players[owner].get("b35_helpers", [])
	sim._frames.pop_back()
	Ledger.skill(sim, owner, HY)
	var paid := _pay(sim, {owner: f.picked}, HY)
	if paid[owner].size() != int(f.cost):
		return
	partners.append(peer)
	sim._players[owner].b35_helpers = partners
	sim._emit("skill_mark", {"actor": owner, "target": peer, "skill": HY, "mark": "合援", "amount": 1})
	_branch(sim, owner, peer, HY, String(f.last))


static func _bique_give(sim, f: Dictionary, owner: int, peer: int) -> void:
	var names := {}
	var picked: Array = f.picked
	sim._native_move_begin()
	for id: int in picked:
		names[String(sim._cards[id].type)] = true
		sim._take(owner, id, false)
	sim._gain_hand_many(peer, picked, BQ)
	sim._native_move_end()
	if not picked.is_empty():
		sim._emit("skill_given", {"actor": owner, "target": peer, "skill": BQ, "amount": picked.size()})
		CV.after_gain(sim, peer, picked.size())
	f.picked = []
	f.erase("faces")
	f.erase("legal_materials")
	f.count = names.size()
	f.step = "bq_adjust"


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	var chooser := owner
	var optional := true
	var opts: Array[Dictionary] = []
	if not sim._present(owner) or (f.effect == ZC and not sim._present(target)):
		sim._frames.pop_back()
		return
	var native_bique: bool = f.effect == BQ and sim._native_082_skill_cast_rules()
	match String(f.step):
		"zw_seal":
			chooser = int(f.participants[int(f.index)])
			if not sim._present(chooser):
				_seal(sim, f, chooser, [])
				return
			if sim._native_095_skill_cast_rules():
				for id: int in Ledger.he(sim, chooser):
					if sim._native_sp_discard_allowed(chooser, id):
						opts.append(Ledger.op(sim, f, "select", id))
			else:
				opts = _choice_cards(sim, f, Ledger.he(sim, chooser))
				opts.append(Ledger.op(sim, f, "commit"))
		"zw_effects":
			if int(f.max_effects) == 0:
				sim._frames.pop_back()
				return
			if not sim._native_095_skill_cast_rules() and f.effects.size() < int(f.max_effects):
				if "damage" not in f.effects and sim._present(target):
					var damage: Dictionary = Ledger.op(sim, f, "zw_damage", -1, target)
					damage.label = "对其造成1点伤害"
					opts.append(damage)
				if "draw" not in f.effects:
					var draw: Dictionary = Ledger.op(sim, f, "zw_draw")
					draw.label = "摸三张牌"
					opts.append(draw)
			if not sim._native_095_skill_cast_rules() and not f.effects.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"zw_resolve":
			if f.effects.is_empty():
				sim._frames.pop_back()
				return
			var effect := String(f.effects.pop_front())
			var recipient := target if effect == "damage" else owner
			if sim._present(recipient):
				sim._players[owner].b35_zw_last = effect
				_branch(sim, owner, recipient, ZW, effect)
			return
		"hy_peer":
			opts = Ledger._peers(sim, f, _helpers(sim, owner))
		HY_JOINT:
			# Only decline is a stored option. Hovering or confirming a portrait
			# alone cannot pay; submit rebuilds the exact target+ID receipt.
			optional = not _help_spec(sim, owner, int(f.cost)).is_empty()
		"hy_pay":
			if f.picked.size() < int(f.cost):
				opts = _choice_cards(sim, f, Ledger.he(sim, owner))
			else:
				opts.append(Ledger.op(sim, f, "commit"))
		"bq_view":
			# Offline authority advances this private notice independently of any card click.
			optional = false
			opts.append(Ledger.op(sim, f, VIEW_DONE))
		"bq_give":
			var eligible: Array[int] = []
			eligible.assign(sim._players[owner].hand.filter(func(id: int) -> bool:
				return not f.known.has(String(sim._cards[id].type))))
			if native_bique:
				f.legal_materials = eligible
				# Valid empty resolution also allows a predictable AI/timeout fall-back.
				var none: Array[int] = []
				opts.append(_bique_material_receipt(sim, f, none))
			else:
				opts = _choice_cards(sim, f, eligible)
				opts.append(Ledger.op(sim, f, "commit"))
		"bq_adjust":
			if sim._players[owner].hand.size() == int(f.count):
				sim._frames.pop_back()
				return
			var adjust: Dictionary = Ledger.op(sim, f, "adjust")
			adjust.label = "调整手牌至%d张" % int(f.count)
			opts.append(adjust)
		"bq_trim":
			if native_bique:
				optional = false
				var eligible: Array[int] = []
				eligible.assign(sim._players[owner].hand)
				f.legal_materials = eligible
				opts.append(_bique_material_receipt(sim, f, eligible.slice(0, int(f.cost))))
			elif f.picked.size() < int(f.cost):
				opts = _choice_cards(sim, f, sim._players[owner].hand)
			else:
				opts.append(Ledger.op(sim, f, "commit"))
		"zc_give":
			for id: int in f.pool:
				if sim._discard.has(id):
					opts.append(Ledger.op(sim, f, "zc_take", id, target))
		"zc_use":
			chooser = target
			if int(f.card) in sim._players[target].hand:
				opts = sim._play_options(target, -1, "", int(f.card))
			if opts.is_empty():
				sim._frames.pop_back()
				return
	Ledger.ask(sim, f, chooser, opts, optional, ASK)
	if sim._choice.is_empty():
		return
	if f.has("picked"):
		sim._choice.selected_count = f.picked.size()
	if f.step == "zw_effects":
		sim._choice.selected_count = f.effects.size()
		sim._choice.amount = f.max_effects
	if f.has("cost"):
		sim._choice.amount = f.cost
	elif f.step == "bq_adjust":
		sim._choice.amount = f.count
	if f.effect == HY:
		sim._choice.last_effect = f.last
	if native_bique:
		match String(f.step):
			"bq_give":
				var peer_name := String(sim._hero_profile(String(sim._players[target].hero)).get("name", "目标角色"))
				sim._choice.hint = "你可交给%s任意张其未拥有牌名的手牌并调整手牌" % peer_name
			"bq_adjust":
				sim._choice.hint = "你是否将手牌数调整至%d张" % int(f.count)
			"bq_trim":
				sim._choice.hint = "请弃置%d张手牌" % int(f.cost)
	elif f.step == "bq_give":
		sim._choice.materials = f.faces.duplicate(true)
	elif f.step == "zc_give":
		sim._choice.materials = f.pool.filter(func(id: int) -> bool: return sim._discard.has(id)).map(
			func(id: int) -> Dictionary: return sim._public_card(id))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var action := String(op.action)
	var target := int(f.target)
	if action == "pass":
		if f.step == "zw_seal":
			_seal(sim, f, actor, [])
		else:
			sim._frames.pop_back()
		return
	if action == "select":
		f.picked.append(int(op.card))
		return
	if action == "undo":
		f.picked.pop_back()
		return
	match String(f.step):
		"zw_seal":
			if action == MaterialEdit.COMMIT:
				f.picked = op.materials
			_seal(sim, f, actor, f.picked)
		"zw_effects":
			if action == ZW_EFFECTS:
				f.effects = op.effects
				f.step = "zw_resolve"
			elif action == "commit":
				f.step = "zw_resolve"
			else:
				f.effects.append(action.trim_prefix("zw_"))
		"hy_peer":
			f.target = int(op.target)
			if int(f.cost) == 0:
				_help(sim, f, actor)
			else:
				f.step = "hy_pay"
		HY_JOINT:
			if action == MaterialEdit.COMMIT:
				f.target = int(op.target)
				f.picked = op.materials
				_help(sim, f, actor)
		"hy_pay":
			_help(sim, f, actor)
		"bq_view":
			if action == VIEW_DONE:
				f.erase("faces")
				f.step = "bq_give"
		"bq_give":
			if action == MaterialEdit.COMMIT:
				f.picked = op.materials
			_bique_give(sim, f, actor, target)
		"bq_adjust":
			var delta := int(f.count) - int(sim._players[actor].hand.size())
			if delta >= 0:
				sim._frames.pop_back()
				sim._draw(actor, delta)
			else:
				f.cost = -delta
				f.step = "bq_trim"
		"bq_trim":
			if action == MaterialEdit.COMMIT:
				f.picked = op.materials
			sim._frames.pop_back()
			_pay(sim, {actor: f.picked}, BQ)
		"zc_give":
			var id := int(op.card)
			f.card = id
			f.step = "zc_use"
			Ledger.skill(sim, actor, ZC)
			sim._discard.erase(id)
			sim._gain_hand(target, id, ZC)
			sim._emit("skill_given", {"actor": actor, "target": target, "skill": ZC, "shown": sim._public_card(id), "amount": 1})
			CV.after_gain(sim, target, 1)
		"zc_use":
			sim._frames.pop_back()
			sim._play_card(actor, int(op.target), int(op.card), String(op.effective), String(op.skill),
				int(op.get("collateral_victim", -1)), false, op.get("targets", []))
