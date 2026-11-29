extends SceneTree
## Natural seed-81 military-8: the only controlled inputs are heroes/deck and legal commands.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const Wei := preload("res://rules/pc_native_divine_tempest_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const Replay := preload("res://rules/replay_codec.gd")

var k: K
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, detail: String) -> bool:
	if ok: print("PASS ", detail)
	else:
		errors += 1
		push_error("PC_TINGWEI_1599 " + detail)
	return ok


func decision() -> Dictionary:
	var s := k.waiting_seat()
	return k.view_for(s).decision if s >= 0 else {}


func offer(action: String, card := -1, target := -1) -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == action and (card < 0 or op.card == card) and (target < 0 or op.target == target): return op
	return {}


func send(wire: String) -> Dictionary:
	var d := decision()
	return k.submit(int(d.actor), int(d.request_id), int(d.revision), wire)


func play(action: String, card := -1, target := -1) -> bool:
	var op := offer(action, card, target)
	return check(not op.is_empty() and send(op.id).ok, "%s / %s / %s accepted" % [action, card, target])


func reach(seat: int, kind: String, stage := "") -> bool:
	for _i in 170:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind and (stage.is_empty() or d.get("stage") == stage): return true
		var next := offer("end")
		if next.is_empty(): next = offer("pass")
		if next.is_empty():
			var discards: Array = d.get("options", []).filter(func(o: Dictionary) -> bool: return o.action == "discard")
			discards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.card) > int(b.card))
			if discards.is_empty(): break
			next = discards.front()
		if not send(next.id).ok: break
	return check(false,"reachable seat %d %s/%s (actual %s)" % [seat,kind,stage,decision()])


func trigger(caster: int, equipment: bool, equipped := false, empty_hand := false) -> bool:
	var native_ids := [900,9,3,10,14,19,25,26] if caster == 0 else [3 if empty_hand else 9,900,21,10,14,19,25,26]
	var heroes := native_ids.map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 150:
		var card := "sha" if id == (0 if caster == 0 else 4) else "shan"
		if empty_hand and id in [0,1,2,3,32,33]: card = "sha"
		if equipment and id == 0: card = "qinggang"
		deck.append(["heart", id % 13 + 1, card])
	k = K.new()
	if not check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1), "live military-8"): return false
	if not reach(0,"play"): return false
	if equipped and not (play("use",0,0) and reach(0,"play") and int(k._players[0].weapon)==0): return false
	if empty_hand:
		for id in [0,1,2,3,32,33]:
			if not play("use",id,7): return false
			if id < 4 and not (reach(7,"dodge") and play("respond")): return false
			if not reach(0,"play"): return false
		if not check(Wei.Ledger.he(k,0).is_empty(),"Zhang Fei used his six physical Sha, not an injected empty hand"): return false
	var target := 1 - caster
	return reach(caster,"play") and play("use",0 if caster == 0 else 4,target) and reach(caster,Wei.ASK,"thunder_choose")


func select_target(caster: int) -> bool:
	var d := decision()
	var target := 1 - caster
	var spec: Dictionary = d.get("pc_target_draft", {})
	if not check(spec.get("seats",[]) == [target] and spec.get("max",0) == 1
			and k.view_for(target).decision.is_empty(),"source-only portrait draft exactly the legal original Sha target"): return false
	var tx: Array[int] = [target]
	return check(send(Draft.option_id(tx)).ok,"one source portrait confirmation") and reach(target,Wei.ASK,"thunder_pick")


func old_replays() -> void:
	var base := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--form21="): base = arg.trim_prefix("--form21=")
	if base.is_empty(): return
	var entries := {
		"01-pre-selection": "f8586887299b613a9bb9bc045cca9fdc5428a5aa7aef313ed565bc6a8a2a57e8",
		"02-wait-give": "3f4f0a94a032e3fd4d45406b8472711dae3596cac56a9377326e9c92cad785fc",
		"03-empty-confirm": "d0e72d2a90e959fb2d41727084c258c918391f635e1496b491fd2e93e918c971",
	}
	for name: String in entries:
		var record: Variant = JSON.parse_string(FileAccess.get_file_as_string(base.path_join(name+".json")))
		if not check(record is Dictionary and record.form_rules == "native-military-forms-21" and record.hash == entries[name], "pre-change recording exists " + name): continue
		check(Replay.validate_replay(record,true).ok,"strict replay reproduces pre-change hash "+name)


func _run() -> void:
	old_replays()
	if not trigger(0,false):
		quit(1)
		return
	check(send(Draft.CANCEL).ok and Wei._ting(k,0)==0 and not k._players[1].linked,"declining source request is not recipient empty selection")

	for empty in [false,true]:
		if not (trigger(1,false,false,empty) and select_target(1)):
			quit(1)
			return
		var d := decision()
		var opts: Dictionary = d.pc_tingwei_choice
		var hash := k.fingerprint()
		var allowed := Wei.WEI_LOCK | Wei.WEI_HIT | (0 if empty else Wei.WEI_DROP)
		check(opts.allowed == allowed and not opts.ids.has(Wei.WEI_GIVE) and opts.ids.has(0)
			and k.view_for(1).decision.is_empty() and k.view_for(2).decision.is_empty(),"both unavailable bits stay unauthorized and options private")
		for forged in [Wei.WEI_GIVE,16,-1]:
			check(not send("%s:%d" % [Wei.WEI_PICK,forged]).ok and k.fingerprint() == hash,"no commitment via illegal mask")
		check(not send("thunder_hit:-1:-1:shen_tingwei:shen_tingwei").ok
			and not k.submit(1,d.request_id,d.revision,opts.ids[0]).ok
			and not k.submit(0,d.request_id-1,d.revision,opts.ids[0]).ok and k.fingerprint() == hash,
			"reject legacy one-op, wrong actor and stale request")
		var before: int = k.replay_record().commands.size()
		if not check(send(opts.ids[0]).ok and k.replay_record().commands.size()==before+1 and Wei._ting(k,1)==4
			and k.view_for(0).events.any(func(e: Dictionary) -> bool: return e.kind=="link_changed" and e.reason==Wei.WEI and e.linked)
			and not decision().has("pc_tingwei_choice") and not decision().has("pc_tingwei_gift"),
			"zero confirmed once, goes straight to original Sha and links with no costs"):
			quit(1)
			return
		check(Replay.validate_replay(k.replay_record(),true).ok,"zero option form22 replay")

	for equipped in [false,true]:
		if not (trigger(1,true,equipped) and select_target(1)):
			quit(1)
			return
		var d := decision()
		var opts: Dictionary = d.pc_tingwei_choice
		var before: int = k.replay_record().commands.size()
		if not check(opts.allowed==15 and opts.ids.size()==16 and Wei._ting(k,1)==4
			and send(opts.ids[15]).ok and Wei._ting(k,1)==0 and reach(0,Wei.ASK,"thunder_give"),
			"one four-way commit consumes four Ting and exposes exactly one equipment reply"):
			quit(1)
			return
		var g := decision()
		var edit: Dictionary = g.get("pc_material_edit",{})
		var actual: Array[int] = [0]
		var wrong: Array[int] = [1]
		var gift := MaterialEdit.option_id(actual,-1)
		var waiting := k.fingerprint()
		check(g.get("pc_tingwei_gift",false) and g.source==1 and g.hint=="请交给神马超1张指定类别的牌"
			and edit.get("cards",[]) == [0] and edit.targets.is_empty() and not edit.can_cancel
			and k.view_for(1).decision.is_empty(),"fixed caster, private one qualifying material with no cancellation/recipient picker")
		check(not send(MaterialEdit.option_id(wrong,-1)).ok and not send(MaterialEdit.option_id(actual,2)).ok
			and not k.submit(0,d.request_id,d.revision,opts.ids[15]).ok and k.fingerprint()==waiting,
			"reject forged hand or target, and old window cannot send it again")
		var hp: int = k._players[0].hp
		if not check(send(gift).ok and k.replay_record().commands.size()==before+2 and 0 in k._players[1].hand
			and 0 not in k._players[0].hand and int(k._players[0].weapon)==-1
			and k._players[0].has("b44_wei_lock_from") and not k._players[0].linked
			and d.request_id!=g.request_id and not decision().has("pc_tingwei_choice") and k.audit_zones().is_empty(),
			"physical gift and remaining effects execute once; no return to FLAG1"):
			quit(1)
			return
		var paid: Array = k.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind=="discard" and e.get("reason","")==Wei.WEI)
		check(paid.size()==1 and reach(0,"dodge") and play("pass")
			and k._players[0].hp == hp-2, "random discard once and original Sha damage bonus, no double payment")
		check(Replay.validate_replay(k.replay_record(),true).ok,"form22 four-effect gift replay with zone conservation")
	if not errors: print("PC_081_TINGWEI_RULE_PASS")
	quit(1 if errors else 0)
