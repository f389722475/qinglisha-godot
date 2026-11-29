extends RefCounted
## PC 4.6.1.0: ZhenWei, LuanZhan, ZhiDao/JiLi, BingZheng/SheYan and
## ZongKui/GuJu/BaiJia/CanShi. Edit the actual declaration before target
## resolution; all effects retain the original user, card ID and use frame.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_sp_targets"
const ASK := "pc_native_sp_targets_choice"
const WEI := "sp_zhenwei"
const LUAN := "sp_luanzhan"
const ZHI := "sp_zhidao"
const JI := "sp_jili_bandit"
const BING := "sp_bingzheng"
const SHE := "sp_sheyan"
const ZONG := "sp_zongkui"
const GU := "sp_guju"
const BAI := "sp_baijia"
const CAN := "sp_canshi_puppet"
const RETURN := "镇卫"


static func _new(sim, owner: int, key: String, stage: String, fields := {}) -> void:
	var f := {"source": owner, "effect": key, "step": stage, "target": -1, "picked": []}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _mark(sim, actor: int) -> int:
	return int(sim._players[actor].get("b73_luan", 0))


static func _set_mark(sim, actor: int, count: int) -> void:
	sim._players[actor].b73_luan = count
	sim._emit("marks_changed", {"actor": actor, "skill": LUAN, "mark": "乱", "count": count})


static func _puppets(sim, owner: int) -> Array:
	return sim._players[owner].get("b73_puppets", [])


static func _puppet_change(sim, owner: int, peer: int, grant: bool) -> void:
	var rows := _puppets(sim, owner)
	if grant and peer not in rows:
		rows.append(peer)
	elif not grant and peer in rows:
		rows.erase(peer)
	else:
		return
	sim._players[owner].b73_puppets = rows
	sim._emit("marks_changed", {"actor": peer, "source": owner, "skill": ZONG, "mark": "傀", "delta": 1 if grant else -1})


static func project(sim, actor: int, p: Dictionary) -> void:
	var puppets: Array[int] = []
	for owner: int in Ledger.seats(sim, actor):
		if actor in _puppets(sim, owner):
			puppets.append(owner)
	if not puppets.is_empty():
		p.puppet_from = puppets
	if _mark(sim, actor) > 0:
		p.luan = _mark(sim, actor)
	var bones := int(sim._players[actor].get("b73_bones", 0))
	if bones > 0:
		p.bone_marks = bones


static func missing_skill(sim, actor: int, key: String) -> bool:
	return key == GU and bool(sim._players[actor].get("b73_baijia", false))


static func _unaligned(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return seat not in _puppets(sim, actor))


static func turn_open(sim, actor: int) -> bool:
	for owner: int in Ledger.seats(sim, actor):
		var p: Dictionary = sim._players[owner]
		if not sim._has_skill(owner, ZONG) or int(p.get("b73_zong_round", -1)) == sim._round:
			continue
		p.b73_zong_round = sim._round
		var candidates := _unaligned(sim, owner)
		if candidates.is_empty():
			continue
		var pool: Array[int] = []
		var lowest := 1000
		for peer: int in candidates:
			var hp := int(sim._players[peer].hp)
			if hp < lowest:
				lowest = hp
				pool.clear()
			if hp == lowest:
				pool.append(peer)
		_new(sim, owner, ZONG, "zong_round", {"peers": pool})
		return true
	var state: Dictionary = sim._players[actor]
	if sim._has_skill(actor, ZONG) and int(state.get("b73_zong_turn", -1)) != sim._turn:
		state.b73_zong_turn = sim._turn
		var pool := _unaligned(sim, actor)
		if not pool.is_empty():
			_new(sim, actor, ZONG, "zong_turn", {"peers": pool})
			return true
	return false


static func prepare(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if (not sim._present(actor) or not sim._has_skill(actor, BAI) or p.get("b73_baijia", false)
			or int(p.get("b73_bones", 0)) < 7):
		return false
	p.b73_baijia = true
	Ledger.skill(sim, actor, BAI)
	p.max_hp += 1
	sim._emit("max_hp", {"actor": actor, "target": actor, "amount": 1, "card": BAI})
	sim._heal(actor, actor, BAI)
	for peer: int in _unaligned(sim, actor):
		_puppet_change(sim, actor, peer, true)
	Turn.add_skill(sim, actor, CAN, BAI)
	sim._emit("skill_lost", {"actor": actor, "skill": GU, "reason": BAI})
	return true


static func target_allowed(sim, actor: int, peer: int) -> bool:
	if peer < 0 or actor < 0 or actor != sim._active or sim._phase != "play":
		return true
	return peer == actor or int(sim._players[actor].get("b73_zhi_lock", -1)) != _epoch(sim)


static func _red(sim, f: Dictionary) -> bool:
	var shown: Variant = f.get("used", {}).get("shown")
	if shown is Dictionary:
		return C.is_red(String(shown.get("suit", "")))
	var ids: Array = f.get("materials", [int(f.get("material", -1))])
	return not ids.is_empty() and ids.all(func(id: int) -> bool: return id >= 0 and C.is_red(Wu.suit(sim, int(f.source), id)))


static func _black(sim, f: Dictionary) -> bool:
	var ids: Array = f.get("materials", [int(f.get("material", -1))])
	return not ids.is_empty() and ids.all(func(id: int) -> bool:
		return id >= 0 and Wu.suit(sim, int(f.source), id) in ["club", "spade"])


static func _kind(card: String) -> String:
	return String(C.definition(card).get("kind", ""))


static func _legal(sim, f: Dictionary, peer: int, waive_range: bool, kind: String) -> bool:
	if not sim._present(peer):
		return false
	var actor := int(f.source)
	var effect := String(f.effect)
	if not sim._native_target_allowed(actor, peer, effect, _black(sim, f)) or sim._native_blocked_target(peer, effect):
		return false
	match effect:
		"sha":
			return sim._sha_in_range(actor, peer, sim._equipment(actor, "weapon"), false, false, waive_range)
		"tao", "jiu", "wuzhong":
			return (actor == peer or kind == JI or kind == WEI) and (effect != "tao" or sim._can_recover(peer))
		"duel", "juedou", "nanman", "wanjian":
			return peer != actor
		"guohe", "shunshou":
			return (peer != actor and not sim._zone_choices(peer, true, actor).is_empty()
				and (effect != "shunshou" or waive_range or sim._native_virtual_snatch_reach(actor, peer)))
		"huogong":
			return not sim._players[peer].hand.is_empty()
		"tiesuo", "wugu":
			return true
		"taoyuan":
			return sim._can_recover(peer)
		"lebu", "bingliang":
			return kind == WEI and sim._can_place_judgment(actor, sim._players[peer], effect, true)
		"jiedao":
			var victim := int(f.get("collateral_victim", -1))
			return (kind == WEI and peer != actor and peer != victim and victim >= 0
				and not sim._equipment(peer, "weapon").is_empty() and sim._sha_in_range(peer, victim, sim._equipment(peer, "weapon")))
	return false


static func _additional(sim, f: Dictionary, key: String) -> Array[int]:
	var owner := int(f.source)
	return Ledger.seats(sim, owner).filter(func(peer: int) -> bool:
		return (peer not in f.b73_targets and _legal(sim, f, peer, key == SHE, key)
			and (key != CAN or peer in _puppets(sim, owner))))


static func _switch_targets(sim, f: Dictionary, rows: Array) -> void:
	var actor := int(f.source)
	var sorted: Array = rows.duplicate()
	sorted.sort_custom(func(a: int, b: int) -> bool: return sim._seat_delta(sim._active, a) < sim._seat_delta(sim._active, b))
	if f.effect == "sha":
		f.sha_targets.assign(sorted)
		if f.has("used") and not sorted.is_empty():
			f.used.target = sorted[0]
			f.used.targets = sorted.duplicate()
		if not sorted.is_empty():
			f.target = sorted[0]
	elif f.has("targets") or sorted.size() > 1:
		f.targets = sorted
		f.target_index = 0
		f.target = -1
		f.b73_group = true
	else:
		f.target = -1 if sorted.is_empty() else int(sorted[0])
	if not rows.is_empty():
		f.b73_final_targets = rows.duplicate()


static func _may_stage(sim, f: Dictionary) -> bool:
	var owner := int(f.source)
	if owner < 0 or f.get("delay_resolution", false):
		return false
	return String(f.effect) == "sha" or _kind(String(f.effect)) in ["basic", "trick", "delayed"]


static func before_targets(sim, f: Dictionary) -> bool:
	if f.get("b73_targets_ready", false) or not _may_stage(sim, f):
		return false
	var owner := int(f.source)
	var type := String(f.effect)
	if not f.has("b73_targets"):
		f.b73_targets = sim._native_declared_targets(f).duplicate()
		f.b73_initial_targets = f.b73_targets.duplicate()
	if f.b73_targets.is_empty():
		f.b73_targets_ready = true
		return false
	var black_trick := _kind(type) == "trick" and _black(sim, f)
	var luan_use: bool = (type == "sha" or black_trick) and sim._has_skill(owner, LUAN)
	if luan_use and _mark(sim, owner) > 0 and not f.get("b73_luan_offered", false):
		f.b73_luan_offered = true
		var legal := _additional(sim, f, LUAN)
		if not legal.is_empty():
			_new(sim, owner, LUAN, "append", {"card_frame": f, "peers": legal, "max": _mark(sim, owner)})
			return true
	var copyable := _kind(type) in ["basic", "trick"]
	if f.b73_targets.size() == 1 and copyable and sim._has_skill(owner, CAN) and not f.get("b73_canshi_out", false):
		f.b73_canshi_out = true
		var legal := _additional(sim, f, CAN)
		if not legal.is_empty():
			_new(sim, owner, CAN, "append", {"card_frame": f, "peers": legal, "max": legal.size()})
			return true
	if copyable and not f.get("b73_jili_scanned", false):
		f.b73_jili_scanned = true
		if _red(sim, f):
			for peer: int in Ledger.seats(sim, sim._active):
				if peer != owner and peer not in f.b73_targets and sim._has_skill(peer, JI) and _legal(sim, f, peer, true, JI):
					if f.b73_targets.any(func(target: int) -> bool: return sim._distance(target, peer) == 1):
						f.b73_targets.append(peer)
						Ledger.skill(sim, peer, JI)
						sim._emit("target_added", {"actor": owner, "target": peer, "skill": JI, "card": type})
	if _kind(type) == "trick":
		var seen: Array = f.get("b73_she_seen", [])
		for actor: int in f.b73_targets:
			if actor in seen or not sim._present(actor) or not sim._has_skill(actor, SHE):
				continue
			seen.append(actor)
			f.b73_she_seen = seen
			var extra := _additional(sim, f, SHE)
			if not extra.is_empty() or f.b73_targets.size() > 1:
				_new(sim, actor, SHE, "she_edit", {"card_frame": f, "peers": extra})
				return true
	if f.b73_targets.size() == 1:
		var target := int(f.b73_targets[0])
		if not f.get("b73_canshi_in", false) and owner != target and copyable and sim._present(target) and sim._has_skill(target, CAN) and owner in _puppets(sim, target):
			f.b73_canshi_in = true
			_new(sim, target, CAN, "can_cancel", {"card_frame": f, "target": owner})
			return true
		if type == "sha" or (_kind(type) in ["trick", "delayed"] and _black(sim, f)):
			var seen: Array = f.get("b73_guard_seen", [])
			for guard: int in Ledger.seats(sim, sim._active):
				if (guard == target or guard in seen or sim._players[guard].hp <= sim._players[target].hp
						or not sim._has_skill(guard, WEI) or sim._native_sp_discard_cards(guard, Ledger.he(sim, guard)).is_empty()):
					continue
				seen.append(guard)
				f.b73_guard_seen = seen
				_new(sim, guard, WEI, "wei_cost", {"card_frame": f, "target": target})
				return true
	if luan_use and (_mark(sim, owner) > f.b73_targets.size()):
		Ledger.skill(sim, owner, LUAN)
		_set_mark(sim, owner, 0)
	if f.b73_targets != f.b73_initial_targets:
		_switch_targets(sim, f, f.b73_targets)
	f.b73_targets_ready = true
	return false


static func finish_subtarget(sim, f: Dictionary) -> bool:
	if not f.get("b73_group", false) or f.step != "finish" or not f.has("targets"):
		return false
	var effect := String(f.effect)
	if (effect == "wugu" and sim._harvest.is_empty()) or (effect == "juedou" and not sim._present(int(f.source))):
		return false
	if f.get("b22_whole_cancel", false):
		return false
	if int(f.target_index) < f.targets.size():
		f.step = "next_target"
		return true
	return false


static func canceled(sim, f: Dictionary) -> bool:
	if not f.has("b73_all_canceled"):
		return false
	var reason := String(f.b73_all_canceled)
	if reason == WEI and not f.get("b73_parked", false):
		var actor := int(f.source)
		f.b73_parked = true
		var rows := Ledger.pile(sim, actor, RETURN)
		var n := 0
		for id: int in f.get("materials", [int(f.material)]):
			if id in sim._ordering:
				sim._ordering.erase(id)
				rows.append(id)
				n += 1
		if n > 0:
			Ledger._assign(sim, actor, RETURN, rows)
			Ledger.pile_changed(sim, false)
			sim._emit("general_store", {"actor": actor, "skill": WEI, "pile": RETURN, "amount": n})
	f.step = "finish"
	sim._finish_card_use(f)
	return true


static func end_tail(sim) -> bool:
	for owner: int in Ledger.seats(sim, sim._active):
		var ids := Ledger.pile(sim, owner, RETURN)
		if not ids.is_empty():
			Ledger._redeem(sim, owner, RETURN, ids.duplicate(), owner)
			return true
	return false


static func _bing_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor).filter(func(peer: int) -> bool:
		return sim._players[peer].hand.size() != int(sim._players[peer].hp))


static func wants_play_end(sim, actor: int) -> bool:
	return sim._has_skill(actor, BING)


static func play_end(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, BING) or _bing_peers(sim, actor).is_empty()
			or int(sim._hero_turn.get("b73_bing_end", -1)) == _epoch(sim)):
		return false
	sim._hero_turn.b73_bing_end = _epoch(sim)
	_new(sim, actor, BING, "bing_peer")
	return true


static func after_damage(sim, f: Dictionary) -> bool:
	var owner := int(f.source)
	var target := int(f.target)
	if owner >= 0 and sim._present(owner) and sim._has_skill(owner, LUAN) and not f.get("b73_luan_hit", false):
		f.b73_luan_hit = true
		Ledger.skill(sim, owner, LUAN)
		_set_mark(sim, owner, _mark(sim, owner) + 1)
	var gu_seen: Array = f.get("b73_gu_seen", [])
	for by: int in Ledger.seats(sim, sim._active):
		if by not in gu_seen and target in _puppets(sim, by) and sim._has_skill(by, GU):
			gu_seen.append(by)
			f.b73_gu_seen = gu_seen
			var state: Dictionary = sim._players[by]
			state.b73_bones = int(state.get("b73_bones", 0)) + 1
			Ledger.skill(sim, by, GU)
			sim._draw(by, 1)
	if (owner < 0 or owner != sim._active or owner == target or sim._phase != "play"
			or not sim._present(owner) or not sim._has_skill(owner, ZHI)):
		return false
	var actor: Dictionary = sim._players[owner]
	if int(actor.get("b73_first_hit", -1)) == _epoch(sim):
		return false
	actor.b73_first_hit = _epoch(sim)
	if not sim._present(target) or sim._zone_choices(target, true, owner).is_empty():
		return false
	actor.b73_zhi_lock = _epoch(sim)
	Ledger.skill(sim, owner, ZHI)
	_new(sim, owner, ZHI, "zhi_take", {"target": target, "zones": ["hand", "equip", "judgment"]})
	return true


static func _opt(sim, f: Dictionary, action: String, label: String, id := -1, peer := -1) -> Dictionary:
	var r := Ledger.op(sim, f, action, id, peer)
	r.label = label
	return r


static func _card(sim, f: Dictionary, action: String, id: int) -> Dictionary:
	var r := _opt(sim, f, action, C.card_name(sim._cards[id].type, sim._cards[id].get("nature", "")), id)
	r.direct_material = true
	return r


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	if not sim._present(actor) or (peer >= 0 and not sim._present(peer)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"zong_round", "zong_turn", "bing_peer":
			var peers: Array = _bing_peers(sim, actor) if f.step == "bing_peer" else f.peers
			for seat: int in peers:
				opts.append(_opt(sim, f, "sp_tgt_peer", _name(sim, seat), -1, seat))
			_ask(sim, f, actor, opts, f.step != "zong_round", "选择技能目标")
		"bing_effect":
			if not sim._native_sp_discard_cards(peer, sim._players[peer].hand).is_empty():
				opts.append(_opt(sim, f, "sp_tgt_bing_strip", "令其弃置一张手牌", -1, peer))
			opts.append(_opt(sim, f, "sp_tgt_bing_draw", "令其摸一张牌", -1, peer))
			_ask(sim, f, actor, opts, false, "秉正：请选择令其执行的操作")
		"bing_discard", "bing_give":
			var drawer := peer if f.step == "bing_discard" else actor
			var ids: Array = sim._native_sp_discard_cards(peer, sim._players[peer].hand) if f.step == "bing_discard" else Ledger.he(sim, actor)
			for id: int in ids:
				opts.append(_card(sim, f, "sp_tgt_bing_discard" if f.step == "bing_discard" else "sp_tgt_bing_give", id))
			_ask(sim, f, drawer, opts, f.step == "bing_give", "弃置手牌" if f.step == "bing_discard" else "可交给对方一张牌")
		"bing_check":
			if int(sim._players[peer].hp) != sim._players[peer].hand.size():
				sim._frames.pop_back()
				return
			f.step = "bing_give" if peer != actor else "bing_exit"
			sim._draw(actor, 1)
		"bing_exit":
			sim._frames.pop_back()
		"append":
			for seat: int in f.peers:
				var selected: bool = seat in f.picked
				if selected or f.picked.size() < int(f.max):
					var row := _opt(sim, f, "sp_tgt_pick", ("移除 " if selected else "追加 ") + _name(sim, seat), -1, seat)
					row.selected = selected
					opts.append(row)
			if not f.picked.is_empty():
				opts.append(_opt(sim, f, "sp_tgt_append", "确认追加的目标"))
			_ask(sim, f, actor, opts, true, "可追加最多%d名目标" % f.max)
		"she_edit":
			for seat: int in f.peers:
				opts.append(_opt(sim, f, "sp_tgt_she_add", "追加 " + _name(sim, seat), -1, seat))
			if f.card_frame.b73_targets.size() > 1:
				for seat: int in f.card_frame.b73_targets:
					opts.append(_opt(sim, f, "sp_tgt_she_remove", "移除 " + _name(sim, seat), -1, seat))
			_ask(sim, f, actor, opts, true, "舍宴：可增加或减少一个目标")
		"can_cancel":
			opts.append(_opt(sim, f, "sp_tgt_can_cancel", "取消此牌并移去使用者的傀"))
			_ask(sim, f, actor, opts, true, "蚕食：是否取消此牌？")
		"wei_cost":
			for id: int in sim._native_sp_discard_cards(actor, Ledger.he(sim, actor)):
				opts.append(_card(sim, f, "sp_tgt_wei_cost", id))
			_ask(sim, f, actor, opts, true, "镇卫：可弃置一张牌")
		"wei_mode":
			if _legal(sim, f.card_frame, actor, true, WEI):
				opts.append(_opt(sim, f, "sp_tgt_wei_redirect", "摸一张并把此牌转给自己"))
			opts.append(_opt(sim, f, "sp_tgt_wei_cancel", "令此牌无效，结束后由使用者收回"))
			_ask(sim, f, actor, opts, false, "镇卫：选择结算")
		"zhi_take":
			while not f.zones.is_empty():
				var type := String(f.zones[0])
				for zone: Dictionary in sim._zone_choices(peer, true, actor):
					var area := "hand" if zone.action == "hidden" else "judgment" if zone.action == "remove_judgment" else "equip"
					if area != type:
						continue
					var row := _opt(sim, f, "sp_tgt_zhi_take", "取一张暗手牌" if area == "hand" else C.card_name(zone.effective), int(zone.card), peer)
					row.zone_op = zone
					row.id += ":" + String(zone.id)
					opts.append(row)
				if not opts.is_empty():
					_ask(sim, f, actor, opts, false, "雉盗：依次获得其手牌、装备和判定区各一张")
					return
				f.zones.pop_front()
			sim._frames.pop_back()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var peer := int(op.target)
	var key := String(f.effect)
	var id := int(op.card)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_tgt_peer":
			Ledger.skill(sim, actor, key)
			if key == ZONG:
				sim._frames.pop_back()
				_puppet_change(sim, actor, peer, true)
			else:
				f.target = peer
				f.step = "bing_effect"
		"sp_tgt_bing_draw":
			f.step = "bing_check"
			sim._draw(int(f.target), 1)
		"sp_tgt_bing_strip":
			f.step = "bing_discard"
		"sp_tgt_bing_discard":
			f.step = "bing_check"
			sim._discard_held(actor, id, BING)
		"sp_tgt_bing_give":
			sim._frames.pop_back()
			Ledger.give(sim, actor, int(f.target), id, BING)
		"sp_tgt_pick":
			if peer in f.picked:
				f.picked.erase(peer)
			else:
				f.picked.append(peer)
		"sp_tgt_append":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, key)
			for target: int in f.picked:
				f.card_frame.b73_targets.append(target)
				if key == CAN:
					_puppet_change(sim, actor, target, false)
				sim._emit("target_added", {"actor": actor, "target": target, "card": f.card_frame.effect, "skill": key})
		"sp_tgt_she_add", "sp_tgt_she_remove":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, SHE)
			var adding: bool = op.action == "sp_tgt_she_add"
			if adding:
				f.card_frame.b73_targets.append(peer)
			else:
				f.card_frame.b73_targets.erase(peer)
			sim._emit("target_added" if adding else "target_removed", {"actor": f.card_frame.source, "target": peer, "card": f.card_frame.effect, "skill": SHE})
		"sp_tgt_can_cancel":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, CAN)
			_puppet_change(sim, actor, int(f.target), false)
			f.card_frame.b73_all_canceled = CAN
			sim._emit("card_ineffective", {"actor": f.card_frame.source, "target": actor, "card": f.card_frame.effect, "skill": CAN})
		"sp_tgt_wei_cost":
			f.step = "wei_mode"
			Ledger.skill(sim, actor, WEI)
			sim._discard_held(actor, id, WEI)
		"sp_tgt_wei_redirect", "sp_tgt_wei_cancel":
			sim._frames.pop_back()
			if op.action == "sp_tgt_wei_cancel":
				f.card_frame.b73_all_canceled = WEI
				sim._emit("card_ineffective", {"actor": f.card_frame.source, "target": f.target, "card": f.card_frame.effect, "skill": WEI})
			else:
				f.card_frame.b73_targets = [actor]
				sim._draw(actor, 1)
				sim._emit("target_redirect", {"actor": f.target, "target": actor, "source": f.card_frame.source, "card": f.card_frame.effect, "skill": WEI})
		"sp_tgt_zhi_take":
			f.zones.pop_front()
			sim._snatch_card(actor, int(f.target), op.zone_op, ZHI)
