extends RefCounted
## Native PC bingshi/FuJi.lua and DaoZhuan.lua (1374/1375).
## The discard payment is not material for the virtual use. Gift cards are
## original physical IDs; choosing a rival hand back never projects its face.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Pindian := preload("res://rules/pc_native_pindian.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Restrict := preload("res://rules/pc_native_restriction_rules.gd")
const FRAME := "pc_native_shi_yuji"
const ASK := "pc_native_shi_yuji_choice"
const GIFT := "pc_native_fuji_start"
const DAO := "pc_native_daozhuan"
const DAO_COMMIT := "pc_daozhuan_commit"
const DAO_PREFIX := DAO_COMMIT + ":"
const FUJI := "shi_fuji"
const DAOSKILL := "shi_daozhuan"
const DAO_NATURES := {"": "n", "fire": "f", "thunder": "t"}
const DAO_FORMS := ["sha", "shan", "tao", "jiu"]


static func _start(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func start_gift(sim, actor: int) -> void:
	_start(sim, actor, FUJI, "fu_pick", {"held": [], "gifts": [],
		"peers": Ledger.seats(sim, actor, false)})


static func begin_turn(sim, actor: int) -> void:
	sim._players[actor].erase("b5_fu_self")


static func project(sim, p: Dictionary, state: Dictionary, own: bool) -> void:
	if p.has("b5_fu_self"):
		state.fuji_next = p.b5_fu_self.duplicate()
	if p.get("b5_dao_turn", -1) == sim._turn or p.get("b5_dao_off", -1) == sim._round or p.has("b5_dao_names"):
		var remaining: Array[String] = []
		for name: String in DAO_FORMS:
			if p.get("b5_dao_names", {}).get(name, -1) != sim._round:
				remaining.append(name)
		state.daozhuan = {"turn_spent": p.get("b5_dao_turn", -1) == sim._turn,
			"round_locked": p.get("b5_dao_off", -1) == sim._round, "unused_names": remaining}
		# DaoZhuan.getDataInfos: actual ownership (including a copy) is
		# separate from temporary invalidity and the once-per-turn gate.
		var seat := int(p.id)
		if sim._present(seat) and sim._has_skill(seat, DAOSKILL, true):
			if state.daozhuan.round_locked or not sim._has_skill(seat, DAOSKILL):
				state.pc_dao_status = {"mode": "invalid"}
			elif state.daozhuan.turn_spent:
				state.pc_dao_status = {"mode": "unavailable"}
			else:
				state.pc_dao_status = {"mode": "remaining", "names": remaining.duplicate()}
	if own:
		_project_fuji_cards(sim, p, state)


static func _project_fuji_cards(sim, p: Dictionary, state: Dictionary) -> void:
	var tags: Dictionary = sim._v5_state.get("b5_fu_cards", {})
	if tags.is_empty():
		return
	var marked: Array[int] = []
	var by_source: Dictionary = {}
	for id: int in p.hand:
		if not tags.has(id):
			continue
		marked.append(id)
		var source := int(tags[id])
		if not by_source.has(source):
			by_source[source] = []
		by_source[source].append(id)
	if marked.is_empty():
		return
	state.fuji_cards = marked
	# The retail client can display any holder/source list delivered to it,
	# but its server-side disclosure is not available offline. Use the same
	# verified private boundary as the live hand strip; no public ID or count.
	if not sim._present(int(p.id)):
		return
	var sources := by_source.keys()
	sources.sort()
	var counts: Array[Dictionary] = []
	var library: Array[Dictionary] = []
	for source: int in sources:
		var cards: Array = by_source[source]
		counts.append({"source": source, "count": cards.size()})
		library.append({"source": source, "faces": cards.map(sim._public_card)})
	state.pc_fuji_counts = counts
	state.pc_fuji_library = library


static func _give(sim, f: Dictionary, actor: int) -> void:
	var tags: Dictionary = sim._v5_state.get("b5_fu_cards", {})
	sim._v5_state.b5_fu_cards = tags
	var lost_lion := false
	for i: int in f.held.size():
		var id := int(f.held[i])
		var peer := int(f.gifts[i])
		lost_lion = sim._take(actor, id, true) or lost_lion
		tags[id] = actor
		sim._gain_hand(peer, id)
		sim._emit("skill_give", {"actor": actor, "target": peer, "skill": FUJI, "amount": 1, "shown": sim._public_card(id)})
	if lost_lion:
		sim._heal(actor, actor, "baiyin")
	if Ledger.seats(sim, actor).all(func(peer: int) -> bool: return sim._players[actor].hand.size() <= sim._players[peer].hand.size()):
		sim._players[actor].b5_fu_self = ["sha", "shan"]
		sim._draw(actor, 1)


static func on_discard(sim, id: int) -> void:
	sim._v5_state.get("b5_fu_cards", {}).erase(id)


static func use_payload(sim, actor: int, effect: String, id: int, suit: String) -> Dictionary:
	var p: Dictionary = sim._players[actor]
	var gift := -1
	if id >= 0 and sim._cards[id].type == effect:
		gift = int(sim._v5_state.get("b5_fu_cards", {}).get(id, -1))
		sim._v5_state.get("b5_fu_cards", {}).erase(id)
	var self_buff: Array = p.get("b5_fu_self", [])
	var from_self := self_buff.has(effect)
	if from_self:
		self_buff.erase(effect)
	if not from_self and (gift < 0 or gift == actor):
		return {}
	return {"boost": effect == "sha", "draw_shan": effect == "shan",
		"reward_suit": suit if gift >= 0 and gift != actor else "", "owner": gift if gift >= 0 else actor, "used_id": id}


static func award_same_suit(sim, actor: int, payload: Dictionary) -> void:
	var suit := String(payload.get("reward_suit", ""))
	if suit.is_empty():
		return
	var exclude := int(payload.used_id)
	var pool: Array[int] = []
	for zone: Array in [sim._deck, sim._discard]:
		for id: int in zone:
			if id != exclude and sim._cards[id].suit == suit:
				pool.append(id)
	if pool.is_empty():
		return
	var chosen := int(pool[sim._rng.pick(pool.size())])
	if sim._deck.has(chosen):
		sim._deck.erase(chosen)
	else:
		sim._discard.erase(chosen)
	sim._gain_hand(actor, chosen)
	sim._emit("skill_gain", {"actor": actor, "source": int(payload.owner), "skill": FUJI, "amount": 1})


static func after_answer(sim, actor: int, payload: Dictionary) -> void:
	award_same_suit(sim, actor, payload)
	if payload.get("draw_shan", false) and sim._present(actor):
		sim._draw(actor, 1)


static func card_started(sim, f: Dictionary) -> void:
	if f.get("delay_resolution", false):
		return
	var actor := int(f.source)
	var effect := String(f.effect)
	if actor < 0 or (not sim._players[actor].has("b5_fu_self") and sim._v5_state.get("b5_fu_cards", {}).is_empty()):
		return
	var ids: Array = f.get("materials", [int(f.get("material", -1))])
	var id := int(ids[0]) if ids.size() == 1 else -1
	var suit := Wu.suit(sim, actor, id) if id >= 0 else ""
	var payload := use_payload(sim, actor, effect, id, suit)
	if payload.get("boost", false):
		f.base_damage = int(f.get("base_damage", 1)) + 1
	award_same_suit(sim, actor, payload)


static func _eligible(sim, actor: int, effect: String) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, DAOSKILL):
		return false
	var p: Dictionary = sim._players[actor]
	return p.get("b5_dao_turn", -1) != sim._turn and p.get("b5_dao_off", -1) != sim._round \
			and p.get("b5_dao_names", {}).get(effect, -1) != sim._round


static func _sha_target(sim, actor: int, target: int, payer: int, id: int) -> bool:
	if not sim._native_target_allowed(actor, target, "sha") or Pindian.sha_blocked(sim, actor) or Wu.no_sha(sim, actor):
		return false
	var p: Dictionary = sim._players[actor]
	var weapon: String = "" if payer == actor and int(p.weapon) == id else sim._equipment(actor, "weapon")
	var spend_mount := payer == actor and id >= 0 and int(p.offensive_mount) == id
	var remove_defense := payer == target and id >= 0 and int(sim._players[target].defensive_mount) == id
	var cover_defense: bool = remove_defense and sim._distance(actor, target, spend_mount) - 1 <= sim._attack_reach(actor,weapon,spend_mount,[id] if payer==actor else [])
	return sim._sha_in_range(actor, target, weapon, spend_mount, false,
		cover_defense or sim._native_sha_range_exempt(actor,-1,DAOSKILL),0,[id] if payer==actor else [])


static func costs(sim, actor: int, effect: String, target: int, why: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for payer: int in ([actor] if actor == sim._active else [actor, sim._active]):
		if not sim._present(payer):
			continue
		var include_hidden := false
		for id: int in Ledger.he(sim, payer):
			var hand: bool = sim._players[payer].hand.has(id)
			if effect == "sha":
				if why != "blade_retry" and not _sha_target(sim, actor, target, payer, id):
					continue
				if why == "play" and not sim._native_free_sha(actor, target,
						"" if payer == actor and int(sim._players[actor].weapon) == id else sim._equipment(actor, "weapon")):
					continue
			if hand and payer != actor:
				if include_hidden:
					continue
				include_hidden = true
			var op: Dictionary = sim._opt("dao_pay", -1 if hand and payer != actor else id, payer, effect, DAOSKILL)
			opts.append(op)
	return opts


static func append_request(sim, opts: Array[Dictionary], actor: int, effect: String, target: int, why: String) -> void:
	if not _eligible(sim, actor, effect) or not sim._native_target_allowed(actor, target, effect):
		return
	if costs(sim, actor, effect, target, why).is_empty():
		return
	var forms: Array[String] = [""]
	if effect == "sha" and sim._pc_elemental_sha:
		forms.append_array(["fire", "thunder"])
	for nature: String in forms:
		var op: Dictionary = sim._opt(DAO, -1, target, effect, DAOSKILL)
		if not nature.is_empty():
			op.nature = nature
			op.id += ":" + nature
		opts.append(op)


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, FUJI) and not Turn.play_once_used(sim, FUJI, true) and not Ledger.he(sim, actor).is_empty() \
			and not Ledger.seats(sim, actor, false).is_empty():
		opts.append(sim._opt(GIFT, -1, -1, FUJI, FUJI))
	if sim._native_no_more_uses(actor) or not sim._has_skill(actor, DAOSKILL):
		return
	if sim._can_recover(actor):
		append_request(sim, opts, actor, "tao", actor, "play")
	if sim._pc_wine and (not sim._wine_used or sim._native_shi_free_count(actor)):
		append_request(sim, opts, actor, "jiu", actor, "play")
	for target: int in Ledger.seats(sim, actor, false):
		append_request(sim, opts, actor, "sha", target, "play")


static func _dao_token(cost: Dictionary) -> String:
	return "h" if int(cost.card) < 0 else "c%d" % int(cost.card)


static func dao_wire(payer: int, token: String, form: String, nature: String, target: int) -> String:
	return "%s%d:%s:%s:%s:%d" % [DAO_PREFIX, payer, token, form, DAO_NATURES.get(nature, ""), target]


static func _dao_sources(sim, actor: int, pay: Dictionary) -> Dictionary:
	var payer := int(pay.target)
	var id := int(pay.card)
	var token := _dao_token(pay)
	var row := {"key": "%d:%s" % [payer, token], "payer": payer, "token": token, "offers": []}
	if id < 0:
		if payer == actor or payer != sim._active:
			return {}
		row.zone = "hidden"
		return row
	if payer == actor and id in sim._players[actor].hand:
		row.zone = "hand"
	else:
		for slot: String in sim._equip_slots():
			if int(sim._players[payer][slot]) == id:
				row.zone = "equip"
				row.slot = slot
				break
		if not row.has("slot"):
			return {} # never publish an opponent's hand face
	row.card = id
	row.face = sim._public_card(id)
	return row


static func project_dao(sim, d: Dictionary) -> void:
	if not d.options.any(func(op: Dictionary) -> bool: return op.action == DAO):
		return
	var actor := int(d.actor)
	var action_kind := String(d.kind)
	var rows := {}
	var own_ids: Array[int] = []
	var hidden_count := 0
	var offered: Array[Dictionary] = []
	var price_cache := {}
	for form_op: Dictionary in d.options:
		if form_op.action != DAO:
			offered.append(form_op)
			continue
		var form := String(form_op.effective)
		var aim := int(form_op.target)
		var nature := String(form_op.get("nature", ""))
		var availability := "%s:%d" % [form, aim]
		if not price_cache.has(availability):
			price_cache[availability] = costs(sim, actor, form, aim, action_kind)
		var first := ""
		for cost: Dictionary in price_cache[availability]:
			var key := "%d:%s" % [int(cost.target), _dao_token(cost)]
			if not rows.has(key):
				var source := _dao_sources(sim, actor, cost)
				if source.is_empty():
					continue
				rows[key] = source
				if source.payer == actor:
					own_ids.append(int(source.card))
				if source.zone == "hidden":
					hidden_count = sim._players[sim._active].hand.size()
			var wire := dao_wire(int(cost.target), _dao_token(cost), form, nature, aim)
			rows[key].offers.append({"form": form, "nature": nature, "target": aim, "id": wire})
			if first.is_empty():
				first = wire
		if not first.is_empty():
			# Same action used by the bot scorer, but its ID is now an actual
			# complete receipt. Human UI consumes the relation, not these rows.
			var fallback := form_op.duplicate()
			fallback.id = first
			offered.append(fallback)
	d.options = offered
	if rows.is_empty():
		return
	d.pc_daozhuan = {"actor": actor, "turn_seat": sim._active, "kind": action_kind, "amount": 1,
		"hidden_count": hidden_count, "own_ids": own_ids, "sources": rows.values()}
	if action_kind != "play":
		d.pc_reply_clock = true


static func input_dao(sim, d: Dictionary, actor: int, wire: String) -> Dictionary:
	if not wire.begins_with(DAO_PREFIX) or wire.length() > 80 or int(d.get("actor", -1)) != actor:
		return {}
	var fields := wire.trim_prefix(DAO_PREFIX).split(":")
	if fields.size() != 5 or not fields[0].is_valid_int() or not fields[4].is_valid_int():
		return {}
	var payer := int(fields[0])
	var token := String(fields[1])
	var form := String(fields[2])
	var nature: String = DAO_NATURES.find_key(String(fields[3])) if String(fields[3]) in DAO_NATURES.values() else "invalid"
	var aim := int(fields[4])
	if form not in DAO_FORMS or nature == "invalid" or (form != "sha" and not nature.is_empty()) \
			or payer < 0 or payer >= sim._seat_count or (payer != actor and payer != sim._active) or not sim._present(payer) \
			or not _eligible(sim, actor, form) \
			or wire != dao_wire(payer, token, form, nature, aim):
		return {}
	for form_op: Dictionary in d.options:
		if form_op.action != DAO or form_op.skill != DAOSKILL or form_op.effective != form \
				or int(form_op.target) != aim or String(form_op.get("nature", "")) != nature:
			continue
		if not sim._native_target_allowed(actor, aim, form):
			return {}
		for pay: Dictionary in costs(sim, actor, form, aim, String(d.kind)):
			if int(pay.target) == payer and _dao_token(pay) == token:
				var selected := form_op.duplicate()
				selected.id = wire
				selected.action = DAO_COMMIT
				selected.dao_payment = pay
				return selected
	return {}


static func open_dao(sim, actor: int, op: Dictionary, why: String) -> void:
	_start(sim, actor, DAOSKILL, "dao_pay", {"target": int(op.target), "form": String(op.effective),
		"nature": String(op.get("nature", "")), "why": why})


static func commit_dao(sim, actor: int, op: Dictionary, why: String) -> void:
	# This frame is real resolution state, never another user decision.
	open_dao(sim, actor, op, why)
	_cast(sim, sim._frames.back(), actor, op.dao_payment)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"fu_pick":
			if f.held.size() < f.peers.size():
				for id: int in Ledger.he(sim, actor):
					if not f.held.has(id):
						opts.append(sim._opt("select", id, -1, FUJI, FUJI))
			if not f.held.is_empty():
				opts.append(sim._opt("commit", -1, -1, FUJI, FUJI))
			opts.append(sim._opt("pass"))
		"fu_assign":
			for seat: int in f.peers:
				if not f.gifts.has(seat):
					# Give one shown card to one new recipient.
					opts.append(sim._opt("fu_recipient", int(f.held[f.gifts.size()]), seat, FUJI, FUJI))
		"dao_pay":
			opts = costs(sim, actor, f.form, int(f.target), f.why)
			opts.append(sim._opt("pass"))
	sim._open(ASK, actor, opts, f)
	sim._choice.stage = f.step
	if f.step == "fu_pick":
		sim._choice.selected_cards = f.held.duplicate()
	if f.step == "fu_assign":
		sim._choice.shown = sim._public_card(int(f.held[f.gifts.size()]))
		sim._choice.selected_targets = f.gifts.duplicate()
	if f.step == "dao_pay":
		sim._choice.form = f.form


static func _cast(sim, f: Dictionary, actor: int, op: Dictionary) -> void:
	var payer := int(op.target)
	var target := int(f.target)
	var effect := String(f.form)
	var why := String(f.why)
	var id := int(op.card)
	var p: Dictionary = sim._players[actor]
	if id < 0:
		var hand: Array = sim._players[payer].hand
		id = int(hand[sim._rng.pick(hand.size())])
	if not p.has("b5_dao_names"):
		p.b5_dao_names = {}
	p.b5_dao_names[effect] = sim._round
	p.b5_dao_turn = sim._turn
	if payer == sim._active:
		p.b5_dao_off = sim._round
	sim._frames.pop_back()
	var face := Wu.face(sim, payer, id)
	var lost_lion: bool = sim._take(payer, id, true)
	sim._to_discard(id, face.suit)
	sim._emit("card_put_discard", {"actor": actor, "target": payer, "skill": DAOSKILL, "shown": face})
	if lost_lion:
		sim._heal(payer, payer, "baiyin")
	if effect == "sha":
		match why:
			"play":
				Gear.begin_sha(sim, actor, target, [], DAOSKILL, true, f.get("targets", []), false, 0, f.nature)
			"blade_retry":
				Ledger.skill(sim, actor, "qinglong")
				Gear.begin_sha(sim, actor, target, [], DAOSKILL, false, [], false, 0, f.nature)
			"collateral_sha":
				sim._frames.back().step = "finish"
				Gear.begin_sha(sim, actor, target, [], DAOSKILL, false, [], false, 0, f.nature)
			Turn.PROVOKE:
				Turn.provoked_sha(sim, actor, [], DAOSKILL, -1, f.nature)
			Restrict.FORCED:
				Restrict.luan_answer(sim, actor, target, [], DAOSKILL, -1, f.nature)
		return
	Ledger.skill(sim, actor, DAOSKILL)
	if effect == "shan":
		var reply: Dictionary = sim._frames.back()
		var payload := use_payload(sim, actor, "shan", -1, "")
		sim._emit("respond", {"actor": actor, "target": int(reply.source), "card": "shan", "virtual": true,
			"skill_form": DAOSKILL, "materials": []})
		after_answer(sim, actor, payload)
		sim._finish_dodge_use(reply, actor)
	elif why != "rescue" or int(sim._players[target].hp) <= 0:
		sim._new_frame("card", {"source": actor, "target": target, "effect": effect,
			"material": -1, "wine_rescue": why == "rescue"})
		sim._emit("use", {"actor": actor, "target": target, "card": effect, "virtual": true,
			"skill_form": DAOSKILL, "materials": []})


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"fu_pick":
			if op.action == "select":
				f.held.append(int(op.card))
			else:
				Turn.mark_play_once(sim, FUJI, true)
				Ledger.skill(sim, actor, FUJI)
				sim._emit("cards_revealed", {"actor": actor, "skill": FUJI, "cards": f.held.map(sim._public_card)})
				f.step = "fu_assign"
		"fu_assign":
			f.gifts.append(int(op.target))
			if f.gifts.size() == f.held.size():
				sim._frames.pop_back()
				_give(sim, f, actor)
		"dao_pay":
			_cast(sim, f, actor, op)
