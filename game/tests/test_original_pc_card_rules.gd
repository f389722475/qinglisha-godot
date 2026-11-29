extends SceneTree
## Acceptance for the full local identity deck. Rule fixtures use recorded
## initial decks and public decisions; do not mutate a running game's zones.

const C := preload("res://content/identity_catalog.gd")
const K := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Art := preload("res://presentation/original_pc/hand/hand_art.gd")
const Calls := preload("res://appearance/pc_card_calls.gd")
const Played := preload("res://presentation/original_pc/table/played_stack.gd")
const SWEEP := 40
var _errors := 0
var _seen: Dictionary = {}
var _faces: Dictionary = {}
var _matrix: Dictionary = {}
var _offer_counts: Dictionary = {}


func _initialize() -> void:
	_printed_deck()
	_ox_recast()
	_harvest()
	_lion_replace()
	_lion_snatch()
	_lion_axe()
	_lion_as_sha()
	_shuffled_matches()
	_write_matrix()
	print("PC_CARD_RULES %s: %d physical specs, %d/%d faces used or played, %d shuffled matches" % [
		"PASS" if _errors == 0 else "FAIL", C.identity_deck(C.PC_CARD_RULES).size(), _seen.size(), _faces.size(), SWEEP])
	quit(int(_errors > 0))


func _printed_deck() -> void:
	var deck := C.identity_deck(C.PC_CARD_RULES)
	var counts := {}
	var tile := Tile.new()
	for id in deck.size():
		var row: Array = deck[id]
		var kind: String = C.CARDS[row[2]].kind
		var card := {"id": id, "type": row[2], "suit": row[0], "rank": row[1], "nature": row[3] if row.size() == 4 else ""}
		var key := _face(card)
		_faces[key] = true
		if not _matrix.has(key):
			var female := Calls.path(card.type, card.nature, {"hero": "sunshangxiang", "avatar": {"female": true}})
			var male := Calls.path(card.type, card.nature, {"hero": "liubei", "avatar": {"female": false}})
			_matrix[key] = {"name": C.card_name(card.type, card.nature), "type": card.type,
				"nature": card.nature, "kind": kind, "specs": [], "face_atlas_layers": [],
				"use_or_response_counts": {}, "voice_male": male, "voice_female": female}
			for call: String in [female, male]:
				if not call.is_empty():
					_ok(FileAccess.file_exists("res://assets/local/" + call), "voice asset: " + call)
		_matrix[key].specs.append([id, card.suit, card.rank])
		counts[kind] = counts.get(kind, 0) + 1
		tile.setup(card, true, false)
		if not _ok(tile._layers.size() >= 4 and not tile._description.is_empty(), "native face setup: " + str(row)):
			break
		if _matrix[key].face_atlas_layers.is_empty():
			for layer: Dictionary in tile._layers:
				_matrix[key].face_atlas_layers.append({"frame": String(layer.frame), "xy": [layer.at.x, layer.at.y]})
		for layer: Dictionary in tile._layers:
			var rect := Art.frame_texture(layer.frame)
			if not _ok(rect.atlas != null and rect.region.has_area(), "atlas frame: " + str(layer.frame)):
				break
	tile.free()
	_ok(deck == C.identity_deck(C.PC_SKILLS_RULESET) and deck.size() == 161 and _faces.size() == 44,
		"all 161 printed specs retained in the exact same order")
	_ok(counts == {"basic": 85, "trick": 43, "delayed": 7, "weapon": 12, "armor": 6,
		"offensive_mount": 3, "defensive_mount": 4, "treasure": 1}, "printed category counts")


func _ox_recast() -> void:
	var rows := {0: _row("muniu"), 1: _row("tiesuo"), 2: _row("tiesuo")}
	var s := _fixture(rows)
	if s == null or not _pick(s, "use", 0) or not _pick(s, "store", 1) or not _pick(s, "pass"):
		return
	var v := s.view_for(0)
	var d: Dictionary = v.decision
	var before := s.fingerprint()
	var forged := s.submit(0, int(d.request_id), int(d.revision), "recast:1:-1:tiesuo:")
	_ok(not forged.ok and s.fingerprint() == before and int(v.cargo[0].id) == 1 and s.view_for(1).cargo.is_empty(),
		"grain cannot be recast; forged request leaves state and privacy intact")
	if not _pick(s, "recast", 2) or not _pick(s, "use", 1, 0, "tiesuo"):
		return
	v = s.view_for(0)
	_ok(v.players[0].linked and v.cargo.is_empty() and _events(s, "discard").back().reason == "recast",
		"actual hand reforge works and the grain can still be used as Chain")
	_ok(Replay.validate_replay(s.replay_record(), true).ok and not Replay.validate_replay(s.replay_record(), false).ok,
		"same v17 actions replay; injected deck is refused in production")


func _harvest() -> void:
	for available in [2, 4]:
		var s := _fixture({0: _row("wugu")}, [], [4,4,4,4], 18 + available)
		if s == null or not _pick(s, "use", 0):
			return
		if available == 2:
			var v := s.view_for(0)
			_ok(v.deck_count == 2 and v.discard_count == 1 and not v.has("harvest") and v.decision.kind == "play"
				and _events(s, "harvest_short").size() == 1 and _events(s, "harvest_take").is_empty(),
				"short Harvest leaves both deck cards in place; the trick finishes without a partial reward")
			continue
		_ok(s.view_for(0).harvest.slots.size() == 4, "exact count opens the normal Harvest panel")
		for id in [18, 19, 20]:
			if not _pick(s, "harvest_take", id):
				return
		var taken := _events(s, "harvest_take")
		_ok(taken.size() == 4 and taken.back().shown.id == 21 and taken.back().automatic
			and s.view_for(0).discard_count == 1 and not s.view_for(0).has("harvest"),
			"last eligible seat gains the last face; no leftover image or stranded card")


func _lion_replace() -> void:
	var s := _fixture({0: _row("baiyin"), 1: _row("bagua")}, [], [2,4,4,4])
	if s == null or not _pick(s, "use", 0):
		return
	_ok(_events(s, "heal").is_empty(), "putting a Lion into the slot is not a recovery")
	if not _pick(s, "use", 1):
		return
	var loss := _events(s, "discard").back() as Dictionary
	var equip := _events(s, "equip").back() as Dictionary
	var heals := _events(s, "heal")
	_ok(loss.shown.id == 0 and loss.reason == "replace" and equip.card == "bagua"
		and heals.size() == 1 and loss.seq < equip.seq and equip.seq < heals[0].seq
		and heals[0].card == "baiyin" and s.view_for(0).players[0].hp == 3, "complete armor replacement before Lion heal")


func _lion_snatch() -> void:
	var s := _fixture({0: _row("shunshou"), 4: _row("baiyin")}, [], [4,2,4,4])
	if s == null or not _end(s) or not _pick(s, "use", 4):
		return
	for seat in [1,2,3]:
		if not _end(s, seat):
			return
	if not _pick(s, "use", 0, 1) or not _pick(s, "remove_armor"):
		return
	var received := _events(s, "snatch_taken")
	var healed := _events(s, "heal")
	_ok(received.size() == 1 and received[0].shown.id == 4 and received[0].seq < healed[0].seq
		and healed[0].target == 1 and s.view_for(0).players[1].hp == 3, "Snatch transfers Lion to hand before old wearer heals")


func _lion_axe() -> void:
	var s := _fixture({0: _row("guanshi"), 1: _row("baiyin"), 2: _row("sha"), 4: _row("shan")},
		[], [2,4,4,4])
	if s == null or not _pick(s, "use", 0) or not _pick(s, "use", 1) or not _pick(s, "use", 2, 1):
		return
	if not _pick(s, "respond", 4) or not _pick(s, "discard", 1):
		return
	_ok(_events(s, "heal").is_empty() and s.view_for(0).players[0].armor.id == 1, "first Axe pick alone is not a committed payment")
	if not _pick(s, "discard", 3):
		return
	var paid := _events(s, "discard")
	var heal := _events(s, "heal")
	var hit := _events(s, "damage")
	_ok(paid.size() == 2 and paid[0].shown.id == 1 and paid[1].shown.id == 3 and heal.size() == 1
		and hit.size() == 1 and paid[1].seq < heal[0].seq and heal[0].seq < hit[0].seq
		and hit[0].target == 1, "both Axe costs move, then Lion heals, then same Sha deals damage")


func _lion_as_sha() -> void:
	# Test a legal red fixture (not a change to the standard deck's black Lion).
	var s := _fixture({0: _row("baiyin", "heart")}, ["guanyu","zhangfei","zhaoyun","ganning"], [2,4,4,4])
	if s == null or not _pick(s, "use", 0, 0, "baiyin") or not _pick(s, "use", 0, 1, "sha"):
		return
	var used := _events(s, "use").back() as Dictionary
	var healed := _events(s, "heal")
	_ok(used.shown.id == 0 and used.card == "sha" and used.virtual and healed.size() == 1
		and healed[0].target == 0 and s.view_for(0).players[0].armor.is_empty(),
		"Lion used as a Sha material still heals its old wearer once")


func _shuffled_matches() -> void:
	for n in range(1, SWEEP + 1):
		var hero: String = C.identity_heroes(true)[n % 8]
		var s := Replay.start_record(_header(n * 391, hero, {}), false)
		if not _ok(s != null, "natural deck seed %d" % n):
			return
		var last := 0
		for count in 1800:
			if s.finished():
				break
			var actor := s.waiting_seat()
			var v := s.view_for(actor)
			var op := AI.pick(v)
			var label := "%s/%s/%s" % [v.decision.kind, op.get("action", ""), op.get("effective", "")]
			_offer_counts[label] = _offer_counts.get(label, 0) + 1
			if not _ok(not op.is_empty() and s.submit(actor, int(v.decision.request_id), int(v.revision), op.id).ok
					and s.audit_zones().is_empty(), "offered action + all physical zones: seed %d step %d" % [n, count]):
				return
			var tail := s.view_for(actor).events as Array
			for i in range(tail.size() - 1, -1, -1):
				var event: Dictionary = tail[i]
				if int(event.seq) <= last:
					break
				_track_face(event)
			last = int(tail.back().seq)
		if not _ok(s.finished(), "no stuck request: seed %d" % n):
			return
		if n % 10 == 0:
			_ok(Replay.validate_replay(s.replay_record(), false).ok, "complete shuffled replay: seed %d" % n)
	print("PC_CARD_AI_COVERAGE ", _seen.size(), "/", _faces.size())
	# The policy tends to recast Chain. Pick its legal targeted use from a
	# naturally shuffled hand, not a synthetic event or a modified AI.
	var chain := Replay.start_record(_header(3926, "zhangfei", {}), false)
	if _ok(chain != null and chain.waiting_seat() == 0, "natural Chain witness") and _pick(chain, "use", 103, 0, "tiesuo"):
		for event: Dictionary in chain.view_for(0).events:
			_track_face(event)
	var missing := _faces.keys().filter(func(key: String) -> bool: return not _seen.has(key))
	_ok(missing.is_empty(), "faces not played or responded with: " + str(missing))


func _track_face(event: Dictionary) -> void:
	if event.kind in ["use", "respond"] and not event.virtual and event.has("shown"):
		var key := _face(event.shown)
		_seen[key] = true
		if _matrix.has(key):
			var counts: Dictionary = _matrix[key].use_or_response_counts
			counts[event.kind] = counts.get(event.kind, 0) + 1
			# Physical, already revealed card accepted by the real mixed battle
			# renderer. It is not proof that it landed on a rendered frame.
			_ok(Played.public_face(event, 8), "public face: " + key)


func _write_matrix() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--card-matrix="):
			continue
		var file := FileAccess.open(arg.trim_prefix("--card-matrix="), FileAccess.WRITE)
		if not _ok(file != null, "write audit inventory"):
			return
		file.store_string(JSON.stringify({"faces": _matrix, "decisions": _offer_counts}, "  ", true))
		file.close()


func _header(seed_value: int, hero: String, setup: Dictionary) -> Dictionary:
	setup.opening_redraw = "disabled"
	return {"schema": 2, "ruleset": C.PC_CARD_RULES, "mode": "identity", "seed": seed_value,
		"hero": hero, "setup": setup}


func _row(card: String, suit := "club") -> Array:
	return [suit, 5, card]


func _fixture(rows: Dictionary, heroes := [], hp := [4,4,4,4], size := 48) -> K:
	var deck := []
	for i in size:
		deck.append(rows.get(i, _row("bagua")))
	var roster := heroes if not heroes.is_empty() else ["zhangfei","guanyu","zhaoyun","ganning"]
	var sim := Replay.start_record(_header(17, roster[0],
		{"deck": deck, "heroes": roster, "hp": hp, "roles": ["zhu","fan","nei","zhong"]}), true)
	_ok(sim != null, "start v17 fixture")
	return sim


func _face(card: Dictionary) -> String:
	return str(card.type) + ":" + str(card.get("nature", ""))


func _events(sim: K, kind: String) -> Array:
	return sim.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _pick(sim: K, action: String, id := -1, target := -1, effective := "") -> bool:
	var actor := sim.waiting_seat()
	var d := sim.view_for(actor).decision as Dictionary
	for op: Dictionary in d.get("options", []):
		if (op.action == action and (id < 0 or op.card == id) and (target < 0 or op.target == target)
				and (effective.is_empty() or op.effective == effective)):
			return _ok(sim.submit(actor, int(d.request_id), int(d.revision), op.id).ok and sim.audit_zones().is_empty(), "valid " + op.id)
	return _ok(false, "missing %s card=%d target=%d effect=%s at seat %d in %s" % [action,id,target,effective,actor,d.get("kind")])


func _end(sim: K, seat := 0) -> bool:
	if not _ok(sim.waiting_seat() == seat, "end turn only for the intended seat") or not _pick(sim, "end"):
		return false
	for i in 20:
		if sim.waiting_seat() != seat or sim.view_for(seat).decision.kind != "discard":
			return true
		var hand: Array = sim.view_for(seat).hand
		if not _pick(sim, "discard", int(hand.back().id)):
			return false
	return _ok(false, "discard phase did not end")


func _ok(value: bool, message: String) -> bool:
	if not value:
		_errors += 1
		push_error("PC_CARD_RULES: " + message)
	return value
