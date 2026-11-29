extends SceneTree
## Modern native private read / real batch gives, with the three immutable form22 hashes.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const BQ := preload("res://rules/pc_native_mougong_commitment_rules.gd")
const Edit := preload("res://content/pc_material_edit.gd")
const Replay := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const OLD := {
	"01-old-combined-private-and-give": "36a3c3556095213b0221d9be886a94deb4674f9b80a8fa8fb1d92385d64af68f",
	"02-old-two-name-adjust": "b79819e5d926ac645869885baa6f1b95d1b37c9122d8130b2ae4df6d0045ab83",
	"03-old-committed": "79c84ef37f3042bb098a49202eac3159bcb20bc611fef813af7bd74d003bc51b",
}

var _k: K
var _errors := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_old_replays()
	if _start(false) and _open_read() and _advance_read():
		_give_and_trim()
	if _start(true) and _open_read() and _advance_read():
		_empty_and_cancel()
	if _start(false) and _open_read() and _advance_read():
		_expect(_reply("pass") and _k.view_for(0).hand.size() == 6 and _k.view_for(1).hand.size() == 4 and _decision().kind == "play",
			"optional Cancel returns to play without gift or adjustment")
		_expect(Replay.validate_replay(_k.replay_record(), true).ok, "modern cancel replays")
	if _start(false, true):
		_empty_target()
	if _errors == 0:
		print("PC_082_BIQUE_NATIVE_RULES_PASS")
	quit(1 if _errors else 0)


func _start(check_suit: bool, empty_target := false) -> bool:
	var heroes := [909, 3 if empty_target else (715 if check_suit else 5), 5 if empty_target else 3, 10, 14, 19, 25, 26]
	var roster := heroes.map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	var faced := {0: "sha", 1: "tao", 2: "tao", 3: "shunshou", 4: "sha"}
	for i in 150:
		var is_spade := check_suit and i == 4
		var kind: String = "sha" if empty_target and i in [4, 5, 6, 7, 34, 35] else String(faced.get(i, "shan"))
		deck.append(["spade" if is_spade else "heart", i % 13 + 1, kind])
	_k = K.new()
	return _expect(_k.start_military_hero_batch(82, roster[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": roster, "deck": deck}, H.REVISION_B5_V1)
		and _k._native_082_skill_cast_rules(), "modern natural military-8")


func _open_read() -> bool:
	if not _expect(_decision().kind == "play" and _option(BQ.PLAY, -1, 0).is_empty(),
			"initial draft has legal other portraits only"):
		return false
	if not _reply(BQ.PLAY, -1, 1):
		return false
	var d := _decision()
	var v := _k.view_for(0)
	if not _expect(d.get("stage") == "bq_view" and d.get("pc_bique_view", false)
		and d.get("private_read_owner") == 1 and d.get("private_read", []).map(func(c: Dictionary) -> int: return c.id) == [4,5,6,7]
		and not d.has("pc_material_edit") and not d.has("materials") and d.options.size() == 1
		and d.options[0].action == BQ.VIEW_DONE, "read only contains original exact four cards and autonomous transition"):
		return false
	_expect(d.private_read[0].suit == _k._public_card(4).suit and not d.private_read[0].has("native_red_tags"), "view faces have printed suits and no owner-only overlays")
	for seat: int in [1, 2, 7]:
		var outsider: Dictionary = _k.view_for(seat)
		_expect(outsider.decision.is_empty() and not outsider.has("private_read"), "target/bystander cannot see the private request")
	_expect(not v.events.any(func(e: Dictionary) -> bool: return e.has("private_read") or e.has("materials")), "no private snapshot in the public tape")
	var before := _k.fingerprint()
	var stolen: Array[int] = [4]
	_expect(not _k.submit(1, d.request_id, d.revision, d.options[0].id).ok
		and not _transmit(Edit.option_id(stolen,-1)).ok and not _transmit("select:4:1:mou_bique:mou_bique").ok
		and _k.fingerprint() == before, "no forged card action or other actor ack at private view")
	return true


func _advance_read() -> bool:
	var read := _decision()
	if not _expect(_transmit(read.options[0].id).ok, "local authority completes read only, without a player card choice"):
		return false
	var give := _decision()
	var spec: Dictionary = give.get("pc_material_edit", {})
	return _expect(give.stage == "bq_give" and give.request_id != read.request_id and give.pc_bique_material == "give"
		and not give.has("private_read") and not give.has("materials") and not _k._frames.back().has("faces")
		and give.target == 1 and spec.get("cards", []) == [1,2,3] and spec.get("min")==0 and spec.get("max")==3
		and spec.get("allow_empty",false) and _k.view_for(1).decision.is_empty()
		and not _k.submit(0, read.request_id, read.revision, read.options[0].id).ok,
		"fresh gift request forgets other hand and may only select eligible own ID; same name Sha excluded")


func _give_and_trim() -> void:
	var before := _k.fingerprint()
	var count: int = _k.replay_record().commands.size()
	for wire: String in ["pc_material_commit:-1:4","pc_material_commit:-1:0",
			"pc_material_commit:1:2","pc_material_commit:-1:1,1","select:1:-1:mou_bique:mou_bique"]:
		_expect(not _transmit(wire).ok and _k.fingerprint() == before, "deny foreign/same name/duplicate/target/drafting receipt "+wire)
	var sent: Array[int] = [1,2,3]
	if not _expect(_transmit(Edit.option_id(sent,-1)).ok, "one accepted real batch commits three selected own cards"):
		return
	var adjust := _decision()
	_expect(_k.replay_record().commands.size() == count+1 and _k.view_for(0).hand.size() == 3
		and _k.view_for(1).hand.size() == 7 and adjust.stage == "bq_adjust" and adjust.pc_bique_adjust and adjust.amount == 2,
		"one transfer, approved recipients, prompt counts two represented card names")
	if not _reply("adjust"):
		return
	var trim := _decision()
	if not _expect(trim.stage == "bq_trim" and trim.pc_bique_material == "trim"
		and trim.pc_material_edit.min == 1 and trim.pc_material_edit.max == 1 and not trim.pc_material_edit.can_cancel,
		"adjustment opens exact own-hand trim distinct from prior gift"):
		return
	var safe_hash := _k.fingerprint()
	var wrong: Array[int] = [4]
	var no_card: Array[int] = []
	_expect(not _transmit(Edit.option_id(wrong,-1)).ok and not _transmit(Edit.option_id(no_card,-1)).ok
		and not _transmit("pass:-1:-1::").ok and _k.fingerprint() == safe_hash, "mandatory trim has no cancellation or alien card")
	var ai: Dictionary = AI.pick(_k.view_for(0))
	_expect(not ai.is_empty() and ai.id.begins_with(Edit.PREFIX), "AI and timeouts can finish trim via the same valid batch path")
	var cut: Array[int] = [0]
	_expect(_transmit(Edit.option_id(cut,-1)).ok and _k.view_for(0).hand.size() == 2
		and _k.audit_zones().is_empty() and Replay.validate_replay(_k.replay_record(), true).ok, "third-stage exact trim moves once and strict forms23 replay")


func _empty_and_cancel() -> void:
	var before: int = _k.replay_record().commands.size()
	var none: Array[int] = []
	if not _expect(_transmit(Edit.option_id(none,-1)).ok and _k.replay_record().commands.size() == before+1,
			"empty legal gift uses shared canonical batch reply, distinct from cancel"):
		return
	_expect(_k.view_for(1).hand.size() == 4 and _decision().get("stage") == "bq_adjust"
		and _decision().amount == 0 and not _event_given(), "zero gift does not move cards or write skill_given")
	_expect(_reply("pass") and _k.view_for(0).hand.size() == 6 and Replay.validate_replay(_k.replay_record(), true).ok,
		"actual second-stage optional adjust may be declined")


func _empty_target() -> void:
	if not _reach(1,"play"):
		return
	for card in [4,5,6,7,34,35]:
		if not _reply("use", card, 2):
			return
		# Once Zhao is out of Shan the native damage resolves without opening a dodge choice.
		if _decision().get("kind") == "dodge" and not _reply("pass" if _option("respond").is_empty() else "respond"):
			return
		if not _reach(1, "play"):
			return
	if not _expect(_k.view_for(1).hand.is_empty(), "Zhang Fei spent six real physical Sha, no injected hand"):
		return
	_expect(_reach(0,"play") and _option(BQ.PLAY,-1,1).is_empty() and not _option(BQ.PLAY,-1,2).is_empty(),
		"initial draft excludes a genuinely empty-handed peer without excluding eligible others")


func _reach(seat: int, kind: String) -> bool:
	for _step in 150:
		var d := _decision()
		if d.get("actor", -1) == seat and d.get("kind") == kind:
			return true
		var opt := _option("end")
		if opt.is_empty(): opt = _option("pass")
		if opt.is_empty(): opt = _option("discard")
		if opt.is_empty() or not _transmit(opt.id).ok:
			break
	return _expect(false, "reach seat %d %s from %s" % [seat,kind,_decision()])


func _event_given() -> bool:
	return _k.view_for(0).events.any(func(e: Dictionary) -> bool: return e.kind == "skill_given" and e.get("skill") == BQ.BQ)


func _decision() -> Dictionary:
	return _k.view_for(_k.waiting_seat()).decision if _k.waiting_seat() >= 0 else {}


func _option(action: String, card := -1, target := -1) -> Dictionary:
	for op: Dictionary in _decision().get("options", []):
		if op.action == action and (card < 0 or op.card == card) and (target < 0 or op.target == target):
			return op
	return {}


func _reply(action: String, card := -1, target := -1) -> bool:
	var op := _option(action, card, target)
	return _expect(not op.is_empty() and _transmit(op.id).ok, "legal "+action+" "+str(card)+" from "+str(_decision().get("kind")))


func _transmit(wire: String) -> Dictionary:
	var d := _decision()
	return _k.submit(int(d.actor), int(d.request_id), int(d.revision), wire)


func _old_replays() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--form22="):
			continue
		var source := arg.trim_prefix("--form22=")
		for label: String in OLD:
			var record: Variant = JSON.parse_string(FileAccess.get_file_as_string(source.path_join(label+".json")))
			if record is not Dictionary:
				_expect(false, "missing immutable form22 reference "+label)
				continue
			var result := Replay.validate_replay(record, true)
			_expect(result.ok and result.hash == OLD[label], "old form22 fingerprint unchanged "+label)


func _expect(ok: bool, detail: String) -> bool:
	if not ok:
		_errors += 1
		push_error("PC_082_BIQUE " + detail)
	return ok
