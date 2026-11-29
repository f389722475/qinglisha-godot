extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## A real local military-8 room only: prescribed roster/deck, no patched state.
const Dao := preload("res://rules/pc_native_shi_yuji_rules.gd")
const AI := preload("res://rules/identity_ai.gd")


func _boot(own: bool, first := "sha", unarmed_defender := false) -> bool:
	var roster := ([825, 3, 9, 10, 14, 19, 25, 28] if own else [3, 825, 9, 10, 14, 19, 25, 28]).map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id: int in range(140):
		var kind: String = {0:first,1:"qinggang",3:"sha",8:"sha"}.get(id,"shan")
		if unarmed_defender and id in [4,5,6,7]: kind = "shunshou"
		deck.append(["heart" if id % 2 == 0 else "club",id % 13 + 1,kind])
	k = K.new()
	return check(k.start_military_hero_batch(81,roster[0],M.EIGHT,{"roles":M.roles(M.EIGHT),
		"heroes":roster,"deck":deck},H.REVISION_B5_V1) and k._native_084_skill_cast_rules(),
		"natural military-8 seed81 inherits the authoritative DaoZhuan gate") and reach(0,"play")


func _source(key: String) -> Dictionary:
	for row: Dictionary in decision().get("pc_daozhuan",{}).get("sources",[]):
		if row.key==key: return row
	return {}


func _wire(key: String, form: String, target: int, nature := "") -> String:
	for opt: Dictionary in _source(key).get("offers",[]):
		if opt.form==form and opt.target==target and opt.nature==nature: return opt.id
	return ""


func _events(kind: String, seat := 0) -> Array:
	return k.view_for(seat).events.filter(func(x: Dictionary) -> bool: return x.kind==kind)


func _strict() -> bool:
	return check(REPLAY.validate_replay(k.replay_record(),true).ok and k.audit_zones().is_empty(),"preserved exact command replay and physical zone ownership")


func _test_bad(wires: Array[String], other: int) -> bool:
	var d := decision()
	var hash := k.fingerprint()
	var commands: int = k.replay_record().commands.size()
	for wire: String in wires:
		check(not submit(wire).ok and k.fingerprint()==hash and decision().request_id==d.request_id and k.replay_record().commands.size()==commands,
			"invalid receipt leaves state/RNG/commands untouched: "+wire)
	var legal: String = d.pc_daozhuan.sources[0].offers[0].id
	return check(k.submit(other,d.request_id,d.revision,legal).get("reason")=="wrong_actor"
		and k.submit(d.actor,d.request_id,d.revision-1,legal).get("reason")=="stale_request"
		and k.fingerprint()==hash, "foreign actor and stale decision can't reserve a payment")


func _fire() -> bool:
	if not _boot(true): return false
	var d := decision()
	var dto: Dictionary = d.get("pc_daozhuan",{})
	var wire := _wire("0:c0","sha",1,"fire")
	if not check(not dto.is_empty() and dto.actor==0 and dto.turn_seat==0 and dto.kind=="play" and dto.amount==1
			and dto.hidden_count==0 and 0 in dto.own_ids and _source("0:c0").zone=="hand" and _source("0:c0").face.id==0
			and wire=="pc_daozhuan_commit:0:c0:sha:f:1" and k.view_for(3).decision.is_empty(),
			"private same-request own hand source drives true virtual elemental form relation"): return false
	var bad: Array[String] = [
		"pc_native_daozhuan:-1:1:sha:shi_daozhuan:fire","dao_pay:0:0:sha:shi_daozhuan",
		"pc_daozhuan_commit:0:h:sha:f:1","pc_daozhuan_commit:0:c00:sha:f:1",
		"pc_daozhuan_commit:1:c4:sha:f:1","pc_daozhuan_commit:0:c0:shan:t:1",
		"pc_daozhuan_commit:0:c0:sha:f:94720381635","pc_daozhuan_commit:0:c0:sha:f:",
		"pc_daozhuan_commit:0:c0:shunshou:n:1","pc_daozhuan_commit:0:c0:sha:x:1",
	]
	if not _test_bad(bad,1): return false
	var count: int = k.replay_record().commands.size()
	if not check(submit(wire).ok and k.replay_record().commands.size()==count+1
			and k.replay_record().commands.back().option==wire and not (decision().kind==Dao.ASK and decision().get("stage")=="dao_pay"),
			"one true wire resolves the discard and declaration without dao_pay user request"): return false
	var cost: Dictionary = _events("card_put_discard").back()
	var use: Dictionary = _events("use").back()
	var state: Dictionary = k.view_for(0).players[0].daozhuan
	if not check(cost.skill==Dao.DAOSKILL and cost.target==0 and cost.shown.id==0 and 0 in k._discard
			and use.virtual and use.card=="sha" and use.nature=="fire" and use.materials.is_empty()
			and use.skill_form==Dao.DAOSKILL and not use.has("shown") and state.round_locked and state.turn_spent,
			"physical #0 discarded separately, materialless Fire Sha true public event and active-payer round lock"): return false
	return _strict()


func _response(payer: String) -> bool:
	if not _boot(false): return false
	if payer=="equip" and not play("use",1): return false
	if not (play("use",0,1) and reach(1,"dodge")): return false
	var d := decision()
	var dto: Dictionary = d.get("pc_daozhuan",{})
	var dark := _source("0:h")
	var old_hand: Array = k._players[0].hand.duplicate()
	var self_hand: Array = k._players[1].hand.duplicate()
	if not check(not dto.is_empty() and dto.kind=="dodge" and dto.actor==1 and dto.turn_seat==0
			and dto.hidden_count==old_hand.size() and dto.hidden_count==k.view_for(1).players[0].hand_count
			and not dark.has("face") and not dark.has("card") and not dark.has("slot")
			and dark.zone=="hidden" and dark.offers.size()==1 and not d.has("pc_material_edit")
			and k.view_for(0).decision.is_empty() and k.view_for(7).decision.is_empty(),
			"anonymous opposing backs project count without ID or face, only to the actual responding seat"): return false
	var rejects: Array[String] = [
		"pc_daozhuan_commit:0:c%d:shan:n:1" % old_hand[0],"pc_daozhuan_commit:2:c8:shan:n:1",
		"pc_daozhuan_commit:1:h:shan:n:1","pc_daozhuan_commit:0:h:shan:n:0",
	]
	if not _test_bad(rejects,0): return false
	var before_commands: int = k.replay_record().commands.size()
	var key := {"equip":"0:c1","hidden":"0:h","self":"1:c4"}[payer] as String
	if payer=="equip":
		var item := _source(key)
		if not check(item.zone=="equip" and item.slot=="weapon" and item.card==1 and item.face.id==1,"the other visible weapon remains a public physical candidate"): return false
	var id := _wire(key,"shan",1)
	if not check(not id.is_empty() and submit(id).ok and k.replay_record().commands.size()==before_commands+1,
			"single atomic legal Shan from "+payer): return false
	var cost: Dictionary = _events("card_put_discard",1).back()
	var rsp: Dictionary = _events("respond",1).back()
	var state: Dictionary = k.view_for(1).players[1].daozhuan
	if not check(cost.shown.id in k._discard and cost.target==(1 if payer=="self" else 0)
			and rsp.virtual and rsp.card=="shan" and rsp.materials.is_empty() and rsp.skill_form==Dao.DAOSKILL
			and not rsp.has("shown") and state.turn_spent and state.round_locked==(payer!="self")
			and not state.unused_names.has("shan") and _events("damage",1).is_empty(),
			"actual card removed once and materialless Shan prevents damage, correct round/turn/name gate"): return false
	match payer:
		"hidden":
			check(cost.shown.id in old_hand and k._players[0].hand.size()==old_hand.size()-1 and k._players[1].hand==self_hand,
				"anonymous opposing backs resolve exactly one real ID, do not move any card into own hand")
		"equip":
			check(cost.shown.id==1 and k._players[0].weapon<0 and k._players[0].hand==old_hand,
				"explicit public equipment cleared without picking from the opposing hand")
		"self":
			check(cost.shown.id==4 and k._players[0].hand==old_hand and 4 not in k._players[1].hand,
				"off-turn self payment only touches the actor")
			if not (reach(2,"play") and play("use",8,1) and reach(1,"dodge")): return false
			check(not decision().has("pc_daozhuan") and k.view_for(1).players[1].daozhuan.unused_names.has("tao"),
				"same-name later turn does not reopen in the same round, another name has not been spent")
	return _strict()


func _range() -> bool:
	if not (_boot(true) and play("use",1)): return false
	if not check(_source("0:c1").zone=="equip" and not _wire("0:c3","sha",2).is_empty()
			and _wire("0:c1","sha",2).is_empty(),"personal weapon can pay but that payment cannot keep its bonus distance"):
		return false
	var again: Dictionary = k.view_for(0).decision
	var held := k.fingerprint()
	var rng: int = k._rng.state
	var malicious: Array[String] = ["pc_daozhuan_commit:0:c1:sha:n:2"]
	if not _test_bad(malicious,2) or not check(again==decision() and rng==k._rng.state and held==k.fingerprint(),
			"reprojecting one request and local choices don't advance room, zones or RNG"): return false
	return submit(_wire("0:c3","sha",2)).ok and check(k._players[0].weapon==1 and 3 in k._discard,"valid hand payment retains weapon and permits the distant Sha") and _strict()


func _bot() -> bool:
	if not (_boot(false,"sha",true) and play("use",0,1) and reach(1,"dodge")): return false
	var op := AI.pick(k.view_for(1))
	return check(op.action==Dao.DAO and op.id.begins_with(Dao.DAO_PREFIX) and submit(op.id).ok
		and not (decision().get("kind") == Dao.ASK and decision().get("stage")=="dao_pay"),"unchanged AI scores a genuine legal atomic response rather than opening a second request") and _strict()


func _no_dao_for_duel() -> bool:
	if not (_boot(false,"juedou") and play("use",0,1)): return false
	return check(not decision().has("pc_daozhuan") and not _source("1:c4").has("face")
		and not submit("pc_daozhuan_commit:1:c4:sha:n:0").ok and _events("card_put_discard").is_empty(),
		"pure play-out Duel cannot be forged into a basic-card use declaration")


func _verify_form24() -> bool:
	var dir := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--forms24="): dir = arg.trim_prefix("--forms24=")
	var files := DirAccess.get_files_at(dir) if not dir.is_empty() else PackedStringArray()
	if not check(files.size()==9,"found 9 immutable forms24 fixtures"): return false
	for file: String in files:
		var record: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(file)))
		if not check(record is Dictionary and record.form_rules=="native-military-forms-24" and REPLAY.validate_replay(record,true).ok,
			"strict pre-change revalidation "+file): return false
	return true


func _run() -> void:
	var ok := (_verify_form24() and _fire() and _response("hidden") and _response("equip")
		and _response("self") and _range() and _bot() and _no_dao_for_duel())
	if ok and not failures: print("PC_084_DAOZHUAN_RULE_PASS")
	quit(0 if ok and not failures else 1)
