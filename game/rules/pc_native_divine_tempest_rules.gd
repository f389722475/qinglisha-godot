extends RefCounted
## Original PC 4.6.1.0: XingZhen/GuXuan/JueJin/HuiTian and YuLi/TingWei/JiMie.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Hero := preload("res://content/pc_hero_batch01.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_native_divine_tempest"
const ASK := "pc_native_divine_tempest_choice"
const PLAY := "pc_native_divine_tempest_play"
const XING := "shen_xinghun"
const TAO := "shen_tiantao"
const SkillZone := preload("res://content/pc_skill_zone.gd")
const WAVE_LINE := {"hand": "手牌", "equip": "装备牌", "judge": "判定牌"}
const WAVE_FLAGS := {"hand": SkillZone.HAND, "equip": SkillZone.EQUIP, "judge": SkillZone.JUDGE}
const WAVE_HINT := {"hand": "弃置这些角色的各1张手牌", "equip": "弃置这些角色装备区里的各1张牌", "judge": "弃置这些角色判定区里的各1张牌"}
const PEI := "shen_shenpei"
const HUI := "shen_huitian"
const YU := "shen_yuli"
const WEI := "shen_tingwei"
const JI := "shen_jimie"
const LOOK_COUNT := 5
const JI_COST := 8
const WEI_PICK := "pc_tingwei_select"
const WEI_PICK_HINT := "你已触发霆威，请选择执行的选项"
const WEI_TARGET_HINT := "你可以发动霆威，令1名目标选择执行项"
const WEI_LOCK := 1
const WEI_GIVE := 2
const WEI_HIT := 4
const WEI_DROP := 8
const WEI_ALL := 15
const ZONES := {"hand": "手牌区", "equip": "装备区", "judge": "判定区"}
const DEAL := 1
const PREVENT := 2


static func native_portrait(sim, seat: int) -> bool:
	return seat >= 0 and seat < sim._players.size() and sim._players[seat].hero == Hero.key(900)


static func _start(sim, actor: int, skill: String, stage: String, more := {}) -> void:
	var fields := {"source": actor, "target": -1, "effect": skill, "step": stage}
	fields.merge(more, true)
	sim._new_frame(FRAME, fields)


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _op(sim, f: Dictionary, action: String, label := "", card := -1, peer := -1) -> Dictionary:
	var op: Dictionary = sim._opt(action, card, peer, String(f.effect), String(f.effect))
	if not label.is_empty():
		op.label = label
	return op


static func _card_opt(sim, f: Dictionary, action: String, card: int, prefix := "") -> Dictionary:
	var face: Dictionary = sim._public_card(card)
	var op := _op(sim, f, action, "%s【%s】 %s%s" % [prefix, C.card_name(face.type, face.get("nature", "")),
		{"spade": "♠", "club": "♣", "heart": "♥", "diamond": "♦"}.get(face.suit, ""), face.rank], card)
	op.shown = face
	op.direct_material = true
	return op


static func _peer_opts(sim, f: Dictionary, action: String, peers: Array) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	for peer: int in peers:
		if sim._present(peer):
			choices.append(_op(sim, f, action, "", -1, peer))
	return choices


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], prompt: String) -> void:
	sim._open(ASK, actor, opts, f)
	sim._choice.stage = f.step
	sim._choice.hint = prompt


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, XING) and sim._players[actor].get("b44_xing_phase", -1) != _phase(sim)
			and not Ledger.seats(sim, actor, false).is_empty() and (not sim._deck.is_empty() or not sim._discard.is_empty())):
		opts.append(sim._opt(PLAY, -1, actor, XING, XING))


static func play(sim, actor: int) -> void:
	sim._players[actor].b44_xing_phase = _phase(sim)
	Ledger.skill(sim, actor, XING)
	# Keep the actual deck cards in the private frame until they are reordered.
	var top: Array[int] = []
	for i in LOOK_COUNT:
		var id: int = sim._pop_draw()
		if id < 0:
			break
		top.append(id)
	_start(sim, actor, XING, "star_edit", {"hero_private": top, "ordered": []})


static func _put_top(sim, f: Dictionary) -> void:
	var top: Array = f.ordered + f.hero_private.filter(func(id: int) -> bool: return id not in f.ordered)
	for i in range(top.size() - 1, -1, -1):
		sim._deck.push_front(int(top[i]))
	f.hero_private.clear()
	f.ordered.clear()


static func _star_pick(sim, f: Dictionary, actor: int, zone: String, index: int) -> Dictionary:
	# Only the slot number is shared with the chooser; id and face stay private.
	var op := _op(sim, f, "star_show_" + zone, ("手牌" if zone == "hand" else "牌堆顶") + " %d" % (index + 1), -1, actor)
	op.id += ":%d" % index
	op.slot = index
	return op


static func _star_resolution(sim, f: Dictionary, actor: int, peer: int) -> void:
	var valid: bool = sim._present(actor) and sim._present(peer) and not sim._native_no_more_uses(actor)
	while not f.shas.is_empty() and valid:
		var entry: Array = f.shas.pop_front()
		var id := int(entry[0])
		var from_top: bool = entry[1] == "top"
		if not sim._native_target_allowed(actor, peer, "sha", not C.is_red(sim._cards[id].suit)):
			continue
		if from_top:
			if not sim._deck.has(id):
				continue
			sim._deck.erase(id)
			sim._ordering.append(id)
		elif not sim._players[actor].hand.has(id) or not sim._native_material_allowed(actor, id):
			continue
		# These are genuine Sha, not a replacement card or a second use charge.
		sim._native_tempest_sha(actor, peer, id, from_top)
		return
	sim._frames.pop_back()


static func _zone_opts(sim, actor: int, target: int, zone: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = sim._zone_choices(target, true, actor)
	match zone:
		"hand":
			return opts.filter(func(op: Dictionary) -> bool: return op.action == "hidden")
		"judge":
			return opts.filter(func(op: Dictionary) -> bool: return op.action == "remove_judgment")
		_:
			return opts.filter(func(op: Dictionary) -> bool: return op.action not in ["hidden", "remove_judgment"])


## Stock local config guxuan1507(type=1) returns -1 (any eligible
## peers); the retail client gets the resulting cap/peers in rep.datas.
static func wave_targets(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("kind") != FRAME or f.get("effect") != TAO or f.get("step") != "wave_peers" \
			or d.get("kind") != ASK or d.get("effect") != TAO or d.get("stage") != "wave_peers" \
			or int(f.source) != int(d.actor) or not WAVE_HINT.has(f.get("zone", "")):
		return {}
	var spec := Draft.from_options(d, "wave_target", -1, "请选择任意名其他角色，" + String(WAVE_HINT[f.zone]))
	if not spec.is_empty():
		spec.can_cancel = false # GuXuan:143,262–271
		spec.tiantao = true
	return spec


static func wave_zone(f: Dictionary, d: Dictionary, public_players: Array) -> Dictionary:
	if f.get("kind") != FRAME or f.get("effect") != TAO or f.get("step") != "wave_card" \
			or d.get("kind") != ASK or d.get("effect") != TAO or d.get("stage") != "wave_card" \
			or d.actor != f.source or d.target != f.target or not WAVE_FLAGS.has(f.get("zone", "")):
		return {}
	var zone := SkillZone.project(d, public_players, {}, [1507, ASK, "wave_card", "", WAVE_FLAGS[f.zone]])
	if not zone.is_empty():
		zone.clock = true
		zone.tip = "请弃置其中的1张牌"
		zone.title_asset = "original_pc/skill_zone_titles/game_skill_tittle_1507.png"
		zone.single_row = WAVE_LINE[f.zone]
	return zone


static func end_phase(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, TAO) or sim._hero_turn.get("b44_tao_end", false):
		return false
	sim._hero_turn.b44_tao_end = true
	Ledger.skill(sim, actor, TAO)
	_start(sim, actor, TAO, "wave_zone", {"visited": [], "losers": []})
	return true


static func _wave_own(sim, f: Dictionary, actor: int) -> void:
	var zone := String(f.zone)
	var did_discard := false
	var had_sha := false
	if zone == "hand":
		sim._native_move_begin()
		for id: int in sim._players[actor].hand.duplicate():
			if not sim._players[actor].hand.has(id):
				continue
			had_sha = had_sha or sim._cards[id].type == "sha"
			did_discard = true
			sim._discard_held(actor, id, TAO)
		sim._native_move_end()
	else:
		for op: Dictionary in _zone_opts(sim, actor, actor, zone):
			var id: int = sim._remove_zone_card(actor, op, TAO, actor)
			if id >= 0:
				did_discard = true
				had_sha = had_sha or sim._cards[id].type == "sha"
	if did_discard and not had_sha:
		f.losers.append(actor)


static func dying(sim, f: Dictionary, actor: int) -> bool:
	if (f.get("b44_pei_checked", false) or not sim._has_skill(actor, PEI, true)
			or int(sim._players[actor].hp) > 0):
		return false
	f.b44_pei_checked = true
	var p: Dictionary = sim._players[actor]
	p.b44_dying_count = int(p.get("b44_dying_count", 0)) + 1
	if p.get("b44_pei_used", false) or not sim._has_skill(actor, PEI):
		return false
	var peers := Ledger.seats(sim, actor, false)
	if peers.is_empty():
		return false
	_start(sim, actor, PEI, "rain_target", {"amount": int(p.b44_dying_count), "peers": peers})
	return true


static func at_turn_end(sim, ended: int) -> bool:
	if not sim._present(ended):
		return false
	var visited: Array = sim._hero_turn.get("b44_hui_visited", [])
	for seat: int in Ledger.seats(sim, ended, false):
		var holder: Dictionary = sim._players[seat]
		if visited.has(seat) or int(holder.hp) >= int(sim._players[ended].hp) or not sim._has_skill(seat, HUI):
			continue
		visited.append(seat)
		sim._hero_turn.b44_hui_visited = visited
		_start(sim, seat, HUI, "return_invoke", {"target": ended})
		return true
	return false


static func take_extra(sim, origin: int) -> Dictionary:
	var chosen := int(sim._hero_turn.get("v4_extra_to", -1))
	if chosen >= 0 and sim._present(chosen):
		return {}
	var queue: Array = sim._v5_state.get("b44_hui_queue", [])
	while not queue.is_empty():
		var seat := int(queue.pop_front())
		if not sim._present(seat):
			continue
		if sim._hero_extra_origin < 0:
			sim._hero_extra_origin = origin
		sim._emit("extra_turn_selected", {"actor": seat, "skill": HUI})
		return {"next": seat, "extra": true}
	return {}


static func _announce_huitian(sim, actor:int, moment:int)->void:
	# Base SoundCfg 870:1509 has no default recording. Keep the old
	# unnumbered event on historical matches, without playing a second cue.
	if sim._native_contested_hero_rules():
		sim._emit("skill",{"actor":actor,"skill":HUI,"native_sound_time":moment})
	else:Ledger.skill(sim,actor,HUI)


static func round_open(sim) -> bool:
	for seat: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[seat]
		var used := int(p.get("b44_hui_round", -1))
		if used >= 0 and used < sim._round:
			p.erase("b44_hui_round")
			_announce_huitian(sim,seat,2)
			sim._kill(-1, seat, HUI)
			return true
	return false


static func _ting(sim, actor: int) -> int:
	return int(sim._players[actor].get("b44_ting", 0))


static func _change_ting(sim, actor: int, delta: int, skill: String) -> void:
	var amount := _ting(sim, actor) + delta
	sim._players[actor].b44_ting = amount
	sim._emit("skill_mark", {"actor": actor, "skill": skill, "mark": "霆", "amount": amount, "delta": delta})


static func _yuli_executed(sim, actor: int, branch: int) -> void:
	var p: Dictionary = sim._players[actor]
	if p.get("b44_ji_spent", false):
		p.b44_yu_seen = int(p.get("b44_yu_seen", 0)) | branch
		if int(p.b44_yu_seen) == (DEAL | PREVENT):
			p.erase("b44_ji_spent")
			p.erase("b44_yu_seen")
			sim._emit("skill_reset", {"actor": actor, "skill": JI})


static func damage_out(sim, f: Dictionary) -> void:
	var source := int(f.source)
	if (source < 0 or not sim._present(source) or not sim._has_skill(source, YU)
			or int(f.get("amount", 1)) <= 0 or f.get("b44_yuli_done", false)):
		return
	f.b44_yuli_done = true
	if f.get("nature") == "thunder":
		f.amount = int(f.get("amount", 1)) + 1
	else:
		f.nature = "thunder"
	Ledger.skill(sim, source, YU)
	_yuli_executed(sim, source, DEAL)


static func prevent(sim, f: Dictionary, target: int, amount: int) -> bool:
	if amount <= 0 or f.get("nature") != "thunder" or not sim._present(target) or not sim._has_skill(target, YU):
		return false
	Ledger.skill(sim, target, YU)
	var receipt := {"actor": f.source, "target": target, "card": f.effect, "skill": YU}
	if native_portrait(sim, target):
		receipt.native_animation_spell_id = 1598
	sim._emit("damage_prevented", receipt)
	_yuli_executed(sim, target, PREVENT)
	sim._frames.pop_back()
	sim._draw(target, amount)
	return true


static func on_sha(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	if f.get("b44_wei_seen", false) or not sim._present(source) or not sim._has_skill(source, WEI):
		return false
	f.b44_wei_seen = true
	var targets: Array[int] = []
	for peer: int in f.sha_targets:
		if sim._present(peer) and not targets.has(peer):
			targets.append(peer)
	if targets.is_empty():
		return false
	_start(sim, source, WEI, "thunder_choose", {"sha": int(f.id), "peers": targets})
	return true


static func locked_out(sim, actor: int, key: String) -> bool:
	return sim._players[actor].has("b44_wei_lock_from") and not Hero.LOCKED.has(key)


static func turn_tail(sim, actor: int) -> void:
	if int(sim._players[actor].get("b44_wei_lock_from", sim._turn)) < sim._turn:
		sim._players[actor].erase("b44_wei_lock_from")


static func wants_play_end(sim, actor: int) -> bool:
	return (sim._present(actor) and sim._has_skill(actor, JI) and _ting(sim, actor) >= JI_COST
		and not sim._players[actor].get("b44_ji_spent", false))


static func play_end(sim, actor: int) -> bool:
	if not wants_play_end(sim, actor) or sim._hero_turn.get("b44_ji_checked", -1) == _phase(sim):
		return false
	sim._hero_turn.b44_ji_checked = _phase(sim)
	_start(sim, actor, JI, "silence_target", {"peers": Ledger.seats(sim, actor)})
	return true


static func _equipment_cards(sim, seat: int) -> Array[int]:
	return Ledger.he(sim, seat).filter(func(id: int) -> bool:
		return C.definition(String(sim._cards[id].type)).get("kind", "") in sim._equip_slots())


static func tingwei_target_draft(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("step") != "thunder_choose" or f.get("effect") != WEI: return {}
	return Draft.from_options(d, "thunder_choose", 1, WEI_TARGET_HINT)


static func tingwei_gift_edit(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("step") != "thunder_give" or f.get("effect") != WEI or f.get("target") != d.get("actor"): return {}
	var spec := MaterialEdit.make(MaterialEdit.cards(d, "thunder_give_card"), 1, 1)
	if not spec.is_empty(): spec.can_cancel = false
	return spec


static func project_tingwei(d: Dictionary) -> void:
	if d.get("kind") != ASK or d.get("effect") != WEI: return
	if d.stage == "thunder_pick":
		var ids := {}
		var allowed := 0
		for offer: Dictionary in d.options:
			if offer.action != WEI_PICK: return
			var mask := int(offer.mask)
			ids[mask] = offer.id
			allowed |= mask
		d.pc_tingwei_choice = {"allowed": allowed, "ids": ids}
		d.pc_reply_clock = true
	elif d.stage == "thunder_give":
		d.pc_tingwei_gift = true
		d.pc_reply_clock = true


static func _tingwei_batch_options(sim, f: Dictionary, peer: int) -> Array[Dictionary]:
	# Installed configuration 1599 / TingWei:252–311: stock availability
	# is hand + equipment; the three button faces are a private presentation.
	var allowed := WEI_LOCK | WEI_HIT
	if not _equipment_cards(sim, peer).is_empty(): allowed |= WEI_GIVE
	if not Ledger.he(sim, peer).is_empty(): allowed |= WEI_DROP
	var opts: Array[Dictionary] = []
	for mask in WEI_ALL + 1:
		if (mask & allowed) != mask: continue
		var offer := _op(sim, f, WEI_PICK)
		offer.id = "%s:%d" % [WEI_PICK, mask]
		offer.mask = mask
		opts.append(offer)
	return opts


static func _resolve_tingwei_batch(sim, f: Dictionary, actor: int, peer: int) -> void:
	var mask := int(f.get("mask", 0))
	if mask == 0:
		sim._set_linked(peer, true, WEI, actor)
	else:
		if mask & WEI_LOCK:
			sim._players[peer].b44_wei_lock_from = sim._turn
		if mask & WEI_HIT:
			var sha: Dictionary = sim._frames[-2]
			if int(sha.id) == int(f.sha): sha.b44_wei_bonus = peer
		if mask & WEI_DROP:
			# Keep FLAG2's legal equipment intact until that mandatory reply
			# consumes it. This is deterministic offline settlement, not an
			# assertion about the original server's order of selected effects.
			var held := Ledger.he(sim, peer)
			if not held.is_empty():
				sim._discard_held(peer, int(held[sim._rng.pick(held.size())]), WEI, false, false, actor)
	sim._frames.pop_back()


static func _damage(sim, actor: int, peer: int, key: String, amount: int, nature := "") -> void:
	sim._new_frame("damage", {"source": actor, "target": peer, "material": -1, "effect": key, "amount": amount, "nature": nature})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var opts: Array[Dictionary] = []
	match f.step:
		"star_edit":
			for id: int in f.hero_private:
				if not sim._players[actor].hand.is_empty():
					opts.append(_card_opt(sim, f, "star_swap_top", id, "交换 "))
			opts.append(_op(sim, f, "star_sort", "结束交换，开始排列"))
			_ask(sim, f, actor, opts, "星魂 · 选择牌堆顶牌与手牌等量交换")
		"star_swap_hand":
			for id: int in sim._players[actor].hand:
				opts.append(_card_opt(sim, f, "star_swap_hand", id, "交出 "))
			opts.append(_op(sim, f, "star_cancel", "返回"))
			_ask(sim, f, actor, opts, "星魂 · 选择交换的手牌")
		"star_sort":
			for id: int in f.hero_private:
				if id not in f.ordered:
					opts.append(_card_opt(sim, f, "star_order", id, "置于第 %d 张：" % (f.ordered.size() + 1)))
			opts.append(_op(sim, f, "star_keep_order", "剩余牌保持顺序"))
			_ask(sim, f, actor, opts, "星魂 · 依次选择牌堆顶的顺序")
		"star_target":
			opts = _peer_opts(sim, f, "star_target", Ledger.seats(sim, actor, false))
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_ask(sim, f, actor, opts, "星魂 · 令另一名角色选择展示的牌")
		"star_reveal":
			var hand: Array = sim._players[actor].hand
			var top: Array = sim._deck
			if f.shown.size() >= mini(LOOK_COUNT, hand.size() + mini(top.size(), LOOK_COUNT)):
				var ids: Array = f.shown.map(func(row: Array) -> int: return int(row[0]))
				sim._emit("cards_revealed", {"actor": actor, "target": peer, "skill": XING,
					"cards": ids.map(sim._public_card)})
				f.shas = f.shown.filter(func(row: Array) -> bool: return sim._cards[int(row[0])].type == "sha")
				f.step = "star_hits"
				return
			for i in hand.size():
				if [hand[i], "hand"] not in f.shown:
					opts.append(_star_pick(sim, f, actor, "hand", i))
			for i in mini(LOOK_COUNT, top.size()):
				if [top[i], "top"] not in f.shown:
					opts.append(_star_pick(sim, f, actor, "top", i))
			_ask(sim, f, peer, opts, "星魂 · 选择要展示的牌（%d/%d）" % [f.shown.size(), mini(LOOK_COUNT, hand.size() + mini(top.size(), LOOK_COUNT))])
		"star_hits":
			_star_resolution(sim, f, actor, peer)
		"wave_zone":
			for zone: String in ZONES:
				var op := _op(sim, f, "wave_" + zone, ZONES[zone], -1, actor)
				opts.append(op)
			var hint := "你已触发天涛，请选择1个区域，弃置其中的所有牌" if sim._native_086_skill_cast_rules() \
					else "天涛 · 选择一个区域并弃置其中所有牌"
			_ask(sim, f, actor, opts, hint)
		"wave_peers":
			var available := Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool:
				return seat not in f.visited and not _zone_opts(sim, actor, seat, String(f.zone)).is_empty())
			if not available.is_empty() and sim._present(actor):
				opts = _peer_opts(sim, f, "wave_target", available)
				if not sim._native_086_skill_cast_rules():
					opts.append(_op(sim, f, "wave_finish", "不再选目标"))
				_ask(sim, f, actor, opts, "天涛 · 依次弃置其他角色同区域各一张牌")
			else:
				f.step = "wave_damage"
		"wave_next":
			while not f.wave_queue.is_empty() and sim._present(actor):
				var next_peer := int(f.wave_queue.pop_front())
				if not sim._present(next_peer) or _zone_opts(sim, actor, next_peer, String(f.zone)).is_empty():
					continue
				f.target = next_peer
				f.step = "wave_card"
				return
			f.step = "wave_damage"
		"wave_card":
			opts = _zone_opts(sim, actor, peer, String(f.zone))
			if opts.is_empty():
				f.step = "wave_next" if f.has("wave_queue") else "wave_peers"
			else:
				_ask(sim, f, actor, opts, "请弃置其中的1张牌" if f.has("wave_queue") else "天涛 · 弃置该角色同区域的一张牌")
		"wave_damage":
			while not f.losers.is_empty():
				var seat := int(f.losers.pop_front())
				if sim._present(seat):
					CV.lose_hp(sim, seat, 1, TAO)
					return
			sim._frames.pop_back()
		"rain_target":
			opts = _peer_opts(sim, f, "rain_target", f.peers)
			opts.append(sim._opt("pass"))
			_ask(sim, f, actor, opts, "神霈 · 回复 %d 点体力，并对一名其他角色造成等量雷电伤害" % int(f.amount))
		"return_invoke":
			_ask(sim, f, actor, [_op(sim, f, "return_invoke", "发动回天"), sim._opt("pass")],
				"回天 · 摸一张牌并执行额外回合；下轮开始时死亡")
		"thunder_choose":
			opts = _peer_opts(sim, f, "thunder_choose", f.peers)
			opts.append(sim._opt("pass"))
			_ask(sim, f, actor, opts, "霆威 · 选择本次【杀】的一名目标")
		"thunder_pick":
			if sim._native_081_skill_cast_rules():
				_ask(sim, f, peer, _tingwei_batch_options(sim, f, peer), WEI_PICK_HINT)
				return
			for entry: Array in [["lock", "非锁定技失效至下个回合结束"], ["give", "交给来源一张装备牌"],
					["hit", "此【杀】对你造成的伤害 +1"], ["drop", "随机弃置一张牌"]]:
				var key := String(entry[0])
				if key in f.paid or (key == "give" and _equipment_cards(sim, peer).is_empty()) or (key == "drop" and Ledger.he(sim, peer).is_empty()):
					continue
				opts.append(_op(sim, f, "thunder_" + key, String(entry[1])))
			opts.append(_op(sim, f, "thunder_end", "结束选择" if not f.paid.is_empty() else "全不选择，进入连环"))
			_ask(sim, f, peer, opts, "霆威 · 每选一项，来源失去一个“霆”")
		"thunder_give":
			for id: int in _equipment_cards(sim, peer):
				opts.append(_card_opt(sim, f, "thunder_give_card", id, "交给 "))
			if opts.is_empty():
				f.step = "thunder_finish" if sim._native_081_skill_cast_rules() else "thunder_pick"
			else:
				var prompt := "霆威 · 选择交给来源的一张装备牌"
				if sim._native_081_skill_cast_rules():
					var name := String(sim._hero_profile(String(sim._players[actor].hero)).get("name", ""))
					prompt = "请交给%s1张指定类别的牌" % ("霆威技能拥有者" if name.is_empty() else name)
				_ask(sim, f, peer, opts, prompt)
		"thunder_finish":
			_resolve_tingwei_batch(sim, f, actor, peer)
		"silence_target":
			opts = _peer_opts(sim, f, "silence_target", f.peers)
			opts.append(sim._opt("pass"))
			_ask(sim, f, actor, opts, "寂灭 · 消耗八个“霆”，对一名角色造成等于其体力上限的伤害")


static func _pay_thunder(sim, f: Dictionary, source: int, branch: String) -> void:
	f.paid.append(branch)
	f.step = "thunder_pick"
	_change_ting(sim, source, -1, WEI)


static func apply(sim, chooser: int, op: Dictionary, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var id := int(op.card)
	var action := String(op.action)
	match f.step:
		"star_edit":
			if action == "star_sort":
				f.step = "star_sort"
			else:
				f.swap = id
				f.step = "star_swap_hand"
		"star_swap_hand":
			f.step = "star_edit"
			if action != "star_cancel":
				var old := int(f.swap)
				sim._native_move_begin()
				sim._take(actor, id, false, false)
				f.hero_private[f.hero_private.find(old)] = id
				sim._gain_hand(actor, old)
				sim._native_move_end()
				CV.after_gain(sim, actor, 1)
		"star_sort":
			if action == "star_order":
				f.ordered.append(id)
			if f.ordered.size() == f.hero_private.size() or action == "star_keep_order":
				_put_top(sim, f)
				f.step = "star_target"
		"star_target":
			f.target = int(op.target)
			f.shown = []
			f.step = "star_reveal"
		"star_reveal":
			var hand := action == "star_show_hand"
			var cards: Array = sim._players[actor].hand if hand else sim._deck
			f.shown.append([int(cards[int(op.slot)]), "hand" if hand else "top"])
		"wave_zone":
			f.zone = action.trim_prefix("wave_")
			f.step = "wave_peers"
			_wave_own(sim, f, actor)
		"wave_peers":
			if action == Draft.COMMIT:
				f.wave_queue = op.targets.duplicate()
				f.step = "wave_next"
			elif action == "wave_finish":
				f.step = "wave_damage"
			else:
				f.target = int(op.target)
				f.visited.append(int(op.target))
				f.step = "wave_card"
		"wave_card":
			f.step = "wave_next" if f.has("wave_queue") else "wave_peers"
			var taken: int = sim._remove_zone_card(peer, op, TAO, actor)
			if taken >= 0 and sim._cards[taken].type != "sha":
				f.losers.append(peer)
		"rain_target":
			sim._frames.pop_back()
			if action != "pass":
				var p: Dictionary = sim._players[actor]
				p.b44_pei_used = true
				Ledger.skill(sim, actor, PEI)
				sim._heal(actor, actor, PEI, int(f.amount))
				if not p.has("hero_gained"):
					p.hero_gained = []
				if HUI not in p.hero_gained:
					p.hero_gained.append(HUI)
					sim._emit("skill_gain", {"actor": actor, "skill": HUI, "amount": 1})
				_damage(sim, actor, int(op.target), PEI, int(f.amount), "thunder")
		"return_invoke":
			sim._frames.pop_back()
			if action != "pass":
				sim._players[actor].b44_hui_round = sim._round
				var queue: Array = sim._v5_state.get("b44_hui_queue", [])
				queue.append(actor)
				sim._v5_state.b44_hui_queue = queue
				_announce_huitian(sim,actor,1)
				sim._draw(actor, 1)
		"thunder_choose":
			if action == "pass" or action == Draft.CANCEL:
				sim._frames.pop_back()
			else:
				f.target = int(op.targets[0]) if action == Draft.COMMIT else int(op.target)
				if not sim._native_081_skill_cast_rules(): f.paid = []
				f.step = "thunder_pick"
				Ledger.skill(sim, actor, WEI)
				_change_ting(sim, actor, 4, WEI)
		"thunder_pick":
			if sim._native_081_skill_cast_rules():
				var mask := int(op.mask)
				f.mask = mask
				var chosen := 0
				for bit in [WEI_LOCK, WEI_GIVE, WEI_HIT, WEI_DROP]:
					if mask & bit: chosen += 1
				if chosen > 0: _change_ting(sim, actor, -chosen, WEI)
				f.step = "thunder_give" if (mask & WEI_GIVE) != 0 else "thunder_finish"
				return
			var branch := action.trim_prefix("thunder_")
			match branch:
				"end":
					if f.paid.is_empty():
						sim._set_linked(peer, true, WEI)
					sim._frames.pop_back()
				"give":
					f.step = "thunder_give"
				"lock":
					_pay_thunder(sim, f, actor, branch)
					sim._players[peer].b44_wei_lock_from = sim._turn
				"hit":
					_pay_thunder(sim, f, actor, branch)
					var sha: Dictionary = sim._frames[-2]
					if int(sha.id) == int(f.sha):
						sha.b44_wei_bonus = peer
				"drop":
					_pay_thunder(sim, f, actor, branch)
					var held := Ledger.he(sim, peer)
					if not held.is_empty():
						sim._discard_held(peer, int(held[sim._rng.pick(held.size())]), WEI, false, false, actor)
		"thunder_give":
			if sim._native_081_skill_cast_rules():
				f.step = "thunder_finish"
				Ledger.give(sim, chooser, actor, int(op.materials[0]) if action == MaterialEdit.COMMIT else id, WEI)
			else:
				_pay_thunder(sim, f, actor, "give")
				Ledger.give(sim, chooser, actor, id, WEI)
		"silence_target":
			sim._frames.pop_back()
			if action != "pass":
				var p: Dictionary = sim._players[actor]
				var target := int(op.target)
				p.b44_ji_spent = true
				p.b44_yu_seen = 0
				if native_portrait(sim, actor):
					sim._emit("skill", {"actor": actor, "target": target, "skill": JI,
						"native_animation_spell_id": 1600})
				else:
					Ledger.skill(sim, actor, JI)
				_change_ting(sim, actor, -JI_COST, JI)
				_damage(sim, actor, target, JI, int(sim._players[target].max_hp))
