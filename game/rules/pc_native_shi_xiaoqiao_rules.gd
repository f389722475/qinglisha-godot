extends RefCounted
## PC 4.6.1.0: 合韵 1647 / 音洄 1648. Compare displayed names to find
## eligible peers, but acquire/lose the particular skill ID, never another variant.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Roster := preload("res://content/pc_hero_batch01.gd")
const Charge := preload("res://rules/pc_native_charge_rules.gd")
const FRAME := "pc_native_shi_xiaoqiao"
const ASK := "pc_native_shi_xiaoqiao_choice"
const PLAY := "pc_native_shi_heyun"
const HE := "shi_heyun"
const YIN := "shi_yinhui"


static func _spell_for(key: String, cohort03 := false, cohort04 := false) -> int:
	var databases: Array[Dictionary] = [Roster.SPELLS, Roster.Batch02.SPELLS, Roster.AVATAR_FIXTURE_SPELLS]
	if cohort03:
		databases.append(Roster.Batch03.SPELLS)
	if cohort04:
		databases.append(Roster.Batch04.SPELLS)
	for database: Dictionary in databases:
		for id: int in database:
			if database[id][0] == key:
				return id
	return 0


static func _rows(sim, actor: int) -> Array[int]:
	var p: Dictionary = sim._players[actor]
	var base: Dictionary = sim._hero_profile(p.hero)
	var skills: Array = base.get("spell_ids", []).duplicate()
	if p.has("b9_yin_skill"):
		skills.append(int(p.b9_yin_skill))
	var cohort03: bool = sim._native_batch03()
	var cohort04: bool = sim._native_batch04()
	if cohort04:
		skills.append_array(Roster.Batch04.GAINED.get(int(base.get("native_id", -1)), []))
	if cohort03:
		# Skill ownership below filters the candidate list by the current HP
		# threshold (豹变) or the completed awakening (逢亮).
		skills.append_array(Roster.Batch03.GAINED.get(int(base.get("native_id", -1)), []))
	for ability: String in p.get("hero_gained", []) + p.get("b8_gong_skills", {}).keys():
		var id := _spell_for(ability, cohort03, cohort04)
		if id > 0:
			skills.append(id)
	if p.has("avatar_ability"):
		skills.append(_spell_for(String(p.avatar_ability), cohort03, cohort04))
	var out: Array[int] = []
	for id: int in skills:
		var row := Roster.skill_row(id)
		if not row.is_empty() and not String(row[1]).is_empty() and not out.has(id) and sim._has_skill(actor, String(row[0]), true):
			out.append(id)
	return out


static func present_copy(sim, actor: int, key: String) -> bool:
	var id := int(sim._players[actor].get("b9_yin_skill", 0))
	return id > 0 and Roster.skill_row(id)[0] == key


static func lost(sim, actor: int, key: String) -> bool:
	return sim._players[actor].get("b9_he_lost", []).has(key) and not present_copy(sim, actor, key)


static func _wanted(sim, actor: int, peer: int) -> Array[int]:
	var out := _rows(sim, peer)
	return out.filter(func(id: int) -> bool:
		var key: String = Roster.skill_row(id)[0]
		return present_copy(sim, actor, key) or not sim._has_skill(actor, key, true))


static func _comparable(sim, actor: int) -> Array[int]:
	var names := _rows(sim, actor).map(func(id: int) -> String: return Roster.skill_row(id)[1])
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return _rows(sim, peer).any(func(id: int) -> bool: return names.has(Roster.skill_row(id)[1])))


static func _clear_copy(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	var last := int(p.get("b9_yin_skill", 0))
	if last <= 0:
		return
	p.erase("b9_yin_skill")
	var key: String = Roster.skill_row(last)[0]
	if not sim._has_skill(actor, key, true):
		Charge.skill_removed(sim, actor, key)
		sim._emit("skill_lost", {"actor": actor, "skills": [key], "native_spell_ids": [last], "reason": YIN})


static func _grant(sim, actor: int, source: int, id: int) -> void:
	var row := Roster.skill_row(id)
	var p: Dictionary = sim._players[actor]
	p.b9_yin_skill = id
	Charge.skill_added(sim, actor, String(row[0]))
	if row[0] == "shi_xiezhi":
		p.b8_xie_hp = int(p.hp)
		if not p.has("charge_cap"):
			p.charge_cap = 0
			p.charge = 0
	sim._emit("skill_gained", {"actor": actor, "source": source, "skills": [row[0]], "native_spell_ids": [id], "reason": YIN})


static func _pay(sim, actor: int, id: int) -> void:
	if int(sim._players[actor].get("b9_yin_skill", 0)) == id:
		_clear_copy(sim, actor)
		return
	var key: String = Roster.skill_row(id)[0]
	var p: Dictionary = sim._players[actor]
	var lost_keys: Array = p.get("b9_he_lost", [])
	if not lost_keys.has(key):
		lost_keys.append(key)
		p.b9_he_lost = lost_keys
	Charge.skill_removed(sim, actor, key)
	sim._emit("skill_lost", {"actor": actor, "skills": [key], "native_spell_ids": [id], "reason": HE})


static func _open(sim, actor: int, skill: String, step: String) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": skill, "step": step})


static func round_open(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[actor]
		if not sim._has_skill(actor, YIN) or p.get("b9_yin_asked", -1) == sim._round:
			continue
		p.b9_yin_asked = sim._round
		if Ledger.seats(sim, actor, false).any(func(seat: int) -> bool: return not _wanted(sim, actor, seat).is_empty()):
			_open(sim, actor, YIN, "yin_peer")
			return true
	return false


static func _used_he(sim) -> int:
	var used: Dictionary = sim._hero_turn.get("b9_he_phase", {})
	return int(used.get("count", 0)) if int(used.get("phase", -1)) == int(sim._v5_state.get("b9_phase", 0)) else 0


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, HE) and _used_he(sim) < 2 and not _comparable(sim, actor).is_empty():
		var op: Dictionary = sim._opt(PLAY, -1, -1, HE, HE)
		if sim._native_081_skill_cast_rules(): op.pc_heyun_open = true
		opts.append(op)


static func start_play(sim, actor: int) -> void:
	_open(sim, actor, HE, "he_peer")


static func _choice(sim, f: Dictionary, id: int, action: String, target := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, -1, int(f.target) if target < 0 else target)
	op.spell_id = id
	op.ability = Roster.skill_row(id)[0]
	op.label = Roster.skill_row(id)[1]
	op.id += ":%d" % id
	return op


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"yin_peer":
			for peer: int in Ledger.seats(sim, actor, false):
				if not _wanted(sim, actor, peer).is_empty():
					opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"yin_spell":
			for id: int in _wanted(sim, actor, int(f.target)):
				opts.append(_choice(sim, f, id, "learn_spell"))
		"he_peer":
			var peers := _comparable(sim, actor)
			if sim._native_081_skill_cast_rules():
				var skills := _rows(sim, actor)
				for peer: int in peers:
					for id: int in skills:
						opts.append(_choice(sim, f, id, "drop_spell", peer))
			else:
				for peer: int in peers:
					opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"he_spell":
			for id: int in _rows(sim, actor):
				opts.append(_choice(sim, f, id, "drop_spell"))
	Ledger.ask(sim, f, actor, opts, f.step != "yin_spell", ASK)


static func project_picker(sim, current: Dictionary) -> void:
	if current.get("kind") != ASK:
		return
	match String(current.get("stage", "")):
		"he_peer":
			current.pc_play_clock = true
			current.pc_xiaoqiao_stage = "lose"
			current.hint = "你可以发动合韵，失去1个技能，令1名与你有相同技能的角色执行增益"
		"yin_peer":
			current.pc_reply_clock = true
			current.pc_xiaoqiao_stage = "peer"
			var old_skill := int(sim._players[int(current.actor)].get("b9_yin_skill", 0))
			var row := Roster.skill_row(old_skill)
			current.hint = "你可发动音洄，获得1名角色的1个技能" if row.is_empty() \
				else "你可发动音洄，失去%s，获得1名角色的1个技能" % row[1]
		"yin_spell":
			current.pc_reply_clock = true
			current.pc_xiaoqiao_stage = "gain"


static func _resolve_he(sim, actor: int, target: int, id: int) -> void:
	sim._frames.pop_back()
	sim._hero_turn.b9_he_phase = {"phase": int(sim._v5_state.get("b9_phase", 0)), "count": _used_he(sim) + 1}
	Ledger.skill(sim, actor, HE)
	_pay(sim, actor, id)
	sim._draw(target, 2)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		if f.step == "he_spell":
			f.step = "he_peer"
			f.target = -1
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"yin_peer":
			f.target = int(op.target)
			Ledger.skill(sim, actor, YIN)
			_clear_copy(sim, actor)
			f.step = "yin_spell"
		"yin_spell":
			sim._frames.pop_back()
			_grant(sim, actor, int(f.target), int(op.spell_id))
		"he_peer":
			if sim._native_081_skill_cast_rules():
				_resolve_he(sim, actor, int(op.target), int(op.spell_id))
			else:
				f.target = int(op.target)
				f.step = "he_spell"
		"he_spell":
			_resolve_he(sim, actor, int(f.target), int(op.spell_id))
