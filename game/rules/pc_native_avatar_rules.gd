extends RefCounted
## The native client consumes dealt Huashen IDs (getHuaShenCards) and
## separate skill choices. This translates the lifecycle, not the retail
## server's pool. The optional offline defaults are versioned mobile-reference and free-choice policies.

const Heroes := preload("res://content/pc_hero_batch01.gd")
const Catalog := preload("res://content/pc_native_avatar_catalog.gd")
const FRAME := "pc_native_avatar"
const ASK := "pc_native_avatar_choice"
const PROFILES := {"classic": 56, "jie": 480}


static func enabled(sim) -> bool:
	return sim._setup.has("avatar_policy") or sim._setup.has("avatar_pools")


static func free_for(sim, actor: int) -> bool:
	return sim._setup.get("avatar_policy", "") == Catalog.FREE and _group(sim, actor) == "jie"


static func abilities(id: int, current_policy := false) -> Array[String]:
	var profile := Heroes.profile(Heroes.key(id))
	var result: Array[String] = []
	# These rows have only Mode 30 descriptions/controllers (reserve and replacement seats).
	# They remain legitimate full-expansion portraits, not inert military skill buttons.
	if current_policy and Heroes.Duel30Profiles.ROWS.has(id): return result
	for i: int in profile.get("skills", []).size():
		var ability: String = profile.skills[i]
		if current_policy:
			if int(profile.spell_ids[i]) not in Catalog.RESTRICTED and ability not in ["huashen","jie_huashen","xinsheng","jie_xinsheng"]:
				result.append(ability)
		elif ability not in Heroes.AVATAR_EXCLUDED:
			result.append(ability)
	return result


static func fixture_pool(raw: Variant, eligible: Array) -> Dictionary:
	if not raw is Dictionary or raw.is_empty() or raw.size() > PROFILES.size():
		return {}
	var result := {}
	for group in raw:
		if group not in PROFILES or not raw[group] is Array or raw[group].size() not in range(5, eligible.size() + 1):
			return {}
		var ids: Array[int] = []
		for value in raw[group]:
			if not (value is int or value is float) or value < 1 or value > 99999 or int(value) != value:
				return {}
			var id := int(value)
			if ids.has(id) or not eligible.has(Heroes.key(id)) or abilities(id).is_empty():
				return {}
			ids.append(id)
		result[group] = ids
	return result


static func _group(sim, actor: int) -> String:
	var hero: String = sim._players[actor].hero
	if hero == Heroes.key(PROFILES.classic):
		return "classic"
	if hero == Heroes.key(PROFILES.jie):
		return "jie"
	return ""


static func _keys(sim, actor: int) -> Array[String]:
	if _group(sim, actor) == "jie":
		return ["jie_huashen", "jie_xinsheng"]
	return ["huashen", "xinsheng"]


static func _pool(sim, actor: int, excluded: Array = []) -> Array[int]:
	var available: Array[int] = []
	var groups: Dictionary = sim._setup.get("avatar_pools", {})
	var custom := free_for(sim, actor)
	var source: Array
	if sim._setup.has("avatar_policy"):
		source = Catalog.ALL if custom else Catalog.reference_roster(_group(sim, actor))
	else:
		source = groups.get(_group(sim, actor), [])
	if source.is_empty(): return available
	var blocked := {}
	for seat: int in sim._players.size():
		var p: Dictionary = sim._players[seat]
		# Free mode allows occupied portraits as a house rule. Foreign hidden hands never affect the chooser list.
		if custom and seat != actor: continue
		if not custom: blocked[int(Heroes.profile(p.hero).get("native_id", -1))] = true
		for card: int in p.get("avatar_hidden", []):
			blocked[card] = true
	for id: int in source:
		if not blocked.has(id) and not excluded.has(id):
			available.append(id)
	return available


static func _event(sim, actor: int, key: String) -> void:
	sim._emit("skill", {"actor": actor, "skill": key})


static func _draw(sim, actor: int, count: int, key: String, excluded: Array = []) -> void:
	var p: Dictionary = sim._players[actor]
	var available := _pool(sim, actor, excluded)
	var n := mini(count, available.size())
	if n <= 0:
		return
	if not p.has("avatar_hidden"):
		p.avatar_hidden = []
	if free_for(sim, actor):
		_start(sim, actor, key, {"step":"choose_deal","count":n,"total":n,"skip_ids":excluded.duplicate(),"initial":true})
		return
	for i in n:
		var at: int = sim._rng.pick(available.size())
		p.avatar_hidden.append(int(available[at]))
		available.remove_at(at)
	sim._emit("avatar_draw", {"actor": actor, "amount": n, "skill": key})


static func _start(sim, actor: int, key: String, fields: Dictionary) -> void:
	var frame := {"source": actor, "target": actor, "effect": key}
	frame.merge(fields, true)
	sim._new_frame(FRAME, frame)


static func setup(sim) -> bool:
	if not enabled(sim):
		return false
	for offset in sim._seat_count:
		var owner: int = sim._seat_offset(int(sim._active), int(offset))
		var group := _group(sim, owner)
		if group.is_empty() or sim._players[owner].has("avatar_dealt"):
			continue
		sim._players[owner].avatar_dealt = true
		var key := _keys(sim, owner)[0]
		_event(sim, owner, key)
		if free_for(sim, owner):
			# The choice of starting form runs after the three private picks, not before them.
			_start(sim, owner, key, {"step":"identity","initial":true})
			_draw(sim, owner, 3, key)
			return true
		_draw(sim, owner, 3 if group == "jie" else 2, key)
		if not sim._players[owner].get("avatar_hidden", []).is_empty():
			_start(sim, owner, key, {"step": "identity", "initial": true})
			return true
	return false


static func boundary(sim, actor: int, entering: bool) -> bool:
	if not enabled(sim) or not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	if (not p.has("avatar_hidden") or p.avatar_hidden.is_empty()
			or (entering and p.get("hero_face_down", false)) or (not entering and sim._hero_turn.get("turned_skip", false))):
		return false
	var stamp := "avatar_started_turn" if entering else "avatar_ended_turn"
	var key := _keys(sim, actor)[0]
	if int(p.get(stamp, -1)) == sim._turn or not sim._has_skill(actor, key):
		return false
	p[stamp] = sim._turn
	_start(sim, actor, key, {"step": "menu", "initial": false})
	return true


static func after_damage(sim, f: Dictionary) -> bool:
	if not enabled(sim) or f.get("avatar_damage_offered", false):
		return false
	var owner := int(f.target)
	if not sim._present(owner) or _group(sim, owner).is_empty():
		return false
	var keys := _keys(sim, owner)
	if not (sim._has_skill(owner, keys[0]) and sim._has_skill(owner, keys[1])) or _pool(sim, owner).is_empty():
		return false
	f.avatar_damage_offered = true
	_start(sim, owner, keys[1], {"step": "birth", "left": int(f.get("amount", 1))})
	return true


static func project(_sim, p: Dictionary, state: Dictionary, owned: bool) -> void:
	if not p.has("avatar_dealt"):
		return
	var shown := int(p.get("avatar_public", 0))
	var effective := Heroes.profile(Heroes.key(shown))
	state.avatar = {"count": p.get("avatar_hidden", []).size(), "form": shown,
		"skill": p.get("avatar_ability", ""), "faction": effective.get("faction", state.profile.faction),
		"female": effective.get("female", state.profile.female)}
	if owned:
		state.avatar.pool = p.get("avatar_hidden", []).duplicate()


static func _op(sim, f: Dictionary, action: String, id := 0, ability := "") -> Dictionary:
	var opt: Dictionary = sim._opt(action, -1, -1, "", f.effect)
	opt.id += ":%d:%s" % [id, ability]
	opt.avatar_id = id
	opt.avatar_ability = ability
	return opt


static func _can_change(cards: Array, p: Dictionary, policy: bool) -> bool:
	return not cards.is_empty() and (cards.size() > 1 or abilities(int(cards[0]),policy).size() > 1 or not p.has("avatar_public"))


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var p: Dictionary = sim._players[actor]
	var cards: Array = p.get("avatar_hidden", [])
	var opts: Array[Dictionary] = []
	var policy: bool = sim._setup.has("avatar_policy")
	match String(f.step):
		"choose_deal":
			for id: int in _pool(sim, actor, f.skip_ids):
				var row := _op(sim, f, "avatar_obtain", id)
				row.avatar_name = Heroes.profile(Heroes.key(id)).name
				opts.append(row)
		"menu":
			if _can_change(cards, p, policy):
				opts.append(_op(sim, f, "avatar_change"))
			if f.effect == "jie_huashen" and cards.size() >= 2 and not _pool(sim, actor).is_empty():
				opts.append(_op(sim, f, "avatar_reset"))
		"identity":
			for id: int in cards:
				if id != int(p.get("avatar_public", 0)) or abilities(id,policy).size() > 1:
					var row := _op(sim, f, "avatar_select", id)
					row.avatar_name = Heroes.profile(Heroes.key(id)).name
					opts.append(row)
		"skill":
			var allowed := abilities(int(f.selected), policy)
			# A fully restricted hero is still a valid custom form; never steal a limited/lord skill or recurse into Huashen.
			if allowed.is_empty() and free_for(sim,actor):
				var empty := _op(sim,f,"avatar_pick_skill",int(f.selected),"")
				empty.avatar_skill_name = "仅采用形态"
				opts.append(empty)
			for key: String in allowed:
				if int(f.selected) != int(p.get("avatar_public", 0)) or p.get("avatar_ability", "") != key:
					var row := _op(sim, f, "avatar_pick_skill", int(f.selected), key)
					var profile := Heroes.profile(Heroes.key(int(f.selected)))
					row.avatar_name = profile.name
					row.avatar_skill_name = profile.skill_names[profile.skills.find(key)]
					opts.append(row)
		"replacement":
			for id: int in cards:
				if id != int(p.get("avatar_public", 0)) and not f.picked.has(id) and f.picked.size() < int(f.cap):
					var row := _op(sim, f, "avatar_drop", id)
					row.avatar_name = Heroes.profile(Heroes.key(id)).name
					opts.append(row)
			if not f.picked.is_empty():
				opts.append(_op(sim, f, "commit"))
		"birth":
			if int(f.left) > 0 and not _pool(sim, actor).is_empty():
				opts.append(_op(sim, f, "invoke"))
	if opts.is_empty():
		sim._frames.pop_back()
		return
	if not f.get("initial", false):
		opts.append(sim._opt("pass"))
	sim._open(ASK, actor, opts, f)
	sim._choice.avatar_stage = f.step
	if f.step == "choose_deal": sim._choice.remaining = int(f.count)


static func apply(sim, actor: int, option: Dictionary, f: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	var id := int(option.get("avatar_id", 0))
	var key := String(f.effect)
	match String(option.action):
		"avatar_obtain":
			p.avatar_hidden.append(id)
			f.count -= 1
			if int(f.count) == 0:
				sim._frames.pop_back()
				sim._emit("avatar_draw", {"actor":actor,"amount":int(f.total),"skill":key})
		"pass":
			if f.step == "birth":
				f.left -= 1
			else:
				sim._frames.pop_back()
		"avatar_change": f.step = "identity"
		"avatar_reset":
			f.step = "replacement"
			f.picked = []
			f.cap = mini(2, _pool(sim, actor).size())
		"avatar_select":
			f.selected = id
			f.step = "skill"
		"avatar_pick_skill":
			var old := String(p.get("avatar_ability", ""))
			p.avatar_public = id
			p.avatar_ability = String(option.avatar_ability)
			var data := Heroes.profile(Heroes.key(id))
			sim._frames.pop_back()
			if not f.get("initial", false):
				_event(sim, actor, key)
			sim._emit("avatar_transform", {"actor": actor, "hero_id": id,
				"skill": p.avatar_ability, "previous_skill": old, "faction": data.faction, "female": data.female})
		"avatar_drop": f.picked.append(id)
		"commit":
			sim._frames.pop_back()
			for losing: int in f.picked:
				p.avatar_hidden.erase(losing)
			_event(sim, actor, key)
			_draw(sim, actor, f.picked.size(), key, f.picked)
		"invoke":
			f.left -= 1
			_event(sim, actor, key)
			_draw(sim, actor, 1, key)
