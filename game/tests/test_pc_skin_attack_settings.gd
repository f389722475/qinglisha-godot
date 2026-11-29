extends "res://tests/test_native_demo_front.gd"
## Configured Windows front, real local account clicks and owner-specific persistence.
const Attack := preload("res://presentation/original_pc/front/skin_attack_dialog.gd")
const FIRST := "皮肤设置甲"
const SECOND := "皮肤设置乙"


func _open_user(who: String) -> bool:
	return await tap("EnterGame") and await wait_for("login") and await signin(who, PASS_A)


func _skin_tab() -> bool:
	if not (await tap("HallPlus") and await tap("LobbySettings") and await tap("TabPersonal")): return false
	return await _reveal_setting("SkinAttack_83502") != null


func _logout_native() -> bool:
	return await tap("Close") and await tap("Logout") and await tap("Accept") and await wait_for("welcome")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and out.is_absolute_path()
			and "--isolated-prefs" in OS.get_cmdline_user_args(), "isolated Windows real front"): return
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1334, 750)
	create_timer(28).timeout.connect(func() -> void: ck(false, "skin attack settings timed out"))
	var sc: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	app = sc.instantiate()
	root.add_child(app)
	if not (await wait_for("welcome", 12) and await _open_user(FIRST) and await _skin_tab()): return
	var prefs := Prefs.live()
	if not ck(prefs.skin_attack_enabled("83502") and prefs.skin_attack_enabled("81702")
			and prefs.skin_attack_enabled("85102"), "native default checked for all three installed profiles"): return
	if not await tap("SkinAttack_83502"): return
	var dlg: Attack = app._overlay.get_node_or_null("PCDynamicSkinAttackDialog")
	if not ck(dlg != null and dlg._panel.size == Vector2(634, 298)
			and is_equal_approx((dlg.get_node("NativeAttackShade") as ColorRect).color.a, 0.55)
			and dlg._tick.texture == Attack.ON
			and dlg._toggle.size.is_equal_approx(Attack.ON.get_size() * 0.66 + Vector2(30, 30)),
			"native frame, 55 percent shade, check texture and enlarged hitbox"): return
	if not await tap("DynamicSkinAttackToggle"): return
	var disk := ConfigFile.new()
	if not ck(not prefs.skin_attack_enabled("83502") and dlg._tick.texture == Attack.OFF
			and btn("SkinAttack_83502").texture_normal == Attack.ENTRY_OFF
			and disk.parse(String(app.accounts.current.prefs)) == OK
			and disk.get_value("appearance", "skin_attack_disabled", []) == PackedStringArray(["83502"])
			and not prefs.choose_skin_attack("83502#2", false)
			and prefs.skin_attack_enabled("85102"),
			"base-id blacklist, visible original check and entry, saved only to the current local account"): return
	await _draw("01-skin-attack-dialog.png")
	await click_here(Vector2(56, 55))
	if not ck(not is_instance_valid(dlg) and app._overlay.name == "HallSettingsPanel"
			and btn("SkinAttack_85102") != null, "outside click closes only the setting dialog"): return
	if not (await _logout_native() and await _open_user(SECOND) and await _skin_tab() and await tap("SkinAttack_83502")): return
	dlg = app._overlay.get_node("PCDynamicSkinAttackDialog")
	if not ck(prefs.skin_attack_enabled("83502") and dlg._tick.texture == Attack.ON,
			"second account does not inherit the disabled skin"): return
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	root.push_input(esc, true)
	await frames(3)
	if not ck(not is_instance_valid(dlg) and app._overlay.name == "HallSettingsPanel", "Escape closes only the native subdialog"): return
	if not (await _logout_native() and await _open_user(FIRST) and await _skin_tab() and await tap("SkinAttack_83502")): return
	dlg = app._overlay.get_node("PCDynamicSkinAttackDialog")
	if not ck(not prefs.skin_attack_enabled("83502") and dlg._tick.texture == Attack.OFF
			and prefs.motion == "full" and prefs.skin_attack_shake,
			"first account reloads its choice without changing overall motion or shake"): return
	var current_revision: int = app.accounts._rev
	var unchanged: String = app.accounts.current.prefs
	# A stale writer must not publish a new generation or keep a speculative choice.
	app.accounts._rev = current_revision - 1
	var failure_clicked := await tap("DynamicSkinAttackToggle")
	app.accounts._rev = current_revision
	if not ck(failure_clicked and not prefs.skin_attack_enabled("83502") and dlg._tick.texture == Attack.OFF
			and btn("SkinAttack_83502").texture_normal == Attack.ENTRY_OFF
			and app.accounts.current.prefs == unchanged and app._note.text == "设置未保存",
			"failed local save keeps all three states and displays the failure notice"): return
	_write()
	print("PC_SKIN_ATTACK_SETTINGS_PASS")
	quit()
