extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## No state injection: inputs are actual fixed-deck military-8 decisions and true window clicks.
const Wu := preload("res://rules/pc_native_shi_zhaoyun_rules.gd")
const Forms := preload("res://presentation/original_pc/table/native_skill_input.gd")
const VIRTUAL_ID := 1073741818


func boot(prints: Dictionary = {}, form := K.NATIVE_079_CAST_RULES) -> bool:
	k = K.new()
	k._military_form_revision = form
	var heroes := [925, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 150:
		var kind := "sha" if i in [0, 4, 28] else "jiu" if i == 1 else "tao" if i == 2 else "shan"
		deck.append(["heart", i % 13 + 1, prints.get(i, kind)])
	return k.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1)


func skill_ops(action: String) -> Array:
	return decision().options.filter(func(o: Dictionary) -> bool: return o.action == action and o.skill == Wu.WU)


func form_op(action: String, nature: String, target := -1) -> Dictionary:
	for row: Dictionary in skill_ops(action):
		if row.get("nature", "") == nature and (target < 0 or int(row.target) == target):
			return row
	return {}


func nature_use(nature: String, target: int) -> bool:
	return k._events.any(func(e: Dictionary) -> bool:
		return (e.kind == "use" and e.get("skill_form") == Wu.WU and e.get("card") == "sha"
			and e.get("nature", "") == nature and e.get("target") == target and e.get("materials", []) == []))


func borrowed_start() -> bool:
	if not boot({3:"qinggang",5:"jiedao"}) or not (reach(0,"play") and play("use",3,0)
			and play("use",1,0) and reach(1,"play")):
		return false
	for o: Dictionary in decision().options:
		if o.action == "use" and int(o.card) == 5 and int(o.target) == 0 and o.get("collateral_victim",-1) == 7:
			return submit(o.id).ok and reach(0,"collateral_sha")
	return false


func gate() -> void:
	if not check(boot() and reach(0,"play") and skill_ops("use").is_empty() and play("use",1,0),
		"records a genuine Wine before the first virtual option"):
		return
	var rel: Array = skill_ops("use").filter(func(o:Dictionary) -> bool: return int(o.target) == 1)
	if not check(rel.map(func(o:Dictionary) -> String: return o.get("nature","")) == ["","fire","thunder"]
		and rel.all(func(o:Dictionary) -> bool: return o.card < 0 and o.pc_wuyi)
		and int(offer("use",0,1).card) == 0, "ordinary physical Sha and the three legal 1673 subtype offers coexist"):
		return
	if not check(submit(form_op("use","fire",1).id).ok and nature_use("fire",1)
		and 0 in k._players[0].hand and k._players[0].b9_wu_names == ["jiu"], "one real virtual Fire Sha, no physical material or new name"):
		return
	check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok, "forms-21 strict replay")
	if not check(borrowed_start() and skill_ops("use_sha").size() == 3 and not offer("use_sha",0,7).is_empty()
		and decision().pc_reply_clock and k.view_for(1).decision.is_empty()
		and skill_ops("use_sha").all(func(o:Dictionary) -> bool: return int(o.target) == 7), "borrowed sword only targets its fixed victim; clock is seat-private"):
		return
	check(submit(form_op("use_sha","thunder",7).id).ok and nature_use("thunder",7)
		and 0 in k._players[0].hand and k._players[0].b9_wu_names == ["jiu"]
		and REPLAY.validate_replay(k.replay_record(), true).ok, "requested USE Thunder Sha keeps actual material and strict replay")
	for trick: String in ["juedou","nanman"]:
		if not (boot({5:trick,7:"sha"}) and reach(0,"play") and play("use",1,0) and reach(1,"play")
			and play("use",5,0 if trick == "juedou" else 1) and reach(0,"duel" if trick == "juedou" else "aoe_sha")):
			check(false,"natural pure PLAY "+trick)
			return
		check(skill_ops("respond").is_empty() and not offer("respond",0).is_empty(), "no virtual 1673 in pure PLAY "+trick+", physical Sha keeps legal")
	if not (boot({5:"juedou"},K.NATIVE_078_CAST_RULES) and reach(0,"play") and play("use",1,0) and reach(1,"play")
		and play("use",5,0) and reach(0,"duel")):
		return
	var old := form_op("respond","")
	check(not old.is_empty() and submit(old.id).ok and k.replay_record().get("form_rules") == K.NATIVE_078_CAST_RULES
		and REPLAY.validate_replay(k.replay_record(),true).ok, "old forms-20 pure PLAY history still strictly replays")
	if not (boot() and reach(0,"play") and play("use",1,0) and reach(1,"play")
		and play("use",4,0) and reach(0,"dodge")):
		return
	var answer := form_op("respond","")
	check(not answer.is_empty() and decision().pc_reply_clock and answer.effective == "shan" and not offer("respond",3).is_empty()
		and submit(answer.id).ok and 3 in k._players[0].hand and k._players[0].b9_wu_names == ["jiu"]
		and REPLAY.validate_replay(k.replay_record(),true).ok, "requested USE Shan keeps physical Dodge and does not record a real card")


func rail() -> Button:
	for i in table._view.players[0].native_skill_buttons.size():
		if table._view.players[0].native_skill_buttons[i].spell == 1673:
			return table._standard_skills[i]
	return null


func chooser(key: String) -> TextureButton:
	return table._magic_basic._buttons.get(key) as TextureButton if table._magic_basic != null else null


func visible_magic() -> bool:
	return table._magic_basic != null and table._magic_basic.is_visible_in_tree()


func active_window(borrowed := false) -> void:
	if borrowed:
		if not check(borrowed_start(), "natural borrowed Sha window"):
			return
	elif not (boot() and reach(0,"play") and play("use",1,0)):
		return
	await begin_table()
	if await click(rail()) and check(visible_magic() and sends == 0
		and table._magic_basic._left == ["sha","sha:fire","sha:thunder"] and table._magic_basic._title.texture != null
		and not chooser("shan").is_visible_in_tree(), "native magic chooser has only three authored Sha buttons and no receipt"):
		check(chooser("sha").position == Vector2(606, 200.5)
			and chooser("sha:fire").position - chooser("sha").position == Vector2(0, 82)
			and chooser("sha:thunder").position - chooser("sha").position == Vector2(0, 164),
			"three Sha forms use the native one-column origin and row pitch")
		await take_photo("04-borrowed-choices" if borrowed else "01-active-choices")
		if await click(chooser("sha:thunder")) and check(not visible_magic() and hand(VIRTUAL_ID) != null
			and hand(VIRTUAL_ID)._skill_virtual_mark != null and hand(VIRTUAL_ID).selected and sends == 0,
			"selected virtual Thunder Sha uses source badge and raises only the presentation tile"):
			await take_photo("05-borrowed-virtual" if borrowed else "02-active-virtual")
			if not borrowed:
				await click(button("SkillCancel"))
				check(sends == 0 and visible_magic() and hand(VIRTUAL_ID) == null, "target cancel returns to selector and clears the virtual tile locally")
				await click(button("MagicCancel"))
				check(sends == 0 and not visible_magic() and hand(0) != null, "dialog close returns to ordinary physical cards")
				await click(rail())
				await click(chooser("sha:thunder"))
			var target := 7 if borrowed else 1
			await click(table._layout_seats[target].face_hit)
			check(sends == 0 and not button("ConfirmAction").disabled, "only choosing legal target enables one confirm")
			await take_photo("06-borrowed-target" if borrowed else "03-active-target")
			await click(button("ConfirmAction"))
			check(sends == 1 and accepted and nature_use("thunder", target)
				and hand(VIRTUAL_ID) == null and hand(0) != null
				and REPLAY.validate_replay(k.replay_record(),true).ok, "exactly one accepted real Thunder Sha receipt, virtual tile cleaned")
	await end_table()


func shan_window() -> void:
	if not (boot() and reach(0,"play") and play("use",1,0) and reach(1,"play")
			and play("use",4,0) and reach(0,"dodge")):
		return
	await begin_table()
	var deadline := int(host.current_view().get("decision_clock", {}).get("deadline_ms", -1))
	if await click(rail()) and check(sends == 0 and not visible_magic() and hand(3) != null
		and hand(VIRTUAL_ID) != null and hand(VIRTUAL_ID).selected and hand(VIRTUAL_ID)._skill_virtual_mark != null
		and table._prompt.text.contains("视为使用一张【闪】"), "skill auto-selects virtual Dodge in hand, no modal and no receipt"):
		await take_photo("07-virtual-dodge-entry")
		await create_timer(0.8).timeout # Native public-card flight settles before measuring the UI.
		var ok := button("ConfirmAction")
		var back := button("SkillCancel")
		check(ok != null and back != null and ok.is_visible_in_tree() and back.is_visible_in_tree()
			and deadline > 0 and table._self_timebar.visible and table._self_timebar.deadline_ms == deadline
			and not ok.disabled and not ok.get_global_rect().intersects(back.get_global_rect())
			and not ok.get_global_rect().intersects(table._prompt.get_global_rect()),
			"stable Dodge confirm/cancel and prompt have separate bounds")
		print("DODGE_LAYOUT confirm=", ok.get_global_rect(), " cancel=", back.get_global_rect(),
			" prompt=", table._prompt.get_global_rect()," bar visible=",table._self_timebar.visible)
		await take_photo("08-virtual-dodge-settled")
		await click(button("SkillCancel"))
		check(sends == 0 and hand(VIRTUAL_ID) == null and hand(3) != null and not hand(3).disabled
			and table._self_timebar.visible and table._self_timebar.deadline_ms == deadline,
			"local virtual Dodge back restores physical Dodge without renewing its clock or falsely responding")
		await click(rail())
		await click(button("ConfirmAction"))
		check(sends == 1 and accepted and hand(VIRTUAL_ID) == null and hand(3) != null
			and k._players[0].b9_wu_names == ["jiu"], "one accepted virtual Dodge receipt and stable physical hand")
	await end_table()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty()
		or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750))),
		"isolated runtime; native 1334x750 Windows when capturing"):
		quit(2)
		return
	if capture.is_empty():
		gate()
	else:
		await active_window(false)
		await active_window(true)
		await shan_window()
	print("PC_WUYI_INPUT_PASS" if failures == 0 else "PC_WUYI_INPUT_FAIL")
	quit(int(failures != 0))
