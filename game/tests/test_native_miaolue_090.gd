extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Natural military-8 damage and a partially stocked deck, without injecting a choice or a skill frame.
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const Ai := preload("res://rules/identity_ai.gd")
const OLD_VERSION := "native-military-forms-29"
const NEW_VERSION := K.NATIVE_091_CAST_RULES


func open_miaolue(version: String = NEW_VERSION) -> bool:
	var heroes := [821, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id: int in 136:
		var kind: String = {4: "sha", 120: "wuzhong", 121: "guohe"}.get(id, "shan")
		deck.append(["heart" if id % 2 == 0 else "club", id % 13 + 1, kind])
	k = K.new()
	k._military_form_revision = version
	if not check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
			{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1),
			"military-8 with actual 势董昭 and an empty 无懈可击 supply"):
		return false
	return (reach(0, "play") and play("end") and reach(1, "play") and play("use", 4, 0)
		and reach(0, "dodge") and play("pass") and reach(0, Shi.ASK, "miao_choice"))


func hand_ids() -> Array:
	return k._players[0].hand.duplicate()


func miao_casts() -> int:
	return k._events.filter(func(e: Dictionary) -> bool:
		return e.kind == "skill" and e.get("actor") == 0 and e.get("skill") == "shi_miaolue").size()


func miao_names(d: Dictionary) -> Array:
	return d.options.filter(func(o: Dictionary) -> bool: return o.action == "counsel").map(
		func(o: Dictionary) -> String: return String(o.effective))


func miao_name(d: Dictionary, spell: int) -> Dictionary:
	for entry: Dictionary in d.get("pc_miaolue", {}).get("names", []):
		if entry.spell == spell:
			return entry
	return {}


func verify_replay(label: String, version := NEW_VERSION) -> bool:
	var record := k.replay_record()
	return check(k.audit_zones().is_empty() and record.form_rules == version
		and REPLAY.validate_replay(record, true).ok, "strict replay and physical zones: " + label)


func run_new() -> void:
	if not open_miaolue():
		return
	var before := decision()
	var spec: Dictionary = before.get("pc_miaolue", {})
	if not check(miao_names(before) == ["wuzhong", "guohe", "wuxie"]
			and spec.get("names", []).map(func(n: Dictionary) -> int: return int(n.spell)) == [7, 5, 13]
			and before.get("pc_reply_clock", false) and not String(spec.get("draw", "")).is_empty()
			and not String(spec.get("pass", "")).is_empty() and String(spec.get("feedback", "missing")).is_empty(),
			"authentic incoming Sha exposes three ordered card names, no stock indicators"):
		return
	var held := hand_ids()
	var casts := miao_casts()
	var missing := miao_name(before, 13)
	check(k.view_for(1).decision.is_empty() and k.view_for(2).decision.is_empty(), "other seats get no options")
	check(spec.names.all(func(n: Dictionary) -> bool:
		return n.size() == 3 and n.sub_type == 0 and not String(n.id).is_empty()),
		"name projection does not disclose physical IDs or counts")
	check(submit("counsel:-1:0:tiesuo:shi_miaolue").get("reason") == "not_offered" and decision().request_id == before.request_id,
		"non-counsel request is rejected and preserves the original decision")
	if not check(submit(missing.id).ok, "select a genuine offered name with no stock"):
		return
	var retry := decision()
	var after: Dictionary = retry.get("pc_miaolue", {})
	if not check(after.get("frame") == spec.frame and retry.request_id != before.request_id
			and retry.revision != before.revision and after.get("feedback") == "指定智囊牌数量不足"
			and after.get("names") == spec.names and hand_ids() == held and miao_casts() == casts,
			"stock miss privately reports, preserves the same skill opportunity, and transfers nothing"):
		return
	check(k.view_for(1).decision.is_empty() and not k.submit(0, before.request_id, before.revision, missing.id).ok,
		"private feedback does not leak, and a stale duplicate cannot be applied")
	check(Ai.pick(k.view_for(0)).get("id") == after.draw, "AI uses guaranteed draw, not a blind retry loop")
	if not check(submit(miao_name(retry, 7).id).ok and 120 in hand_ids() and hand_ids().size() == held.size() + 1
			and miao_casts() == casts + 1 and not decision().has("pc_miaolue"),
			"one physical 无中生有 resolves and consumes the skill once"):
		return
	verify_replay("stock miss, then selected stock success")

	for branch in ["draw", "pass"]:
		if not open_miaolue():
			return
		var d := decision()
		var occupied: int = hand_ids().size()
		var used := miao_casts()
		if not check(submit(d.pc_miaolue[branch]).ok and not decision().has("pc_miaolue"),
				"normal branch closes exactly one decision: " + branch):
			return
		var cast_delta := int(branch == "draw")
		check(hand_ids().size() == occupied + 2 * cast_delta and miao_casts() == used + cast_delta,
			"draw gives two, cancel transfers nothing: " + branch)
		verify_replay(branch)


func old_receipts(dir: String) -> bool:
	for branch in ["draw", "counsel", "pass"]:
		if not open_miaolue(OLD_VERSION):
			return false
		var d := decision()
		var stock: Array = d.options.filter(func(o: Dictionary) -> bool: return o.action == "counsel")
		if not check(not d.has("pc_miaolue") and miao_names(d) == ["wuzhong", "guohe"],
				"forms29 still offers only stocked names"):
			return false
		var op: Dictionary = stock.front() if branch == "counsel" else offer(branch)
		if not (check(submit(op.id).ok, "historical wire accepted: " + branch) and verify_replay(branch, OLD_VERSION)):
			return false
		var path := dir.path_join("miaolue-forms29-" + branch + ".json")
		var record := k.replay_record()
		if FileAccess.file_exists(path):
			var prior: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if not check(prior is Dictionary and prior.hash == record.hash and REPLAY.validate_replay(prior, true).ok,
					"pinned pre-change receipt: " + branch):
				return false
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file == null:
				return false
			file.store_string(JSON.stringify(record))
	return true


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--old-receipts="):
			var path := arg.trim_prefix("--old-receipts=")
			quit(0 if check(DirAccess.dir_exists_absolute(path), "existing receipt directory")
					and old_receipts(path) and failures == 0 else 1)
			return
	run_new()
	if failures == 0:
		print("PC_090_MIAOLUE_RULES_PASS")
	quit(0 if failures == 0 else 1)
