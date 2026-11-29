extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## First turn of seat 0, after the lord's real equip actions, not injected state.
const G := preload("res://rules/pc_native_mougong_ganning_rules.gd")
const Zone := preload("res://content/pc_skill_zone.gd")
const AI := preload("res://rules/identity_ai.gd")
const PEER := 7
const TITLE := "game_skill_tittle_1107.png"
var previous := ""


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--legacy-dir="): previous = arg.trim_prefix("--legacy-dir=")
	var window := not "--rules-only" in args
	var ok := check("--isolated-prefs" in args and (not window or
		(capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750))),
		"isolated environment and for UI actual native Windows viewport")
	if ok and window:
		ok = await window_mixed()
		if is_instance_valid(host): await end_table()
		if ok: ok = await window_single()
		if is_instance_valid(host): await end_table()
	elif ok:
		ok = legacy() and correct_guess() and rules_batch() and short_stock()
	print("PC_QIXI_102_" + ("WINDOW" if window else "RULES") + "_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures != 0))


func natural_guess(thin := false) -> bool:
	k = K.new()
	k._military_form_revision = K.NATIVE_102_CAST_RULES # This suite tests the historical staged activation.
	var heroes := [643,4,5,7,8,9,10,3].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	roles[PEER] = "zhu"
	roles[0] = "nei"
	var deck: Array = []
	var prints := {0:"zhuge",1:"baiyin",6:"lebu"}
	if thin:
		prints[4] = "wuzhong"
		for id: int in [5,7,34,35,36]: prints[id] = "guohe"
	for id: int in 120:
		deck.append(["heart",id % 13 + 1,prints.get(id,"tao")])
	if not (check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,{"roles":roles,
		"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"real Military-8 seed 81")
		and reach(PEER,"play") and play("use",0,PEER) and play("use",1,PEER) and play("end")
		and reach(0,"play") and play("use",6,PEER)):
		return false
	if thin:
		if not play("use",4,0): return false # Wuzhong leaves a real hand card for the suit guess.
		for id: int in [5,7,34,35,36]:
			if not (play("use",id,PEER) and play("remove_weapon" if id == 36 else "hidden",-1,PEER)):
				return false
	return play(G.PLAY) and play("choose_peer",-1,PEER) and check(decision().get("stage") == "qixi_guess"
		and decision().get("actor") == PEER and k.view_for(0).decision.is_empty(),"only actual target gets the guess")


func guess(suit: String) -> bool:
	for op: Dictionary in decision().options:
		if op.get("guess") == suit: return check(submit(op.id).ok,"guess " + suit)
	return check(false,"could not choose legal suit " + suit)


func legacy() -> bool:
	if not check(previous.is_absolute_path(),"forms37 baseline directory supplied"): return false
	for name: String in ["one","two-mixed","two-hidden","correct"]:
		var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(previous.path_join("legacy-%s-forms37.json" % name)))
		if not check(tape is Dictionary and tape.get("form_rules") == K.NATIVE_101_CAST_RULES
			and REPLAY.validate_replay(tape,true).ok,"strict pre-fix replay: " + name): return false
	return true


func strict() -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and tape.get("form_rules") == "native-military-forms-38" and k.audit_zones().is_empty()
		and REPLAY.validate_replay(tape,true).ok,"forms38 strict replay and unique physical zones")


func events(kind: String) -> Array:
	return k.view_for(0).events.filter(func(row: Dictionary) -> bool: return row.kind == kind and row.get("skill") == G.QI)


func correct_guess() -> bool:
	if not natural_guess(): return false
	var hand: Array = k._players[PEER].hand.duplicate()
	var prior := k._discard.duplicate()
	return guess("heart") and check(decision().kind == "play" and not decision().has("pc_skill_zone")
		and hand == k._players[PEER].hand and prior == k._discard and events("hand_revealed").size() == 1,
		"correct first guess reveals owner's hand and neither strips nor opens an empty dialog") and strict()


func assert_route(n: int) -> bool:
	var d := decision()
	var spec: Dictionary = d.get("pc_skill_zone",{})
	return check(d.get("stage") == "qixi_strip" and d.actor == 0 and spec.get("spell") == 1107
		and spec.get("flags") == (Zone.HAND | Zone.EQUIP | Zone.JUDGE) and spec.get("clock",false)
		and spec.get("no_cancel",false) and spec.get("group") == {"min":n,"max":n}
		and spec.pass.is_empty() and spec.hand.size() == 4 and spec.equip.size() == 2
		and spec.judge.size() == 1 and spec.tip.contains(str(n) + "张牌")
		and spec.hand.all(func(back: Dictionary) -> bool: return back.size() == 2 and back.has("back"))
		and k.view_for(PEER).decision.is_empty() and k.view_for(1).decision.is_empty(),
		"owner-only 1107 slot view; exact %d across three real zones, no hidden faces" % n)


func zone_token(zone: Dictionary, name: String, index := 0) -> String:
	return String(zone[name][index].id)


func rules_batch() -> bool:
	if not (natural_guess() and guess("spade") and play("invoke") and guess("club") and play("qixi_stop") and assert_route(2)):
		return false
	var d := decision()
	var zone: Dictionary = d.pc_skill_zone
	var h0 := zone_token(zone,"hand",0)
	var h1 := zone_token(zone,"hand",1)
	var own: Array = k._players[PEER].hand.duplicate()
	var prior := k._discard.duplicate()
	var n: int = k.replay_record().commands.size()
	var raw := String(offer("hidden",-1,PEER).id)
	var invalid := [raw,Zone.group_id(PackedStringArray([h0])),Zone.group_id(PackedStringArray([h0,h0])),
		Zone.group_id(PackedStringArray([h0,h1,"h999"])),Zone.group_id(PackedStringArray([h0,"c2"]))]
	for id: String in invalid:
		if not check(not submit(id).ok and k.replay_record().commands.size() == n
			and decision().request_id == d.request_id and prior == k._discard and own == k._players[PEER].hand,
			"raw, short, duplicate, excess and nonexistent slot receipts cannot partially discard: " + id):
			return false
	var ai := AI.pick(k.view_for(0))
	if not check(String(ai.get("id","")).begins_with(Zone.GROUP) and not k.submit(PEER,d.request_id,d.revision,ai.id).ok,
		"AI builds batch receipt; target cannot issue it"):
		return false
	var choose := Zone.group_id(PackedStringArray([h0,h1]))
	if not check(submit(choose).ok and k.replay_record().commands.size() == n+1 and decision().kind == "play",
		"two opaque backs are settled by one batch receipt"): return false
	var removed: Array = own.filter(func(card: int) -> bool: return card not in k._players[PEER].hand)
	if not check(removed.size() == 2 and removed[0] != removed[1] and removed.all(func(card: int) -> bool: return card in k._discard)
		and k._players[PEER].weapon == 0 and k._players[PEER].armor == 1 and k._players[PEER].judgment.size() == 1,
		"distinct hidden physical cards discarded without touching other zones"):
		return false
	if not strict() or not (natural_guess() and guess("spade") and play("qixi_stop") and assert_route(1)): return false
	var chosen := AI.pick(k.view_for(0))
	return check(String(chosen.get("id","")).begins_with(Zone.GROUP) and submit(chosen.id).ok and decision().kind == "play",
		"mandatory timeout/AI fallback can commit an exact one-card receipt") and strict()


func short_stock() -> bool:
	if not (natural_guess(true) and guess("spade") and play("invoke") and guess("club")
			and play("invoke") and guess("diamond") and play("qixi_stop")):
		return false
	var spec: Dictionary = decision().get("pc_skill_zone",{})
	if not check(spec.get("group") == {"min":2,"max":2} and spec.hand.is_empty()
		and spec.equip.size() == 1 and spec.judge.size() == 1,
		"after five actually played Dismantlement cards, three failed guesses cap to two eligible cards"):
		return false
	var tokens := PackedStringArray([spec.equip.armor.id,spec.judge[0].id])
	return check(submit(Zone.group_id(tokens)).ok and decision().kind == "play"
		and k._players[PEER].judgment.is_empty() and k._players[PEER].armor == -1
		and 6 in k._discard and 1 in k._discard,"short stock discards both remaining eligible cards") and strict()


func ui(key: String) -> Control:
	return table.find_child(key,true,false) as Control


func visible_ui(key: String) -> bool:
	var n := ui(key)
	return n != null and n.is_visible_in_tree()


func visible_route(n: int) -> bool:
	var picker := ui("SourceZonePicker")
	var confirm := button("SourceZoneConfirm")
	return assert_route(n) and check(picker != null and picker.visible and picker._title.texture != null
		and picker._title.texture.resource_path.get_file() == TITLE and visible_ui("HandZone")
		and visible_ui("EquipmentZone") and visible_ui("JudgmentZone") and visible_ui("SourceSkillZoneClock")
		and not visible_ui("SourceZoneCancel") and confirm != null and confirm.disabled
		and not visible_ui("ZoneFace_2") and not visible_ui("ZoneFace_3"),
		"retail title, hand/equip/judgment rows, clock, disabled confirm, no cancel or hidden face")


func window_mixed() -> bool:
	if not (natural_guess() and guess("spade")): return false
	await begin_table()
	var d := decision()
	if not check(d.get("pc_labeled_options",false) and offer("invoke").label == "继续令其猜测"
		and offer("qixi_stop").label == "取消" and visible_ui("NativeOption_invoke") and visible_ui("NativeOption_qixi_stop"),
		"original retry/cancel buttons before the mandatory discard stage"):
		return false
	await create_timer(1.35).timeout
	await take_photo("01-qixi-retry")
	if not await click(ui("NativeOption_invoke")): return false
	if not check(sends == 1 and accepted and decision().get("stage") == "qixi_guess"
		and not decision().options.any(func(op: Dictionary) -> bool: return op.get("guess") == "spade"),
		"retry waits for peer, disallows the previously guessed suit"):
		return false
	if not guess("club"): return false
	await publish()
	if not await click(ui("NativeOption_qixi_stop")) or not visible_route(2): return false
	var stamp := int(decision().request_id)
	var deadline: int = host.current_view().decision_clock.deadline_ms
	var before: int = k.replay_record().commands.size()
	var h: Array = k._players[PEER].hand.duplicate()
	var prior := k._discard.duplicate()
	var hp: int = k._players[PEER].hp
	var swap: int = k._players[PEER].judgment[0].id
	if not check(sends == 2 and accepted and table._cancel_selection() and sends == 2 and visible_ui("SourceZonePicker"),
		"retry Cancel stops guessing but the actual discard window cannot be escaped"):
		return false
	await take_photo("02-qixi-three-zones")
	if not await click(ui("ZoneBack_0")): return false
	if not check(button("SourceZoneConfirm").disabled and sends == 2,"1 of 2 remains a draft"):
		return false
	if not await click(ui("ZoneBack_0")) or not await click(ui("ZoneFace_%d" % swap)): return false
	if not check(button("SourceZoneConfirm").disabled and sends == 2,
		"reclick deselects the first back; choosing judgment alone still cannot send"):
		return false
	if not await click(ui("ZoneBack_2")): return false
	if not check(not button("SourceZoneConfirm").disabled and sends == 2 and before == k.replay_record().commands.size()
		and h == k._players[PEER].hand and prior == k._discard and k._players[PEER].judgment.any(func(row: Dictionary) -> bool: return row.id == swap)
		and stamp == decision().request_id and deadline == int(host.current_view().decision_clock.deadline_ms),
		"mixed hand/judgment draft does not mutate zones or restart the request/clock"):
		return false
	await take_photo("03-qixi-selected-confirm")
	if not await click(button("SourceZoneConfirm")): return false
	var last: Dictionary = k.replay_record().commands.back()
	return check(sends == 3 and accepted and before+1 == k.replay_record().commands.size()
		and String(last.option).begins_with(Zone.GROUP) and k._players[PEER].hand.size() == h.size()-1
		and swap in k._discard and k._players[PEER].judgment.is_empty() and k._players[PEER].weapon == 0
		and k._players[PEER].hp == hp and not visible_ui("SourceZonePicker"),
		"one Confirm discards only the hidden card and actual judgment, then closes without damage") and strict()


func window_single() -> bool:
	if not (natural_guess() and guess("spade") and play("qixi_stop")): return false
	await begin_table()
	var gear := ui("ZoneFace_0") as Tile
	var seal := ui("JudgmentSeal_7_lebu")
	if not visible_route(1) or not check(seal != null and seal.visible
		and seal.get_global_rect().has_point(gear.get_global_rect().get_center()) and seal.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"seat's visible delayed mark overlaps the gear hit point but does not intercept the open chooser"):
		return false
	if not await click(gear): return false
	if not check(sends == 0 and not button("SourceZoneConfirm").disabled and k._players[PEER].weapon == 0,
		"even exact-one equipment input must await Confirm"):
		return false
	return (await click(button("SourceZoneConfirm"))) and check(sends == 1 and accepted and k._players[PEER].weapon == -1
		and 0 in k._discard and k._players[PEER].armor == 1 and k._players[PEER].judgment.size() == 1
		and not visible_ui("SourceZonePicker") and seal.mouse_filter == Control.MOUSE_FILTER_PASS,
		"one receipt removes only publicly selected equipment; desktop seal hover restored") and strict()
