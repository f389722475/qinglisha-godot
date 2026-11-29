extends SceneTree
## An actual second-round prepare attack on a naturally equipped distant seat.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const B := preload("res://rules/pc_native_star_bells.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Session := preload("res://application/match_session.gd")
const EDIT := preload("res://content/pc_material_edit.gd")
const AI := preload("res://rules/identity_ai.gd")
const NativeInput := preload("res://presentation/original_pc/table/native_skill_input.gd")
const PEER := 4
const ARMOR := 16

var k: K
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> bool:
	if ok: print("PASS ",label)
	else:
		failures += 1
		push_error("PC_SHEQUE_106: " + label)
	return ok

func decision() -> Dictionary:
	var a := k.waiting_seat()
	return k.view_for(a).decision if a >= 0 else {}

func offer(action: String, id := -1) -> Dictionary:
	for row: Dictionary in decision().get("options",[]):
		if row.action == action and (id < 0 or row.card == id): return row
	return {}

func submit(id: String) -> Dictionary:
	var d := decision()
	return k.submit(d.actor,d.request_id,d.revision,id)

func play(action: String, id := -1) -> bool:
	var op := offer(action,id)
	return check(not op.is_empty() and submit(op.id).ok,"legal " + action + " / " + str(id))

func start_case(literal: bool, armor: bool, legacy := false) -> bool:
	k = K.new()
	if legacy: k._military_form_revision = K.NATIVE_105_CAST_RULES
	var heroes := [523,3,9,10,14,19,25,26].map(func(i: int) -> String: return H.key(i))
	var deck: Array = []
	for i in 120:
		var key := "shan"
		if i == 0: key = "zhangba"
		if i == 1 and literal: key = "sha"
		if i == ARMOR and armor: key = "renwang"
		deck.append(["spade",i%13+1,key])
	return check(k.start_military_hero_batch(106523,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"start real 星甘宁 military-eight")

func until_prepare() -> bool:
	for _step in 150:
		var d := decision()
		var a := int(d.get("actor",-1))
		if (d.get("kind") == B.ASK and d.get("effect") == B.SHE) or (k._round >= 2 and a == PEER and d.get("kind") == "play"):
			return true
		var op := {}
		if k._round == 1 and d.get("kind") == "play":
			if a == 0: op = offer("use",0)
			if a == PEER: op = offer("use",ARMOR)
		if op.is_empty():
			for row: Dictionary in d.get("options",[]):
				if row.action in ["pass","end","discard"] and not (row.action == "discard" and row.card == 1):
					op = row; break
		if op.is_empty() or not submit(op.id).ok: break
	return check(false,"reach second-round distant preparation: " + str(decision().get("kind","none")))

func strict(revision: String) -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape.form_rules == revision and Replay.validate_replay(tape,true).ok and k.audit_zones().is_empty(),
		"strict " + revision + " replay and physical zone audit")

func baseline(path: String) -> bool:
	if not (start_case(false,true,true) and until_prepare()
		and check(decision().get("actor") == PEER and decision().get("kind") == "play" and k._equipment(0,"weapon") == "zhangba"
			and k._equipment(PEER,"armor") == "renwang" and k._players[0].hand.size() >= 2,
			"unmodified main: no physical Sha and no Spear entry entirely skips SheQue")
		and strict("native-military-forms-40")):
		return false
	if not path.is_absolute_path() or FileAccess.file_exists(path): return false
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(k.replay_record(),"  "))
	file.close()
	return true

func spear_path() -> bool:
	if not (start_case(false,true) and until_prepare()): return false
	var d := decision()
	var start := offer("b10_bell_spear")
	var hand: Array = k._players[0].hand.duplicate()
	var n: int = k.replay_record().commands.size()
	var hp: int = k._players[PEER].hp
	var sha_uses := k._sha_used
	if not check(d.get("kind") == B.ASK and d.get("actor") == 0 and k._active == PEER and k._phase == "prepare"
		and k._equipment(0,"weapon") == "zhangba" and k._equipment(PEER,"armor") == "renwang"
		and k._distance(0,PEER) > k._attack_reach(0,"zhangba") and not start.is_empty() and start.target == PEER
		and offer("b10_bell_sha").is_empty(),"Spear-only SheQue opens for the equipped preparing seat outside normal reach"):
		return false
	var host := Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var accepted := host.local_choice(d.request_id,d.revision,start.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	var first: int = hand[0]
	var second: int = hand[1]
	var one: Array[int] = [first]
	var pair: Array[int] = [first,second]
	var spec: Dictionary = decision().get("pc_material_edit",{})
	var binding: Dictionary = {}
	for button: Dictionary in k.view_for(0).players[0].get("native_skill_buttons",[]):
		if button.key == B.SHE: binding = button; break
	if not check(accepted and decision().get("stage") == "shoot_spear" and k.replay_record().commands.size() == n+1
		and k._players[0].hand == hand and k.view_for(PEER).decision.is_empty()
		and spec.get("min") == 2 and spec.get("max") == 2 and spec.get("targets") == [] and not binding.is_empty(),
		"real MatchSession opens a private, non-debiting shared two-card draft with the actual SheQue rail"):
		return false
	var input := NativeInput.new()
	input.arm_material_edit(binding,decision())
	input.toggle_material(first)
	if not check(input.selected().is_empty(),"the existing NativeSkillInput refuses to confirm one material"):return false
	input.toggle_material(second)
	if not check(input.selected().get("id") == EDIT.option_id(pair,-1),"shared NativeSkillInput builds the one exact pair receipt"):return false
	input.toggle_material(second)
	if not (check(input.selected().is_empty() and k.replay_record().commands.size() == n+1,
		"undo is local and never advances the authority or adds a replay receipt") and play("pass")
		and check(decision().get("stage") == "next" and k._players[0].hand == hand and k._players[PEER].hp == hp,
			"cancelling one-card draft returns to the same SheQue offer without paying or attacking")
		and play("b10_bell_spear")):
		return false
	var repeated: Array[int] = [first,first]
	var foreign: Array[int] = [first,ARMOR]
	var req: int = decision().request_id
	var before: int = k.replay_record().commands.size()
	if not check(k._players[0].hand == hand and submit(EDIT.option_id(pair,PEER)).get("reason") == "not_offered"
		and submit(EDIT.option_id(repeated,-1)).get("reason") == "not_offered"
		and submit(EDIT.option_id(foreign,-1)).get("reason") == "not_offered"
		and submit(EDIT.option_id(one,-1)).get("reason") == "not_offered"
		and decision().request_id == req and k.replay_record().commands.size() == before,
		"incomplete, duplicate, foreign materials and target override all rejected with no receipt"):
		return false
	var ai := AI.pick(k.view_for(0))
	var commit := EDIT.checked_choice(spec,ai.get("id",""))
	if not (check(not commit.is_empty() and submit(commit.id).ok and k.replay_record().commands.size() == before+1
		and decision().get("kind") == "dodge" and decision().get("actor") == PEER,
		"AI pays one atomic receipt without cycling; black converted Sha bypasses actual Renwang Shield") and play("pass")):
		return false
	return check(k._players[PEER].hp == hp-1 and k._sha_used == sha_uses
		and commit.materials.all(func(id:int)->bool:return k._discard.count(id)==1)
		and k._ordering.is_empty() and decision().get("actor") == PEER
		and decision().get("kind") == "play", "one normal hit, two materials consumed once, no Sha quota and no repeat SheQue") \
		and k._native_106_skill_cast_rules() and strict(k._military_form_revision)

func existing_paths() -> bool:
	if not (start_case(true,true) and until_prepare() and not offer("b10_bell_spear").is_empty()
		and play("b10_bell_sha",1) and check(decision().get("kind") == "dodge","literal Sha remains available and ignores armor")
		and play("respond") and k._native_106_skill_cast_rules() and strict(k._military_form_revision)):
		return false
	return (start_case(false,false) and until_prepare()
		and check(k._equipment(PEER,"armor").is_empty() and decision().get("actor") == PEER and decision().get("kind") == "play",
			"without target equipment SheQue is never offered even with a Spear and two materials"))

func _run() -> void:
	var record_legacy := ""
	var verify_legacy := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="): record_legacy = arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="): verify_legacy = arg.trim_prefix("--verify-legacy=")
	var ok := false
	if not record_legacy.is_empty():
		ok = baseline(record_legacy)
	else:
		var main := spear_path()
		var existing := existing_paths()
		ok = main and existing
		if not verify_legacy.is_empty():
			var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(verify_legacy))
			ok = check(tape is Dictionary and tape.form_rules == "native-military-forms-40"
				and Replay.validate_replay(tape,true).ok,"independently captured main forms40 tape remains strict") and ok
	print("PC_SHEQUE_106_" + ("LEGACY_" if not record_legacy.is_empty() else "RULES_") + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))
