extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
const Xin := preload("res://rules/pc_native_shi_xinxianying_rules.gd")
const Ji := preload("res://rules/pc_native_ji_trio_rules.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Z := preload("res://content/pc_skill_zone.gd")
var qing_path: String
var qing_extended: String
var kai_path: String


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--qing26="): qing_path = arg.trim_prefix("--qing26=")
		if arg.begins_with("--qing26-extended="): qing_extended = arg.trim_prefix("--qing26-extended=")
		if arg.begins_with("--kai26="): kai_path = arg.trim_prefix("--kai26=")
	if (legacy(qing_path,7) and legacy(qing_extended,3) and legacy(kai_path,9)
			and qing() and kai_other(1) and kai_other(2) and kai_other(0)
			and kai_self(true) and kai_self(false) and failures==0):
		print("PC_087_QINGSHI_KAIGONG_RULE_PASS")
		quit(0)
	else:
		if k != null: print("STOP ", JSON.stringify(decision()))
		quit(1)


func legacy(folder: String, count: int) -> bool:
	if not check(not folder.is_empty() and DirAccess.dir_exists_absolute(folder), "fixed old fixture folder"):
		return false
	var files := DirAccess.get_files_at(folder)
	if not check(files.size()==count, "old fixture count %d" % count):
		return false
	for file: String in files:
		var rec: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file)))
		if not check(rec is Dictionary and rec.form_rules==K.NATIVE_086_CAST_RULES 				and REPLAY.validate_replay(rec, true).ok, "strict forms26 " + file):
			return false
	return true


func load_fixture(folder: String, file: String, form := K.NATIVE_089_CAST_RULES, tiesuo := false) -> bool:
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file+".json")))
	rec.form_rules = form
	if tiesuo: rec.setup.deck[135][2] = "tiesuo" # deterministically dealt in original legal deck setup
	k = REPLAY.start_record(rec, true)
	if not check(k != null, "load legitimate start from "+file): return false
	for step: Dictionary in rec.commands:
		if not check(k.submit(int(step.actor), int(step.request_id), int(step.revision),step.option).ok, "replay command "+step.option):
			return false
	return check(k.replay_record().form_rules==form and k.audit_zones().is_empty(), "live stop reached "+file)


func strict() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(),true).ok,
			"strict current receipt and agency")


func rejects(ids: Array, legal: String) -> bool:
	var before := k.fingerprint()
	var d := decision()
	for id: String in ids:
		if not check(not submit(id).ok,"reject "+id): return false
	return check(not k.submit((int(d.actor)+1)%8,int(d.request_id),int(d.revision),legal).ok 		and not k.submit(int(d.actor),int(d.request_id),int(d.revision)-1,legal).ok 		and before==k.fingerprint(), "wrong actors/stale revisions cannot pay or mutate")


func qing() -> bool:
	if not load_fixture(qing_path,"01-same-before-avatar"): return false
	var d := decision()
	var t: Dictionary = d.pc_qingshi
	var before0: int = k._players[0].hand.size()
	var before1: int = k._players[1].hand.size()
	if not (check(t.stage=="target" and t.targets.any(func(o: Dictionary) -> bool: return o.seat==1)
		and k.view_for(0).decision.is_empty(), "清识 valid private portraits include self") and play("choose_peer",-1,0)
		and check(k._players[0].hand.size()==before0+1 and k._players[1].hand.size()==before1+1 			and not decision().has("pc_qingshi"), "same camp immediately draws without paying") and strict()):
		return false
	if not load_fixture(qing_path,"01-same-before-avatar"): return false
	before1 = k._players[1].hand.size()
	if not (play("choose_peer",-1,1) and check(k._players[1].hand.size()==before1+2,
			"same actor selection draws two via ordinary same-camp receipts")):
		return false
	if not load_fixture(qing_extended,"08-own-equipped-material-request"): return false
	d = decision()
	t = d.pc_qingshi
	if not (check(t.stage=="self" and t.cards.any(func(o: Dictionary) -> bool: return o.card==1 and o.zone=="equip")
			and t.cards.any(func(o: Dictionary) -> bool: return o.zone=="hand"), "清识 own physical hand and equipment only")
			and play("discard",1,0)):
		return false
	d = decision()
	var z: Dictionary = d.pc_skill_zone
	if not (check(d.stage=="qing_strip" and z.spell==1455 and z.flags==(Z.HAND|Z.EQUIP) and z.clock
		and z.pass=="" and z.judge.is_empty() and not z.has("group")
		and z.equip.weapon.face.id==6 and z.hand.size()==k.view_for(1).hand.size()
		and z.hand.all(func(o: Dictionary) -> bool: return not o.has("face"))
		and k.view_for(0).players[1].judgment.front().card.id==5 and k.view_for(1).decision.is_empty(),
		"清识 private stock hand/equip click, real Lightning cannot be selected")
		and rejects(["remove_judgment:5:1:shandian","pass"],z.equip.weapon.id)
		and check(submit(z.equip.weapon.id).ok and k._players[1].weapon<0
			and k.view_for(0).players[1].judgment.front().card.id==5 and 1 in k._discard and 6 in k._discard,
			"one equipment receipt and no judge movement") and strict()):
		return false
	if not load_fixture(qing_path,"05-opposed-target-zone"): return false
	var foreign: Array = k._players[0].hand.duplicate()
	z = decision().pc_skill_zone
	return (check(submit(z.hand.front().id).ok and k._players[0].hand.size()==foreign.size()-1 		and k._players[0].weapon==1, "one dark receipt remains opaque until rules resolve")
		and strict())


func kai_other(count: int) -> bool:
	if not load_fixture(kai_path,"07-kai-other-two-start"): return false
	var d := decision()
	var z: Dictionary = d.pc_skill_zone
	var old: Array = k._players[1].hand.duplicate()
	if not (check(z.spell==1522 and z.target==1 and z.flags==Z.HAND and z.hand.size()==old.size()
		and z.group=={"min":1,"max":2} and not z.pass.is_empty() and z.judge.is_empty() and z.equip.is_empty()
		and z.hand.all(func(o: Dictionary) -> bool: return not o.has("face") and String(o.id).begins_with("h"))
		and k.view_for(1).decision.is_empty(),"慨公 hand-only anonymous selection and exact count map")
		and rejects(["h0","pc_zone_group:h0",Ji.KAI_SELF_PREFIX+"4,5","sp_ji_kai_hidden:4:1:sp_kaigong"],
			z.receipts_by_count[2])):
		return false
	if count==0:
		return check(submit(z.pass).ok and k._players[1].hand==old and not decision().has("pc_hand_page"),
			"closing peer picker does not pay or open a display page") and strict()
	if not check(submit(z.receipts_by_count[count]).ok and 135 in k._players[1].hand,"one real count receipt"): return false
	if count==1:
		return check(not decision().has("pc_hand_page") and 134 not in k._players[1].hand,
			"only two suits keeps temporary page closed") and strict()
	d = decision()
	var page: Dictionary = d.pc_hand_page
	var face := get_page_face(page.cards,135)
	if not check(page.cards.size()==4 and face.page_source==1 			and get_page_face(page.cards,4).page_source==100 and get_page_face(page.cards,5).page_source==100
			and page.cards.all(func(o: Dictionary) -> bool: return o.has("type") and o.has("suit")) 			and k.view_for(1).decision.is_empty() and offer("sp_ji_kai_use",135,3).is_empty(),
			"private physical post-swap faces keep current sources and real distance"):
		return false
	var use := offer("sp_ji_kai_use",135,1)
	return (check(use.pc_source_card_use and submit(use.id).ok and 135 not in k._players[1].hand 			and not decision().has("pc_hand_page"), "legitimate original use replaces and clears page once")
		and strict())


func get_page_face(rows: Array, id: int) -> Dictionary:
	for row: Dictionary in rows:
		if int(row.id)==id: return row
	return {}


func kai_self(compare_old: bool) -> bool:
	if not load_fixture(kai_path,"01-kai-own-start",
			K.NATIVE_086_CAST_RULES if compare_old else K.NATIVE_089_CAST_RULES,true): return false
	var picked: Array[int] = [1,2]
	var id := Ji.kaigong_self_id(picked)
	var d := decision()
	if compare_old:
		if not (play("sp_ji_kai_pick",1) and play("sp_ji_kai_pick",2) and play("sp_ji_kai_swap")):
			return false
		return check(decision().options.any(func(o: Dictionary) -> bool:
			return o.card==135 and String(o.id).begins_with("use")) \
			and not decision().options.any(func(o: Dictionary) -> bool: return String(o.id).begins_with("recast")),
			"old pile planner already exposed real Tiesuo use with no recast") and strict()
	var spec: Dictionary = d.pc_kaigong
	var count: int = k.replay_record().commands.size()
	if not (check(spec.stage=="self" and spec.max==2 and spec.min==1 			and not Ji.input_kaigong_self(k,k._frames.back(),k._choice,0,Ai.pick(k.view_for(0)).id).is_empty(),
			"慨公 self genuine own cards, count and legal AI confirmation")
		and rejects([Ji.KAI_SELF_PREFIX,Ji.KAI_SELF_PREFIX+"1,1",Ji.KAI_SELF_PREFIX+"1,2,3",Ji.KAI_SELF_PREFIX+"4",
			Ji.KAI_SELF_PREFIX+"+1",offer("sp_ji_kai_pick",1).id], id)
		and check(submit(id).ok and k.replay_record().commands.size()==count+1, "one canonical ordered self swap command")):
		return false
	d = decision()
	return (check(d.pc_hand_page.cards.size()==4 and get_page_face(d.pc_hand_page.cards,135).page_source==0 			and get_page_face(d.pc_hand_page.cards,1).page_source==100 			and k.view_for(1).decision.is_empty() 			and not d.options.any(func(o: Dictionary) -> bool: return String(o.id).begins_with("recast")) 			and d.options.any(func(o: Dictionary) -> bool: return o.card==135 and o.get("pc_source_card_use",false)),
			"new source tiesuo exists and can only use, cannot recast")
		and play("pass") and check(not decision().has("pc_hand_page"),"page clears on pass") and strict())
