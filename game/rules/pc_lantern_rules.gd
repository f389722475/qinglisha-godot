extends RefCounted
## One cohort of simultaneous answers is one request. The first correct
## answer means the first received accepted command, not lowest seat index.

const L := preload("res://content/pc_lantern_cards.gd")
const EC := preload("res://rules/pc_event_rules.gd")
const ANSWER := "rl_answer"
const STEPS := ["rl_penalty"]


static func begin(sim, f: Dictionary) -> void:
	var source := int(f.source)
	var contestants: Array[int] = []
	for offset: int in range(1, sim._seat_count):
		var seat: int = (source + offset) % sim._seat_count
		if sim._present(seat):
			contestants.append(seat)
	if contestants.is_empty():
		f.step = "finish"
		return
	var bank: Array = sim._setup.riddles
	f.rl_question = bank[sim._rng.pick(bank.size())]
	f.rl_contestants = contestants
	f.rl_answers = []
	f.rl_index = 0
	var opts: Array[Dictionary] = []
	for i: int in 3:
		var op: Dictionary = sim._opt("rl_guess", -1, -1, L.RIDDLE)
		op.answer = i + 1
		op.id += ":%d" % op.answer
		opts.append(op)
	opts.append(sim._opt("pass"))
	sim._open(ANSWER, contestants[0], opts, f)
	var q: Dictionary = f.rl_question
	sim._choice.question = {"id": q.id, "text": q.text, "options": q.options.duplicate()}
	sim._choice.rl_pending = contestants.duplicate()
	sim._emit("rl_started", {"actor": source, "card": L.RIDDLE, "amount": contestants.size()})
	f.step = "rl_begin"


static func answer(sim, f: Dictionary, seat: int, op: Dictionary) -> void:
	f.rl_answers.append({"seat": seat, "answer": int(op.get("answer", 0))})
	var pending: Array = sim._choice.rl_pending
	pending.erase(seat)
	if not pending.is_empty():
		sim._choice.actor = pending[0]
		return
	sim._choice = {}
	settle_answers(sim, f)


static func settle_answers(sim, f: Dictionary) -> void:
	var correct := int(f.rl_question.correct)
	var ranking: Array[Dictionary] = []
	var right := 0
	var wrong := 0
	var unanswered := 0
	var penalized: Array[int] = []
	for row: Dictionary in f.rl_answers:
		var answer_id := int(row.answer)
		var seat := int(row.seat)
		if answer_id == correct:
			ranking.append({"seat": seat, "bonus": 3 if right == 0 else 1})
			right += 1
		elif answer_id == 0:
			unanswered += 1
			penalized.append(seat)
		else:
			wrong += 1
			penalized.append(seat)
	sim._emit("rl_result", {"actor": int(f.source), "card": L.RIDDLE, "question_id": int(f.rl_question.id),
		"correct": correct, "ranking": ranking, "wrong": wrong, "unanswered": unanswered})
	for row: Dictionary in ranking:
		if sim._present(int(row.seat)):
			EC.add_resource(sim, int(row.seat), "spirit", int(row.bonus), L.RIDDLE)
	# Separate wrong submissions from skipped/timeouts: the text only
	# combines both under penalty, not in the caster's count comparison.
	f.rl_wrong = wrong
	f.rl_right = right
	f.rl_penalty = f.rl_contestants.filter(func(seat: int) -> bool: return penalized.has(seat))
	f.step = "rl_penalty"


static func step(sim, f: Dictionary) -> void:
	# The initial answer gate remains open until all respondents submit.
	assert(f.step == "rl_penalty")
	while int(f.rl_index) < f.rl_penalty.size():
		var target := int(f.rl_penalty[f.rl_index])
		f.rl_index += 1
		if not sim._present(target):
			continue
		var discardable: Array[int] = []
		for id: int in sim._owned_cards(target):
			if sim._players[target].hand.has(id) or sim._equip_slots().any(func(slot: String) -> bool:
					return int(sim._players[target][slot]) == id):
				discardable.append(id)
		if discardable.is_empty():
			sim._new_frame("damage", {"source": -1, "target": target, "material": -1,
				"amount": 1, "effect": L.RIDDLE})
			return
		# BrawlCfg "花灯游街": random from the eligible held cards, not a choice.
		var id: int = discardable[sim._rng.pick(discardable.size())]
		sim._discard_held(target, id, L.RIDDLE)
	f.step = "finish"
	var actor := int(f.source)
	if int(f.rl_wrong) >= int(f.rl_right) and sim._present(actor):
		EC.add_resource(sim, actor, "spirit", 1, L.RIDDLE)
		sim._draw(actor, 1)
