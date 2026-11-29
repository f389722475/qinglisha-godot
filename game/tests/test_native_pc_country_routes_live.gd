extends "res://tests/test_native_demo_front.gd"
## Windows local Country modes: production front, dark projection and a single public reveal.
const Country:=preload("res://content/country_catalog.gd")
var target:=Country.QUN

func _run()->void:
	var args:=OS.get_cmdline_user_args()
	for arg:String in args:
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
		if arg=="--old-rule":target=Country.STANDARD
	var seed:=19 if target==Country.STANDARD else 23
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args and "--seed=%d" % seed in args
			and out.is_absolute_path() and DirAccess.dir_exists_absolute(out),"isolated Windows evidence with known seed"):return
	create_timer(55).timeout.connect(func()->void:ck(false,"read-only route evidence timed out"))
	root.size=Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	var scene:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
	app=scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login"):return
	if not await signin("isolated-country-proof","local-fixture-not-an-account-password"):return
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("voice",100)
	if not await tap("Classic") or not await tap("Entry_14") or not await tap("Section_country_local") or not await tap("StartGame"):return
	var host:=app._board as Control
	if not ck(app.state=="match" and host!=null and host._page=="picker" and host._rule_mode==Country.ID,
		"production front -> Classic -> Country -> DemoMatch picker"):return
	var picker:=host._screen as Control
	if not ck(picker.name=="CountryPicker" and picker._ruleset==Country.QUN and picker._candidates.size()==60
		and host._session.current_view().is_empty(),"60 supported candidates are default; no match started"):return
	if not await _tap_candidate(picker,"gz_32030"):return
	if not ck(picker._pick_motion!=null and picker._main.is_empty() and host._session.current_view().is_empty(),
		"real candidate is still in flight, does not write a slot or start a match"):return
	if not await tap("CountryBack"):return
	if not ck(app.state=="classic" and not is_instance_valid(app._board),
			"leaving unconfirmed draft returns to the production Country entry without a match"):return
	if not await tap("StartGame"):return
	host = app._board as Control
	picker = host._screen as Control
	if not ck(picker._ruleset==Country.QUN and picker._main.is_empty() and picker._vice.is_empty()
			and host._session.current_view().is_empty(),
			"reenter from the same local Country entry resets offers and ordered slots"):return
	var button:=btn("CountryRules")
	if not ck(button!=null and not button is OptionButton,"actual toggle is BaseButton, obsolete cast was invalid"):return
	var cycles:=0
	while picker._ruleset!=target and cycles<Country.OPTIONS.size():
		if not await tap("CountryRules"):return
		cycles+=1
	if not ck(picker._ruleset==target and picker._candidates.size()==(60 if target==Country.QUN else 14)
		and picker._start.disabled and picker._replay.disabled,"actual controls select exact local recipe, no default pair/replay"):return
	proofs.append({"recipe":target,"cycles_from_60_pool":cycles,"visible_offers":picker._candidates.size()})
	if not ck(is_equal_approx(picker._preview.position.x + picker._preview.size.x * picker._preview.scale.x * 0.5, picker.size.x * 0.5)
			and picker._preview_faces[0].size==Vector2(69,253) and picker._preview_faces[1].size==Vector2(69,253)
			and picker._preview_slots[0].disabled and picker._preview_slots[1].disabled
			and picker._board_frame.position==Vector2(-13,17) and picker._separator.position==Vector2(75,22)
			and picker._board_frame.texture.resource_path.ends_with("/chara_face_frame_unknow.png")
			and picker._start is TextureButton and picker._start.texture_normal.resource_path.ends_with("/game_btn_ok.png"),
			"native neutral pair panel has two empty 69x253 crop slots and the authentic disabled confirm icon"):return
	if not ck(picker.find_children("*", "Timer",true,false).is_empty() and picker.find_child("*TimeBar*",true,false)==null,
			"local picker does not add an online timer or wait layer"):return
	await _draw("01-unselected.png")
	# A full authored roster normally has a fellow for this offer. Exercise the
	# native no-fellow presentation in isolation without altering production data.
	var lone: BaseButton = picker._candidates.gz_32000
	var had_fellow: bool = picker._has_partner.gz_32000
	picker._has_partner.gz_32000 = false
	picker._refresh_actions()
	await _click_offer(picker,lone,Vector2(0.5,0.5))
	if not ck(picker._status.text=="不能选择该武将，没有其他同国籍武将可选择"
			and picker._main.is_empty() and picker._vice.is_empty()
			and picker._candidate_tip==null and picker._candidate_voice.stream==null,
			"isolated no-fellow UI state gives only the native text"):return
	picker._has_partner.gz_32000 = had_fellow
	picker._refresh_actions()
	var pinned_pos: Vector2 = picker._preview.position
	await _wheel_country(picker)
	if not ck(picker._scroll.scroll_vertical>0 and picker._preview.position==pinned_pos and picker._start.disabled,
			"real wheel scrolls the large pool without moving the pair, waiting or choosing"):return
	if not await _watch_flight(picker,"gz_32030",0,"01a-candidate-to-main.png"):return
	if not ck(picker._main=="gz_32030" and picker._vice.is_empty() and picker._start.disabled
		and picker._candidates.gz_32000.disabled and not picker._candidates.gz_32033.disabled,
		"first pick applies same-camp constraint but never commits an incomplete pair"):return
	var illegal: BaseButton = picker._candidates.gz_32000
	var occupied: BaseButton = picker._candidates.gz_32030
	var legal: BaseButton = picker._candidates.gz_32033
	if not ck(illegal._portraits[0].material is ShaderMaterial
			and illegal._portraits[0].material.get_shader_parameter("disabled_tone")
			and not illegal._stamp.visible and illegal.tooltip_text.contains("同势力")
			and occupied._stamp.visible and occupied._stamp.texture.resource_path.ends_with("/game_mark_selected.png")
			and occupied._portraits[0].material!=null and legal._portraits[0].material==null
			and picker._board_frame.texture.resource_path.ends_with("/chara_face_frame_gz_wu.png")
			and picker._preview_faces[0].visible and not picker._preview_faces[1].visible,
			"same state drives true grayscale, selected-only mark, native Wu frame and one occupied slot"):return
	await _click_offer(picker,illegal,Vector2(0.34,0.39))
	if not ck(picker._main=="gz_32030" and picker._vice.is_empty() and picker._start.disabled
			and picker._status.text.contains("同势力"), "click on a masked candidate cannot select it and gives a concrete reason"):return
	var masked_tip: Control = picker._candidate_tip
	var masked_anchor := picker.get_global_transform_with_canvas().affine_inverse()*(
		illegal.get_global_transform_with_canvas()*(illegal.size*0.5))
	if not ck(masked_tip!=null and masked_tip.name=="CountryCandidateTip"
			and masked_tip.accessibility_name.begins_with("奸雄：")
			and masked_tip.mouse_filter==Control.MOUSE_FILTER_IGNORE and masked_tip._anchor.is_equal_approx(masked_anchor)
			and Rect2(Vector2.ZERO,picker.size).encloses(masked_tip.get_rect())
			and picker._candidate_voice.playing
			and picker._candidate_voice.stream.resource_path.get_file() in ["SKILL_42_15_1.mp3","SKILL_42_15_2.mp3"],
			"masked Cao Cao uses its own CharData brief, configured sound, and the card rather than pointer anchor"):return
	await _draw("01b-one-occupied-masked.png")
	Prefs.live().choose_audio_level("voice",0)
	if not ck(is_instance_valid(masked_tip) and not picker._candidate_voice.playing,
			"voice mute stops active preview but leaves the explanation"):return
	await _click_offer(picker,illegal,Vector2(0.62,0.45))
	if not ck(picker._candidate_tip!=null and not picker._candidate_voice.playing and picker._candidate_voice.stream==null,
			"muted rejected card keeps its brief without starting any clip"):return
	Prefs.live().choose_audio_level("voice",100)
	var silent: BaseButton = picker._candidates.gz_32021
	await _click_offer(picker,silent,Vector2(0.5,0.5))
	if not ck(picker._candidate_tip!=null and picker._candidate_tip.accessibility_name.begins_with("集智：")
			and not picker._candidate_voice.playing and picker._candidate_voice.stream==null,
			"no stock clip is routed for Huang Yueying; never borrow a different voice"):return
	for down: bool in [true,false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.pressed = down
		root.push_input(e,true)
	await frames()
	if not ck(picker._candidate_tip==null and app._board==host,
			"Escape dismisses help without leaving the actual picker"):return
	await _click_offer(picker,illegal,Vector2(0.38,0.54))
	if not ck(picker._candidate_tip!=null,"reclick can reopen the dismissed brief"):return
	if not await _watch_flight(picker,"gz_32033",1,"01c-candidate-to-vice.png"):return
	if not ck(picker._candidate_tip==null and picker._candidate_voice.stream==null and not picker._candidate_voice.playing,
			"the legal deputy click is not blocked by a visible brief and ends rejection feedback"):return
	if not ck(picker._main=="gz_32030" and picker._vice=="gz_32033" and not picker._start.disabled
		and host._session.current_view().is_empty(),"ordered pair enables confirmation but has not started the match"):return
	if not await tap("CountryMainSlot"):return
	if not ck(picker._main.is_empty() and picker._vice=="gz_32033" and picker._start.disabled
			and not occupied._stamp.visible and picker._candidates.gz_32033._stamp.visible and illegal.disabled,
			"clicking the main half returns only that general and keeps the deputy and its constraint"):return
	if not await _choose_country(picker,"gz_32030") or not await tap("CountryDeputySlot"):return
	if not ck(picker._main=="gz_32030" and picker._vice.is_empty() and picker._start.disabled,
			"deputy half returns independently and never promotes an incomplete selection"):return
	if not await _choose_country(picker,"gz_32033"):return
	if not await tap("CountryReverse"):return
	if not ck(picker._main=="gz_32033" and picker._vice=="gz_32030" and picker._swap_motion!=null
			and picker._start.disabled, "swap updates the actual order and temporarily gates confirm while animating"):return
	await create_timer(0.40).timeout
	if not ck(picker._swap_motion==null and not picker._start.disabled
			and picker._preview_faces[0].position==picker.HALF_ORIGINS[0],
			"native-duration swap settles both cropped portraits and re-enables confirm"):return
	Prefs.live().choose_motion("off")
	if not await tap("CountryReverse"):return
	if not ck(picker._main=="gz_32030" and picker._vice=="gz_32033" and picker._swap_motion==null and not picker._start.disabled,
			"motion off applies swap immediately without changing selection semantics"):return
	Prefs.live().choose_motion("full")
	if not await tap("CountryClearPair"):return
	if not ck(picker._main.is_empty() and picker._vice.is_empty() and picker._start.disabled
		and not picker._candidates.gz_32000.disabled,"clear returns to empty pair and releases previous greyed choices"):return
	if not await _check_flight_interruptions(picker):return
	if not await _choose_country(picker,"gz_32030") or not await _choose_country(picker,"gz_32035"):return
	if not ck(picker._life.get_child_count()==4 and picker._life.has_node("HalfFish")
			and picker._life.get_node("HalfFish").texture.resource_path.ends_with("/game_gz_blood_green_half.png")
			and picker._camp_badge.texture.resource_path.ends_with("/cntryGz_wu.png"),
			"local 7 half points render three actual fish plus the restored half-fish and Wu emblem"):return
	if not await _choose_country(picker,"gz_32033"):return
	var full_tip: Control = picker._candidate_tip
	var unselected: BaseButton = picker._candidates.gz_32033
	if not ck(picker._main=="gz_32030" and picker._vice=="gz_32035" and picker._status.text.contains("退回")
			and not picker._start.disabled and not unselected.button_pressed and not unselected._stamp.visible
			and full_tip!=null and full_tip.accessibility_name.begins_with("苦肉：")
			and picker._candidate_voice.playing
			and picker._candidate_voice.stream.resource_path.get_file() in ["SKILL_710_307_1.mp3","SKILL_710_307_2.mp3"],
			"third eligible offer inspects the actual Huang Gai, clears its false toggle and never changes the confirmed pair"):return
	await _draw("02b-full-pair-inspection.png")
	if not await tap("CountryDeputySlot") or not ck(picker._candidate_tip==null and picker._candidate_voice.stream==null,
			"returning a slot removes the transient tip and stops its sound"):return
	if not await _choose_country(picker,"gz_32033"):return
	root.size=Vector2i(1720,720)
	await frames(7)
	if not ck(_geometry(picker), "ultrawide offers, pair and confirm fit on the true production window"):return
	await _draw("02a-ordered-pair-wide.png")
	root.size=Vector2i(1024,768)
	await frames(7)
	if not ck(_geometry(picker), "4:3 offers, pair and confirm fit without clipping or committing"):return
	await _draw("02-ordered-pair-4x3.png")
	if not await tap("CountryStart"):return
	await frames(7)
	var session:=host._session as Node
	session._timer.stop()
	session.changed.connect(func(_next:Dictionary)->void:session._timer.stop.call_deferred())
	var view:Dictionary=session.current_view()
	if not ck(host._page=="arena" and host._table!=null and view.get("mode_id")==Country.ID and view.get("seed")==seed
		and view.get("country_ruleset")==target and view.players.size()==6
		and view.players[0].gz_main=="gz_32030" and view.players[0].gz_vice=="gz_32033",
		"real six-seat match consumes actual ruleset and the selected main/deputy"):return
	if not ck(view.players.slice(1).all(func(p:Dictionary)->bool:return p.gz_main.is_empty() and p.gz_vice.is_empty() and p.role.is_empty())
		and session._kernel.view_for(1).players[0].gz_main.is_empty()
		and session._kernel.view_for(1).players[0].gz_vice.is_empty(),
		"public projection never grants remote main/deputy or camp at opening; own seats remain separate"):return
	var board:=host._table as Control
	await _draw("03-real-match-dark-4x3.png")
	var neutral:=_neutral_seats(board)
	if not ck(neutral,"other players show two actual neutral card backs with no names, marks, or camp"):return
	if target==Country.QUN:
		if not ck(session.current_view().decision.get("kind")=="gz_reveal",
				"the full recipe supplies a genuine optional starting reveal"):return
		if not await tap("Action_gz_main"):return
	else:
		# The old practice recipe reaches the play phase with both places
		# still dark; only its existing accepted reveal route is used here.
		for step in 18:
			var current:Dictionary=session.current_view()
			if current.decision.get("kind")=="play":
				break
			if not current.decision.is_empty():
				if not await tap("Action_pass"):return
			else:
				session._tick()
				await frames(2)
		if not ck(session.current_view().decision.get("kind")=="play","old recipe arrives at the local play phase"):return
		if not await tap("CountrySkill0"):return
		var pick:Dictionary=session.current_view()
		if not ck(pick.decision.get("kind")=="pcgz_zhiheng_cards" and pick.players[0].gz_revealed==0,
				"choosing a material does not reveal before submitting"):return
		if not await tap("Hand_%d" % int(pick.hand[0].id)) or not await tap("ConfirmAction"):return
		if not await tap("Action_pcgz_balance_commit"):return
	var revealed:Dictionary=session.current_view()
	var other:Dictionary=session._kernel.view_for(1)
	var own:Control=board._layout_seats[0]
	if not ck(revealed.players[0].gz_revealed==1 and other.players[0].gz_main=="gz_32030"
		and other.players[0].gz_vice.is_empty() and not other.players[0].role.is_empty(),
		"single accepted main reveal: observer gets main and public camp but never the deputy"):return
	if not ck(own.country_faces.visible and own.country_faces._mask==1
		and own.country_faces._names[0].visible and own.country_faces._faces[0].texture!=null
		and own.country_faces._heroes[1]=="gz_32033"
		and (own.country_faces._faces[1].material as ShaderMaterial).get_shader_parameter(&"defeated")
		and own._badge.texture.resource_path.contains("/cntryGz_"),
		"actual table paints exposed main/camp and still treats the private owned deputy as dark"):return
	await _draw("04-real-match-main-only-4x3.png")
	session.stop()
	app.queue_free()
	await frames(15)
	proofs.append({"complete":true,"recipe":target,"revision":revealed.get("revision")})
	_write()
	print("COUNTRY_ROUTE_PASS ",target," ",proofs.size())
	quit(0)

func _geometry(picker:Control)->bool:
	var frame: Control = picker._preview
	var center := frame.position.x + frame.size.x * frame.scale.x * 0.5
	var only_ui := Rect2(Vector2.ZERO,picker.size)
	var pair_box := Rect2(frame.position,frame.size*frame.scale)
	var confirm: Control = picker._start
	return (is_equal_approx(center,picker.size.x*0.5) and only_ui.encloses(pair_box)
		and only_ui.encloses(picker._scroll.get_rect()) and only_ui.encloses(confirm.get_rect())
		and not pair_box.intersects(picker._scroll.get_rect()) and not picker._start.disabled)


func _wheel_country(picker: Control) -> void:
	var into: Control = picker._scroll
	var pos := into.get_global_transform_with_canvas() * (into.size * 0.5)
	for i in 3:
		for down: bool in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_WHEEL_DOWN
			event.position = pos
			event.global_position = pos
			event.pressed = down
			root.push_input(event,true)
	await frames(5)


func _click_offer(picker: Control, card: BaseButton, relative: Vector2) -> void:
	picker._scroll.ensure_control_visible(card)
	await frames(4)
	await click_here(card.get_global_transform_with_canvas()*(card.size*relative))


func _tap_candidate(picker:Control,key:String)->bool:
	var name:="CountryGeneral_"+key
	var hit:=btn(name)
	if not ck(hit!=null,"available production candidate "+key):return false
	picker._scroll.ensure_control_visible(hit)
	await frames(4)
	return await tap(name)


func _choose_country(picker:Control,key:String)->bool:
	return await _tap_candidate(picker,key) and await _wait_for_landing(picker)


func _wait_for_landing(picker: Control) -> bool:
	var deadline := Time.get_ticks_msec() + 1600
	while picker._pick_motion != null and Time.get_ticks_msec() < deadline:
		await process_frame
	return ck(picker._pick_motion == null,"candidate movement finishes before testing committed slots")


func _watch_flight(picker: Control, key: String, slot: int, capture: String) -> bool:
	var start_pair: Array[String] = [picker._main,picker._vice]
	if not await _tap_candidate(picker,key):return false
	var card: Control = picker._flying_card
	var backing: BaseButton = btn("CountryGeneral_"+key)
	var from_canvas := picker.get_global_transform_with_canvas().affine_inverse()
	var source_center := from_canvas * (backing.get_global_transform_with_canvas() * (backing.size*0.5))
	proofs.append({"hero":key,"origin":str(picker._pick_origin),"source_center":str(source_center),"back_size":str(backing.size),"foreground_size":str(card.size) if card else "none","mark":backing._stamp.visible,"motion":picker._pick_motion!=null,"t":picker._pick_progress,"mode":str(card.mouse_filter) if card else "none","gray":backing._portraits[0].material!=null,"fg_gray":card._portraits[0].material!=null if card else false})
	if not ck(picker._pick_motion!=null and picker._pending_hero==key and card!=null
		and card.size.is_equal_approx(backing.size) and card.mouse_filter==Control.MOUSE_FILTER_IGNORE
		and picker._pick_origin.is_equal_approx(source_center)
		and backing._stamp.visible and backing._portraits[0].material!=null and card._portraits[0].material==null,
		"candidate keeps its gray selected backing; foreground leaves its real screen slot"):return false
	var preexisting: int = picker._life.get_child_count()
	var attempted := false
	var observed := false
	var last := 0.0
	while picker._pick_motion!=null:
		var t: float = picker._pick_progress
		var valid: bool = (t>=last and picker._main==start_pair[0] and picker._vice==start_pair[1]
			and not picker._preview_faces[slot].visible and picker._life.get_child_count()==preexisting
			and picker._start.disabled and picker._reverse.disabled and picker._clear_pair_button.disabled
			and picker._candidates.values().all(func(offer: BaseButton) -> bool: return offer.disabled)
			and app._board._session.current_view().is_empty())
		if not valid:
			return ck(false,"pending motion gates selection controls, slot, life and match until landing")
		last=t
		if not attempted and t>0.08 and t<0.45:
			attempted=true
			var confirm: BaseButton = picker._start
			await click_here(confirm.get_global_transform_with_canvas()*(confirm.size*0.5))
		if not observed and t>0.28 and t<0.8:
			observed = true
			var landing: Control = picker._preview_faces[slot]
			var end := from_canvas * (landing.get_global_transform_with_canvas() * (landing.size*0.5))
			var center := card.position + card.size * 0.5
			if not ck(center.distance_to(source_center.lerp(end,t))<2.0 and center.distance_to(end)>10,
				"live foreground follows the linear MoveTo track at a nonterminal point"):return false
			await _draw(capture)
		await process_frame
	await frames(1)
	return ck(attempted and observed and last>0.7 and picker._pending_hero.is_empty()
		and picker._flying_card==null and not is_instance_valid(card)
		and (picker._main if slot==0 else picker._vice)==key and picker._preview_faces[slot].visible
		and picker._start.disabled==(slot==0) and app._board._session.current_view().is_empty(),
		"frame-observed 0.6s flight lands in the intended slot, unlocks a legal pair only")


func _check_flight_interruptions(picker: Control) -> bool:
	if not await _tap_candidate(picker,"gz_32030"):return false
	if not ck(picker._pick_motion!=null,"selection is in motion before changing rules"):return false
	if not await tap("CountryRules"):return false
	var cycles:=0
	while picker._ruleset!=target and cycles<Country.OPTIONS.size():
		if not await tap("CountryRules"):return false
		cycles+=1
	if not ck(picker._ruleset==target and picker._pick_motion==null and picker._main.is_empty()
		and picker._vice.is_empty() and picker._pending_hero.is_empty() and picker._flying_card==null,
		"switching rules discards a stale selection flight without writing into its new roster"):return false
	if not await _tap_candidate(picker,"gz_32046"):return false
	if not ck(picker._pick_motion!=null,"switch preference while a valid selection is moving"):return false
	Prefs.live().choose_motion("reduced")
	if not ck(picker._pick_motion==null and picker._main=="gz_32046" and picker._vice.is_empty()
		and picker._flying_card==null,"reducing motion immediately settles that accepted foreground once"):return false
	Prefs.live().choose_motion("off")
	if not await _tap_candidate(picker,"gz_32047"):return false
	if not ck(picker._pick_motion==null and picker._vice=="gz_32047" and picker._has_bond()
		and (picker._bond_fx==null or not picker._bond_fx.visible) and not picker._start.disabled,
		"motion off keeps ordered choice and bond semantics but does not spawn visual tracks"):return false
	if not await tap("CountryDeputySlot"):return false
	Prefs.live().choose_motion("full")
	if not await _tap_candidate(picker,"gz_32047"):return false
	if not ck(picker._pick_motion!=null and picker._vice.is_empty() and not picker._has_bond()
		and (picker._bond_fx==null or not picker._bond_fx.visible),
		"bond clip does not start early on the would-be deputy"):return false
	if not await _wait_for_landing(picker):return false
	if not ck(picker._has_bond() and picker._vice=="gz_32047" and picker._bond_fx!=null and picker._bond_fx.visible,
		"authored bond clip starts after the matching deputy actually lands"):return false
	return await tap("CountryClearPair")



func _neutral_seats(board:Control)->bool:
	for seat:int in range(1,6):
		var panel:Control=board._layout_seats[seat]
		var faces:Node2D=panel.country_faces
		if faces!=null:
			proofs.append({"seat":seat,"layer_visible":faces.visible,"mask":faces._mask,"redacted":faces._heroes==["",""],
				"marker_visible":panel.divine_marks.visible, "camp_art":panel._badge.texture.resource_path if panel._badge.texture!=null else "",
				"head_sizes":faces._faces.map(func(f:Sprite2D)->Vector2:return f.texture.get_size() if f.texture!=null else Vector2.ZERO),
				"label_visible":faces._names.map(func(n:Label)->bool:return n.visible),
				"neutral_labels":faces._names.all(func(n:Label)->bool:return n.text == "\n".join(Country.name_for("").split("",false)))})
		if faces==null or not faces.visible or faces._mask!=0 or faces._heroes!=["",""] or panel.divine_marks.visible:
			return false
		if panel._badge.texture==null or not panel._badge.texture.resource_path.ends_with("/player_gz_cntry.png"):
			return false
		for slot:int in 2:
			if faces._faces[slot].texture==null or not faces._faces[slot].texture.atlas.resource_path.ends_with("/portrait_default.png"):
				return false
			if faces._names[slot].visible or faces._names[slot].text!="\n".join(Country.name_for("").split("",false)):
				return false
	return true