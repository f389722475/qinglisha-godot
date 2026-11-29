extends "res://tests/test_native_pc_country_ordinary_drag_live.gd"

const Calls := preload("res://appearance/pc_card_calls.gd")
const Practice := preload("res://content/pc_country_practice.gd")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _capture=arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and DirAccess.dir_exists_absolute(_capture), "isolated real Windows local 国战"):
		quit(2)
		return
	create_timer(45).timeout.connect(func():printerr("PC_CLASSIC_COUNTRY_DEAL_USE timeout");quit(1))
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("voice",80)
	Prefs.live().set_audio_enabled("voice",true)
	Prefs.live().choose_audio_level("music",0)
	Prefs.live().choose_response_preselection(false)
	Prefs.live().choose_card_slide(true)
	Prefs.live().choose_hand_pick_voice(false)
	_app=Scene.instantiate() as App
	root.add_child(_app)
	_session=_app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view:Dictionary):_session._timer.stop.call_deferred())
	var cap:=AudioEffectCapture.new()
	cap.buffer_length=3.0
	AudioServer.add_bus()
	var bus:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,"CountryCardReceipt")
	AudioServer.add_bus_effect(bus,cap)
	for lane:AudioStreamPlayer in _app._battle_audio._card_call_players:lane.bus="CountryCardReceipt"
	await _exercise("gz_yiyi",USE_ZONE["gz_yiyi"],true)
	await create_timer(0.28).timeout
	var view:=_session.current_view()
	var expected:=Calls.path("gz_yiyi","",view.players[0])
	var heard:=false
	for lane:AudioStreamPlayer in _app._battle_audio._card_call_players:
		if lane.stream!=null and lane.stream.resource_path.ends_with(expected.get_file()):heard=true
	var amp:=0.0
	for pair in cap.get_buffer(cap.get_frames_available()):amp=maxf(amp,absf(pair.x))
	_check(heard and expected.contains("card_2020_") and amp>0.001,
		"authoritative 以逸待劳 call sent actual card_2020 audio into WASAPI",{"peak_db":linear_to_db(amp) if amp>0 else -200,"asset":expected})
	var ids:Array=[]
	for card:Dictionary in _session._kernel._cards:ids.append(card.native_card_id)
	_check(ids==Practice.PRINT_IDS and ids.size()==108 and int(ids[102])==1048,"real six-seat match created the 108 exact group-15 physical prints")
	_session.stop()
	_app.queue_free()
	await _frames()
	var fails:=_checks.filter(func(row):return not row.ok).size()
	var f:=FileAccess.open(_capture.path_join("country-ordinary-drag.json"),FileAccess.WRITE)
	if f==null:
		quit(1)
		return
	f.store_string(JSON.stringify({"checks":_checks,"failures":fails},"  "))
	f.close()
	print("PC_CLASSIC_COUNTRY_DEAL_USE checks=%d failures=%d"%[_checks.size(),fails])
	quit(int(fails!=0))
