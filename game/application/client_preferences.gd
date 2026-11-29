extends Node
## Persistent choices; no textures, UI nodes or device detection here.

signal aspect_changed
signal window_changed
signal display_output_changed
signal motion_changed
signal battle_style_changed
signal battle_speed_changed
signal battle_sort_changed
signal battle_hud_changed
signal battle_drag_line_changed
signal damage_shake_changed
signal skin_attack_shake_changed
signal audio_changed
signal theme_changed
signal skin_changed(hero: String)
signal dynamic_skin_changed(hero: String)
signal voice_link_changed
signal save_failed

const Identity := preload("res://content/identity_catalog.gd")
const OPENING_REDRAW_CHOICES := {
	"disabled": "关闭", "once": "一次", "twice": "两次", "unlimited": "连续",
}
const DEFAULT_OPENING_REDRAW := "unlimited"
const ASPECTS := {
	"auto": Vector2i.ZERO,
	"16:9": Vector2i(16, 9), "16:10": Vector2i(16, 10), "4:3": Vector2i(4, 3),
	"3:2": Vector2i(3, 2), "5:4": Vector2i(5, 4), "18:9": Vector2i(18, 9),
	"19.5:9": Vector2i(13, 6), "20:9": Vector2i(20, 9), "21:9": Vector2i(21, 9),
	"32:9": Vector2i(32, 9),
}
const HAND_STYLES := {"normal":"普通卡牌","1001":"大将军","1011":"黑金大将军"}
const LINE_STYLES := {"normal":"普通指示线","gold":"金龙指示线"}
const BATTLE_SPEEDS := {"slow":"慢","medium":"中","fast":"快"}
const DRAGON_FRAMES := {"none":"普通","silver":"银龙","gold":"金龙","jade":"玉龙","lava":"熔岩龙"}
const MOTION_LEVELS := {"full": "标准", "reduced": "精简", "off": "关闭"}
const OPENING_EFFECTS := {"auto": "自动", "standard": "普通", "blades": "双刃", "axes": "双斧"}
const AUDIO_CHANNELS := ["music", "voice", "effects"]
const DEFAULT_AUDIO_LEVELS := {"music": 50, "voice": 100, "effects": 100}
const DISPLAY_MODES := {"windowed": "窗口", "fullscreen": "全屏"}
const FRAME_CAPS: Array[int] = [60, 144, 165, 240]
const DEFAULT_FRAME_CAP := 60
# SettingMenu.lua:1276–1308. Keep these separate from legacy Liuli render sizes.
const RETAIL_WINDOW_RESOLUTIONS := {
	"auto": Vector2i.ZERO, "3840x2160": Vector2i(3840, 2160), "2560x1440": Vector2i(2560, 1440),
	"1920x1080": Vector2i(1920, 1080), "1600x900": Vector2i(1600, 900),
	"1534x750": Vector2i(1534, 750), "1280x720": Vector2i(1280, 720),
}
const RESOLUTIONS := {
	"auto": Vector2i.ZERO,
	"800x600": Vector2i(800, 600), "960x540": Vector2i(960, 540), "1024x768": Vector2i(1024, 768),
	"1280x720": Vector2i(1280, 720), "1280x800": Vector2i(1280, 800),
	"1366x768": Vector2i(1366, 768), "1440x900": Vector2i(1440, 900),
	"1600x900": Vector2i(1600, 900), "1600x1200": Vector2i(1600, 1200),
	"1920x1080": Vector2i(1920, 1080), "1920x1200": Vector2i(1920, 1200),
	"2560x1080": Vector2i(2560, 1080), "2560x1440": Vector2i(2560, 1440),
	"2560x1600": Vector2i(2560, 1600), "3440x1440": Vector2i(3440, 1440),
	"3840x2160": Vector2i(3840, 2160),
}
const PCSkins := preload("res://appearance/pc_skin_catalog.gd")
const THEMES := {"original_pc": "青璃杀 · 原生手杀"}
const DEFAULT_CLOCK_POSITION := Vector2(-1.0, -1.0)
var path := "user://client-preferences-v1.cfg"
var _demo_scope := false
var _demo_accounts: RefCounted
var identity_opening_redraw := DEFAULT_OPENING_REDRAW
var jie_avatar_full := false
var response_preselection := true
var card_slide := true # PC UserConfig.lua:710, onoff_cardslide
var aspect := "auto"
var display_mode := "windowed"
var frame_cap := DEFAULT_FRAME_CAP
var vsync := true
var hdr_output := false
var retail_window_resolution := "auto"
var _window_resolution := "auto"
var _render_resolution := "auto"
var motion := "full"
var hand_style := "normal"
var line_style := "normal"
var battle_speed := "medium"
var settle_with_cards := false
var dragon_frame := "lava"
var auto_sort := false
var drag_line := true
var show_fps := false
var keep_awake := false
var damage_shake := true
var skin_attack_shake := true
var opening_effect := "auto"
var _audio_levels := DEFAULT_AUDIO_LEVELS.duplicate()
var _audio_enabled := {"music": true, "voice": true, "effects": true}
var hand_pick_voice := false
var _audio_save_timer: Timer
var ui_theme := "original_pc"
var round_clock_position := DEFAULT_CLOCK_POSITION
var skin_voices := true
var _skins: Dictionary = {}
var _dynamic_skins: Dictionary = {}
var _skin_attack_disabled: Dictionary[String, bool] = {}


static func live() -> Node:
	# A custom SceneTree script is compiled before autoload names are registered.
	return (Engine.get_main_loop() as SceneTree).root.get_node("ClientPrefs")


func _ready() -> void:
	if "--qingli-native-preview" in OS.get_cmdline_user_args():
		# Real preview sessions share their own settings, not a QA PID or the regular profile.
		path = "user://qingli-native-preview.cfg"
	if "--isolated-prefs" in OS.get_cmdline_user_args():
		path = "user://qa-client-preferences-%s.cfg" % OS.get_process_id()
	read_saved()
	_audio_save_timer = Timer.new()
	_audio_save_timer.one_shot = true
	_audio_save_timer.wait_time = 0.32
	_audio_save_timer.timeout.connect(_save)
	add_child(_audio_save_timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _audio_save_timer != null and not _audio_save_timer.is_stopped():
		_save()


func read_saved() -> void:
	var file := ConfigFile.new()
	if _demo_scope:
		if _demo_accounts != null and not String(_demo_accounts.current.prefs).is_empty():
			if file.parse(_demo_accounts.current.prefs) != OK:
				_install_config(ConfigFile.new());save_failed.emit();return
		_install_config(file)
		return
	if file.load(path) != OK:
		return
	_install_config(file)


func bind_demo_account(accounts: RefCounted = null) -> void:
	# Flush delayed sliders to their owner before selecting the next (possibly new) account.
	if _demo_accounts != null and _audio_save_timer != null and not _audio_save_timer.is_stopped(): _save()
	if _audio_save_timer != null: _audio_save_timer.stop()
	_demo_scope = true
	_demo_accounts = accounts
	read_saved()
	aspect_changed.emit();window_changed.emit();motion_changed.emit();skin_attack_shake_changed.emit();audio_changed.emit()
	display_output_changed.emit()
	battle_style_changed.emit();battle_speed_changed.emit();battle_sort_changed.emit();battle_hud_changed.emit();battle_drag_line_changed.emit();damage_shake_changed.emit()


func _install_config(file: ConfigFile) -> void:
	var pick_voice: Variant = file.get_value("audio","hand_pick_voice",false)
	if pick_voice is bool:hand_pick_voice=pick_voice
	var full: Variant = file.get_value("match","jie_avatar_full",false)
	jie_avatar_full = full is bool and full
	var response_assist: Variant = file.get_value("match", "response_preselection", true)
	response_preselection = response_assist if response_assist is bool else true
	hand_style = _enum(file.get_value("match","hand_style","normal"),HAND_STYLES,"normal")
	line_style = _enum(file.get_value("match","line_style","normal"),LINE_STYLES,"normal")
	battle_speed = _enum(file.get_value("match","battle_speed","medium"),BATTLE_SPEEDS,"medium")
	var settle: Variant = file.get_value("match","settle_with_cards",false)
	settle_with_cards = settle is bool and settle
	dragon_frame = _enum(file.get_value("match","dragon_frame","lava"),DRAGON_FRAMES,"lava")
	auto_sort = file.get_value("match","auto_sort",false) == true
	var line_drag: Variant = file.get_value("match","drag_line",true)
	drag_line = line_drag if line_drag is bool else true
	show_fps = file.get_value("match","show_fps",false) == true
	keep_awake = file.get_value("match","keep_awake",false) == true
	damage_shake = file.get_value("match","damage_shake",true) != false
	var slide: Variant = file.get_value("match", "card_slide", true)
	card_slide = slide if slide is bool else true
	identity_opening_redraw = _enum(file.get_value("match", "identity_opening_redraw", DEFAULT_OPENING_REDRAW),
		Identity.OPENING_REDRAW_LIMITS, DEFAULT_OPENING_REDRAW)
	var stored_aspect: Variant = file.get_value("display", "aspect", "auto")
	display_mode = _enum(file.get_value("display", "mode", "windowed"), DISPLAY_MODES, "windowed")
	var stored_cap: Variant = file.get_value("display", "frame_cap", DEFAULT_FRAME_CAP)
	frame_cap = stored_cap if stored_cap is int and stored_cap in FRAME_CAPS else DEFAULT_FRAME_CAP
	var stored_vsync: Variant = file.get_value("display", "vsync", true)
	vsync = stored_vsync if stored_vsync is bool else true
	var stored_hdr: Variant = file.get_value("display", "hdr_output", false)
	hdr_output = stored_hdr if stored_hdr is bool else false
	retail_window_resolution = _enum(file.get_value("display", "pc_window_resolution", "auto"), RETAIL_WINDOW_RESOLUTIONS, "auto")
	_window_resolution = _enum(file.get_value("display", "window_resolution", "auto"), RESOLUTIONS, "auto")
	_render_resolution = _enum(file.get_value("display", "render_resolution", "auto"), RESOLUTIONS, "auto")
	motion = _enum(file.get_value("display", "motion", "full"), MOTION_LEVELS, "full")
	var skin_shake: Variant = file.get_value("display", "skin_attack_shake", true)
	skin_attack_shake = skin_shake if skin_shake is bool else true
	opening_effect = _enum(file.get_value("display", "opening_effect", "auto"), OPENING_EFFECTS, "auto")
	for channel in AUDIO_CHANNELS:
		var default_level: int = DEFAULT_AUDIO_LEVELS[channel]
		var level: Variant = file.get_value("audio", channel, default_level)
		_audio_levels[channel] = clampi(level, 0, 100) if level is int else default_level
		var enabled: Variant = file.get_value("audio", channel + "_enabled", true)
		_audio_enabled[channel] = enabled if enabled is bool else true
	var stored_theme: Variant = file.get_value("appearance", "ui", "original_pc")
	aspect = stored_aspect if stored_aspect is String and ASPECTS.has(stored_aspect) else "auto"
	ui_theme = stored_theme if stored_theme is String and THEMES.has(stored_theme) else "original_pc"
	round_clock_position = _clock_position(file.get_value("appearance", "round_clock_position", DEFAULT_CLOCK_POSITION))
	var voice: Variant = file.get_value("appearance", "skin_voices", true)
	skin_voices = voice if voice is bool else true
	_read_skin_section(file, "skins", _skins)
	_read_skin_section(file, "dynamic_skins", _dynamic_skins)
	_skin_attack_disabled.clear()
	var disabled: Variant = file.get_value("appearance", "skin_attack_disabled", PackedStringArray())
	if disabled is PackedStringArray:
		for skin_id: String in disabled:
			if _is_base_skin(skin_id):
				_skin_attack_disabled[skin_id] = true


func _read_skin_section(file: ConfigFile, section: String, destination: Dictionary) -> void:
	destination.clear()
	if file.has_section(section):
		for hero in file.get_section_keys(section):
			var value: Variant = file.get_value(section, hero)
			if value is String and hero.is_valid_identifier() and not value.is_empty():
				destination[hero] = value


func _enum(value: Variant, variants: Dictionary, fallback: String) -> String:
	return value if value is String and variants.has(value) else fallback


func resolution_for(kind: String) -> String:
	return _render_resolution if kind == "render" else _window_resolution


func choose_display_mode(value: String) -> void:
	if not DISPLAY_MODES.has(value) or display_mode == value:
		return
	display_mode = value
	_save()
	window_changed.emit()


func choose_frame_cap(fps: int) -> void:
	if fps in FRAME_CAPS and frame_cap != fps:
		frame_cap = fps
		_save()
		display_output_changed.emit()


func choose_vsync(enabled: bool) -> void:
	if vsync != enabled:
		vsync = enabled
		_save()
		display_output_changed.emit()


func choose_hdr_output(requested: bool) -> void:
	if hdr_output != requested:
		hdr_output = requested
		_save()
		display_output_changed.emit()


func choose_jie_avatar_full(value: bool) -> void:
	if jie_avatar_full != value:
		jie_avatar_full = value
		_save()


func choose_response_preselection(enabled: bool) -> void:
	if response_preselection == enabled:
		return
	response_preselection = enabled
	_save()


func choose_hand_style(id: String) -> void:
	if id not in HAND_STYLES or hand_style == id: return
	hand_style = id
	battle_style_changed.emit()
	_save()


func choose_line_style(id: String) -> void:
	if id not in LINE_STYLES or line_style == id: return
	line_style = id
	battle_style_changed.emit()
	_save()


func choose_settle_with_cards(value: bool) -> void:
	if settle_with_cards == value: return
	settle_with_cards = value
	_save()


func choose_battle_speed(id: String) -> void:
	if id not in BATTLE_SPEEDS or battle_speed == id: return
	battle_speed = id
	battle_speed_changed.emit()
	_save()


func choose_dragon_frame(id: String) -> void:
	if id not in DRAGON_FRAMES or dragon_frame == id: return
	dragon_frame = id
	battle_style_changed.emit()
	_save()


func choose_drag_line(value: bool) -> void:
	if drag_line == value: return
	drag_line = value
	battle_drag_line_changed.emit()
	_save()


func choose_auto_sort(value: bool) -> void:
	if auto_sort == value: return
	auto_sort = value
	battle_sort_changed.emit()
	_save()


func choose_show_fps(value: bool) -> void:
	if show_fps == value: return
	show_fps = value
	battle_hud_changed.emit()
	_save()


func choose_keep_awake(value: bool) -> void:
	if keep_awake == value: return
	keep_awake = value
	battle_hud_changed.emit()
	_save()


func choose_damage_shake(value: bool) -> void:
	if damage_shake == value: return
	damage_shake = value
	damage_shake_changed.emit()
	_save()


func reset_match_settings() -> void:
	# Reset only the choices exposed here. Do not reset window, account or skins.
	battle_speed = "medium"
	settle_with_cards = false
	card_slide = true
	drag_line = true
	response_preselection = true
	auto_sort = false
	show_fps = false
	keep_awake = false
	damage_shake = true
	hand_style = "normal"
	line_style = "normal"
	dragon_frame = "lava"
	motion = "full"
	opening_effect = "auto"
	skin_attack_shake = true
	skin_voices = true
	_audio_levels = DEFAULT_AUDIO_LEVELS.duplicate()
	for channel in AUDIO_CHANNELS: _audio_enabled[channel] = true
	_save()
	motion_changed.emit()
	battle_style_changed.emit()
	battle_speed_changed.emit()
	battle_sort_changed.emit()
	battle_hud_changed.emit()
	battle_drag_line_changed.emit()
	damage_shake_changed.emit()
	skin_attack_shake_changed.emit()
	audio_changed.emit()
	voice_link_changed.emit()


func choose_card_slide(enabled: bool) -> void:
	if card_slide != enabled:
		card_slide = enabled
		_save()


func choose_identity_opening_redraw(value: String) -> void:
	if Identity.OPENING_REDRAW_LIMITS.has(value) and value != identity_opening_redraw:
		identity_opening_redraw = value
		_save()


func choose_retail_window_resolution(value: String) -> void:
	if not RETAIL_WINDOW_RESOLUTIONS.has(value):
		return
	if retail_window_resolution != value:
		retail_window_resolution = value
		_save()
	# Reapply a previously saved preset after a manual window resize.
	window_changed.emit()


func choose_resolution(kind: String, value: String) -> void:
	if kind not in ["window", "render"] or not RESOLUTIONS.has(value) or value == resolution_for(kind):
		return
	if kind == "render":
		_render_resolution = value
	else:
		_window_resolution = value
	_save()
	window_changed.emit()


func choose_motion(value: String) -> void:
	if not MOTION_LEVELS.has(value) or motion == value:
		return
	motion = value
	_save()
	motion_changed.emit()


func choose_skin_attack_shake(enabled: bool) -> void:
	if skin_attack_shake == enabled:
		return
	skin_attack_shake = enabled
	_save()
	skin_attack_shake_changed.emit()


func choose_opening_effect(value: String) -> void:
	if OPENING_EFFECTS.has(value) and opening_effect != value:
		opening_effect = value
		_save()


func audio_level(channel: String) -> int:
	return audio_slider_level(channel) if audio_enabled(channel) else 0


func audio_slider_level(channel: String) -> int:
	return _audio_levels.get(channel, 100)


func audio_enabled(channel: String) -> bool:
	return _audio_enabled.get(channel, true)


func set_audio_enabled(channel: String, enabled: bool) -> void:
	if channel not in AUDIO_CHANNELS or audio_enabled(channel) == enabled:
		return
	_audio_enabled[channel] = enabled
	_audio_updated()


func choose_hand_pick_voice(enabled:bool)->void:
	if hand_pick_voice!=enabled:
		hand_pick_voice=enabled
		_save()
		audio_changed.emit()


func choose_audio_level(channel: String, level: int) -> void:
	if channel not in AUDIO_CHANNELS:
		return
	var value := clampi(level, 0, 100)
	if _audio_levels[channel] == value:
		return
	_audio_levels[channel] = value
	_audio_updated()


func _audio_updated() -> void:
	audio_changed.emit()
	if _audio_save_timer != null:
		_audio_save_timer.start()
	else:
		_save()


func choose_aspect(value: String) -> void:
	if not ASPECTS.has(value) or value == aspect:
		return
	aspect = value
	_save()
	aspect_changed.emit()


func choose_theme(value: String) -> void:
	if not THEMES.has(value) or value == ui_theme:
		return
	ui_theme = value
	_save()
	theme_changed.emit()


func _clock_position(value: Variant) -> Vector2:
	if value is Vector2 and value.is_finite() and value == value.clamp(Vector2.ZERO, Vector2.ONE):
		return value
	return DEFAULT_CLOCK_POSITION


func choose_round_clock_position(position_ratio: Vector2) -> void:
	var value := _clock_position(position_ratio)
	if value != round_clock_position:
		round_clock_position = value
		_save()


func skin_for(hero: String) -> String:
	var value:String=_skins.get(PCSkins.canonical(hero),"")
	return value if PCSkins.valid_static(hero,value) else ""


func choose_skin(hero: String, value: String) -> void:
	hero=PCSkins.canonical(hero)
	if not hero.is_valid_identifier() or value == skin_for(hero) or (not value.is_empty() and not PCSkins.valid_static(hero,value)):
		return
	if value.is_empty():
		_skins.erase(hero)
	else:
		_skins[hero] = value
	_save()
	skin_changed.emit(hero)
	for key:String in PCSkins.ALIASES:
		if PCSkins.canonical(key)==hero:skin_changed.emit(key)


func dynamic_skin_for(hero: String) -> String:
	var value:String=_dynamic_skins.get(PCSkins.canonical(hero),"")
	return value if not PCSkins.motion_path(hero,value).is_empty() else ""


func choose_dynamic_skin(hero: String, value: String) -> void:
	hero=PCSkins.canonical(hero)
	if not hero.is_valid_identifier() or value == dynamic_skin_for(hero) or (not value.is_empty() and PCSkins.motion_path(hero,value).is_empty()):
		return
	if value.is_empty():
		_dynamic_skins.erase(hero)
	else:
		_dynamic_skins[hero] = value
	_save()
	dynamic_skin_changed.emit(hero)
	for key:String in PCSkins.ALIASES:
		if PCSkins.canonical(key)==hero:dynamic_skin_changed.emit(key)


func _is_base_skin(skin_id: String) -> bool:
	if not skin_id.is_valid_int() or int(skin_id) <= 0 or str(int(skin_id)) != skin_id:
		return false
	return PCSkins.data().get("skins", {}).has(skin_id)


func skin_attack_enabled(skin_id: String) -> bool:
	return not _skin_attack_disabled.has(skin_id)


func choose_skin_attack(skin_id: String, enabled: bool) -> bool:
	if not _is_base_skin(skin_id):
		return false
	var prior := skin_attack_enabled(skin_id)
	if prior == enabled:
		return true
	if enabled:
		_skin_attack_disabled.erase(skin_id)
	else:
		_skin_attack_disabled[skin_id] = true
	if _save():
		return true
	if prior:
		_skin_attack_disabled.erase(skin_id)
	else:
		_skin_attack_disabled[skin_id] = true
	return false


func link_skin_voices(value: bool) -> void:
	if value == skin_voices:
		return
	skin_voices = value
	_save()
	voice_link_changed.emit()


func _save() -> bool:
	if _audio_save_timer != null:
		_audio_save_timer.stop()
	var file := ConfigFile.new()
	file.set_value("match", "identity_opening_redraw", identity_opening_redraw)
	file.set_value("match","jie_avatar_full",jie_avatar_full)
	file.set_value("match", "response_preselection", response_preselection)
	file.set_value("match","hand_style",hand_style)
	file.set_value("match","line_style",line_style)
	file.set_value("match","battle_speed",battle_speed)
	file.set_value("match","settle_with_cards",settle_with_cards)
	file.set_value("match","dragon_frame",dragon_frame)
	file.set_value("match", "card_slide", card_slide)
	file.set_value("match", "drag_line", drag_line)
	file.set_value("match", "auto_sort", auto_sort)
	file.set_value("match", "show_fps", show_fps)
	file.set_value("match", "keep_awake", keep_awake)
	file.set_value("match", "damage_shake", damage_shake)
	file.set_value("display", "aspect", aspect)
	file.set_value("display", "mode", display_mode)
	file.set_value("display", "frame_cap", frame_cap)
	file.set_value("display", "vsync", vsync)
	file.set_value("display", "hdr_output", hdr_output)
	file.set_value("display", "window_resolution", _window_resolution)
	file.set_value("display", "pc_window_resolution", retail_window_resolution)
	file.set_value("display", "render_resolution", _render_resolution)
	file.set_value("display", "motion", motion)
	file.set_value("display", "skin_attack_shake", skin_attack_shake)
	file.set_value("display", "opening_effect", opening_effect)
	for channel in AUDIO_CHANNELS:
		file.set_value("audio", channel, _audio_levels[channel])
		file.set_value("audio", channel + "_enabled", _audio_enabled[channel])
	file.set_value("audio","hand_pick_voice",hand_pick_voice)
	file.set_value("appearance", "ui", ui_theme)
	if round_clock_position != DEFAULT_CLOCK_POSITION:
		file.set_value("appearance", "round_clock_position", round_clock_position)
	file.set_value("appearance", "skin_voices", skin_voices)
	if not _skin_attack_disabled.is_empty():
		var attacks := PackedStringArray(_skin_attack_disabled.keys())
		attacks.sort()
		file.set_value("appearance", "skin_attack_disabled", attacks)
	for hero in _skins:
		file.set_value("skins", hero, _skins[hero])
	for hero in _dynamic_skins:
		file.set_value("dynamic_skins", hero, _dynamic_skins[hero])
	if _demo_scope:
		if _demo_accounts == null: return false
		var saved: bool = _demo_accounts.save_preferences(file.encode_to_text())
		if not saved: save_failed.emit()
		return saved
	var temp := path + ".tmp"
	var saved := file.save(temp) == OK and DirAccess.rename_absolute(temp, path) == OK
	if not saved: save_failed.emit()
	return saved
