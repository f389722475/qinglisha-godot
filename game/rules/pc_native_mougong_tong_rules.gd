extends RefCounted
## Native PC 4.6.1.0: MingXuan, XianChouNew, LueYing1054 and YingWu.
## 瞑眩 first distributes real cards, then resolves each recipient in turn order.
## 陷仇 tracks the exact nested Slash; its reward is never triggered by another hit.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Bluff := preload("res://rules/pc_native_guhuo_rules.gd")
const Zhang := preload("res://rules/pc_native_shi_zhangyan_rules.gd")
const FRAME := "pc_native_mougong_tong"
const ASK := "pc_native_mougong_tong_choice"
const MING := "mou_mingxuan"
const XIAN := "mou_xianchou"
const LUE := "mou_lueying"
const YING := "mou_yingwu"


static func project(p: Dictionary, state: Dictionary) -> void:
	var count := int(p.get("b10_chui", 0))
	if count > 0:
		state.chui = count
	if not p.get("b10_mx_record", []).is_empty():
		state.mingxuan_record = p.b10_mx_record.duplicate()


static func play_open(sim, actor: int) -> bool:
	var phase := int(sim._v5_state.get("b9_phase", 0))
	if int(sim._hero_turn.get("b10_mx_started", -1)) == phase:
		return false
	sim._hero_turn.b10_mx_started = phase
	var p: Dictionary = sim._players[actor]
	if not sim._has_skill(actor, MING) or p.hand.is_empty():
		return false
	var record: Array = p.get("b10_mx_record", [])
	var peers := Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return not record.has(seat))
	if peers.is_empty():
		return false
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": MING,
		"step": "mx_choose", "peers": peers, "picked": [], "suits": [], "cursor": 0})
	Ledger.skill(sim, actor, MING)
	return true


static func _distribute(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var receivers: Array = f.peers.duplicate()
	sim._rng.shuffle(receivers)
	receivers.resize(f.picked.size())
	f.recipients = Ledger.seats(sim, sim._active, true).filter(func(peer: int) -> bool: return peer in receivers)
	for id: int in f.picked:
		sim._take(owner, id, false)
	for index in receivers.size():
		var peer := int(receivers[index])
		sim._gain_hand(peer, int(f.picked[index]))
		sim._emit("skill_given", {"actor": owner, "target": peer, "skill": MING, "amount": 1})
	f.step = "mx_reply"


static func _can_slash(sim, actor: int, target: int, ignore_range: bool) -> bool:
	return (sim._present(actor) and sim._present(target) and not sim._native_no_more_uses(actor)
		and not sim._native_sha_forbidden(actor) and not sim._native_blocked_target(target, "sha")
		and sim._native_target_allowed(actor, target, "sha")
		and (ignore_range or sim._sha_in_range(actor, target, sim._equipment(actor, "weapon"))))


static func _mx_options(sim, opts: Array[Dictionary], actor: int, target: int) -> void:
	if not _can_slash(sim, actor, target, true):
		return
	for original in sim._responses(actor, "sha", true, target):
		var op: Dictionary = original.duplicate(true)
		var id := int(op.card)
		var skill := String(op.skill)
		var weapon: String = sim._equipment(actor, "weapon") if int(sim._players[actor].weapon) != id or id < 0 else ""
		var spent_mount: bool = id >= 0 and int(sim._players[actor].offensive_mount) == id
		var long_range: bool = id >= 0 and sim._native_sha_range_exempt(actor, id, skill)
		var rank_range: int = 0 if id < 0 else sim._native_sha_rank_range(actor, id)
		var black: bool = id >= 0 and not C.is_red(Wu.suit(sim, actor, id))
		if not sim._sha_in_range(actor, target, weapon, spent_mount, false, long_range, rank_range):
			continue
		if not sim._native_target_allowed(actor, target, "sha", black):
			continue
		op.target = target
		if op.action != Bluff.RESPONSE:
			op.action = "use_sha"
		op.id += ":mx:%d" % target
		opts.append(op)
	if sim._sha_in_range(actor, target, sim._equipment(actor, "weapon")):
		Gear.append_spear(sim, opts, actor)


static func _mx_slash(sim, f: Dictionary, actor: int, cards: Array, skill: String, nature := "") -> void:
	var owner := int(f.source)
	var record: Array = sim._players[owner].get("b10_mx_record", [])
	record.append(actor)
	sim._players[owner].b10_mx_record = record
	sim._emit("skill_mark", {"actor": owner, "target": actor, "skill": MING, "amount": 1})
	f.cursor += 1
	f.step = "mx_reply"
	Gear.begin_sha(sim, actor, owner, cards, skill, false, [], false, 0, nature)


static func after_damage(sim, hit: Dictionary) -> bool:
	var owner := int(hit.target)
	var source := int(hit.source)
	if (hit.get("b10_xian_asked", false) or source < 0 or source == owner
			or not sim._present(owner) or not sim._present(source) or not sim._has_skill(owner, XIAN)):
		return false
	hit.b10_xian_asked = true
	var peers := Ledger.seats(sim, owner, false).filter(func(peer: int) -> bool: return peer != source)
	if peers.is_empty():
		return false
	sim._new_frame(FRAME, {"source": owner, "target": source, "effect": XIAN, "step": "xian_peer", "peers": peers})
	return true


static func mark_damage(sim, hit: Dictionary) -> void:
	var card := int(hit.get("b10_xian_card", -1))
	if card < 0:
		return
	for frame: Dictionary in sim._frames:
		if int(frame.id) == card:
			frame.b10_xian_hit = true
			return


static func _tactic(effect: String) -> bool:
	return C.definition(effect).get("kind", "") == "trick" and not effect in Zhang.DAMAGE


static func track_targets(sim, f: Dictionary, peers: Array) -> void:
	if f.get("b10_chui_checked", false) or f.get("delay_resolution", false):
		return
	var actor := int(f.source)
	if actor != sim._active or sim._phase != "play" or not sim._present(actor) or peers.is_empty():
		return
	var effect := String(f.effect)
	var key := ""
	if f.step == "sha_guard" and effect == "sha" and sim._has_skill(actor, LUE):
		key = LUE
	elif f.step == "start" and _tactic(effect) and sim._has_skill(actor, YING) and sim._has_skill(actor, LUE):
		key = YING
	if key.is_empty():
		return
	f.b10_chui_checked = true
	var targets: Array = peers if key == YING else peers.filter(func(peer: int) -> bool: return peer != actor)
	var phase := int(sim._v5_state.get("b9_phase", 0))
	var counts: Dictionary = sim._hero_turn.get("b10_chui_counts", {})
	if int(counts.get("phase", -1)) != phase:
		counts = {"phase": phase}
		sim._hero_turn.b10_chui_counts = counts
	var count := clampi(targets.size(), 0, maxi(0, 2 - int(counts.get(key, 0))))
	if count == 0:
		return
	counts[key] = int(counts.get(key, 0)) + count
	var p: Dictionary = sim._players[actor]
	p.b10_chui = int(p.get("b10_chui", 0)) + count
	sim._emit("skill_mark", {"actor": actor, "skill": key, "mark": "chui", "amount": count})


static func after_card(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		return
	if f.get("b10_xian_hit", false):
		sim._draw(actor, 1)
		var owner := int(f.b10_xian_owner)
		if sim._present(owner):
			sim._heal(owner, owner, XIAN)
	var p: Dictionary = sim._players[actor]
	if f.get("delay_resolution", false) or int(p.get("b10_chui", 0)) < 2:
		return
	var effect := String(f.effect)
	var key := LUE if effect == "sha" else (YING if _tactic(effect) else "")
	if key.is_empty() or not sim._has_skill(actor, key):
		return
	p.b10_chui -= 2
	sim._emit("skill_mark", {"actor": actor, "skill": key, "mark": "chui", "amount": -2})
	sim._draw(actor, 1)
	if not sim._native_no_more_uses(actor):
		sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": key,
			"step": "chui_peer"})


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var chooser := owner
	var target := int(f.target)
	var options: Array[Dictionary] = []
	var optional := false
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	match String(f.step):
		"mx_choose":
			if f.picked.size() < f.peers.size():
				for id: int in sim._players[owner].hand:
					if not f.suits.has(Wu.suit(sim, owner, id)):
						options.append(Ledger.op(sim, f, "select", id))
			if not f.picked.is_empty():
				options.append(Ledger.op(sim, f, "commit"))
		"mx_reply":
			while f.cursor < f.recipients.size() and not sim._present(int(f.recipients[f.cursor])):
				f.cursor += 1
			if f.cursor == f.recipients.size():
				sim._frames.pop_back()
				return
			chooser = int(f.recipients[f.cursor])
			f.target = owner
			_mx_options(sim, options, chooser, owner)
			for id: int in Ledger.he(sim, chooser):
				options.append(Ledger.op(sim, f, "give", id, owner))
			if options.is_empty():
				f.cursor += 1
				return
		"mx_spear":
			chooser = int(f.recipients[f.cursor])
			for id: int in Gear._spear_materials(sim, chooser):
				if not f.spear.has(id):
					options.append(Ledger.op(sim, f, "select", id, owner))
			optional = true
		"xian_peer":
			for peer: int in f.peers:
				options.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			optional = true
		"xian_pay":
			chooser = int(f.helper)
			if _can_slash(sim, chooser, target, true):
				for id: int in Ledger.he(sim, chooser):
					options.append(Ledger.op(sim, f, "discard", id, target))
			optional = true
		"xian_slash":
			sim._frames.pop_back()
			var helper := int(f.helper)
			if _can_slash(sim, helper, target, true):
				Gear.begin_sha(sim, helper, target, [], XIAN, false, [], false, 0, "", -1, {"b10_xian_owner": owner})
			return
		"chui_peer":
			for peer: int in Ledger.seats(sim, owner, false):
				if (f.effect == LUE and sim._can_dismantle(sim._players[peer])
						and not sim._native_blocked_target(peer, "guohe")
						and sim._native_target_allowed(owner, peer, "guohe")) or (
						f.effect == YING and _can_slash(sim, owner, peer, false)):
					options.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			optional = true
	Ledger.ask(sim, f, chooser, options, optional, ASK)
	if not sim._choice.is_empty():
		if f.step == "mx_choose":
			sim._choice.selected_cards = f.picked.duplicate()
			sim._choice.amount = mini(4, f.peers.size())
		elif f.step == "mx_spear":
			sim._choice.selected_cards = f.spear.duplicate()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		if f.step == "mx_spear":
			f.step = "mx_reply"
		else:
			sim._frames.pop_back()
		return
	var owner := int(f.source)
	var target := int(f.target)
	match String(f.step):
		"mx_choose":
			if op.action == "commit":
				_distribute(sim, f)
			else:
				f.picked.append(int(op.card))
				f.suits.append(Wu.suit(sim, actor, int(op.card)))
		"mx_reply":
			if op.action == "give":
				f.cursor += 1
				Ledger.give(sim, actor, owner, int(op.card), MING)
				sim._draw(owner, 1)
			elif op.action == "spear":
				f.spear = []
				f.step = "mx_spear"
			else:
				_mx_slash(sim, f, actor, op.get("materials", [int(op.card)]), String(op.skill), String(op.get("nature", "")))
		"mx_spear":
			f.spear.append(int(op.card))
			if f.spear.size() == 2:
				_mx_slash(sim, f, actor, f.spear, "zhangba")
		"xian_peer":
			f.helper = int(op.target)
			f.step = "xian_pay"
		"xian_pay":
			f.step = "xian_slash"
			Ledger.skill(sim, owner, XIAN)
			sim._discard_held(actor, int(op.card), XIAN)
		"chui_peer":
			sim._frames.pop_back()
			if f.effect == LUE:
				sim._native_virtual_trick(owner, "guohe", [int(op.target)], [], LUE)
			else:
				Gear.begin_sha(sim, owner, int(op.target), [], YING, false, [])
