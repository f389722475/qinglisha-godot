extends SceneTree
## Forms30 stock authority. Recover only legal decisions from actual pinned games.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const R := preload("res://rules/replay_codec.gd")
const Zhu := preload("res://rules/pc_native_sp_chargeback_rules.gd")
const Edit := preload("res://content/pc_material_edit.gd")
const AI := preload("res://rules/identity_ai.gd")
var k: K
var gold := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--forms29="): gold = arg.trim_prefix("--forms29=")
	var ok := legacy() and incoming() and outgoing() and recast_batch() and replenished_wine_cannot_repeat() \
		and voice_lifecycle(false) and voice_lifecycle(true)
	print("PC_090_ZHU_JI_RULE_", "PASS" if ok else "FAIL")
	quit(int(not ok))


func ck(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else: push_error("Zhu Ji 090: " + note)
	return ok


func snap(file: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(gold.path_join(file)))


func legacy() -> bool:
	if not ck(gold.is_absolute_path() and DirAccess.dir_exists_absolute(gold), "pinned authoritative forms29 receipt directory"): return false
	var files := DirAccess.get_files_at(gold)
	if not ck(files.size() == 17, "17 actual old decisions/discards and mission receipts"): return false
	for file: String in files:
		var rec: Variant = snap(file)
		if not ck(rec is Dictionary and rec.form_rules == K.NATIVE_089_CAST_RULES
			and R.validate_replay(rec, true).ok, "strict old %s" % file): return false
	return true


func resume_from(file: String) -> bool:
	var rec: Dictionary = snap(file)
	rec.form_rules = K.NATIVE_090_CAST_RULES
	k = R.start_record(rec, true)
	if not ck(k != null, "legal forms30 fixed deal from %s" % file): return false
	for command: Dictionary in rec.commands:
		if not ck(k.submit(int(command.actor), int(command.request_id), int(command.revision), command.option).ok,
			"actual prior turn step %s" % command.option): return false
	return true


func d() -> Dictionary:
	var who := k.waiting_seat()
	return k.view_for(who).decision if who >= 0 else {}


func offer(action: String, card := -1, target := -1) -> Dictionary:
	for opt: Dictionary in d().get("options", []):
		if opt.action == action and (card < 0 or opt.card == card) and (target < 0 or opt.target == target): return opt
	return {}


func submit(id: String) -> Dictionary:
	var current := d()
	return k.submit(int(current.actor), int(current.request_id), int(current.revision), id)


func play(action: String, card: int = -1, target: int = -1) -> bool:
	var row := offer(action, card, target)
	return ck(not row.is_empty() and submit(row.id).ok, "actual %s %d to %d" % [action, card, target])


func reach(seat: int, kind: String, stage := "") -> bool:
	for i in 130:
		var current := d()
		if current.get("actor") == seat and current.get("kind") == kind and (stage.is_empty() or current.get("stage") == stage):
			return true
		var row := offer("end")
		if row.is_empty(): row = offer("pass")
		if row.is_empty(): row = offer("discard")
		if row.is_empty() or not submit(row.id).ok: break
	return ck(false, "reach actual actor=%d kind=%s stage=%s" % [seat, kind, stage])


func strict() -> bool:
	return ck(k._native_090_skill_cast_rules() and k.audit_zones().is_empty()
		and R.validate_replay(k.replay_record(), true).ok, "strict 090 rule lineage physical zones and full command hashes")


func missions(t: int) -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "mission" and e.get("skill") == Zhu.HUAN and e.actor == t)


func damages(source: int, target: int) -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "damage" and e.actor == source and e.target == target)


func skills_at(seat: int, key: String) -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "skill" and e.actor == seat and e.get("skill") == key)


func before_at(t: int) -> bool:
	var p: Dictionary = k.view_for(0).players[t]
	return ck(p.get("pc_huanshi_mission") == 0 and not p.has("pc_huanshi_form") and not p.has("pc_huanshi_name")
		and missions(t).is_empty() and not k._has_skill(t, Zhu.JIAN), "pending mission separate from form and ungranted skill")


func after_at(t: int, source: int, hit: int) -> bool:
	var p: Dictionary = k.view_for(0).players[t]
	var event := missions(t)
	var damage := damages(source, hit)
	if not ck(event.size() == 1 and not damage.is_empty() and event[0].complete and event[0].gained == Zhu.JIAN
		and int(event[0].seq) > int(damage.back().seq), "one mission event after actual committed damage"): return false
	print("PC_090_ZHU_JI_COMMIT seat=",t," damage=",damage.back().seq," mission=",event[0].seq)
	return ck(p.get("pc_huanshi_mission") == 1 and p.get("pc_huanshi_form") == 1 and p.get("pc_huanshi_name") == "施绩"
		and p.get("huanshi_success", false) and p.get("jianlv_required") == 1 and p.hero == H.key(890)
		and k._has_skill(t, Zhu.JIAN), "public form/name, unchanged hero identity, real acquired JianLv")


func incoming() -> bool:
	if not (resume_from("02-before-committed-damage.json") and before_at(1) and reach(1, "dodge") and play("pass")
		and after_at(1, 0, 1) and ck(k.view_for(0).players[1].hp == 2 and damages(0, 1).back().amount == 2,
			"Wine-assisted incoming damage equals actual remaining 2 HP") and reach(1, "play")): return false
	var view := k.view_for(1)
	var spec: Dictionary = view.decision.get("pc_material_play", {}).get(Zhu.HUAN, {})
	if not (ck(not offer("use", 4).is_empty() and offer("recast", 4).is_empty() and spec.cards == [4],
		"success restores ordinary Wine; active editor stays separate from its use")
		and play("use", 5, 2) and reach(2, "dodge") and play("pass") and reach(1, "play")
		and ck(damages(1, 2).back().amount == 1 and missions(1).size() == 1,
			"after success, ordinary first Sha no longer deals the pending-mission bonus")
		and play("use", 4) and play("end") and reach(1, Zhu.ASK, "jian_target")
		and play("sp_charge_jian_hit", -1, 2)):
		return false
	return ck(k.view_for(0).players[1].jianlv_required == 2, "ordinary discard triggers compatible acquired JianLv") and strict()


func outgoing() -> bool:
	return resume_from("13-outgoing-before-first-sha.json") and before_at(1) and play("use",4,2) \
		and reach(2,"dodge") and play("pass") and after_at(1, 1, 2) \
		and ck(damages(1, 2).back().amount == 2 and k.view_for(0).players[1].hp == 2,
			"before completion first Sha gets +1 and triggers outgoing mission on genuine equality") and strict()


func recast_batch() -> bool:
	if not (resume_from("08-self-seat-old-two-wine-offers.json") and before_at(0)): return false
	var current := d()
	var spec: Dictionary = current.get("pc_material_play", {}).get(Zhu.HUAN, {})
	var cards: Array[int] = [28,30]
	var wires: Array[String] = [
		String(offer(Zhu.HUAN_EDIT).id), Edit.option_id([], -1), Edit.option_id([28,28], -1),
		Edit.option_id([29], -1), Edit.option_id(cards, 1), Edit.option_id([4], -1)]
	if not ck(spec.cards == cards and spec.targets.is_empty() and spec.min == 1 and spec.max == 2
		and spec.hint == "你可以发动还施，重铸酒" and k.view_for(1).decision.is_empty()
		and offer("use", 28).is_empty() and offer("recast",28).is_empty(),
		"same play request offers private real Wine IDs only and cannot use Wine while mission pending"):
		return false
	var prev_hash := k.fingerprint()
	for wire: String in wires:
		if not ck(submit(wire).get("reason") == "not_offered" and k.fingerprint() == prev_hash,
			"authority rejects forged/group draft wire %s" % wire): return false
	var id := Edit.option_id(cards, -1)
	if not ck(k.submit(0, current.request_id, int(current.revision)-1, id).get("reason") == "stale_request"
		and k.submit(1, current.request_id, current.revision, id).get("reason") == "wrong_actor"
		and k.fingerprint() == prev_hash, "wrong actor/stale revision cannot commit recast"): return false
	var hand_count: int = k.view_for(0).hand.size()
	var before: int = k.replay_record().commands.size()
	var ai := AI.pick(k.view_for(0))
	if not ck(ai.id == id and submit(id).ok and k.replay_record().commands.size() == before + 1,
		"AI and local users can submit one legal canonical group receipt"): return false
	var prior := skills_at(0, Zhu.HUAN)
	return ck(prior.size() == 1 and prior[0].get("native_voice_form") == 0 and not prior[0].has("native_sound_time"),
		"declared grouped recast publishes old form but no invented voice moment") \
		and ck(k.view_for(0).hand.size() == hand_count and 28 in k._discard and 30 in k._discard
		and 28 not in k._players[0].hand and 30 not in k._players[0].hand
		and offer(Zhu.HUAN_EDIT).is_empty() and not d().get("pc_material_play", {}).has(Zhu.HUAN),
		"one grouped recast moves both actual wines, draws two, closes editor without ending play") and strict()


func replenished_wine_cannot_repeat() -> bool:
	var heroes := [890,3,9,10,14,19,25,28].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	roles[0] = "zhong"
	roles[1] = "zhu"
	var deck: Array = []
	for id: int in 136:
		deck.append(["heart" if id%2==0 else "club", id%13+1, "jiu" if id in [28,30,48] else "shan"])
	k = K.new()
	if not (ck(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {"roles":roles,"heroes":heroes,"deck":deck},
			H.REVISION_B5_V1), "actual military-8 with an additional Wine in draw deck") and reach(0, "play")
		and ck(submit(Edit.option_id([28,30], -1)).ok and 48 in k._players[0].hand,
			"canonical group actually draws a third physical Wine")): return false
	return ck(offer(Zhu.HUAN_EDIT).is_empty() and offer("use",48).is_empty() and not submit(Edit.option_id([48],-1)).ok,
		"new wine in current play still cannot recast a second group") and strict()


func voice_lifecycle(post_success: bool) -> bool:
	var heroes := [3,890,9,10,14,19,25,28].map(func(id: int) -> String: return H.key(id))
	var preset := {0:"jiu",1:"sha",2:"sha",4:"jiu",8:"jiu",9:"sha"}
	var deck: Array = []
	for id: int in 136:
		deck.append(["heart" if id%2==0 else "club", id%13+1, preset.get(id,"shan")])
	k = K.new()
	if not (ck(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},
			H.REVISION_B5_V1), "legal military-8 with ordinary seat damage for death form %d" % int(post_success))
		and reach(0,"play") and (not post_success or play("use",0))
		and play("use",1,1) and reach(1,"dodge") and play("pass") and reach(1,"play")):
		return false
	if not ck(k.view_for(0).players[1].get("pc_huanshi_mission") == int(post_success),
		"actual first damaging Sha selects expected pending/completed branch"):
		return false
	if not ck(submit(Edit.option_id([4], -1)).ok, "朱绩 can actually recast the held Wine in this form"):
		return false
	var declared := skills_at(1, Zhu.HUAN)
	if not (ck(declared.size() == 1 and declared[0].get("native_voice_form") == int(post_success)
			and declared[0].get("native_spell_id") == 1571 and not declared[0].has("native_sound_time"),
			"play event preserves authoritative form and native spell without inventing a voice selector")
		and play("end") and reach(2,"play") and play("use",8) and play("use",9,1)
		and reach(1,"dodge") and play("pass") and reach(0,"play")):
		return false
	if not post_success and not (play("use",2,1) and reach(1,"dodge") and play("pass") and reach(0,"play")):
		return false
	var ended: Array = k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "death" and e.actor == 1)
	return ck(ended.size() == 1 and ended[0].get("native_voice_form") == int(post_success)
		and int(ended[0].seq) > int(declared[0].seq) and not k.view_for(0).players[1].alive,
		"actual seat death %d emits correct form before state is cleared" % int(post_success)) and strict()
