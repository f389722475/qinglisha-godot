extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Natural marked Military-8 turn windows, including both historical request shapes.
const Court := preload("res://rules/pc_native_divine_court_rules.gd")
const AI := preload("res://rules/identity_ai.gd")
const Zone := preload("res://content/pc_skill_zone.gd")


func _run() -> void:
	var dir := ""
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--legacy-dir="): dir = arg.trim_prefix("--legacy-dir=")
	if not dir.is_absolute_path() or "--isolated-prefs" not in args:
		quit(2)
		return
	var ok := history(dir) and damage_once() and get_card() and availability() and decline_and_ai()
	print("PC_POWEI_100_RULES_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func history(dir: String) -> bool:
	for form: int in [34, 35]:
		for path: String in ["gain", "damage", "cancel"]:
			var file := dir.path_join("legacy-%s-forms%d.json" % [path, form])
			var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
			if not check(row is Dictionary and row.get("form_rules") == "native-military-forms-%d" % form \
					and REPLAY.validate_replay(row, true).ok, "strict historical playback: " + file.get_file()):
				return false
	return true


func old_round() -> bool:
	return start(221) and reach(0, Court.ASK, "powei_branches") and check(
			int(decision().target) == 1 and decision().has("pc_powei_branches") and decision().get("pc_reply_clock", false)
			and k.view_for(1).decision.is_empty() and k.view_for(2).decision.is_empty()
			and not k.view_for(0).players[0].has("powei_mission"), "only skill owner sees the initial options; pending has no mission badge")


func strict() -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and tape.get("form_rules") == k._military_form_revision and k._native_100_skill_cast_rules() and k.audit_zones().is_empty()
		and REPLAY.validate_replay(tape, true).ok, "current replay with the 100 rules strictly reproduces; no duplicated/lost physical card")


func seq() -> int:
	return k.replay_record().commands.size()


func damage_once() -> bool:
	if not old_round(): return false
	var d := decision()
	var own: Array = k._players[0].hand.duplicate()
	var opponent: Array = k._players[1].hand.duplicate()
	var hp := int(k._players[1].hp)
	var before := seq()
	var mark := k._turn
	var valid := Court.powei_damage_id(int(own[0]))
	var legacy := "powei_damage:-1:1:shen_powei:shen_powei"
	if not check(d.pc_powei_branches.damage_cards == own and d.pc_powei_branches.damage_hint.contains("弃置1张手牌")
			and offer("powei_damage").is_empty(), "damage eligibility is view-only; no legacy branch command is exposed"):
		return false
	for wire: String in [legacy,Court.powei_damage_id(int(opponent[0])),Court.powei_damage_id(-1),valid+",0","pc_powei_damage:000"]:
		if not check(submit(wire).get("reason") == "not_offered" and seq() == before and decision().request_id == d.request_id
				and k._players[0].hand == own and k._players[1].hp == hp, "invalid/old cost cannot advance: " + wire): return false
	if not check(not k.submit(1,d.request_id,d.revision,valid).ok and not k.submit(0,d.request_id,int(d.revision)-1,valid).ok,
			"wrong actor and stale draft cannot settle damage"): return false
	if not check(submit(valid).ok and seq() == before + 1 and k.replay_record().commands.back().option == valid
			and k._players[1].hp == hp - 1 and int(own[0]) in k._discard and decision().get("stage") != "powei_card"
			and k._turn == mark and Court.reaches(k, 1, 0) and not Court.reaches(k, 0, 1),
			"one exact own hand cost, one 1-point damage and marked opponent→owner range"): return false
	return strict()


func get_card() -> bool:
	if not old_round(): return false
	var first := decision()
	var before := seq()
	var own: Array = k._players[0].hand.duplicate()
	var other: Array = k._players[1].hand.duplicate()
	var mark := k._turn
	if not (other.size() >= 2 and play("powei_take", -1, 1)): return false
	var second := decision()
	var zone: Dictionary = second.get("pc_skill_zone", {})
	var hidden := offer("hidden", -1, 1)
	if not check(second.stage == Court.PO_GET and second.request_id != first.request_id and seq() == before+1
			and k._players[0].hand == own and k._players[1].hand == other and not Court.reaches(k,1,0)
			and second.get("pc_reply_clock", false) and not hidden.is_empty() and offer("pass").is_empty(),
			"the first take receipt opens an independent mandatory request, without drawing or granting reach"): return false
	if not check(zone.get("spell") == 1009 and zone.get("flags") == Zone.HAND and zone.get("target") == 1
			and zone.get("clock",false) and zone.get("pass","illegal") == "" and not zone.has("group")
			and zone.equip.is_empty() and zone.judge.is_empty() and zone.hand.size() == other.size()
			and k.view_for(1).decision.is_empty() and k.view_for(2).decision.is_empty()
			and zone.hand.all(func(slot: Dictionary) -> bool: return slot.keys().size() == 2 and slot.has("back") and slot.id == hidden.id),
			"every hand slot sends one identical anonymous token; no faces/equip/judge/cancel leak"): return false
	if not check(not submit(Court.powei_damage_id(int(own[0]))).ok and not submit("pc_zone_group:h0").ok
			and not submit("hidden:%d:1:shen_powei:shen_powei" % int(other[0])).ok
			and not submit("remove_weapon:-1:1::").ok and not submit("pass:-1:-1::").ok
			and not k.submit(1,second.request_id,second.revision,hidden.id).ok
			and not k.submit(0,first.request_id,first.revision,hidden.id).ok and seq() == before+1,
			"stale, wrong-seat, card ID, slot-encoded, gear and cancel attempts do not steal a card"): return false
	var event_from := k._events.size()
	var ai := AI.pick(k.view_for(0))
	if not check(ai.get("id") == hidden.id and submit(ai.id).ok and seq() == before+2,
			"AI uses the same single anonymous receipt"): return false
	# Settlement can walk naturally into the opponent's normal draw phase;
	# measure the original hand, not its new total after those unrelated draws.
	var moved := other.filter(func(id: int) -> bool: return id in k._players[0].hand)
	if not check(k._players[0].hand.size() == own.size()+1 and moved.size() == 1 and moved[0] not in k._players[1].hand
			and k._turn == mark and Court.reaches(k,1,0) and not Court.reaches(k,0,1),
			"one actual anonymous click (also AI's sole receipt) moves one hand card and sets one-way range"): return false
	if not check(k._events.slice(event_from).any(func(ev: Dictionary) -> bool:
		return ev.kind == "skill_taken" and ev.get("skill") == Court.PO and ev.get("zone") == "hand" and not ev.has("shown")),
		"public event reports a count and zone but never the stolen card"): return false
	return reach(0,Court.ASK,"powei_branches") and check(k._turn != mark and not Court.reaches(k,1,0),
		"old range grant expires at the active turn boundary") and strict()


func fixed(cards: Dictionary) -> bool:
	var heroes := [221,3,9,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 120:
		deck.append(["heart" if i % 2 == 0 else "spade",i % 13 + 1,String(cards.get(i,"shan"))])
	k = K.new()
	return k.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1) and reach(0,"play")


func availability() -> bool:
	var equipment := {}
	for id: int in [0,1,2,3,32,33]: equipment[id] = "qinggang"
	if not fixed(equipment): return false
	for id: int in k._players[0].hand.duplicate():
		if not (play("use",id,0) and reach(0,"play")): return false
	if not reach(0,Court.ASK,"powei_branches"): return false
	if not check(decision().pc_powei_branches.damage_cards.is_empty() and k._players[0].hand.is_empty()
			and not offer("powei_take").is_empty() and not offer("pass").is_empty()
			and not submit(Court.powei_damage_id(int(k._players[0].weapon))).ok,
			"zero hand disables the damage branch; one's own equipment is not an alternative cost"): return false
	if not fixed({0:"juedou",1:"juedou",2:"sha",4:"sha",5:"sha"}): return false
	for i in 2:
		if not (play("use",i,1) and reach(1,"duel") and play("respond",4+i) and reach(0,"duel") and play("pass") and reach(0,"play")):
			return false
	return reach(0,Court.ASK,"powei_branches") and check(int(k._players[1].hp) > int(k._players[0].hp)
		and not decision().pc_powei_branches.damage_cards.is_empty() and offer("powei_take").is_empty() and not offer("pass").is_empty(),
		"higher target health disables only the take branch") and strict()


func decline_and_ai() -> bool:
	if not old_round(): return false
	var own: Array = k._players[0].hand.duplicate()
	var n := seq()
	if not check(play("pass") and seq() == n+1 and k._players[0].hand == own
			and not decision().has("pc_powei_branches") and not Court.reaches(k,1,0),
			"cancel at initial prompt declines the full invocation with no material or reach"): return false
	if not strict() or not old_round(): return false
	var plan := AI.pick(k.view_for(0))
	return check(not plan.is_empty() and submit(plan.id).ok, "AI can settle the modern opening via only its authorized projection") and strict()
