extends SceneTree
const Session := preload("res://application/match_session.gd")
const AI := preload("res://rules/identity_ai.gd")
var checks := 0
var errors := 0
var pending := true
var asks := 0

func _initialize() -> void: run.call_deferred()

func verify(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(note)

func busy() -> bool:
	asks += 1
	return pending

func go_to_bot(session: Session) -> bool:
	for seed in range(9,25):
		if not session.start_live(seed, "guanyu"): continue
		session._timer.stop()
		for i in 12:
			var actor: int = session._kernel.waiting_seat()
			if actor > 0: return true
			if actor < 0: break
			var view: Dictionary = session.current_view()
			var option := AI.pick(view)
			if option.is_empty() or not session.local_choice(view.decision.request_id,view.decision.revision,option.id):
				break
			session._timer.stop()
	return false

func run() -> void:
	var session := Session.new()
	root.add_child(session)
	session.settlement_motion_pending = busy
	if not go_to_bot(session):
		verify(false,"fixture has no actual bot decision")
		quit(1)
		return
	var record: Array = session._kernel.replay_record().commands
	var saved := record.size()
	session._tick()
	verify(session._kernel.replay_record().commands.size()==saved
		and session._settlement_hold_until>0 and not session._timer.is_stopped() and asks==1,
		"wait does not advance an actual bot rule request or tape")
	var deadline := session._settlement_hold_until
	session._tick()
	verify(session._settlement_hold_until==deadline and asks==2,"wait checks keep the same deadline")
	pending = false
	session._tick()
	verify(session._kernel.replay_record().commands.size()==saved+1,"display completion releases exactly one real AI command")
	if go_to_bot(session):
		pending = true
		session._tick()
		var cap := session._settlement_hold_until
		verify(not session._wait_for_settlement_motion(cap),"bounded presentation timeout never deadlocks a match")
		var now_size: int = session._kernel.replay_record().commands.size()
		session._settlement_hold_until = Time.get_ticks_msec()-1
		session._tick()
		verify(session._kernel.replay_record().commands.size()==now_size+1,"stuck display still submits one legal bot command")
	else:
		verify(false,"cannot establish second bot request")
	session.stop()
	print("NATIVE_SETTLEMENT_PACING checks=",checks," errors=",errors)
	quit(1 if errors else 0)

