extends Node
## Runs AI/replay pacing outside the authoritative rules.

signal changed(view: Dictionary)
signal presentation_events(events: Array[Dictionary], view: Dictionary)
signal cue_requested(cue: String)
signal storage_error(message: String)

const Kernel := preload("res://rules/match_kernel.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Dress := preload("res://rules/pc_native_cuifu_rules.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Archive := preload("res://application/local_replay_archive.gd")
const REPLAY_SPEEDS := [0.5, 1.0, 2.0, 4.0, 8.0]
const Duel := preload("res://rules/dianjiang_rules.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const Army := preload("res://content/pc_military_identity.gd")
const LordFirst := preload("res://rules/army_lord_first.gd")
const Country := preload("res://content/country_catalog.gd")
const C := preload("res://content/identity_catalog.gd")
const Packs := preload("res://application/data_pack_repository.gd")
const SkillInputContracts := preload("res://content/pc_skill_input_contracts.gd")
const DeckOrder := preload("res://content/pc_deck_order.gd")
const SanJun := C.Events
const TargetDraft := preload("res://content/pc_target_draft.gd")
const MAX_REPLAY_BYTES := Archive.MAX_RECORD_BYTES

var yongjian_replay_path := "user://last-identity-pc-yongjian-lab-v1.json"
var special_replay_path := "user://last-identity-pc-special-tricks-lab-v1.json"
var card_lab := ""
var replay_path := "user://last-identity-v1.json"
var pc_identity_replay_path := "user://last-identity-original-pc-v3.json"
var harvest_replay_path := "user://last-identity-original-pc-v4.json"
var taoyuan_replay_path := "user://last-identity-original-pc-v5.json"
var delayed_replay_path := "user://last-identity-original-pc-v6.json"
var supply_replay_path := "user://last-identity-original-pc-v7.json"
var lightning_replay_path := "user://last-identity-original-pc-v8.json"
var snatch_replay_path := "user://last-identity-original-pc-v9.json"
var collateral_replay_path := "user://last-identity-original-pc-v10.json"
var fire_attack_replay_path := "user://last-identity-original-pc-v11.json"
var chain_replay_path := "user://last-identity-original-pc-v12.json"
var elemental_sha_replay_path := "user://last-identity-original-pc-v13.json"
var wine_replay_path := "user://last-identity-original-pc-v14.json"
var military_replay_path := "user://last-identity-original-pc-v15.json"
var skills_replay_path := "user://last-identity-original-pc-v16.json"
var card_rules_replay_path := "user://last-identity-original-pc-v17.json"
var pack_replay_path := "user://last-identity-original-pc-v18.json"
var pack_repository: Packs
var next_pack_catalog: Variant = null
var pc_identity_aoe := false
var pc_identity_harvest := false
var pc_identity_taoyuan := false
var pc_identity_delayed := false
var pc_identity_supply := false
var pc_identity_lightning := false
var pc_identity_snatch := false
var pc_identity_collateral := false
var pc_identity_fire_attack := false
var pc_identity_chain := false
var pc_identity_elemental_sha := false
var pc_identity_wine := false
var pc_identity_military := false
var pc_identity_skills := false
var pc_identity_card_rules := false
var duel_replay_path := "user://last-single-dianjiang-v1.json"
var country_replay_root := "user://"
var military_identity_replay_root := "user://"
var profile_archive_root := ""
var fast := false
var live_ai_interval := 0.37
## Optional client presentation barrier, never called for replay or a human choice.
var settlement_motion_pending: Callable
const MAX_CARD_SETTLE_MS := 850
var _settlement_hold_until := -1

var _kernel: RefCounted
var _timer: Timer
var _timed_kernel: RefCounted
var _timed_request := -1
var _timed_revision := -1
# A real deadline owned by the offline host. Older laboratories/untimed games keep their contract.
const DEMO_PLAY_SECONDS := 30
var local_pc_play_seconds := -1
var _clock_kernel: RefCounted
var _clock_key := ""
var _clock_end := -1
var _clock_duration := 0
var _mode := "idle"
var _rule_mode := "identity"
var _country_ruleset := Country.CLASSIC
var _last_seq := 0
var _cue_context: Dictionary = {}
var _yuanshou_controller := false
var _yuanshou_focus := 0
var _saved := false
var _record: Dictionary = {}
var _cursor := 0
var _playing := false
var _replay_speed := 1.0
var _replay_catalog: Variant


func _ready() -> void:
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_tick)


func start_live(seed_value: int, hero: String, opening_redraw := "disabled") -> bool:
	var next := Kernel.new()
	if not card_lab.is_empty():
		if not next.start_card_lab(seed_value, hero, card_lab):
			return false
		_begin_live(next, "identity")
		return true
	var pack_catalog: Variant = null
	if pack_repository != null:
		pack_catalog = pack_repository.enabled_catalog() if next_pack_catalog == null else next_pack_catalog
	if not next.start_match(seed_value, hero, {}, opening_redraw,
			pc_identity_aoe, pc_identity_harvest, pc_identity_taoyuan, pc_identity_delayed, pc_identity_supply,
			pc_identity_lightning, pc_identity_snatch, pc_identity_collateral, pc_identity_fire_attack,
			pc_identity_chain, pc_identity_elemental_sha, pc_identity_wine, pc_identity_military, pc_identity_skills,
			pc_identity_card_rules, pack_catalog):
		return false
	_begin_live(next, "identity")
	return true


func start_military_identity(seed_value: int, hero: String, mode: String, jie_free := false, lord_first := false,
		god_faction := "", opening_redraw := "disabled") -> bool:
	var next := Kernel.new()
	if not god_faction.is_empty() and not lord_first: return false
	var setup := {"pregame":LordFirst.SCHEME} if lord_first else {}
	if not god_faction.is_empty(): setup.god_faction = god_faction
	if hero in [Kernel.HeroBatch.key(56), Kernel.HeroBatch.key(480)]:
		var policy: String = Kernel.Avatar.Catalog.FREE if hero == Kernel.HeroBatch.key(480) and jie_free else Kernel.Avatar.Catalog.MOBILE
		setup.avatar_policy = policy
		if not next.start_military_hero_batch(seed_value,hero,mode,setup,Kernel.HeroBatch.REVISION_B5_V1,opening_redraw): return false
	elif hero.begins_with("pc_hero_"):
		# A real native general must use the same revision as its skill tables and replay.
		# The kernel rejects unknown keys and 1v1-only identities; never substitute a legacy hero.
		if not next.start_military_hero_batch(seed_value, hero, mode, setup, Kernel.HeroBatch.REVISION_B5_V1, opening_redraw):
			return false
	elif lord_first or opening_redraw != "disabled" or not next.start_military_identity(seed_value, hero, mode):
		return false
	_begin_live(next, mode)
	return true


func start_native_1v1(seed_value:int)->bool:
	var next:=Kernel.new()
	if not next.start_native_1v1(seed_value):return false
	_begin_live(next,Supreme.ID)
	return true

func start_yuanshou(seed_value: int) -> bool:
	var next := Kernel.new()
	if not next.start_card_lab(seed_value, "zhangfei", SanJun.YUANSHOU):
		return false
	_begin_live(next, SanJun.YUANSHOU_MODE, Country.CLASSIC, true)
	return true


func set_yuanshou_focus(seat: int) -> bool:
	if not _yuanshou_controller or _mode != "live" or _kernel == null:
		return false
	if seat == _yuanshou_focus or not _is_local_actor(seat):
		return false
	var projection: Dictionary = _kernel.view_for_yuanshou_player(0, seat)
	if projection.is_empty() or not projection.winner.is_empty() or not projection.players[seat].alive:
		return false
	_yuanshou_focus = seat
	_publish()
	return true


func _is_local_actor(seat: int) -> bool:
	return seat in SanJun.LOCAL_SWITCH_SEATS if _yuanshou_controller else seat == 0


func _actor_view(seat: int) -> Dictionary:
	return _kernel.view_for_yuanshou_player(0, seat) if _yuanshou_controller else _kernel.view_for(seat)


func _ensure_yuanshou_focus() -> void:
	if not _yuanshou_controller:
		return
	var view := _actor_view(_yuanshou_focus)
	if view.players[_yuanshou_focus].alive or not view.winner.is_empty():
		return
	for seat: int in SanJun.LOCAL_SWITCH_SEATS:
		if view.players[seat].alive:
			_yuanshou_focus = seat
			return


func start_hulao_practice(seed_value: int) -> bool:
	var next := Kernel.new()
	if not next.start_card_lab(seed_value, "zhangfei", C.Variants.HULAO):
		return false
	_begin_live(next, C.Variants.HULAO_MODE)
	return true

func start_midautumn_practice(seed_value: int) -> bool:
	var next := Kernel.new()
	if not next.start_card_lab(seed_value, "zhangfei", C.Midautumn.SKILL_RULESET):
		return false
	_begin_live(next, C.Midautumn.MODE)
	return true


func start_dianjiang(seed_value: int, hero: String, opponent: String, goes_first: bool) -> bool:
	var next := Kernel.new()
	if not next.start_dianjiang(seed_value, hero, opponent, goes_first):
		return false
	_begin_live(next, Duel.ID)
	return true


func start_country(seed_value: int, hero: String, ruleset: String, deputy := "") -> bool:
	if not deputy.is_empty() and not Country.is_standard(ruleset):
		return false
	var next := Kernel.new()
	var accepted := false
	match ruleset:
		Country.CLASSIC: accepted = next.start_guozhan(seed_value, hero)
		Country.STANDARD, Country.FIERCE, Country.WEI, Country.WEI_COMPLETE, Country.SHU, Country.WU, Country.QUN: accepted = next.start_country_practice(seed_value, hero, deputy, {}, ruleset)
		C.Shibei.RULESET: accepted = next.start_shibei(seed_value, hero)
		C.Relics.RULESET: accepted = next.start_shibei_relics(seed_value, hero)
		C.Factions.RULESET: accepted = next.start_guozhan_factions(seed_value, hero)
		C.Buchen.RULESET: accepted = next.start_buchen(seed_value, hero)
		Country.JUNWEI: accepted = next.start_junwei(seed_value, hero)
	if not accepted:
		return false
	_begin_live(next, Country.ID, ruleset)
	return true


func _begin_live(next: RefCounted, mode: String, country_ruleset := Country.CLASSIC, yuanshou_controller := false) -> void:
	stop()
	_kernel = next
	_mode = "live"
	_rule_mode = mode
	_country_ruleset = country_ruleset
	_yuanshou_controller = yuanshou_controller
	_yuanshou_focus = SanJun.LOCAL_SWITCH_SEATS[0] if yuanshou_controller else 0
	_publish()
	cue_requested.emit("start")


func _replay_path_for(mode: String, country_ruleset := Country.CLASSIC) -> String:
	if mode == SanJun.YUANSHOU_MODE:
		return military_identity_replay_root.path_join("last-original-pc-yuanshou-v1.json")
	if mode == C.Variants.HULAO_MODE:
		return military_identity_replay_root.path_join(Archive.HULAO_LATEST)
	if mode == C.Midautumn.MODE:
		return military_identity_replay_root.path_join(Archive.MIDAUTUMN_LATEST)
	if mode==Supreme.ID:return military_identity_replay_root.path_join("last-original-pc-supreme-1v1-v1.json")
	if Army.MODES.has(mode):
		return military_identity_replay_root.path_join(Army.MODES[mode].replay)
	if mode == Country.ID:
		var file := String(Country.RECORD_NAMES.get(country_ruleset, ""))
		return country_replay_root.path_join(file) if not file.is_empty() else ""
	if mode == Duel.ID:
		return duel_replay_path
	if card_lab == C.Yongjian.RULESET:
		return yongjian_replay_path
	if card_lab == C.Special.RULESET:
		return special_replay_path
	if pack_repository != null:
		return pack_replay_path
	if pc_identity_card_rules:
		return card_rules_replay_path
	if pc_identity_skills:
		return skills_replay_path
	if pc_identity_military:
		return military_replay_path
	if pc_identity_wine:
		return wine_replay_path
	if pc_identity_elemental_sha:
		return elemental_sha_replay_path
	if pc_identity_chain:
		return chain_replay_path
	if pc_identity_fire_attack:
		return fire_attack_replay_path
	if pc_identity_collateral:
		return collateral_replay_path
	if pc_identity_snatch:
		return snatch_replay_path
	if pc_identity_lightning:
		return lightning_replay_path
	if pc_identity_supply:
		return supply_replay_path
	if pc_identity_delayed:
		return delayed_replay_path
	if pc_identity_taoyuan:
		return taoyuan_replay_path
	if pc_identity_harvest:
		return harvest_replay_path
	return pc_identity_replay_path if pc_identity_aoe else replay_path


func has_replay(mode := "identity", country_ruleset := Country.CLASSIC) -> bool:
	var path := _path_to_read(mode, country_ruleset)
	return not path.is_empty() and FileAccess.file_exists(path)


func _path_to_read(mode: String, country_ruleset := Country.CLASSIC) -> String:
	var path := _replay_path_for(mode, country_ruleset)
	if mode == "identity" and card_lab.is_empty() and not FileAccess.file_exists(path):
		# Ordered by compatibility, not by the probing scene names.
		var fallbacks: Array[String] = []
		if pack_repository != null:
			fallbacks.append(card_rules_replay_path)
		if not fallbacks.is_empty() or pc_identity_card_rules:
			fallbacks.append(skills_replay_path)
		if not fallbacks.is_empty() or pc_identity_skills:
			fallbacks.append(military_replay_path)
		if not fallbacks.is_empty() or pc_identity_military:
			fallbacks.append(wine_replay_path)
		if not fallbacks.is_empty() or pc_identity_wine:
			fallbacks.append(elemental_sha_replay_path)
		if not fallbacks.is_empty() or pc_identity_elemental_sha:
			fallbacks.append(chain_replay_path)
		if not fallbacks.is_empty() or pc_identity_chain:
			fallbacks.append(fire_attack_replay_path)
		if not fallbacks.is_empty() or pc_identity_fire_attack:
			fallbacks.append(collateral_replay_path)
		if not fallbacks.is_empty() or pc_identity_collateral:
			fallbacks.append(snatch_replay_path)
		if not fallbacks.is_empty() or pc_identity_snatch:
			fallbacks.append(lightning_replay_path)
		if not fallbacks.is_empty() or pc_identity_lightning:
			fallbacks.append(supply_replay_path)
		if not fallbacks.is_empty() or pc_identity_supply:
			fallbacks.append(delayed_replay_path)
		if not fallbacks.is_empty() or pc_identity_delayed:
			fallbacks.append(taoyuan_replay_path)
		if not fallbacks.is_empty() or pc_identity_taoyuan:
			fallbacks.append(harvest_replay_path)
		if not fallbacks.is_empty() or pc_identity_harvest:
			fallbacks.append(pc_identity_replay_path)
		for older in fallbacks:
			if FileAccess.file_exists(older):
				return older
		if pc_identity_aoe or not fallbacks.is_empty():
			return replay_path
	return path


func start_last_replay(mode := "identity", country_ruleset := Country.CLASSIC) -> String:
	var path := _path_to_read(mode, country_ruleset)
	var file := FileAccess.open(path, FileAccess.READ) if not path.is_empty() else null
	if file == null:
		return "暂无已完成的此模式录像。"
	if file.get_length() > MAX_REPLAY_BYTES:
		return "录像文件超出大小限制。"
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		return "录像内容无法解析。"
	return start_replay_record(data, mode, country_ruleset)


func start_replay_record(data: Dictionary, mode: String, country_ruleset := Country.CLASSIC) -> String:
	if Replay.mode_id(data) != mode or (mode == C.Variants.HULAO_MODE and data.get("ruleset") != C.Variants.HULAO):
		return "录像不属于当前模式。"
	if mode == Country.ID and data.get("ruleset") != country_ruleset:
		return "录像与所选国战规则不匹配。"
	if mode == SanJun.YUANSHOU_MODE and data.get("ruleset") != SanJun.YUANSHOU:
		return "录像不属于当前模式。"
	if mode == C.Midautumn.MODE and data.get("ruleset") != C.Midautumn.SKILL_RULESET:
		return "录像与本地幻化中秋规则不匹配。"
	if mode == "identity" and (not card_lab.is_empty() or C.is_card_lab(str(data.get("ruleset", "")))) and data.get("ruleset") != card_lab:
		return "录像与当前牌组不匹配。"
	var catalog: Variant = null
	if data.get("ruleset") == C.PC_PACKS_RULESET:
		if pack_repository == null:
			return "请在支持数据包的入口查看这份录像。"
		var resolved := pack_repository.resolve_record(data.get("packs"))
		if not resolved.ok:
			return resolved.message
		catalog = resolved.catalog
	var verdict := Replay.validate_replay(data, false, catalog)
	if not verdict.ok:
		return verdict.reason
	if String(verdict.winner).is_empty():
		return "录像不是一场已结算的对局。"
	var next := Replay.start_record(data, false, catalog)
	if next == null:
		return "录像无法开始。"
	stop()
	_kernel = next
	_mode = "replay"
	_rule_mode = mode
	_country_ruleset = country_ruleset
	_record = data
	_replay_catalog = catalog
	_replay_speed = 1.0
	_publish()
	return ""


func set_replay_speed(value: float) -> void:
	if _mode == "replay" and value in REPLAY_SPEEDS and _replay_speed != value:
		_replay_speed = value
		_publish()


func restart_replay() -> bool:
	if _mode != "replay":return false
	var next := Replay.start_record(_record,false,_replay_catalog)
	if next == null:return false
	_kernel = next
	_cursor = 0
	_last_seq = 0
	_playing = true
	_publish()
	return true


func set_live_pace(id: String) -> void:
	# Only the local bot interval is tunable; never restart a human request or replay clock.
	live_ai_interval = float({"slow":0.66,"medium":0.37,"fast":0.15}.get(id,0.37))

func set_fast(value: bool) -> void:
	fast = value
	_schedule()


func toggle_playback() -> void:
	if _mode != "replay" or _cursor >= _record.commands.size():
		return
	_playing = not _playing
	_publish()


func step_playback() -> void:
	if _mode != "replay":
		return
	_playing = false
	_tick()


func local_choice(request_id: int, revision: int, option_id: String) -> bool:
	if _mode != "live" or _kernel == null:
		return false
	var result: Dictionary
	if _yuanshou_controller:
		result = _kernel.submit_yuanshou(0, _yuanshou_focus, request_id, revision, option_id)
	else:
		result = _kernel.submit(0, request_id, revision, option_id)
	if result.ok:
		_publish()
	return bool(result.ok)


func current_view() -> Dictionary:
	if _kernel == null:
		return {}
	var result := _actor_view(_yuanshou_focus)
	if _yuanshou_controller:
		var waiting: int = _kernel.waiting_seat()
		result.yuanshou_pending = waiting if _is_local_actor(waiting) else -1
	result.replay = _mode == "replay"
	result.playing = _playing
	result.fast = fast
	if _mode == "live" and (not _yuanshou_controller or not result.decision.is_empty()):
		var window := _decision_clock(result)
		if not window.is_empty(): result["decision_clock"] = window
	if _mode == "replay":
		result.replay_index = _cursor
		result.replay_size = _record.commands.size()
		result.replay_speed = _replay_speed
		# The replay is driven by its command log, never by live input.
		result.decision = {}
	return result


func _decision_clock(view: Dictionary) -> Dictionary:
	var d: Dictionary = view.get("decision",{})
	var own := _is_local_actor(int(d.get("actor",-1)))
	var weiyan: bool = own and d.has("weiyan_form")
	# These first material windows are one edit of the current play phase,
	# not a separate reply or a reason to renew the countdown after cancel.
	var material_opening: bool = own and int(view.get("active", -1)) == int(d.actor) \
		and SkillInputContracts.is_material_opening(d) \
		and d.get("options", []).any(func(op: Dictionary) -> bool: return op.action == "pass")
	# ZhenFeng's selector is a local step of the current play request.
	var local_play: bool = own and (d.get("kind","") in ["play","pc_rende","discard"]
		or material_opening or d.get("pc_play_clock", false) or d.get("zhenfeng_form", false)
		or (weiyan and d.get("stage") == "hao_offer"))
	# OPT_SELCOLOR supplies its own timeout in the retail room. In local play
	# use the room budget, scoped to this reply, not the caster's turn timer.
	var local_fanjian:bool=own and d.get("kind")=="pc_hero_skill" and d.get("effect")=="fanjian" and int(d.get("target",-1))==0 and not d.get("options",[]).is_empty() and d.options[0].get("action")=="guess"
	# A selectable general-card page is a reply; a read-only page isn't.
	var pile_reply: bool = own and not String(d.get("pc_hand_page", {}).get("action", "")).is_empty()
	var cuifu_reply := own and (Dress.is_caiqiu_pick(d) or Dress.is_guidian_stat(d) or Dress.is_xiuge_reply(d))
	# LuckCard's timeout is room-supplied in retail. The local demo keeps
	# the existing room budget, scoped to this opening decision.
	var local_redraw: bool = own and view.get("mode_id") == Army.EIGHT and d.get("kind") == "opening_hand"
	var local_reply: bool = local_redraw or local_fanjian or pile_reply or cuifu_reply or (own and (d.get("native_selected_act", false) or d.has("zhanlie_form") or d.get("pc_reply_clock", false))) or (weiyan and not local_play)
	local_reply = local_reply or (_yuanshou_controller and own and not local_play)
	var zhouyu: bool = own and d.has("zhouyu_form") and d.get("kind") == "pc_native_shi_zhouyu_choice"
	var prescribed := int(d.get("decision_seconds",-1))
	# The original PC lookup window itself submits no user choice. Advance the
	# local room after a bounded read, without claiming a retail network delay.
	if own and d.get("pc_bique_view", false):
		prescribed = 4
	var seconds := prescribed if prescribed >= 0 else (local_pc_play_seconds if local_play or local_reply or zhouyu else -1)
	if d.is_empty() or seconds < 0 or _mode != "live" or not view.get("winner","").is_empty():
		_clock_key=""
		return {}
	var key := "request:%s:%s" % [d.request_id,d.revision]
	# A selector, re-layout or repeat publication must not grant more time.
	if zhouyu:
		# Gift preparation and a committed multi-card cost stay on the same clock;
		# the receiver of the gift/punishment has a separate decision.
		key = "zhouyu:%d:%d" % [d.zhouyu_form.frame, d.actor]
	elif own and d.has("pc_miaolue"):
		# Opening/backing out of the local book, or getting a stock error, is the same reply.
		key = "miaolue:%d:%d" % [int(d.pc_miaolue.frame), int(d.actor)]
	elif own and d.has("pc_counsel_offer"):
		# Preparing and the end-phase offer are distinct; opening a spell-name chooser is not.
		var counsel: Dictionary = d.pc_counsel_offer
		key = "counsel:%d:%s:%d:%d" % [int(counsel.spell), String(counsel.stage), int(counsel.frame), int(d.actor)]
	elif prescribed < 0 and not local_reply:
		key = "%s:%d:%s" % [view.get("active",-1),view.turn, ("discard" if d.kind=="discard" else "play")]
	if _clock_kernel != _kernel or _clock_key != key:
		_clock_kernel=_kernel
		_clock_key=key
		_clock_duration=seconds*1000
		_clock_end=Time.get_ticks_msec()+_clock_duration
	return {"deadline_ms":_clock_end,"duration_ms":_clock_duration,"origin":"skill" if prescribed>=0 else "local_room"}


func stop() -> void:
	_settlement_hold_until = -1
	_timer.stop()
	_clock_kernel=null
	_clock_key=""
	_kernel = null
	_mode = "idle"
	_rule_mode = "identity"
	_country_ruleset = Country.CLASSIC
	_last_seq = 0
	_cue_context = {}
	_yuanshou_controller = false
	_yuanshou_focus = 0
	_saved = false
	_record = {}
	_replay_catalog = null
	_cursor = 0
	_playing = false


func _wait_for_settlement_motion(now: int) -> bool:
	if fast or not settlement_motion_pending.is_valid() or not settlement_motion_pending.call():
		return false
	if _settlement_hold_until < 0:
		_settlement_hold_until = now + MAX_CARD_SETTLE_MS
	return now < _settlement_hold_until


func _tick() -> void:
	if _kernel == null:
		return
	if _mode == "replay":
		if _cursor >= _record.commands.size():
			_playing = false
			_publish()
			return
		var cmd: Dictionary = _record.commands[_cursor]
		if not _kernel.submit(int(cmd.actor), int(cmd.request_id), int(cmd.revision), cmd.option).ok:
			_playing = false
			storage_error.emit("录像播放被中止：指令与规则不一致。")
			_publish()
			return
		_cursor += 1
		if _cursor >= _record.commands.size():
			_playing = false
		_publish()
		return
	var seat: int = _kernel.waiting_seat()
	if seat < 0:
		return
	var local := _is_local_actor(seat)
	if _mode == "live" and not local and _wait_for_settlement_motion(Time.get_ticks_msec()):
		_timer.start(0.03)
		return
	_settlement_hold_until = -1
	var seat_view: Dictionary = _actor_view(seat) if local else _kernel.view_for(seat)
	var d: Dictionary = seat_view.decision
	var opt: Dictionary
	if local:
		if (_mode != "live" or _timed_kernel != _kernel or _decision_clock(seat_view).is_empty()
				or int(d.get("request_id", -1)) != _timed_request or int(d.get("revision", -1)) != _timed_revision):
			return
		if d.get("pc_bique_view", false):
			var remaining := _clock_end - Time.get_ticks_msec()
			if remaining > 0: # A Godot Timer frame may precede the monotonic read deadline.
				_timer.start(maxf(0.01, remaining / 1000.0))
				return
		opt = _expired_option(seat_view, d)
	else:
		opt = Ai.pick(seat_view)
	var accepted := false
	if not opt.is_empty():
		if _yuanshou_controller and local:
			accepted = _kernel.submit_yuanshou(0, seat, int(d.request_id), int(d.revision), opt.id).ok
		else:
			accepted = _kernel.submit(seat, int(d.request_id), int(d.revision), opt.id).ok
	if not accepted:
		push_error("The identity AI did not choose a legal option.")
		storage_error.emit("AI 指令异常，本局暂停。")
		return
	_publish()


func _expired_option(view: Dictionary, d: Dictionary) -> Dictionary:
	if d.get("pc_bique_view", false) and d.options.size() == 1:
		return d.options[0]
	if d.has("pc_deck_order"):
		return {"id": DeckOrder.fallback(d.pc_deck_order)}
	if d.has("pc_zai_answer"):
		# Safe offline default, not a server timeout claim: do not choose
		# a hand/equipment cost on behalf of a player that let the clock run.
		return {"id": d.pc_zai_answer.draw}
	var draft: Dictionary = d.get("pc_target_draft", {})
	if draft.get("can_cancel", false) and d.options.any(func(row: Dictionary) -> bool: return row.action == "pass"):
		return {"id": TargetDraft.CANCEL}
	var action := "end" if d.kind == "play" else "pass"
	# PouQiu's native view is optional and closes on timeout. Use the same
	# current room deadline and empty result as the local Cancel button.
	if Dress.is_caiqiu_pick(d): action = "cx_done"
	for row: Dictionary in d.options:
		if row.action == action:
			return row
	if d.has("pc_target_draft"):
		var s := int(Ai.pick(view).get("target", -1))
		if s not in draft.seats: s = int(draft.seats[0])
		var picked: Array[int] = [s]
		return {"id": TargetDraft.option_id(picked)}
	# A mandatory selection has no pass. Use the same legal choice
	# policy used for offline AI; serialize the accepted command as usual.
	return Ai.pick(view)


func cue_context() -> Dictionary:
	return _cue_context


func _publish() -> void:
	_ensure_yuanshou_focus()
	var view := current_view()
	changed.emit(view)
	var cue := ""
	var priority := 0
	var batch: Array[Dictionary] = []
	_cue_context = {}
	for event: Dictionary in view.events:
		if int(event.seq) <= _last_seq:
			continue
		_last_seq = int(event.seq)
		batch.append(event)
		match event.kind:
			"use", "respond":
				if priority <= 2:
					cue = event.card
					priority = 2
			"skill":
				if priority <= 3:
					cue = event.skill
					priority = 3
					var actor := int(event.get("actor", -1))
					if actor >= 0 and actor < view.players.size():
						_cue_context = {"hero": view.players[actor].hero, "cue": cue, "seq": event.seq}
			"damage":
				if priority <= 1:
					cue = "hurt"
					priority = 1
			"match_end":
				cue = "finish"
				_cue_context = {}
				priority = 4
	if not cue.is_empty():
		cue_requested.emit(cue)
	if not batch.is_empty():
		presentation_events.emit(batch, view)
	if _mode == "live" and not _saved and _kernel.finished():
		_saved = true
		_save_replay()
	_schedule()


func _schedule() -> void:
	_settlement_hold_until = -1
	var waiting: int = _kernel.waiting_seat() if _kernel != null else -1
	if _mode == "live" and _is_local_actor(waiting):
		var view := _actor_view(waiting)
		var d: Dictionary = view.decision
		var window := _decision_clock(view)
		if not window.is_empty():
			if (_timed_kernel == _kernel and _timed_request == int(d.request_id)
					and _timed_revision == int(d.revision) and not _timer.is_stopped()):
				return # theme/speed refresh cannot extend this request
			_timed_kernel = _kernel
			_timed_request = int(d.request_id)
			_timed_revision = int(d.revision)
			_timer.start(maxf(0.01, (int(window.deadline_ms)-Time.get_ticks_msec())/1000.0))
			return
	_timer.stop()
	_timed_kernel = null
	_timed_request = -1
	_timed_revision = -1
	if _kernel == null:
		return
	if _mode == "replay":
		if _playing:
			_timer.start((0.10 if fast else 0.43)/_replay_speed)
	elif waiting >= 0 and not _is_local_actor(waiting):
		_timer.start(0.06 if fast else live_ai_interval)


func _save_replay() -> void:
	var path := _replay_path_for(_rule_mode, _country_ruleset)
	if path.is_empty():
		storage_error.emit("当前规则没有有效的录像位置。")
		return
	var record: Dictionary = _kernel.replay_record()
	var data := JSON.stringify(record, "", true, true)
	var tmp := path + ".tmp"
	if not profile_archive_root.is_empty():
		var stored := Archive.capture(profile_archive_root,path,record,String(_kernel.view_for(0).winner),data)
		if not stored.ok:
			storage_error.emit(stored.message)
			return
		if stored.preserve_latest:
			storage_error.emit("本局已归档；损坏的旧文件原样保留。请从大厅录像列表查看新局。")
			return
		tmp += "."+str(OS.get_process_id())
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		storage_error.emit("无法写入本地录像。")
		return
	var ok := file.store_string(data)
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	if not ok:
		storage_error.emit("无法完整写入本地录像。")
		return
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	if err != OK:
		storage_error.emit("无法保存本局录像。")

