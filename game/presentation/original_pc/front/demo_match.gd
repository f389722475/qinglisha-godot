extends Control
## Production local match host: no Liuli bootstrap, picker, arena scene, effects or theme.
signal home_requested(ask: bool)
signal panel_requested(tab: String)
signal restart_requested
signal game_finished
const HulaoRoles := preload("res://presentation/original_pc/hud/hulao_roles.gd")
const Mid := preload("res://content/pc_midautumn_cards.gd")
const Variants := preload("res://content/pc_card_variants.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Country := preload("res://content/country_catalog.gd")
const SanJun := preload("res://content/pc_event_cards.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Surface := preload("res://presentation/display_surface.gd")
const Board := preload("res://presentation/original_pc/table/arena.tscn")
const Tray := preload("res://presentation/original_pc/menu/ingame_tray.gd")
const Result := preload("res://presentation/original_pc/result/result_panel.tscn")
const MilitaryPicker := preload("res://presentation/original_pc/front/military_picker.gd")
const ArmyPrepare := preload("res://presentation/original_pc/front/army_prepare.gd")
const LordOpening := preload("res://rules/army_lord_first.gd")
const ArmyCountryChoice := preload("res://presentation/original_pc/front/army_country_choice.gd")
const ArmyStage := preload("res://presentation/original_pc/front/army_opening_stage.gd")
const ArmyHeader := preload("res://presentation/original_pc/front/army_opening_header.gd")
const CountryPicker := preload("res://presentation/original_pc/country/country_picker.gd")
const BattleAudio := preload("res://presentation/battle/battle_audio.gd")
const ReplayPlayer := preload("res://presentation/original_pc/menu/replay_player.gd")
const Assets := preload("res://appearance/local_resources.gd")

var demo_active:=false
var _counted:=false
var _page:=""
var _rule_mode:=""
var _country_ruleset:=Country.QUN
var _seed:=1
var _army_opening: Dictionary = {}
var _sound_enabled:=true
var _session:=Session.new()
var _display:=Surface.new()
var _window_display: Node # The lobby alone owns the window controller.
var _screen: Control
var _table: Control
var _replay_player: ReplayPlayer
var _bgm:=AudioStreamPlayer.new()
var _cue:=AudioStreamPlayer.new()
var _battle_audio:=BattleAudio.new()

func _ready()->void:
	_display.retail_pc=true
	add_child(_display);_display.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_session.name="MatchSession";add_child(_session);_session.changed.connect(_session_changed)
	Prefs.live().battle_speed_changed.connect(_apply_live_pace)
	_apply_live_pace()
	_session.settlement_motion_pending = _pending_card_settlement
	_session.presentation_events.connect(_present_events);_session.storage_error.connect(_notify)
	_bgm.name="Music";_cue.name="Voice";add_child(_bgm);add_child(_cue)
	var raw:=Assets.get_local("original_pc/board_ambience/ingame.mp3") as AudioStreamMP3
	if raw!=null:
		var local:=raw.duplicate() as AudioStreamMP3;local.loop=true;_bgm.stream=local
	_battle_audio.name="BattleAudio";_battle_audio.music=_bgm;_battle_audio.voice=_cue;add_child(_battle_audio)
	_session.local_pc_play_seconds=Session.DEMO_PLAY_SECONDS

func _apply_live_pace() -> void:
	_session.set_live_pace(Prefs.live().battle_speed)


func _pending_card_settlement() -> bool:
	if not is_instance_valid(_table) or not _table.is_inside_tree():
		return false
	# The optional speed limit also waits for retirement, but never skip
	# the visible transit itself at normal/full motion.
	return _table.public_arrival_pending() or (Prefs.live().settle_with_cards and _table.settlement_motion_pending())


func open_mode(mode:String,profile_root:String,replay:=false, profile_card: Dictionary = {})->bool:
	if mode not in [Army.EIGHT,Country.ID,Supreme.ID,Variants.HULAO_MODE,Mid.MODE,SanJun.YUANSHOU_MODE] or profile_root.is_empty():return false
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(profile_root))!=OK:return false
	_session.country_replay_root=profile_root;_session.military_identity_replay_root=profile_root
	_session.profile_archive_root=profile_root
	demo_active=true;_counted=false;_country_ruleset=Country.QUN;_rule_mode=mode
	_army_opening.clear()
	_seed=randi_range(1,2147483646)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):_seed=clampi(int(arg.trim_prefix("--seed=")),1,2147483646)
	if mode==Supreme.ID:
		if replay:return true
		_new_table()
		if not _session.start_native_1v1(_seed):return false
		_start_music()
	elif mode==SanJun.YUANSHOU_MODE:
		if replay:return true
		_new_table()
		if not _session.start_yuanshou(_seed):return false
		_start_music()
	elif mode in [Variants.HULAO_MODE,Mid.MODE]:
		if replay:return true
		_new_table()
		var ok := _session.start_hulao_practice(_seed) if mode==Variants.HULAO_MODE else _session.start_midautumn_practice(_seed)
		if not ok:return false
		_start_music()
	elif mode==Army.EIGHT:_show_army_prepare(profile_card)
	else:_show_picker()
	return true

func _show_army_prepare(profile_card: Dictionary = {})->void:
	_page="prepare"
	var wait:=ArmyPrepare.new()
	wait.name="ArmyPrepare"
	wait.local_profile_card = profile_card
	wait.seat_count=Army.seat_count(Army.EIGHT)
	wait.canceled.connect(func()->void:
		if _page=="prepare" and _screen==wait:home_requested.emit(false))
	wait.prepared.connect(func()->void:
		if _page=="prepare" and _screen==wait:_show_army_identity())
	_replace(wait)

func _replace(page:Control)->void:
	_table=null;_replay_player=null
	if is_instance_valid(_screen):
		_screen.get_parent().remove_child(_screen);_screen.queue_free()
	_screen=page;_display.canvas.add_child(page);page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _show_army_identity() -> void:
	_army_opening = LordOpening.public_opening(_seed)
	_page = "army_identity"
	var stage := _opening_stage("identity")
	stage.identity_ms = 1250 if Prefs.live().motion=="full" else 660
	stage.finished.connect(func(_skin: String)->void:
		if _page=="army_identity" and _screen==stage: _show_picker())
	_replace(stage)


func _opening_stage(phase: String) -> ArmyStage:
	var stage := ArmyStage.new()
	stage.name = "ArmyOpening"+phase.capitalize()
	stage.phase = phase
	stage.self_role = str(_army_opening.self_role)
	stage.lord_seat = int(_army_opening.lord_seat)
	stage.canceled.connect(func()->void:
		if _screen==stage: home_requested.emit(false))
	return stage


func _show_picker()->void:
	_page="picker"
	if _rule_mode==Country.ID:
		var picker:=CountryPicker.new();picker.name="CountryPicker";picker.initial_ruleset=_country_ruleset
		picker.replay_exists=func(k:String)->bool:return _session.has_replay(Country.ID,k)
		picker.chosen.connect(_start_country)
		picker.replay_requested.connect(func(k:String)->void:_country_ruleset=k;_open_replay())
		picker.back_requested.connect(func()->void:home_requested.emit(false));_replace(picker)
	else:
		# Offline bots settle the lord as soon as preparation delivers the draft;
		# there is no made-up server waiting timer or unpublished remote roster.
		if _army_opening.is_empty():
			_army_opening = LordOpening.public_opening(_seed)
		var picker:=MilitaryPicker.new();picker.name="MilitaryPicker";picker.seed_value=_seed
		picker.reserved_lord = str(_army_opening.get("lord_hero",""))
		picker.self_role = str(_army_opening.get("self_role",""))
		picker.replay_available=_session.has_replay(Army.EIGHT);picker.chosen.connect(_start_army)
		picker.back_requested.connect(func()->void:home_requested.emit(false));picker.replay_requested.connect(_open_replay);_replace(picker)
		_mount_army_identity_hint(picker)

func _mount_army_identity_hint(picker:Control)->void:
	if _army_opening.is_empty():return
	# Only three public/viewer-scoped fields reach the header.
	var hint := ArmyHeader.new()
	hint.self_role = _army_opening.self_role
	hint.lord_seat = _army_opening.lord_seat
	hint.lord_hero = _army_opening.lord_hero
	picker.add_child(hint)
	hint.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _start_army(hero:String)->void:
	if _page!="picker" or _rule_mode!=Army.EIGHT:return
	if not LordOpening.can_choose_faction(hero):
		_show_army_skin_or_brief(hero, "")
		return
	_page="army_country"
	var choice := ArmyCountryChoice.new()
	choice.name = "ArmyCountryChoice"
	choice.confirmed.connect(func(faction: String) -> void:
		if _page == "army_country" and _screen == choice: _show_army_skin_or_brief(hero, faction))
	_replace(choice)


func _show_army_skin_or_brief(hero: String, faction: String) -> void:
	var equipped: String = Prefs.live().skin_for(hero)
	if ArmyStage.skin_entries(hero).size()<2:
		_show_army_brief(hero,faction,equipped)
		return
	_page = "army_skin"
	var stage := _opening_stage("skin")
	stage.hero = hero
	stage.faction = faction
	stage.skin = equipped
	stage.finished.connect(func(skin: String)->void:
		if _page=="army_skin" and _screen==stage: _show_army_brief(hero,faction,skin))
	_replace(stage)


func _show_army_brief(hero: String, faction: String, skin: String) -> void:
	_page = "army_brief"
	var stage := _opening_stage("brief")
	stage.hero = hero
	stage.faction = faction
	stage.skin = skin
	stage.finished.connect(func(_skin: String)->void:
		if _page=="army_brief" and _screen==stage: _enter_army_match(hero,faction,skin))
	_replace(stage)


func _enter_army_match(hero: String, faction: String, skin: String) -> void:
	_new_table()
	if not _session.start_military_identity(_seed, hero, Army.EIGHT,
			Prefs.live().jie_avatar_full, true, faction, Army.LOCAL_OPENING_REDRAW):
		_show_picker();_notify("无法启动当前军争配置。");return
	Prefs.live().choose_skin(hero,skin)
	_start_music()

func _start_country(ruleset:String,hero:String,deputy:String)->void:
	if _page!="picker" or _rule_mode!=Country.ID or not Country.OPTIONS.has(ruleset):return
	_country_ruleset=ruleset;_new_table()
	if not _session.start_country(_seed,hero,ruleset,deputy):
		_show_picker();_notify("无法启动当前国战配置。");return
	_start_music()

func _new_table(replay_controls:=false)->void:
	_battle_audio.stop_battle();_battle_audio.reset_country_fierce()
	_battle_audio.reset_shi_zhouyu_music()
	var arena:=Board.instantiate() as Control
	arena.name="Arena";arena.original_pc_menu=Tray.new();arena.install_original_pc_result(Result.instantiate())
	arena.native_response_assist=true
	var native_player:bool=replay_controls and ResourceLoader.exists(ReplayPlayer.BASE+"playrecord_bg.png")
	var player:ReplayPlayer
	if native_player:
		# The table still owns modal/settlement coverage. RecordPlayer owns
		# gesture visibility and must not be reset by the next replay frame.
		var gate:=Control.new()
		gate.name="NativeReplayControlsGate"
		gate.mouse_filter=MOUSE_FILTER_IGNORE
		gate.z_index=5
		arena.native_replay_controls=gate
		arena.add_child(gate)
		arena.move_child(gate,arena.get_node("Result").get_index())
		player=ReplayPlayer.new()
		player.name="NativeReplayPlayer"
		gate.add_child(player)
	var seat_count := Army.seat_count(Army.EIGHT)
	match _rule_mode:
		Variants.HULAO_MODE: seat_count = Variants.HULAO_ROLES.size()
		Mid.MODE: seat_count = Mid.SEATS
		Country.ID: seat_count = Country.seat_count(_country_ruleset)
		Supreme.ID: seat_count = 2
		SanJun.YUANSHOU_MODE: seat_count = SanJun.YUANSHOU_ROLES.size()
	arena.assemble(seat_count)
	_replace(arena);_table=arena;_page="arena"
	if native_player:
		_replay_player=player
		player.toggle_requested.connect(_session.toggle_playback)
		player.speed_requested.connect(_session.set_replay_speed)
		player.restart_requested.connect(_restart_record)
		var fit:=func()->void:player.relayout(Rect2(Vector2.ZERO,arena.size))
		arena.resized.connect(fit);fit.call()
		player.bind_table_gesture(arena)
	arena.choice_requested.connect(func(id:int,revision:int,choice:String)->void:
		if not _session.local_choice(id,revision,choice):_notify("请求已变化，请重新选择。"))
	arena.yuanshou_focus_requested.connect(_session.set_yuanshou_focus)
	arena.leave_requested.connect(_confirm_leave)
	arena.settings_requested.connect(func()->void:panel_requested.emit("options"))
	arena.shortcut_requested.connect(func(key:String)->void:
		if key=="restart":restart_requested.emit()
		else:panel_requested.emit("extension" if key=="spine" else "options"))
	arena.menu_sound_requested.connect(_battle_audio.play_menu)
	arena.ordered_card_damage.connect(func(event: Dictionary) -> void:
		_battle_audio.present_ordered_card_damage(event, _session.current_view()))
	arena.ordered_death.connect(func(event: Dictionary) -> void:
		_battle_audio.present([event], _session.current_view(), "", true))
	arena.ordered_defense_equip.connect(func(event: Dictionary) -> void:
		_battle_audio.present_ordered_defense_equip(event, _session.current_view()))
	arena.local_hand_pick.connect(_battle_audio.preview_hand_card)
	arena.country_fierce_intro_finished.connect(_battle_audio.finish_country_fierce_intro)
	arena.source_shi_zhouyu_entry.connect(_battle_audio.play_shi_zhouyu_entry)
	arena.source_zhenfeng_cue.connect(_battle_audio.play_shi_taishici_cue)
	arena.source_dynamic_skin_cue.connect(_battle_audio.play_dynamic_skin_effect)
	arena.source_dynamic_skin_canceled.connect(_battle_audio.stop_dynamic_skin_effect)
	arena.speed_requested.connect(func()->void:_session.set_fast(not _session.fast))
	arena.sound_requested.connect(_toggle_sound);arena.set_sound_enabled(_sound_enabled)
	arena.replay_open_requested.connect(_open_replay);arena.replay_toggle_requested.connect(_session.toggle_playback)
	arena.replay_step_requested.connect(_session.step_playback)
	arena.restart_requested.connect(func(_seed_value:int,_hero:String)->void:restart_requested.emit())

func _confirm_leave()->void:
	if _page=="army_country":
		_show_picker()
		return
	home_requested.emit(_page=="arena" and String(_session.current_view().get("winner","")).is_empty())

func open_profile_replay()->String:
	if not demo_active:return "暂无本地录像"
	if _session.current_view().get("replay",false):
		_restart_record()
		return ""
	if not _session.has_replay(_rule_mode,_country_ruleset):return "暂无本地录像"
	_bgm.stop();_new_table(true)
	return _session.start_last_replay(_rule_mode,_country_ruleset)

func open_archived_replay(record:Dictionary,ruleset:String)->String:
	if not demo_active:return "无法打开本地录像。"
	if _rule_mode==Country.ID:
		if not Country.OPTIONS.has(ruleset):return "无效的国战录像规则。"
		_country_ruleset=ruleset
	_bgm.stop();_new_table(true)
	return _session.start_replay_record(record,_rule_mode,_country_ruleset)

func _restart_record()->void:
	if not _session.current_view().get("replay",false):return
	_new_table(true)
	if not _session.restart_replay():_notify("这份录像无法重播。")

func _open_replay()->void:
	var error:=open_profile_replay()
	if not error.is_empty():
		if _rule_mode not in [Variants.HULAO_MODE,Mid.MODE,Supreme.ID,SanJun.YUANSHOU_MODE]:_show_picker()
		_notify(error)

func _notify(words:String)->void:
	if is_instance_valid(_table):_table.show_error(words)
	elif not words.is_empty():push_warning(words)

func _start_music()->void:
	if _sound_enabled and _bgm.stream!=null and not _bgm.playing:_bgm.play()
	_bgm.stream_paused=Prefs.live().audio_level("music")==0

func _toggle_sound()->void:
	_sound_enabled=not _sound_enabled;_battle_audio.set_enabled(_sound_enabled)
	if not _sound_enabled:_bgm.stop();_cue.stop()
	else:
		var view := _session.current_view()
		if String(view.get("winner","")).is_empty() and (not view.get("replay",false) or view.get("playing",false)):
			_start_music()
	if _table!=null:_table.set_sound_enabled(_sound_enabled)

func _session_changed(view:Dictionary)->void:
	if _table==null or view.is_empty():return
	_table.apply_view(view)
	if view.get("mode_id")==Variants.HULAO_MODE:
		for seat in view.players:
			var panel := _table.get_node_or_null("Seat_%d"%int(seat.id)) as Control
			var role := HulaoRoles.role_label(seat.role)
			if panel and not role.is_empty():
				panel.accessibility_name="%s · %s" % [Session.C.player_name(seat),role]
				panel.tooltip_text=panel.tooltip_text.replace(" · 暗置 · "," · %s · "%role)
	_battle_audio.sync_hit_transport(view)
	if is_instance_valid(_replay_player) and view.replay:
		_replay_player.setup(view.playing,view.replay_speed,view.replay_index>=view.replay_size)
	_battle_audio.sync_shi_zhouyu_music(view)
	if not String(view.winner).is_empty():_bgm.stop()
	if view.has("country_fierce"):
		_battle_audio.sync_country_fierce(view.country_fierce,view.winner.is_empty() and (not view.replay or view.playing),_table.country_fierce_intro_running())
	if demo_active and not _counted and not view.replay and not String(view.winner).is_empty():
		_counted=true;game_finished.emit()

func _present_events(events:Array[Dictionary],view:Dictionary)->void:
	if _table==null or (view.replay and view.replay_index==0):return
	_table.show_battle_events(events,view.fast)
	if view.get("country_fierce",false) and _table.country_fierce_arrived() and events.any(func(e:Dictionary)->bool:return e.kind=="gz_fierce"):
		_battle_audio.play_country_fierce_entry()
	_battle_audio.present(events, view, _table.finish_sound_path(), true, _table.delay_original_pc_finish_cue(),
		_table.deferred_card_cue_sequences())
	# Announcements and committed trigger audio start before the handling
	# of the same publication's private movement notification.
	_table.present_hand_moves(events, bool(view.fast))
