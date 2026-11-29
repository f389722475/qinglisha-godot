extends SceneTree
## Natural 873 military fixtures; no test mutation of cards, frames or counters.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const Ji := preload("res://rules/pc_native_ji_trio_rules.gd")
const Z := preload("res://content/pc_skill_zone.gd")
const AI := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")

var k: K


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, text: String) -> bool:
	if ok:
		print("PASS ", text)
	else:
		push_error(text)
	return ok


func decision() -> Dictionary:
	var seat := k.waiting_seat()
	return k.view_for(seat).decision if seat >= 0 else {}


func offer(action: String, card := -1, target := -1) -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == action and (card < 0 or int(op.card) == card) and (target < 0 or int(op.target) == target):
			return op
	return {}


func submit(wire: String) -> Dictionary:
	var d := decision()
	return k.submit(d.actor, d.request_id, d.revision, wire)


func play(action: String, card := -1, target := -1) -> bool:
	var op := offer(action, card, target)
	return check(not op.is_empty() and submit(op.id).ok, "legal %s on %d / %d" % [action, card, target])


func reach(actor: int, kind: String) -> bool:
	for _i in 100:
		var d := decision()
		if d.get("actor") == actor and d.get("kind") == kind:
			return true
		var op := offer("end")
		if op.is_empty(): op = offer("pass")
		if op.is_empty(): op = offer("discard")
		if op.is_empty() or not submit(op.id).ok: break
	return check(false, "cannot reach seat %d %s from %s" % [actor, kind, decision()])


func launch(faces: Dictionary, lord := 0) -> bool:
	var heroes := [873,3,9,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id: int in 120:
		deck.append(["heart", id % 13 + 1, String(faces.get(id, "tao"))])
	var roles := M.roles(M.EIGHT)
	if lord != 0:
		roles[0] = roles[lord]
		roles[lord] = "zhu"
	k = K.new()
	return check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles":roles,"heroes":heroes,"deck":deck}, H.REVISION_B5_V1), "natural 873 military-8")


func sha_reply(empty: bool) -> bool:
	var cards := {3:"sha",4:"guohe",5:"guohe",6:"guohe",7:"guohe"}
	if empty:
		for id in [0,1,2]: cards[id] = "guohe"
	if not (launch(cards) and reach(0,"play")): return false
	if empty:
		for id: int in [0,1,2]:
			if not (play("use",id,1) and play("hidden",-1,1) and reach(0,"play")): return false
	if not (play("use",3,1) and reach(1,"dodge")): return false
	var response := offer("respond",int(k._players[1].hand[0]))
	var before: Array = k._players[0].hand.duplicate()
	var prior: int = k._players[1].hand.size()
	return check(response.get("skill") == Ji.CHONG and response.get("effective") == "shan" and submit(response.id).ok
		and k._players[0].hand == before and k._players[1].hand.size() == prior-1,
		"real converted Shan responds; no premature take")


func strict() -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and tape.form_rules == K.NATIVE_104_CAST_RULES and k.audit_zones().is_empty()
		and Replay.validate_replay(tape, true).ok, "forms39 replays strictly with unique physical zones")


func history(dir: String) -> bool:
	for name: String in ["gain","empty"]:
		var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("legacy-%s-forms38.json" % name)))
		if not check(tape is Dictionary and tape.form_rules == K.NATIVE_102_CAST_RULES
			and Replay.validate_replay(tape,true).ok,"strict legacy automatic behavior: " + name): return false
	return true


func proof_of_pick(peer: int) -> bool:
	var d := decision()
	var own: Array = k._players[0].hand.duplicate()
	var their: Array = k._players[peer].hand.duplicate()
	var n: int = k.replay_record().commands.size()
	var token := offer(Ji.CHONG_TAKE,-1,peer)
	var zone: Dictionary = d.get("pc_skill_zone", {})
	if not check(d.get("kind") == Ji.ASK and d.get("stage") == Ji.CHONG_PICK and d.actor == 0 and d.target == peer
		and d.options.size() == 1 and token.get("card") == -1 and d.get("pc_reply_clock", false)
		and zone.get("spell") == 1518 and zone.get("target") == peer and zone.get("flags") == Z.HAND
		and zone.get("clock",false) and zone.get("no_cancel",false) and zone.pass.is_empty()
		and not zone.has("group") and zone.equip.is_empty() and zone.judge.is_empty() and zone.hand.size() == their.size()
		and zone.hand.all(func(row: Dictionary) -> bool: return row.size() == 2 and row.has("back") and row.id == token.id)
		and k.view_for(peer).decision.is_empty() and k.view_for(2).decision.is_empty(),
		"effect opens one mandatory owner-only hand-back receipt with no hidden identity"):
		return false
	if not check(not k.submit(peer,d.request_id,d.revision,token.id).ok and not k.submit(0,d.request_id-1,d.revision,token.id).ok
		and not submit("pass:-1:-1::").ok and not submit("pc_zone_group:h0").ok
		and not submit(String(token.id).replace(":-1:", ":%d:" % int(their[0]))).ok
		and not submit("remove_weapon:-1:%d::" % peer).ok and n == k.replay_record().commands.size()
		and k._players[0].hand == own and k._players[peer].hand == their, "reject forged card, slot, equipment, cancel, wrong seat and stale request"):
		return false
	var ai := AI.pick(k.view_for(0))
	if not check(ai.get("id") == token.id and submit(ai.id).ok and n+1 == k.replay_record().commands.size(), "same anonymous receipt settles for player AI or timeout"):
		return false
	var moved := their.filter(func(id: int) -> bool: return id in k._players[0].hand)
	var result: Array = k.view_for(0).events.filter(func(ev: Dictionary) -> bool:
		return ev.kind == "skill_taken" and ev.get("skill") == Ji.CHONG)
	return check(moved.size() == 1 and k._players[0].hand.size() == own.size()+1
		and k._players[peer].hand.size() == their.size()-1 and result.size() == 1
		and result[0].target == peer and result[0].actor == 0 and result[0].zone == "hand" and not result[0].has("shown"),
		"one anonymous transfer; public result names only seats, zone and count") and strict()


func reverse() -> bool:
	if not (launch({0:"qinggang",1:"sha",4:"jiedao",5:"shan"},7) and reach(7,"play") and play("use",0,7)
		and play("end") and reach(0,"play")): return false
	var borrow: Dictionary = {}
	for op: Dictionary in decision().options:
		if op.get("effective") == "jiedao" and op.card == 4 and op.target == 7 and op.get("collateral_victim") == 0:
			borrow = op
			break
	return check(not borrow.is_empty(), "real Borrowed Sword targets enemy attacker and ourselves") and submit(borrow.id).ok \
		and reach(7,"collateral_sha") and play("use_sha",1,0) and reach(0,"dodge") and play("respond",5) and proof_of_pick(7)


func _run() -> void:
	var dir := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--legacy-dir="): dir = arg.trim_prefix("--legacy-dir=")
	var ok := check(dir.is_absolute_path(),"legacy fixture directory supplied") and history(dir) and sha_reply(false) and proof_of_pick(1) \
		and sha_reply(true) and check(k._players[1].hand.is_empty() and decision().get("stage") != Ji.CHONG_PICK,
			"converted last card leaves no picker or skill gain") and strict() and reverse()
	print("PC_CHONGLEI_104_RULES_" + ("PASS" if ok else "FAIL"))
	quit(int(not ok))
