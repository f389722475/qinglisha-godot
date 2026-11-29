extends RefCounted
## PC 4.6.1.0: MouGongQi 1260, MouJieFan 1261, MouLieGong1049.
## Color, recorded suits and the Fangzhu ban all meet at the actual response window.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wei := preload("res://rules/pc_native_mougong_caopi_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_mougong_archer"
const ASK := "pc_native_mougong_archer_choice"
const PLAY := "pc_native_mougong_jiefan"
const GONG := "mou_gongqi"
const JIE := "mou_jiefan"
const LIE := "mou_liegong"
const REPLIES := ["counter", "dodge", "duel", "aoe_sha", "collateral_sha", "sp_respond", "blade_retry"]


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func play_open(sim, actor: int) -> bool:
	if int(sim._hero_turn.get("b11_gong_open", -1)) == _phase(sim):
		return false
	sim._hero_turn.b11_gong_open = _phase(sim)
	if not sim._has_skill(actor, GONG) or Ledger.he(sim, actor).is_empty():
		return false
	sim._new_frame(FRAME, {"source": actor, "target": actor, "effect": GONG, "step": "gong_pay"})
	return true


static func reach_bonus(sim, actor: int) -> int:
	return 4 if sim._has_skill(actor, GONG) else 0


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, JIE) or int(sim._hero_turn.used.get(JIE, -1)) == _phase(sim):
		return
	if not sim._native_105_skill_cast_rules():
		opts.append(sim._opt(PLAY, -1, -1, JIE, JIE))
		return
	# MouJieFan:150–170,246–247. Standard Army uses the incoming
	# reach count for both effects. A target with no incoming reach is
	# ineligible; the caster is legal when someone can reach them.
	for target: int in Ledger.seats(sim, actor):
		if not _reachers(sim, target).is_empty():
			opts.append(sim._opt(PLAY, -1, target, JIE, JIE))


static func start_play(sim, actor: int, target := -1) -> void:
	if not sim._native_105_skill_cast_rules():
		sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": JIE, "step": "jie_peer"})
		return
	if target < 0 or target >= sim._seat_count or not sim._present(target):
		return
	var peers := _reachers(sim, target)
	if peers.is_empty():
		return
	sim._new_frame(FRAME, {"source": actor, "target": target, "effect": JIE,
		"step": "jie_choice", "peers": peers, "cursor": 0})
	_begin_jiefan(sim, actor)


static func _begin_jiefan(sim, actor: int) -> void:
	sim._hero_turn.used[JIE] = _phase(sim)
	Ledger.skill(sim, actor, JIE)


static func locked(p: Dictionary, key: String) -> bool:
	return key == JIE and p.get("b11_jie_locked", false)


static func killed(sim, attacker: int) -> void:
	if attacker >= 0 and sim._players[attacker].get("b11_jie_locked", false):
		sim._players[attacker].erase("b11_jie_locked")
		sim._emit("skill_status", {"actor": attacker, "skill": JIE, "status": "backwater", "active": false})


static func _reachers(sim, target: int) -> Array[int]:
	return Ledger.seats(sim, sim._active).filter(func(seat: int) -> bool:
		return seat != target and sim._native_attack_contains(seat,target,sim._distance(seat, target) <= sim._attack_reach(seat, sim._equipment(seat, "weapon"))))


static func _end_jiefan(sim, f: Dictionary) -> void:
	sim._frames.pop_back()
	var target := int(f.target)
	if f.get("draw_after", false) and sim._present(target):
		sim._draw(target, _reachers(sim, target).size())
	if f.get("backwater", false) and sim._present(int(f.source)):
		sim._players[int(f.source)].b11_jie_locked = true
		sim._emit("skill_status", {"actor": f.source, "skill": JIE, "status": "backwater", "active": true})


static func _reply_origin(sim, kind: String, context: Dictionary) -> Dictionary:
	if kind not in REPLIES and not (kind == "pc_lord_reply" and context.get("original") in REPLIES):
		return {}
	if context.get("kind") == "card":
		return context
	# Duel presents the alternating opponent to the UI, while the card
	# resolver retains the actual caster. Hujia/Jijiang retain the same root.
	for i in range(sim._frames.size() - 1, -1, -1):
		var f: Dictionary = sim._frames[i]
		if f.kind == "card":
			return f
	return {}


static func filter_reply(sim, kind: String, actor: int, opts: Array[Dictionary], context: Dictionary) -> Array[Dictionary]:
	var root := _reply_origin(sim, kind, context)
	if root.is_empty():
		return opts
	if root.get("b12_zha_unanswered", false):
		return opts.filter(func(op: Dictionary) -> bool: return op.action == "pass")
	var source := int(root.source)
	if kind == "counter":
		source = int(root.get("b11_last_counter", source))
	if actor == source:
		return opts
	var ban := Wei.response_forbidden(sim._players[actor])
	var color := -1
	if (source >= 0 and sim._phase == "play" and sim._active == source and sim._has_skill(source, GONG)
			and int(sim._hero_turn.get("b11_gong_phase", -1)) == _phase(sim)):
		color = int(sim._hero_turn.get("b11_gong_red", -1))
	var banned_suits: Array = root.get("b11_lie_reply_suits", [])
	if sim._native_batch03() and int(root.get("b89_block_target", -1)) == actor:
		banned_suits = banned_suits + root.get("b89_block_suits", [])
	if not ban and color == -1 and banned_suits.is_empty():
		return opts
	return opts.filter(func(op: Dictionary) -> bool:
		if op.action == "pass":
			return true
		if ban:
			return false
		var id := int(op.card)
		# Generated responses (armor, conversion, loan initiation) have no
		# physical face of their own. A loan's actual answers are checked here too.
		if id < 0:
			return true
		var suit := Wu.suit(sim, actor, id)
		if suit in banned_suits:
			return false
		var donor: int = sim._native_use_origin(actor, id)
		var natural := String(op.skill).is_empty()
		return color == -1 or not natural or (
			sim._players[donor].hand.has(id) and int(C.is_red(suit)) == color))


static func normalize_sha(sim, seat: int, nature: String) -> String:
	return "" if sim._has_skill(seat, LIE) and sim._equipment(seat, "weapon").is_empty() else nature


static func normalize_options(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, LIE) or not sim._equipment(actor, "weapon").is_empty():
		return
	for op: Dictionary in opts:
		if op.effective == "sha":
			op.erase("nature")


static func _note_suit(sim, actor: int, suit: String) -> void:
	if actor < 0 or not C.SUITS.has(suit) or not sim._present(actor) or not sim._has_skill(actor, LIE):
		return
	var p: Dictionary = sim._players[actor]
	var suits: Array = p.get("b11_lie_suits", [])
	if suit not in suits:
		suits.append(suit)
		p.b11_lie_suits = suits
		sim._emit("skill_mark", {"actor": actor, "skill": LIE, "mark": "liegong", "suit": suit, "amount": 1})


static func observe_cast(sim, kind: String, event: Dictionary) -> void:
	if kind != "use" and not (kind == "respond" and event.get("card") in ["wuxie", "gz_wuxie"]):
		return
	var face: Dictionary = event.get("shown", {})
	var materials: Array = event.get("materials", [])
	if face.is_empty() and materials.size() == 1:
		face = materials[0]
	_note_suit(sim, int(event.actor), String(face.get("suit", "")))


static func declare(sim, f: Dictionary, peers: Array) -> bool:
	if (f.step != "start" and not (f.effect == "sha" and f.step == "sha_guard")) or f.get("delay_resolution", false):
		return false
	var actor := int(f.source)
	if not f.get("b11_lie_targets_recorded", false):
		f.b11_lie_targets_recorded = true
		var ids: Array = f.get("materials", [int(f.material)])
		if ids.size() == 1 and int(ids[0]) >= 0 and not sim._v5_state.get("guhuo_concealed", {}).has(int(ids[0])):
			var suit := Wu.suit(sim, actor, int(ids[0]))
			for seat: int in peers:
				if actor != seat:
					_note_suit(sim, seat, suit)
	if (f.effect != "sha" or f.step != "sha_guard" or peers.size() != 1 or f.get("b11_lie_asked", false)
			or not sim._has_skill(actor, LIE) or not sim._present(actor) or not sim._present(int(f.target))):
		return false
	f.b11_lie_asked = true
	var suits: Array = sim._players[actor].get("b11_lie_suits", [])
	if suits.is_empty():
		return false
	sim._new_frame(FRAME, {"source": actor, "target": int(f.target), "effect": LIE, "step": "lie_offer", "card_use": f})
	return true


static func _liegong(sim, actor: int, f: Dictionary) -> void:
	var suits: Array = sim._players[actor].get("b11_lie_suits", []).duplicate()
	var ids: Array[int] = []
	var cards: Array[Dictionary] = []
	for _i in range(maxi(0, suits.size() - 1)):
		var id: int = sim._pop_draw()
		if id < 0:
			break
		ids.append(id)
		sim._ordering.append(id)
		var face: Dictionary = sim._public_card(id)
		cards.append(face)
		if face.suit in suits:
			f.base_damage = int(f.get("base_damage", 1)) + 1
	f.b11_lie_reply_suits = suits
	f.b11_lie_shown = ids
	Ledger.skill(sim, actor, LIE)
	if not cards.is_empty():
		sim._emit("cards_revealed", {"actor": actor, "skill": LIE, "cards": cards, "zone": "deck"})


static func finish_card(sim, f: Dictionary) -> void:
	if not f.has("b11_lie_reply_suits"):
		return
	for id: int in f.b11_lie_shown:
		sim._discard_ordered(id, false)
	var actor := int(f.source)
	var p: Dictionary = sim._players[actor]
	var old: Array = p.get("b11_lie_suits", [])
	p.erase("b11_lie_suits")
	if not old.is_empty():
		sim._emit("skill_mark", {"actor": actor, "skill": LIE, "mark": "liegong", "amount": -old.size()})


static func project(p: Dictionary, state: Dictionary) -> void:
	if p.get("b11_jie_locked", false):
		state.jiefan_locked = true
	if not p.get("b11_lie_suits", []).is_empty():
		state.liegong_suits = p.b11_lie_suits.duplicate()


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	var chooser := owner
	var optional := false
	var opts: Array[Dictionary] = []
	match String(f.step):
		"gong_pay":
			for id: int in Ledger.he(sim, owner):
				opts.append(Ledger.op(sim, f, "discard", id))
			optional = true
		"jie_peer":
			for seat: int in Ledger.seats(sim, owner):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, seat))
			optional = true
		"jie_choice":
			chooser = target
			for action: String in ["jie_strip", "jie_draw", "jie_backwater"]:
				var op := Ledger.op(sim, f, action, -1, target)
				op.amount = f.peers.size()
				op.label = {"jie_strip": "令能攻击到你的角色各弃一张牌",
					"jie_draw": "摸%d张牌" % op.amount, "jie_backwater": "背水 · 依次执行两项，解烦失效，直到发动者造成击杀"}.get(action, "")
				opts.append(op)
		"jie_pay":
			while int(f.cursor) < f.peers.size():
				chooser = int(f.peers[f.cursor])
				if sim._present(chooser):
					for id: int in Ledger.he(sim, chooser):
						opts.append(Ledger.op(sim, f, "discard", id))
				if not opts.is_empty():
					break
				f.cursor += 1
			if opts.is_empty():
				_end_jiefan(sim, f)
				return
		"lie_offer":
			opts.append(Ledger.op(sim, f, "invoke", -1, target))
			optional = true
	Ledger.ask(sim, f, chooser, opts, optional, ASK)
	if not sim._choice.is_empty() and f.has("peers"):
		sim._choice.reachers = f.peers.duplicate()


static func apply(sim, actor: int, opt: Dictionary, f: Dictionary) -> void:
	if opt.action == "pass":
		sim._frames.pop_back()
		return
	var owner := int(f.source)
	match String(f.step):
		"gong_pay":
			sim._frames.pop_back()
			sim._hero_turn.b11_gong_phase = _phase(sim)
			sim._hero_turn.b11_gong_red = int(C.is_red(Wu.suit(sim, actor, int(opt.card))))
			Ledger.skill(sim, actor, GONG)
			sim._discard_held(actor, int(opt.card), GONG)
		"jie_peer":
			f.target = int(opt.target)
			f.peers = _reachers(sim, int(f.target))
			f.cursor = 0
			f.step = "jie_choice"
			_begin_jiefan(sim, actor)
		"jie_choice":
			if opt.action == "jie_draw":
				f.draw_after = true
				_end_jiefan(sim, f)
			else:
				f.backwater = opt.action == "jie_backwater"
				f.draw_after = bool(f.backwater)
				f.step = "jie_pay"
		"jie_pay":
			f.cursor += 1
			sim._discard_held(actor, int(opt.card), JIE)
		"lie_offer":
			sim._frames.pop_back()
			_liegong(sim, owner, f.card_use)
