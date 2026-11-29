extends "res://tests/test_native_demo_front.gd"
## Actual lobby-to-opening interaction; no injected deal, candidate ownership or match state.
const Opening := preload("res://rules/landlord_opening.gd")
const OpeningView := preload("res://presentation/original_pc/landlord/opening_view.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows client"):return
	create_timer(60).timeout.connect(func()->void:printerr("PC_LANDLORD_CHRTIP timeout");quit(1))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") \
			or not await signin("local-landlord-candidate-tip",PASS_A):return
	Prefs.live().choose_motion("off")
	if not await tap("Landlord") or not await tap("LandlordOpening"):return
	var page := app.find_child("NativeLandlordOpening",true,false) as OpeningView
	var session := page._session
	var preview := session.view_for(0)
	if not ck(preview.phase==Opening.Phase.PREVIEW and preview.candidates.size()==3
			and page.find_children("OpeningCandidateHP","Control",true,false).size()==3
			and page.find_children("UnrevealedOffer","TextureRect",true,false).size()==2
			and session.view_for(-1).candidates.is_empty(),
			"three real candidate HP bars and two unrevealed positions, only local seat projection"):return
	for i in 3:
		var bar := btn("OpeningHero%d"%i).get_node("OpeningCandidateHP")
		var hero: String = preview.candidates[i]
		var data := OpeningView._source_data(hero)
		if not ck(int(bar.get_meta("base_hp"))==int(data.max_hp) and bar.get_node_or_null("HPFill0")!=null
				and int(bar.get_meta("initial_shield"))==int(data.initial_shield),
				"raw installed CharacterData drives pre-bid health for "+hero):return
	await _draw("01-candidate-health.png")
	var card := btn("OpeningHero1")
	var pointer := card.get_global_transform_with_canvas()*Vector2(110,91)
	await click_here(pointer)
	if not ck(is_instance_valid(page._tip) and page._tip.mouse_filter==Control.MOUSE_FILTER_IGNORE
			and page._tip._body.position==Vector2(48,30)
			and page._tip.size.y-page._tip._body.get_rect().end.y==59
			and page._tip._body.get_parsed_text().contains(": ")
			and page._tip._body.get_parsed_text().contains(OpeningView._source_data(preview.candidates[1]).brief.split("：")[0])
			and not page._tip._body.get_parsed_text().contains("[color=")
			and page._tip.position.distance_squared_to(page._tip._anchor-Vector2(0,page._tip.size.y))<1.0
			and page._tip._anchor.distance_to(page.get_global_transform_with_canvas().affine_inverse()*pointer)<1.0
			and page._hint.text=="候选仅供查看；叫倍定身份后才确认武将。"
			and session.view_for(0).revision==preview.revision and session.handoff().is_empty(),
			"curated native brief mounts at the actual pointer, never mutates selection or header"):return
	await _draw("02-anchored-native-brief.png")
	var first := page._tip
	if not await tap("OpeningHero2") or not ck(is_instance_valid(page._tip) and first!=page._tip and
			page.find_children("OpeningChrTip","Panel",true,false).size()==1,
			"same release dismisses old tip and reaches the next character"):return
	root.size=Vector2i(1024,768)
	await frames(6)
	if not ck(Rect2(page._background.position,page._background.size).encloses(page._tip.get_rect()),
			"visible-stage constraint also holds in 4:3"):return
	await _draw("03-native-brief-4x3.png")
	await _escape()
	if not ck(is_instance_valid(page) and page._tip==null and session.view_for(0).phase==Opening.Phase.PREVIEW,
			"Escape closes only the tip, not the opening"):return
	if not await tap("OpeningHero0"):return
	await click_here(page.get_global_transform_with_canvas()*Vector2(69,706))
	if not ck(page._tip==null and session.view_for(0).revision==preview.revision,"blank release dismisses only the tip"):return
	if not await tap("OpeningHero0") or not await tap("BeginLandlordBidding"):return
	if not ck(page._tip==null and session.view_for(0).phase==Opening.Phase.BIDDING and not btn("ConfirmLandlordHero").visible,
			"preview tip does not swallow the actual begin-bid click"):return
	var cutoff := Time.get_ticks_msec()+3000
	while not is_instance_valid(btn("OpeningBid_3")) or btn("OpeningBid_3").disabled or not btn("OpeningBid_3").is_visible_in_tree():
		if Time.get_ticks_msec()>cutoff:
			ck(false,"bid becomes interactive")
			return
		await process_frame
	if not await tap("OpeningHero1") or not ck(is_instance_valid(page._tip),"bidding keeps original candidate inspection"):return
	if not await tap("OpeningBid_3") or not ck(page._tip==null and session.view_for(0).phase==Opening.Phase.PICK
			and page.find_children("OpeningCandidateHP","Control",true,false).is_empty()
			and btn("ConfirmLandlordHero").disabled,
			"valid bid clears the preview-only chrome and enters separate formal pick"):return
	if not await tap("OpeningHero0") or not ck(page._tip==null and not btn("ConfirmLandlordHero").disabled
			and session.handoff().is_empty(),"formal selection remains an explicit, uncommitted selection"):return
	_write()
	print("PC_LANDLORD_CHRTIP PASS ",proofs.size())
	app.queue_free()
	await frames(10)
	quit()


func _escape() -> void:
	var esc := InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	root.push_input(esc,true)
	await frames()
