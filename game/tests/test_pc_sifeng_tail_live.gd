extends "res://tests/test_pc_sifeng_live.gd"
## Native end-of-turn choices from real seed decks, without manipulating zones.


func close_table() -> void:
	session.stop()
	session.queue_free()
	table.queue_free()
	await settle()
	replies.clear()
	rejects.clear()


func route_three() -> bool:
	if not start(): return false
	if not check(submit(TargetDraft.option_id([1])).ok, "naturally choose just one host"): return false
	var spec: Dictionary = decision().pc_sifeng_distribution
	if not check(submit(Distribution.option_id(spec.seats, [[36,34,35]])).ok, "order the three physical top cards"):
		return false
	return reach(1, "play") and choose("end") and reach(0,Cao.ASK,"si_finish")


func row_has_no_tip() -> bool:
	return table._row.get_children().all(func(tile) -> bool: return tile._card_tip != "伺锋")


func recovery() -> void:
	if not route_three(): return
	await open_table()
	var take: Button = table._flow.get_node_or_null("SiFengTake")
	var burn: Button = table._flow.get_node_or_null("SiFengBurn")
	if not check(take != null and burn != null and take.accessibility_name == "获得伺锋牌"
			and burn.accessibility_name.begins_with("对") and burn.accessibility_name.ends_with("造成伤害"),
			"native two-option tail with stored target name"):
		await close_table()
		return
	await frame("01-native-tail-choice")
	var mark = table._layout_seats[1].divine_marks
	var split_count := true
	for viewer in range(1, 8):
		var target_view: Dictionary = k.view_for(viewer).players[1]
		var pile: Dictionary = target_view.general_piles.get(Cao._key(0), {})
		split_count = split_count and target_view.pc_sifeng_count == 3 and not pile.has("library") and not pile.has("faces")
	check(split_count and mark.visible and mark._values == PackedStringArray(["伺锋 3"])
		and mark._library_enabled and mark.size == Vector2(148, 40),
		"all seven other views see only one public count; the known source can click the mark")
	var library_hash := k.fingerprint()
	await click(mark)
	var library = table._card_library
	if check(library != null and library.visible and library.seat == 1 and library._rows.size() == 1
			and library._rows[0].label == "伺锋" and int(library._rows[0].tag) == 0
			and library._rows[0].faces.map(func(face: Dictionary) -> int: return int(face.id)) == [36,34,35]
			and k.fingerprint() == library_hash and replies.is_empty(), "click opens readonly known faces without spending any command"):
		await frame("00-sifeng-mark-opens-private-library")
		var outside := Vector2(660, 42)
		motion(outside)
		button(outside, true)
		button(outside, false)
		await settle()
		check(not library.visible and library._rows.is_empty() and replies.is_empty() and k.fingerprint() == library_hash,
			"click outside ends library without affecting the pending tail choice")
	var count: int = k.view_for(0).hand.size()
	await click(table._flow.get_node_or_null("SiFengTake"))
	var dlg = table._zone_picker
	var source := decision()
	if not check(source.stage == Cao.SI_RECOVER and dlg != null and dlg.visible and dlg._groups.size() == 1
			and dlg._skill_cancel == null and dlg._multi_confirm.disabled and dlg._yin_clock != null and dlg._yin_clock.visible
			and not table._self_timebar.visible and dlg._yin_clock.deadline_ms == session._clock_end
			and replies.size() == 1 and Cao._queue(k,1,0) == [36,34,35] and k.view_for(0).hand.size() == count,
			"first click opens private selector with the one original dialogue clock, not the table clock"):
		await close_table()
		return
	var cards: Array = dlg._groups[0].tiles
	check(cards.map(func(t) -> String: return String(t.name)) == ["ZoneFace_36","ZoneFace_34","ZoneFace_35"]
		and cards.all(func(t) -> bool: return t._card_tip == "伺锋" and t._card_tip_center == 68.0)
		and dlg._caption.text == "请选择获得3张牌" and row_has_no_tip() and k.view_for(1).decision.is_empty(),
		"printed faces keep their FIFO order; labels only belong to the selector")
	await frame("02-three-pile-card-labels")
	var before := k.fingerprint()
	await click(cards[2])
	await click(cards[0])
	check(dlg._multi_confirm.disabled and replies.size() == 1, "two selected cards cannot confirm")
	await click(cards[1])
	check(not dlg._multi_confirm.disabled and replies.size() == 1, "three real picks enable confirm only")
	await click(cards[0])
	check(dlg._multi_confirm.disabled and not cards[0].selected and k.fingerprint() == before, "deselect via pointer does not move the queue")
	await click(cards[0])
	await frame("03-recovery-selection-ready")
	await click(dlg._multi_confirm)
	check(replies.size() == 2 and replies.back() == "pc_zone_group:c36,c34,c35" and rejects.is_empty()
		and Cao._queue(k,1,0).is_empty() and k.view_for(0).hand.size() == count + 3
		and not dlg.visible and not mark.visible and row_has_no_tip() and k.audit_zones().is_empty()
		and Legacy.validate_replay(k.replay_record(),true).ok, "one ordered confirm restores the original physical cards with no persistent label")
	await frame("04-recovered-as-normal-hand")
	await close_table()


func mandatory_discard() -> void:
	var heroes := [9,913,10,14,19,25,26,28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 150:
		deck.append(["heart" if id == 0 else "spade",id%13+1,"sha" if id==0 else "shan"])
	k = K.new()
	if not (check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,
			{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"real seed with Cao in another seat")
			and reach(1,Cao.ASK,"si_offer") and check(submit(TargetDraft.option_id([0])).ok, "Cao selects local seat")
			and check(submit(Distribution.fallback(decision().pc_sifeng_distribution)).ok, "first stored physical card is black")
			and reach(0,"play") and choose("use",0,1) and reach(0,Cao.ASK,"si_discard")):
		return
	await open_table()
	var d := decision()
	var mark = table._layout_seats[0].divine_marks
	check(mark.visible and mark._values == PackedStringArray(["伺锋 2"]) and not mark._library_enabled
		and mark.mouse_filter == Control.MOUSE_FILTER_STOP, "counts remain visible but a holder without 1642 has no library or click-through")
	if mark.visible:
		await click(mark)
		check((table._card_library == null or not table._card_library.visible)
			and (table._face_actions == null or not table._face_actions.visible) and replies.is_empty(),
			"clicking a count without permission reveals nothing")
	var card: int = d.options[0].card
	var control: Control = table._row.get_node_or_null("Hand_%d" % card)
	var confirm: Button = table._flow.get_node_or_null("ConfirmAction")
	if check(d.pc_sifeng_discard and d.pc_material_edit.min == 1 and d.pc_material_edit.max == 1
			and table._prompt.text == "你已触发伺锋，请弃置1张牌"
			and confirm != null and confirm.disabled and not table._flow.has_node("SkillCancel"),
			"color mismatch opens a single-hand mandatory confirmation"):
		var before := k.fingerprint()
		await click(control)
		check(replies.is_empty() and k.fingerprint() == before and table._skill_input.picked == [card],
			"physical discard is staged on one card, not automatic")
		await frame("05-sifeng-mismatched-color-discard")
		await click(table._flow.get_node_or_null("ConfirmAction"))
		check(replies == [d.options[0].id] and rejects.is_empty() and card in k._discard
			and k.audit_zones().is_empty() and Legacy.validate_replay(k.replay_record(),true).ok,
			"one legacy legal discard wire accepted; zones and replay remain valid")
	await close_table()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and out.is_absolute_path() and DisplayServer.get_name() == "Windows",
			"isolated Windows 1334x750 tail test"):
		quit(2)
		return
	Prefs.live().choose_motion("off")
	await recovery()
	await mandatory_discard()
	print("PC_083_SIFENG_TAIL_WINDOW_PASS" if not errors else "PC_083_SIFENG_TAIL_WINDOW_FAIL")
	quit(int(errors != 0))
