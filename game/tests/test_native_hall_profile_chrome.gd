extends "res://tests/test_native_demo_front.gd"
## Windows production welcome/login, two hall templates, real pointer, profile persistence.


func _bounds(control: Control) -> Rect2:
	return root.get_final_transform() * control.get_global_rect()


func _close(a: float, b: float) -> bool:
	return absf(a - b) <= 1.1


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and out.is_absolute_path() and "--isolated-prefs" in OS.get_cmdline_user_args(), "isolated real Windows viewport"):
		return
	root.size = Vector2i(1334,750)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app = scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome", 10.0):
		return
	if not ck(app.accounts.recent().is_empty(), "fresh test-only APPDATA"):
		return
	if not await tap("EnterGame") or not await wait_for("login") or not await signin("hall-profile-qa", PASS_A):
		return
	var hall = app._hall
	var plate := hall.find_child("ProfilePlate", true, false) as TextureRect
	var portrait := hall.find_child("ProfilePortrait", true, false) as TextureRect
	var ribbon := hall.find_child("ProfileRibbon", true, false) as TextureRect
	var membership := hall.find_child("MembershipStatus", true, false) as TextureRect
	var yuanbao := hall.find_child("YuanBaoStatus", true, false) as TextureRect
	var boost := hall.find_child("UnavailableXPBoost", true, false) as TextureRect
	var nick: Label = hall.nick
	if not ck(plate.texture.get_size() == Vector2(528,136) and portrait.texture.get_size() == Vector2(88,88) and hall.nick.position == Vector2(163,3)
		and hall.nick.get_theme_font_size("font_size") == 22, "exact native top plate / portrait / original nickname slot"):
		return
	if not ck(membership.texture.get_size() == Vector2(202,45) and yuanbao.texture == membership.texture
		and membership.get_node("NoServerValue").text == "—" and yuanbao.get_node("NoServerValue").text == "—"
		and boost.texture.resource_path.ends_with("/more_better_gray.png") and btn("RankDetails") == null,
		"native shelves and disabled cosmetic XP glyph, with no invented membership, wallet or package award"):
		return
	if not ck(ribbon.texture.get_size() == Vector2(690,36) and ribbon.get_node("LocalActivitySummary").text == "本地对局 · 已结算 0 局",
		"native ribbon is labeled with actual local completed matches, not a rank"):
		return
	for target: Vector2i in [Vector2i(1334,750), Vector2i(2560,1080), Vector2i(1600,1200), Vector2i(3840,2160)]:
		root.size = target
		await frames(6)
		var top := _bounds(plate)
		var face := _bounds(portrait)
		var cash := _bounds(yuanbao)
		var menu := _bounds(btn("HallPlus"))
		var corner := _bounds(btn("HallNotice"))
		var unit := minf(float(target.x)/1334.0,float(target.y)/750.0)
		if not ck(root.size==target and _close(top.position.x,0) and _close(top.position.y,0)
			and _close(face.position.y,10.0*unit) and _close(cash.get_center().x,811*unit)
			and _close(corner.end.x,target.x-45.0*unit) and _close(menu.end.y,target.y),
			"native top and bottom stay on actual edges at "+str(target)):
			return
		if target.x in [1600,3840]:
			await _draw("anniversary-%dx%d.png"%[target.x,target.y])
	root.size=Vector2i(1600,1200)
	await frames(6)
	if not await tap("HallPlus"):
		return
	var group := hall.get_node("HallTop") as Control
	if not ck(is_instance_valid(hall.sheet) and group.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED,
		"drawer blocks the moved top controls"):
		return
	if not await tap("DrawerClose") or not await tap("ProfileName"):
		return
	if not ck(app._overlay.name=="NativePersonInfo", "actual narrow text hit opens profile after drawer dismiss"):
		return
	await create_timer(0.35).timeout
	var pane := app._overlay.get_node("NativePersonInfoPane") as Control
	var frame := pane.get_node("PersonInfoFrame") as Control
	var shade := app._overlay.get_node("Shade") as ColorRect
	if not ck(frame.position == Vector2(2,82) and frame.size == Vector2(1330,666) and frame.scale == Vector2.ONE
			and is_equal_approx(shade.color.a,0.55) and _close(_bounds(shade).size.y,1200),
			"retail scaffold, motion finishes and scrim covers the expanded 4:3 viewport"):
		return
	if not ck((pane.find_child("PersonInfoTitle",true,false) as TextureRect).texture.get_size()==Vector2(206,46)
			and (pane.find_child("PersonInfoMedals",true,false) as TextureRect).texture.get_size()==Vector2(1033,202)
			and pane.find_child("PersonInfoLocalTotals",true,false).text=="本机已结算 0 局",
			"real title/medal backplate and truthful empty local information"):
		return
	var before: Control = app._overlay
	await click_here(_bounds(btn("ProfileAvatar")).get_center())
	if not ck(app._overlay == before and app._page.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED,
			"clicking dimmed hall cannot reopen underlying route"):
		return
	await _draw("person-info-1600x1200.png")
	if not await _check_title_and_favorites():return
	if not await tap("EditLocalProfile"):return
	await fill("AvatarSearch","311")
	if not await tap("Avatar_311"):return
	await fill("Nickname","青璃测试")
	if not await tap("SaveIdentity"):
		return
	if not ck(nick.text=="青璃测试" and app.accounts.current.nickname=="青璃测试" and app.accounts.current.account=="hall-profile-qa" and app.accounts.current.avatar=="311", "edit persists and does not change the local login name"):
		return
	await create_timer(0.35).timeout
	if not ck(app._overlay.name=="NativePersonInfo" and app._overlay.find_child("PersonInfoNickname",true,false).text=="青璃测试",
			"save returns to and refreshes overview"):
		return
	var avatar: TextureRect = app._overlay.find_child("PersonInfoAvatar",true,false)
	if not ck(avatar.texture is AtlasTexture and portrait.texture is AtlasTexture
			and avatar.texture.atlas==portrait.texture.atlas and avatar.texture.region==portrait.texture.region,"saved avatar reaches both the hall and the profile"):return
	if not await tap("ProfileLocalRecords") or not ck(app._overlay.name=="HallRecords","profile records opens local records only"):return
	if not await tap("Close") or not ck(app._overlay.name=="NativePersonInfo","records back returns to personal info"):return
	await create_timer(0.35).timeout
	if not await tap("Close") or not ck(app._overlay==null and root.gui_get_focus_owner()==btn("ProfileName"), "back restores the opener focus"):
		return
	Prefs.live().choose_motion("off")
	if not await tap("ProfileAvatar"):return
	if not ck(app._overlay.name=="NativePersonInfo" and not btn("Close").disabled, "avatar route immediate with motion off"):return
	if not await tap("EditLocalProfile"):return
	await fill("Nickname","取消改名")
	var esc := InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	root.push_input(esc,true)
	await frames()
	if not ck(app._overlay.name=="NativePersonInfo" and app.accounts.current.nickname=="青璃测试","escape backs out without saving"):return
	if not await tap("Close"):return
	if not ck(app.accounts.set_lobby_choice("hall_layout", "classic"), "same local account saves the other native hall template"):
		return
	app._lobby()
	await frames(6)
	hall=app._hall
	if not ck(hall.nick.text=="青璃测试" and _close(_bounds(hall.find_child("ProfilePlate",true,false)).position.y,0), "classic template retains same identity and anchor"):
		return
	await _draw("classic-1600x1200.png")
	root.size=Vector2i(2560,1080)
	await frames(6)
	if not ck(app.accounts.record_finish("army8"),"seed completed-match count in test-only account"):return
	if not await tap("ProfileAvatar"):return
	if not ck(app._overlay.find_child("PersonInfoLocalTotals",true,false).text=="本机已结算 1 局","overview reads the latest local record"):return
	if not ck(_close(_bounds(btn("Close")).get_center().x,2560.0-45.0*1080.0/750.0),
			"personal info back anchored to actual ultrawide viewport edge"):return
	await _draw("person-info-classic-wide.png")
	if not await tap("ProfileOpenTitles"):return
	var titles := app._overlay.find_child("ProfileTitleChoices",true,false) as Control
	if not ck(titles.visible and titles.size==Vector2(660,64) and not btn("ProfileNoTitle").disabled,
			"ultrawide classic hall opens title list immediately with motion off"):return
	await _draw("title-classic-wide.png")
	if not await tap("Close") or not ck(not titles.visible and app._overlay.name=="NativePersonInfo",
			"first back dismisses the title list, not the profile"):return
	if not await tap("Close"):return
	_write()
	print("NATIVE_HALL_PROFILE_PASS ", proofs.filter(func(x: Dictionary) -> bool: return x.get("ok",false)).size())
	quit()



func _check_title_and_favorites() -> bool:
	var layer: Control = app._overlay
	var rev: int = app.accounts.current.rev
	var account: Dictionary = app.accounts.current.duplicate(true)
	var title := layer.find_child("ProfileTitleChoices",true,false) as Control
	var arrow := layer.find_child("PersonInfoTitleArrow",true,false) as TextureRect
	if not ck(not title.visible and arrow.texture.get_size()==Vector2(39,35) and not arrow.flip_v,
			"collapsed original title line and arrow"):return false
	if not await tap("ProfileOpenTitles"):return false
	await create_timer(0.16).timeout
	var choice := btn("ProfileNoTitle")
	if not ck(title.visible and title.clip_contents and title.size==Vector2(660,64) and arrow.flip_v
			and choice.accessibility_name=="暂无称号（当前）" and choice.has_focus()
			and not choice.disabled and choice.get_node("ProfileTitleSelectedPlate").size==Vector2(310,48),
			"native clipped list opens with only the no-title selection and its original plate"):return false
	await _draw("title-drop-1600x1200.png")
	if not await tap("ProfileNoTitle"):return false
	await create_timer(0.16).timeout
	if not ck(not title.visible and not arrow.flip_v and btn("ProfileOpenTitles").has_focus()
			and app.accounts.current==account and int(app.accounts.current.rev)==rev,
			"reselecting no title collapses and never writes an offline account field"):return false
	if not await tap("ProfileOpenTitles"):return false
	await create_timer(0.16).timeout
	var edit := btn("EditLocalProfile")
	await click_here(edit.get_global_transform_with_canvas()*(edit.size/2))
	await create_timer(0.16).timeout
	if not ck(not title.visible and app._overlay==layer,
			"outside click closes list without opening the editor underneath"):return false

	if not await tap("ProfileAdjustFavorites"):return false
	var rule := layer.find_child("ProfileFavoriteRequirement",true,false) as Label
	var hint := layer.find_child("ProfileFavoriteOffline",true,false) as Label
	if not ck(rule!=null and rule.text=="拥有至少4个4星以上武将才可调整武将" and hint.text.contains("未同步")
			and btn("ProfileFavoriteGateOk").has_focus() and app.accounts.current==account,
			"favorite adjustment displays the native prerequisite and the honest offline boundary"):return false
	await _draw("favorite-prerequisite-1600x1200.png")
	await click_here(edit.get_global_transform_with_canvas()*(edit.size/2))
	if not ck(app._overlay==layer and is_instance_valid(rule) and rule.is_visible_in_tree(),
			"eligibility popup blocks the obscured profile controls"):return false
	_escape_key()
	await frames(3)
	if not ck(layer.find_child("ProfileFavoriteGate",true,false)==null and btn("ProfileAdjustFavorites").has_focus(),
			"escape closes only the eligibility popup and restores source focus"):return false
	if not await tap("ProfileAdjustFavorites") or not await tap("ProfileFavoriteGateOk"): return false
	return ck(layer.find_child("ProfileFavoriteGate",true,false)==null and app.accounts.current==account,
			"explicit close keeps the existing account and profile unchanged")


func _escape_key() -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event,true)
