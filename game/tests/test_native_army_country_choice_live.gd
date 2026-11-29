extends "res://tests/test_native_demo_front.gd"
## Real Windows picker / input / pre-deal choice, and actual strict replay reconstruction.
const Draft := preload("res://rules/army_lord_first.gd")
const K := preload("res://rules/match_kernel.gd")
const REV := K.HeroBatch.REVISION_B5_V1
const HERO := "pc_hero_440"


func _run() -> void:
	create_timer(64).timeout.connect(func() -> void: ck(false,"Army country timed out"))
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--seed=19" in args and "--isolated-prefs" in args
		and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"isolated Windows match with stable seed"):return
	root.size = Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("army-country-037",PASS_A):return
	Prefs.live().choose_motion("off")
	if not await tap("Classic") or not await tap("Section_army8") or not await tap("StartGame") or not await wait_for_army_picker():return
	if not await _draft_god():return
	if not ck(btn("ConfirmCountry").disabled and not app._board._screen._glow.visible
		and app._board._session.current_view().is_empty(),"entry has no selected faction and no dealt match"):return
	await _draw("01-before-faction.png")
	for id in ["Faction_wei","Faction_shu","Faction_wu","Faction_qun"]:
		var b := btn(id) as TextureButton
		if not ck(b!=null and b.is_visible_in_tree() and b.texture_normal!=null and b.size==Vector2(157,162),
			"native icon/control allocated "+id):return
	if not await tap("Faction_wu"):return
	var choice: Control = app._board._screen
	if not ck(choice._selection=="吴" and choice._glow.visible
		and not btn("ConfirmCountry").disabled and app._board._session.current_view().is_empty(),
		"click only highlights 吴; explicit confirm remains mandatory"):return
	var old_glow: Vector2 = choice._glow.position
	if not await tap("Faction_shu"):return
	if not ck(choice._selection=="蜀" and is_equal_approx(old_glow.x-choice._glow.position.x,180.0)
		and app._board._session._kernel==null, "changing faction moves one selection glow; no hidden kernel"):return
	var tip: Control = choice.find_child("CountryChoiceTip",true,false)
	if not ck(is_equal_approx(tip.get_global_rect().get_center().x,choice.get_global_rect().get_center().x),"original choice tip is centered in the safe width"):return
	await _draw("02-highlight-shu.png")
	root.size = Vector2i(1024,768)
	await frames(8)
	if not ck(choice._glow.get_global_rect().get_center().is_equal_approx(btn("Faction_shu").get_global_rect().get_center()),
		"changing canvas width keeps the previous selection under its icon"):return
	root.size = Vector2i(1334,750)
	await frames(8)
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	root.push_input(cancel,true)
	await frames()
	if not ck(app._board._page=="picker" and app._board._session._kernel==null,"Escape abandons pending choice without starting a game"):return
	if not await _draft_god():return
	if not ck(btn("ConfirmCountry").disabled,"fresh draft does not reuse abandoned 蜀"):return
	root.size = Vector2i(1024,768)
	await frames(8)
	if not await tap("Faction_wu"):return
	await _draw("03-wu-in-4x3-window.png")
	if not await tap("ConfirmCountry") or not await wait_for_army_arena():return
	var s = app._board._session
	s._timer.stop()
	var view: Dictionary = s.current_view()
	if not ck(app._board._page=="arena" and view.players[0].hero==HERO
		and view.players[0].profile.faction=="吴" and s._kernel._effective_faction(0)=="吴"
		and s._kernel.view_for(1).players[0].profile.faction=="吴"
		and view.players[5].hero=="pc_hero_1" and view.players[0].hand_count>=4,
		"confirmed selection drives first dealing, actual rules, and another seat's public profile"):return
	var plate: Sprite2D = app._board._table.get_node("Seat_0/PanelArt/FrameOrigin/FactionFrame")
	if not ck(plate.texture!=null and plate.texture.resource_path.ends_with("chara_face_frame_wu.png"),
		"local seat paints the actual 吴 clan frame, not just a dialog icon"):return
	await _draw("04-wu-in-real-match.png")
	var record: Dictionary = s._kernel.replay_record()
	var sim: K = Replay.start_record(record,false)
	if not ck(record.setup=={"pregame":Draft.SCHEME,"god_faction":"吴"} and sim!=null
		and sim.fingerprint()==s._kernel.fingerprint() and Replay.validate_replay(record,false).ok,
		"ordinary replay admission deterministically reproduces chosen faction and fingerprint"):return
	if not _strict_boundaries(record):return
	var commands := 0
	while s._kernel.waiting_seat()>=0 and s.current_view().winner.is_empty() and commands<3000:
		var who: int = s._kernel.waiting_seat()
		var by_seat: Dictionary = s._kernel.view_for(who)
		var op: Dictionary = KernelAI.pick(by_seat)
		if not ck_step(not op.is_empty() and s._kernel.submit(who,by_seat.decision.request_id,by_seat.decision.revision,op.id).ok):return
		commands+=1
	var terminal: Dictionary = s._kernel.replay_record()
	var validated := Replay.validate_replay(terminal,false)
	if not ck(commands>8 and validated.ok and not validated.winner.is_empty(),"complete selected-faction match replays under deterministic rules"):return
	proofs.append({"commands":commands,"selection":record.setup.god_faction,"fingerprint":record.hash,"win":validated.winner})
	s._publish()
	await frames(4)
	if not await tap("FinishedLeave") or not await wait_for("lobby"):return
	if not await tap("HallPlus") or not await tap("LocalReplays") or not await tap("SavedReplay_0") or not await wait_for("match"):return
	s = app._board._session
	if not ck(app._board._page=="arena" and s.current_view().players[0].profile.faction=="吴"
		and app.find_child("ArmyCountryChoice",true,false)==null,"profile opens archival replay without asking a second faction"):return
	await _draw("05-profile-record-keeps-wu.png")
	if not await _ordinary_never_prompts():return
	_write()
	print("PC_ARMY_COUNTRY_CHOICE_PASS ",proofs.size()," commands=",commands)
	app.queue_free()
	await frames(20)
	quit()


func _draft_god() -> bool:
	if not await tap("FreeChoose"):return false
	await fill("GeneralSearch","440")
	return await tap("Hero_"+HERO) and await tap("ConfirmGeneral") and ck(app._board._page=="army_country",
		"a real eligible 神陆逊 draft routes into UISelectCountry")


func _strict_boundaries(record: Dictionary) -> bool:
	for invalid in ["神", "晋", "", 3, []]:
		var wrong := record.duplicate(true)
		wrong.setup.god_faction = invalid
		if not ck(Replay.start_record(wrong,false)==null and Replay.start_record(wrong,true)==null,
			"illegal faction is refused by strict and fixture loaders: "+str(invalid)):return false
	var wrong := record.duplicate(true)
	wrong.setup.erase("pregame")
	if not ck(Replay.start_record(wrong,false)==null and Replay.start_record(wrong,true)==null,"no faction analogue outside actual Army8 pregame"):return false
	wrong = record.duplicate(true)
	wrong.setup.deck = []
	if not ck(Replay.start_record(wrong,false)==null and Replay.start_record(wrong,true)==null
		and not K.new().start_military_hero_batch(19,"pc_hero_2",Army.EIGHT,record.setup,REV)
		and not K.new().start_military_hero_batch(19,HERO,Army.FIVE,record.setup,REV),
		"no forged fixture, mortal god faction or military-five god faction"):return false
	var changed := record.duplicate(true)
	changed.setup.god_faction = "魏"
	if not ck(not Replay.validate_replay(changed,false).ok,"changing a valid faction alone fails the existing integrity hash"):return false
	for setup: Dictionary in [{},{"pregame":Draft.SCHEME}]:
		var old := K.new()
		if not ck(old.start_military_hero_batch(19,HERO,Army.EIGHT,setup,REV),"older unselected god setup still loads"):return false
		var before := old.replay_record()
		if not ck(before.setup==setup and old.view_for(0).players[0].profile.faction=="神"
			and Replay.validate_replay(before,false).ok,"legacy replay retains its exact setup, legacy faction and deterministic validation"):return false
		proofs.append({"legacy_scheme":setup,"legacy_hash":before.hash})
	return true


func _ordinary_never_prompts() -> bool:
	# One public replay already opened above; leave through the shell first.
	app._board._confirm_leave()
	var confirmation := btn("Accept")
	if confirmation!=null and confirmation.is_visible_in_tree() and not await tap("Accept"):return false
	if not await wait_for("lobby"):return false
	if not await tap("Classic") or not await tap("Section_army8") or not await tap("StartGame") or not await wait_for_army_picker():return false
	return await tap("FreeChoose") and await tap("Hero_pc_hero_2") and await tap("ConfirmGeneral") and await wait_for_army_arena() and ck(app._board._page=="arena",
		"ordinary general does not enter the god faction sheet")
