extends "res://presentation/main.gd"
## Routes the native Liuli screens through the same offline session and replay service.

const TITLE := preload("res://presentation/liuli/title.tscn")
const PICKER := preload("res://presentation/liuli/picker.tscn")
const ARENA := preload("res://presentation/liuli/arena.tscn")
const DisplayController := preload("res://presentation/display_controller.gd")
const DisplaySurface := preload("res://presentation/display_surface.gd")
const SettingsPage := preload("res://presentation/settings/settings_page.gd")
const MENU := preload("res://presentation/settings/settings_page.tscn")
const S := preload("res://presentation/liuli/skin.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Duel := preload("res://rules/dianjiang_rules.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const NativeAvatarRoster := preload("res://content/pc_hero_batch01.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Country := preload("res://content/country_catalog.gd")
const CountryArt := preload("res://presentation/original_pc/country/country_art.gd")
const COUNTRY_PICKER := "res://presentation/original_pc/country/country_picker.gd"
const DianjiangPicker := preload("res://presentation/liuli/dianjiang_picker.gd")
const BattleAudio := preload("res://presentation/battle/battle_audio.gd")
const Voice := preload("res://appearance/voice_library.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const Chrome := preload("res://appearance/ui_theme_library.gd")
const Art := preload("res://appearance/skin_library.gd")
const Assets := preload("res://appearance/local_resources.gd")
const PackRepository := preload("res://application/data_pack_repository.gd")
const ORIGINAL_PC_TRAY := "res://presentation/original_pc/menu/ingame_tray.gd"
const ORIGINAL_PC_RESULT := "res://presentation/original_pc/result/result_panel.tscn"
const ORIGINAL_PC_TABLE := "res://presentation/original_pc/table/table.gd"
# Stage these closures on the main thread, after their textures/fonts arrive.
# The first two break up the largest synchronous dependency (source seats).
const SOURCE_ENTRY_RESOURCES := [
	"res://presentation/original_pc/hud/hud_art.gd",
	"res://presentation/original_pc/player_panel.gd",
	"res://presentation/original_pc/table/seat.tscn",
	"res://presentation/original_pc/hand/hand_row.gd",
	"res://presentation/original_pc/hand/decision_button.gd",
	"res://presentation/original_pc/sha/sha_effect.tscn",
	"res://presentation/original_pc/sha/shan_effect.tscn",
	"res://presentation/original_pc/table/played_stack.gd",
	ORIGINAL_PC_TABLE,
]
const SOURCE_ENTRY_YIELD_AFTER_USEC := 10000
# These exact resources are referenced by the candidate's preloaded frame,
# portrait and card scenes. Stage the binaries, never the GDScript parser,
# through the existing scoped loader during picker entry.
const ORIGINAL_PC_ENTRY_ART := [
	"original_pc/player/wenq.ttf", "original_pc/player/cardleft.fnt",
	"original_pc/player/portrait_2.png", "original_pc/player/portrait_3.png",
	"original_pc/live/zhaoyun.png", "original_pc/live/huangyueying.png",
	"original_pc/live/ganning.png", "original_pc/live/caocao.png",
	"original_pc/hand/hand_atlas.png",
	"original_pc/hud/hud_atlas.png", "original_pc/hud/cardstack.fnt",
	"original_pc/board_hud/board_atlas.png", "original_pc/played/caption.png",
	"original_pc/played/shan-a.png", "original_pc/played/shan-b.png",
	"original_pc/played/card_2_1.mp3", "original_pc/played/card_2_2.mp3",
	"original_pc/player/portrait_default.png", "original_pc/player/game_player_frm_bg.png",
	"original_pc/player/game_name_newbg.png", "original_pc/player/game_hccnt_bg.png",
	"original_pc/player/chara_face_frame_unknow.png", "original_pc/player/chara_face_frame_wei.png",
	"original_pc/player/chara_face_frame_shu.png", "original_pc/player/chara_face_frame_wu.png",
	"original_pc/player/chara_face_frame_qun.png", "original_pc/player/chara_face_frame_shen.png",
	"original_pc/player/chara_face_frame_mo.png",
	"original_pc/player/game_figure_unknow.png", "original_pc/player/game_figure_zhu.png",
	"original_pc/player/game_figure_zhong.png", "original_pc/player/game_figure_fan.png",
	"original_pc/player/game_figure_nei.png",
	"original_pc/player/game_blood_gray.png", "original_pc/player/game_blood_green.png",
	"original_pc/player/game_blood_yellow.png", "original_pc/player/game_blood_red.png",
	"original_pc/player/dead_zhu.png", "original_pc/player/dead_zhong.png",
	"original_pc/player/dead_fan.png", "original_pc/player/dead_nei.png",
]
const SOURCE_PICKER_UI := [
	"picker.dialog", "button.primary", "button.pick", "button.pick_active", "button.replace_candidate",
	"hero.PickFrame", "hero.TurnTag.Backing", "hero.hand_counter", "hero.rank_frame",
	"role.cai", "defeat.player", "hp.1", "hp.2", "hp.3", "hp.4",
	"arena.SortHand", "arena.MatchHistory", "arena.ResponseBand",
]
## The measured first-use textures, not the skin library or later overlays.
const ENTRY_UI := [
	"arena.HandCounterPlate", "arena.RoleRibbon", "arena.DeckView", "arena.ChatCorner",
	"arena.MenuPlate", "arena.RoundClockArt", "button.confirm",
	"faction.preview.wei", "faction.preview.shu", "faction.preview.wu",
	"font.handsha_hud",
]
const ENTRY_HERO_LIMIT := 6 # Five identity candidates and the replacement slot.

# A run-local candidate switch; it is not a preference or a new session host.
@export var use_original_pc_menu := false
@export var use_original_pc_result := false
@export var use_original_pc_table := false
@export var use_original_pc_identity_deck := false
@export var use_original_pc_harvest := false
@export var use_original_pc_taoyuan := false
@export var use_original_pc_delayed := false
@export var use_original_pc_supply := false
@export var use_original_pc_lightning := false
@export var use_original_pc_snatch := false
@export var use_original_pc_collateral := false
@export var use_original_pc_fire_attack := false
@export var use_original_pc_chain := false
@export var use_original_pc_elemental_sha := false
@export var use_original_pc_wine := false
@export var use_original_pc_military := false
@export var use_original_pc_military_modes := false
@export var use_original_pc_skills := false
@export var use_original_pc_card_rules := false
@export var use_original_pc_packs := false
@export var original_pc_card_lab := ""
var pack_store_path := PackRepository.ROOT

var _page := ""
var _rule_mode := "identity"
var _country_ruleset := Country.CLASSIC
var _country_deputy := ""
var _duel_opponent := ""
var _duel_first := true
var _reference_seed := -1
var _display: DisplaySurface
var _window_display: DisplayController
var _settings_page: SettingsPage
var _preview_seq := 0
var _battle_audio: BattleAudio
var _entry_ticket := 0
var _entry_art: Dictionary = {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			var n := arg.trim_prefix("--seed=").to_int()
			if n >= 1 and n <= Rng.STATE_COUNT:
				_reference_seed = n
	_display = DisplaySurface.new()
	_display.name = "DisplaySurface"
	U.fit(_display, self)
	_display.geometry_changed.connect(_sync_settings)
	super._ready()
	_session.pc_identity_aoe = use_original_pc_table and use_original_pc_identity_deck
	_session.pc_identity_harvest = _session.pc_identity_aoe and use_original_pc_harvest
	_session.pc_identity_taoyuan = _session.pc_identity_harvest and use_original_pc_taoyuan
	_session.pc_identity_delayed = _session.pc_identity_taoyuan and use_original_pc_delayed
	_session.pc_identity_supply = _session.pc_identity_delayed and use_original_pc_supply
	_session.pc_identity_lightning = _session.pc_identity_supply and use_original_pc_lightning
	_session.pc_identity_snatch = _session.pc_identity_lightning and use_original_pc_snatch
	_session.pc_identity_collateral = _session.pc_identity_snatch and use_original_pc_collateral
	_session.pc_identity_fire_attack = _session.pc_identity_collateral and use_original_pc_fire_attack
	_session.pc_identity_chain = _session.pc_identity_fire_attack and use_original_pc_chain
	_session.pc_identity_elemental_sha = _session.pc_identity_chain and use_original_pc_elemental_sha
	_session.pc_identity_wine = _session.pc_identity_elemental_sha and use_original_pc_wine
	_session.pc_identity_military = _session.pc_identity_wine and use_original_pc_military
	_session.pc_identity_skills = _session.pc_identity_military and use_original_pc_skills
	_session.pc_identity_card_rules = _session.pc_identity_skills and use_original_pc_card_rules
	if _session.pc_identity_card_rules and C.is_card_lab(original_pc_card_lab):
		_session.card_lab = original_pc_card_lab
	if _session.pc_identity_card_rules and use_original_pc_packs and _session.card_lab.is_empty():
		_session.pack_repository = PackRepository.new(pack_store_path)
	S.bind(self)
	Prefs.live().theme_changed.connect(_refresh_theme)
	if _window_display == null:
		_window_display = DisplayController.new()
		_window_display.name = "DisplayController"
		add_child(_window_display)
	_window_display.display_changed.connect(_sync_settings)
	_exit_dialog.visibility_changed.connect(_sync_exit_dialog_input)
	_battle_audio = BattleAudio.new()
	_battle_audio.name = "BattleAudio"
	_battle_audio.music = _bgm
	_battle_audio.voice = _cue
	add_child(_battle_audio)
	_session.cue_requested.disconnect(_play_cue)
	_session.presentation_events.connect(_present_events)
	name = "LiuliRebuild"


func _refresh_theme() -> void:
	S.bind(self)
	for panel in _screen.get_children():
		if panel.has_method("refresh_theme"):
			panel.refresh_theme()


func _reset_screen() -> void:
	var next := Control.new()
	U.fit(next, _display.canvas)
	_replace_screen(next)


func _replace_screen(next: Control) -> void:
	if _screen != null:
		_screen.get_parent().remove_child(_screen)
		_screen.queue_free()
	_screen = next
	_screen.name = "Screen"
	_screen.show()
	_table = null


func _add_settings_entry(page: Control, anchor_y: float) -> void:
	var button := S.button("设置", "OpenSettings", "button.secondary", Vector2(108, 46))
	page.add_child(button)
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = anchor_y
	button.anchor_bottom = anchor_y
	button.offset_left = -133
	button.offset_right = -25
	button.offset_top = -72
	button.offset_bottom = -26
	button.pressed.connect(_show_settings)


func _show_settings() -> void:
	_open_menu("options")


func _open_menu(tab: String, section := "") -> void:
	if _settings_page != null:
		return
	get_viewport().gui_release_focus()
	if _table != null:
		_table.set_settings_open(true)
	_display.canvas.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_display.canvas.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_settings_page = MENU.instantiate() as SettingsPage
	_settings_page.pack_repository = _session.pack_repository
	_settings_page.source_table_options = use_original_pc_table
	_settings_page.country_available = _country_available()
	_settings_page.military_available = _military_available()
	if use_original_pc_table:
		_settings_page.z_index = 24 # Above candidate-local hand/overlay layers.
	_settings_page.initial_tab = tab
	_settings_page.initial_section = section
	_settings_page.initial_mode = _rule_mode
	_settings_page.safe_area = _display.safe_rect
	var view: Dictionary = _session.current_view()
	if not view.is_empty():
		_settings_page.set_preview_hero(view.players[0].hero)
	_settings_page.voice_preview_requested.connect(_preview_voice)
	_settings_page.close_requested.connect(_close_settings)
	_settings_page.start_requested.connect(_request_new_match)
	_settings_page.speed_requested.connect(_change_speed_from_settings)
	_settings_page.sound_requested.connect(_change_sound_from_settings)
	_settings_page.state_changed.connect(_sync_settings)
	_settings_page.menu_sound_requested.connect(_battle_audio.play_menu)
	if _table == null:
		_battle_audio.play_menu("caidan")
	U.fit(_settings_page, self)
	_sync_settings()


func _close_settings() -> void:
	if _settings_page == null:
		return
	_entry_ticket += 1
	remove_child(_settings_page)
	_settings_page.queue_free()
	_settings_page = null
	_display.canvas.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_display.canvas.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if _table != null:
		_table.set_settings_open(false)


func _change_speed_from_settings() -> void:
	_session.set_fast(not _session.fast)
	if _table != null:
		_table.apply_view(_session.current_view())
	_sync_settings()


func _change_sound_from_settings() -> void:
	_toggle_audio()
	_sync_settings()


func _sync_settings() -> void:
	if _settings_page != null and _settings_page.is_node_ready():
		_settings_page.safe_area = _display.safe_rect
		_settings_page.arrange()
		_settings_page.sync(_session.fast, _sound_enabled, _display.device_status())
		_settings_page.sync_window_options(_window_display.choices())


func _country_available() -> bool:
	return use_original_pc_table and use_original_pc_result and use_original_pc_card_rules and original_pc_card_lab.is_empty()


func _military_available() -> bool:
	return use_original_pc_military_modes and _country_available() and not use_original_pc_packs


func _show_picker() -> void:
	if _page.is_empty():
		_show_title()
		return
	_stop_preview()
	_page = "picker"
	if _rule_mode==Supreme.ID:
		_show_modes();return
	if _rule_mode == Duel.ID:
		_build_duel_picker(_screen)
	elif _rule_mode == Country.ID:
		_build_country_picker(_screen)
	else:
		_build_identity_picker(_screen, _build_picker_backdrop(_screen, {}, _rule_mode), _rule_mode)


func _build_duel_picker(target: Control) -> void:
	var duel := DianjiangPicker.new()
	duel.name = "DianjiangPicker"
	duel.has_replay = _session.has_replay(Duel.ID)
	duel.chosen.connect(_start_dianjiang)
	duel.back_requested.connect(_show_modes)
	duel.replay_requested.connect(_open_replay)
	U.fit(duel, target)


func _build_country_picker(target: Control) -> void:
	var picker: Control = (load(COUNTRY_PICKER) as Script).new()
	picker.name = "CountryPicker"
	picker.initial_ruleset = _country_ruleset
	picker.replay_exists = func(ruleset: String) -> bool: return _session.has_replay(Country.ID, ruleset)
	picker.chosen.connect(_start_country_from_picker)
	picker.replay_requested.connect(_open_country_replay)
	picker.back_requested.connect(_show_modes)
	U.fit(picker, target)


func _build_picker_backdrop(target: Control, prepared := {}, mode := "identity") -> Control:
	var backdrop := _create_arena(prepared, _identity_capacity(mode))
	if Army.MODES.has(mode):
		backdrop.military_preview_mode = mode
	backdrop.name = "PickerBackdrop"
	U.fit(backdrop, target)
	return backdrop


func _identity_capacity(mode: String) -> int:
	if mode==Supreme.ID:return 2
	return Army.seat_count(mode) if Army.MODES.has(mode) else 4


func _build_identity_picker(target: Control, backdrop: Control, mode := "identity") -> void:
	var select := PICKER.instantiate()
	select.base_seed = _reference_seed if _reference_seed > 0 else _seed
	select.identity_mode = mode
	select.replay_available = _session.has_replay(mode)
	select.hero_pool = C.identity_heroes(_session.pc_identity_skills)
	if Army.MODES.has(mode):
		select.hero_pool = select.hero_pool.duplicate()
		for id: int in [56,480]:
			var key := NativeAvatarRoster.key(id)
			var profile := NativeAvatarRoster.profile(key)
			profile.desc = "按移动版参考将池获得化身" if id==56 else "化身；可在军争开始设置中启用全扩自由选择"
			select.hero_pool.append(key)
			select.pack_profiles[key] = profile
			var portrait := Assets.get_local("original_pc/native_roster/portrait_%d.png"%id) as Texture2D
			if portrait != null: select.pack_portraits[key] = portrait
	if _session.pack_repository != null:
		var catalog := _session.pack_repository.enabled_catalog()
		_session.next_pack_catalog = catalog
		var added: Array = catalog.heroes.keys()
		added.sort()
		select.hero_pool.append_array(added)
		select.pack_profiles.merge(catalog.heroes)
		select.pack_portraits.merge(_pack_portraits(catalog.packages, added))
	select.preview_role_changed.connect(backdrop.prepare_picker)
	select.back_requested.connect(_show_modes)
	select.hero_chosen.connect(_start_identity_from_picker)
	select.replay_requested.connect(_open_replay)
	U.fit(select, target)


func _show_title() -> void:
	_entry_art.clear()
	_stop_preview()
	_page = "title"
	var screen := TITLE.instantiate()
	U.fit(screen, _screen)
	screen.get_node("OfflineMode").pressed.connect(_show_modes)
	screen.get_node("StartOffline").pressed.connect(_show_modes)
	_add_settings_entry(screen, 0.96)


func _show_modes() -> void:
	if _page != "title":
		_show_title()
	_open_menu("start")


func _request_new_match(id: String) -> void:
	var view: Dictionary = _session.current_view()
	if view.is_empty() or view.replay or not view.winner.is_empty():
		_start_from_menu(id)
		return
	var dialog := ConfirmationDialog.new()
	dialog.name = "ConfirmNewMatch"
	dialog.title = "离开当前牌局？"
	dialog.dialog_text = "开始另一局会离开当前对局；未结算对局不会生成录像。"
	dialog.ok_button_text = "离开并选将"
	dialog.cancel_button_text = "继续当前对局"
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		dialog.queue_free()
		_start_from_menu(id))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(454, 140))


func _start_from_menu(id: String) -> void:
	if (id == Country.ID and not _country_available()) or (Army.MODES.has(id) and not _military_available()):
		return
	if id==Supreme.ID:
		if not _military_available():return
		if _settings_page!=null:_close_settings()
		_rule_mode=id
		_start_match(_reference_seed if _reference_seed>0 else _fresh_seed(),Supreme.TOKEN)
		return
	if _settings_page == null:
		_select_mode(id)
		return
	_entry_ticket += 1
	_settings_page.set_preparing(true)
	var paths := PackedStringArray([Assets.path_for(preload("res://presentation/liuli/archived_materials.gd").TABLETOP)])
	var prefs := Prefs.live()
	for slot: String in ENTRY_UI:
		if use_original_pc_table and slot in ["button.confirm", "arena.HandCounterPlate", "arena.DeckView"]:
			continue
		paths.append(Chrome.asset_path(slot, prefs.ui_theme))
	if use_original_pc_table:
		for slot: String in SOURCE_PICKER_UI:
			paths.append(Chrome.asset_path(slot, prefs.ui_theme))
		for relative: String in ORIGINAL_PC_ENTRY_ART:
			paths.append(Assets.path_for(relative))
	if id == Country.ID:
		var roster: Array = Country.Practice.available(_country_ruleset) if Country.is_standard(_country_ruleset) else []
		for pair: Array in Country.pairs(_country_ruleset):
			roster.append_array(pair)
		paths.append_array(CountryArt.preview_paths(roster))
	else:
		var roster := C.identity_heroes(_session.pc_identity_skills and (id == "identity" or Army.MODES.has(id)))
		for hero: String in roster.slice(0, roster.size() if _session.pc_identity_skills else ENTRY_HERO_LIMIT):
			paths.append(Art.portrait_path(hero, prefs.skin_for(hero)))
	if use_original_pc_table:
		var delivered: Array[Dictionary] = []
		Loads.live().prepare(paths, delivered.append)
		_prepare_source_picker(delivered, _entry_ticket, id)
	else:
		Loads.live().prepare(paths, _finish_picker_entry.bind(_entry_ticket, id))


func _prepare_source_picker(delivered: Array[Dictionary], ticket: int, id: String) -> void:
	# Leave the input dispatch; do not compile anything on the title or
	# inside the Start signal. While the art is in flight, stage the menu.
	await get_tree().process_frame
	if not _picker_entry_current(ticket):
		return
	var candidate := {}
	if use_original_pc_menu:
		candidate[ORIGINAL_PC_TRAY] = load(ORIGINAL_PC_TRAY)
		await get_tree().process_frame
		if not _picker_entry_current(ticket):
			return
	while delivered.is_empty():
		await get_tree().process_frame
		if not _picker_entry_current(ticket):
			return
	var paths: Array = SOURCE_ENTRY_RESOURCES.duplicate()
	if use_original_pc_result:
		paths.append(ORIGINAL_PC_RESULT)
	# Yield after a measured chunk, not after every tiny dependency. The
	# parser and scene loads remain on the main thread in this engine beta.
	var chunk := Time.get_ticks_usec()
	for path: String in paths:
		candidate[path] = load(path)
		if Time.get_ticks_usec() - chunk >= SOURCE_ENTRY_YIELD_AFTER_USEC:
			await get_tree().process_frame
			if not _picker_entry_current(ticket):
				return
			chunk = Time.get_ticks_usec()
	_mount_picker_entry(delivered[0], ticket, id, candidate)


func _finish_picker_entry(art: Dictionary, ticket: int, id: String) -> void:
	# Give the menu a frame for feedback even if the requests were already cached.
	await get_tree().process_frame
	if _picker_entry_current(ticket):
		_mount_picker_entry(art, ticket, id, {})


func _mount_picker_entry(art: Dictionary, ticket: int, id: String, candidate: Dictionary) -> void:
	var prepared := Control.new()
	prepared.name = "PreparingPicker"
	prepared.hide()
	U.fit(prepared, _display.canvas)
	if id == Duel.ID:
		_build_duel_picker(prepared)
	elif id == Country.ID:
		_build_country_picker(prepared)
	else:
		var backdrop := _build_picker_backdrop(prepared, candidate, id)
		# Assemble the table and the candidates on separate frames, behind the menu.
		await get_tree().process_frame
		if not _picker_entry_current(ticket):
			prepared.queue_free()
			return
		_build_identity_picker(prepared, backdrop, id)
	_entry_art = art
	# Point-pick duels don't show a backstage arena. Keep these same
	# resources alive through confirmation rather than recompiling them.
	_entry_art.merge(candidate)
	_close_settings()
	_stop_preview(prepared)
	_rule_mode = id
	_page = "picker"


func _picker_entry_current(ticket: int) -> bool:
	return ticket == _entry_ticket and _settings_page != null and _settings_page.preparing


func _select_mode(id: String) -> void:
	_rule_mode = id
	_show_picker()


func _start_dianjiang(hero: String, opponent: String, goes_first: bool) -> void:
	_duel_opponent = opponent
	_duel_first = goes_first
	_start_match(_reference_seed if _reference_seed > 0 else _fresh_seed(), hero)


func _start_country_from_picker(ruleset: String, hero: String, deputy: String) -> void:
	if _page != "picker" or _rule_mode != Country.ID or not Country.OPTIONS.has(ruleset):
		return
	_country_ruleset = ruleset
	_country_deputy = deputy
	_start_match(_reference_seed if _reference_seed > 0 else _fresh_seed(), hero)


func _open_country_replay(ruleset: String) -> void:
	if _page == "picker" and _rule_mode == Country.ID and Country.OPTIONS.has(ruleset):
		_country_ruleset = ruleset
		_open_replay()


func _start_identity_from_picker(seed_value: int, hero: String) -> void:
	_start_match(seed_value, hero, Prefs.live().identity_opening_redraw)


func _start_match(seed_value: int, hero: String, opening_redraw := "disabled") -> void:
	if _rule_mode==Supreme.ID:
		_new_table()
		if _session.start_native_1v1(seed_value):_start_music()
		else:_show_modes();_notify("无法启动至尊 1V1。")
		_entry_art.clear();return
	if Army.MODES.has(_rule_mode):
		_new_table()
		if _session.start_military_identity(seed_value, hero, _rule_mode, Prefs.live().jie_avatar_full):
			_start_music()
		else:
			_show_picker()
			_notify("无法启动当前军争配置。")
		_entry_art.clear()
		return
	if _rule_mode == Country.ID:
		_new_table()
		if _session.start_country(seed_value, hero, _country_ruleset, _country_deputy):
			_start_music()
		else:
			_show_picker()
			_notify("无法启动当前国战配置。")
		_entry_art.clear()
		return
	if _rule_mode != Duel.ID:
		super._start_match(seed_value, hero, opening_redraw)
		_entry_art.clear()
		return
	_new_table()
	if not _session.start_dianjiang(seed_value, hero, _duel_opponent, _duel_first):
		_show_picker()
		_notify("无法启动点将单挑。")
	else:
		_start_music()
	_entry_art.clear()


func _pack_portraits(refs: Array, ids: Array) -> Dictionary[String, Texture2D]:
	var images := _session.pack_repository.image_textures(refs)
	for id: String in ids:
		if not images.has(id):
			images[id] = Assets.get_local("original_pc/player/portrait_default.png") as Texture2D
	return images


func _session_changed(view: Dictionary) -> void:
	if _table != null and view.has("packs") and _session.pack_repository != null and not _table.has_meta("pack_visuals"):
		var subjects: Array = []
		for p: Dictionary in view.players:
			if p.has("profile"):
				subjects.append(p.hero)
		if not subjects.is_empty():
			var images := _pack_portraits(view.packs, subjects)
			for i in view.players.size():
				var id: String = view.players[i].hero
				if images.has(id):
					_table._layout_seats[i].portrait_overrides[id] = images[id]
		_table.set_meta("pack_visuals", true)
	super._session_changed(view)
	_battle_audio.sync_hit_transport(view)
	if view.has("country_fierce"):
		var intro: bool = _table != null and _table.has_method("country_fierce_intro_running") and _table.country_fierce_intro_running()
		_battle_audio.sync_country_fierce(view.country_fierce, view.winner.is_empty() and (not view.replay or view.playing), intro)


func _start_music() -> void:
	super._start_music()
	# Stream pause only applies to already-started playback.
	_bgm.stream_paused = Prefs.live().audio_level("music") == 0


func _open_replay() -> void:
	_bgm.stop()
	_new_table()
	var error := _session.start_last_replay(_rule_mode, _country_ruleset)
	_entry_art.clear()
	if not error.is_empty():
		_show_picker()
		_notify(error)


func _new_table() -> void:
	_battle_audio.stop_battle()
	_battle_audio.reset_country_fierce()
	# The identity picker already owns the exact empty arena; promote it instead
	# of rebuilding its seat nodes, chrome and layout on the confirmation click.
	var arena := _screen.get_node_or_null("PickerBackdrop") as Control if _page == "picker" else null
	if arena == null:
		_reset_screen()
		arena = _create_arena(_entry_art, Country.seat_count(_country_ruleset) if _rule_mode == Country.ID else _identity_capacity(_rule_mode))
	else:
		for overlay in _screen.get_children():
			if overlay != arena:
				_screen.remove_child(overlay)
				overlay.queue_free()
	_background.hide()
	_shade.hide()
	_page = "arena"
	if not use_original_pc_table:
		arena.retain_confirm(_entry_art.get(Chrome.asset_path("button.confirm", Prefs.live().ui_theme)) as Texture2D)
	arena.replay_open_requested.connect(_open_replay)
	arena.settings_requested.connect(_show_settings)
	arena.shortcut_requested.connect(_route_shortcut)
	arena.menu_sound_requested.connect(_battle_audio.play_menu)
	if arena.has_signal("local_hand_pick"):
		arena.connect("local_hand_pick",_battle_audio.preview_hand_card)
	if arena.has_signal("source_dynamic_skin_cue"):
		arena.connect("source_dynamic_skin_cue", _battle_audio.play_dynamic_skin_effect)
		arena.connect("source_dynamic_skin_canceled", _battle_audio.stop_dynamic_skin_effect)
	_mount_table(arena)
	if arena.has_signal("country_fierce_intro_finished"):
		arena.connect("country_fierce_intro_finished", _battle_audio.finish_country_fierce_intro)


func _create_arena(prepared := {}, seats := 4) -> Control:
	var arena:Control
	if use_original_pc_table:
		arena=(load("res://presentation/original_pc/table/arena.tscn") as PackedScene).instantiate()
		arena.assemble(seats)
	else:
		arena=ARENA.instantiate()
	if use_original_pc_menu:
		var tray := prepared.get(ORIGINAL_PC_TRAY) as Script
		if tray == null:
			tray = load(ORIGINAL_PC_TRAY) as Script
		if tray != null and tray.can_instantiate():
			arena.original_pc_menu = tray.new()
	if use_original_pc_result:
		var panel := prepared.get(ORIGINAL_PC_RESULT) as PackedScene
		if panel == null:
			panel = load(ORIGINAL_PC_RESULT) as PackedScene
		if panel != null:
			arena.install_original_pc_result(panel.instantiate())
	return arena


func _route_shortcut(action: String) -> void:
	match action:
		"options": _open_menu("options")
		"sound": _open_menu("options", "sound")
		"spine": _open_menu("extension", "dynamic")
		"restart": _confirm_round_restart()


func _sync_exit_dialog_input() -> void:
	if is_instance_valid(_table) and _table.is_inside_tree():
		_table.set_exit_dialog_open(_exit_dialog.visible)


func _confirm_round_restart() -> void:
	var view: Dictionary = _session.current_view()
	if view.is_empty() or view.replay or get_node_or_null("ConfirmRoundRestart") != null:
		return
	var dialog := ConfirmationDialog.new()
	dialog.name = "ConfirmRoundRestart"
	dialog.title = "重来"
	dialog.dialog_text = "以同样的开局种子和武将重来？未结算对局不会写入录像。"
	dialog.ok_button_text = "重开本局"
	dialog.cancel_button_text = "继续对局"
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		dialog.queue_free()
		_start_match(int(view.seed), view.players[0].hero, String(view.get("opening_redraw", "disabled"))))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(472, 142))


func _stop_preview(prepared: Control = null) -> void:
	_session.stop()
	_bgm.stop()
	if _battle_audio != null:
		_battle_audio.stop_battle()
		_battle_audio.reset_country_fierce()
	else:
		_cue.stop()
	if prepared == null:
		_reset_screen()
	else:
		_replace_screen(prepared)
	_background.hide()
	_shade.hide()

func _notify(message: String) -> void:
	if _table != null:
		_table.show_error(message)
		return
	var dialog := AcceptDialog.new()
	dialog.title = "提示"
	dialog.dialog_text = message
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(340, 120))


func _preview_voice(hero: String) -> void:
	var stream := Voice.skill(hero, Voice.skill_id(hero), Prefs.live().skin_for(hero), Prefs.live().skin_voices, _preview_seq)
	_preview_seq += 1
	_battle_audio.preview_voice(stream)


func _present_events(events: Array[Dictionary], view: Dictionary) -> void:
	if view.replay and view.replay_index == 0:
		return
	var finish_sound := ""
	if _table != null:
		_table.show_battle_events(events, view.fast)
		finish_sound = _table.finish_sound_path()
		if view.get("country_fierce", false) and _table.has_method("country_fierce_arrived") and _table.country_fierce_arrived():
			if events.any(func(event: Dictionary) -> bool: return event.kind == "gz_fierce"):
				_battle_audio.play_country_fierce_entry()
	_battle_audio.present(events, view, finish_sound, _table != null and _table.use_original_pc_card_cues(),
		_table != null and _table.delay_original_pc_finish_cue())


func _toggle_audio() -> void:
	super._toggle_audio()
	_battle_audio.set_enabled(_sound_enabled)
