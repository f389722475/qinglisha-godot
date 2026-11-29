extends SceneTree
## Only legal military-8 deals; old golden receipts independently replay.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const REPLAY := preload("res://rules/replay_codec.gd")
const Sun := preload("res://rules/pc_native_zhi_ordinances.gd")
const AI := preload("res://rules/identity_ai.gd")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Voice := preload("res://appearance/pc_hero_voice.gd")
const Pref := preload("res://application/client_preferences.gd")
var k: K
var failures := 0
var gold := ""
var verify_voice := false


class ObservedAudio extends Audio:
	var played: Array[String] = []
	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		if player == voice and stream != null: played.append(stream.resource_path.get_file())
		super._play(player, stream)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--forms28="): gold = arg.trim_prefix("--forms28=")
		if arg == "--voice": verify_voice = true
	if verify_voice and not check("--isolated-prefs" in OS.get_cmdline_user_args(), "voice proof uses isolated preferences"):
		quit(2)
		return
	var all_ok := _legacy() and _grant_and_clear() and _double_and_expire() and _ai_routes()
	print("PC_089_SUN_SHAO_RULE_", "PASS" if all_ok and failures == 0 else "FAIL")
	quit(int(not all_ok or failures > 0))


func _boot() -> bool:
	var roster := [546, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id: int in 136:
		var kind: String = {4:"sha", 5:"sha", 120:"wuzhong", 121:"guohe", 122:"wuxie"}.get(id,"shan")
		deck.append(["heart" if id % 2 == 0 else "club", id % 13 + 1, kind])
	k = K.new()
	return check(k.start_military_hero_batch(81, roster[0], M.EIGHT, {"roles": M.roles(M.EIGHT),
		"heroes": roster, "deck": deck}, H.REVISION_B5_V1) and k._native_089_skill_cast_rules(),
		"active original Sun Shao rules in a real military8 game") and reach(0, Sun.ASK, "setup_mode")


func check(ok: bool, message: String) -> bool:
	if ok:
		print("PASS ", message)
	else:
		failures += 1
		push_error("Sun Shao 089: " + message)
	return ok


func decision() -> Dictionary:
	var seat := k.waiting_seat()
	return k.view_for(seat).decision if seat >= 0 else {}


func offer(action: String, card := -1, target := -1) -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == action and (card < 0 or int(op.card) == card) and (target < 0 or int(op.target) == target):
			return op
	return {}


func submit(wire: String) -> Dictionary:
	var d := decision()
	return k.submit(int(d.actor), int(d.request_id), int(d.revision), wire)


func play(action: String, card := -1, target := -1) -> bool:
	var op := offer(action, card, target)
	return check(not op.is_empty() and submit(op.id).ok, "legal %s on %d / %d" % [action, card, target])


func reach(seat: int, kind: String, stage := "") -> bool:
	for _i in 130:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind and (stage.is_empty() or d.get("stage") == stage):
			return true
		var next := offer("end")
		if next.is_empty(): next = offer("pass")
		if next.is_empty(): next = offer("discard")
		if next.is_empty() or not submit(next.id).ok: break
	return check(false, "reach seat %d %s/%s" % [seat, kind, stage])


func _legacy() -> bool:
	if not check(gold.is_absolute_path() and DirAccess.dir_exists_absolute(gold), "authoritative old forms28 directory"):
		return false
	var files := DirAccess.get_files_at(gold)
	if not check(files.size() == 13, "13 fixed forms28 gold receipts"):
		return false
	for file: String in files:
		var rec: Variant = JSON.parse_string(FileAccess.get_file_as_string(gold.path_join(file)))
		if not check(rec is Dictionary and rec.form_rules == K.NATIVE_088_CAST_RULES
			and REPLAY.validate_replay(rec, true).ok, "strict unchanged forms28 %s" % file): return false
	return true


func _bad(ids: Array[String], note: String) -> bool:
	var start_hash := k.fingerprint()
	var before := decision()
	for id: String in ids:
		if not check(submit(id).get("reason") == "not_offered" and k.fingerprint() == start_hash
			and decision().request_id == before.request_id, "%s: reject %s" % [note, id]): return false
	return true


func _choose_mode(mode: int, seats: Array[int]) -> bool:
	var d := decision()
	var spec: Dictionary = d.get("pc_sun_shao", {})
	if not check(spec.get("stage") == "dingyi" and spec.get("targets", []).size() == 8
			and 0 in spec.targets and spec.get("rows", []).size() == 4 and d.get("pc_reply_clock", false)
			and k.view_for(1).decision.is_empty(), "private power choice supports any living set, incl. own seat"): return false
	for row: Dictionary in spec.rows:
		var n := int(row.index) - 1
		if not check(row.caption == Sun.PC_LABELS[n] and row.id == "local_dingyi:%d" % n,
			"exact option text and local stage token %d" % n): return false
	var id := Sun.dingyi_id(mode, seats)
	if not _bad([String(d.options[mode].id), String(spec.rows[mode].id), "pc_sun_dingyi:4:0",
		"pc_sun_dingyi:0:", "pc_sun_dingyi:0:0,0", "pc_sun_dingyi:0:0,8",
		"pc_sun_dingyi:0:00", "pc_sun_fubi:1:grant"], "no partial or forged setup"):
		return false
	if not check(k.submit(1, d.request_id, d.revision, id).get("reason") == "wrong_actor"
			and k.submit(0, d.request_id, int(d.revision) + 1, id).get("reason") == "stale_request",
			"wrong actor and stale revision fail at real authority boundary"): return false
	var before := _cmd_count()
	if not check(submit(id).ok and _cmd_count() == before + 1 and _skill_count(Sun.DING) == 1,
		"one combined effect+targets receipt, one skill event"): return false
	for t: int in 8:
		if not check(Sun.bonus(k, t, mode) == (1 if t in seats else 0), "grant to actual set only, seat %d" % t):
			return false
	return true


func _grant_and_clear() -> bool:
	if not (_boot() and _choose_mode(1, [2, 0]) and reach(0, "play") and play(Sun.PLAY)):
		return false
	var d := decision()
	var spec: Dictionary = d.pc_sun_shao
	if not check(spec.stage == "fubi" and d.get("pc_play_clock", false) and not d.has("pc_reply_clock")
		and spec.branches[2].grant == "pc_sun_fubi:2:grant" and spec.branches[2].double == "pc_sun_fubi:2:double"
		and spec.branches[1].double == "" and spec.branches[1].grant == "pc_sun_fubi:1:grant",
		"unowned/owned determine exact native action buttons, still on play clock"): return false
	if not (_bad([String(offer("b5_ding_peer", -1, 2).id), "pc_sun_fubi:1:double", "pc_sun_fubi:2:0"], "no early/empty branch")
		and check(submit(spec.branches[2].grant).ok, "one target+grant receipt triggers true reply") and reach(0, Sun.ASK, "fu_grant")):
		return false
	d = decision()
	spec = d.pc_sun_shao
	if not check(spec.stage == "fubi_grant" and spec.target == 2 and spec.rows.size() == 4 and d.get("pc_reply_clock", false)
		and spec.rows[1].disabled and spec.rows[1].id == "" and not spec.rows[2].disabled and offer("pass").is_empty()
		and _skill_count(Sun.FU) == 0 and Sun.bonus(k, 2, 2) == 0,
		"true grant modal: four ordered slots, owned greyed, no cancel or duplicate effect"): return false
	if not (_bad(["pc_sun_fubi:2:double", "pc_sun_zuici:2:wuzhong", "pass"], "no skipping a mandatory grant")
		and check(submit(spec.rows[2].id).ok and Sun.bonus(k, 2, 2) == 1 and Sun.bonus(k, 2, 1) == 1
			and k._players[2].b5_ding_sources == {0: [1, 2]}
			and _skill_count(Sun.FU) == 1 and offer(Sun.PLAY).is_empty(), "grant only on chosen effect; keep its actual source and one action per phase")
		and reach(0, "play") and play("end") and reach(1, "play") and play("use", 4, 0) and play("pass")
		and reach(0, Sun.ASK, "zuici_peer")): return false
	d = decision()
	spec = d.pc_sun_shao
	if not check(spec.stage == "zuici" and spec.targets == [0,2] and spec.names.size() == 3 and not offer("pass").is_empty()
		and k.view_for(2).decision.is_empty(), "damage opens one private optional eligible portrait draft"):
		return false
	if not check(k.view_for(3).players[2].dingyi_sources == [{"source": 0, "values": [0,1,1,0]}],
		"public detail groups only real effect values under their actual source"): return false
	var expected := {7: "wuzhong", 5: "guohe", 13: "wuxie"}
	for counsel: Dictionary in spec.names:
		if not check(counsel.size() == 3 and counsel.sub_type == 0 and expected.get(counsel.spell) == counsel.id,
			"counsel option exposes a spell ID and subtype only"): return false
	if not _bad([String(offer("b5_ding_peer", -1, 2).id), "pc_sun_zuici:1:wuzhong", "pc_sun_zuici:2:shan",
		"pc_sun_zuici:2:120"], "no isolated portrait send or physical deck ID"): return false
	var before := _cmd_count()
	return check(submit(Sun.zuici_id(2, "wuzhong")).ok and _cmd_count() == before + 1 and _skill_count(Sun.ZUI) == 1
		and Sun.bonus(k, 2, 1) == 0 and Sun.bonus(k, 2, 2) == 0 and Sun.bonus(k, 0, 1) == 1
		and not k.view_for(3).players[2].has("dingyi_sources")
		and 120 in k._players[2].hand and 120 not in k._deck,
		"single counsel click gains one physical stock and removes all recipient bonuses only") and _strict() \
		and (not verify_voice or _voice_proof())


func _double_and_expire() -> bool:
	if not (_boot() and _choose_mode(0, [2]) and reach(0, "play") and play(Sun.PLAY)): return false
	var spec: Dictionary = decision().pc_sun_shao
	if not check(submit(spec.branches[2].double).ok and Sun.bonus(k, 2, 0) == 2
		and k.view_for(3).players[2].dingyi_boosted
		and k.view_for(3).players[2].dingyi_sources == [{"source": 0, "values": [2,0,0,0]}]
		and _skill_count(Sun.FU) == 1 and not decision().has("pc_sun_shao"),
		"stock double commits in one click and does not open the single-effect variant"): return false
	return (reach(0, "play") and play("end") and reach(1, "play") and play("use", 4, 0) and play("pass")
		and reach(0, Sun.ASK, "zuici_peer") and play("pass")
		and check(Sun.bonus(k, 2, 0) == 2 and _skill_count(Sun.ZUI) == 0, "decline does not clear a boosted effect")
		and reach(2, "play") and check(Sun.bonus(k, 2, 0) == 2, "boost lives through target's own play")
		and reach(0, "play") and check(Sun.bonus(k, 2, 0) == 1
			and not k.view_for(3).players[2].dingyi_boosted, "boost and public boost projection end on giver's next actual play phase")
		and _strict())


func _ai_routes() -> bool:
	if not _boot(): return false
	var d := decision()
	var op := AI.pick(k.view_for(int(d.actor)))
	if not (check(String(op.id).begins_with(Sun.DING_PREFIX) and submit(op.id).ok, "AI mandatory setup uses one legal combined receipt")
		and reach(0, "play") and play(Sun.PLAY)): return false
	op = AI.pick(k.view_for(0))
	if not check(String(op.id).begins_with(Sun.FU_PREFIX) and submit(op.id).ok, "AI combines legal target+branch"): return false
	if decision().get("stage") == "fu_grant":
		op = AI.pick(k.view_for(0))
		if not check(submit(op.id).ok, "AI grant chooses one eligible effect"): return false
	if not (reach(0, "play") and play("end") and reach(1, "play") and play("use", 4, 0)
		and play("pass") and reach(0, Sun.ASK, "zuici_peer")): return false
	op = AI.pick(k.view_for(0))
	return check(String(op.id).begins_with(Sun.ZUI_PREFIX) and submit(op.id).ok,
		"AI can finish the private name+target request without inventing physical IDs") and _strict()


func _skill_count(key: String) -> int:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "skill" and e.get("skill") == key).size()


func _cmd_count() -> int:
	return k.replay_record().commands.size()


func _strict() -> bool:
	return check(REPLAY.validate_replay(k.replay_record(), true).ok and k.audit_zones().is_empty(),
		"independent strict replay and physical conservation")


func _voice_proof() -> bool:
	# Capture the committed gameplay events of this same match, not synthetic
	# spell IDs. Drive the actual battle player with each individual publish.
	var view := k.view_for(0)
	view.replay = false
	view.playing = false
	var pins := {1675: "SKILL_852_546_", 1676: "SKILL_12045_546_", 1677: "SKILL_12044_546_"}
	var audio := ObservedAudio.new()
	audio.voice = AudioStreamPlayer.new()
	audio.music = AudioStreamPlayer.new()
	audio.add_child(audio.voice)
	audio.add_child(audio.music)
	root.add_child(audio)
	Pref.live().choose_audio_level("voice", 100)
	var valid := true
	for spell: int in pins:
		var actual: Array[Dictionary] = []
		actual.assign(view.events.filter(func(e: Dictionary) -> bool:
			return e.kind == "skill" and e.get("native_spell_id", -1) == spell))
		if not check(actual.size() == 1, "one committed stock voice event %d" % spell):
			valid = false
			break
		audio.present(actual, view, "", true)
		var stream := audio.voice.stream as AudioStreamMP3
		if not check(audio.played.size() == 1 and stream != null and audio.voice.playing
			and audio.played[0].begins_with(pins[spell]) and stream.get_length() > 0.0,
			"actual voice channel plays the effective %d MP3 alias" % spell):
			valid = false
			break
		print("PC_SUN_SHAO_089_VOICE ", spell, " ", audio.played[0], " seconds=", stream.get_length())
		var takes := Voice.for_event(H.key(546), actual[0])
		if not check(takes.size() == 2 and takes.all(func(take: Array) -> bool:
			return String(take[0]).begins_with(pins[spell])), "both native default takes are routed for %d" % spell):
			valid = false
			break
		for i: int in takes.size():
			var clip := Voice.stream_for(takes, i) as AudioStreamMP3
			if not check(clip != null and clip.resource_path.get_file() == takes[i][0] and clip.get_length() > 0.0,
				"loaded nonempty local MP3 " + String(takes[i][0])):
				valid = false
		audio.stop_battle()
		audio.played.clear()
	audio.free()
	if valid: print("PC_SUN_SHAO_089_VOICE_PASS")
	return valid
