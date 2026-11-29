extends SceneTree
## One unedited six-seat deck and deterministic AI; v1 follows identical
## commands up to the boundary. No injected stage, damage or physical cards.

const Kernel := preload("res://rules/match_kernel.gd")
const AI := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Practice := preload("res://rules/pc_country_practice_rules.gd")
const Country := preload("res://content/country_catalog.gd")
const MAIN := "gz_32046"
const VICE := "gz_32047"
const SEED := 42

var _checks := 0
var _errors := 0


static func preferred(view: Dictionary) -> Dictionary:
	var choice := AI.pick(view)
	if int(view.viewer) != 0 or not view.get("country_fierce", false):
		return choice
	# At seat 0 deliberately exercise the two conversions via legal input.
	for c: Dictionary in view.hand:
		if c.type != "tao":
			continue
		for op: Dictionary in view.decision.options:
			if op.card == c.id and op.effective in ["sha", "shan"]:
				choice = op
	return choice


func _initialize() -> void:
	_run.call_deferred()


func _ok(ok: bool, detail: String) -> bool:
	_checks += 1
	if not ok:
		_errors += 1
		push_error(detail)
	return ok


func _run() -> void:
	_check_entry_predicate()
	_finish_one_match()
	print("PC_COUNTRY_FIERCE_RULES %s checks=%d errors=%d" % ["PASS" if _errors == 0 else "FAIL", _checks, _errors])
	quit(0 if _errors == 0 else 1)


func _check_entry_predicate() -> void:
	var a := {"alive": true, "role": "wei", "gz_origin": "wei"}
	var b := {"alive": true, "role": "", "gz_origin": "wei"}
	var c := {"alive": true, "role": "", "gz_origin": "wei"}
	var d := {"alive": true, "role": "wild_4", "gz_origin": "wei"}
	_ok(not Practice.fierce_endgame([a]), "not a one-survivor effect")
	_ok(not Practice.fierce_endgame([a, b, c, d]), "six seats require three or fewer survivors")
	_ok(Practice.fierce_endgame([a, b, c]), "two unrevealed seats do not disclose or compare their hidden camp")
	b.role = "wei"
	_ok(not Practice.fierce_endgame([a, b, c]), "two alive public allies block the transition")
	b.alive = false
	c.role = "wild_5"
	_ok(Practice.fierce_endgame([a, b, c, d]), "dead ally ignored; distinct wild identities are separate")


func _finish_one_match() -> void:
	var k := Kernel.new()
	var v1 := Kernel.new()
	if not _ok(k.start_country_practice(SEED, MAIN, VICE, {}, Country.FIERCE)
			and v1.start_country_practice(SEED, MAIN, VICE), "both versions start with the pinned real deck"):
		return
	_ok(Country.RECORD_NAMES[Country.STANDARD] != Country.RECORD_NAMES[Country.FIERCE], "last replay slots are isolated")
	var entry := {}
	var seen := {}
	var seq := 0
	var both_before := true
	var controlled := true
	var no_rescue_peach := true
	var source := {}
	var all_seats_see_stage := true
	var turn_when_entry := -1
	var local_used: Array[Dictionary] = []
	for i in 500:
		var seat := k.waiting_seat()
		var v := k.view_for(maxi(seat, 0))
		if v.country_fierce:
			var snapshot := k.view_for((v.active + 1) % 6)
			all_seats_see_stage = all_seats_see_stage and snapshot.country_fierce
			if seat >= 0:
				no_rescue_peach = no_rescue_peach and k._responses(seat, "tao").is_empty()
				no_rescue_peach = no_rescue_peach and v.decision.options.all(func(o: Dictionary) -> bool:
					return o.effective != "tao" or (o.card < 0 and o.skill == "gz_bond"))
		for e: Dictionary in v.events:
			if int(e.seq) <= seq:
				continue
			seq = int(e.seq)
			if e.kind == "phase" and e.phase == "prepare":
				source = e
			if e.kind == "gz_fierce":
				_ok(entry.is_empty() and source.seq == e.seq - 1 and source.actor == e.actor
					and source.turn == e.turn and v.active == e.actor, "only the next turn's prepare boundary triggers stage")
				entry = e
				turn_when_entry = i
			if (e.kind in ["use", "respond"] and e.get("shown", {}).get("type") == "tao"
					and e.card in ["sha", "shan"]):
				controlled = controlled and e.virtual and not e.has("nature") and e.shown.rank > 0
				seen[e.kind + ":" + e.card] = true
				if e.actor == 0:
					local_used.append(e)
		if seat < 0:
			break
		if v.country_fierce and seat == 0:
			_ok(k.audit_zones().is_empty(), "all physical cards conserved in local windows after conversion")
		var op := preferred(v)
		var request: Dictionary = v.decision
		if not v.country_fierce:
			var prior := v1.view_for(seat)
			both_before = both_before and prior.decision == request and not prior.has("country_fierce")
			var sent := v1.submit(seat, int(request.request_id), int(request.revision), op.id)
			both_before = both_before and sent.ok
		if not _ok(not op.is_empty() and k.submit(seat, int(request.request_id), int(request.revision), op.id).ok,
				"deterministic legal input for seat %d at revision %d" % [seat, v.revision]):
			break
	_ok(both_before and not entry.is_empty() and not v1.view_for(0).has("country_fierce"),
		"strict v1 behaviour and no false activation before the original public checkpoint")
	_ok(no_rescue_peach and all_seats_see_stage, "physical Peach never heals; only public live status is projected")
	_ok(controlled and seen.has("use:sha") and seen.has("respond:shan") and local_used.size() >= 2,
		"two derived actions carry the unchanged peach material, correct suit/rank and no elemental subtype")
	_ok(k.finished() and k.audit_zones().is_empty(), "settled real match, conserved material and stable ending")
	var record := k.replay_record()
	var result := Replay.validate_replay(record, false)
	_ok(result.ok and result.hash == k.fingerprint() and record.setup == {"gz_deputy": VICE}, "v2 real sequence replays without hand fixtures")
	var wrong := record.duplicate(true)
	wrong.ruleset = Country.STANDARD
	_ok(not Replay.validate_replay(wrong, false).ok, "cannot open the new transition as a legacy ruleset")
	print("PC_COUNTRY_FIERCE_SEED ", JSON.stringify({"seed": SEED, "entry": entry, "index": turn_when_entry,
		"commands": record.commands.size(), "hash": record.hash, "local_uses": local_used, "forms": seen, "winner": k._winner}))
