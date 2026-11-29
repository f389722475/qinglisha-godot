extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Real military-eight, first local 出牌阶段. Test the cast transaction,
## not the already-verified 102 rendering of the final group.
const Gn := preload("res://rules/pc_native_mougong_ganning_rules.gd")
const AI := preload("res://rules/identity_ai.gd")
const Zone := preload("res://content/pc_skill_zone.gd")
const PEER := 7


func _run() -> void:
	var save_to := ""
	var verify := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="): save_to = arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="): verify = arg.trim_prefix("--verify-legacy=")
	var ok := baseline(save_to) if not save_to.is_empty() else (
		verify_old(verify) and session_cast() and continue_to_discard())
	print(("PC_QIXI_104_LEGACY_" if not save_to.is_empty() else "PC_QIXI_104_RULES_")
		+ ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func start_cast() -> bool:
	k = K.new()
	var heroes := [643,4,5,7,8,9,10,3].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	roles[0] = "nei"
	roles[PEER] = "zhu"
	var deck: Array = []
	for id: int in 120:
		deck.append(["heart", id % 13 + 1, {0:"zhuge",1:"baiyin",6:"lebu"}.get(id,"tao")])
	return (check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":roles,"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"real military eight")
		and reach(PEER,"play") and play("use",0,PEER) and play("use",1,PEER)
		and play("end") and reach(0,"play") and play("use",6,PEER))


func guess(suit: String) -> bool:
	for op: Dictionary in decision().get("options", []):
		if op.get("guess") == suit: return check(submit(op.id).ok,"real color reply " + suit)
	return check(false,"missing guess " + suit)


func baseline(path: String) -> bool:
	if not (path.is_absolute_path() and not FileAccess.file_exists(path)
		and start_cast() and k._military_form_revision == "native-military-forms-38"
		and play(Gn.PLAY) and decision().get("stage") == "qixi_peer" and play("choose_peer",-1,PEER)
		and guess("spade") and play("qixi_stop")):
		return false
	var zone: Dictionary = decision().get("pc_skill_zone",{})
	if not check(not zone.is_empty() and submit(Zone.group_id(PackedStringArray([zone.equip.weapon.id]))).ok,
		"historical two-step cast and still the 102 batch discard"): return false
	var record := k.replay_record()
	if not check(REPLAY.validate_replay(JSON.parse_string(JSON.stringify(record)),true).ok,
		"forms38 strict independent legacy replay before writing"): return false
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(record,"  "))
	file.close()
	return true


func verify_old(path: String) -> bool:
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return check(old is Dictionary and old.form_rules == "native-military-forms-38"
		and REPLAY.validate_replay(old,true).ok, "validated unmodified main forms38 recording through forms39 runtime")


func qixi_casts() -> Array:
	return decision().get("options",[]).filter(func(row: Dictionary) -> bool:
		return row.action == Gn.PLAY and row.skill == Gn.QI)


func strict() -> bool:
	var record: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(record is Dictionary and record.form_rules == k._military_form_revision
		and k._native_104_skill_cast_rules()
		and REPLAY.validate_replay(record,true).ok and k.audit_zones().is_empty(),
		"target-bound revision tape and physical zone integrity out of a recreated engine")


func session_cast() -> bool:
	if not start_cast(): return false
	var old := decision()
	var count: int = k.replay_record().commands.size()
	var allowed := qixi_casts()
	if not check(allowed.size() == 7 and allowed.all(func(row: Dictionary) -> bool:
		return row.card == -1 and row.target in [1,2,3,4,5,6,7]), "only real living other targets offered, no targetless use"):
		return false
	var ai := AI.pick(k.view_for(0))
	if not check(allowed.any(func(row: Dictionary) -> bool: return row.id == ai.id),
		"AI can cast from the same offered target-bound receipts"):
		return false
	var choice := offer(Gn.PLAY,-1,PEER)
	var targetless := k._opt(Gn.PLAY,-1,-1,Gn.QI,Gn.QI)
	var self_cast := k._opt(Gn.PLAY,-1,0,Gn.QI,Gn.QI)
	if not check(not submit(targetless.id).ok and not submit(self_cast.id).ok
		and not k.submit(PEER,old.request_id,old.revision,choice.id).ok
		and not k.submit(0,int(old.request_id)-1,old.revision,choice.id).ok
		and k.replay_record().commands.size() == count and decision().request_id == old.request_id,
		"targetless, self, opponent and stale casts cannot consume the skill"):
		return false
	host = Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var accepted_once := host.local_choice(old.request_id,old.revision,choice.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	var pending := decision()
	if not check(accepted_once and k.replay_record().commands.size() == count+1
		and pending.get("stage") == "qixi_guess" and pending.get("actor") == PEER and int(pending.source) == 0
		and k.view_for(0).decision.is_empty() and k.view_for(1).decision.is_empty(),
		"actual Godot MatchSession commits one selected-seat cast, directly enters private target reply"):
		return false
	if not guess("heart"): return false
	var reveals: Array = k.view_for(1).events.filter(func(event: Dictionary) -> bool:
		return event.kind == "hand_revealed" and event.get("skill") == Gn.QI)
	return check(decision().kind == "play" and qixi_casts().is_empty() and reveals.size() == 1,
		"success emits original rule's reveal event once and refuses another use in the same phase") and strict()


func continue_to_discard() -> bool:
	if not (start_cast() and play(Gn.PLAY,-1,PEER) and guess("spade") and play("qixi_stop")): return false
	var n: int = k.replay_record().commands.size()
	var zone: Dictionary = decision().get("pc_skill_zone",{})
	if not check(zone.get("group") == {"min":1,"max":1}, "new cast still enters the established exact group on a failed guess"):
		return false
	return check(submit(Zone.group_id(PackedStringArray([zone.equip.weapon.id]))).ok
		and k.replay_record().commands.size() == n+1 and k._players[PEER].weapon == -1
		and k._players[PEER].armor == 1 and decision().kind == "play" and qixi_casts().is_empty(),
		"one completed receipt resolves only the chosen equipment and leaves no second same-phase cast") and strict()
