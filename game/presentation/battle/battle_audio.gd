extends Node
## Independent music, voice and SFX levels. Every cue is driven by a newly published event.

const Prefs := preload("res://application/client_preferences.gd")
const Assets := preload("res://appearance/local_resources.gd")
const HeroPCVoice := preload("res://appearance/pc_hero_voice.gd")
const ZhuJiVoice := preload("res://appearance/pc_zhuji_voice.gd")
const HeroRoster := preload("res://content/pc_hero_batch01.gd")
const Voice := preload("res://appearance/voice_library.gd")
const C := preload("res://content/identity_catalog.gd")
const BattleCues := preload("res://presentation/public_battle_cues.gd")
const MVP_CUE := "original_pc/mvp/Mvp.mp3"
const EquipTrigger := preload("res://presentation/original_pc/equipment/trigger.gd")
const EQUIP_LANDING_CUE := "original_pc/equip_landing/raw_equip.mp3"
const FIERCE_AUD := "original_pc/country_fierce/"
const Country := preload("res://content/country_catalog.gd")
# ChrCfgSel's base voice owner may differ from the portrait (e.g. 32013 → 43).
const WEI_DEFAULT_VOICES := {92: "92_35", 93: "93_35", 105: "105_43", 106: "106_43", 122: "122_50"}
const CardCalls := preload("res://appearance/pc_card_calls.gd")
const ShiZhouFx := preload("res://presentation/original_pc/table/shi_zhouyu_fx.gd")
const MAX_CARD_CALLS := 8
const MAX_HIT_OVERFLOW := 16
const DAMAGE_AUDIO := "original_pc/damage_audio/"
const DEATH_EFFECT := "original_pc/hit/dead.mp3"

var music: AudioStreamPlayer
var voice: AudioStreamPlayer
var _card_fx: AudioStreamPlayer # First lane; older native AV probes bind this player.
var _card_call_players: Array[AudioStreamPlayer] = []
var _card_pick: AudioStreamPlayer
var _card_material_fx: AudioStreamPlayer
var _equip_fx: AudioStreamPlayer
var _equip_triggers: Dictionary[String, AudioStreamPlayer] = {}
var _last_pick_id:=-1
var _last_pick_seat:=-1
var _impact_fx: AudioStreamPlayer
var _menu_fx: AudioStreamPlayer
var _lightning_fx: AudioStreamPlayer
var _thunder_fx: AudioStreamPlayer
var _hit_fx: AudioStreamPlayer
var _death_fx: AudioStreamPlayer
var _hit_overflow: Array[AudioStreamPlayer] = []
var _dx_pending:Array[AudioStream]=[]
var _dx_active:=false
var _renjie_voice_ms: Dictionary[int, int] = {}
var _fozong_voice_ms: Dictionary[int, int] = {}
var _enabled := true
var _ordinary_track: AudioStream
var _fierce_track: AudioStreamMP3
var _fierce_cue: AudioStreamPlayer
var _fierce_active := false
var _fierce_playing := false
var _fierce_waiting := false
var _zhou_track := -1
var _zhou_paused := false
var _zhou_entry: AudioStreamPlayer
var _zhen_cue: AudioStreamPlayer
var _dynamic_skin_fx: Dictionary[int, AudioStreamPlayer] = {}
var _powei_voice: AudioStreamPlayer
var _powei_states: Dictionary[int, int] = {}
var _powei_transitions: Dictionary[int, int] = {}


func _ready() -> void:
	voice.max_polyphony = 1
	voice.finished.connect(_next_dx_voice)
	_powei_voice = _channel("PoWeiMissionVoice")
	_card_fx = _channel("CardFx")
	_card_call_players.append(_card_fx)
	for i in range(1, MAX_CARD_CALLS):
		_card_call_players.append(_channel("CardFx%d" % i))
	_card_pick = _channel("CardPick")
	_card_material_fx = _channel("CardMaterialFx")
	_equip_fx = _channel("EquipLandingFx")
	_equip_fx.max_polyphony = 4
	_equip_fx.stream = Assets.get_local(EQUIP_LANDING_CUE) as AudioStream
	_impact_fx = _channel("ImpactFx")
	_hit_fx = _channel("HitFx")
	_death_fx = _channel("DeathFx")
	_death_fx.max_polyphony = 8
	_death_fx.stream = Assets.get_local(DEATH_EFFECT) as AudioStream
	_thunder_fx = _channel("ChainThunderFx")
	_menu_fx = _channel("MenuFx")
	_ordinary_track = music.stream
	Prefs.live().audio_changed.connect(_apply_levels)
	_apply_levels()


func _channel(label: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = label
	add_child(player)
	return player


func _apply_levels() -> void:
	var prefs := Prefs.live()
	music.volume_linear = db_to_linear(-24) * prefs.audio_level("music") / 100.0
	music.stream_paused = prefs.audio_level("music") == 0 or _zhou_paused
	voice.volume_linear = db_to_linear(-9) * prefs.audio_level("voice") / 100.0
	_powei_voice.volume_linear = voice.volume_linear
	if prefs.audio_level("voice") == 0:
		_dx_pending.clear();_dx_active=false
		voice.stop()
		_powei_voice.stop()
	_card_pick.volume_linear=db_to_linear(-10)*prefs.audio_level("voice")/100.0
	if prefs.audio_level("voice")==0 or not prefs.hand_pick_voice:
		_clear_card_preview()
	for player in _card_call_players:
		player.volume_linear = db_to_linear(-10) * prefs.audio_level("voice") / 100.0
		if prefs.audio_level("voice") == 0:
			player.stop()
	for player in [_card_material_fx, _equip_fx, _impact_fx, _menu_fx, _lightning_fx, _thunder_fx, _hit_fx, _death_fx,
			_fierce_cue, _zhou_entry, _zhen_cue] + _hit_overflow + _dynamic_skin_fx.values() + _equip_triggers.values():
		if player == null:
			continue
		player.volume_linear = db_to_linear(-10 if player != _menu_fx else -16) * prefs.audio_level("effects") / 100.0
		if prefs.audio_level("effects") == 0:
			player.stop()


func set_enabled(value: bool) -> void:
	_enabled = value
	if not value:
		stop_battle()
		_menu_fx.stop()
	elif _fierce_active and not _fierce_waiting:
		finish_country_fierce_intro()


func stop_battle() -> void:
	_powei_states.clear()
	_powei_transitions.clear()
	_powei_voice.stop()
	_renjie_voice_ms.clear()
	_fozong_voice_ms.clear()
	_dx_pending.clear();_dx_active=false
	voice.stop()
	_stop_card_calls()
	_card_material_fx.stop()
	_equip_fx.stop()
	_stop_equip_triggers()
	_impact_fx.stop()
	_death_fx.stop()
	if _lightning_fx != null:
		_lightning_fx.stop()
	_stop_pc_hits()
	if _fierce_cue != null:
		_fierce_cue.stop()
	if _zhou_entry != null:
		_zhou_entry.stop()
	if _zhen_cue != null:
		_zhen_cue.stop()
	stop_dynamic_skin_effect()


func play_dynamic_skin_effect(cue: StringName, actor: int) -> void:
	if actor < 0 or actor >= 8 or not _enabled or Prefs.live().audio_level("effects") == 0:
		return
	# Asset ids are authored Spine data, mapped to verified local cues only.
	const CUES := {
		&"effect_dynamicSkin_85102": "original_pc/ze_rong/85102_2/effect_dynamicSkin_85102.mp3",
		&"effect_dynamicSkin_83502": "original_pc/shi_weiyan/skill_forms/motion_audio/effect_dynamicSkin_83502.mp3",
		&"effect_dynamicSkin_83502#1": "original_pc/shi_weiyan/skill_forms/motion_audio/effect_dynamicSkin_83502#1.mp3",
		&"effect_dynamicSkin_83502#2": "original_pc/shi_weiyan/skill_forms/motion_audio/effect_dynamicSkin_83502#2.mp3",
		&"effect_dynamicSkin_81702": "original_pc/shi_taishici/motion_audio/effect_dynamicSkin_81702.mp3",
		&"effect_dynamicSkin_81702#1": "original_pc/shi_taishici/motion_audio/effect_dynamicSkin_81702#1.mp3",
		&"effect_dynamicSkin_81702#2": "original_pc/shi_taishici/motion_audio/effect_dynamicSkin_81702#2.mp3",
		&"effect_dynamicSkin_81702#3": "original_pc/shi_taishici/motion_audio/effect_dynamicSkin_81702#3.mp3",
		&"effect_dynamicSkin_81702#4": "original_pc/shi_taishici/motion_audio/effect_dynamicSkin_81702#4.mp3",
	}
	if not CUES.has(cue):
		return
	var sound := Assets.get_local(CUES[cue]) as AudioStream
	if sound == null:
		return
	var player := dynamic_skin_channel(actor)
	if player == null:
		player = _channel("PCDynamicSkinFx%d" % actor)
		_dynamic_skin_fx[actor] = player
		_apply_levels()
	_play(player, sound)


func dynamic_skin_channel(actor: int) -> AudioStreamPlayer:
	return _dynamic_skin_fx.get(actor)


func stop_dynamic_skin_effect(actor := -1) -> void:
	if actor < 0:
		for player in _dynamic_skin_fx.values():
			player.stop()
		return
	var player := dynamic_skin_channel(actor)
	if player != null:
		player.stop()


func reset_shi_zhouyu_music() -> void:
	if _zhou_track >= 0:
		music.stop()
		music.stream = _ordinary_track
	_zhou_track = -1
	_zhou_paused = false


func sync_shi_zhouyu_music(view: Dictionary) -> void:
	var index := ShiZhouFx.bgm_index(view)
	if index < 0:
		if _zhou_track >= 0: reset_shi_zhouyu_music()
		return
	if index != _zhou_track:
		var ram := Assets.get_local(ShiZhouFx.AUDIO + "Bgm_XiongZi_%d.mp3" % index) as AudioStreamMP3
		if ram == null:
			return # Preserve existing music if the verified local pool isn't staged.
		music.stop()
		var track := ram.duplicate() as AudioStreamMP3
		track.loop = true
		music.stream = track
		_zhou_track = index
	_zhou_paused = not view.get("winner", "").is_empty() or (view.get("replay", false) and not view.get("playing", false))
	if _enabled and not _zhou_paused and not music.playing:
		music.play()
	music.stream_paused = Prefs.live().audio_level("music") == 0 or _zhou_paused


func play_shi_zhouyu_entry() -> void:
	if not _enabled or Prefs.live().audio_level("effects") == 0:
		return
	if _zhou_entry == null:
		_zhou_entry = _channel("ShiZhouYuEntryCue")
		_apply_levels()
	_play(_zhou_entry, Assets.get_local(ShiZhouFx.AUDIO + "effect_ShiZhouYu.mp3") as AudioStream)


func play_shi_taishici_cue(action_id: int) -> void:
	if not _enabled or Prefs.live().audio_level("effects") == 0 or action_id not in [1, 2, 3]:
		return
	if _zhen_cue == null:
		_zhen_cue = _channel("ShiTaiShiCiWorldCue")
		_apply_levels()
	_play(_zhen_cue, Assets.get_local("original_pc/shi_taishici/cutin/effect_shiTaiShiCi_skill_2026_%d.mp3" % action_id) as AudioStream)


func reset_country_fierce() -> void:
	if _fierce_active:
		music.stop()
		music.stream = _ordinary_track
	_fierce_active = false
	_fierce_waiting = false
	_fierce_playing = false
	if _fierce_cue != null:
		_fierce_cue.stop()


func sync_country_fierce(active: bool, playing: bool, intro_running: bool) -> void:
	if not active:
		if _fierce_active:
			reset_country_fierce()
		return
	_fierce_active = true
	_fierce_playing = playing
	_fierce_waiting = playing and intro_running
	if not playing and _fierce_cue != null:
		_fierce_cue.stop()
	if not _fierce_waiting:
		finish_country_fierce_intro()


func play_country_fierce_entry() -> void:
	if not _enabled or not _fierce_playing or Prefs.live().audio_level("effects") == 0:
		return
	if _fierce_cue == null:
		_fierce_cue = _channel("FierceEntryCue")
		_apply_levels()
	_play(_fierce_cue, Assets.get_local(FIERCE_AUD + "aozhan_start.mp3") as AudioStream)


func finish_country_fierce_intro() -> void:
	if not _fierce_active:
		return
	_fierce_waiting = false
	if _fierce_track == null:
		var source := Assets.get_local(FIERCE_AUD + "aozhan.mp3") as AudioStreamMP3
		if source != null:
			_fierce_track = source.duplicate() as AudioStreamMP3
			_fierce_track.loop = true
	if _fierce_track != null and music.stream != _fierce_track:
		music.stream = _fierce_track
	if not _fierce_playing or not _enabled:
		music.stop()
	elif music.stream != null and not music.playing:
		music.play()
	music.stream_paused = Prefs.live().audio_level("music") == 0


func present(events: Array[Dictionary], view: Dictionary, finish_sound_path := "", use_pc_card_cues := false,
		defer_finish := false, deferred_public_cues := {}) -> void:
	if not _enabled:
		return
	if use_pc_card_cues:
		_present_pc_equip_landings(events, view)
		var ready := events
		if not deferred_public_cues.is_empty():
			ready = events.filter(func(event: Dictionary) -> bool:
				return not deferred_public_cues.has(int(event.seq)))
		_present_pc_equip_triggers(ready, view)
		_present_pc_hits(ready, view)
		_present_powei_mission_voice(events, view)
		if not deferred_public_cues.is_empty():
			events = events.filter(func(event: Dictionary) -> bool:
				return event.kind != "death" or not deferred_public_cues.has(int(event.seq)))
	if use_pc_card_cues:
		events = BattleCues.original_pc_cues(events)
		_present_pc_card_calls(events, view)
		if view.get("native_hero_batch", "") == HeroRoster.REVISION_B5_V1:
			var audible: bool = Prefs.live().audio_level("voice") > 0 and (not view.get("replay", false) or view.get("playing", false))
			if audible: events = BattleCues.wuyi_voice_cues(events, view.get("players", []))
			events = _limit_mark_voices(events, audible, Time.get_ticks_msec())
			if audible: events = _with_tingwei_chain_voice(events, view.players.size())
	if view.get("replay",false) and not view.get("playing",false) and _dx_active:
		_dx_pending.clear();_dx_active=false;voice.stop()
	var card := ""
	var impact := ""
	var impact_priority := 0
	var lightning_hit := false
	var voice_event: Dictionary = {}
	for event in events:
		match event.kind:
			"use", "respond", "equip":
				if C.CARDS.has(event.get("card")):
					card = event.card
			"nullified":
				# event.card is the blocked trick, not the counterspell.
				if not use_pc_card_cues and card.is_empty():
					card = "wuxie"
			"match_start":
				impact = "start"
				impact_priority = 4
			"opening_redraw":
				if impact_priority <= 3:
					impact = "redraw"
					impact_priority = 3
			"judge":
				lightning_hit = lightning_hit or (event.get("effect") == "shandian" and event.get("effective", false))
			"damage", "heal":
				if use_pc_card_cues and event.kind == "damage":
					continue # Every accepted HP update has its own world sound above.
				# Ordinary PC Peach Garden HP changes already follow the card
				# announcement; Wine recovery likewise has the Wine card voice.
				if use_pc_card_cues and event.kind == "heal" and event.get("card") in ["taoyuan", "jiu"]:
					continue
				if impact_priority <= 2:
					impact = "hurt" if event.kind == "damage" else "tao"
					impact_priority = 2
			"match_end":
				# The result overlay owns only its fanfare. A lethal card's
				# cast, response, impact and voices still belong to this batch.
				if not defer_finish:
					impact = "finish"
					impact_priority = 5
			"skill":
				if use_pc_card_cues and view.get("native_hero_batch","")==HeroRoster.REVISION_B5_V1 and event.get("native_spell_id",-1)==1250 and event.get("native_sound_time",0)==0:continue
				if voice_event.get("kind") != "death":
					voice_event = event
			"strategy_result":
				if use_pc_card_cues and view.get("native_hero_batch","")==HeroRoster.REVISION_B5_V1 and event.get("native_spell_id")==1186 and voice_event.get("kind")!="death":
					# Voice selection only; do not emit a second skill activation/title.
					voice_event=event.duplicate();voice_event.kind="skill"
			"death":
				if (use_pc_card_cues and Prefs.live().audio_level("effects") > 0
						and (not view.replay or view.playing) and _death_fx.stream != null):
					# MediaPlayer.generalDead plays the common effect before an optional character line.
					_death_fx.play()
				voice_event = event
	var prefs := Prefs.live()
	if prefs.audio_level("effects") > 0:
		var scrub: bool = view.replay and not view.playing
		if card=="tao" and card!=impact and not scrub:
			_play(_card_material_fx,Assets.get_local("original_pc/recover/raw_addhp.mp3") as AudioStream)
		if not impact.is_empty():
			var source_path := finish_sound_path if impact == "finish" else ""
			if impact == "start" and use_pc_card_cues:
				source_path = "original_pc/interaction/fight.mp3"
			elif impact == "tao" and use_pc_card_cues:
				# Same retail cue as a normal Tao; the card/impact
				# priority above guarantees one play for this material.
				source_path = "original_pc/recover/raw_addhp.mp3"
			if not source_path.is_empty():_play(_impact_fx,Assets.get_local(source_path) as AudioStream)
		# OnRoleSpellOptLogic 281–282 plays this only when Lightning hits.
		# Do not replay it when scrubbing or borrow another thunder effect.
		if use_pc_card_cues and lightning_hit and (not view.replay or view.playing):
			if _lightning_fx == null:
				_lightning_fx = _channel("LightningFx")
				_apply_levels()
			_play(_lightning_fx, Assets.get_local("original_pc/lightning/lightning.mp3") as AudioStream)
	if prefs.audio_level("voice") > 0 and not voice_event.is_empty():
		if use_pc_card_cues and view.get("native_hero_batch","")==HeroRoster.REVISION_B5_V1:
			if _duel30_voice_batch(events,view) or _dx_voice_batch(events,view) or _published_voice_chain(events,view):return
			# A silent reaction (e.g. 耀武 after 蹒襄) or silent death after 镇庭
			# must not erase the declared voice of the earlier resolving skill.
			if events.size()>1 and (not view.replay or view.playing) and not _fifth_voice_available(voice_event,view):
				for j in range(events.size()-1,-1,-1):
					var prior:=events[j]
					# 洗牌／阵亡 triggers can emit a new living owner's skill *after* death.
					if prior.kind!="skill" or prior.seq==voice_event.seq or not prior.has("native_spell_id"):continue
					var subject:=_voice_hero(prior,view)
					if ZhuJiVoice.claims(subject, prior):
						if ZhuJiVoice.stream(prior) == null: continue
					elif HeroPCVoice.for_event(subject,prior).is_empty():continue
					voice_event=prior;break
		if _dx_active:_dx_pending.clear();_dx_active=false
		var seat := int(voice_event.get("actor", -1))
		if seat >= 0 and seat < view.players.size():
			var hero:=_voice_hero(voice_event,view)
			if use_pc_card_cues and ZhuJiVoice.claims(hero, voice_event):
				if not view.replay or view.playing:
					_play(voice, ZhuJiVoice.stream(voice_event))
				return
			var id: String = prefs.skin_for(hero)
			if use_pc_card_cues and view.get("native_hero_batch","")==HeroRoster.REVISION_B5_V1 and voice_event.kind=="skill":
				if view.replay and not view.playing:return
				var spell_id:=int(voice_event.get("native_spell_id",-1))
				if not HeroPCVoice.routes(hero,spell_id).is_empty():
					var exact:=HeroPCVoice.for_event(hero,voice_event)
					if exact.is_empty():return
					var seq:=int(voice_event.seq)
					# Untimed skin cues cannot replace a specific mission/choice line.
					var same_skin := HeroPCVoice.timed_skin(hero, voice_event, id, prefs.skin_voices) if voice_event.has("native_sound_time") else Voice.linked_skill(hero,String(voice_event.skill),id,prefs.skin_voices,seq)
					_play(voice,same_skin if same_skin!=null else HeroPCVoice.stream_for(exact,seq))
					return
			# A granted skill may belong to an entirely different actor. Do not synthesize a missing native base line.
			if use_pc_card_cues and voice_event.get("native_voice_unmapped",false):return
			var stream := Voice.death(hero, id, prefs.skin_voices) if voice_event.kind == "death" else \
				Voice.skill(hero, voice_event.skill, id, prefs.skin_voices, int(voice_event.seq))
			if (use_pc_card_cues and voice_event.kind == "skill" and C.PC_SKILL_VOICES.has(voice_event.skill)
					and (not view.replay or view.playing)):
				stream = Assets.get_local("original_pc/skill_windows/SKILL_%s_%d.mp3" % [
					C.PC_SKILL_VOICES[voice_event.skill], 1 + int(voice_event.seq) % 2]) as AudioStream
			var native := int(voice_event.get("native_spell_id", -1))
			if (use_pc_card_cues and Country.Practice.has_wei_completion(view.get("country_ruleset", ""))
					and voice_event.kind == "skill" and WEI_DEFAULT_VOICES.has(native)):
				if view.replay and not view.playing:
					return
				var pc := Assets.get_local("original_pc/country_wei_completion/SKILL_%s_%d.mp3" % [
					WEI_DEFAULT_VOICES[native], 1 + int(voice_event.seq) % 2]) as AudioStream
				if pc != null:
					stream = pc
			if (use_pc_card_cues and Country.Practice.has_shu(view.get("country_ruleset", "")) and voice_event.kind == "skill"
					and Country.Practice.Shu.VOICES.has(native) and (not view.replay or view.playing)):
				var pc := Assets.get_local("original_pc/country_shu/SKILL_%s_%d.mp3" % [
					Country.Practice.Shu.VOICES[native], 1 + int(voice_event.seq) % 2]) as AudioStream
				if pc != null:
					stream = pc
			if (use_pc_card_cues and Country.Practice.has_wu(view.get("country_ruleset", "")) and voice_event.kind == "skill"
					and Country.Practice.Wu.VOICES.has(native) and (not view.replay or view.playing)):
				var pc := Assets.get_local("original_pc/country_wu/SKILL_%s_%d.mp3" % [
					Country.Practice.Wu.VOICES[native], 1 + int(voice_event.seq) % 2]) as AudioStream
				if pc != null:
					stream = pc
			if (use_pc_card_cues and view.get("country_ruleset") == Country.QUN and voice_event.kind == "skill"
					and Country.Practice.Qun.VOICES.has(native) and (not view.replay or view.playing)):
				var pc := Assets.get_local("original_pc/country_qun/SKILL_%s_%d.mp3" % [
					Country.Practice.Qun.VOICES[native], 1 + int(voice_event.seq) % 2]) as AudioStream
				if pc != null:
					stream = pc
			_play(voice, stream)


## MediaPlayer:884–940 classifies one hurt update, not a batch aggregate.
## Qualify shield-only using committed loss, not the presence of a shield.
static func pc_hit_path(event: Dictionary) -> String:
	var amount := int(event.get("amount", 0))
	if amount <= 0:
		return ""
	if event.get("kind") == "hp_loss":
		return "original_pc/demo_card_sounds/raw_hit_old.mp3"
	if event.get("kind") != "damage":
		return ""
	if event.get("virtual_damage", false):
		return DAMAGE_AUDIO + "raw_hit_virtual.mp3"
	var nature: String = event.get("nature", "")
	var variant := "2" if amount > 1 else ""
	if int(event.get("shield_absorbed", 0)) > 0 and int(event.get("hp_loss", -1)) == 0:
		var branch := "huo" if nature == "fire" else ("lei" if nature == "thunder" else "normal")
		return DAMAGE_AUDIO + "raw_hit_shield_" + branch + variant + ".mp3"
	match nature:
		"fire":
			return "original_pc/fire_attack/raw_hit_huo" + variant + ".mp3"
		"thunder":
			# Direct Lightning keeps the independently verified judgment cue;
			# propagation uses the ordinary per-recipient thunder impact.
			if event.get("card") == "shandian" and not event.has("chain_from"):
				return ""
			return "original_pc/chain/raw_hit_lei" + variant + ".mp3"
	if nature == "normal" or BattleCues.is_plain_sha_damage(event) or BattleCues.is_wine_strike(event):
		return "original_pc/wine/raw_hit_new2.mp3" if amount > 1 else "original_pc/hit/raw_hit_new.mp3"
	return "original_pc/demo_card_sounds/raw_hit_old.mp3"


func present_ordered_card_damage(event: Dictionary, view: Dictionary) -> void:
	if _enabled and not view.is_empty():
		_present_pc_hits([event], view)


func present_ordered_defense_equip(event: Dictionary, view: Dictionary) -> void:
	if _enabled and not view.is_empty():
		_present_pc_equip_triggers([event], view)


func _present_pc_hits(events: Array[Dictionary], view: Dictionary) -> void:
	if Prefs.live().audio_level("effects") <= 0 or (view.get("replay", false) and not view.get("playing", false)):
		_stop_pc_hits()
		return
	for event in events:
		var path := pc_hit_path(event)
		if path.is_empty():
			continue
		var stream := Assets.get_local(path) as AudioStream
		if stream != null:
			var lane := _pc_hit_lane(event.get("nature") == "thunder")
			if lane != null:
				_play(lane, stream)


func _pc_hit_lane(thunder: bool) -> AudioStreamPlayer:
	var primary := _thunder_fx if thunder else _hit_fx
	if not primary.playing:
		return primary
	for lane in _hit_overflow:
		if not lane.playing:
			return lane
	if _hit_overflow.size() >= MAX_HIT_OVERFLOW:
		return null # Never cut an older notification to disguise saturation.
	var lane := _channel("HitFxOverlap%d" % (_hit_overflow.size() + 1))
	_hit_overflow.append(lane)
	_apply_levels()
	return lane


func _stop_pc_hits() -> void:
	_hit_fx.stop()
	_thunder_fx.stop()
	for lane in _hit_overflow:
		lane.stop()


func sync_hit_transport(view: Dictionary) -> void:
	_sync_powei_mission_voice(view)
	# Pausing and restarting can publish a view without an event batch.
	if view.get("replay", false) and (not view.get("playing", false) or int(view.get("replay_index", -1)) == 0):
		_death_fx.stop()
		_stop_pc_hits()
		_stop_equip_triggers()
	elif view.get("fast", false):
		_stop_equip_triggers()


## PlayerView L4715, L4741–4747 and MediaPlayer L2132–2139.
## The freshly published event and witnessed pending→settled transition are
## both required. An initial already-settled projection remains silent.
func _sync_powei_mission_voice(view: Dictionary) -> void:
	if view.get("replay", false):
		_powei_states.clear()
		_powei_transitions.clear()
		_powei_voice.stop()
		return
	var next: Dictionary[int, int] = {}
	var players: Array = view.get("players", [])
	for i in players.size():
		if players[i].get("hero") != "pc_hero_221" or not players[i].get("alive", true):
			continue
		var outcome := int(players[i].get("powei_mission", 0))
		next[i] = outcome
		if outcome in [1, 2] and _powei_states.get(i, -1) == 0:
			_powei_transitions[i] = outcome
	_powei_states = next
	for actor: int in _powei_transitions.keys():
		if _powei_transitions[actor] != next.get(actor, -1):
			_powei_transitions.erase(actor)


func _present_powei_mission_voice(events: Array[Dictionary], view: Dictionary) -> void:
	if view.get("replay", false) or _powei_transitions.is_empty():
		return
	var prefs := Prefs.live()
	for event: Dictionary in events:
		if event.kind != "mission" or event.get("skill") != "shen_powei" or not event.get("success") is bool:
			continue
		var actor := int(event.get("actor", -1))
		var seq := int(event.get("seq", -1))
		var outcome := 1 if event.success else 2
		if seq < 0 or _powei_transitions.get(actor, -1) != outcome:
			continue
		_powei_transitions.erase(actor)
		if prefs.audio_level("voice") <= 0: continue
		var hero := "pc_hero_221"
		var cue := {"native_spell_id": 1009, "native_sound_time": 201 if event.success else 202, "seq": seq}
		var skin := HeroPCVoice.timed_skin(hero, cue, prefs.skin_for(hero), prefs.skin_voices)
		_play(_powei_voice, skin if skin != null else HeroPCVoice.stream_for(HeroPCVoice.for_event(hero, cue), seq))


## RenJieNew.lua:34–36, FoZong.lua:56–58 and Spell.lua:1176–1185.
## Only accepted voice requests advance the per-seat clock; never throttle rules or titles.
func _limit_mark_voices(events: Array[Dictionary], audible: bool, now_ms: int) -> Array[Dictionary]:
	var removed := 0
	var result: Array[Dictionary] = []
	for i in events.size():
		var e := events[i]
		if e.kind == "match_start":
			_renjie_voice_ms.clear()
			_fozong_voice_ms.clear()
		elif e.kind == "skill" and int(e.get("native_spell_id",-1)) in [1268,1444,1445,1446]:
			var seat := int(e.actor)
			var divine:bool=int(e.native_spell_id)==1268
			# FoZong.lua:56–58 calls the same seat clock with 3 seconds.
			var times:=_renjie_voice_ms if divine else _fozong_voice_ms
			if not audible or (times.has(seat) and now_ms-times[seat]<(5000 if divine else 3000)):
				if removed == 0:
					result = events.duplicate()
				result.remove_at(i - removed)
				removed += 1
			else:
				times[seat] = now_ms
	return events if removed == 0 else result


## OnMsgUpdateRoleDataLogic:2376–2394: only the genuine 1599 link notification
## requests group 2, from its source. Feed the existing ordered voice channel,
## without publishing a second rule activation/title or revoicing restored links.
static func _with_tingwei_chain_voice(events: Array[Dictionary], player_count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in events.size():
		var e := events[index]
		var actor := int(e.get("actor", -1))
		var target := int(e.get("target", -1))
		var chain_cue: bool = (e.kind == "link_changed" and e.get("linked", false)
			and int(e.get("native_animation_spell_id", -1)) == 1599 and e.get("reason", "") == "shen_tingwei"
			and actor >= 0 and actor < player_count and target >= 0 and target < player_count and actor != target)
		if result.is_empty():
			if not chain_cue: continue
			result.assign(events.slice(0, index))
		result.append(e)
		if chain_cue:
			result.append({"kind": "skill", "seq": e.seq, "actor": actor, "skill": "shen_tingwei",
				"native_skill_hero": HeroRoster.key(900), "native_spell_id": 1599, "native_sound_time": 2})
	return events if result.is_empty() else result


static func _voice_hero(e:Dictionary,view:Dictionary)->String:
	if e.has("native_skill_hero"):return String(e.native_skill_hero)
	if e.has("duel30_hero"):return String(e.duel30_hero)
	var seat:=int(e.get("native_skill_owner",e.get("actor",-1)))
	if seat<0 or seat>=view.players.size():return ""
	return String(view.players[seat].hero)


func _fifth_voice_available(e:Dictionary,view:Dictionary)->bool:
	var seat:=int(e.get("actor",-1))
	if seat<0 or seat>=view.players.size():return false
	var owner:=_voice_hero(e,view)
	if ZhuJiVoice.claims(owner, e): return ZhuJiVoice.stream(e) != null
	var prefs:=Prefs.live()
	var skin:String=prefs.skin_for(owner)
	if e.kind=="death":return Voice.death(owner,skin,prefs.skin_voices)!=null
	var spell:=int(e.get("native_spell_id",-1))
	if not HeroPCVoice.routes(owner,spell).is_empty():
		return not HeroPCVoice.for_event(owner,e).is_empty()
	if e.get("native_voice_unmapped",false):return false
	return C.PC_SKILL_VOICES.has(e.skill) or Voice.skill(owner,e.skill,skin,prefs.skin_voices,int(e.seq))!=null


func _duel30_voice_batch(events:Array[Dictionary],view:Dictionary)->bool:
	if view.get("mode_id")!="pc_supreme_1v1" or not events.any(func(e:Dictionary)->bool:return e.get("native_spell_id",-1) in [4063,4064,4065,4066]):return false
	if view.get("replay",false) and not view.get("playing",false):return true
	# Do not replace the killer's line with the following death notice in the same publish.
	var prefs:=Prefs.live()
	for e:Dictionary in events:
		if e.kind not in ["skill","death"] or not e.has("duel30_hero"):continue
		var owner:=String(e.duel30_hero);var skin:String=prefs.skin_for(owner);var stream:AudioStream
		if e.kind=="death":stream=Voice.death(owner,skin,prefs.skin_voices)
		else:
			var spell:=int(e.get("native_spell_id",-1))
			var takes:=HeroPCVoice.at_moment(owner,spell,int(e.get("native_sound_time",0)))
			if not e.has("native_sound_time"):stream=Voice.linked_skill(owner,String(e.skill),skin,prefs.skin_voices,int(e.seq))
			if stream==null and not takes.is_empty():stream=HeroPCVoice.stream_for(takes,int(e.seq))
		if stream!=null:_dx_pending.append(stream)
	if not _dx_active and not _dx_pending.is_empty():_next_dx_voice()
	return true

func _dx_voice_batch(events:Array[Dictionary],view:Dictionary)->bool:
	var selected:Array[AudioStream]=[]
	var any_dx:=false
	for e:Dictionary in events:
		if e.kind=="death":return false
		if e.kind!="skill" and not (e.kind=="strategy_result" and e.get("native_spell_id")==1186):continue
		var a:=int(e.get("actor",-1));var spell:=int(e.get("native_spell_id",-1))
		if a<0 or a>=view.players.size():return false
		var owner:String=view.players[a].hero
		# 病论支付「疠」时，原生事件立即触发济世。两段原主声线均有声明；
		# 保持真实发表顺序，不让紧随的济世把已经生效的病论盖掉。
		if not ((owner=="pc_hero_783" and spell in [1250,1251,1252,1253,1254,1255]) or (owner=="pc_hero_685" and spell==1186) or (owner=="pc_hero_576" and spell in [875,877])):return false
		any_dx=true
		if view.get("replay",false) and not view.get("playing",false):continue
		var takes:=HeroPCVoice.at_moment(owner,spell,int(e.get("native_sound_time",0)))
		if takes.is_empty():continue
		var node_skin:String=Prefs.live().skin_for(owner)
		var seq:=int(e.seq)
		var audio:AudioStream=Voice.linked_skill(owner,String(e.skill),node_skin,Prefs.live().skin_voices,seq) if not e.has("native_sound_time") else null
		if audio==null:audio=HeroPCVoice.stream_for(takes,seq)
		if audio!=null:selected.append(audio)
	if not any_dx:return false
	_dx_pending.append_array(selected)
	if not _dx_active and not _dx_pending.is_empty():_next_dx_voice()
	return true

## Retail GameAnimLogic submits spellSoundPlay per activation. A Godot command
## may publish several such activations together (e.g. 苦肉 -> 诈降); the last
## one must not erase earlier cues. Use the existing single narration channel,
## preserving resolution order, exact playTime and any linked, untimed skin.
func _published_voice_chain(events:Array[Dictionary],view:Dictionary)->bool:
	if view.get("replay",false) and not view.get("playing",false):return false
	var cues:Array[Dictionary]=[]
	for event in events:
		if event.kind=="death" or event.kind=="skill" or (event.kind=="strategy_result" and event.get("native_spell_id")==1186):
			if event.get("native_spell_id",-1)==1250 and event.get("native_sound_time",0)==0:continue
			cues.append(event)
	if cues.size()<2 and not _dx_active:return false
	var selected:Array[AudioStream]=[]
	var prefs:=Prefs.live()
	for ev in cues:
		var seat:=int(ev.get("actor",-1))
		if seat<0 or seat>=view.players.size():continue
		var owner:=_voice_hero(ev,view)
		var skin:String=prefs.skin_for(owner)
		var stream:AudioStream
		if ZhuJiVoice.claims(owner, ev):
			stream = ZhuJiVoice.stream(ev)
		elif ev.kind=="death":
			stream=Voice.death(owner,skin,prefs.skin_voices)
		else:
			var seq:=int(ev.seq);var spell:=int(ev.get("native_spell_id",-1))
			if not HeroPCVoice.routes(owner,spell).is_empty():
				var takes:=HeroPCVoice.for_event(owner,ev)
				if takes.is_empty():continue
				if not ev.has("native_sound_time"):stream=Voice.linked_skill(owner,String(ev.skill),skin,prefs.skin_voices,seq)
				else:stream=HeroPCVoice.timed_skin(owner,ev,skin,prefs.skin_voices)
				if stream==null:stream=HeroPCVoice.stream_for(takes,seq)
			elif not ev.get("native_voice_unmapped",false):
				if C.PC_SKILL_VOICES.has(ev.skill):
					stream=Assets.get_local("original_pc/skill_windows/SKILL_%s_%d.mp3"%[C.PC_SKILL_VOICES[ev.skill],1+seq%2]) as AudioStream
				else:stream=Voice.skill(owner,ev.skill,skin,prefs.skin_voices,seq)
		if stream!=null:selected.append(stream)
	if not _dx_active and selected.size()<2:return false
	_dx_pending.append_array(selected)
	if not _dx_active:_next_dx_voice()
	return true

func _next_dx_voice()->void:
	_dx_active=false
	if _dx_pending.is_empty():return
	if not _enabled or Prefs.live().audio_level("voice")==0:
		_dx_pending.clear();return
	_dx_active=true
	_play(voice,_dx_pending.pop_front())

func preview_hand_card(card:Dictionary,speaker:Dictionary)->void:
	_clear_card_preview()
	if card.is_empty() or not _enabled or not Prefs.live().hand_pick_voice or Prefs.live().audio_level("voice")==0:return
	var path:=CardCalls.path(card.type,card.get("nature",""),speaker)
	if path.is_empty():return
	_last_pick_id=int(card.id)
	_last_pick_seat=int(speaker.get("id",-1))
	_play(_card_pick,Assets.get_local(path) as AudioStream)


func _present_pc_equip_landings(events: Array[Dictionary], view: Dictionary) -> void:
	if (_equip_fx.stream == null or Prefs.live().audio_level("effects") == 0
			or (view.get("replay", false) and not view.get("playing", false))):
		return
	# Retail EquipArea.addCard → GameAnimEffect.playEquipCardAnim:332–335.
	# Only a new accepted landing, not hand selection, removal, or a failed equip.
	for event in events:
		if event.kind == "equip":
			_equip_fx.play()


func _stop_equip_triggers() -> void:
	for lane in _equip_triggers.values():
		lane.stop()


func _present_pc_equip_triggers(events: Array[Dictionary], view: Dictionary) -> void:
	if not EquipTrigger.accepts(view) or Prefs.live().audio_level("effects") == 0:
		return
	for event in events:
		var key := EquipTrigger.event_key(event, view.players.size(), view)
		if key.is_empty():
			continue
		var lane := _equip_triggers.get(key) as AudioStreamPlayer
		if lane == null:
			var stream := Assets.get_local(EquipTrigger.sound_path(key)) as AudioStream
			if stream == null:
				continue
			lane = _channel("EquipTrigger_" + key)
			lane.max_polyphony = 4
			lane.stream = stream
			_equip_triggers[key] = lane
			_apply_levels()
		lane.play()


func _present_pc_card_calls(events:Array[Dictionary],view:Dictionary)->void:
	if (view.get("replay",false) and not view.get("playing",false)) or Prefs.live().audio_level("voice")==0:
		_stop_card_calls()
		return
	for e:Dictionary in events:
		if e.kind not in ["use","respond"]:continue
		var actor:=int(e.get("actor",-1))
		if actor<0 or actor>=view.players.size():continue
		var path:=CardCalls.path(e.get("card",""),e.get("nature",""),view.players[actor])
		if path.is_empty():continue
		# A still-speaking preview and immediate confirmation of that same local copy are one call.
		# A response or an AI using another copy is never silenced by the preview.
		var selected_by_actor := actor == _last_pick_seat and actor == int(view.get("viewer", 0))
		if selected_by_actor:
			var already: bool = e.kind == "use" and _card_pick.playing and _last_pick_id >= 0 \
				and _last_pick_id == int(e.get("shown", {}).get("id", -1)) \
				and _card_pick.stream.resource_path == Assets.path_for(path)
			if already:
				# Keep its tail audible; consume only this dedup token.
				_last_pick_id = -1
				_last_pick_seat = -1
				continue
			_clear_card_preview()
		var stream:=Assets.get_local(path) as AudioStream
		if stream!=null:_play_card_call(stream)


func _play_card_call(stream: AudioStream) -> void:
	# Retail framework.audio.playSound gives each accepted call its own audio ID.
	# A counterspell can start immediately without cutting off the previous word.
	var oldest := _card_call_players[0]
	for player in _card_call_players:
		if not player.playing:
			_play(player, stream)
			return
		if player.get_playback_position() > oldest.get_playback_position():
			oldest = player
	# Only drop the oldest call if the local concurrency limit is saturated.
	_play(oldest, stream)


func _stop_card_calls() -> void:
	for player in _card_call_players:
		player.stop()
	_clear_card_preview()


func _clear_card_preview() -> void:
	_card_pick.stop()
	_last_pick_id = -1
	_last_pick_seat = -1


func play_menu(key: String) -> void:
	if key == "mvp_close":
		if _impact_fx.stream != null and _impact_fx.stream.resource_path == Assets.path_for(MVP_CUE):
			_impact_fx.stop()
		return
	if not _enabled or Prefs.live().audio_level("effects") <= 0:
		return
	match key:
		"pc_portrait_tiny", "pc_deck_tiny":
			_play(_menu_fx, Assets.get_local("original_pc/portrait_actions/TinyButton.mp3") as AudioStream)
		"cx_gain", "cx_loss":
			_play(_menu_fx, Assets.get_local("original_pc/chongxu/" + ("addScore.mp3" if key == "cx_gain" else "reduceScore.mp3")) as AudioStream)
		"label", "caidan", "xuanzhe":
			_play(_menu_fx, Assets.get_local("original_pc/demo_card_sounds/passbutton.mp3") as AudioStream)
		"mvp_open", "pc_finish_fail", "pc_finish_win":
			var path: String = {"mvp_open": MVP_CUE, "pc_finish_fail": "original_pc/result/Fail.mp3",
				"pc_finish_win": "original_pc/result/Win.mp3"}[key]
			_play(_impact_fx, Assets.get_local(path) as AudioStream)


func preview_voice(stream: AudioStream) -> void:
	_dx_pending.clear();_dx_active=false
	if Prefs.live().audio_level("voice") > 0:
		_play(voice, stream)


func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
	if stream != null:
		player.stream = stream
		player.play()
