extends "res://tests/test_pc_sifeng_distribution.gd"
## Exact stock three-card recovery. The small residual path is not parity evidence.

const Zone := preload("res://content/pc_skill_zone.gd")
const IDS := [36,34,35]
const RECEIPT := "pc_zone_group:c36,c34,c35"


func _verify_prechange() -> bool:
	var capture := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--forms23="): capture = arg.trim_prefix("--forms23=")
	if not check(not capture.is_empty(),"provide the two pre-change forms23 captures using --forms23="): return false
	var taken := {
		"01-ordered-three-before-choice.json": "1dc799eb6e270a0530c04857159697c0c862b03b1ae46e10d60ec40a5c6dc5bf",
		"02-legacy-take-three-done.json": "60845be3f84c8e08ff61c2818e4749990b118cd71798de1322de4ba5ce0699a1",
	}
	for name: String in taken:
		var record: Variant = JSON.parse_string(FileAccess.get_file_as_string(capture.path_join(name)))
		if not check(record is Dictionary and record.get("form_rules","")=="native-military-forms-23"
				and record.get("hash","")==taken[name] and Legacy.validate_replay(record,true).ok,
				"strict independent 082 forms23 replay "+name): return false
	return true


func _three_until_finish() -> bool:
	if not start(): return false
	if not check(k._native_083_skill_cast_rules(),"default kernel inherits real forms24 recovery gate (no fixture overrides)"): return false
	var seats: Array[int] = [1]
	if not check(submit(TargetDraft.option_id(seats)).ok
			and submit(Distribution.option_id(seats,[IDS])).ok, "one selected peer receives all three in true deck order chosen by the user"):
		return false
	return reach(0,Cao.ASK,"si_finish") and check(Cao._queue(k,1,0)==IDS,"stays in the actual player pile until the receiver ends their turn")


func _recovery() -> bool:
	if not _three_until_finish(): return false
	var before := decision()
	var prior_hand: Array = k._players[0].hand.duplicate()
	var n: int = k.replay_record().commands.size()
	if not choose("take_pile"): return false
	var opened := decision()
	var zone: Dictionary = opened.get("pc_skill_zone",{})
	if not check(opened.kind==Cao.ASK and opened.stage==Cao.SI_RECOVER and opened.request_id!=before.request_id
			and opened.revision==before.revision+1 and k.replay_record().commands.size()==n+1
			and k._players[0].hand==prior_hand and Cao._queue(k,1,0)==IDS and k.audit_zones().is_empty(),
			"first real choice only opens a separate chooser; no transfers, no half-commit"):
		return false
	if not check(not zone.is_empty() and zone.spell==1642 and zone.target==1 and zone.flags==Zone.HAND
			and zone.group=={"min":3,"max":3} and zone.clock and zone.pass=="" and zone.get("sifeng_recover",false)
			and zone.tip=="请选择获得3张牌" and opened.get("pc_reply_clock",false)
			and zone.hand.map(func(card: Dictionary) -> int: return int(card.face.id))==IDS
			and zone.hand.all(func(card: Dictionary) -> bool: return card.card_tip=="伺锋")
			and opened.options.size()==1 and opened.options[0].id==RECEIPT,
			"exact three real faces; private source tips, no cancel, dialogue-owned decision clock"):
		return false
	for view: int in [1,2,7]:
		check(k.view_for(view).decision.is_empty() and stored(1,view).count==3 and not stored(1,view).has("faces"),
			"other view %d reads only the existing public count" % view)
	check(k.view_for(1).events.all(func(e: Dictionary) -> bool: return e.get("kind","")!="general_take" or e.get("skill","")!=Cao.SI),
		"choosing to recover has not emitted a gain")
	var hash_before := k.fingerprint()
	for forged: String in ["pc_zone_group:","pc_zone_group:c36,c34","pc_zone_group:c34,c36,c35",
			"pc_zone_group:c36,c36,c35","pc_zone_group:c36,c34,c99","pc_zone_group:c36,c34,c35,c4",
			"take_pile:-1:1:shi_sifeng:shi_sifeng",TargetDraft.CANCEL]:
		check(not submit(forged).ok and k.fingerprint()==hash_before and decision().request_id==opened.request_id,
			"reject malformed or cross-stage recovery "+forged)
	check(not k.submit(1,opened.request_id,opened.revision,RECEIPT).ok
		and not k.submit(0,before.request_id,before.revision,RECEIPT).ok
		and k.fingerprint()==hash_before,"foreign actor and stale first-stage receipt both fail without mutation")
	var bot := Ai.pick(k.view_for(0))
	check(bot.get("id")==RECEIPT,"AI/timeout receive the one eligible complete batch, not a synthetic pick")
	if not check(submit(RECEIPT).ok and k.replay_record().commands.size()==n+2
			and k.replay_record().commands.back().option==RECEIPT and k._players[0].hand==prior_hand+IDS
			and Cao._queue(k,1,0).is_empty() and not decision().get("pc_skill_zone",{}).get("sifeng_recover",false)
			and k.audit_zones().is_empty() and k.view_for(0).hand.all(func(face: Dictionary) -> bool: return not face.has("card_tip")),
			"one confirmation moves three cards in row order; picker and tags do not follow them into hand"):
		return false
	var take: Array = k.view_for(1).events.filter(func(e: Dictionary) -> bool: return e.get("kind","")=="general_take" and e.get("skill","")==Cao.SI)
	check(take.size()==1 and take[0].amount==3 and not take[0].has("shown") and not take[0].has("ids"),
		"opponents see a single anonymous count receipt")
	return check(Legacy.validate_replay(k.replay_record(),true).ok,"current full three-card choice and reply strictly reproduce")


func _burn() -> bool:
	if not _three_until_finish(): return false
	var hp: int = k._players[1].hp
	return choose("burn_pile") and check(k._players[1].hp==hp-1 and Cao._queue(k,1,0).is_empty()
		and IDS.all(func(id: int) -> bool: return id in k._discard) and k.audit_zones().is_empty()
		and decision().get("stage","")!=Cao.SI_RECOVER, "alternative direct damage still discards all three without opening recovery")


func _run() -> void:
	var ok := _verify_prechange() and _recovery() and _burn()
	if ok and not errors: print("PC_083_SIFENG_RECOVERY_RULE_PASS")
	quit(0 if ok and not errors else 1)
