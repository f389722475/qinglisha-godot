extends Control
## Entry and session binding for the native Hand-Sha presentation.

const C := preload("res://content/identity_catalog.gd")
const U := preload("res://presentation/ui_kit.gd")
const Kernel := preload("res://rules/match_kernel.gd")
const Rng := preload("res://rules/match_rng.gd")
const Session := preload("res://application/match_session.gd")
const Table := preload("res://presentation/table_view.gd")
const TABLE_SCENE := preload("res://presentation/table_view.tscn")
const HERO_SCENE := preload("res://presentation/hero_tile.tscn")
const HANDKILL_THEME := preload("res://presentation/handkill_theme.tres")

var _background: TextureRect
var _shade: ColorRect
var _screen: Control
var _session: Session
var _table
var _exit_dialog: ConfirmationDialog
var _bgm: AudioStreamPlayer
var _cue: AudioStreamPlayer
var _sound_enabled := true
var _gallery := false
var _hero := "caocao"
var _seed: int
var _seed_field: LineEdit
var _role_label: Label
var _hero_row: HBoxContainer
var _hero_desc: Label
var _notice: Label
var _pick_action: Button
var _picker_sound: Button


func _ready() -> void:
	name = "NonameRebuild"
	get_window().min_size = Vector2i(960, 540)
	theme = U.base_theme()
	_background = U.texture("shousha/landscape.jpg", Vector2.ZERO, true)
	U.fit(_background, self)
	_shade = ColorRect.new()
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.fit(_shade, self)

	_session = Session.new()
	_session.name = "MatchSession"
	add_child(_session)
	_session.changed.connect(_session_changed)
	_session.cue_requested.connect(_play_cue)
	_session.storage_error.connect(_notify)

	_bgm = AudioStreamPlayer.new()
	_bgm.volume_db = -24.0
	add_child(_bgm)
	var track := U.asset("sound/bgm.mp3") as AudioStreamMP3
	if track != null:
		var looped := track.duplicate() as AudioStreamMP3
		looped.loop = true
		_bgm.stream = looped
	_cue = AudioStreamPlayer.new()
	_cue.volume_db = -9.0
	_cue.max_polyphony = 2
	add_child(_cue)

	_exit_dialog = ConfirmationDialog.new()
	_exit_dialog.title = "退出牌局"
	_exit_dialog.dialog_text = "返回选将？未结算的对局不会保存。"
	_exit_dialog.ok_button_text = "返回"
	_exit_dialog.cancel_button_text = "继续对局"
	_exit_dialog.confirmed.connect(_show_picker)
	add_child(_exit_dialog)

	_seed = _fresh_seed()
	_show_picker()
	print("NONAME_NATIVE_READY ruleset=", C.RULESET)


func _reset_screen() -> void:
	if _screen != null:
		remove_child(_screen)
		_screen.queue_free()
	_screen = Control.new()
	_screen.name = "Screen"
	U.fit(_screen, self)
	_table = null


func _show_picker() -> void:
	_session.stop()
	_bgm.stop()
	_cue.stop()
	_gallery = false
	_reset_screen()
	_background.show()
	_shade.show()
	_shade.color = Color(0.050, 0.038, 0.025, 0.38)
	_screen.theme = HANDKILL_THEME

	var bar := U.hbox(7)
	_screen.add_child(bar)
	bar.position = Vector2(16, 8)
	var roster := U.handkill_button("选将", "RosterTab", Vector2(77, 39), &"BattleSecondary")
	roster.pressed.connect(_set_gallery.bind(false))
	bar.add_child(roster)
	var preview := U.handkill_button("武将图鉴", "GalleryTab", Vector2(115, 39), &"BattleSecondary")
	preview.pressed.connect(_set_gallery.bind(true))
	bar.add_child(preview)
	var replay := U.handkill_button("录像", "LastReplay", Vector2(77, 39), &"BattleSecondary")
	replay.disabled = not _session.has_replay()
	replay.pressed.connect(_open_replay)
	bar.add_child(replay)
	_picker_sound = U.handkill_button("音效：开" if _sound_enabled else "音效：关", "PickerSound", Vector2(105, 39), &"BattleSecondary")
	_picker_sound.pressed.connect(_toggle_audio)
	bar.add_child(_picker_sound)

	var mode := U.label("无名杀   ·   身份模式", 16, U.INK)
	mode.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_screen.add_child(mode)
	mode.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	mode.offset_top = 12
	mode.offset_right = -17

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.fit(center, _screen)
	var dialog := PanelContainer.new()
	dialog.name = "ChooseCharacterDialog"
	dialog.custom_minimum_size.x = 858
	var frame := StyleBoxTexture.new()
	frame.texture = U.asset("shousha/game_result_bg.png") as Texture2D
	frame.set_texture_margin_all(30)
	frame.set_content_margin_all(0)
	dialog.add_theme_stylebox_override("panel", frame)
	center.add_child(dialog)
	var pad := U.margins(31, 28)
	dialog.add_child(pad)
	var contents := U.vbox(11)
	pad.add_child(contents)

	var title := U.label("选择武将", 25, Color("#f2d297"))
	title.add_theme_font_override("font", U.asset("font/shousha.ttf") as Font)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	contents.add_child(title)
	_role_label = U.label("", 16, U.INK)
	_role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	contents.add_child(_role_label)

	_hero_row = U.hbox(9)
	_hero_row.alignment = BoxContainer.ALIGNMENT_CENTER
	contents.add_child(_hero_row)
	_hero_desc = U.label("", 15, U.SUB)
	_hero_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_desc.custom_minimum_size.y = 24
	contents.add_child(_hero_desc)

	var controls := U.hbox(8)
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	contents.add_child(controls)
	controls.add_child(U.label("牌局种子", 14, U.SUB))
	_seed_field = LineEdit.new()
	_seed_field.name = "SeedEdit"
	_seed_field.max_length = 10
	_seed_field.custom_minimum_size = Vector2(133, 36)
	_seed_field.text = str(_seed)
	_seed_field.text_changed.connect(func(_new: String) -> void: _update_picker_caption())
	controls.add_child(_seed_field)
	var reroll := U.handkill_button("换一局", "NewSeed", Vector2(98, 45), &"BattleSecondary")
	reroll.pressed.connect(_reroll_seed)
	controls.add_child(reroll)
	_pick_action = U.handkill_button("确定", "StartMatch", Vector2(145, 48), &"BattleConfirm",
		U.asset("shousha/game_btn_txt_confirm.png") as Texture2D, 81)
	_pick_action.pressed.connect(_enter_selected)
	controls.add_child(_pick_action)
	_notice = U.label("", 14, U.ERROR)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.hide()
	contents.add_child(_notice)
	_refresh_heroes()


func _set_gallery(value: bool) -> void:
	_gallery = value
	_refresh_heroes()


func _refresh_heroes() -> void:
	U.clear(_hero_row)
	if _gallery:
		for art: Dictionary in C.ART_PREVIEWS:
			var t := HERO_SCENE.instantiate()
			t.custom_minimum_size = Vector2(141, 177)
			_hero_row.add_child(t)
			t.preview_profile(art)
	else:
		for id: String in C.HERO_ORDER:
			var t := HERO_SCENE.instantiate()
			t.name = "Hero_" + id
			t.custom_minimum_size = Vector2(119, 168)
			_hero_row.add_child(t)
			t.choose_profile(id, id == _hero)
			t.pressed.connect(_choose_hero.bind(id))
	_update_picker_caption()


func _choose_hero(id: String) -> void:
	_hero = id
	for tile in _hero_row.get_children():
		var current := String(tile.name).trim_prefix("Hero_")
		tile.choose_profile(current, current == _hero)
	_update_picker_caption()


func _update_picker_caption() -> void:
	var value := _read_seed()
	_pick_action.disabled = value < 1 or _gallery
	if _gallery:
		_role_label.text = "一将成名 · OL"
		_hero_desc.text = "仅展示本地克隆的静态素材；这些武将的玩法尚未接入。"
	else:
		var role := Kernel.identity_for_seed(value, 0)
		_role_label.text = "你的身份：%s" % C.ROLE_LABEL.get(role, "未分配")
		var data: Dictionary = C.HEROES[_hero]
		_hero_desc.text = "%s · %s：%s" % [data.name, data.skill_name, data.desc]
	if _notice != null:
		_notice.hide()


func _read_seed() -> int:
	var raw := _seed_field.text.strip_edges()
	if not raw.is_valid_int():
		return -1
	var value := raw.to_int()
	return value if value >= 1 and value <= Rng.STATE_COUNT else -1


func _fresh_seed() -> int:
	return 1 + posmod(int(Time.get_unix_time_from_system() * 1000.0) + Time.get_ticks_usec(), Rng.STATE_COUNT - 1)


func _reroll_seed() -> void:
	_seed = _fresh_seed()
	_seed_field.text = str(_seed)
	_update_picker_caption()


func _enter_selected() -> void:
	var value := _read_seed()
	if value < 1 or _gallery:
		return
	_start_match(value, _hero)


func _new_table() -> void:
	_reset_screen()
	_background.hide()
	_shade.hide()
	_mount_table(TABLE_SCENE.instantiate())


func _mount_table(board: Control) -> void:
	_table = board
	_table.name = "Arena"
	if _table.get_parent() != _screen:
		U.fit(_table, _screen)
	_table.choice_requested.connect(_submit)
	_table.leave_requested.connect(_confirm_leave)
	_table.sound_requested.connect(_toggle_audio)
	_table.speed_requested.connect(func() -> void:
		_session.set_fast(not _session.fast)
		_table.apply_view(_session.current_view()))
	_table.replay_toggle_requested.connect(_session.toggle_playback)
	_table.replay_step_requested.connect(_session.step_playback)
	_table.restart_requested.connect(_restart_match)
	_table.set_sound_enabled(_sound_enabled)


func _restart_match(seed_value: int, hero: String) -> void:
	var view := _session.current_view()
	_start_match(seed_value, hero, String(view.get("opening_redraw", "disabled")))


func _start_match(seed_value: int, hero: String, opening_redraw := "disabled") -> void:
	_seed = seed_value
	_hero = hero
	_new_table()
	if not _session.start_live(seed_value, hero, opening_redraw):
		_show_picker()
		_notify("无法启动此牌局。")
	else:
		_start_music()


func _start_music() -> void:
	if _sound_enabled and _bgm.stream != null and not _bgm.playing:
		_bgm.play()


func _open_replay() -> void:
	_new_table()
	var error := _session.start_last_replay()
	if not error.is_empty():
		_show_picker()
		_notify(error)


func _confirm_leave() -> void:
	var view := _session.current_view()
	if view.is_empty() or view.replay or not view.winner.is_empty():
		_show_picker()
	else:
		_exit_dialog.popup_centered(Vector2i(388, 124))


func _submit(request_id: int, revision: int, option_id: String) -> void:
	if not _session.local_choice(request_id, revision, option_id):
		_notify("请求已变化，请重新选择。")


func _session_changed(view: Dictionary) -> void:
	if _table != null and not view.is_empty():
		_table.apply_view(view)
		if not view.winner.is_empty():
			_bgm.stop()


func _notify(message: String) -> void:
	if _table != null:
		_table.show_error(message)
	elif _notice != null:
		_notice.text = message
		_notice.show()


func _toggle_audio() -> void:
	_sound_enabled = not _sound_enabled
	if not _sound_enabled:
		_bgm.stop()
		_cue.stop()
	elif _table != null:
		var v := _session.current_view()
		if not v.is_empty() and v.winner.is_empty() and not v.replay:
			_start_music()
	if _table != null:
		_table.set_sound_enabled(_sound_enabled)
	elif _picker_sound != null:
		_picker_sound.text = "音效：开" if _sound_enabled else "音效：关"


func _play_cue(cue: String) -> void:
	if not _sound_enabled:
		return
	var stream := U.asset("yjcm/start.mp3" if cue == "start" else "sound/" + cue + ".mp3") as AudioStream
	if stream == null and cue == "start":
		stream = U.asset("sound/start.mp3") as AudioStream
	if stream != null:
		_cue.stream = stream
		_cue.play()

