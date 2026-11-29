extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Natural 军争八人, with an actual defensive mount to remove incoming range.
const Archer := preload("res://rules/pc_native_mougong_archer_rules.gd")
const LEGACY := "native-military-forms-39"


func _run() -> void:
	var save_to := ""
	var verify := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="): save_to = arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="): verify = arg.trim_prefix("--verify-legacy=")
	var ok := baseline(save_to) if not save_to.is_empty() else (
		verify_old(verify) and session_self() and mount_and_backwater())
	print(("PC_JIEFAN_105_LEGACY_" if not save_to.is_empty() else "PC_JIEFAN_105_RULES_")
		+ ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func start_archer() -> bool:
	k = K.new()
	var heroes := [626,3,4,5,7,8,9,10].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id: int in 120:
		deck.append(["heart", id % 13 + 1, "dilu" if id == 0 else "shan"])
	return (check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"real military eight")
		and reach(0,"play"))


func strict(version: String) -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and tape.form_rules == version
		and REPLAY.validate_replay(tape,true).ok and k.audit_zones().is_empty(),
		"strict JSON replay and physical zone audit: " + version)


func baseline(path: String) -> bool:
	if not (path.is_absolute_path() and not FileAccess.file_exists(path) and start_archer()
		and k._military_form_revision == LEGACY and play("use",0,0)
		and play(Archer.PLAY) and decision().get("stage") == "jie_peer" and play("choose_peer",-1,0)
		and check(decision().get("reachers") == [], "historically offered self with zero reachers")
		and play("jie_draw") and strict(LEGACY)): return false
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(k.replay_record(),"  "))
	file.close()
	return true


func verify_old(path: String) -> bool:
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return check(tape is Dictionary and tape.form_rules == LEGACY and REPLAY.validate_replay(tape,true).ok,
		"historical two-step cast still replays")


func self_cast() -> Dictionary:
	return offer(Archer.PLAY,-1,0)


func session_self() -> bool:
	if not start_archer(): return false
	var old := decision()
	var before: int = k.replay_record().commands.size()
	var cards: int = k.view_for(0).hand.size()
	var choice := self_cast()
	if not check(not choice.is_empty(), "self is offered when other seats reach it"): return false
	host = Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var accepted := host.local_choice(old.request_id,old.revision,choice.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	var ask := decision()
	if not check(accepted and k.replay_record().commands.size() == before + 1
		and ask.get("stage") == "jie_choice" and ask.get("actor") == 0
		and ask.get("reachers", []).size() == 2
		and k.view_for(1).decision.is_empty(), "one MatchSession receipt leads directly to self's private choice"):
		return false
	return play("jie_draw") and check(k.view_for(0).hand.size() == cards + 2
		and decision().kind == "play" and offer(Archer.PLAY).is_empty(), "draw exactly 2 and consume this phase's use") \
		and k._native_105_skill_cast_rules() and strict(k._military_form_revision)


func mount_and_backwater() -> bool:
	if not (start_archer() and play("use",0,0)): return false
	var before: int = k.replay_record().commands.size()
	if not check(self_cast().is_empty()
		and not submit(k._opt(Archer.PLAY,-1,0,Archer.JIE,Archer.JIE).id).ok
		and not submit(k._opt(Archer.PLAY,-1,-1,Archer.JIE,Archer.JIE).id).ok
		and k.replay_record().commands.size() == before, "defensive mount removes self; forged self and targetless casts spend nothing"):
		return false
	var peer := 1
	var target_hand: int = k.view_for(peer).hand.size()
	if not play(Archer.PLAY,-1,peer): return false
	var ask := decision()
	if not check(ask.get("actor") == peer and ask.get("stage") == "jie_choice"
		and ask.get("reachers") == [0,2] and k.view_for(0).decision.is_empty(),
		"target chooses; counted reach is incoming and does not include the target"): return false
	if not play("jie_backwater"): return false
	for seat: int in [0,2]:
		if not check(decision().get("actor") == seat and decision().get("stage") == "jie_pay",
			"only incoming reacher pays: %d" % seat) or not play("discard"): return false
	return check(k.view_for(peer).hand.size() == target_hand + 2 and k._players[0].get("b11_jie_locked",false)
		and offer(Archer.PLAY).is_empty(), "backwater completes existing discards/draw and locks the skill") \
		and k._native_105_skill_cast_rules() and strict(k._military_form_revision)
