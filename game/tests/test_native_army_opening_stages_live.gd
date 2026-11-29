extends "res://tests/test_native_demo_front.gd"
## Native components mounted in real Windows through the public Army8 route.
const Prep := preload("res://presentation/original_pc/front/army_prepare.gd")
const Stage := preload("res://presentation/original_pc/front/army_opening_stage.gd")

func _check_table_hud(board: Control, form: String) -> bool:
	var roles: RichTextLabel = board.get_node("RoleCounts")
	var goal: Label = board.get_node("Goal")
	proofs.append({"hud_form":form,"counts":roles.get_parsed_text(),"counts_width":roles.get_content_width(),
		"counts_rect":str(roles.get_rect()),"goal":goal.text,"goal_rect":str(goal.get_rect())})
	if not ck(roles.get_parsed_text() == "主×1 忠×2 反×4 内×1"
			and roles.text.contains("#ec702d") and roles.text.contains("#ffe84d")
			and roles.text.contains("#9be376") and roles.text.contains("#a790f4")
			and goal.text == "找出反贼队友\n全力击败主公" and is_equal_approx(roles.position.x, goal.position.x)
			and roles.get_rect().end.y < goal.position.y
			and roles.get_content_width() <= roles.size.x
			and goal.get_theme_constant("outline_size") > 0,
			form + " native identity colors and two readable aligned goal lines"):return false
	var own: Control = board._layout_seats[0]
	var source_frame: Rect2 = own.native_frame_rect()
	var plate := Rect2(own.position + source_frame.position * own.scale, source_frame.size * own.scale)
	for i in range(1,8):
		var seat: Control = board._layout_seats[i]
		var peer_plate: Rect2 = seat.native_frame_rect()
		if not ck(plate.size.is_equal_approx(peer_plate.size * seat.scale),
				form + " self and seat %d have the same physical frame size" % i):return false
	var hand: Rect2 = board._scroll.get_rect()
	var count: Control = board._pc_count
	var count_box := Rect2(count.position,count.size*count.scale)
	var skills: Rect2 = board.get_node("SkillArea").get_rect()
	proofs.append({"hud_form":form,"table":str(board.size),"plate":str(plate),"hand":str(hand),"count":str(count_box),
		"skills":str(skills),"overlap":[plate.intersects(hand),plate.intersects(count_box),plate.intersects(skills)]})
	return ck(Rect2(Vector2.ZERO,board.size).encloses(plate)
			and not plate.intersects(hand) and not plate.intersects(count_box) and not plate.intersects(skills),
			form + " the resized frame is in view and does not overlap hand, count or skills")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and "--seed=19" in OS.get_cmdline_user_args() and DirAccess.dir_exists_absolute(out),"isolated Windows opening route"):return
	create_timer(70).timeout.connect(func()->void:ck(false,"army opening visual timeout"))
	root.size = Vector2i(1600,720)
	var axes := "--audit-axes" in OS.get_cmdline_user_args()

	var cap := AudioEffectCapture.new()
	cap.buffer_length=2
	AudioServer.add_bus()
	var bus := AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,"FightReceipt")
	AudioServer.add_bus_effect(bus,cap)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") 			or not await signin("army-opening-visual",PASS_A):return
	Prefs.live().choose_motion("full")
	if axes: Prefs.live().choose_opening_effect("axes")
	if not await tap("Classic") or not await tap("Section_army8"):return
	var loader := Prep.Loads.live()
	loader.process_mode = Node.PROCESS_MODE_DISABLED
	if not await tap("StartGame"):return
	var prep := app._board._screen as Prep
	var impact:AudioStreamPlayer=app._board._battle_audio._impact_fx
	var prepare_capture:=AudioEffectCapture.new()
	prepare_capture.buffer_length=2
	AudioServer.add_bus_effect(0,prepare_capture)
	Prefs.live().choose_audio_level("music",0)
	Prefs.live().choose_audio_level("effects",100)
	Prefs.live().choose_audio_level("voice",100)
	impact.bus="FightReceipt"
	await create_timer(1.08).timeout
	if not ck(prep.stage=="preparing" and prep._match_caption.visible and prep._seconds_drawn>=1 and prep._timeline.is_playing(),
			"native matching art and real elapsed digits stay visible until loader completes"):return
	if not ck(_audible(prepare_capture,prep._audio,"pipei1.mp3"),"matching loop plays native pipei1 over WASAPI"):return
	var initial_tip := prep._tip.text
	if not ck(initial_tip == Prep.Tips.WAITING, "matching begins with the stock wait copy"):return
	await _draw("01-matching-native-glyph.png")
	var tip_until := Time.get_ticks_msec() + Prep.Tips.PERIOD_MS
	while prep._tip.text == initial_tip and Time.get_ticks_msec() < tip_until: await process_frame
	if not ck(prep._tip.visible and prep._tip.text in Prep.Tips.CARD_TIPS and prep._seconds_drawn >= 3,
			"real pending assets leave time for WaitScene's first three-second stock card tip"):return
	await _draw("01b-matching-rotated-card-tip.png")
	prepare_capture.clear_buffer()
	loader.process_mode = Node.PROCESS_MODE_INHERIT
	var limit := Time.get_ticks_msec()+5000
	while prep.stage=="preparing" and Time.get_ticks_msec()<limit: await process_frame
	var stopping_tip := prep._tip.text
	if not ck(prep.stage=="ready_motion" and not prep._match_caption.visible and prep._tip.visible
			and stopping_tip in Prep.Tips.CARD_TIPS and prep._timeline.is_playing(),
			"stop-wheel starts with live bottom tip but no matching word or seconds glyph"):return
	await create_timer(0.32).timeout
	if not ck(_audible(prepare_capture,prep._audio,"pipei2.mp3"),"success wheel plays native pipei2 over WASAPI"):return
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	await _draw("02-transition-wheel-with-tip.png")
	var rotation_limit := Time.get_ticks_msec() + Prep.Tips.PERIOD_MS
	while prep.stage == "ready_motion" and prep._tip.text == stopping_tip and Time.get_ticks_msec() < rotation_limit:
		await process_frame
	if not ck(prep.stage == "ready_motion" and prep._tip.visible and prep._tip.text != stopping_tip
			and prep._tip.text in Prep.Tips.CARD_TIPS and not prep._match_caption.visible,
			"the same three-second rotation crosses the stop-wheel boundary without restarting"):return
	await _draw("02b-transition-wheel-rotated-tip.png")
	if not await _wait_page("army_identity",10.0):return
	if not ck(not is_instance_valid(prep), "identity replaces the entire wait scene and its bottom tips"):return
	var page := app._board._screen as Stage
	if not ck(page.self_role=="fan" and page.lord_seat==5 and page.find_child("LordPendingBack",true,false)!=null
			and page.find_child("ConfirmedLord",true,false)==null and app._board._session.current_view().is_empty(),
			"identity shows only own role and public seat, no premature lord portrait or kernel"):return
	await _draw("03-identity-at-wide.png")
	if not await _wait_page("picker"):return
	var picker: Control=app._board._screen
	root.size = Vector2i(1334,750)
	await create_timer(0.93).timeout
	if not ck(picker.find_child("LordPortrait",true,false)!=null and picker.find_child("PublicLordGuide",true,false).is_visible_in_tree()
			and picker.find_child("DraftIdentityPrompt",true,false).get_parsed_text().contains("反贼")
			and picker.find_child("NativeDraftTimeBar",true,false).visible,
			"ordinary candidate phase has the real lord panel and its own native timer/hint"):return
	if not ck(picker._band.size.x==picker.size.x-25 and picker._row.get_child(0).card_hp>0
			and picker._row.get_child(0).surround!=null,"full-width native band and real candidate frame/HP art"):return
	var first: Control = picker._row.get_child(0)
	var second: Control = picker._row.get_child(1)
	if not ck(first.size == Vector2(175,233) and is_equal_approx(second.position.x - first.position.x, 250.0)
			and is_equal_approx(picker._lane.position.x + picker._row.position.x, 72.5),
			"native left inset and 250-pitch preserve the original card size"):return
	await _draw("04-draft-native-band.png")
	var offered: Control = picker._row.get_child(0)
	var untouched: Array[Node] = picker._row.get_children().slice(1)
	picker._candidate_voice.bus = "FightReceipt"
	cap.clear_buffer()
	if not await tap(str(offered.name)):return
	await create_timer(0.38).timeout
	var rim := picker._selection_art.get_node("SelectedRim") as Node2D
	var confirm := rim.get_node("SelectedSure") as Node2D
	if not ck(rim.global_position.distance_to(_screen_center(offered)) < 1.0
			and confirm.position == Vector2(0,60) and picker._selection_art.scale.is_equal_approx(Vector2.ONE),
			"native gold rim frames the ordinary portrait and its confirmation stays at the native offset"):return
	if not ck(picker._selected_card==offered and picker._art_players.size()==2
			and is_instance_valid(picker._candidate_tip) and not picker._candidate_tip._body.get_parsed_text().is_empty()
			and picker._candidate_voice.stream!=null,
			"ordinary offer has its stock animation, real candidate tip and exact stock voice"):return
	await _draw("04c-ordinary-first-tap.png")
	var offers:Array=picker._offers.duplicate()
	var old_clock:int=picker._clock.deadline_ms
	var clip_path:String=picker._candidate_voice.stream.resource_path
	var expected: Array = picker._voice_index.get(str(offered.hero_id),[])
	var voice_pcm := _pcm(cap)
	voice_pcm["candidate"] = str(offered.hero_id)
	voice_pcm["path"] = clip_path
	proofs.append(voice_pcm)
	if not ck(expected.any(func(rel):return clip_path.ends_with(rel))
			and voice_pcm.frames > 0 and voice_pcm.peak > 0.0001,
			"exact original candidate clip emits WASAPI samples on its isolated bus"):return
	if not await tap("Reroll_"+offered.option_id):return
	var next:Array=picker._offers
	if not ck(next[0]!=offers[0] and next.slice(1)==offers.slice(1) and picker._row.get_children().slice(1)==untouched and next[0] not in offers
			and next[0]!=picker.reserved_lord and picker._reroll_left==0
			and picker._reroll_caption.text=="可换将次数 0"
			and picker._candidate_tip==null and not picker._candidate_voice.playing
			and picker._clock.deadline_ms==old_clock and app._board._session.current_view().is_empty(),
			"replace exactly one legal candidate, spend real local quota, clear stale feedback without restarting the clock"):return
	if not await _wait_page("picker"):return
	root.size=Vector2i(1024,768)
	# The stock local five already fit the retail 1334-unit canvas. Exercise
	# overflow with a sixth legitimate roster entry, without touching the session.
	picker._offers.append(picker._reserve[0])
	picker._refresh()
	await frames(6)
	var middle: Control = picker._row.get_child(2)
	if not await tap(str(middle.name)):return
	var scrolled_at := _screen_center(middle)
	await mouse(scrolled_at,true)
	await mouse(scrolled_at - Vector2(155,0),false)
	proofs.append({"draft_scroll":picker._lane.scroll_horizontal,"width":picker._lane.size.x,
		"max":picker._lane.get_h_scroll_bar().max_value,"page":picker._lane.get_h_scroll_bar().page,
		"anchor_delta":picker._selection_art.get_global_transform_with_canvas().origin.distance_to(_screen_center(middle)),
		"same":picker._selected_card == middle,"tip":picker._candidate_tip!=null,"committing":picker._committing})
	if not ck(picker._lane.scroll_horizontal > 90 and picker._selected_card == middle
			and picker._candidate_tip == null and picker._selection_art.visible and not picker._committing
			and picker._selection_art.get_global_transform_with_canvas().origin.distance_to(_screen_center(middle)) < 1.0
			and app._board._session.current_view().is_empty(), "draft drag keeps confirmation anchored but cannot submit the selected card"):return
	await _draw("04d-draft-pan-4x3.png")
	var wheel: int = picker._lane.scroll_horizontal
	_wheel(_screen_center(middle), MOUSE_BUTTON_WHEEL_UP)
	await frames()
	if not ck(picker._lane.scroll_horizontal < wheel, "wheel moves only the clipped candidate lane"):return
	if not await tap("FreeChoose") or not await tap("Hero_pc_hero_2"):return
	var pawn:=btn("Hero_pc_hero_2")
	if not ck(picker._candidate_tip!=null and picker._candidate_tip._body.get_parsed_text().contains("武圣")
			and picker._candidate_voice.stream!=null,
			"free picker also resolves the selected original brief and exact candidate audio"):return
	var point:=pawn.get_global_transform_with_canvas()*(pawn.size*0.5)
	if not ck(picker._art_players.size()==2 and picker._art_players.all(func(a):return a.is_playing()),
			"selected hero displays both moving original confirm and gold rim"):return
	await _draw("04a-selected-confirm.png")
	await mouse(point,true)
	if not ck(picker._flash.visible and app._board._page=="picker","same hero press paints local white flash before committing"):return
	await _draw("04b-same-card-press.png")
	await mouse(point,false)
	if not await _wait_page("army_skin"):return
	if not ck(not is_instance_valid(picker),"candidate audio and tip cannot outlive the draft scene"):return
	page=app._board._screen
	var prior: String = Prefs.live().skin_for("pc_hero_2")
	var id := ""
	for option: Dictionary in Stage.skin_entries("pc_hero_2"):
		if not option.id.is_empty() and option.id!=prior:
			id=option.id
			break
	if not ck(not id.is_empty() and page._marks.has(id) and page._marks.has("") and page._band.size.x==page.size.x
			and app._board._session.current_view().is_empty(),"type 3 skin pane uses only installed usable art and keeps kernel stopped"):return
	var selected_count := 0
	for cell: Node in page._skin_row.get_children():
		var face := cell.find_child("SkinFace",true,false) as TextureRect
		var frame := cell.find_child("SkinFrame",true,false) as TextureRect
		var caption := cell.find_child("SkinCaptionPlate",true,false) as TextureRect
		var mark := cell.find_child("SkinInUse",true,false) as TextureRect
		if not ck(face != null and frame != null and caption != null and mark != null
				and is_equal_approx(face.position.x + face.size.x/2.0, frame.size.x/2.0)
				and is_equal_approx(face.get_rect().end.y,frame.size.y-13.0)
				and is_equal_approx(caption.get_rect().end.x,face.get_rect().end.x+2.0)
				and is_equal_approx(caption.get_rect().end.y,frame.size.y-10.0)
				and is_equal_approx(mark.position.x,face.position.x)
				and is_equal_approx(mark.get_rect().end.y,frame.size.y)
				and mark.size.is_equal_approx(mark.texture.get_size()),
				"each skin face, plaque and native size check use the same card anchors"):return
		selected_count += int(mark.visible)
	if not ck(selected_count==1 and page._marks[prior].visible,
			"only the currently equipped skin has a green tick before and during drag"):return
	await _draw("05-pick-skin-4x3.png")
	var skin_card := page._skin_row.get_child(2) as Control
	var emblem := skin_card.find_child("SkinFaction",true,false) as TextureRect
	if not ck(emblem != null and emblem.texture != null
			and emblem.size.is_equal_approx(emblem.texture.get_size()*0.40),
			"skin faction emblem and name backing retain original proportions"):return
	var skin_press := _screen_center(skin_card)
	await mouse(skin_press,true)
	await mouse(skin_press - Vector2(145,0),false)
	if not ck(page._skin_lane.scroll_horizontal > 90 and not page._done and page._marks[prior].visible
			and app._board._page=="army_skin" and Prefs.live().skin_for("pc_hero_2")==prior,
			"desktop skin drag crosses cards without choosing a skin or leaving the page"):return
	await _draw("05a-skin-pan-4x3.png")
	_wheel(_screen_center(skin_card), MOUSE_BUTTON_WHEEL_UP)
	await frames()
	_wheel(_screen_center(skin_card), MOUSE_BUTTON_WHEEL_UP)
	await frames()
	if not await tap("ArmySkin_"+id) or not await _wait_page("army_brief"):return
	page=app._board._screen
	root.size = Vector2i(900,768)
	await frames(5)
	var pane := Rect2(page._page.position, page._page.size * page._page.scale)
	var map := page.find_child("MapPaint",true,false) as Control
	var own := map.get_node("OwnSeat") as Control
	if not ck(map.position == Vector2.ZERO and Rect2(Vector2.ZERO,page.size).has_point(
			page.get_global_transform_with_canvas().affine_inverse() * own.get_global_transform_with_canvas() * (own.size - Vector2.ONE)),
			"the known public seat map is fully visible on the first brief frames, with no repeated slide-in"):return
	if not ck(Rect2(Vector2.ZERO,page.size).encloses(pane)
			and pane.position.x >= Stage.BRIEF_GUTTER - 0.5,
			"narrow skill page retains both frame edges, readable text area and guide hit area"):return
	if not ck(page.skin==id and page._text.get_parsed_text().contains("武圣")
			and page._scroll.horizontal_scroll_mode==ScrollContainer.SCROLL_MODE_DISABLED
			and Prefs.live().skin_for("pc_hero_2")==prior,"brief uses selected portrait and wraps original skill text before any preference write"):return
	if not await tap("ArmyBriefGuide") or not ck(page._guide_only and page._text.get_parsed_text()==page._guide,
			"original button toggles real original brief strategy"):return
	if not await tap("ArmyBriefGuide"):return
	await _draw("06-brief-narrow.png")
	var enter:=InputEventKey.new()
	enter.keycode=KEY_ENTER;enter.pressed=true
	page._guide_toggle.release_focus()
	root.size=Vector2i(1334,750)
	await frames(5)
	cap.clear_buffer()
	root.push_input(enter,true)
	if not await _wait_page("arena",7.0):return
	var view: Dictionary=app._board._session.current_view()
	if not ck(view.players.size()==8 and view.players[0].hero=="pc_hero_2" and Prefs.live().skin_for("pc_hero_2")==id
			and view.players.slice(1).filter(func(v: Dictionary)->bool:return not v.role.is_empty()).size()==1,
			"real table starts once with selected general, chosen skin and no extra private identities"):return
	var rendered: Texture2D=app._board._table._layout_seats[0]._portrait.texture
	if not ck(rendered!=null and rendered.resource_path==Stage.Faces.portrait_path("pc_hero_2",id),
			"first live self portrait paints the selected native skin, not just a saved ID"):return
	var board:Control=app._board._table
	var shown_packages: Array[String] = []
	for i in view.players.size():
		var seat: Control = board._layout_seats[i]
		var brand: Sprite2D = seat.get_node("PanelArt/FrameOrigin/NativeGeneralBrand")
		var expected_brand: Texture2D = seat.Brands.texture(str(view.players[i].hero))
		if not ck(brand.texture == expected_brand and brand.is_visible_in_tree() == (expected_brand != null),
				"native general brand matches the public roster id for seat %d" % i):return
		if expected_brand != null:
			shown_packages.append(expected_brand.resource_path.get_file())
	if not ck(not shown_packages.is_empty() and not board._layout_seats[0]._brand.visible,
			"branded peers display stock icons; standard Guan Yu does not get a guessed icon"):return
	proofs.append({"table_brands": shown_packages})
	var deal_until:=Time.get_ticks_msec()+1000
	while (board._draw_motion==null or board._draw_motion.get_child_count()<8) and Time.get_ticks_msec()<deal_until:await process_frame
	if not ck(board._draw_motion!=null and board._draw_motion.get_child_count()==8
			and board._draw_motion.get_children().filter(func(n):return str(n.name).begins_with("RemoteDraw_")).size()==7,
			"eight groups are actually mounted from the real start batch, seven opponents are card backs"):return
	var moved:Node2D=board._draw_motion.find_child("RemoteDraw_*",true,false)
	var before_move:=moved.position
	await create_timer(0.09).timeout
	if not ck(is_instance_valid(moved) and moved.position!=before_move
			and board._draw_motion._local!=null and board._draw_motion._local.get_child_count()==4,
			"real flying opponents use card backs and the only four flying faces are the local hand"):return
	await _draw("07a-eight-seat-deal.png")
	var ordinals:Dictionary=board._army_seat_numbers
	if not ck(ordinals.size()==8 and ordinals[board._view.players.find_custom(func(p):return p.role=="zhu")].get_meta("seat_number")==1
			and ordinals[0].get_meta("seat_number")==posmod(-board._view.players.find_custom(func(p):return p.role=="zhu"),8)+1
			and ordinals.values().all(func(n):return n.visible and n.texture is AtlasTexture)
			and board._round_clock.text.contains("第1轮"),
			"all public seats use source glyphs in lord-relative order during first-round redraw"):return
	var clip:Node=board._opening
	var clip_style:int=int(clip.get_meta("opening_style",0)) if is_instance_valid(clip) else 0
	if not ck(clip_style == (3 if axes else 1), "entry starts the expected original opening timeline"):return
	var clock_before: float = clip.player.current_animation_position
	await create_timer(0.17).timeout
	if not ck(is_instance_valid(clip) and clip.player.current_animation_position>clock_before,
			"opening time advances naturally in the actual lobby route"):return
	await _draw("07-actual-lobby-fight.png")
	var fight_pcm := _pcm(cap)
	fight_pcm["cue"] = "Fight"
	proofs.append(fight_pcm)
	if not ck(AudioServer.get_driver_name()=="WASAPI" and impact.stream!=null and impact.stream.resource_path.ends_with("/interaction/fight.mp3")
			and fight_pcm.frames>0 and fight_pcm.peak>0.0001,"original Fight stream actually emits WASAPI samples"):return
	if not ck(view.phase=="opening_hand" and view.players.all(func(p):return p.hand_count==4)
			and board._draw_motion!=null,"real redraw continues on the same eight dealt hands"):return
	var until := Time.get_ticks_msec()+3000
	while (board._opening!=null or board._draw_motion.get_child_count()>0) and Time.get_ticks_msec()<until:
		await process_frame
	if not ck(board._opening==null and board._draw_motion.get_child_count()==0
			and board._opening_hand_strip._meter.visible and board._opening_hand_strip._score.visible,
			"opening and deal complete independently; real redraw time bar and hand score stay live"):return
	if not _check_table_hud(board, "16:9"):return
	await _draw("08-mulligan.png")
	if "--hud-geometry" in OS.get_cmdline_user_args():
		for viewport: Vector2i in [Vector2i(1600,720), Vector2i(900,768)]:
			root.size = viewport
			await frames(5)
			var measure := "%dx%d" % [viewport.x, viewport.y]
			if not _check_table_hud(board, measure):return
			await _draw("08-hud-" + measure + ".png")
		_write()
		print("PC_ARMY_HUD_GEOMETRY PASS ", proofs.size())
		quit()
		return
	var start_events:Array[Dictionary]=[]
	start_events.assign(view.events)
	board.show_battle_events(start_events,false)
	await frames(4)
	if not ck(board._draw_motion.get_child_count()==0 and board._opening==null,
			"same start batch cannot restart a finished opening or deal"):return
	var face:Control=board._layout_seats[0].face_hit
	await click_here(face.get_global_transform_with_canvas()*(face.size*0.5))
	await create_timer(0.32).timeout
	var menu:Control=board._face_actions
	if not ck(is_instance_valid(menu) and menu.stage=="shortcut" and menu.seat_index==0
			and menu._present.size()==2,"local self portrait offers only info and skin; no phrases or emotes"):return
	await _draw("09-local-self-menu.png")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	await frames(2)
	if not ck(not menu.visible, "escape dismisses the self shortcut before inspecting a peer"):return
	face = board._layout_seats[1].face_hit
	await click_here(face.get_global_transform_with_canvas()*(face.size*0.5))
	await create_timer(0.32).timeout
	var shield := menu.find_child("Mute",true,false) as TextureButton
	if not ck(menu.stage=="shortcut" and menu.seat_index==1 and menu._present.size()==2
			and shield!=null and shield.disabled and menu.find_child("Skin",true,false)==null,
			"offline opponent keeps original icon layout but no fake chat action"):return
	await _draw("10-local-peer-menu.png")
	if not await tap("Info"):return
	if not ck(menu.stage=="info" and menu.seat_index==1 and menu.find_child("PublicSkills",true,false)!=null,
			"the opponent's actual skill info remains functional"):return

	await click_here(Vector2(20,670))
	if not ck(not menu.visible,"outside click dismisses public skill info before menu"):return
	var tray: Control = board.original_pc_menu
	await click_here(tray.get_global_transform_with_canvas()*tray.corner_hit_bounds().get_center())
	if not ck(tray.is_open,"real hit area opens the original corner tray"):return
	await create_timer(0.45).timeout
	if not await tap("PC_settings"):return
	var settings: Control = app._overlay.find_child("NativeMatchSettings",true,false)
	if not ck(settings!=null and settings._top_buttons.keys()==["options","extension"],
			"actual battle menu opens the shared settings with only native tabs"):return
	if not await tap("Page_extension") or not ck(settings._side_buttons.keys()==["qingli"]
			and btn("NativeAppearance")!=null, "no third-party extension rows in the native game"):return
	if not await tap("NativeAppearance") or not ck(btn("HandStyle")!=null, "extension links back to real appearance controls"):return
	await _draw("11-native-match-settings.png")
	if not await _choose_live_setting("HandStyle", "1001") or not await _choose_live_setting("TargetLineStyle","gold") \
			or not await _choose_live_setting("DragonFrame","gold"):return
	if not await tap("Tab_general") or not await _choose_live_setting("BattleSpeed","fast"):return
	if not await tap("SettleWithCards") or not ck(Prefs.live().settle_with_cards
			and not app._board._session.settlement_motion_pending.call(),
			"live settings enables the barrier, but a settings modal cannot block game progress"):return
	if not await tap("AutoSort") or not await tap("ShowFPS") or not await tap("KeepAwake") or not await tap("DragTargetLine"):return
	if not ck(board._sorted and app._fps_caption.is_visible_in_tree() and DisplayServer.screen_is_kept_on()
			and Prefs.live().keep_awake and Prefs.live().show_fps and Prefs.live().auto_sort and not Prefs.live().drag_line,
			"sorting, fps counter and display keep-on affect the actual game"):return
	await _draw("11a-native-match-operations.png")
	root.size=Vector2i(1024,768)
	await frames(8)
	if not ck(settings._match_paper.get_rect().encloses(settings._top.get_rect())
			and settings._match_paper.get_rect().encloses(settings._back.get_rect()),
			"4:3 settings tabs and back stay inside the paper"):return
	await _draw("11b-native-settings-4x3.png")
	root.size=Vector2i(1334,750)
	await frames(8)
	if not await tap("CloseSettings") or not ck(not is_instance_valid(app._overlay)
			and is_equal_approx(app._board._session.live_ai_interval,0.15), "live pace updates session without remounting match"):return
	var hand: Control = board._hand_tiles()
	if not ck(Prefs.live().hand_style=="1001" and hand.get_child_count()>0
			and hand.get_child(0).match_hand_style
			and hand.get_child(0).style_face("1001").resource_path.ends_with("/card3.png"),
			"actual private hand tile loads the original general skin"):return
	if not ck(board._layout_seats[0]._star_dragon.visible
			and board._layout_seats[0]._star_dragon.texture.resource_path.ends_with("/game_dragon0.png"),
			"ordinary occupied seat displays source gold border immediately"):return
	await _draw("12-native-hand-and-border.png")
	var sweep_events: Array[Dictionary] = [{"seq":2147483645,"kind":"phase","actor":0,"phase":"prepare"}]
	board.show_battle_events(sweep_events,false)
	if not ck(board._layout_seats[0]._star_sweep!=null and board._layout_seats[0]._star_sweep.find_child("SweepStar4",true,false)!=null,
			"live prepare transition plays the sweep on the public active seat"):return
	board._show_target_rays({"seq":2147483646,"kind":"use","actor":0,"targets":[1],"card":"sha"})
	if not ck(board._target_rays.visible and board._target_rays._style_art.resource_path.ends_with("/action_point_dragon.png")
			and board._target_rays.get_node_or_null("NativeDragonLineOrigin")!=null,
			"accepted-event presenter uses the original dragon line and origin clip"):return
	await create_timer(0.24).timeout
	await _draw("13-native-gold-target-line.png")
	await click_here(tray.get_global_transform_with_canvas()*tray.corner_hit_bounds().get_center())
	var menu_ready := Time.get_ticks_msec() + 2000
	while tray.is_open and tray._slide < 1.0 and Time.get_ticks_msec() < menu_ready:
		await process_frame
	if not ck(tray.is_open and is_equal_approx(tray._slide, 1.0),
			"corner slide reaches its actual hit position before reopening settings"):return
	if not await tap("PC_settings") or not ck(is_instance_valid(app._overlay), "second live settings click mounts the overlay"):return
	settings = app._overlay.find_child("NativeMatchSettings",true,false)
	var reset := btn("ResetMatchSettings")
	settings._scroll.ensure_control_visible(reset)
	await frames()
	if not await tap("ResetMatchSettings") or not ck(Prefs.live().hand_style=="normal" and Prefs.live().line_style=="normal"
			and Prefs.live().dragon_frame=="lava" and not board._sorted and not app._fps_caption.visible
			and not Prefs.live().settle_with_cards and not Prefs.live().keep_awake and Prefs.live().drag_line and app._board._session.live_ai_interval==0.37,
			"reset restores the visible match settings without leaving the ongoing match"):return
	var exit := btn("MatchReturnLobby")
	settings._scroll.ensure_control_visible(exit)
	await frames()
	if not await tap("MatchReturnLobby") or not ck(btn("Accept")!=null,"return to lobby requests confirmation"):return
	if not await tap("Accept") or not await wait_for("lobby"):return
	if not ck(app._board==null and not app._owns_keep_awake,"return to lobby releases match-only display ownership"):return

	_write()
	print("PC_ARMY_OPENING_STAGES PASS ",proofs.size())
	quit()

func _screen_center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _wheel(at: Vector2, index: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.pressed = true
	event.button_index = index
	event.factor = 1.0
	root.push_input(event,true)


func _wait_page(page: String, seconds := 5.0) -> bool:
	var cutoff := Time.get_ticks_msec()+int(seconds*1000)
	while is_instance_valid(app._board) and app._board._page!=page and Time.get_ticks_msec()<cutoff:
		await process_frame
	return ck(is_instance_valid(app._board) and app._board._page==page,"reached army "+page)


func _pcm(capture: AudioEffectCapture) -> Dictionary:
	var samples := capture.get_buffer(capture.get_frames_available())
	var peak := 0.0
	for sample in samples:
		peak = maxf(peak, maxf(absf(sample.x),absf(sample.y)))
	return {"frames":samples.size(),"peak":peak,"peak_db":linear_to_db(peak) if peak>0 else null}


func _audible(capture: AudioEffectCapture, lane: AudioStreamPlayer, file: String) -> bool:
	var stats := _pcm(capture)
	var original:=load("res://assets/local/original_pc/army_wait/"+file) as AudioStreamMP3
	var stream:=lane.stream as AudioStreamMP3
	var match_bytes:=original!=null and stream!=null and original.data==stream.data
	proofs.append({"file":file,"frames":stats.frames,"peak_db":stats.peak_db,
		"resource_matches":match_bytes,"playing":lane.playing,"playback_seconds":lane.get_playback_position(),
		"volume":lane.volume_linear,"bus":str(lane.bus),"music":Prefs.live().audio_level("music")})
	return match_bytes and lane.playing and lane.get_playback_position()>0 and stats.peak>0.0001


func _choose_live_setting(id: String, value: String) -> bool:
	var button := btn(id) as OptionButton
	if not ck(button != null and button.is_visible_in_tree(),"option exists "+id): return false
	for index in button.item_count:
		if button.get_item_metadata(index) != value: continue
		# Drive the actual item-selected contract; capture rendered Windows output.
		button.select(index)
		button.item_selected.emit(index)
		await frames()
		return true
	return ck(false, "metadata value "+id+" "+value)
