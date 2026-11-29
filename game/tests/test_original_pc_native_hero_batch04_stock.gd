extends SceneTree
## Full-room phase gate. Each candidate must actually be the local hero at least once.
## In every room the normal AI uses only its seat projection; record is replayed into a new kernel.
const K := preload("res://rules/match_kernel.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Cohort := preload("res://content/pc_hero_batch04.gd")
const Roster := preload("res://content/pc_hero_batch01.gd")
const Replay := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var cohort := Cohort.ROWS.keys().map(func(id: int) -> String: return "pc_hero_%d" % id)
	var roster := Roster.roster(Roster.REVISION_B4_V1)
	if cohort.size() != 123 or Cohort.SPELLS.size() != 235 or roster.size() != 490 or not cohort.all(func(id: String) -> bool: return roster.has(id)):
		push_error("PHASE04 roster is not the complete 123-role cohort")
		quit(1)
		return
	var all: Array = cohort.duplicate()
	for hero: String in roster:
		if hero not in cohort:
			all.append(hero)
	var first := 0 if args.is_empty() else int(args[0])
	var last := cohort.size() if args.is_empty() else int(args[1]) if args.size() == 2 else -1
	if first < 0 or first >= last or last > all.size():
		push_error("expected optional half-open range -- FIRST LAST")
		quit(1)
		return
	for i in range(first, last):
		var hero := String(all[i])
		var seed_value := 7187 + 757 * i
		var mode := Army.FIVE if i % 2 == 0 else Army.EIGHT
		print("PHASE04_BEGIN ", i, " ", hero, " ", mode, " seed=", seed_value)
		var sim := K.new()
		if not sim.start_military_hero_batch(seed_value, hero, mode, {}, Roster.REVISION_B4_V1) or sim.view_for(0).players[0].hero != hero:
			_fail("start", i, sim)
			return
		var clicked := {}
		var observed := {}
		var last_seq := -1
		var trace: Array[String] = []
		var history: Array[String] = []
		for n in K.REPLAY_LIMIT:
			if sim.finished():
				break
			var actor := sim.waiting_seat()
			if actor < 0:
				_fail("no decision", i, sim)
				return
			var view := sim.view_for(actor)
			var chosen: Dictionary = AI.pick(view)
			if chosen.is_empty():
				_fail("AI chose no legal operation", i, sim)
				return
			var op := String(chosen.id)
			var signature := "%d:%d:%s:%s" % [sim._turn, actor, view.decision.kind, op]
			trace.append(signature)
			if trace.size() > 12:
				trace.pop_front()
			if n > 0 and n % 125 == 0:
				print("PHASE04_TICK ", i, " cmds=", n, " ", signature)
			history.append("%d %s" % [n, signature])
			if history.size() > 25:
				history.pop_front()
			var applied: Dictionary = sim.submit(actor, view.decision.request_id, view.decision.revision, op)
			if applied.ok and chosen.get("action", "") != "pass" and not String(chosen.get("skill", "")).is_empty():
				clicked[String(chosen.skill)] = true
			for j in range(sim._events.size() - 1, -1, -1):
				var ev: Dictionary = sim._events[j]
				if int(ev.seq) <= last_seq:
					break
				if not String(ev.get("skill", "")).is_empty():
					observed[String(ev.skill)] = true
			last_seq = sim._event_serial
			var bad := sim.audit_zones()
			if not applied.ok or not bad.is_empty():
				print("CHOICES ", history, " ERROR=", applied.get("reason", ""), " ZONES=", bad)
				_fail("command/ownership", i, sim)
				return
		var record := sim.replay_record()
		if not sim.finished():
			print("TRAIL ", trace)
			_fail("no terminal game", i, sim)
			return
		var replay := Replay.validate_replay(record, false)
		if not replay.ok or replay.get("hash", "") != sim.fingerprint() or replay.get("winner", "") != sim.view_for(0).winner:
			print("REPLAY ", replay)
			_fail("replay divergence", i, sim)
			return
		print("PHASE04_SKILLS ", JSON.stringify({"actions": clicked.keys(), "events": observed.keys()}))
		print("PHASE04_MATCH ", i, " ", hero, " mode=", mode, " seed=", seed_value, " commands=", record.commands.size(), " winner=", sim.view_for(0).winner, " hash=", replay.hash)
	print("PHASE04_RANGE_PASS ", first, " ", last)
	quit(0)


func _fail(what: String, i: int, sim: K) -> void:
	print("PHASE04_FAILURE ", what, " index=", i, " phase=", sim._phase, " turn=", sim._turn)
	if not sim._frames.is_empty():
		var last: Dictionary = sim._frames.back()
		print("TOP ", last.kind, " ", last.get("effect",""), " ", last.get("step",""), " ", last.get("source",-1), " ", last.get("target",-1))
	if not sim._choice.is_empty():
		print("WINDOW ", sim._choice.kind, " ", sim._choice.get("stage", ""), " actor=", sim._choice.actor)
	quit(1)
