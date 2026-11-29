extends RefCounted
## Native PC 4.6.1.0: FeiJing 1423 and its config-backed XiaoGe 1424.
## Opposite routes exclude both endpoints; selected faces stay private
## until the last participant commits. A slash retains its real targets.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_shi_zhangyan"
const ASK := "pc_native_shi_zhangyan_choice"
const FEI := "shi_feijing"
const XIAO := "shi_xiaoge"
const DAMAGE := ["sha", "juedou", "nanman", "wanjian", "huogong", "shandian"]


static func converts(sim, actor: int, id: int) -> bool:
	return sim._has_skill(actor, FEI) and (sim._is_hand_material(actor, id) or sim._native_use_origin(actor, id) != actor) and sim._cards[id].type in DAMAGE and sim._cards[id].type != "sha"


static func _path(sim, src: int, target: int, offset: int) -> Array[int]:
	var path: Array[int] = []
	for i in range(1, int(sim._seat_count)):
		var seat: int = sim._seat_offset(src, i * offset)
		if seat == target:
			break
		if sim._present(seat):
			path.append(seat)
	return path


static func _used(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	return int(p.get("b6_fei_used", 0)) if p.get("b6_fei_turn", -1) == sim._turn else 0


static func at_targets(sim, f: Dictionary) -> bool:
	if f.step != "sha_specify" or f.get("b6_fei_seen", false) or f.sha_targets.size() != 1:
		return false
	var actor := int(f.source)
	var target := int(f.sha_targets[0])
	if not sim._present(actor) or not sim._has_skill(actor, FEI) or _used(sim, actor) >= 2:
		return false
	f.b6_fei_seen = true
	var roads: Array = [_path(sim, actor, target, 1), _path(sim, actor, target, -1)]
	if roads.all(func(path: Array) -> bool: return path.is_empty()):
		return false
	sim._new_frame(FRAME, {"source": actor, "target": target, "effect": FEI, "step": "fei_route",
		"roads": roads, "picks": [], "cursor": 0, "by_color": {}})
	return true


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"fei_route":
			for way in f.roads.size():
				var path: Array = f.roads[way]
				if not path.is_empty():
					var op := Ledger.op(sim, f, "route", -1, int(f.target))
					op.direction = way
					op.targets = path.duplicate()
					op.id += ":%d" % way
					opts.append(op)
			Ledger.ask(sim, f, actor, opts, true, ASK)
		"fei_commit":
			while int(f.cursor) < f.path.size():
				var peer := int(f.path[f.cursor])
				if not sim._present(peer) or sim._players[peer].hand.is_empty():
					f.cursor += 1
					continue
				for id: int in sim._players[peer].hand:
					opts.append(Ledger.op(sim, f, "lock_discard", id))
				Ledger.ask(sim, f, peer, opts, false, ASK)
				return
			_reveal(sim, f)
		"fei_color":
			for color: String in f.by_color:
				var op := Ledger.op(sim, f, "color")
				op.color = color
				op.targets = f.by_color[color].keys()
				op.id += ":" + color
				opts.append(op)
			Ledger.ask(sim, f, actor, opts, true, ASK)


static func _reveal(sim, f: Dictionary) -> void:
	var public_faces: Array[Dictionary] = []
	var actor := int(f.source)
	for row: Dictionary in f.picks:
		public_faces.append(Wu.face(sim, int(row.seat), int(row.id)))
	if not public_faces.is_empty():
		sim._emit("cards_revealed", {"actor": actor, "skill": FEI, "targets": f.picks.map(func(row: Dictionary) -> int: return int(row.seat)),
			"cards": public_faces})
	for idx: int in f.picks.size():
		var peer := int(f.picks[idx].seat)
		var id := int(f.picks[idx].id)
		sim._discard_held(peer, id, FEI)
		var color := "red" if C.is_red(public_faces[idx].suit) else "black"
		if sim._sha_in_range(actor, peer, sim._equipment(actor, "weapon"), false, false, true):
			if not f.by_color.has(color):
				f.by_color[color] = {}
			f.by_color[color][peer] = id
	if f.by_color.is_empty():
		sim._frames.pop_back()
	else:
		f.step = "fei_color"


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"fei_route":
			var p: Dictionary = sim._players[actor]
			p.b6_fei_used = _used(sim, actor) + 1
			p.b6_fei_turn = sim._turn
			Ledger.skill(sim, actor, FEI)
			f.path = f.roads[int(op.direction)]
			f.step = "fei_commit"
		"fei_commit":
			f.picks.append({"seat": actor, "id": int(op.card)})
			f.cursor += 1
		"fei_color":
			sim._frames.pop_back()
			var parent: Dictionary = sim._frames.back()
			var hits: Dictionary = f.by_color[op.color]
			parent.b6_fei_hits = hits
			# The ordinary target resolver uses turn order, not the
			# direction picked for the discard walk.
			var all: Array = parent.sha_targets.duplicate()
			all.append_array(hits.keys())
			all.sort_custom(func(a: int, b: int) -> bool:
				return sim._seat_delta(sim._active, a) < sim._seat_delta(sim._active, b))
			parent.sha_targets.assign(all)
			sim._emit("card_targets_added", {"actor": actor, "skill": FEI, "card": "sha",
				"targets": hits.keys()})


static func prevent_hit(sim, hit: Dictionary) -> bool:
	if not hit.get("direct_sha", false) or hit.get("hero_damage_transfer", false) or sim._frames.size() < 2:
		return false
	var parent: Dictionary = sim._frames[-2]
	var target := int(hit.target)
	var actor := int(hit.source)
	var id := int(parent.get("b6_fei_hits", {}).get(target, -1))
	if id < 0 or actor < 0 or not sim._present(actor) or not sim._has_skill(actor, XIAO):
		return false
	sim._frames.pop_back()
	Ledger.skill(sim, actor, XIAO)
	sim._emit("damage_prevented", {"actor": actor, "target": target, "card": "sha", "reason": XIAO})
	sim._heal(actor, actor, XIAO)
	if sim._discard.has(id):
		sim._discard.erase(id)
		sim._gain_hand(actor, id)
		sim._settle_shown_material(id, &"gain", actor)
		sim._emit("skill_gain", {"actor": actor, "target": target, "skill": XIAO, "amount": 1, "shown": sim._public_card(id)})
	return true


static func after_sha(sim, f: Dictionary) -> void:
	if f.effect != "sha" or not f.has("sha_targets") or f.sha_targets.size() != 1:
		return
	var actor := int(f.source)
	var target := int(f.sha_targets[0])
	if (not sim._present(actor) or not sim._present(target) or not sim._has_skill(actor, XIAO)
			or sim._native_no_more_uses(actor) or not sim._native_target_allowed(actor, target, "juedou")
			or sim._native_blocked_target(target, "juedou")):
		return
	Ledger.skill(sim, actor, XIAO)
	sim._new_frame("card", {"source": actor, "target": target, "effect": "juedou", "material": -1, "pcgz_virtual": true})
	sim._emit("use", {"actor": actor, "target": target, "card": "juedou", "virtual": true,
		"materials": [], "skill_form": XIAO})
