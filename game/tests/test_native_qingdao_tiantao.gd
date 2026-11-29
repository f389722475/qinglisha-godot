extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
const Qing := preload("res://rules/pc_native_shi_guoyuan_rules.gd")
const Tide := preload("res://rules/pc_native_divine_tempest_rules.gd")
const DRAFT := preload("res://content/pc_target_draft.gd")
const Ai := preload("res://rules/identity_ai.gd")


func _run() -> void:
	var path := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--forms25-dir="):
			path = arg.trim_prefix("--forms25-dir=")
	if (legacy(path) and qing(false) and qing(true) and qing(false, true) and qing(false, false, true)
			and wave("hand") and wave("equip") and wave("judge") and failures == 0):
		print("PC_086_NATIVE_SINGLE_ZONES_RULE_PASS")
		quit(0)
	else:
		if k != null: print("STOP ", JSON.stringify(decision()))
		quit(1)


func legacy(path: String) -> bool:
	if not check(not path.is_empty() and DirAccess.dir_exists_absolute(path), "pinned forms25 baseline supplied"):
		return false
	var files := DirAccess.get_files_at(path)
	if not check(files.size() == 8, "eight previously captured forms25 replays"): return false
	for filename: String in files:
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.path_join(filename)))
		if not check(old is Dictionary and old.form_rules == K.NATIVE_084_CAST_RULES 				and REPLAY.validate_replay(old, true).ok, "strict old " + filename):
			return false
	return true


func boot(home: int, other: int, test: String) -> bool:
	var roster := [home, other, 9, 10, 14, 19, 25, 28].map(func(i: int) -> String: return H.key(i))
	var deck: Array = []
	var cases := {"qing": {0:"sha",1:"qinggang",2:"lebu",4:"sha",7:"sha"},
		"equip": {0:"qinggang",4:"zhuge"}, "judge": {0:"shandian",4:"shandian"}}
	for id: int in range(136):
		deck.append(["heart" if id % 2 == 0 else "club", id % 13 + 1, cases.get(test,{}).get(id, "shan")])
	k = K.new()
	return check(k.start_military_hero_batch(81, roster[0], M.EIGHT,
			{"roles": M.roles(M.EIGHT), "heroes": roster, "deck": deck}, H.REVISION_B5_V1)
			and k.replay_record().form_rules == K.NATIVE_087_CAST_RULES, "real forms27 military 8 " + test) and reach(0,"play")


func no_effect(wires: Array, others: bool) -> bool:
	var d := decision()
	var before := k.fingerprint()
	for wire: String in wires:
		if submit(wire).ok:
			return check(false, "rejected forged/intermediate wire: "+wire)
	if others and not wires.is_empty() and k.submit((int(d.actor)+1)%8, int(d.request_id),int(d.revision),wires[0]).ok:
		return check(false, "wrong seat cannot submit the active decision")
	if others and not wires.is_empty() and k.submit(int(d.actor),int(d.request_id),int(d.revision)-1,wires[0]).ok:
		return check(false, "old request cannot submit")
	return check(k.fingerprint() == before and decision().request_id == d.request_id, "rejects leave rules and request intact")


func choice_for(rows: Array, seat: int) -> Dictionary:
	for row: Dictionary in rows:
		if row.seat == seat: return row
	return {}


func events_after(seq: int, skill: String) -> Array:
	return k.view_for(k.waiting_seat() if k.waiting_seat() >= 0 else 0).events.filter(
		func(row: Dictionary) -> bool: return row.seq > seq and row.kind == "skill" and row.get("skill") == skill)


func last_seq(seat: int) -> int:
	var events: Array = k.view_for(seat).events
	return 0 if events.is_empty() else int(events.back().seq)


func qing(self_pick: bool, decline := false, hidden := false) -> bool:
	if not (boot(3,843,"qing") and play("use",1) and play("use",0,1) and reach(1,"dodge") 			and play("pass") and reach(1,Qing.ASK,"qing_choice")):
		return false
	var d := decision()
	var spec: Dictionary = d.get("pc_qingdao", {})
	var own := choice_for(spec.get("targets",[]),1)
	var enemy := choice_for(spec.get("targets",[]),0)
	var field: Dictionary = enemy.get("zone",{}).get("equip",{}).get("weapon",{})
	var backs: Array = enemy.get("zone",{}).get("hand",[])
	if not check(not own.get("own",[]).is_empty() and not own.has("zone") and field.get("face",{}).get("id",-1)==1
			and not backs.is_empty() and backs.size()==k.view_for(0).hand.size() and k.view_for(0).decision.is_empty()
			and backs.all(func(card: Dictionary) -> bool: return card.id == "pc_qingdao:0:h" and not card.has("face")),
			"清蹈 private branches snapshot: actual weapon, opaque backs, own real hand choices"):
		return false
	if not no_effect([spec.strip,"pc_qingdao:0:c2","pc_qingdao:0:h1","pc_qingdao:8:h","pc_qingdao:1:h","pc_qingdao:+0:c1"],true):
		return false
	var seq := last_seq(1)
	var own_before: Array = k._players[1].hand.duplicate()
	var to_discard := 1
	if decline:
		return play("pass") and check(events_after(seq,Qing.QING).is_empty() and k._players[0].weapon==1
				and k._players[1].hand == own_before, "actual branch decline does not invoke or pay")
	var wire := "pc_qingdao:0:h" if hidden else String(field.id)
	if self_pick:
		to_discard = 5
		wire = "pc_qingdao:1:c5"
		if not check(own.own.any(func(o: Dictionary) -> bool: return o.id==wire and o.zone=="hand" and o.card==5),
				"self path exposes only actor's physical selectable card"):
			return false
	var hand_before: Array = k._players[0].hand.duplicate()
	var before: int = k.replay_record().commands.size()
	return (check(submit(wire).ok, "one legal 清蹈 wire " + wire)
			and check((hand_before.any(func(id: int) -> bool: return id in k._discard) if hidden else to_discard in k._discard)
				and k._players[0].hand.size()==hand_before.size()-(1 if hidden else 0)
				and (k._players[0].weapon==1 if self_pick or hidden else k._players[0].weapon<0)
				and (k._players[1].hand.size()==own_before.size()-1 if self_pick else k._players[1].hand==own_before)
				and events_after(seq,Qing.QING).size()==1 and k.replay_record().commands.size()==before+1,
				"one accepted command, one skill event, only chosen entity moves")
			and strict())


func wave(zone: String) -> bool:
	var hand := zone == "hand"
	var actor := 0 if hand else 1
	if not (boot(870 if hand else 3, 3 if hand else 870, zone)):
		return false
	if not hand and not (play("use",0) and play("end") and reach(1,"play") and play("use",4)):
		return false
	if not (play("end") and reach(actor,Tide.ASK,"wave_zone") and play("wave_"+zone) and reach(actor,Tide.ASK,"wave_peers")):
		return false
	var d := decision()
	var spec: Dictionary = d.get("pc_target_draft", {})
	var order: Array[int] = []
	order.assign([3,1] if hand else [0])
	if not check(spec.get("tiantao",false) and spec.min==1 and spec.max==spec.seats.size()
			and not spec.can_cancel and actor not in spec.seats and d.pc_reply_clock and k.view_for((actor+4)%8).decision.is_empty(),
			"天涛 mandatory batch actor and configured allowed scope " + zone):
		return false
	var ai := Ai.pick(k.view_for(actor))
	if not check(not DRAFT.checked_choice(spec,ai.id).is_empty(),"AI can submit legal ordered batch"):
		return false
	if not no_effect([d.options[0].id,DRAFT.PREFIX,DRAFT.CANCEL,DRAFT.PREFIX+"8",DRAFT.PREFIX+"%d,%d" % [order[0],order[0]],DRAFT.PREFIX+str(actor)],true):
		return false
	var sizes := {}
	for peer: int in order: sizes[peer] = k._players[peer].hand.size()
	var receipt_count: int = k.replay_record().commands.size()
	if not check(submit(DRAFT.option_id(order)).ok and k.replay_record().commands.size()==receipt_count+1,
			"天涛 canonical commit records full target order only"):
		return false
	var title := {"hand":"手牌","equip":"装备牌","judge":"判定牌"}[zone] as String
	for hit: int in order:
		if not reach(actor,Tide.ASK,"wave_card"): return false
		d = decision()
		var projected: Dictionary = d.get("pc_skill_zone",{})
		if not check(d.target==hit and int(projected.get("target", -1))==hit and projected.get("single_row","")==title
				and projected.get("pass","unset")=="" and projected.get("tip")=="请弃置其中的1张牌"
				and k._players[hit].hand.size()==sizes[hit], "ordered target intact and correctly labeled before actual card selection"):
			return false
		var id := ""
		if hand:
			if not check(projected.hand.size()==sizes[hit] and projected.equip.is_empty() and projected.judge.is_empty()
					and projected.hand.all(func(o: Dictionary) -> bool: return not o.has("face")), "only anonymous selectable backs"):
				return false
			id = projected.hand.front().id
		else:
			var sources: Array = projected.equip.values() if zone=="equip" else projected.judge
			if not check(projected.hand.is_empty() and sources.size()==1 and sources.front().face.id==0,
					"same-zone public physical card only; never fake hand classification"):
				return false
			id = sources.front().id
		var prior_seq := last_seq(actor)
		var prior_hand: Array = k._players[hit].hand.duplicate()
		if not check(submit(id).ok, "accepted direct native card choice"): return false
		var moves: Array = k.view_for(actor).events.filter(func(event: Dictionary) -> bool:
			return event.seq > prior_seq and event.kind=="discard" and event.actor==hit \
				and String(event.get("reason","")).begins_with(Tide.TAO))
		if not check(moves.size()==1 and (int(moves[0].shown.id) in prior_hand if hand else int(moves[0].shown.id)==0),
				"exactly that target's same-zone receipt is processed once"):
			return false
	return check(not hand or decision().get("stage","")!="wave_peers", "no reopening committed target selection") and strict()


func strict() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"inherited canonical replay and card zones")
