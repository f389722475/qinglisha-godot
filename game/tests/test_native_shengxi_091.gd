extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Actual forms31 rounds and immutable forms30 commands, no injected choices.
const Fei := preload("res://rules/pc_native_zhi_counsel.gd")
const Stock := preload("res://rules/pc_native_zhi_supplies.gd")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Voice := preload("res://appearance/pc_hero_voice.gd")
const Pref := preload("res://application/client_preferences.gd")
const Targets := preload("res://content/pc_target_draft.gd")
const AI := preload("res://rules/identity_ai.gd")
var gold := ""
var jian_gold := ""
var audio: ObservedAudio


class ObservedAudio extends Audio:
	var played: Array[String] = []
	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		if player == voice and stream != null: played.append(stream.resource_path.get_file())
		super._play(player, stream)


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--forms30="):gold = arg.trim_prefix("--forms30=")
		if arg.begins_with("--forms30-jian="):jian_gold = arg.trim_prefix("--forms30-jian=")
	if not check("--isolated-prefs" in OS.get_cmdline_user_args(), "isolated voice test preferences"):
		quit(2)
		return
	audio = ObservedAudio.new()
	audio.voice = AudioStreamPlayer.new()
	audio.music = AudioStreamPlayer.new()
	audio.add_child(audio.voice)
	audio.add_child(audio.music)
	root.add_child(audio)
	Pref.live().choose_audio_level("voice", 100)
	var sheng_ok := legacy(gold,8) and use_then_gain("prepare") and use_then_gain("draw") and use_then_gain("wuzhong") \
		and use_then_gain("wuxie") and use_then_gain("pass") and disqualified("05-before-ending-with-actual-hit.json") \
		and disqualified("07-prepare-declined-with-no-card-use.json") and disqualified("08-legal-lebu-play-skip.json")
	audio.stop_battle()
	audio.voice.stream = null
	audio.free()
	print("PC_091_SHENGXI_RULE_", "PASS" if sheng_ok and failures == 0 else "FAIL")
	var jian_ok := legacy(jian_gold,4) and jianyu() and jianyu_ai() and jianyu_dead_target()
	print("PC_091_JIANYU_RULE_", "PASS" if jian_ok and failures == 0 else "FAIL")
	quit(int(not sheng_ok or not jian_ok or failures > 0))


func replay(name: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(gold.path_join(name)))


func legacy(path: String, count: int) -> bool:
	if not check(path.is_absolute_path() and DirAccess.dir_exists_absolute(path), "previous forms30 evidence path"):return false
	var files := DirAccess.get_files_at(path)
	if not check(files.size() == count, "%d genuine forms30 receipts" % count):return false
	for name: String in files:
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.path_join(name)))
		if not check(row is Dictionary and row.get("form_rules") == K.NATIVE_090_CAST_RULES
				and REPLAY.validate_replay(row,true).ok, "strict legacy " + name):return false
	return true


func load_recipe(name: String) -> bool:
	var row: Dictionary = replay(name)
	row.form_rules = K.NATIVE_091_CAST_RULES
	k = REPLAY.start_record(row,true)
	return check(k != null and k._native_091_skill_cast_rules() and k._native_090_skill_cast_rules(), "forms31 still includes 090 rules")


func strict() -> bool:
	var row := k.replay_record()
	return check(row.form_rules == K.NATIVE_091_CAST_RULES and k.audit_zones().is_empty()
		and REPLAY.validate_replay(row,true).ok, "strict forms31 independent replay and full card conservation")


func spells() -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "skill" and e.get("actor", -1) == 0 and e.get("skill") == Fei.SHENG)


func no_submission(d: Dictionary, action: String) -> bool:
	var before := k.fingerprint()
	return check(k.view_for(1).decision.is_empty() and k.view_for(7).decision.is_empty()
		and k.submit(1,d.request_id,d.revision,action).get("reason") == "wrong_actor"
		and k.submit(0,d.request_id,int(d.revision)-1,action).get("reason") == "stale_request"
		and submit("local_choose_zhinang").get("reason") == "not_offered" and k.fingerprint() == before,
		"wrong seat, stale request and invented local menu command cannot commit")


func voice_proof(rows: Array) -> bool:
	audio.stop_battle()
	audio.played.clear()
	if rows.is_empty():return check(audio.played.is_empty(),"no skill event, no declaration")
	var event: Dictionary = rows.back()
	var view := k.view_for(0)
	view.replay = false
	view.playing = false
	audio.present([event],view,"",true)
	var stream := audio.voice.stream as AudioStreamMP3
	var takes := Voice.for_event(H.key(550),event)
	if not check(event.get("native_spell_id") == 985 and stream != null and stream.get_length() > 0.0
			and audio.voice.playing and audio.played.size() == 1 and audio.played[0].begins_with("SKILL_2118_550_")
			and takes.map(func(take: Array) -> String:return String(take[0])) == ["SKILL_2118_550_1.mp3", "SKILL_2118_550_2.mp3"],
		"committed 生息 uses one actual local 985 pinned voice stream"):
		return false
	print("PC_091_STOCK_SHENGXI_VOICE ", audio.played[0], " len=", stream.get_length())
	return true


func use_then_gain(branch: String) -> bool:
	if not (load_recipe("01-prepare-private.json") and reach(0,Fei.ASK,"prepare")):return false
	var d := decision()
	var spec: Dictionary = d.get("pc_counsel_offer", {})
	if not (check(spec.get("spell") == 985 and spec.get("stage") == "prepare" and not spec.has("names")
			and spec.get("hint") == "你可发动生息，获得1张调剂盐梅" and d.get("pc_reply_clock") == true
			and spec.get("invoke") == offer("b5_sheng_salt").id and spec.get("pass") == offer("pass").id
			and spells().is_empty(), "prepare is private native direct confirm, not a name dialog")
		and no_submission(d, spec.invoke)):
		return false
	if branch == "prepare":
		return (submit(spec.invoke).ok and reach(0,"play") and check(k._players[0].hand.any(func(id: int) -> bool:
			return k._cards[id].type == Stock.SALT), "confirmed prepared skill gets physical 盐梅")
			and check(spells().size() == 1, "no declaration until legitimate prepare success")
			and voice_proof(spells()) and strict())
	if not (submit(spec.pass).ok and reach(0,"play") and spells().is_empty() and play("use",0,1)
			and reach(1,"dodge") and play("respond",4) and reach(0,"play") and play("end") and reach(0,Fei.ASK,"end")):
		return false
	d = decision()
	spec = d.get("pc_counsel_offer", {})
	if not (check(spec.get("spell") == 985 and spec.get("stage") == "end" and not spec.has("invoke")
			and spec.get("hint") == "你可发动生息，选择一项发动" and spec.get("chooser_hint") == "你可发动生息，获得1张指定的智囊牌"
			and spec.get("draw") == offer("b5_sheng_draw").id and spec.get("pass") == offer("pass").id
			and spec.get("names",[]).map(func(x: Dictionary) -> int:return int(x.spell)) == [7,5,13],
		"end shows announced name order including two empty stocks, with exact prompts")
		and check(spec.names.all(func(x: Dictionary) -> bool:return x.size() == 3 and x.sub_type == 0),
			"only native spell/name identifiers, no physical inventory")
		and no_submission(d,spec.draw)):
		return false
	var before: Array = k._players[0].hand.duplicate()
	var n: int = k.replay_record().commands.size()
	var wire: String = {"draw":spec.draw, "wuzhong":spec.names[0].id, "wuxie":spec.names[2].id,"pass":spec.pass}[branch]
	if not check(submit(wire).ok and k.replay_record().commands.size() == n+1
			and decision().get("kind") != Fei.ASK, "exactly one confirmed command; no invented empty-result reopen"):
		return false
	var after: Array = k._players[0].hand.duplicate()
	var gain := branch in ["draw","wuzhong"]
	if not check((after.size() == before.size() + 1 and (branch != "wuzhong" or 42 in after)) if gain else after == before,
			"actual physical gain only on success (" + branch + ")"):
		return false
	return check(spells().size() == int(gain), "only actual success emits; empty stock and cancellation silent") \
		and voice_proof(spells()) and strict()


func disqualified(name: String) -> bool:
	if not load_recipe(name):return false
	var row: Dictionary = replay(name)
	for cmd: Dictionary in row.commands:
		# These receipts have no accepted 生息; all old canonical inputs stay valid.
		if not check(k.submit(cmd.actor,cmd.request_id,cmd.revision,cmd.option).ok,"replay legal input " + String(cmd.option)):
			return false
	if name.begins_with("05-") and not (play("end") and reach(1,"play")):return false
	return check(not decision().has("pc_counsel_offer") and spells().is_empty(), "live skip/damage/no-use leaves no 生息 ending") and strict()


func jian_plan() -> Dictionary:
	return decision().get("pc_target_play", {}).get(Fei.JIAN, {})


func jianyu() -> bool:
	if not (load_recipe("01-prepare-private.json") and reach(0,Fei.ASK,"prepare")
			and play("pass") and reach(0,"play")):return false
	var d := decision()
	var plan := jian_plan()
	if not check(plan.min == 2 and plan.max == 2 and plan.seats == [0,1,2,3,4,5,6,7]
			and not plan.can_cancel and plan.hint == Fei.JIAN_HINT and k.view_for(1).decision.is_empty(),
			"private two-avatar cast plan includes living self; cancel purely local"):
		return false
	var fingerprint := k.fingerprint()
	var pair: Array[int] = [1,0]
	var id := Targets.option_id(pair)
	for wire: String in [offer(Fei.PLAY).id, "b5_zhi_peer:-1:1:%s:%s" % [Fei.JIAN,Fei.JIAN],
			Targets.CANCEL, Targets.option_id([1]), Targets.option_id([1,1]), Targets.option_id([8,0]),
			Targets.option_id([0,1,2]), "pc_target_draft:01,0"]:
		if not check(submit(wire).get("reason") == "not_offered" and k.fingerprint() == fingerprint,
				"reject illegal intermediate/invalid cast: " + wire):return false
	var count: int = k.replay_record().commands.size()
	if not check(k.submit(1,d.request_id,d.revision,id).get("reason") == "wrong_actor"
			and k.submit(0,d.request_id,int(d.revision)-1,id).get("reason") == "stale_request"
			and submit(id).ok and k.replay_record().commands.size() == count+1
			and k.replay_record().commands.back().option == id and k.view_for(0).players[0].jianyu == pair,
			"one accepted native cast preserves tap order including self"):
		return false
	var active: Array = k.view_for(3).players
	if not check(active[0].get("pc_jianyu_sources") == [0] and active[1].get("pc_jianyu_sources") == [0]
		and not active[2].has("pc_jianyu_sources") and jian_plan().is_empty() and submit(id).get("reason") == "not_offered",
		"only two actual paired portraits show a public source; true once per round"):
		return false
	var held: int = k._players[1].hand.size()
	if not (play("use",0,1) and reach(1,"dodge")
		and check(k._players[1].hand.size() == held+1 and not k._players[0].hand.has(0),
			"actual first pair member using a card draws once for the other member")
		and play("respond",4) and reach(0,Fei.ASK,"prepare")):
		return false
	active = k.view_for(3).players
	return check(not active[0].has("pc_jianyu_sources") and not active[1].has("pc_jianyu_sources"),
		"both temporary signs expire on caster's next actual turn") and strict()


func jianyu_ai() -> bool:
	var heroes := [550,3,9,10,14,19,25,28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id: int in 136:
		deck.append(["club",id%13+1,"shan"])
	k = K.new()
	if not (k.start_military_hero_batch(81,heroes[0],M.EIGHT,{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},
			H.REVISION_B5_V1) and reach(0,Fei.ASK,"prepare") and play("pass") and reach(0,"play")):
		return false
	var picked := AI.pick(k.view_for(0))
	return check(String(picked.get("id","")).begins_with(Targets.PREFIX) and submit(picked.id).ok,
		"AI composes a single legal two-seat receipt, not the local opener") and strict()


func jianyu_dead_target() -> bool:
	var heroes := [550,3,9,10,14,19,25,28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id: int in 136:
		deck.append(["club",id%13+1,{0:"jiu",1:"sha",2:"jiu",3:"sha"}.get(id,"shan")])
	k = K.new()
	if not (k.start_military_hero_batch(81,heroes[0],M.EIGHT,{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},
		H.REVISION_B5_V1) and reach(0,Fei.ASK,"prepare") and play("pass") and reach(0,"play")
		and play("use",0) and play("use",1,1) and reach(1,"dodge") and play("pass")
		and reach(0,Fei.ASK,"prepare") and play("pass") and reach(0,"play")
		and submit(Targets.option_id([1,2])).ok and play("use",2) and play("use",3,1)
		and reach(1,"dodge") and play("pass") and reach(0,"play")):
		return false
	var p: Array = k.view_for(0).players
	if not check(not p[1].alive and not p[1].has("pc_jianyu_sources") and p[2].get("pc_jianyu_sources") == [0],
		"a real death removes only the dead portrait's sign in the still-active source period"):
		return false
	if not (reach(0,Fei.ASK,"prepare") and play("pass") and reach(0,"play")):return false
	var plan := jian_plan()
	return check(not plan.is_empty() and 1 not in plan.seats
		and not k.view_for(0).players[2].has("pc_jianyu_sources")
		and submit(Targets.option_id([1,2])).get("reason") == "not_offered",
		"next live draft filters a genuinely dead portrait; remaining mark expires independently") and strict()
