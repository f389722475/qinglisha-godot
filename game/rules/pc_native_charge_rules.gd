extends RefCounted
## Retail glossary (globleText.lua:2466–2470): initial and ceiling are
## independent sums; every charge skill on the same seat spends one pool.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_charge"
const ASK := "pc_native_charge_choice"
const PLAY := "pc_native_charge_play"
const SPECS := {"jie5_yaoming": [2, 4], "jie_qizhi": [1, 2], "shi_tuntian_1542": [0, 0], "shi_sizi": [4, 4], "mou_rende": [0, 8], "mou_tiaoxin": [4, 4], "mou_zaiqi": [0, 7], "mou_yicong": [2, 4], "mou_longdan": [1, 3], "mou_hongyuan": [1, 3]}


static func init_pools(sim) -> void:
	for p: Dictionary in sim._players:
		var profile: Dictionary = sim._hero_profile(p.hero)
		var initial := 0
		var limit := 0
		var found := false
		for skill: String in profile.skills:
			if not SPECS.has(skill):
				continue
			found = true
			initial += int(SPECS[skill][0])
			limit += int(SPECS[skill][1])
		if found:
			p.charge = initial
			p.charge_cap = limit


static func skill_added(sim, seat: int, key: String) -> void:
	if not SPECS.has(key):
		return
	var p: Dictionary = sim._players[seat]
	p.charge = int(p.get("charge", 0))
	p.charge_cap = int(p.get("charge_cap", 0)) + int(SPECS[key][1])
	change(sim, seat, int(SPECS[key][0]), key)


static func skill_removed(sim, seat: int, key: String) -> void:
	if not SPECS.has(key) or not sim._players[seat].has("charge_cap"):
		return
	var p: Dictionary = sim._players[seat]
	p.charge_cap = maxi(0, int(p.charge_cap) - int(SPECS[key][1]))
	change(sim, seat, 0, key)


static func begin_turn(sim, seat: int) -> void:
	var p: Dictionary = sim._players[seat]
	if p.has("charge_cap"):
		sim._hero_turn.b3_charge_high = int(p.charge)


static func change(sim, seat: int, count: int, key: String) -> void:
	var p: Dictionary = sim._players[seat]
	var before := int(p.charge)
	p.charge = clampi(before + count, 0, int(p.charge_cap))
	if seat == sim._active:
		sim._hero_turn.b3_charge_high = maxi(int(p.charge), int(sim._hero_turn.get("b3_charge_high", before)))
	sim._emit("charge_changed", {"actor": seat, "skill": key, "amount": int(p.charge) - before,
		"charge": p.charge, "limit": p.charge_cap})


static func _skill(sim, actor: int, key: String) -> void:
	sim._emit("skill", {"actor": actor, "skill": key})


static func _family(card: String) -> bool:
	return C.definition(card).get("kind", "") in ["basic", "trick"]


static func _frame(sim, actor: int, effect: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": effect}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, "jie_qizhi") or int(sim._players[actor].get("charge", 0)) == 0:
		return
	var seen: Array = sim._hero_turn.get("b3_qizhi_peers", [])
	for peer: int in Ledger.seats(sim, actor):
		if not seen.has(peer):
			options.append(sim._opt(PLAY, -1, peer, "jie_qizhi", "jie_qizhi"))


static func start_play(sim, actor: int, target: int) -> void:
	_skill(sim, actor, "jie_qizhi")
	var peers: Array = sim._hero_turn.get("b3_qizhi_peers", [])
	peers.append(target)
	sim._hero_turn.b3_qizhi_peers = peers
	change(sim, actor, -1, "jie_qizhi")
	sim._draw(target, 2)


static func on_use(sim, kind: String, row: Dictionary) -> void:
	if (kind != "use" and not (kind == "respond" and row.get("card") in ["wuxie", "tao", "jiu"])):
		return
	var owner := int(row.actor)
	if owner != sim._active or not sim._present(owner) or not _family(row.card) or not sim._has_skill(owner, "jie_jinqu"):
		return
	var n := int(sim._hero_turn.get("b3_jinqu_uses", 0)) + 1
	sim._hero_turn.b3_jinqu_uses = n
	if n % 2 == 0:
		sim._hero_turn.b3_jinqu_pending = int(sim._hero_turn.get("b3_jinqu_pending", 0)) + 1


static func _receivers(sim, owner: int) -> Array[int]:
	# PlayerView.hasXuLi (13760–13766) checks positive ceiling, not
	# available space. A full meter is a legal recipient.
	return Ledger.seats(sim, owner).filter(func(seat: int) -> bool:
		return int(sim._players[seat].get("charge_cap", 0)) > 0)


static func flush(sim) -> bool:
	var n := int(sim._hero_turn.get("b3_jinqu_pending", 0))
	if n <= 0 or (not sim._frames.is_empty() and sim._frames.back().kind == FRAME):
		return false
	var owner: int = sim._active
	sim._hero_turn.b3_jinqu_pending = n - 1
	if sim._present(owner) and sim._has_skill(owner, "jie_jinqu") and not _receivers(sim, owner).is_empty():
		_frame(sim, owner, "jie_jinqu")
	return true


static func after_targets(sim, f: Dictionary) -> bool:
	var owner := int(f.source)
	if (owner != sim._active or sim._phase != "play" or not _family(f.effect)
			or not sim._has_skill(owner, "jie_qizhi") or f.get("b3_qizhi_seen", false)
			or (f.step != ("sha_specify" if f.effect == "sha" else "start"))):
		return false
	f.b3_qizhi_seen = true
	var picked: Array = sim._hero_turn.get("b3_qizhi_peers", [])
	if picked.is_empty():
		return false
	var peers := Ledger.seats(sim, owner).filter(func(seat: int) -> bool: return picked.has(seat))
	_frame(sim, owner, "jie_qizhi", {"peers": peers})
	return true


static func offer_end(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, "jie_jinqu")
			or sim._hero_turn.get("turned_skip", false) or sim._hero_turn.get("b3_jinqu_end", false)):
		return false
	sim._hero_turn.b3_jinqu_end = true
	var count := int(sim._hero_turn.get("b3_charge_high", 0))
	if count > 0:
		_skill(sim, actor, "jie_jinqu")
		sim._draw(actor, count)
	return true


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	if f.effect == "jie_jinqu":
		for seat: int in _receivers(sim, actor):
			opts.append(sim._opt("charge_peer", -1, seat, f.effect, f.effect))
	else:
		while not f.peers.is_empty():
			var seat := int(f.peers[0])
			if sim._present(seat) and not sim._players[seat].hand.is_empty():
				f.target = seat
				for id: int in sim._players[seat].hand:
					opts.append(sim._opt("reveal_and_discard", id, seat, f.effect, f.effect))
				break
			f.peers.pop_front()
	if opts.is_empty():
		sim._frames.pop_back()
		return
	sim._open(ASK, actor, opts, f)
	if f.effect == "jie_qizhi":
		sim._choice.private_read = sim._players[int(f.target)].hand.map(func(id: int) -> Dictionary:
			return Wu.face(sim, int(f.target), id))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if f.effect == "jie_jinqu":
		sim._frames.pop_back()
		_skill(sim, actor, "jie_jinqu")
		change(sim, int(op.target), 1, "jie_jinqu")
	else:
		f.peers.pop_front()
		_skill(sim, actor, "jie_qizhi")
		sim._discard_held(int(op.target), int(op.card), "jie_qizhi", false, false, actor)
