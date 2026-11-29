extends RefCounted
## Sun Shao: the permanent effects belong to their recipient; temporary doublings
## expire on their giver's next actual play phase, not at a skipped phase/turn.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Stock := preload("res://rules/pc_native_zhi_supplies.gd")
const FRAME := "b5_ordinance"
const ASK := "pc_native_zhi5_ordinance_choice"
const PLAY := "pc_native_zhi5_ordinance_play"
const DING := "zhi_dingyi"
const ZUI := "zhi_zuici"
const FU := "zhi_fubi"
const LABELS := ["摸牌数+1","手牌上限+2","攻击范围+1","脱离濒死时回复1点体力"]
const PC_LABELS := ["摸牌阶段摸牌数+1", "手牌上限+2", "攻击范围+1", "脱离濒死回血"]
const DING_PREFIX := "pc_sun_dingyi:"
const ZUI_PREFIX := "pc_sun_zuici:"
const FU_PREFIX := "pc_sun_fubi:"
## Native default shared 智囊 rule set. Names are choices, not the deck inventory.
const COUNSEL_SPELLS := {"wuzhong": 7, "guohe": 5, "wuxie": 13}

static func bonus(sim, t: int, mode: int) -> int:
	var p: Dictionary = sim._players[t]
	if sim._native_089_skill_cast_rules():
		# DingYi:319–344 (getOwnedEffects) reads the target's public states
		# keyed by source; contributions add, they do not multiply each other.
		var total := 0
		for giver: int in p.get("b5_ding_sources", {}):
			total += _source_count(p, giver, mode)
		return total
	var count: int = p.get("b5_ding_modes", []).count(mode)
	for boost: Dictionary in p.get("b5_ding_boosts", []):
		if mode in boost.modes:count *= 2
	return count


static func _source_count(p: Dictionary, giver: int, mode: int) -> int:
	if mode not in p.get("b5_ding_sources", {}).get(giver, []):
		return 0
	for boost: Dictionary in p.get("b5_ding_boosts", []):
		if int(boost.giver) == giver and mode in boost.modes:
			return 2
	return 1

static func play_open(sim, a: int) -> void:
	var now := F.epoch(sim)
	if sim._hero_turn.get("b5_ding_expiry",-1) == now:return
	sim._hero_turn.b5_ding_expiry = now
	for p: Dictionary in sim._players:
		if p.has("b5_ding_boosts"):
			p.b5_ding_boosts = p.b5_ding_boosts.filter(func(b: Dictionary) -> bool:return b.giver != a or b.epoch == now)

static func rescued(sim, f: Dictionary, t: int) -> bool:
	if f.get("b5_ding_rescued",false):return false
	f.b5_ding_rescued = true
	var n := bonus(sim,t,3)
	if n <= 0:return false
	sim._heal(t,t,DING,n)
	return true

static func project(sim, t: int, state: Dictionary) -> void:
	if not _has_effect(sim, t): return
	var values: Array[int] = []
	for m in 4:values.append(bonus(sim,t,m))
	state.dingyi = values
	if sim._native_089_skill_cast_rules():
		var p: Dictionary = sim._players[t]
		state.dingyi_boosted = not p.get("b5_ding_boosts", []).is_empty()
		var sources: Array = p.b5_ding_sources.keys()
		sources.sort()
		var sources_view: Array[Dictionary] = []
		for giver: int in sources:
			var source_values: Array[int] = []
			for mode in 4: source_values.append(_source_count(p, giver, mode))
			sources_view.append({"source": giver, "values": source_values})
		state.dingyi_sources = sources_view

static func setup(sim) -> bool:
	for a: int in L.seats(sim,sim._lord):
		if not sim._has_skill(a,DING) or sim._players[a].get("b5_ding_setup",false):continue
		sim._players[a].b5_ding_setup = true
		F.start(sim,FRAME,a,DING,"setup_mode",{"selected":[]})
		return true
	return false

static func append_play(sim, a: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(a,FU) and sim._players[a].get("b5_fu_epoch",-1) != F.epoch(sim):
		var o := F.root(sim, PLAY, FU, "辅弼：授予定仪效果或将现有效果翻倍")
		if sim._native_089_skill_cast_rules(): o.pc_sun_fubi_open = true
		opts.append(o)

static func damaged(sim, f: Dictionary) -> bool:
	var a := int(f.target)
	if not sim._present(a) or not sim._has_skill(a,ZUI) or sim._players[a].get("b5_zui_turn",-1) == sim._turn or f.get("b5_zui_offered",false):return false
	f.b5_zui_offered = true
	for t: int in L.seats(sim,a):
		if _has_effect(sim, t):
			F.start(sim,FRAME,a,ZUI,"zuici_peer")
			return true
	return false

static func _has_effect(sim, t: int) -> bool:
	var state: Dictionary = sim._players[t]
	return not state.get("b5_ding_sources", {}).is_empty() if sim._native_089_skill_cast_rules() \
		else not state.get("b5_ding_modes", []).is_empty()


static func _owned(sim, t: int, giver: int) -> Array:
	var state: Dictionary = sim._players[t]
	return state.get("b5_ding_sources", {}).get(giver, []) if sim._native_089_skill_cast_rules() \
		else state.get("b5_ding_modes", [])


static func _grant(sim, a: int, t: int, m: int) -> void:
	if sim._native_089_skill_cast_rules():
		var sources: Dictionary = sim._players[t].get("b5_ding_sources", {})
		var modes: Array = sources.get(a, [])
		if m not in modes: modes.append(m)
		sources[a] = modes
		sim._players[t].b5_ding_sources = sources
		return
	var modes: Array = sim._players[t].get("b5_ding_modes",[])
	modes.append(m)
	sim._players[t].b5_ding_modes = modes


static func _boost(sim, a: int, t: int) -> void:
	var boosts: Array = sim._players[t].get("b5_ding_boosts", [])
	boosts.append({"giver": a, "epoch": F.epoch(sim), "modes": _owned(sim, t, a).duplicate()})
	sim._players[t].b5_ding_boosts = boosts


static func _spend_fu(sim, a: int) -> void:
	sim._players[a].b5_fu_epoch = F.epoch(sim)
	L.skill(sim, a, FU)
	F.close(sim)


static func _resolve_zuici(sim, a: int, t: int, name_key: String) -> void:
	sim._players[a].b5_zui_turn = sim._turn
	L.skill(sim, a, ZUI)
	Stock.take(sim, t, name_key, ZUI)
	sim._players[t].erase("b5_ding_sources" if sim._native_089_skill_cast_rules() else "b5_ding_modes")
	sim._players[t].erase("b5_ding_boosts")
	F.close(sim)


static func _pc_peers(sim, a: int, stage: String) -> Array[int]:
	var seats: Array[int] = []
	for t: int in L.seats(sim, a):
		if stage != "zuici_peer" or _has_effect(sim, t):
			seats.append(t)
	return seats


static func _pc_branches(sim, a: int, t: int) -> Dictionary:
	var owned := _owned(sim, t, a)
	var can_gain := false
	for mode in 4:
		if mode not in owned:
			can_gain = true
			break
	return {"grant": FU_PREFIX + str(t) + ":grant" if can_gain else "",
		"double": FU_PREFIX + str(t) + ":double" if not owned.is_empty() else ""}


static func _pc_rows(d: Dictionary, is_setup: bool) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for mode in 4:
		var id := "local_dingyi:%d" % mode if is_setup else ""
		if not is_setup:
			for op: Dictionary in d.options:
				if op.action == "b5_ding_effect" and int(op.effective) == mode:
					id = String(op.id)
					break
		rows.append({"index": mode + 1, "caption": PC_LABELS[mode], "id": id, "disabled": id.is_empty()})
	return rows


static func project_ui(sim, f: Dictionary, d: Dictionary) -> void:
	if f.kind != FRAME or int(f.source) != int(d.actor) or f.step != d.stage:
		return
	var a := int(d.actor)
	var spec: Dictionary
	match String(f.step):
		"setup_mode":
			spec = {"stage": "dingyi", "rows": _pc_rows(d, true), "targets": _pc_peers(sim, a, f.step),
				"hint": "你已触发定仪，请选择一项并选择任意名角色，令所选角色获得所选效果"}
		"zuici_peer":
			var names: Array[Dictionary] = []
			for op: Dictionary in Stock.names(sim, f, "b5_ding_name"):
				# The local stock counselor catalog has these three spell IDs.
				# No physical card information is used to build this list.
				if COUNSEL_SPELLS.has(op.effective):
					names.append({"spell": COUNSEL_SPELLS[op.effective], "sub_type": 0, "id": String(op.effective)})
			spec = {"stage": "zuici", "targets": _pc_peers(sim, a, f.step), "names": names,
				"hint": "你可发动罪辞，令1名角色获得1张你选择的智囊"}
		"fu_peer":
			var branches := {}
			var seats := _pc_peers(sim, a, f.step)
			for t: int in seats: branches[t] = _pc_branches(sim, a, t)
			spec = {"stage": "fubi", "targets": seats, "branches": branches,
				"hint": "你可发动辅弼，选择1名角色并令其执行一项"}
		"fu_grant":
			spec = {"stage": "fubi_grant", "target": int(f.target), "rows": _pc_rows(d, false),
				"hint": "选择令%s获得的定仪效果" % sim._hero_profile(sim._players[int(f.target)].hero).name}
		_:
			return
	d.pc_sun_shao = spec
	d.hint = spec.hint
	if f.step == "fu_peer":
		# The local selector opens during the same play request's countdown.
		d.pc_play_clock = true
	else:
		d.pc_reply_clock = true


static func handles(id: String) -> bool:
	return id.begins_with(DING_PREFIX) or id.begins_with(ZUI_PREFIX) or id.begins_with(FU_PREFIX)


static func allows_raw(d: Dictionary, o: Dictionary) -> bool:
	if d.stage == "setup_mode":
		return false
	if d.stage in ["fu_peer", "zuici_peer"]:
		return o.action == "pass"
	return true


static func dingyi_id(mode: int, seats: Array[int]) -> String:
	return "%s%d:%s" % [DING_PREFIX, mode, ",".join(seats)]


static func zuici_id(seat: int, name_key: String) -> String:
	return "%s%d:%s" % [ZUI_PREFIX, seat, name_key]


static func checked_choice(sim, f: Dictionary, d: Dictionary, id: String) -> Dictionary:
	if f.kind != FRAME or int(f.source) != int(d.actor) or f.step != d.stage:
		return {}
	# Bound parsing by the game's seating capacity, not by arbitrary client text.
	if id.length() > 64:
		return {}
	var parts := id.split(":")
	if parts.size() != 3 or not parts[1].is_valid_int():
		return {}
	var a := int(d.actor)
	var picked := int(parts[1])
	var opt := {"id": id, "action": "", "target": -1, "card": -1}
	if f.step == "setup_mode" and id.begins_with(DING_PREFIX):
		if picked < 0 or picked >= PC_LABELS.size():
			return {}
		var available := _pc_peers(sim, a, f.step)
		var tokens := parts[2].split(",")
		if tokens.is_empty() or tokens.size() > available.size():
			return {}
		var seats: Array[int] = []
		for token: String in tokens:
			if not token.is_valid_int():
				return {}
			var t := int(token)
			if t in seats or t not in available:
				return {}
			seats.append(t)
		if id == dingyi_id(picked, seats):
			opt.merge({"action": "pc_sun_dingyi", "mode": picked, "seats": seats}, true)
	elif f.step == "zuici_peer" and id.begins_with(ZUI_PREFIX):
		if picked in _pc_peers(sim, a, f.step) and COUNSEL_SPELLS.has(parts[2]) and id == zuici_id(picked, parts[2]):
			opt.merge({"action": "pc_sun_zuici", "target": picked, "effective": parts[2]}, true)
	elif f.step == "fu_peer" and id.begins_with(FU_PREFIX):
		if picked in _pc_peers(sim, a, f.step) and id == _pc_branches(sim, a, picked).get(parts[2], ""):
			opt.merge({"action": "pc_sun_fubi", "target": picked, "branch": parts[2]}, true)
	return opt if not opt.action.is_empty() else {}

static func step(sim, f: Dictionary) -> void:
	var a := int(f.source)
	var opts: Array[Dictionary] = []
	var tip := ""
	match String(f.step):
		"setup_mode","fu_mode","fu_grant":
			var existing: Array = [] if f.step == "setup_mode" else _owned(sim, int(f.target), a)
			for m in 4:
				if m in existing:continue
				var o: Dictionary = sim._opt("b5_ding_effect",-1,-1,str(m),f.effect)
				o.label = LABELS[m]
				opts.append(o)
			if f.step == "fu_mode" and not existing.is_empty():opts.append(F.choice(sim,f,"b5_ding_double","已有的定仪效果翻倍"))
			tip = "选择定仪效果"
		"setup_peers":
			for t: int in L.seats(sim,a):
				var o := F.peer_option(sim,f,"b5_ding_toggle",t)
				o.selected = t in f.selected
				opts.append(o)
			if not f.selected.is_empty():opts.append(F.choice(sim,f,"b5_ding_commit","确定所选角色"))
			tip = "定仪：选择一名或多名角色获得同一效果"
		"fu_peer","zuici_peer":
			for t: int in L.seats(sim,a):
				if f.step == "zuici_peer" and not _has_effect(sim, t):continue
				opts.append(F.peer_option(sim,f,"b5_ding_peer",t))
			tip = "选择获得辅弼的角色" if f.step == "fu_peer" else "罪辞：可指定一名已获定仪的角色"
		"zuici_name":
			opts = Stock.names(sim,f,"b5_ding_name")
			tip = "指定要获得的智囊，然后移去该角色的所有定仪效果"
	F.ask(sim,f,a,opts,f.step in ["zuici_peer","fu_peer"],ASK,tip)

static func apply(sim, a: int, op: Dictionary, f: Dictionary) -> void:
	match String(op.action):
		"pass":F.close(sim)
		"pc_sun_dingyi":
			for t: int in op.seats: _grant(sim, a, t, int(op.mode))
			L.skill(sim, a, DING)
			F.close(sim)
		"pc_sun_zuici":
			_resolve_zuici(sim, a, int(op.target), String(op.effective))
		"pc_sun_fubi":
			if op.branch == "grant":
				f.target = int(op.target)
				f.step = "fu_grant"
			else:
				_boost(sim, a, int(op.target))
				_spend_fu(sim, a)
		"b5_ding_effect","b5_ding_double":
			if f.step == "setup_mode":
				f.mode = int(op.effective)
				f.step = "setup_peers"
				return
			var t := int(f.target)
			if op.action == "b5_ding_double":
				_boost(sim, a, t)
			else:_grant(sim,a,t,int(op.effective))
			_spend_fu(sim, a)
		"b5_ding_toggle":
			if op.target in f.selected:f.selected.erase(op.target)
			else:f.selected.append(int(op.target))
		"b5_ding_commit":
			for t: int in f.selected:_grant(sim,a,t,int(f.mode))
			L.skill(sim,a,DING)
			F.close(sim)
		"b5_ding_peer":
			f.target = int(op.target)
			f.step = "zuici_name" if f.effect == ZUI else "fu_mode"
		"b5_ding_name":
			_resolve_zuici(sim, a, int(f.target), String(op.effective))
