extends SceneTree
## Both forms through actual army-eight moves and the existing local draft model.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const D := preload("res://rules/pc_native_star_dongzhuo.gd")
const R := preload("res://rules/replay_codec.gd")
const Session := preload("res://application/match_session.gd")
const EDIT := preload("res://content/pc_material_edit.gd")
const NativeInput := preload("res://presentation/original_pc/table/native_skill_input.gd")
const AI := preload("res://rules/identity_ai.gd")

var k: K
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> bool:
	if ok: print("PASS ",message)
	else:
		failures += 1
		push_error("PC_BAOXI_107: " + message)
	return ok


func decision() -> Dictionary:
	var seat := k.waiting_seat()
	return k.view_for(seat).decision if seat >= 0 else {}


func offer(action: String, id := -1, target := -1) -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == action and (id < 0 or id == op.card) and (target < 0 or target == op.target):return op
	return {}


func submit(id: String) -> Dictionary:
	var d := decision()
	return k.submit(int(d.actor),int(d.request_id),int(d.revision),id)


func play(action: String, id := -1, target := -1) -> bool:
	var op := offer(action,id,target)
	return check(not op.is_empty() and submit(op.id).ok,"legal %s / %d / %d" % [action,id,target])


func reach(seat: int, kind: String, stage := "", target := -1) -> bool:
	for _step in 120:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind and (stage.is_empty() or d.get("stage") == stage) and (target < 0 or d.get("target") == target):
			return true
		var op := offer("end")
		if op.is_empty():op = offer("pass")
		if op.is_empty():op = offer("discard")
		if op.is_empty():op = offer(D.X_CONFIRM)
		if op.is_empty() or not submit(op.id).ok:break
	return check(false,"reach %s %s/%s t=%s; got %s" % [seat,kind,stage,target,decision().get("kind","none")])


func start(form: String, legacy := false) -> bool:
	k = K.new()
	if legacy:k._military_form_revision = K.NATIVE_106_CAST_RULES
	var heroes := [820,3,9,10,14,19,25,26].map(func(i: int) -> String: return H.key(i))
	var deck: Array = []
	for id in 120:
		var kind: String = {0:"sha",1:"guohe",2:"lebu",3:"renwang"}.get(id,"shan")
		deck.append(["heart",id%13+1,kind])
	if not (check(k.start_military_hero_batch(107820,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"start real 星董卓 military-eight")
		and reach(0,D.ASK,"draw",0) and play("b11_x_draw" if form=="sha" else "pass")
		and reach(0,"play") and play("use",3,0)):
		return false
	if form=="sha":
		return (play("use",0,1) and reach(1,"dodge") and play("respond") and reach(0,"play")
			and play("end") and reach(0,D.ASK,"form")
			and check(1 in k._discard and 2 in k._discard and 3 in k._discard and k._sha_used==1,
				"own 雄进 discards a real batch of nonbasic cards after ordinary Sha quota is spent"))
	return (play("end") and reach(0,D.ASK,"draw",1) and play("b11_x_draw") and reach(1,"play")
		and play("end") and reach(0,D.ASK,"form")
		and check(k._active==1 and k._equipment(0,"armor")=="renwang" and k._players[1].hand.is_empty(),
			"another seat’s 雄进 discard of all basics produces real Duel form off-turn"))


func strict(rev: String) -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape.form_rules==rev and R.validate_replay(tape,true).ok and k.audit_zones().is_empty(),
		"strict "+rev+" replay and physical zone audit")


func baseline(path: String) -> bool:
	if not (start("sha",true) and play("b11_bao_sha") and reach(0,D.ASK,"card") and play("b11_bao_card",32)
		and reach(0,D.ASK,"target") and play("b11_bao_target",-1,1) and reach(1,"dodge") and play("respond")
		and strict("native-military-forms-41")):
		return false
	if not path.is_absolute_path() or FileAccess.file_exists(path):return false
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:return false
	file.store_string(JSON.stringify(k.replay_record(),"  "))
	file.close()
	return true


func modern(form: String, abandon := false) -> bool:
	if not start(form):return false
	var incoming := decision()
	var max_hp: int = k._players[0].max_hp
	var hp_before: Array = k._players.map(func(p: Dictionary)->int:return p.hp)
	var hand: Array[int] = []
	hand.assign(k._players[0].hand)
	var count: int = k.replay_record().commands.size()
	var sha_uses := k._sha_used
	var op := offer("b11_bao_"+form)
	if not check(not op.is_empty(),"expected native form is present: "+form):return false
	var host := Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var accepted := host.local_choice(incoming.request_id,incoming.revision,op.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	var joint := decision()
	var spec: Dictionary = joint.get("pc_material_edit",{})
	var binding: Dictionary = {}
	for b: Dictionary in k.view_for(0).players[0].get("native_skill_buttons",[]):
		if b.key == D.BAO:binding=b;break
	var peer := 1 if form=="sha" else 4
	if not check(accepted and joint.get("stage")=="joint" and joint.effect==D.BAO and not binding.is_empty()
		and spec.get("cards")==hand and spec.get("min")==1 and spec.get("max")==1 and peer in spec.get("targets",[])
		and (4 not in spec.targets if form=="sha" else 3 not in spec.cards)
		and k.view_for(peer).decision.is_empty() and k._players[0].hand==hand and k._players[0].max_hp==max_hp,
		"real MatchSession + actual skill rail offer only own hand and legal targets without debiting " + form):
		return false
	var input := NativeInput.new()
	input.arm_material_edit(binding,joint)
	input.seat=peer
	if not check(input.selected().is_empty(),"a lone target is not an authoritative receipt"):return false
	input.toggle_material(hand[0])
	var card: Array[int] = [hand[0]]
	var wire := EDIT.option_id(card,peer)
	if not check(input.selected().get("id")==wire and k.replay_record().commands.size()==count+1,
		"the existing draft joins material + target locally; neither click advances rules"):return false
	input.toggle_material(hand[0])
	if not check(input.selected().is_empty() and k.replay_record().commands.size()==count+1,
		"reselection is local, and no interim material receipts exist"):return false
	if abandon:
		return play("pass") and check(k._players[0].hand==hand and k._players[0].max_hp==max_hp
			and k._players[0].get("b11_bao_"+form,-1)!=k._round and decision().get("effect")!=D.BAO,
			"cancel after drafting abandons this trigger without paying or spending the round marker") and strict(k._military_form_revision)
	var bogus: Array[int] = [3]
	var two: Array[int] = [hand[0],hand[1]]
	if not check(submit(EDIT.option_id(card,0)).get("reason")=="not_offered"
		and submit(EDIT.option_id(bogus,peer)).get("reason")=="not_offered"
		and submit(EDIT.option_id(two,peer)).get("reason")=="not_offered"
		and k.replay_record().commands.size()==count+1 and k._players[0].max_hp==max_hp,
		"self, equipment/non-hand IDs and a second material are rejected before payment"):
		return false
	if form=="juedou":
		var ai := AI.pick(k.view_for(0))
		var receipt := EDIT.checked_choice(spec,ai.get("id",""))
		if not check(not receipt.is_empty(),"AI produces one legal off-turn atomic Duel receipt"):return false
		wire=receipt.id;peer=int(receipt.target);card.assign(receipt.materials)
	if not check(submit(wire).ok and k.replay_record().commands.size()==count+2 and k._players[0].max_hp==max_hp-1,
		"one atomic confirmation deducts exactly 1 max HP"):
		return false
	if form=="sha" and not (reach(peer,"dodge") and check(k._sha_used==sha_uses,
		"reactive ordinary Sha neither requires nor consumes the active turn quota") and play("pass")):return false
	return check(k._players[peer].hp==hp_before[peer]-1 and k._discard.count(card[0])==1 and k._players[0].get("b11_bao_"+form)==k._round
		,"real converted hit, one physical card consumed, correct per-form quota") \
		and strict(k._military_form_revision)


func _run() -> void:
	var record_legacy := ""
	var verify_legacy := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):record_legacy=arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="):verify_legacy=arg.trim_prefix("--verify-legacy=")
	var ok := false
	if not record_legacy.is_empty():
		ok=baseline(record_legacy)
	else:
		var sha := modern("sha")
		var duel := modern("juedou")
		var cancel := modern("juedou",true)
		ok=sha and duel and cancel
		if not verify_legacy.is_empty():
			var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(verify_legacy))
			ok=check(tape is Dictionary and tape.form_rules=="native-military-forms-41" and R.validate_replay(tape,true).ok,
				"independently captured main forms41 tape remains strict") and ok
	print("PC_BAOXI_107_"+("LEGACY_" if not record_legacy.is_empty() else "RULES_")+("PASS" if ok and failures==0 else "FAIL"))
	quit(int(not ok or failures>0))
