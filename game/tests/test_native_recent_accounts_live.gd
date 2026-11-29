extends "res://tests/test_native_demo_front.gd"
## Original list geometry and real pointer flow, with only fixture-local account names.


func _panel() -> Control:
	return app.find_child("NativeRecentAccounts", true, false) as Control


func _wheel(pos: Vector2, direction: MouseButton) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = direction
		event.position = pos
		event.global_position = pos
		event.pressed = down
		root.push_input(event, true)
	await frames(2)


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and out.is_absolute_path() and "--isolated-prefs" in OS.get_cmdline_user_args(), "isolated Windows framebuffer"):
		return
	root.size = Vector2i(1334,750)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app = scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0):
		return
	if not ck(app.accounts.recent().is_empty(), "empty test APPDATA"):
		return
	if not await tap("EnterGame") or not await wait_for("login") or not await tap("RecentAccounts"):
		return
	if not ck(_panel() == null and app._message.text == "尚无近期账号", "empty history has no blank modal or blocked login"):
		return
	for i in 8:
		if not ck(app.accounts.login("本地验证-%d" % i, PASS_A), "seed local test profile %d" % i):
			return
		app.accounts.logout()
	var ordered: Array[String] = app.accounts.recent()
	var current: String = ordered.pop_back()
	ordered.push_front(current)
	await fill("Account", current)
	await fill("Password", "only-a-test-draft")
	if not await tap("RevealPassword") or not await tap("RecentAccounts"):
		return
	var panel := _panel()
	if not ck(panel != null and app._password.secret and app._overlay.name == "RecentAccountsPanel", "recent picker masks draft and opens standalone native panel"):
		return
	var frm := panel.get_node("RecentFrame") as NinePatchRect
	var list := panel.get_node("RecentList") as ScrollContainer
	var slider := panel.get_node("RecentScrollbar") as VSlider
	if not ck(frm.size == Vector2(604,372) and list.size == Vector2(500,300) and slider.visible and is_equal_approx(slider.max_value,500),
		"source frame, scroll rect, row height and real scrollbar"):
		return
	if not ck(btn("Recent").get_node("AccountName").text == current and btn("Recent").get_node("CurrentAccount").visible,
		"present account moves to the first row and uses the original selected marker"):
		return
	await _draw("recent-native.png")

	# This point is the active back button of the underlying login page.
	var back := btn("LoginBack").get_global_rect().get_center()
	await mouse(back,true)
	if not ck(is_instance_valid(panel) and app.state == "login", "outside press alone neither closes nor clicks through"):
		return
	await mouse(back,false)
	if not ck(not is_instance_valid(app._overlay) and app.state == "login" and root.gui_get_focus_owner() == btn("RecentAccounts"),
		"outside release closes only the list and restores the trigger focus"):
		return
	if not await tap("RecentAccounts"):
		return
	root.size = Vector2i(1600,1200)
	await frames(5)
	panel = _panel()
	frm = panel.get_node("RecentFrame")
	list = panel.get_node("RecentList")
	if not ck(frm.size.y > 372 and list.size == Vector2(500,300) and panel.get_global_rect().get_center().distance_to(root.get_visible_rect().size*0.5) < 1,
		"4:3 keeps the modal centered and refits the frame without stretching the list"):
		return
	var scroll_position := list.get_global_rect().get_center()
	for i in 24:
		await _wheel(scroll_position,MOUSE_BUTTON_WHEEL_DOWN)
	if not ck(list.scroll_vertical >= 490 and is_equal_approx(panel.get_node("RecentScrollbar").value,500-list.scroll_vertical),
		"real desktop wheel reaches the last row and updates the native slider grip"):
		return
	await _draw("recent-tall-scrolled.png")
	var last := btn("Recent7")
	if not ck(last != null and last.is_visible_in_tree(), "last native row visible after scrolling"):
		return
	var point := last.get_global_transform_with_canvas() * (last.size * 0.5)
	await mouse(point,true)
	if not ck(is_instance_valid(app._overlay), "choice does not activate on initial press"):
		return
	await mouse(point,false)
	if not ck(not is_instance_valid(app._overlay) and app._account.text==ordered.back(), "last row click releases into the expected local name"):
		return
	if not ck(app.state=="login"
		and app._password.secret and app._password.text.is_empty() and app.accounts.current.is_empty()
		and root.gui_get_focus_owner()==app._password,
		"row selection does not auto-login or reuse a password across accounts"):
		return
	if not ck(app.accounts.recent().size() == 8,"choosing or dismissing a row never deletes a profile"):
		return
	if not await tap("RecentAccounts"):
		return
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	await frames(2)
	if not ck(not is_instance_valid(app._overlay) and app.state == "login" and root.gui_get_focus_owner() == btn("RecentAccounts"),
		"Escape closes only the list"):
		return
	_write()
	print("NATIVE_RECENT_ACCOUNT_LIST_PASS")
	quit()
