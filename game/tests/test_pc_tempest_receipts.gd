extends SceneTree
## Real military-8 legal commands; no injected damage, link, HP, or skill counters.
const K := preload("res://rules/match_kernel.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Military := preload("res://content/pc_military_identity.gd")
const T := preload("res://rules/pc_native_divine_tempest_rules.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const Replay := preload("res://rules/replay_codec.gd")
const BattleAudio := preload("res://presentation/battle/battle_audio.gd")
const Voice := preload("res://appearance/pc_hero_voice.gd")
const G := preload("res://appearance/local_resources.gd")
const Prefs := preload("res://application/client_preferences.gd")

class ObservedAudio extends BattleAudio:
	var heard: Array[String] = []

	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		if player == voice and stream != null:
			heard.append(stream.resource_path.get_file())
		super._play(player, stream)

var _k: K
var _fail := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if _start():
		_scenario()
	if not _fail:
		print("PC_TEMPEST_081_NATURAL_JOIN_PASS")
	quit(1 if _fail else 0)


func _start() -> bool:
	var heroes := [900, 9, 3, 10, 14, 19, 25, 26].map(func(id: int) -> String: return Heroes.key(id))
	var deck: Array = []
	for i in 150:
		var row := ["heart", i % 13 + 1, "shan"]
		if i == 0:
			row = ["heart", 10, "sha"]
		elif i in [1, 4]:
			row = ["spade", 7 + i, "sha", "thunder"]
		deck.append(row)
	_k = K.new()
	return _expect(_k.start_military_hero_batch(81, heroes[0], Military.EIGHT,
		{"roles": Military.roles(Military.EIGHT), "heroes": heroes, "deck": deck}, Heroes.REVISION_B5_V1), "fixed stock legal military-8")


func _scenario() -> void:
	if not (_reach(0, "play") and _act("use", 0, 1) and _thunder_chain(1) and _reach(1, "dodge")):
		return
	var source_view: Dictionary = _k.view_for(0)
	var link := _event("link_changed", 1599)
	_expect(not link.is_empty() and link.actor == 0 and link.target == 1 and link.linked
		and source_view.players[1].get("pc_tingwei_link_source", -1) == 0
		and _k.view_for(4).players[1].get("pc_tingwei_link_source", -1) == 0, "source provenance is public and attached only to the real link")
	_voice_receipts(link)
	if not _act("pass"):
		return
	var hit := _event("damage", 1598)
	_expect(not hit.is_empty() and hit.actor == 0 and hit.target == 1 and hit.amount == 1 and hit.nature == "thunder"
		and not _k.view_for(0).players[1].has("pc_tingwei_link_source"), "committed hit1 and damage-cleared existing special chain")
	if not (_reach(1, "play") and _act("use", 4, 0) and _reach(0, "dodge")):
		return
	var before: Dictionary = _k.view_for(0)
	if not _act("pass"):
		return
	var after: Dictionary = _k.view_for(0)
	var prevented := _event("damage_prevented", 1598)
	_expect(not prevented.is_empty() and prevented.actor == 1 and prevented.target == 0
		and after.players[0].hp == before.players[0].hp and after.hand.size() == before.hand.size() + 1
		and not after.events.any(func(e: Dictionary) -> bool: return e.seq >= prevented.seq and e.kind == "heal"),
		"actual incoming thunder gives the prevent visual and draws, never restores HP")
	if not (_reach(0, "play") and _act("use", 1, 7) and _thunder_chain(7) and _reach(7, "dodge") and _act("pass")):
		return
	var strong := _event("damage", 1598)
	_expect(not strong.is_empty() and strong.actor == 0 and strong.target == 7 and strong.amount == 2
		and T._ting(_k, 0) == 8, "printed thunder makes actual damage2; only confirmed targets awarded eight Ting across turns")
	if not (_reach(0, "play") and _act("end") and _reach(0, T.ASK, "silence_target")):
		return
	_expect(_event("skill", 1600).is_empty(), "request showing is not a confirmed eclipse")
	if not _act("silence_target", -1, 2):
		return
	var eclipse := _event("skill", 1600)
	_expect(not eclipse.is_empty() and eclipse.actor == 0 and eclipse.target == 2 and eclipse.get("native_spell_id") == 1600
		and T._ting(_k, 0) == 0, "confirmed eclipse captures original acting/target seats and spends real Ting")
	_expect(_k.audit_zones().is_empty() and Replay.validate_replay(_k.replay_record(), true).ok, "strict native-form22 replay and physical cards conserved")
	print("PC_TEMPEST_081_NATIVE_SEQUENCE ", JSON.stringify({"hit1": hit, "prevent": prevented, "hit2": strong, "eclipse": eclipse}))


func _voice_receipts(link: Dictionary) -> void:
	if link.is_empty():
		return
	var prior := {"kind": "skill", "seq": int(link.seq) - 1, "actor": 0, "skill": T.WEI}
	var ordinary := {"kind": "link_changed", "seq": int(link.seq) + 1, "actor": 0, "target": 7, "reason": "tiesuo", "linked": true}
	var unlinked := link.duplicate()
	unlinked.linked = false
	var events: Array[Dictionary] = [prior, ordinary, link, unlinked]
	var audio_events := BattleAudio._with_tingwei_chain_voice(events, 8)
	if not _expect(events.size() == 4 and audio_events.size() == 5 and events[2].kind == "link_changed",
		"voice-only routing preserves original tape, true link once, no link/unlink substitute"):
		return
	var cue := audio_events[3]
	var takes := Voice.for_event(cue.native_skill_hero, cue)
	_expect(cue.actor == 0 and cue.seq == link.seq and audio_events[4] == unlinked
		and takes.map(func(row: Array) -> String: return String(row[0])) == ["SKILL_1599_900_3.mp3", "SKILL_1599_900_4.mp3"], "select exact source playTime=2 and no previous/next bucket substitution")
	for take: Array in takes:
		_expect(FileAccess.get_sha256(G.path_for("original_pc/hero_voices/" + String(take[0]))) == take[1], "unchanged actual stock audio " + take[0])
	var stream := Voice.stream_for(takes, int(cue.seq))
	_expect(stream is AudioStreamMP3 and stream.get_length() > 0.0, "group2 route resolves playable source stream")
	if "--isolated-prefs" not in OS.get_cmdline_user_args():
		return
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 0)
	Prefs.live().choose_audio_level("voice", 100)
	var audio := ObservedAudio.new()
	audio.music = AudioStreamPlayer.new()
	audio.voice = AudioStreamPlayer.new()
	audio.add_child(audio.music)
	audio.add_child(audio.voice)
	root.add_child(audio)
	var view := _k.view_for(0)
	view.replay = false
	view.playing = false
	var live: Array[Dictionary] = [ordinary, link, unlinked]
	audio.present(live, view, "", true)
	_expect(audio.heard.size() == 1 and audio.heard[0] in ["SKILL_1599_900_3.mp3", "SKILL_1599_900_4.mp3"]
		and audio.voice.stream == stream, "BattleAudio publishes the source take on the existing player")
	audio.stop_battle()
	audio.heard.clear()
	view.replay = true
	audio.present(live, view, "", true)
	_expect(audio.heard.is_empty(), "paused replay cannot re-announce a historical chain")
	view.replay = false
	Prefs.live().choose_audio_level("voice", 0)
	audio.present(live, view, "", true)
	_expect(audio.heard.is_empty(), "voice mute independent of chain visual")
	audio.queue_free()


func _thunder_chain(target: int) -> bool:
	if not _reach(0, T.ASK, "thunder_choose"):
		return false
	var selected: Array[int] = [target]
	if not _send(Draft.option_id(selected)) or not _reach(target, T.ASK, "thunder_pick"):
		return false
	var pick: Dictionary = _decision().pc_tingwei_choice
	return _send(pick.ids[0])


func _decision() -> Dictionary:
	var seat := _k.waiting_seat()
	return _k.view_for(seat).decision if seat >= 0 else {}


func _reach(seat: int, kind: String, stage := "") -> bool:
	for _i in 160:
		var d := _decision()
		if d.get("actor") == seat and d.get("kind") == kind and (stage.is_empty() or d.get("stage") == stage):
			return true
		var legal := _option("end")
		if legal.is_empty(): legal = _option("pass")
		if legal.is_empty():
			# Preserve the planned physical cards by discarding a later dealt card first.
			var drops: Array = d.get("options", []).filter(func(o: Dictionary) -> bool: return o.action == "discard")
			drops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.card) > int(b.card))
			if not drops.is_empty(): legal = drops[0]
		if legal.is_empty() or not _send(legal.id):
			break
	return _expect(false, "reachable seat %d %s/%s from %s" % [seat, kind, stage, _decision()])


func _option(action: String, card := -1, target := -1) -> Dictionary:
	for option: Dictionary in _decision().get("options", []):
		if option.action == action and (card < 0 or option.card == card) and (target < 0 or option.target == target):
			return option
	return {}


func _act(action: String, card := -1, target := -1) -> bool:
	var op := _option(action, card, target)
	return _expect(not op.is_empty() and _send(op.id), "%s card%d target%d" % [action, card, target])


func _send(id: String) -> bool:
	var d := _decision()
	return _expect(_k.submit(int(d.actor), int(d.request_id), int(d.revision), id).ok, "legal documented command " + id)


func _event(kind: String, spell: int) -> Dictionary:
	var list: Array = _k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == kind and e.get("native_animation_spell_id") == spell)
	return list[-1] if not list.is_empty() else {}


func _expect(ok: bool, message: String) -> bool:
	if not ok:
		_fail = true
		push_error("PC_TEMPEST_081_RECEIPTS " + message)
	return ok
