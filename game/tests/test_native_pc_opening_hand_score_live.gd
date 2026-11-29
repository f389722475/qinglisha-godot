extends "res://tests/test_native_pc_army_opening_redraw_live.gd"
const Grade := preload("res://presentation/original_pc/hud/opening_hand_grade.gd")
const Badge := preload("res://presentation/original_pc/hud/opening_hand_score_badge.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture),"isolated Windows frame"):
		quit(2)
		return
	create_timer(35.0).timeout.connect(func() -> void: printerr("PC_HAND_SCORE timeout"); quit(1))
	var low := func(a: int, _b: int) -> int: return a
	var high := func(_a: int, b: int) -> int: return b
	_check(Grade.evaluate([42,43,45,47],1,low)==85,"retail Liu Bei high-value Peach attenuation is 100/90/80/70")
	_check(Grade.evaluate([42,43,14,6],1,low)==89 and Grade.evaluate([42,43,14,6],1,high)==93,
		"key slots round 290/4 to 73; remaining Slash uses Grade1's inclusive bounds")
	_check(Grade.evaluate([6,7,8,9,10],999999,low)==30 and Grade.evaluate([6,7,8,9,10],999999,high)==45,
		"without key rules, occurrences use Grade1/2/3/4/4")
	_check(Grade.evaluate([6,56],448,low)==100,"overlapping Slash/red slots rematch distinct cards rather than double-count")
	_check(Grade.evaluate([6,130,135,146],491,low)==100,"the four distinct configured combo slots immediately score 100")
	_check(Grade.evaluate([6,130,135,89],491,low)!=100,"three combo slots cannot stand in for all four")
	_check(Grade.evaluate([],1,low)==-1 and Grade.evaluate([0,42],1,low)==-1,"hidden/unidentified cards never yield a partial score")
	Prefs.live().choose_motion("off")
	Prefs.live().choose_response_preselection(false)
	AudioServer.set_bus_mute(0,true)
	if await _show_match("score",Vector2i(1334,750)):
		await _check_score(low,high)
	if is_instance_valid(_app):
		_session.stop()
		_app.queue_free()
	await _frames()
	var failures := _checks.filter(func(row: Dictionary) -> bool: return not row.ok).size()
	var log := FileAccess.open(_capture.path_join("hand-score.json"),FileAccess.WRITE)
	if log:
		log.store_string(JSON.stringify({"checks":_checks,"failures":failures},"  "))
		log.close()
	else:
		failures+=1
	print("PC_HAND_SCORE checks=%d failures=%d" % [_checks.size(),failures])
	quit(int(failures!=0))


func _check_score(low: Callable, high: Callable) -> void:
	var v := _session.current_view()
	var mode_step: String = v.decision.get("kind","")
	var strip := _table.find_child("OpeningHandStrip",true,false) as BoardStrip
	var badge := _table.find_child("OpeningHandScore",true,false) as Badge
	if not _check(mode_step=="opening_hand" and strip!=null and badge!=null and badge.is_visible_in_tree(),
			"production military picker enters the real scoring strip"): return
	var ids: Array[int] = []
	for face: Dictionary in v.hand: ids.append(int(face.get("native_card_id",-1)))
	var key: String = v.players[0].hero
	var character := int(Heroes.profile(key).get("native_id",-1))
	var score := badge.value
	_check(character>0 and not ids.has(-1) and score>=Grade.evaluate(ids,character,low)
		and score<=Grade.evaluate(ids,character,high) and str(score) in badge.accessibility_name,
		"rendered number comes from actual local print IDs and native character data",{"prints":ids,"hero":character,"score":score})
	_check(Badge.PLATE.get_size()==Badge.NATIVE_SIZE and Badge.TITLE.get_size()==Vector2(99,38)
		and Badge.DIGITS.get_size()==Vector2(150,60) and badge.mouse_filter==Control.MOUSE_FILTER_IGNORE,
		"original bitmap, backing and read-only score control")
	var k: Session.Kernel = _session._kernel
	var state := k.fingerprint()
	var old_deadline: int = v.decision_clock.deadline_ms
	await _screenshot("score-16x9")
	root.size=Vector2i(1024,768)
	await _frames()
	_table._refresh_interaction()
	await _frames()
	_check(badge.value==score and k.fingerprint()==state and _session.current_view().decision_clock.deadline_ms==old_deadline,
		"resize/redraw of widgets neither rerolls nor touches the match")
	var badge_rect := Rect2(badge.position,badge.size*badge.scale)
	var overlap := false
	var clip := _table._hand_viewport()
	for face: Dictionary in v.hand:
		overlap = overlap or badge_rect.intersects(_table._visible_hand_face(int(face.id),clip))
	_check(not overlap and not badge_rect.intersects(strip._replace.get_rect()) and not badge_rect.intersects(strip._keep.get_rect()),
		"scoring badge does not cover hand cards or actions")
	await _screenshot("score-4x3")
	await _tap(strip._replace)
	_check(not badge.visible and not strip.visible and _sent.size()==1 and k.audit_zones().is_empty()
		and Replay.validate_replay(k.replay_record(),false).ok,"confirmed redraw removes the badge and remains replayable")
