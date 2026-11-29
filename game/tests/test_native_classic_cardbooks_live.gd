extends "res://tests/test_native_classic_info_live.gd"
const Deck := preload("res://presentation/original_pc/front/classic_card_book.gd")

# Expected physical membership counts from PC CardsExtype.cardSizeerData,
# after hidden==1 and recorder filters, independently matched to Unity.
const CASES := [
	[Mode.COUNTRY,"country_standard","国战标准卡组",[54,34,20],1061,"暗置的武将牌"],
	[Mode.COUNTRY,"country_advanced","国战卡组",[82,49,25],1061,"暗置的武将牌"],
	[Mode.FREE,"country_free","不臣篇卡组",[82,53,25],1061,"暗置的武将牌"],
	[Mode.HIGHNESS,"country_high","不臣篇卡组",[82,53,25],1061,"暗置的武将牌"],
	[Mode.HIGHNESS,"duel_high","1V1卡组",[61,30,13],2012,"对手"],
	[Mode.HIGHNESS,"command","元狩卡组",[86,52,17],4069,"敌方角色"],
]

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and DirAccess.dir_exists_absolute(out),"isolated real Windows window"):return
	create_timer(55).timeout.connect(func():ck(false,"CardBook timeout"))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("classic-card-book",PASS_A):return
	Prefs.live().choose_audio_level("effects",75)
	Prefs.live().set_audio_enabled("effects",true)
	AudioServer.add_bus()
	var bus:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,"DeckReceipt")
	var captured := AudioEffectCapture.new()
	captured.buffer_length = 1.0
	AudioServer.add_bus_effect(bus,captured)
	app._front_audio.effects.bus="DeckReceipt"
	if not await tap("Classic"):return
	await create_timer(0.6).timeout
	var page := app._classic_view as Mode
	var book := page._book
	var active := Mode.IDENTITY
	for idx in CASES.size():
		var row: Array = CASES[idx]
		if active!=row[0]:
			if not await tap("Entry_%d" % int(row[0])): return
			active=row[0]
			await create_timer(0.6).timeout
		if not await tap("Section_"+String(row[1])): return
		if row[1] in ["duel_high", "command"]:
			await wait_classic_start_entrance()
		if not ck(btn("StartGame").disabled==(row[1] not in ["duel_high", "command"]),"exact start boundary after native entrance: "+row[1]): return
		if not await tap("ModeHelp"): return
		if not ck(book.visible and book._tab_texts[1].text==row[2],"installed section label: "+row[1]): return
		if not await tap("ClassicBookCardTab"):return
		var panel := book._multi as Deck
		if not ck(is_instance_valid(panel) and panel._cat==0 and panel._scroll.scroll_vertical==0 and
			_count(panel)==row[3][0] and panel._tab_glyph[0].texture.resource_path.ends_with("basic_on.png"),
			"basic uses original art, exact stock and reset after opening: "+row[1]):return
		var cat := panel._buttons[1]
		# Remove the previous cue to establish that press/drag/tip are silent.
		app._front_audio.effects.stop()
		app._front_audio.effects.stream=null
		await mouse(_at(cat),true)
		if not ck(panel._cat==0 and app._front_audio.effects.stream==null,"category activates and plays only on release"):return
		await mouse(_at(cat)+Vector2(0,-65),false)
		if not ck(panel._cat==0 and app._front_audio.effects.stream==null,"release outside cancels category and cue"):return
		if idx==0: captured.clear_buffer()
		await click_here(_at(cat))
		if not ck(panel._cat==1 and _count(panel)==row[3][1] and
			panel._tab_glyph[1].texture.resource_path.ends_with("magic_on.png") and
			panel._tab_glyph[0].texture.resource_path.ends_with("basic_off.png"),
			"trick category shows its own authentic glyphs and counts: "+row[1]):return
		var cue: AudioStream=app._front_audio.effects.stream
		if not ck(cue!=null and cue.resource_path.ends_with("/Label.mp3"),"valid category release dispatches native Label"):return
		if idx==0:
			await create_timer(0.2).timeout
			var pcm := captured.get_buffer(captured.get_frames_available())
			var amplitude := 0.0
			for sample in pcm:
				amplitude = maxf(amplitude,absf(sample.x))
			var peak := linear_to_db(amplitude) if amplitude>0 else -200.0
			proofs.append({"category_cue_peak_db":peak})
			if not ck(peak>-75,"native Label reaches the isolated WASAPI bus"):return
			await _draw("01-country-standard-trick.png")
		var card: TextureRect
		for face in panel._cards:
			if int(face.get_meta("card_ids")[0])==row[4]:
				card=face
				break
		if not ck(is_instance_valid(card) and card.texture is AtlasTexture,"source-specific card and face atlas: "+row[1]):return
		# Bring its original cell into the clipped viewport without unmounting it.
		panel._scroll.scroll_vertical=maxi(0,roundi(card.position.y)-90)
		await frames(4)
		var point := _at(card)
		app._front_audio.effects.stop()
		app._front_audio.effects.stream=null
		await mouse(point,true)
		if not ck(not panel.has_tip() and app._front_audio.effects.stream==null,"card-down adds no speculative cue or effect"):return
		await mouse(point,false)
		var desc: RichTextLabel = panel._tip.get_node("SourceCardBookDescription") if panel.has_tip() else null
		if not ck(panel.has_tip() and panel._tip.size==Vector2(548,332) and int(panel._tip.get_meta("print_id"))==row[4]
			and desc!=null and desc.text.length()>10 and desc.text.contains(row[5]) and app._front_audio.effects.stream==null,
			"card release shows its source description, without playing use-card sound: "+row[1]):return
		if idx in [0,4,5]:
			await _draw("%02d-card-tip.png" % (idx+2))
		if idx==0:
			var prev_scroll := panel._scroll.scroll_vertical
			var p := _at(panel._tip)-Vector2(220,0)
			_motion_at(p)
			for down in [true,false]:
				var wheel := InputEventMouseButton.new()
				wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
				wheel.position=p
				wheel.global_position=p
				wheel.pressed=down
				root.push_input(wheel,true)
			await frames(3)
			if not ck(panel.has_tip() and panel._scroll.scroll_vertical==prev_scroll,
				"wheel over the detail's illustration does not scroll the stock behind it"):return
		await click_here(_at(panel._tip))
		if not ck(panel.has_tip(),"inside release does not dismiss the detail"):return
		await mouse(_at(book._tab_buttons[0]),true)
		await mouse(_at(book._tab_buttons[0]),false)
		await create_timer(0.09).timeout
		if not ck(not panel.has_tip() and book.visible and book._selected==1 and app._front_audio.effects.stream==null,
			"outside release closes only detail and never clicks through to the left tab"):return
		await click_here(_at(panel._buttons[2]))
		if not ck(panel._cat==2 and _count(panel)==row[3][2] and panel._scroll.scroll_vertical==0,
			"equipment category is separate and rebuilds its four-column scroll: "+row[1]):return
		if idx==0:
			await frames(5)
			var start := _at(panel._scroll)+Vector2(0,53)
			await mouse(start,true)
			_motion_at(start+Vector2(0,95))
			await frames(2)
			if not ck(panel._grid.position.y>0 and panel._scroll.scroll_vertical==0,"upper edge visibly overscrolls while holding"):return
			await mouse(start+Vector2(0,95),false)
			await create_timer(0.27).timeout
			if not ck(is_zero_approx(panel._grid.position.y) and not panel.has_tip(),"overscroll settles without opening a card"):return
			await mouse(start,true)
			await mouse(start-Vector2(0,120),false)
			var released := panel._scroll.scroll_vertical
			await create_timer(0.25).timeout
			if not ck(released>0 and panel._scroll.scroll_vertical>released and not panel.has_tip(),
				"fast upward drag coasts after release and cannot click a card"):return
			await _draw("08-country-equipment-after-fling.png")
		if idx==4:
			# Actual duel-exclusive face and ruling, after changing window aspect.
			root.size=Vector2i(1600,720)
			await frames(8)
			await click_here(_at(panel._buttons[1]))
			for face: TextureRect in panel._cards:
				if int(face.get_meta("card_ids")[0])==2046:
					await click_here(_at(face))
					break
			var water := panel._tip.get_node_or_null("SourceCardBookDescription") as RichTextLabel if panel.has_tip() else null
			if not ck(water!=null and water.text.contains("弃置装备区里的所有牌") and book._shade.size==book.size,
				"wide window maps to the 1V1 水淹七军 card and its own ruling"):return
			await _draw("09-duel-water-wide.png")
			_escape()
			if not ck(book.visible and not panel.has_tip(),"first Escape closes only the top detail"):return
			root.size=Vector2i(1334,750)
			await frames(6)
		_escape()
		if not ck(not book.visible and book._multi==null and btn("ModeHelp").has_focus(),
			"book closes and clears stock and gesture ownership"):return
	if not ck(not is_instance_valid(app._board) and app.state=="classic","no route or game entered through a preview"):return
	_write()
	print("PC_CLASSIC_MODE_CARD_BOOKS PASS ",proofs.size())
	app.queue_free()
	await frames(20)
	quit()


func _count(panel: Deck) -> int:
	var sum_cards := 0
	for card in panel._cards:
		sum_cards += int(card.get_meta("stock_count",0))
	return sum_cards



func _motion_at(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position=p
	e.global_position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)
