extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Natural military-eight, two independently submitted ZhanHuo decisions.
const Campaign := preload("res://rules/pc_native_divine_campaign_rules.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Form45 := "native-military-forms-45"
const Form46 := "native-military-forms-46"
const Peer := 1
const OtherChained := 2
const Weapon := 0
var evidence := ""


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--proof-dir="):
			evidence = arg.trim_prefix("--proof-dir=")
	var ok := check(evidence.is_absolute_path() and "--isolated-prefs" in args, "isolated profile and absolute replay output")
	var legacy := "--write-legacy" in args
	var window := "--window-check" in args
	if ok:
		if window:
			ok = await window_group()
		else:
			ok = write_legacy() if legacy else validate_history() and cancel_and_confirm() and small_group() and ai_and_timeout()
	print("PC_ZHANHUO_111_%s_%s" % ["WINDOW" if window else "BASELINE" if legacy else "RULES", "PASS" if ok and failures == 0 else "FAIL"])
	quit(int(not ok or failures > 0))


func natural(form: String, marks := 2) -> bool:
	var heroes := [440,3,5,9,10,14,19,25].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	var specials := {0:"qinggang", 1:"sha", 3:"tiesuo", 32:"tiesuo"}
	if marks == 2:
		specials[2] = "juedou"
	for id: int in 120:
		deck.append(["club", id % 13 + 1, specials.get(id, "shan")])
	k = K.new()
	k._military_form_revision = form
	if not check(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {
		"roles":M.roles(M.EIGHT), "heroes":heroes, "deck":deck,
	}, H.REVISION_B5_V1), "real Military-8 deal: " + form):
		return false
	if not (reach(0, "play") and play("use", Weapon, 0) and play("use", 1, Peer) and reach(0, "play")):
		return false
	if marks == 2 and not (play("use", 2, Peer) and reach(0, "play")):
		return false
	return (chain([0, Peer], 3) and chain([OtherChained], 32)
		and check(Campaign._marks(k, 0) == marks and k._players[0].get("weapon") == Weapon
			and k._players[0].linked and k._players[Peer].linked and k._players[OtherChained].linked
			and not k._players[3].linked, "actual Sha/Duel builds military marks; equipped self and two real Iron-Chain targets"))


func chain(targets: Array[int], card: int) -> bool:
	for op: Dictionary in decision().get("options", []):
		if op.action == "use" and op.card == card and op.get("targets", []) == targets:
			return check(submit(op.id).ok, "real Iron Chain: " + str(targets)) and reach(0, "play")
	return check(false, "find Iron Chain target receipt " + str(targets))


func zhan() -> bool:
	return play(Campaign.PLAY) and check(decision().get("stage") == "zhanhuo_peers", "offers first group")


func strict(tape: Variant, form: String) -> bool:
	return check(tape is Dictionary and tape.get("form_rules") == form and REPLAY.validate_replay(tape, true).ok,
		"strict deterministic replay: " + form)


func write_tape(file: String, form: String) -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	if not strict(tape, form):
		return false
	var output := FileAccess.open(evidence.path_join(file), FileAccess.WRITE)
	if not check(output != null, "archive real " + file):
		return false
	output.store_string(JSON.stringify(tape))
	output.close()
	return true


func validate_history() -> bool:
	return strict(JSON.parse_string(FileAccess.get_file_as_string(evidence.path_join("legacy-forms45.json"))), Form45)


func write_legacy() -> bool:
	if not (natural(Form45) and zhan() and play("choose_peer", -1, 0)):
		return false
	if not check(offer("choose_peer", -1, 0).is_empty() and decision().selected_count == 1
			and not decision().has("pc_target_draft") and Campaign._marks(k, 0) == 2,
			"old first click is an authoritative command; seat 0 removed from options; individual unselect unavailable"):
		return false
	return (play("choose_peer", -1, Peer) and play("commit")
		and check(decision().get("stage") == "zhanhuo_fire", "old independent fire request")
		and play("choose_peer", -1, Peer) and k.audit_zones().is_empty() and write_tape("legacy-forms45.json", Form45))


func local_select(picked: Array[int], spec: Dictionary, seat: int) -> bool:
	if not Draft.can_pick(spec, picked, seat):
		return false
	if seat in picked:
		picked.erase(seat)
	else:
		picked.append(seat)
	return true


func cancel_and_confirm() -> bool:
	if not (natural(Form46) and zhan()):
		return false
	var d := decision()
	var spec: Dictionary = d.get("pc_target_draft", {})
	var before: int = k.replay_record().commands.size()
	var hp_before: int = k._players[Peer].hp
	if not check(spec.get("seats") == [0, Peer, OtherChained] and spec.get("min") == 1 and spec.get("max") == 2
			and spec.get("can_cancel", false) and not d.has("commit")
			and k.view_for(1).decision.is_empty() and k.view_for(2).decision.is_empty(),
			"only the owner sees the first effective linked-seat offers and optional range 1–2"):
		return false
	var picked: Array[int] = []
	if not check(local_select(picked, spec, OtherChained) and local_select(picked, spec, Peer)
			and not Draft.can_pick(spec, picked, 0) and local_select(picked, spec, OtherChained)
			and local_select(picked, spec, 0) and picked == [Peer,0] and k.replay_record().commands.size() == before
			and Campaign._marks(k, 0) == 2 and k._players[0].get("weapon") == Weapon,
			"shared local selection can remove the wrong portrait to free capacity; no command, cost or removal"):
		return false
	var wire := Draft.option_id(picked)
	for illegal: String in [Draft.PREFIX, Draft.PREFIX + "0,0", Draft.PREFIX + "0,1,2", Draft.PREFIX + "0,3",
			Draft.PREFIX + "0,8", Draft.PREFIX + "0,01", offer("choose_peer", -1, 0).id]:
		if not check(not submit(illegal).ok and decision().request_id == d.request_id
				and k.replay_record().commands.size() == before and Campaign._marks(k, 0) == 2
				and k._players[0].get("weapon") == Weapon,
				"no payment from missing/forged/oversized/individual first receipt " + illegal):
			return false
	if not check(not k.submit(Peer, d.request_id, d.revision, wire).ok and not k.submit(0, d.request_id, int(d.revision)-1, wire).ok,
			"first group rejects the wrong actor and stale revision"):
		return false
	if not check(submit(Draft.CANCEL).ok and decision().kind == "play" and not offer(Campaign.PLAY).is_empty()
			and Campaign._marks(k, 0) == 2 and k._players[0].get("weapon") == Weapon,
			"cancelling editable first group does not spend marks/equipment nor use the skill"):
		return false
	if not zhan():
		return false
	d = decision()
	before = k.replay_record().commands.size()
	host = Session.new()
	root.add_child(host)
	host._begin_live(k, M.EIGHT)
	var accepted_group := host.local_choice(d.request_id, d.revision, wire)
	var duplicate := host.local_choice(d.request_id, d.revision, wire)
	host.free()
	host = null
	var fire := decision()
	if not check(accepted_group and not duplicate and k.replay_record().commands.size() == before + 1
			and k.replay_record().commands.back().option == wire and Campaign._marks(k, 0) == 0
			and Weapon in k._discard and int(k._players[Peer].hp) == hp_before,
			"one MatchSession group commit spends all marks/strips actual equipped selected self before damage"):
		return false
	var fire_spec: Dictionary = fire.get("pc_target_draft", {})
	var bare_fire := String(offer("choose_peer", -1, Peer).id)
	if not check(fire.stage == "zhanhuo_fire" and [Peer,0] == fire_spec.get("seats")
			and fire_spec.get("min") == 1 and fire_spec.get("max") == 1 and not fire_spec.get("can_cancel", true)
			and offer("pass").is_empty() and not submit(bare_fire).ok and not submit(Draft.CANCEL).ok
			and not submit(Draft.PREFIX + "1,0").ok and not submit(Draft.PREFIX + "2").ok
			and int(k._players[Peer].hp) == hp_before,
			"second independent request cannot cancel or target another linked but uncommitted seat"):
		return false
	if not (submit(Draft.PREFIX + str(Peer)).ok and reach(0, "play")):
		return false
	return (check(int(k._players[Peer].hp) == hp_before - 1 and not k._players[Peer].linked
			and offer(Campaign.PLAY).is_empty() and k.audit_zones().is_empty(),
			"only independent fire decision triggers damage and normal chain propagation; no recast")
		and write_tape("live-group-forms46.json", Form46))


func small_group() -> bool:
	if not (natural(Form46, 1) and zhan()):
		return false
	if not check(decision().pc_target_draft.max == 1 and not submit(Draft.PREFIX + "0,1").ok
			and submit(Draft.PREFIX + str(Peer)).ok and int(k._players[0].get("weapon", -1)) == Weapon,
			"one mark caps the group, and an excluded linked seat does not lose equipment"):
		return false
	return (submit(Draft.PREFIX + str(Peer)).ok and reach(0, "play")
		and write_tape("live-single-forms46.json", Form46))


func ai_and_timeout() -> bool:
	if not (natural(Form46) and zhan()):
		return false
	host = Session.new()
	root.add_child(host)
	host.local_pc_play_seconds = 60
	host._begin_live(k, M.EIGHT)
	host._timer.stop()
	host._clock_end = Time.get_ticks_msec() - 1
	host._tick() # Trigger the production timeout handler without waiting its whole interval.
	var ok := check(decision().kind == "play" and Campaign._marks(k, 0) == 2
		and k._players[0].get("weapon") == Weapon and k.replay_record().commands.back().option == Draft.CANCEL,
		"first phase timeout discards the draft, not military marks or equipment")
	if ok:
		var start := offer(Campaign.PLAY)
		var d := decision()
		ok = check(not start.is_empty() and host.local_choice(d.request_id, d.revision, start.id),
			"start a fresh first group through MatchSession after timeout")
	if ok:
		var view := k.view_for(0)
		var d: Dictionary = view.decision
		var ai: Dictionary = Ai.pick(view)
		var picked := Draft.checked_choice(d.pc_target_draft, ai.get("id", ""))
		ok = check(picked.get("action") == Draft.COMMIT and picked.get("targets") == [Peer, OtherChained]
			and host.local_choice(d.request_id, d.revision, ai.id), "actual AI picks a legal opposing group without stripping self")
	if ok:
		var view := k.view_for(0)
		var d: Dictionary = view.decision
		var ai: Dictionary = Ai.pick(view)
		var picked := Draft.checked_choice(d.pc_target_draft, ai.get("id", ""))
		host._clock_end = Time.get_ticks_msec() - 1
		host._tick()
		ok = check(picked.get("action") == Draft.COMMIT and picked.targets.size() == 1
			and int(picked.targets[0]) in [Peer, OtherChained] and k.replay_record().commands.back().option == ai.id
			and decision().kind == "play" and k.audit_zones().is_empty(),
			"mandatory timeout uses the AI-recommended valid committed seat and really resolves the fire")
	host.free()
	host = null
	return ok and write_tape("live-ai-timeout-forms46.json", Form46)


func window_group() -> bool:
	if not check(DisplayServer.get_name() != "headless", "Windows renderer required") or not (natural(Form46) and zhan()):
		return false
	capture = evidence
	await begin_table()
	var pre := k.fingerprint()
	var ok := check(table._skill_input.mode == "target_draft" and button("ConfirmAction") != null
		and button("ConfirmAction").disabled and button("TargetDraftCancel") != null,
		"live production table enables first portrait draft, not generic option list")
	if ok:
		await click(table._layout_seats[OtherChained].face_hit)
		await click(table._layout_seats[Peer].face_hit)
		await click(table._layout_seats[OtherChained].face_hit)
		await click(table._layout_seats[0].face_hit)
		ok = check(sends == 0 and k.fingerprint() == pre and table._skill_input.picked_seats == [Peer,0]
			and table._layout_seats[Peer]._picked and table._layout_seats[0]._picked
			and not table._layout_seats[OtherChained]._picked and not button("ConfirmAction").disabled,
			"live UI retap removes the wrong chained seat, self can be selected, no real command yet")
	if ok:
		await take_photo("window-first-group")
		await click(button("ConfirmAction"))
		ok = check(sends == 1 and accepted and decision().get("stage") == "zhanhuo_fire"
			and k.replay_record().commands.back().option == Draft.PREFIX + "1,0",
			"first group in production table sends exactly once and advances the independent request")
	if ok:
		ok = check(table._skill_input.mode == "target_draft" and button("ConfirmAction") != null
			and button("ConfirmAction").disabled and button("TargetDraftCancel") == null,
			"mandatory fire decision resets the first draft and renders no cancel")
	if ok:
		await click(table._layout_seats[OtherChained].face_hit)
		ok = check(sends == 1 and table._skill_input.picked_seats.is_empty(),
			"excluded but chained portrait stays ineligible on live fire request")
	if ok:
		await click(table._layout_seats[Peer].face_hit)
		ok = check(sends == 1 and table._skill_input.picked_seats == [Peer] and not button("ConfirmAction").disabled,
			"fire portrait select stays local until separate confirmation")
	if ok:
		await take_photo("window-fire-target")
		await click(button("ConfirmAction"))
		ok = check(sends == 2 and accepted and decision().kind == "play"
			and k.replay_record().commands.back().option == Draft.PREFIX + "1",
			"production table submits the independent fire confirmation")
	await end_table()
	return ok
