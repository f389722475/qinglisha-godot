extends RefCounted
## PC 4.6.1.0: MouXingShang 1226, MouSongWei 1227, MouFangZhu 1228.
## config5 xingshang1226/fangzhu1228 supplies the identity costs and limits.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Roster := preload("res://content/pc_hero_batch01.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Charge := preload("res://rules/pc_native_charge_rules.gd")
const ShuPlan := preload("res://rules/pc_native_mougong_shu_rules.gd")
const FRAME := "pc_native_mougong_caopi"
const ASK := "pc_native_mougong_caopi_choice"
const PLAY := "pc_native_mougong_caopi_play"
const XING := "mou_xingshang"
const FANG := "mou_fangzhu"
const SONG := "mou_songwei"
const COST := {"xing_reset": 2, "xing_draw": 2, "xing_heal": 3, "xing_remember": 4,
	"fang_basic": 2, "fang_trick": 6, "fang_reply": 4, "fang_skills": 6, "fang_equip": 8, "fang_flip": 8}
const LABELS := {"xing_reset": "复原武将牌", "xing_draw": "摸三张牌", "xing_heal": "加体力上限、回复并恢复装备栏",
	"xing_remember": "追思", "fang_basic": "仅能使用基本手牌", "fang_trick": "仅能使用锦囊手牌",
	"fang_reply": "不能响应他人的牌", "fang_skills": "武将技能失效", "fang_equip": "仅能使用装备手牌", "fang_flip": "翻面"}


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _count(sim, actor: int) -> int:
	return int(sim._players[actor].get("b11_song", 0))


static func _change(sim, actor: int, amount: int, skill: String) -> void:
	var before := _count(sim, actor)
	var after := clampi(before + amount, 0, 9)
	if before == after:
		return
	sim._players[actor].b11_song = after
	sim._emit("skill_mark", {"actor": actor, "skill": skill, "mark": "song", "amount": after - before, "count": after})


static func _used(sim, skill: String) -> int:
	var used: Dictionary = sim._hero_turn.get("b11_song_used", {})
	return int(used.get(skill, 0)) if int(used.get("phase", -1)) == _phase(sim) else 0


static func _spend(sim, actor: int, skill: String, action: String) -> void:
	var used: Dictionary = sim._hero_turn.get("b11_song_used", {})
	if int(used.get("phase", -1)) != _phase(sim):
		used = {"phase": _phase(sim)}
		sim._hero_turn.b11_song_used = used
	used[skill] = int(used.get(skill, 0)) + 1
	Ledger.skill(sim, actor, skill)
	_change(sim, actor, -int(COST[action]), skill)


static func play_open(sim, actor: int) -> void:
	if int(sim._hero_turn.get("b11_song_open", -1)) == _phase(sim):
		return
	sim._hero_turn.b11_song_open = _phase(sim)
	if actor != sim._lord or not sim._has_skill(actor, SONG) or not sim._has_skill(actor, XING):
		return
	var others := 0
	for p: Dictionary in sim._players:
		if int(p.id) != actor and sim._effective_faction(int(p.id)) == "魏":
			others += 1
	if others > 0 and _count(sim, actor) < 9:
		Ledger.skill(sim, actor, SONG)
		_change(sim, actor, 2 * others, SONG)


static func on_damage(sim, hit: Dictionary) -> void:
	if hit.get("b11_song_damage_checked", false):
		return
	hit.b11_song_damage_checked = true
	for actor: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[actor]
		if int(p.get("b11_song_damage_turn", -1)) == int(sim._turn) or not sim._has_skill(actor, XING):
			continue
		p.b11_song_damage_turn = sim._turn
		if _count(sim, actor) < 9:
			Ledger.skill(sim, actor, XING)
			_change(sim, actor, 2, XING)


static func on_death(sim) -> void:
	for actor: int in Ledger.seats(sim, sim._active):
		if _count(sim, actor) < 9 and sim._has_skill(actor, XING):
			Ledger.skill(sim, actor, XING)
			_change(sim, actor, 2, XING)


static func _remembered_skills(sim, target: int) -> Array:
	var profile: Dictionary = sim._hero_profile(sim._players[target].hero)
	return profile.get("skills", []).filter(func(key: String) -> bool: return not key in Roster.LORD)


static func _dead(sim) -> Array[int]:
	var eligible: Array[int] = []
	for p: Dictionary in sim._players:
		if not p.alive and not p.get("b11_zhuisi", false) and not _remembered_skills(sim, int(p.id)).is_empty():
			eligible.append(int(p.id))
	return eligible


static func _can_remember(sim, actor: int, target: int) -> bool:
	return (target == actor and sim._hero_profile(sim._players[actor].hero).get("skills", []).has(XING)
		and not sim._players[actor].get("b11_song_lost", false) and not _dead(sim).is_empty())


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if _count(sim, actor) < 2 or not sim._has_skill(actor, XING):
		return
	if _used(sim, XING) < 2:
		opts.append(sim._opt(PLAY, -1, -1, XING, XING))
	if _used(sim, FANG) < 1 and sim._has_skill(actor, FANG) and not Ledger.seats(sim, actor, false).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, FANG, FANG))


static func start_play(sim, actor: int, skill: String) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": skill, "step": "song_peer"})


static func _lock(sim, target: int, ability: String, owner: int) -> void:
	var p: Dictionary = sim._players[target]
	var locks: Dictionary = p.get("b11_fangzhu", {})
	# Its removal is tied to the target's completed turn, not the caster's.
	locks[ability] = owner
	p.b11_fangzhu = locks
	sim._emit("skill_status", {"actor": owner, "target": target, "skill": FANG, "status": ability, "active": true})


static func expire(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if not p.has("b11_fangzhu"):
		return
	for key: String in p.b11_fangzhu.keys():
		sim._emit("skill_status", {"actor": p.b11_fangzhu[key], "target": actor, "skill": FANG, "status": key, "active": false})
	p.erase("b11_fangzhu")


static func skills_forbidden(p: Dictionary) -> bool:
	return p.get("b11_fangzhu", {}).has("fang_skills")


static func base_lost(p: Dictionary, skill: String) -> bool:
	return p.get("b11_song_lost", false) and skill in [XING, FANG, SONG] and not skill in p.get("hero_gained", [])


static func response_forbidden(p: Dictionary) -> bool:
	return p.get("b11_fangzhu", {}).has("fang_reply")


static func material_allowed(sim, actor: int, id: int) -> bool:
	var locks: Dictionary = sim._players[actor].get("b11_fangzhu", {})
	if locks.is_empty() or not sim._players[actor].hand.has(id):
		return true
	var kind: String = C.definition(sim._cards[id].type).get("kind", "")
	return (not locks.has("fang_basic") or kind == "basic") and (not locks.has("fang_trick") or kind in ["trick", "delayed"]) 		and (not locks.has("fang_equip") or kind in sim._equip_slots())


static func project(p: Dictionary, state: Dictionary) -> void:
	if int(p.get("b11_song", 0)) > 0:
		state.song = int(p.b11_song)
	if p.get("b11_zhuisi", false):
		state.remembered = true
	if p.has("b11_fangzhu"):
		state.fangzhu = p.b11_fangzhu.keys()


static func _offer(sim, f: Dictionary, opts: Array[Dictionary], action: String) -> void:
	if _count(sim, int(f.source)) >= int(COST[action]):
		var opt := Ledger.op(sim, f, action, -1, int(f.target))
		opt.cost = int(COST[action])
		opt.label = "%d颂 · %s" % [opt.cost, LABELS[action]]
		opts.append(opt)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"song_peer":
			for seat: int in Ledger.seats(sim, actor, f.effect == XING):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, seat))
		"song_power":
			if f.effect == XING:
				var p: Dictionary = sim._players[target]
				if p.linked or p.get("hero_face_down", false):
					_offer(sim, f, opts, "xing_reset")
				_offer(sim, f, opts, "xing_draw")
				if int(p.max_hp) <= 9:
					_offer(sim, f, opts, "xing_heal")
				if _can_remember(sim, actor, target):
					_offer(sim, f, opts, "xing_remember")
			else:
				for mode: String in ["fang_basic", "fang_trick", "fang_reply", "fang_skills", "fang_equip", "fang_flip"]:
					_offer(sim, f, opts, mode)
		"song_dead":
			for peer: int in _dead(sim):
				var op := Ledger.op(sim, f, "choose_peer", -1, peer)
				op.label = "追思 " + String(sim._hero_profile(sim._players[peer].hero).get("name", ""))
				opts.append(op)
	Ledger.ask(sim, f, actor, opts, true, ASK)


static func _xing(sim, source: int, target: int, choice: String) -> void:
	var p: Dictionary = sim._players[target]
	match choice:
		"xing_reset":
			ShuPlan.reset_board(sim, target, XING)
		"xing_draw":
			sim._draw(target, 3)
		"xing_heal":
			p.max_hp = int(p.max_hp) + 1
			sim._emit("max_hp", {"actor": source, "target": target, "amount": 1, "card": XING})
			sim._heal(source, target, XING)
			var closed: Array = p.get("v5_closed", [])
			var slots: Array = closed.filter(func(slot: String) -> bool: return slot in sim._equip_slots())
			if not slots.is_empty():
				var slot: String = slots[sim._rng.pick(slots.size())]
				closed.erase(slot)
				sim._emit("area_restored", {"actor": source, "target": target, "skill": XING, "slot": slot})


static func _remember(sim, actor: int, target: int) -> void:
	var p: Dictionary = sim._players[actor]
	sim._players[target].b11_zhuisi = true
	sim._emit("skill_status", {"actor": actor, "target": target, "skill": XING, "status": "zhuisi", "active": true})
	for key: String in _remembered_skills(sim, target):
		if not sim._has_skill(actor, key, true):
			Turn.add_skill(sim, actor, key, XING)
			Charge.skill_added(sim, actor, key)
	if p.has("hero_gained"):
		for key: String in [XING, FANG, SONG]:
			p.hero_gained.erase(key)
	p.b11_song_lost = true
	sim._emit("skill_lost", {"actor": actor, "skills": [XING, FANG, SONG], "reason": XING})


static func apply(sim, actor: int, option: Dictionary, f: Dictionary) -> void:
	var action := String(option.action)
	if action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"song_peer":
			f.target = int(option.target)
			f.step = "song_power"
		"song_dead":
			sim._frames.pop_back()
			_spend(sim, actor, XING, "xing_remember")
			_remember(sim, actor, int(option.target))
		"song_power":
			if action == "xing_remember":
				f.step = "song_dead"
				return
			sim._frames.pop_back()
			var target := int(f.target)
			_spend(sim, actor, String(f.effect), action)
			if f.effect == XING:
				_xing(sim, actor, target, action)
			elif action == "fang_flip":
				var p: Dictionary = sim._players[target]
				p.hero_face_down = not p.get("hero_face_down", false)
				sim._emit("turn_over", {"actor": target, "face_down": p.hero_face_down, "reason": FANG})
			else:
				_lock(sim, target, action, actor)
