extends RefCounted
## PC 4.6.1.0: 谋吕蒙997/998/1040，谋于禁1024/1052，
## 谋黄盖1105/1106，谋曹仁1111/1112. The engine owns HP, zones and shield.
const C := preload("res://content/identity_catalog.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_mougong_armor"
const ASK := "pc_native_mougong_armor_choice"
const PLAY := "pc_native_mougong_armor_play"
const KE := "mou_keji"
const DU := "mou_dujiang"
const DUO := "mou_duojing"
const DUO_PICK := "duo_pick"
const XIA := "mou_xiayuan"
const YUE := "mou_jieyue"
const KU := "mou_kurou"
const ZHA := "mou_zhaxiang"
const JU := "mou_jushou"
const WEI := "mou_jiewei"


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _shield(sim, actor: int) -> int:
	return int(sim._players[actor].get("b4_shield", 0))


static func starting_shield(sim, actor: int) -> void:
	var n := int(sim._hero_profile(sim._players[actor].hero).get("initial_shield", 0))
	if n > 0:
		Shi._shield(sim, actor, n, "")


static func _start(sim, actor: int, skill: String, stage: String, peer := -1, extra: Dictionary = {}) -> void:
	var f := {"source": actor, "target": peer, "effect": skill, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _available(sim, key: String) -> bool:
	return int(sim._hero_turn.used.get(key, -1)) != _phase(sim)


static func _use(sim, actor: int, key: String, show_skill := true) -> void:
	sim._hero_turn.used[key] = _phase(sim)
	if show_skill:
		Ledger.skill(sim, actor, key)


static func prepare(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if not sim._present(actor) or p.get("b12_du_awoke", false) or not sim._native_awaken_condition(actor, DU, _shield(sim, actor) >= 3) or not sim._has_skill(actor, DU):
		return false
	p.b12_du_awoke = true
	Ledger.skill(sim, actor, DU)
	Turn.add_skill(sim, actor, DUO, DU)
	return true


static func allow_peach(sim, actor: int) -> bool:
	return not sim._has_skill(actor, KE) or sim._frames.any(func(f: Dictionary) -> bool:
		return f.kind == "rescue" and int(f.target) == actor and int(sim._players[actor].hp) <= 0)


static func hand_bonus(sim, actor: int) -> int:
	return _shield(sim, actor) if sim._has_skill(actor, KE) else 0


static func _ke_open(sim, actor: int, branch: String) -> bool:
	if not _available(sim, branch):
		return false
	if sim._players[actor].get("b12_du_awoke", false) and (not _available(sim, "ke_drop") or not _available(sim, "ke_hp")):
		return false
	return branch == "ke_hp" or not sim._players[actor].hand.is_empty()


static func _wei_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return not sim._players[peer].hand.is_empty())


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, KE) and (_ke_open(sim, actor, "ke_drop") or _ke_open(sim, actor, "ke_hp")):
		opts.append(sim._opt(PLAY, -1, -1, KE, KE))
	if sim._has_skill(actor, JU) and _available(sim, JU) and not sim._players[actor].get("hero_face_down", false):
		opts.append(sim._opt(PLAY, -1, -1, JU, JU))
	if sim._has_skill(actor, WEI) and _available(sim, WEI) and _shield(sim, actor) > 0 and not _wei_peers(sim, actor).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, WEI, WEI))


static func begin_play(sim, actor: int, skill: String) -> void:
	match skill:
		KE: _start(sim, actor, KE, "ke_pay")
		JU: _start(sim, actor, JU, "ju_cards", -1, {"selected": []})
		WEI: _start(sim, actor, WEI, "wei_peer")


static func play_open(sim, actor: int) -> bool:
	if int(sim._hero_turn.get("b12_ku_open", -1)) == _phase(sim):
		return false
	sim._hero_turn.b12_ku_open = _phase(sim)
	if (not sim._has_skill(actor, KU) or Ledger.he(sim, actor).is_empty()
			or Ledger.seats(sim, actor, false).is_empty()):
		return false
	_start(sim, actor, KU, "ku_gift")
	return true


static func end_phase(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, YUE) or sim._hero_turn.asked.has(YUE):
		return false
	sim._hero_turn.asked[YUE] = true
	if Ledger.seats(sim, actor, false).is_empty():
		return false
	_start(sim, actor, YUE, "yue_peer")
	return true


static func zha_ready(sim, actor: int) -> bool:
	return (actor == sim._active and sim._hero_turn.get("turn", -1) == sim._turn and sim._has_skill(actor, ZHA)
		and int(sim._hero_turn.get("b12_zha_used", 0)) < _damaged(sim, actor))


static func _damaged(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	return maxi(0, int(p.max_hp) - int(p.hp))


static func draw_bonus(sim, actor: int) -> int:
	var count := _damaged(sim, actor) if sim._has_skill(actor, ZHA) else 0
	if count > 0:
		Ledger.skill(sim, actor, ZHA)
	return count


static func start_card(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if actor != sim._active or sim._hero_turn.get("turn", -1) != sim._turn or f.get("delay_resolution", false):
		return
	if zha_ready(sim, actor):
		f.v4_no_response = true
		f.b12_zha_unanswered = true
	sim._hero_turn.b12_zha_used = int(sim._hero_turn.get("b12_zha_used", 0)) + 1
	if f.get("b12_zha_unanswered", false):
		Ledger.skill(sim, actor, ZHA)


static func observe(sim, kind: String, e: Dictionary) -> void:
	if kind == "hp_loss":
		var actor := int(e.get("target", e.actor))
		if int(e.amount) > 0 and sim._present(actor) and sim._has_skill(actor, KU):
			Ledger.skill(sim, actor, KU)
			Shi._shield(sim, actor, 2 * int(e.amount), KU)
	elif kind == "turn_over" and not e.face_down and sim._has_skill(int(e.actor), JU) and _shield(sim, int(e.actor)) > 0:
		Ledger.skill(sim, int(e.actor), JU)
		sim._draw(int(e.actor), _shield(sim, int(e.actor)))
	elif kind == "respond" and int(e.actor) == sim._active and sim._hero_turn.get("turn", -1) == sim._turn 			and e.get("card") in ["shan", "tao", "wuxie"]:
		# These response effects are uses. The Sha played out in duel/Nanman
		# is not a use; Qizheng may likewise require playing out a Shan.
		var top: Dictionary = {} if sim._frames.is_empty() else sim._frames.back()
		if top.get("step") != "sp_qz_answer":
			sim._hero_turn.b12_zha_used = int(sim._hero_turn.get("b12_zha_used", 0)) + 1


static func project(p: Dictionary, state: Dictionary) -> void:
	if p.get("b12_du_awoke", false):
		state.dujiang_awakened = true


static func sha_bonus(sim, actor: int) -> int:
	var stamp: Dictionary = sim._hero_turn.get("b12_duo_quota", {})
	return int(stamp.get(actor, 0)) if int(stamp.get("phase", -1)) == _phase(sim) else 0


static func project_duojing(sim, choice: Dictionary, public_players: Array) -> void:
	if choice.effect != DUO or choice.stage not in ["duo_offer", DUO_PICK]:
		return
	var peer: Dictionary = public_players[int(choice.target)]
	var name := String(sim._hero_profile(String(peer.hero)).get("name", "目标角色"))
	choice.pc_reply_clock = true
	if choice.stage == "duo_offer":
		choice.pc_duojing_offer = true
		# MouDuoJing1040.lua:42, first-stage confirmation takes no card.
		choice.hint = "你可失去1点护甲令此杀无视防具，且杀次数+1，然后获得%s1张手牌" % name
	else:
		choice.hint = "你发动了【夺荆】，获得%s的1张手牌" % name
		var zone := SkillZone.project(choice, public_players, {}, [1040, ASK, DUO_PICK, "", SkillZone.HAND])
		if not zone.is_empty():
			zone.clock = true
			zone.tip = choice.hint
			zone.no_cancel = true
			choice.pc_skill_zone = zone


static func sha_target(sim, card: Dictionary) -> bool:
	if card.step != "sha_guard" or card.effect != "sha":
		return false
	var actor := int(card.source)
	var target := int(card.target)
	var seen: Dictionary = card.get("b12_duo_seen", {})
	if seen.has(target) or actor == target or not sim._present(actor) or not sim._present(target) 			or not sim._has_skill(actor, DUO) or _shield(sim, actor) == 0:
		return false
	seen[target] = true
	card.b12_duo_seen = seen
	_start(sim, actor, DUO, "duo_offer", target, {"card_use": card})
	return true


static func after_damage(sim, hit: Dictionary) -> bool:
	var target := int(hit.target)
	if not sim._present(target):
		return false
	if int(hit.get("b12_lost_shield", 0)) > 0:
		var attempted: Dictionary = hit.get("b12_xia_seen", {})
		for actor: int in Ledger.seats(sim, sim._active):
			if (actor == target or attempted.has(actor) or not sim._has_skill(actor, XIA)
					or int(sim._players[actor].get("b12_xia_round", -1)) == int(sim._round)
					or sim._players[actor].hand.size() < 2):
				continue
			attempted[actor] = true
			hit.b12_xia_seen = attempted
			_start(sim, actor, XIA, "xia_pay", target, {"selected": [], "shield": int(hit.b12_lost_shield)})
			return true
	if (not hit.get("b12_ju_seen", false) and sim._players[target].get("hero_face_down", false)
			and sim._has_skill(target, JU)):
		hit.b12_ju_seen = true
		_start(sim, target, JU, "ju_hurt", target)
		return true
	return false


static func _flip(sim, actor: int, down: bool) -> void:
	sim._players[actor].hero_face_down = down
	sim._emit("turn_over", {"actor": actor, "face_down": down, "reason": JU})


static func _take_hand(sim, actor: int, target: int, id: int, skill: String) -> void:
	sim._take(target, id, false)
	sim._gain_hand(actor, id, skill)
	sim._emit("skill_taken", {"actor": actor, "target": target, "skill": skill, "zone": "hand", "amount": 1})
	CV.after_gain(sim, actor, 1)


static func _label(op: Dictionary, label: String) -> Dictionary:
	op.label = label
	return op


static func xiayuan_edit(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	var actor := int(d.get("actor", -1))
	if d.get("kind") != ASK or d.get("effect") != XIA or d.get("stage") != "xia_pay" \
			or f.get("kind") != FRAME or f.get("step") != "xia_pay" or int(f.source) != actor \
			or not sim._present(actor) or not sim._has_skill(actor, XIA):
		return {}
	var cards: Array[int] = []
	cards.assign(sim._players[actor].hand)
	var spec := MaterialEdit.make(cards, 2, 2)
	if not spec.is_empty():
		spec.hint = "你可发动【狭援】，弃置2张手牌，令该角色获得%d点护甲" % int(f.shield)
	return spec


static func kurou_edit(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	var actor := int(d.get("actor", -1))
	if d.get("kind") != ASK or d.get("effect") != KU or d.get("stage") != "ku_gift" \
			or f.get("kind") != FRAME or f.get("step") != "ku_gift" or int(f.source) != actor \
			or not sim._present(actor) or not sim._has_skill(actor, KU):
		return {}
	var peers := Ledger.seats(sim, actor, false)
	if peers.is_empty():
		return {}
	# MouKuRou.lua:82–108,142–153: a living other seat and a
	# physical own hand or equipped card form a single reply.
	var spec := MaterialEdit.make(Ledger.he(sim, actor), 1, 1, peers)
	if not spec.is_empty():
		spec.hint = "你可以交给其他角色一张牌，然后失去体力"
	return spec


static func _finish_kurou(sim, f: Dictionary, actor: int, peer: int, id: int) -> void:
	f.step = "ku_loss"
	f.amount = 2 if sim._cards[id].type in ["tao", "jiu"] else 1
	Ledger.skill(sim, actor, KU)
	Ledger.give(sim, actor, peer, id, KU)


static func _pay_xiayuan(sim, actor: int, f: Dictionary, payment: Array, grouped: bool) -> void:
	sim._players[actor].b12_xia_round = sim._round
	Ledger.skill(sim, actor, XIA)
	f.step = "xia_restore"
	if grouped:
		sim._native_move_begin()
	for cost: int in payment:
		sim._discard_held(actor, cost, XIA)
	if grouped:
		sim._native_move_end()


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	var chooser := owner
	var optional := true
	var opts: Array[Dictionary] = []
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	match String(f.step):
		"ke_pay":
			if _ke_open(sim, owner, "ke_drop"):
				for id: int in sim._players[owner].hand:
					opts.append(Ledger.op(sim, f, "discard", id))
			if _ke_open(sim, owner, "ke_hp"):
				opts.append(_label(Ledger.op(sim, f, "ke_hp"), "流失1点体力 · 获得2点护甲"))
		"ke_shield", "xia_restore":
			sim._frames.pop_back()
			if sim._present(target):
				Shi._shield(sim, target, int(f.shield), String(f.effect))
			return
		"ku_gift", "yue_gift", "ju_cards":
			chooser = target if f.step == "yue_gift" else owner
			if sim._present(chooser) and (f.step != "ku_gift" or not sim._native_109_skill_cast_rules()):
				var selected: Array = f.get("selected", [])
				if selected.size() < 2:
					for id: int in Ledger.he(sim, chooser):
						if not selected.has(id):
							opts.append(Ledger.op(sim, f, "select" if f.step != "yue_gift" else "give", id))
				if f.step == "ju_cards":
					opts.append(_label(Ledger.op(sim, f, "commit"), "翻面并确认弃牌"))
		"yue_peer", "ku_peer", "wei_peer":
			var peers := _wei_peers(sim, owner) if f.step == "wei_peer" else Ledger.seats(sim, owner, false)
			for peer: int in peers:
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"ku_loss":
			sim._frames.pop_back()
			CV.lose_hp(sim, owner, int(f.amount), KU)
			return
		"duo_offer":
			opts.append(Ledger.op(sim, f, "invoke", -1, target))
		DUO_PICK:
			# UISelCardDlg sends the same anonymous hand receipt for every
			# back. The chosen card is resolved by the engine, not the slot.
			optional = false
			if sim._present(target) and not sim._players[target].hand.is_empty():
				opts.append(Ledger.op(sim, f, "hidden", -1, target))
		"xia_pay":
			if not sim._native_108_skill_cast_rules():
				for id: int in sim._players[owner].hand:
					if not f.selected.has(id):
						opts.append(Ledger.op(sim, f, "discard", id))
		"ju_hurt":
			opts.append(_label(Ledger.op(sim, f, "ju_up"), "翻回正面"))
			opts.append(_label(Ledger.op(sim, f, "ju_shield"), "获得1点护甲"))
		"wei_pick":
			optional = false
			if sim._present(target):
				for id: int in sim._players[target].hand:
					var face: Dictionary = sim._public_card(id)
					var opt := Ledger.op(sim, f, "wei_take", -1, target)
					opt.private_card = id
					opt.id += ":%d" % id
					opt.label = "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]
					opts.append(opt)
	Ledger.ask(sim, f, chooser, opts, optional, ASK)
	if not sim._choice.is_empty() and f.has("selected"):
		sim._choice.selected_cards = f.selected.duplicate()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	var owner := int(f.source)
	var target := int(f.target)
	var id := int(op.card)
	match String(f.step):
		"ke_pay":
			if op.action == "ke_hp":
				_use(sim, actor, "ke_hp", false)
				Ledger.skill(sim, actor, KE)
				f.step = "ke_shield"
				f.target = actor
				f.shield = 2
				CV.lose_hp(sim, actor, 1, KE)
			else:
				_use(sim, actor, "ke_drop", false)
				Ledger.skill(sim, actor, KE)
				f.step = "ke_shield"
				f.target = actor
				f.shield = 1
				sim._discard_held(actor, id, KE)
		"duo_offer":
			var native_pick: bool = sim._native_101_skill_cast_rules()
			if not native_pick:
				sim._frames.pop_back()
			Ledger.skill(sim, owner, DUO)
			Shi._shield(sim, owner, -1, DUO)
			f.card_use.b12_armor_base = bool(f.card_use.ignore_armor)
			f.card_use.ignore_armor = true
			var stamp: Dictionary = sim._hero_turn.get("b12_duo_quota", {})
			if int(stamp.get("phase", -1)) != _phase(sim):
				stamp = {"phase": _phase(sim)}
				sim._hero_turn.b12_duo_quota = stamp
			stamp[owner] = int(stamp.get(owner, 0)) + 1
			if native_pick:
				# Pay before opening the mandatory native effect request. With
				# an empty target hand there is no request to open at all.
				f.step = DUO_PICK
				return
			var h: Array = sim._players[target].hand
			if not h.is_empty():
				_take_hand(sim, owner, target, int(h[sim._rng.pick(h.size())]), DUO)
		DUO_PICK:
			sim._frames.pop_back()
			if sim._present(target):
				var h: Array = sim._players[target].hand
				if not h.is_empty():
					_take_hand(sim, owner, target, int(h[sim._rng.pick(h.size())]), DUO)
		"xia_pay":
			if sim._native_108_skill_cast_rules():
				if op.action == MaterialEdit.COMMIT:
					_pay_xiayuan(sim, actor, f, op.materials, true)
			else:
				f.selected.append(id)
				if f.selected.size() == 2:
					_pay_xiayuan(sim, actor, f, f.selected, false)
		"yue_peer":
			f.target = int(op.target)
			f.step = "yue_gift"
			Ledger.skill(sim, owner, YUE)
			Shi._shield(sim, int(f.target), 1, YUE)
		"yue_gift":
			sim._frames.pop_back()
			Ledger.give(sim, target, owner, id, YUE)
		"ku_gift":
			if sim._native_109_skill_cast_rules():
				if op.action == MaterialEdit.COMMIT:
					_finish_kurou(sim, f, owner, int(op.target), int(op.materials[0]))
			else:
				f.card = id
				f.step = "ku_peer"
		"ku_peer":
			_finish_kurou(sim, f, owner, int(op.target), int(f.card))
		"ju_cards":
			if op.action == "select":
				f.selected.append(id)
			else:
				sim._frames.pop_back()
				_use(sim, actor, JU)
				_flip(sim, actor, true)
				for cost: int in f.selected:
					sim._discard_held(actor, cost, JU)
				Shi._shield(sim, actor, f.selected.size(), JU)
		"ju_hurt":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, JU)
			if op.action == "ju_up":
				_flip(sim, actor, false)
			else:
				Shi._shield(sim, actor, 1, JU)
		"wei_peer":
			f.target = int(op.target)
			f.step = "wei_pick"
			_use(sim, actor, WEI)
			Shi._shield(sim, actor, -1, WEI)
		"wei_pick":
			sim._frames.pop_back()
			_take_hand(sim, owner, target, int(op.private_card), WEI)
