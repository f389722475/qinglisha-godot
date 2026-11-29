extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Military-8: use Keji in turn 1 and awaken in turn 2 without injected skill state.
const Armor := preload("res://rules/pc_native_mougong_armor_rules.gd")
const Zone := preload("res://content/pc_skill_zone.gd")
const Prefs := preload("res://application/client_preferences.gd")
const TITLE := "game_skill_tittle_1040.png"

var history := ""

class ObservedAudio extends "res://presentation/battle/battle_audio.gd":
	var duojing_starts := 0

	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		super._play(player, stream)
		if player == voice and stream != null and stream.resource_path.get_file() in ["SKILL_999_640_1.mp3","SKILL_999_640_2.mp3"]:
			duojing_starts += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--legacy-dir="): history = arg.trim_prefix("--legacy-dir=")
	var window := not "--rules-only" in args
	var ok := check("--isolated-prefs" in args and (not window or
		(capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750))),
		"isolated environment and, for window test, native Windows viewport")
	if ok and window:
		Prefs.live().choose_motion("full")
		Prefs.live().set_audio_enabled("voice",true)
		Prefs.live().choose_audio_level("voice",100)
		Prefs.live().link_skin_voices(false)
		ok = await mouse_gain(0)
		if is_instance_valid(host): await end_table()
		if ok: ok = await mouse_gain(3)
		if is_instance_valid(host): await end_table()
		if ok: ok = await mouse_decline()
		if is_instance_valid(host): await end_table()
		if ok: ok = await timeout_gain()
		if is_instance_valid(host): await end_table()
	elif ok:
		ok = old_replays() and empty_hand() and paid_slash_and_quota()
	print("PC_DUOJING_101_" + ("WINDOW" if window else "RULES") + "_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func old_replays() -> bool:
	if not check(history.is_absolute_path(), "baseline path was supplied"):
		return false
	for path: String in ["legacy-gain-forms36.json","legacy-decline-forms36.json","legacy-empty-forms36.json"]:
		var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(history.path_join(path)))
		if not check(tape is Dictionary and tape.get("form_rules") == K.NATIVE_100_CAST_RULES
			and REPLAY.validate_replay(tape, true).ok, "exact unmodified forms36 replay: " + path):
			return false
	return true


func natural_offer(empty := false) -> bool:
	k = K.new()
	var heroes := [640,3,4,5,7,8,9,10].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	var prints := {0:"sha",2:"sha",4:"bagua",3:"guohe",32:"guohe",33:"guohe",48:"guohe",49:"guohe"}
	for id in 120:
		deck.append(["heart" if id in [0,1,2] else "club", id % 13 + 1, prints.get(id,"shan")])
	if not check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,{"roles":M.roles(M.EIGHT),
		"heroes":heroes,"deck":deck},H.REVISION_B5_V1), "military-eight with actual heroes and deck"):
		return false
	for act: String in ["ke_hp","discard"]:
		if not play(Armor.PLAY) or not play(act,1 if act == "discard" else -1): return false
	if not check(k._players[0].b4_shield == 3 and not k._has_skill(0,Armor.DUO), "first-turn Keji gives three armor, does not immediately awaken"):
		return false
	if not play("end") or not reach(1,"play") or not play("use",4,1) or not reach(0,"play"):
		return false
	if not check(k._has_skill(0,Armor.DUO) and k._players[1].armor == 4, "natural Dujiang awakens on turn 2; target equipped Bagua"):
		return false
	if empty:
		for id: int in k._players[0].hand.duplicate():
			if k._players[1].hand.is_empty(): break
			if k._cards[id].type == "guohe" and not (play("use",id,1) and play("hidden",-1,1)): return false
		if not check(k._players[1].hand.is_empty(), "actual Dismantlement cards empty target hand but not armor"): return false
	return play("use",0,1) and check(decision().get("stage") == "duo_offer" and decision().get("pc_duojing_offer",false)
		and decision().get("pc_reply_clock",false) and decision().hint.contains("失去1点护甲")
		and not decision().has("pc_skill_zone") and k.view_for(1).decision.is_empty(),
		"only actor sees targeted original invite, not yet a hand chooser")


func strict() -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and tape.get("form_rules") == k._military_form_revision and k._native_101_skill_cast_rules() and k.audit_zones().is_empty()
		and REPLAY.validate_replay(tape,true).ok, "current replay with the 101 rules is exact and all cards have one zone")


func events_of(kind: String, skill: String) -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.get("kind") == kind and e.get("skill",e.get("effect","")) == skill)


func observe_pick(before_request: int, own: Array, target: Array) -> bool:
	var pick := decision()
	var hand: Array = pick.get("pc_skill_zone",{}).get("hand",[])
	var op := offer("hidden",-1,1)
	if not check(pick.get("stage") == "duo_pick" and int(pick.request_id) != before_request and pick.get("target") == 1
		and pick.get("pc_skill_zone",{}).get("flags") == Zone.HAND and pick.pc_skill_zone.spell == 1040
		and String(pick.pc_skill_zone.pass).is_empty(), "new target-bound 1040 hand-picker request"):
		return false
	if not check(not op.is_empty() and pick.options.size() == 1 and int(op.card) == -1
		and pick.pc_skill_zone.get("clock",false) and pick.pc_skill_zone.get("no_cancel",false)
		and pick.pc_skill_zone.tip.contains("夺荆") and hand.size() == target.size()
		and hand.all(func(b: Dictionary) -> bool: return b.size() == 2 and b.has("back") and b.id == op.id)
		and k._players[0].hand == own and k._players[1].hand == target and k._players[1].armor == 4
		and k._players[0].b4_shield == 2 and Armor.sha_bonus(k,0) == 1
		and k.view_for(1).decision.is_empty() and k.view_for(2).decision.is_empty(),
		"separate hand-only private clock, opaque option; paid one armor and quota without moving a card"):
		return false
	var forged := String(op.id).replace(":-1:",":%d:" % int(target[0]))
	return check(forged != op.id and not submit(forged).ok and decision().request_id == pick.request_id
		and not k.submit(1,int(pick.request_id),int(pick.revision),op.id).ok
		and not k.submit(0,before_request,int(pick.revision),op.id).ok and k._players[1].hand == target,
		"wrong actor, stale request or forged physical ID cannot submit a hidden card")


func assert_gain(own: Array, their: Array, opaque: String, n: int) -> bool:
	var received: Array = k._players[0].hand.filter(func(id: int) -> bool: return id not in own)
	var tape: Dictionary = k.replay_record()
	var taken := events_of("skill_taken",Armor.DUO)
	return check(received.size() == 1 and received[0] in their and received[0] not in k._players[1].hand
		and k._players[1].hand.size() == their.size() - 1 and k._players[1].armor == 4
		and k._players[0].b4_shield == 2 and Armor.sha_bonus(k,0) == 1
		and tape.commands.size() == n and tape.commands.back().option == opaque
		and taken.size() == 1 and not taken[0].has("shown") and events_of("skill",Armor.DUO).size() == 1
		and decision().get("kind") == "dodge" and decision().get("actor") == 1 and offer("armor").is_empty(),
		"one hidden transfer/skill event and no public face; same Sha skips Bagua, its normal dodge resumes")


func ui(key: String) -> Control:
	return table.find_child(key,true,false) as Control


func visible_ui(key: String) -> bool:
	var n := ui(key)
	return n != null and n.is_visible_in_tree()


func mouse_gain(slot: int) -> bool:
	if not natural_offer(): return false
	var old := int(decision().request_id)
	var count: int = k.replay_record().commands.size()
	var own: Array = k._players[0].hand.duplicate()
	var target: Array = k._players[1].hand.duplicate()
	await begin_table()
	if not check(visible_ui("ConfirmAction") and visible_ui("DuoJingDecline")
		and not visible_ui("SourceZonePicker") and host.current_view().decision_clock.deadline_ms > Time.get_ticks_msec(),
		"original confirm/cancel and active clock; no picker before click"):
		return false
	var audio := ObservedAudio.new()
	audio.voice = AudioStreamPlayer.new()
	audio.music = AudioStreamPlayer.new()
	audio.add_child(audio.voice)
	audio.add_child(audio.music)
	host.add_child(audio)
	host.changed.connect(audio.sync_hit_transport)
	host.presentation_events.connect(func(events: Array[Dictionary], view: Dictionary) -> void:
		audio.present(events,view,"",true))
	if slot == 0:
		# The scripted fixture reached this turn in one frame; allow the
		# previous seats' card flight animations to settle before capture.
		await create_timer(2.25).timeout
		await take_photo("01-duojing-invoke")
	if not await click(button("ConfirmAction")): return false
	if not check(sends == 1 and accepted, "one invoke receipt from clicking Confirm") 		or not observe_pick(old,own,target) \
		or not check(audio.duojing_starts == 1 and audio.voice.playing and audio.voice.stream is AudioStreamMP3,
			"committing activation plays one pinned retail skill voice through the production audio channel"):
		return false
	var picker := ui("SourceZonePicker")
	if not check(visible_ui("SourceZonePicker") and visible_ui("HandZone") and visible_ui("ZoneBack_%d" % slot)
		and not visible_ui("EquipmentZone") and not visible_ui("JudgmentZone")
		and not visible_ui("SourceZoneCancel") and not visible_ui("SourceZoneConfirm")
		and not visible_ui("ConfirmAction") and visible_ui("SourceSkillZoneClock")
		and picker._title.texture != null and picker._title.texture.resource_path.get_file() == TITLE
		and target.all(func(id: int) -> bool: return not visible_ui("ZoneFace_%d" % id)),
		"retail title and only hand backs, no extra confirm/cancel or card face"):
		return false
	if not check(table._cancel_selection() and sends == 1 and picker.visible,
		"mandatory chooser does not turn Escape into a hidden pass"):
		return false
	if slot == 0: await take_photo("02-duojing-only-hand-backs")
	var opaque := String(offer("hidden",-1,1).id)
	return (await click(ui("ZoneBack_%d" % slot))) and check(sends == 2 and accepted
		and not visible_ui("SourceZonePicker") and audio.duojing_starts == 1,
		"one click closes picker and submits second receipt without replaying the skill voice") 		and assert_gain(own,target,opaque,count+2) and strict()


func mouse_decline() -> bool:
	if not natural_offer(): return false
	var target: Array = k._players[1].hand.duplicate()
	await begin_table()
	return (await click(button("DuoJingDecline"))) and check(sends == 1 and accepted
		and k._players[0].b4_shield == 3 and Armor.sha_bonus(k,0) == 0 and k._players[1].hand == target
		and not visible_ui("SourceZonePicker") and events_of("skill",Armor.DUO).is_empty(),
		"Cancel first stage has no payment, take, skill event or chooser") and strict()


func timeout_gain() -> bool:
	if not natural_offer(): return false
	var count: int = k.replay_record().commands.size()
	var own: Array = k._players[0].hand.duplicate()
	var their: Array = k._players[1].hand.duplicate()
	await begin_table()
	# Shorten the isolated room's actual local clock before entering the next request.
	host.local_pc_play_seconds = 1
	if not await click(button("ConfirmAction")): return false
	var opaque := String(offer("hidden",-1,1).get("id",""))
	if not check(not opaque.is_empty() and host.current_view().decision_clock.deadline_ms > Time.get_ticks_msec(),
		"paid follow-up enters a live local countdown"):
		return false
	# The shared test helper stops timers for scripted peer steps. Restart the
	# production scheduler; it must use the same deadline and fallback.
	host._schedule()
	var limit := Time.get_ticks_msec() + 2200
	while visible_ui("SourceZonePicker") and Time.get_ticks_msec() < limit:
		await process_frame
	host._timer.stop()
	# The response belongs to a peer; prevent the next AI tick from handing
	# another turn or potentially hiding the distinct deadline edge.
	return check(sends == 1 and not visible_ui("SourceZonePicker"), "timeout closes via session fallback, not a second mouse event") 		and assert_gain(own,their,opaque,count+2) and strict()


func empty_hand() -> bool:
	if not natural_offer(true) or not play("invoke",-1,1): return false
	return check(k._players[1].hand.is_empty() and k._players[1].armor == 4 and k._players[0].b4_shield == 2
		and Armor.sha_bonus(k,0) == 1 and not decision().has("pc_skill_zone") and decision().kind == "play"
		and events_of("skill_taken",Armor.DUO).is_empty(), "empty hand does not open an impossible window; payment, bypass and quota persist") and strict()


func paid_slash_and_quota() -> bool:
	if not natural_offer(): return false
	var count: int = k.replay_record().commands.size()
	var original := int(decision().request_id)
	var own: Array = k._players[0].hand.duplicate()
	var their: Array = k._players[1].hand.duplicate()
	if not play("invoke",-1,1) or not observe_pick(original,own,their): return false
	var opaque := String(offer("hidden",-1,1).id)
	if not play("hidden",-1,1) or not assert_gain(own,their,opaque,count+2) 		or not play("pass") or not reach(0,"play") or not play("use",2,1):
		return false
	if not check(decision().stage == "duo_offer", "one additional physical Sha is legally usable this phase") 		or not play("pass"):
		return false
	return check(k._players[1].armor == 4 and k._players[0].b4_shield == 2 and decision().kind == "dodge" and not offer("armor").is_empty(),
		"declining on the next Sha restores Bagua: no inherited armor bypass or second payment") and strict()
