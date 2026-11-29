extends "res://tests/test_pc_mou_luoshen_anchor.gd"
## Ding Yuan #530, BeiZhu #11235: two real branches, no synthetic state injection.
const Raid := preload("res://rules/pc_native_sp_raid_rules.gd")
const TITLE_ART := "res://assets/local/original_pc/skill_zone_titles/game_skill_tittle_11235.png"
const HINT := "你选择1角色观看手牌，根据有无杀进行操作"
const LEGACY_WITH_SHA := "4ea198f3fefe4cef14f0fc730363770e7d91fc59b0f50a7bb39e34c572f4be92"
const LEGACY_NO_SHA := "b075ae0f6ea0e568aedad72a562f151a3dcfa8ba54cbd99d88db509c1af57ea9"


func check(ok: bool, message: String) -> bool:
	if ok:
		print("PASS ", message)
	else:
		failures += 1
		push_error("PC_DINGYUAN_BEIZHU_11235: " + message)
	return ok


func reach_legacy_play() -> bool:
	for _i in 120:
		var d := decision()
		if d.get("actor") == 1 and d.get("kind") == "play": return true
		var reply := option("pass")
		if reply.is_empty(): reply = option("end")
		if reply.is_empty() and not d.get("options", []).is_empty(): reply = d.options.front()
		if not submit(reply): break
	return check(false, "replay exact historical legal sequence to seat 1")


func make_ding(with_sha: bool, legacy := false) -> bool:
	var ids := [2, 530, 9, 10, 14, 19, 25, 28] if legacy else [530, 2, 9, 10, 14, 19, 25, 28]
	var heroes := ids.map(func(n: int) -> String: return H.key(n))
	var deck: Array = []
	var sha_ids := [1, 2] if legacy else [4, 5]
	for i in 150:
		deck.append(["spade", 8, "sha"] if i == 36 or (with_sha and i in sha_ids) else ["heart", 2, "shan"])
	# Historical hashes also pin the original printed suit/rank of each material.
	if with_sha and legacy:
		deck[1] = ["club", 9, "sha"]
		deck[2] = ["spade", 7, "sha"]
	kernel = K.new()
	if legacy: kernel._military_form_revision = K.MOU_LUOSHEN_ANCHOR_RULES
	return (kernel.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"heroes": heroes, "roles": M.roles(M.EIGHT), "deck": deck}, H.REVISION_B5_V1)
		and (reach_legacy_play() if legacy else reach(0, "play")))


func held(seat: int, id: int) -> bool:
	return kernel.view_for(seat).hand.any(func(f: Dictionary) -> bool: return f.id == id)


func cast_legal() -> bool:
	var d := decision()
	var cast := option(Raid.PLAY, -1, 1)
	var offers: Array = d.options.filter(func(o: Dictionary) -> bool: return o.action == Raid.PLAY)
	return check(not cast.is_empty() and offers.size() == 7 and offers.all(func(o: Dictionary) -> bool:
			return o.card == -1 and o.target in range(1, 8)),
		"active card-free spell offers real nonself hand holders, no separate opener")


func play_dodge_twice() -> bool:
	for idx in 2:
		var d := decision()
		if not check(d.get("kind") == "dodge" and d.actor == 0 and option("sp_raid_begins").is_empty()
				and not held(1, 4 + idx) and (idx > 0 or held(1, 5)),
				"forced Sha %d independently leaves the target's actual hand before Ding replies" % (idx + 1)):
			return false
		if not submit(option("respond", idx)):
			return check(false, "legally evade each forced Sha with a different card")
	return check(reach(0, "play") and not held(1, 4) and not held(1, 5) and held(1, 6)
			and option(Raid.PLAY, -1, 1).is_empty() and kernel.audit_zones().is_empty(),
			"only real queued Sha leave; ordinary card stays and phase use is spent")


func verify_board() -> bool:
	var d := decision()
	var board: Dictionary = d.get("pc_skill_zone", {})
	var faces: Array = board.get("hand", []).map(func(row: Dictionary) -> int: return row.face.id)
	return check(d.get("stage") == "bei_discard" and board.get("spell") == 11235
			and board.get("single_receipt") == true and board.flags == 3 and board.pass.is_empty()
			and board.judge.is_empty() and faces == [4, 5, 6, 7]
			and kernel.view_for(2).decision.is_empty() and not kernel.view_for(2).has("pc_skill_zone"),
		"private mandatory picker contains the exact target's physical faces; no judge or bypass")


func verify_equipped_not_judgment() -> bool:
	var heroes := [530, 2, 9, 10, 14, 19, 25, 28].map(func(n: int) -> String: return H.key(n))
	var roles := M.roles(M.EIGHT)
	roles[0] = "zhong"
	roles[1] = "zhu"
	var deck: Array = []
	for i in 150:
		deck.append(["spade", 5, "qinglong"] if i == 0 else (["spade", 1, "shandian"] if i == 1 else ["heart", 2, "shan"]))
	kernel = K.new()
	if not check(kernel.start_military_hero_batch(81, heroes[0], M.EIGHT,
			{"heroes": heroes, "roles": roles, "deck": deck}, H.REVISION_B5_V1)
			and reach(1, "play") and submit(option("use", 0, 1)) and reach(1, "play")
			and submit(option("use", 1, 1)) and reach(1, "play") and submit(option("end"))
			and reach(0, "play") and submit(option(Raid.PLAY, -1, 1)),
			"naturally place another player's weapon and Lightning before the no-Sha cast"):
		return false
	var d := decision()
	var discard := option("sp_raid_beizone", 0, 1)
	if not check(d.get("stage") == "bei_discard" and not discard.is_empty()
			and d.get("pc_skill_zone", {}).get("equip", {}).get("weapon", {}).get("face", {}).get("id") == 0
			and option("sp_raid_beizone", 1, 1).is_empty() and int(kernel._players[1].judgment.front().id) == 1,
			"actual equipped card is selectable but the actual pending judgment is not offered"):
		return false
	return check(submit(discard) and int(kernel._players[1].weapon) < 0 and 0 in kernel._discard
		and int(kernel._players[1].judgment.front().id) == 1 and Replay.validate_replay(kernel.replay_record()).ok,
		"equipped receipt discards only that physical card; judgment stays in zone and replay validates")


func test_rules() -> void:
	if not (make_ding(true) and cast_legal() and submit(option(Raid.PLAY, -1, 1)) and play_dodge_twice()):
		return
	check(Replay.validate_replay(kernel.replay_record()).ok, "new one-commit with-Sha record replays")
	if not verify_equipped_not_judgment(): return
	if not (make_ding(false) and cast_legal() and submit(option(Raid.PLAY, -1, 1)) and verify_board()
			and submit(option("sp_raid_beihand", 4, 1))):
		return
	check(not held(1, 4) and 4 in kernel._discard and not held(1, 36)
		and not decision().has("pc_skill_zone") and decision().get("pc_beizhu_award", false),
		"discard closes private chooser before the independent reward decision")
	if not check(submit(option("sp_raid_beiaward", -1, 1)) and held(1, 36)
			and kernel.view_for(1).hand.all(func(f: Dictionary) -> bool:
				return 11235 not in f.get("native_red_tags", []))
			and kernel.audit_zones().is_empty() and Replay.validate_replay(kernel.replay_record()).ok,
			"no-Sha reward actually obtains a new Sha without inventing provenance"):
		return
	for with_sha: bool in [true, false]:
		if not (make_ding(with_sha, true) and submit(option(Raid.PLAY)) and submit(option("sp_raid_beipeer", -1, 0))):
			return
		if with_sha:
			if not (check(decision().get("stage") == "bei_show" and submit(option("sp_raid_begins")),
					"v17 legacy show confirmation remains legal") and reach_legacy_play()): return
		elif not (submit(option("sp_raid_beihand", 1, 0)) and submit(option("sp_raid_beiaward", -1, 0))):
			return
		var record := kernel.replay_record()
		check(record.hash == (LEGACY_WITH_SHA if with_sha else LEGACY_NO_SHA) and Replay.validate_replay(record).ok,
			"frozen 075 original branch remains playable without fingerprint drift")


func rail() -> Control:
	for i in table._standard_skills.size():
		if table._view.players[0].native_skill_buttons[i].key == Raid.BEI: return table._standard_skills[i]
	return null


func window_branch(with_sha: bool) -> void:
	if not (make_ding(with_sha) and cast_legal()): return
	await mount()
	var before := kernel.fingerprint()
	var d := decision()
	var deadline := int(host.current_view().get("decision_clock", {}).get("deadline_ms", 0))
	var wire: String = option(Raid.PLAY, -1, 1).id
	await press(rail())
	if not check(table._skill_input.mode == "portrait" and table._prompt.text == HINT
			and button("ConfirmAction") != null and button("ConfirmAction").disabled
			and sent.is_empty() and deadline > 0 and kernel.fingerprint() == before,
			"real skill button opens shared portrait draft locally instead of issuing a command"):
		await unmount()
		return
	await press(table._layout_seats[0].face_hit)
	check(button("ConfirmAction").disabled and (table._face_actions == null or not table._face_actions.visible),
		"self is invalid and does not interrupt draft with an inspect menu")
	await press(table._layout_seats[1].face_hit)
	check(not button("ConfirmAction").disabled and sent.is_empty(), "legal portrait unlocks confirm without committing")
	await press(button("SkillCancel"))
	check(sent.is_empty() and kernel.fingerprint() == before and decision().request_id == d.request_id
		and host.current_view().decision_clock.deadline_ms == deadline, "active cancel retracts only the client draft, same play clock")
	await press(rail())
	await press(table._layout_seats[1].face_hit)
	if with_sha: await shot("01-beizhu-one-portrait")
	await press(button("ConfirmAction"))
	if not check(sent == [wire] and accepted and not kernel.view_for(2).has("pc_skill_zone"),
			"one Confirm casts the complete target selection, never an extra caster command"):
		await unmount()
		return
	if with_sha:
		if check(decision().get("kind") == "dodge" and option("sp_raid_begins").is_empty(),
				"production window immediately enters the normal first Sha response, no invented chooser"):
			await shot("02-beizhu-forced-sha")
			play_dodge_twice()
	else:
		var picker: Control = table._zone_picker
		if verify_board() and check(picker != null and picker.visible and picker._title.texture != null
				and picker._title.texture.resource_path == TITLE_ART and picker._multi_confirm.disabled
				and picker._skill_cancel == null and not picker.cancel_skill()
				and picker._yin_clock.visible and picker._groups.size() == 2,
				"original title, hand and equip rows, locked modal needs a specific selection"):
			var card := picker.find_child("ZoneFace_4", true, false) as Tile
			var second := picker.find_child("ZoneFace_5", true, false) as Tile
			await press(card)
			check(card.selected and not picker._multi_confirm.disabled and sent.size() == 1 and held(1, 4),
				"pressing a revealed card drafts but does not discard it")
			await press(second)
			check(not card.selected and second.selected and not picker._multi_confirm.disabled, "single-pick replaces the earlier face")
			await press(second)
			check(picker._multi_confirm.disabled and not second.selected, "retapping a selected face retracts only the draft")
			await press(card)
			await shot("03-beizhu-locked-discard")
			var discard: String = option("sp_raid_beihand", 4, 1).id
			await press(picker._multi_confirm)
			if check(accepted and sent == [wire, discard] and not held(1, 4) and not picker.visible
					and button("ConfirmAction") != null and button("BeizhuNoReward") != null
					and table._prompt.text.begins_with("是否令") and table._prompt.text.ends_with("摸1张杀"),
					"native discard Confirm commits one legal physical receipt and opens optional reward"):
				await shot("04-beizhu-reward")
				await press(button("BeizhuNoReward"))
				check(accepted and sent.size() == 3 and not held(1, 36), "reward Cancel does not add a card")
	await unmount()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty() or (capture.is_absolute_path()
			and root.size == Vector2i(1334, 750) and DisplayServer.get_name() == "Windows")), "isolated rules or true fixed PC window"):
		quit(2)
		return
	if capture.is_empty():
		test_rules()
	else:
		DirAccess.make_dir_recursive_absolute(capture)
		await window_branch(true)
		await window_branch(false)
	print("PC_DINGYUAN_BEIZHU_11235_PASS" if failures == 0 else "PC_DINGYUAN_BEIZHU_11235_FAIL")
	quit(int(failures != 0))
