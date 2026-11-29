extends "res://tests/test_native_demo_front.gd"
## Windows actual FrontShell entry, pointer, rendered taps and existing kernels.
const ClassicView := preload("res://presentation/original_pc/front/classic_mode_view.gd")
const CountryData := preload("res://content/country_catalog.gd")
var detail: ClassicView

func _run() -> void:
	create_timer(40).timeout.connect(func() -> void: ck(false,"classic route timed out"))
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"Windows isolated new capture folder"):return
	root.size=Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	var sc:=load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app=sc.instantiate();root.add_child(app)
	if not await wait_for("welcome",12):return
	if not await tap("EnterGame") or not await wait_for("login") or not await signin("classic-mode-route-test",PASS_A):return
	Prefs.live().choose_audio_level("effects",80)
	if not await _enter_detail():return
	await wait_classic_start_entrance()
	if not ck(detail.active_entry==2 and detail.selected_key=="army8" and detail._idle.is_playing()
		and detail._animated_start.scene_file_path.ends_with("/classic/start_idle.tscn"),"identity (2) defaults to local Army8 and original CSB idle"):return
	var a:=detail._idle.current_animation_position
	await create_timer(0.17).timeout
	if not ck(detail._idle.current_animation_position>a and not btn("StartGame").disabled,"native idle actually advances in the rendered window"):return
	await _draw("01-identity.png")
	var center:=btn("StartGame").get_global_rect().get_center()
	await mouse(center,true)
	if not ck(detail._press_start.visible and app.state=="classic" and not is_instance_valid(app._board),"start press renders mask without starting"):return
	await _draw("02-start-press.png")
	await mouse(Vector2(25,50),false)
	if not ck(not detail._press_start.visible and app.state=="classic" and not is_instance_valid(app._board),"start release outside cancels"):return
	if not await tap("Section_standard5"):return
	if not ck(detail.selected_key=="standard5" and btn("StartGame").disabled
		and app._front_audio.effects.stream.resource_path.ends_with("/classic/Label.mp3"),"unimplemented section shows details and original label cue without routing"):return
	await click_here(btn("StartGame").get_global_rect().get_center())
	if not ck(app.state=="classic" and not is_instance_valid(app._board),"unavailable start is genuinely inert"):return
	if not await tap("ModeHelp") or not ck(detail._book.visible and detail._book._description.get_parsed_text().contains("5人标准身份模式"),"native help shows the selected section's original desc"):return
	var escape := InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	root.push_input(escape,true)
	if not ck(not detail._book.visible and app.state=="classic","rules only close to the original classic view"):return
	if not await tap("Entry_14"):return
	await wait_classic_start_entrance()
	if not ck(detail.active_entry==14 and detail.selected_key=="country_local" and not btn("StartGame").disabled,"country local entry separate from retail lines"):return
	if not await tap("Section_country_standard"):return
	if not ck(detail.selected_key=="country_standard" and btn("StartGame").disabled,"retail country standard doesn't alias a local practice"):return
	await _draw("03-country-standard-inactive.png")
	await create_timer(0.52).timeout
	if not await tap("Entry_5"):return
	if not ck(detail.active_entry==5 and btn("CreateRoom").disabled and btn("FindRoom").disabled
		and btn("CreateRoom").is_visible_in_tree() and btn("StartGame").disabled,"free room affordances visible but not fake connected"):return
	await _draw("04-free.png")
	await create_timer(0.52).timeout
	if not await tap("Entry_6") or not await tap("Section_country_high"):return
	if not ck(detail.active_entry==6 and detail.selected_key=="country_high" and btn("StartGame").disabled,
		"supreme selection doesn't route to unrelated local gameplay"):return
	root.size=Vector2i(1600,720);await frames(6)
	if not ck(detail._outer.size.x>1334 and detail._tabs[6].texture.resource_path.ends_with("mode_entry_bg_on1.png"),
		"wide canvas covers the viewport, native highness selected skin"):return
	await _draw("05-highness-wide.png")
	if not await tap("ModeBack") or not await wait_for("lobby") or not await _enter_detail():return
	if not ck(detail.active_entry==6 and detail.selected_key=="country_high","Back then lobby re-entry remembers last tab and subsection"):return
	if not await tap("Entry_14") or not ck(detail.selected_key=="country_standard","per-tab subsection remembered"):return
	if not await tap("Section_country_local") or not await tap("StartGame"):return
	if not ck(is_instance_valid(app._board) and app._board._rule_mode==CountryData.ID and app._board._page=="picker",
		"native local-country click reaches real independent picker"):return
	if not await tap("CountryBack") or not await wait_for("classic"):return
	detail=app._classic_view
	if not ck(detail.active_entry==14 and detail.selected_key=="country_local" and not is_instance_valid(app._board),
		"picker Back returns to its original tab and removes the prior board"):return
	if not await tap("StartGame"):return
	var country_picker: Control=app._board._screen
	for id in ["gz_32045","gz_32048"]:
		var target:=btn("CountryGeneral_"+id)
		if not ck(target!=null,"existing legal country candidate "+id):return
		var parent:=target.get_parent()
		while parent!=null:
			if parent is ScrollContainer:parent.ensure_control_visible(target);break
			parent=parent.get_parent()
		await frames(4)
		if not await tap(String(target.name)):return
		var flight: Tween=country_picker._pick_motion
		if flight and flight.is_running(): await flight.finished
	if not await tap("CountryStart"):return
	var country: Dictionary=app._board._session.current_view()
	if not ck(app.state=="match" and country.mode_id==CountryData.ID and country.players.size()==6
		and country.players[0].gz_vice=="gz_32048","classic country path reaches the existing six-seat local match rules"):return
	await _draw("06-local-country-board.png")
	if not await _leave_table() or not await wait_for("lobby") or not await _enter_detail():return
	if not await tap("Entry_2") or not ck(detail.selected_key=="standard5","identity keeps prior unavailable selection"):return
	if not await tap("Section_army8") or not await tap("StartGame") or not await wait_for_army_picker():return
	var picker: Control=app._board.find_child("MilitaryPicker",true,false) as Control
	if not ck(app._board._rule_mode==Army.EIGHT and picker!=null,"local Army8 goes to the real military draft"):return
	var hero := picker.find_child("Hero_*",true,false) as Control
	if not ck(hero!=null,"real picker has actionable card") or not await tap(String(hero.name)) or not await tap("ConfirmGeneral") or not await wait_for_army_arena():return
	var army_view: Dictionary=app._board._session.current_view()
	if not ck(app.state=="match" and army_view.mode_id==Army.EIGHT and army_view.players.size()==8,
		"same native route reaches the existing eight-seat Army match"):return
	await _draw("07-local-army8-board.png")
	if not await _leave_table() or not await wait_for("lobby"):return
	_write();print("ORIGINAL_PC_CLASSIC_ROUTE PASS ",proofs.size());quit()

func _enter_detail()->bool:
	if not await tap("Classic") or not await wait_for("classic"): return false
	detail=app._classic_view
	return ck(is_instance_valid(detail) and not is_instance_valid(app._overlay) and not app._hall_back.visible,
		"classic is a real page with its own background, not a lobby modal")
