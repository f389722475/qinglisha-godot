extends RefCounted
## Native PC bingshi/HaoKua, YinZhan, ZhongAo and KuangGu (1396–1399),
## plus the fixed-data acquired Kunfen (1422). New limits are independent
## of normal Sha/Wine quota and the previous, unrelated Qimou/Kuanggu.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "pc_native_shi_weiyan"
const ASK := "pc_native_shi_weiyan_choice"
const HAO := "shi_haokua"
const YIN := "shi_yinzhan"
const MISSION := "shi_zhongao"
const GU := "shi_kuanggu"
const KUN := "shi_kunfen"
const HAO_OFFER := "hao_offer"
const PAY := "hao-pay:"


static func _announce(sim, actor: int, key: String, moment := 1, clip := "") -> void:
	if sim._native_shi_weiyan_forms():
		var event := {"actor": actor, "skill": key, "native_sound_time": moment}
		if not clip.is_empty(): event.native_clip = clip
		sim._emit("skill", event)
	else:
		Ledger.skill(sim, actor, key)


static func _start(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func setup(sim) -> void:
	for actor: int in Ledger.seats(sim, sim._active):
		if sim._has_skill(actor, MISSION):
			sim._players[actor].b5_zhong = "pending"
			sim._players[actor].b5_kuang_level = 1
			_announce(sim, actor, MISSION)
			Turn.add_skill(sim, actor, GU, MISSION)


static func lost(sim, actor: int, skill: String) -> bool:
	return skill == HAO and sim._players[actor].get("b5_zhong", "") == "failed"


static func project(sim, p: Dictionary, state: Dictionary, owned: bool) -> void:
	if p.has("b5_zhong"):
		state.zhongao = {"status": p.b5_zhong, "kuanggu_level": p.b5_kuang_level}
		if p.b5_zhong == "failed":
			state.lost_skills = [HAO]
		if sim._native_shi_weiyan_forms():
			state.zhongao.sign = {"pending": 0, "success": 1, "failed": 2}[p.b5_zhong]
			var actor := int(p.id)
			if int(state.profile.native_id) == 835 and p.alive and sim._has_skill(actor, YIN, true):
				# gs_specialSpell 1397(e/f): strictly below 3 total held
				# cards OR below 3 HP, not the target comparison used by damage.
				state.yinzhan_red_eye = p.hp < 3 or Ledger.he(sim, actor).size() < 3
			if owned and int(state.profile.native_id) == 835:
				state.hao_rail = true
				if sim._has_skill(actor, HAO, true):
					var live := _actor_phase(sim, actor)
					state.hao_bank = Vector2i(
						maxi(0, int(sim._hero_turn.get("b5_hao_discarded", 0)) - _used(sim)) if live else 0,
						maxi(0, int(sim._hero_turn.get("b5_hao_hp", 0)) - _used(sim)) if live else 0)


static func _actor_phase(sim, actor: int) -> bool:
	return actor == sim._active and sim._phase in ["play", "play_end"]


static func _used(sim) -> int:
	return int(sim._hero_turn.get("b5_hao_used", 0))


static func extended(sim, actor: int) -> bool:
	return _actor_phase(sim, actor) and _used(sim) < int(sim._hero_turn.get("b5_hao_discarded", 0))


static func free_count(sim, actor: int) -> bool:
	return _actor_phase(sim, actor) and _used(sim) < int(sim._hero_turn.get("b5_hao_hp", 0))


static func sha_bonus(sim, actor: int) -> int:
	return int(sim._hero_turn.get("b5_kuang_sha", 0)) if _actor_phase(sim, actor) else 0


static func decorate_card(sim, f: Dictionary) -> void:
	if f.get("delay_resolution", false):
		return
	if extended(sim, int(f.source)):
		f.v4_no_response = true
	if free_count(sim, int(f.source)):
		f.b5_free_count = true


static func on_event(sim, kind: String, row: Dictionary) -> void:
	if kind != "use" and not (kind == "respond" and row.get("card") in ["shan", "tao", "jiu", "wuxie"]):
		return
	if _actor_phase(sim, int(row.get("actor", -1))) and sim._hero_turn.has("b5_hao_hp"):
		sim._hero_turn.b5_hao_used = _used(sim) + 1


static func play_open(sim, actor: int) -> bool:
	if not sim._has_skill(actor, HAO) or sim._hero_turn.asked.has(HAO):
		return false
	sim._hero_turn.asked[HAO] = true
	_start(sim, actor, HAO, HAO_OFFER if sim._native_shi_weiyan_forms() else "hao_cost", {"paid": []})
	return true


static func _fail_mission(sim, actor: int, reason: String) -> void:
	var p: Dictionary = sim._players[actor]
	if p.get("b5_zhong", "") != "pending" or not sim._has_skill(actor, MISSION):
		return
	p.b5_zhong = "failed"
	_announce(sim, actor, MISSION, 3)
	sim._emit("skill_lost", {"actor": actor, "skills": [HAO], "reason": MISSION})
	Turn.add_skill(sim, actor, KUN, MISSION)
	sim._emit("mission", {"actor": actor, "skill": MISSION, "outcome": "failed", "reason": reason})


static func rescue_started(sim, f: Dictionary) -> void:
	if not f.get("b5_mission_dying_seen", false):
		f.b5_mission_dying_seen = true
		_fail_mission(sim, int(f.target), "dying")


static func on_kill(sim, actor: int, target: int) -> void:
	if actor < 0 or actor == target or not sim._present(actor) or not sim._has_skill(actor, MISSION):
		return
	var p: Dictionary = sim._players[actor]
	if p.get("b5_zhong", "") != "pending":
		return
	p.b5_zhong = "success"
	p.b5_kuang_level = 2
	_announce(sim, actor, MISSION, 2)
	sim._emit("mission", {"actor": actor, "target": target, "skill": MISSION, "outcome": "success"})
	if _actor_phase(sim, actor):
		if _used(sim) < int(sim._hero_turn.get("b5_hao_discarded", 0)):
			sim._draw(actor, 1)
		if _used(sim) < int(sim._hero_turn.get("b5_hao_hp", 0)):
			if sim._can_recover(actor):
				sim._heal(actor, actor, MISSION)
			else:
				sim._draw(actor, 1)


static func at_end(sim, actor: int) -> bool:
	if not sim._present(actor) or sim._hero_turn.get("turned_skip", false) or not sim._has_skill(actor, KUN) \
			or sim._hero_turn.asked.has(KUN):
		return false
	sim._hero_turn.asked[KUN] = true
	_start(sim, actor, KUN, "kun_loss")
	return true


static func boost_damage(sim, f: Dictionary) -> void:
	var source := int(f.source)
	var target := int(f.target)
	if (source < 0 or not sim._present(source) or not f.get("direct_sha", false) or f.effect != "sha"
			or f.has("chain_from") or f.get("hero_damage_transfer", false) or not sim._has_skill(source, YIN)):
		return
	var low_hp: bool = sim._players[source].hp <= sim._players[target].hp
	var low_hand: bool = sim._players[source].hand.size() <= sim._players[target].hand.size()
	if low_hp or low_hand:
		_announce(sim, source, YIN, int(low_hp) + 2 * int(low_hand))
	if low_hp:
		f.amount = int(f.get("amount", 1)) + 1
	if low_hand:
		f.b5_yin = {"target": target, "rise": low_hp}


static func commit_damage(sim, f: Dictionary, source: int, target: int) -> void:
	if source < 0 or not sim._present(source):
		return
	if sim._has_skill(source, GU) and sim._distance(source, target) <= 1:
		f.b5_near = true
	if not f.has("b5_yin"):
		return
	# Save the hand/HP comparison made at damage time; no effect is
	# queued for a hit that was prevented or replaced before committing.
	var idx: int = sim._frames.size() - 2
	while idx >= 0:
		var owner: Dictionary = sim._frames[idx]
		if int(owner.id) == int(f.parent) and owner.kind == "card" and owner.effect == "sha":
			if not owner.has("b5_yin_pending"):
				owner.b5_yin_pending = []
			owner.b5_yin_pending.append(f.b5_yin)
			return
		idx -= 1


static func post_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	if not f.get("b5_near", false) or not sim._present(source) or not sim._has_skill(source, GU):
		return false
	f.erase("b5_near")
	_start(sim, source, GU, "gu_choice", {"target": int(f.target)})
	return true


static func finish_sha(sim, f: Dictionary) -> bool:
	var owner := int(f.source)
	var queue: Array = f.get("b5_yin_pending", [])
	while sim._present(owner) and not queue.is_empty():
		var row: Dictionary = queue.pop_front()
		var target := int(row.target)
		if row.rise:
			sim._emit("rising", {"actor": owner, "target": target, "skill": YIN})
			sim._heal(owner, owner, YIN)
		if sim._present(target) and not _yin_zones(sim, target, owner).is_empty():
			_start(sim, owner, YIN, "yin_pick", row)
			return true
	return false


static func _op(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _yin_zones(sim, target: int, actor: int) -> Array[Dictionary]:
	# The actual config is mode 2 (hand + equipment); the "3" in
	# gs_specialSpell:3648 is an older comment, not the runtime value.
	return sim._zone_choices(target, not sim._native_shi_weiyan_forms(), actor)


static func hao_id(hp: int, cards: Array) -> String:
	var words := PackedStringArray([str(hp)])
	for card: int in cards: words.append(str(card))
	return PAY + ":".join(words)


static func input_hao(sim, actor: int, raw: String) -> Dictionary:
	var f: Dictionary = sim._frames.back()
	if f.kind != FRAME or f.step != HAO_OFFER or int(f.source) != actor or not sim._has_skill(actor, HAO):
		return {}
	var hand: Array = sim._players[actor].hand
	if raw.length() > PAY.length() + (1 + hand.size()) * 16:
		return {}
	var parts := raw.trim_prefix(PAY).split(":")
	var hp := parts[0].to_int()
	if parts[0] != str(hp) or hp < 0 or hp > int(sim._players[actor].hp) or parts.size() > 1 + hand.size():
		return {}
	var cards: Array[int] = []
	for i in range(1, parts.size()):
		var id := parts[i].to_int()
		if parts[i] != str(id) or id not in hand or id in cards:
			return {}
		cards.append(id)
	if cards.is_empty() and hp == 0: return {}
	var op := _op(sim, f, "hao_pay")
	op.id = raw
	op.amount = hp
	op.cards = cards
	return op


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		HAO_OFFER:
			# Offer linear one-card / one-HP choices to the local AI. The manual
			# client can reply with any validated set in a single command.
			for id: int in sim._players[actor].hand:
				var op := _op(sim, f, "hao_pay", id)
				op.id = hao_id(0, [id])
				opts.append(op)
			if int(sim._players[actor].hp) > 0:
				var op := _op(sim, f, "hao_pay")
				op.id = hao_id(1, [])
				op.amount = 1
				opts.append(op)
			opts.append(sim._opt("pass"))
		"hao_cost":
			for id: int in sim._players[actor].hand:
				if not f.paid.has(id):
					opts.append(_op(sim, f, "select", id))
			opts.append(_op(sim, f, "commit"))
			opts.append(sim._opt("pass"))
		"hao_hp":
			for amount in range(int(sim._players[actor].hp) + 1):
				var op := _op(sim, f, "lose_hp")
				op.amount = amount
				op.id += ":%d" % amount
				opts.append(op)
			opts.append(sim._opt("pass"))
		"gu_choice":
			if sim._can_recover(actor):
				opts.append(_op(sim, f, "recover", -1, actor))
			opts.append(_op(sim, f, "draw", -1, actor))
			if sim._players[actor].get("b5_kuang_level", 1) == 2 and not Ledger.he(sim, actor).is_empty():
				opts.append(_op(sim, f, "beishui"))
			opts.append(sim._opt("pass"))
		"gu_pay":
			for id: int in Ledger.he(sim, actor):
				opts.append(_op(sim, f, "discard", id, actor))
		"yin_pick":
			opts = _yin_zones(sim, int(f.target), actor)
			for op: Dictionary in opts:
				op.skill = YIN
				op.id += ":" + YIN
		"kun_loss":
			f.step = "kun_draw"
			Ledger.skill(sim, actor, KUN)
			CV.lose_hp(sim, actor, 1, KUN)
			return
		"kun_draw":
			sim._frames.pop_back()
			sim._draw(actor, 2)
			return
	if opts.is_empty():
		sim._frames.pop_back()
		return
	sim._open(ASK, actor, opts, f)
	sim._choice.stage = f.step
	if f.step == "hao_cost" or f.step == "hao_hp":
		sim._choice.selected_cards = f.paid.duplicate()
	if sim._native_shi_weiyan_forms():
		sim._choice.weiyan_form = {}
		match String(f.step):
			HAO_OFFER:
				sim._choice.weiyan_form.max_hp = maxi(0, int(sim._players[actor].hp))
			"gu_choice":
				sim._choice.weiyan_form.gu_level = int(sim._players[actor].get("b5_kuang_level", 1))
			"yin_pick":
				sim._choice.weiyan_form.treasure = sim._pc_relics


static func _finish_hao(sim, f: Dictionary, actor: int, hp_cost: int) -> void:
	sim._frames.pop_back()
	if f.paid.is_empty() and hp_cost == 0:
		_fail_mission(sim, actor, "declined_haokua")
		return
	sim._hero_turn.b5_hao_discarded = f.paid.size()
	sim._hero_turn.b5_hao_hp = hp_cost
	sim._hero_turn.b5_hao_used = 0
	# PlayerView:14700–14715 reads the final costs, not local selections.
	# While 忠傲 is pending, a payment which reaches dying belongs to its
	# failure cut-in rather than playing both authored world animations.
	var owner: Dictionary = sim._players[actor]
	var dying: bool = hp_cost >= int(owner.hp) and owner.get("b5_zhong") == "pending" and sim._has_skill(actor, MISSION, true)
	var big_cost: bool = (hp_cost >= 3 or f.paid.size() >= 3) and not dying
	_announce(sim, actor, HAO, 1, "835_haokua" if big_cost and sim._native_shi_weiyan_forms() else "")
	for id: int in f.paid:
		sim._discard_held(actor, id, HAO)
	if hp_cost > 0:
		CV.lose_hp(sim, actor, hp_cost, HAO)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match String(f.step):
		HAO_OFFER:
			f.paid = op.get("cards", [])
			_finish_hao(sim, f, actor, int(op.get("amount", 0)))
		"hao_cost":
			match String(op.action):
				"select": f.paid.append(int(op.card))
				"commit": f.step = "hao_hp"
				"pass":
					f.paid.clear()
					_finish_hao(sim, f, actor, 0)
		"hao_hp":
			_finish_hao(sim, f, actor, int(op.get("amount", 0)))
		"gu_choice":
			if op.action == "pass":
				sim._frames.pop_back()
			elif op.action == "beishui":
				f.step = "gu_pay"
			else:
				sim._frames.pop_back()
				_announce(sim, actor, GU)
				if op.action == "draw":
					sim._draw(actor, 1)
				else:
					sim._heal(actor, actor, GU)
		"gu_pay":
			sim._frames.pop_back()
			_announce(sim, actor, GU)
			# Both choices first, then the cost and its Sha allowance.
			sim._heal(actor, actor, GU)
			sim._draw(actor, 1)
			sim._discard_held(actor, int(op.card), GU)
			if _actor_phase(sim, actor):
				sim._hero_turn.b5_kuang_sha = sha_bonus(sim, actor) + 1
		"yin_pick":
			sim._frames.pop_back()
			var id: int = sim._remove_zone_card(int(f.target), op, YIN, actor)
			if f.rise and id >= 0 and sim._discard.has(id):
				sim._discard.erase(id)
				sim._gain_hand(actor, id)
				sim._settle_shown_material(id, &"take", actor)
				sim._emit("skill_gain", {"actor": actor, "target": int(f.target), "skill": YIN,
					"amount": 1, "shown": sim._public_card(id)})
