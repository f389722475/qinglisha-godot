extends SceneTree

const K := preload("res://rules/match_kernel.gd")
const R := preload("res://rules/replay_codec.gd")
const C := preload("res://content/identity_catalog.gd")
const L := C.Lantern
const BANK := [{"id": 17, "text": "十二生肖中，在虎之后的是哪一个？", "options": ["鼠", "兔", "猴"], "correct": 2}]
const FILL := ["club", 6, "lebu"]
const REMOVE := ["spade", 3, "guohe"]
const RIDDLE := ["heart", 3, L.RIDDLE]
const HEROES := ["zhangfei", "guanyu", "zhaoyun", "ganning"]
var checks := 0
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAILED: ", message)


func _fixture(clear: bool, bank: Array = BANK) -> K:
	var deck: Array = [REMOVE, REMOVE, REMOVE, REMOVE] if clear else [RIDDLE, RIDDLE, FILL, FILL]
	for i in 12:
		deck.append(FILL)
	deck.append(RIDDLE if clear else FILL)
	for i in 52:
		deck.append(FILL)
	var sim := K.new()
	_check(sim.start_card_lab(7639, HEROES[0], L.RULESET, {
		"riddles": bank, "heroes": HEROES, "roles": ["zhu", "fan", "nei", "zhong"], "deck": deck}), "Valid local question bank available")
	return sim


func _choice(sim: K, seat: int = -1) -> Dictionary:
	return sim.view_for(sim.waiting_seat() if seat < 0 else seat).decision


func _do(sim: K, d: Dictionary, opt: Dictionary) -> bool:
	var ok := bool(sim.submit(int(d.actor), int(d.request_id), int(d.revision), opt.id).ok)
	_check(ok and sim.audit_zones().is_empty(), "accepted without duplicate or lost physical cards: " + String(opt.id))
	return ok


func _send(sim: K, action: String, effect := "", target := -2) -> bool:
	var d := _choice(sim)
	for op: Dictionary in d.get("options", []):
		if op.action == action and (effect.is_empty() or op.effective == effect) and (target == -2 or op.target == target):
			return _do(sim, d, op)
	_check(false, "missing decision: %s/%s -> %s (%s)" % [action, effect, target, d.get("kind")])
	return false


func _answer(sim: K, d: Dictionary, value: int) -> bool:
	for op: Dictionary in d.get("options", []):
		if int(op.get("answer", 0)) == value:
			return _do(sim, d, op)
	_check(false, "answer not offered")
	return false


func _results(sim: K) -> Array:
	return sim.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == "rl_result")


func _points(sim: K, seat: int) -> int:
	return int(sim.view_for(0).players[seat].get("event_resources", {}).get("spirit", 0))


func _replay(sim: K) -> void:
	var record: Dictionary = JSON.parse_string(JSON.stringify(sim.replay_record()))
	_check(record.mode == L.MODE and R.validate_replay(record).ok, "same result after JSON/replaying overlapping requests")


func _rank_in_submission_order(bank: Array = BANK) -> void:
	var sim := _fixture(false, bank)
	if not _send(sim, "use", L.RIDDLE):
		return
	var request := _choice(sim, 3)
	_check(request.get("kind") == "rl_answer" and request.question.options.size() == 3 and not request.question.has("correct"),
		"another seat can already answer first without keys")
	if request.is_empty():
		return
	var first := _choice(sim, 1)
	var middle := _choice(sim, 2)
	_check(_choice(sim, 0).is_empty() and first.request_id == request.request_id and first.revision == request.revision
		and not first.has("rl_pending"), "same simultaneous request on each other seat, not caster")
	_check(not sim.submit(0, request.request_id, request.revision, request.options[0].id).ok,
		"caster cannot forge an answer under another seat's request token")
	_check(not sim.submit(2, request.request_id, request.revision, "rl_guess:forged").ok,
		"unoffered non-option is rejected")
	var question: Array = bank.filter(func(q: Dictionary) -> bool: return q.id == request.question.id)
	_check(question.size() == 1 and question[0].options == request.question.options, "offers the locally supplied options unchanged")
	var correct := int(question[0].correct)
	var wrong := 1 + correct % 3
	if not _answer(sim, request, correct):
		return
	_check(not sim.submit(3, request.request_id, request.revision, request.options[0].id).ok
		and _choice(sim, 3).is_empty() and _results(sim).is_empty() and _points(sim, 3) == 0,
		"duplicate answers rejected and no results before the whole group answers")
	var before: int = sim.view_for(2).hand.size()
	if not _answer(sim, first, correct) or not _answer(sim, middle, wrong):
		return
	var result: Dictionary = _results(sim)[0]
	_check(result.ranking == [{"seat": 3, "bonus": 3}, {"seat": 1, "bonus": 1}]
		and _points(sim, 3) == 3 and _points(sim, 1) == 1 and _points(sim, 0) == 0,
		"a later seat answered correctly first; prizes follow submission order")
	_check(sim.view_for(2).hand.size() == before - 1 and _points(sim, 0) == 0
		and _choice(sim).kind == "play", "randomly discards without a choice; no reward for one wrong vs two right")
	var serial := _results(sim).size()
	before = sim.view_for(0).hand.size()
	if not _send(sim, "recast", L.RIDDLE):
		return
	_check(_results(sim).size() == serial and sim.view_for(0).hand.size() == before, "recast draws one without a new quiz")
	_replay(sim)


func _penalty_and_tie(wrong_explicit: bool) -> void:
	var sim := _fixture(true)
	for i in 4:
		if not _send(sim, "use", "guohe", 1) or not _send(sim, "hidden", "", 1):
			return
	if not _send(sim, "use", L.RIDDLE):
		return
	var before: int = sim.view_for(0).hand.size()
	var before_two: int = sim.view_for(2).hand.size()
	for data: Array in [[2, 3 if wrong_explicit else 0], [3, 2], [1, 0]]:
		if not _answer(sim, _choice(sim, int(data[0])), int(data[1])):
			return
	_check(sim.view_for(0).players[1].hp == 3, "a nonanswering seat without discardable cards suffers one actual damage")
	_check(sim.view_for(2).hand.size() == before_two - 1, "a wrong or missed answer randomly discards one eligible card")
	var result: Dictionary = _results(sim)[0]
	_check(result.wrong == int(wrong_explicit) and result.unanswered == (1 if wrong_explicit else 2),
		"skipped answers are penalized but not reported as wrong submissions")
	_check(_points(sim, 0) == int(wrong_explicit) and sim.view_for(0).hand.size() == before + int(wrong_explicit),
		"wrong-equals-right grants the caster reward; missed answers alone do not bridge the count")
	_replay(sim)


func _run() -> void:
	for invalid: Variant in [null, [], [BANK[0], BANK[0]], [{"id": 1, "text": "x", "correct": 0, "options": ["a", "b", "c"]}]]:
		var sim := K.new()
		_check(not sim.start_card_lab(7639, HEROES[0], L.RULESET, {"riddles": invalid}), "malformed local question bank rejected")
	_rank_in_submission_order()
	_penalty_and_tie(true)
	_penalty_and_tie(false)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--native-bank="):
			var path := arg.trim_prefix("--native-bank=")
			var text := FileAccess.get_file_as_string(path)
			var bank := L.normalize_bank(JSON.parse_string(text))
			_check(text.sha256_text() == "ad184fbd6626be81b13ceacc6b419067e0319248fa044ea781d2622c3518a489"
				and bank.size() == 78, "validated every original-bank row against pinned input")
			if bank.size() == 78:
				_rank_in_submission_order(bank)
				print("PC_LANTERN_NATIVE_BANK: 78 questions, same rules exercised with a real imported question")
	if errors == 0:
		print("PC_LANTERN PASS: simultaneous answers, ranked awards, recast and penalties, %d assertions" % checks)
		quit()
	else:
		printerr("PC_LANTERN FAIL: ", errors, "/", checks)
		quit(1)
