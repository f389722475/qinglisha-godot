extends "res://tests/test_pc_tingwei_window.gd"
## Real published receipts -> production scene -> mounted original Spine tracks.
## Seeded military-8 decks only; never invent a damage or cinematic event.

var started: Array[Vector2i] = []
var holes: Array[int] = []


func boot_effects(thunder_attacker: bool, ordinary_link := false) -> bool:
	var heroes := [900,9,3,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 150:
		if ordinary_link and id == 0:
			deck.append(["club", 10, "tiesuo"])
		elif thunder_attacker and id == 4:
			deck.append(["spade", 5, "sha", "thunder"])
		elif id == 1:
			deck.append(["spade", 8, "sha", "thunder"])
		else:
			deck.append(["heart", id % 13 + 1, "sha" if id in [0,1] else "shan"])
	k = K.new()
	return check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1),
		"military-8 original deployment")


func connect_effects() -> void:
	started.clear()
	holes.clear()
	# MatchSession.changed already applies the real newly published view.
	session.presentation_events.connect(func(batch: Array[Dictionary], view: Dictionary) -> void:
		table.show_battle_events(batch, bool(view.fast)))
	table._tempest_fx.effect_started.connect(func(spell: int, who: int) -> void: started.append(Vector2i(spell, who)))
	table._tempest_fx.jimie_opened_holes.connect(func(seats: Array[int]) -> void: holes = seats.duplicate())


func publish() -> void:
	session._publish()
	session._timer.stop()


func wait_for(cue: Vector2i) -> bool:
	var limit := Time.get_ticks_msec() + 3500
	while Time.get_ticks_msec() < limit:
		if started.has(cue): return true
		await process_frame
	return check(false, "production renderer did not mount %s, received %s" % [cue, started])


func commit_link(peer: int, physical_sha: int) -> bool:
	if not play("use", physical_sha, peer): return false
	if not check(decision().get("stage") == "thunder_choose", "real Sha asks to select target"): return false
	var tx: Array[int] = [peer]
	if not check(send(Draft.option_id(tx)).ok and decision().get("stage") == "thunder_pick", "only original recipient may answer"):
		return false
	return check(send(decision().pc_tingwei_choice.ids[0]).ok and k._players[peer].linked, "recipient confirms zero and gets linked")


func outgoing_and_cinematic() -> void:
	if not (boot_effects(false) and reach(0,"play")): return
	await begin_window()
	connect_effects()
	if not commit_link(1,0):
		await end_window()
		return
	publish()
	if await wait_for(Vector2i(1599,1)):
		var seat = table._layout_seats[1]
		check(seat._tingwei_link_art and not seat._chain_clip.visible
			and table._view.players[1].pc_tingwei_link_source == 0, "native chain replaces stock only after the authored mesh mounts")
		await create_timer(0.22).timeout
		await frame("01-tingwei-link-native")
		publish()
		check(started.count(Vector2i(1599,1)) == 1, "same public view does not restart chain")
	if not check(decision().get("kind") == "dodge" and play("pass"), "first true Sha hits linked seat"):
		await end_window()
		return
	publish()
	if await wait_for(Vector2i(1598,1)):
		check(not table._layout_seats[1]._tingwei_link_art and not table._tempest_fx.has_tingwei_chain(1)
			and not table._thunder_sha_nodes.has(1), "linked hit clears its chain and replaces the generic lightning strike")
		await frame("02-yuli-damage")
	if not (reach(0,"play") and play("end") and reach(0,"play") and commit_link(7,1)):
		await end_window()
		return
	if decision().get("kind") == "dodge": play("pass")
	publish()
	if await wait_for(Vector2i(1598,7)):
		check(table._tempest_fx._impacts.any(func(shot) -> bool:
			return shot.seat == 7 and String(shot.rig.name).ends_with("2")), "existing Thunder Sha lands the native 2-HP impact track")
		await frame("07-yuli-two-damage")
	if not (reach(0,"play") and check(Wei._ting(k,0) == Wei.JI_COST,"two real empty replies furnished the eight marks")
		and play("end") and check(decision().get("stage") == "silence_target", "natural end phase offers JiMie")):
		await end_window()
		return
	var strike: Array = decision().options.filter(func(op: Dictionary) -> bool: return op.get("target") == 2)
	if not check(strike.size() == 1 and send(strike[0].id).ok, "commit real JiMie to the third portrait"):
		await end_window()
		return
	publish()
	if await wait_for(Vector2i(1600,0)):
		var fx = table._tempest_fx
		check(fx._eclipse_mask != null and fx._eclipse_mask.holes.is_empty(), "first blocking veil has no holes")
		await frame("03-jimie-whole-table")
		var limit := Time.get_ticks_msec() + 4000
		while holes.is_empty() and Time.get_ticks_msec() < limit:
			await process_frame
		check(holes == [0,2] and fx._eclipse_mask != null and fx._eclipse_mask.holes == [fx._frame(0),fx._frame(2)],
			"Spine callback opens only the genuine caster and victim")
		await frame("04-jimie-two-portrait-openings")
		await create_timer(0.64).timeout
		check(fx._eclipse_mask != null and fx._eclipse_mask.holes.size() == 2, "portrait openings persist across later authored frames")
		await frame("08-jimie-after-transition")
		limit = Time.get_ticks_msec() + 4000
		while (fx._eclipse_mask != null or fx._eclipse_rig != null) and Time.get_ticks_msec() < limit:
			await process_frame
		check(fx._eclipse_mask == null and fx._eclipse_rig == null, "end of native track releases the input veil")
		await frame("05-jimie-cleanup")
	check(Replay.validate_replay(k.replay_record(),true).ok and k.audit_zones().is_empty(), "full natural JiMie log strictly replays")
	await end_window()


func incoming() -> void:
	if not (boot_effects(true) and reach(1,"play") and play("use",4,0) and reach(0,"dodge")): return
	await begin_window()
	connect_effects()
	var hp := int(k._players[0].hp)
	var count: int = k.view_for(0).hand.size()
	if play("pass"):
		publish()
		if await wait_for(Vector2i(1598,0)):
			check(int(k._players[0].hp) == hp and k.view_for(0).hand.size() == count + 1
				and not table._thunder_sha_nodes.has(0) and not table._heal_nodes.has(0),
				"prevented thunder draws, is not heal, and has its own track")
			await create_timer(0.21).timeout
			await frame("06-yuli-prevent")
	check(Replay.validate_replay(k.replay_record(),true).ok and k.audit_zones().is_empty(), "inbound thunder strictly replays")
	await end_window()


func stock_link() -> void:
	if not (boot_effects(false,true) and reach(0,"play")): return
	await begin_window()
	connect_effects()
	if play("use",0,1):
		publish()
		var seat = table._layout_seats[1]
		check(k._players[1].linked and seat._chain_clip.visible and not seat._tingwei_link_art
			and not table._view.players[1].has("pc_tingwei_link_source") and started.is_empty(),
			"same hero using physical Iron Chain still uses ordinary chain art")
		await create_timer(0.42).timeout
		await frame("09-physical-iron-chain-stays-stock")
		check(Replay.validate_replay(k.replay_record(),true).ok and k.audit_zones().is_empty(), "ordinary Iron Chain also strictly replays")
	await end_window()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and out.is_absolute_path() and DisplayServer.get_name() == "Windows",
		"real isolate 1334x750 Windows capture"):
		quit(2)
		return
	Prefs.live().choose_motion("full")
	await outgoing_and_cinematic()
	await incoming()
	await stock_link()
	print("PC_081_TEMPEST_LIVE_PASS" if errors == 0 else "PC_081_TEMPEST_LIVE_FAIL")
	quit(int(errors != 0))
