extends SceneTree
## Exercise 锦帆 through a normal eight-player military discard phase.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const Army := preload("res://content/pc_military_identity.gd")
const B := preload("res://rules/pc_native_star_bells.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Edit := preload("res://content/pc_material_edit.gd")
const AI := preload("res://rules/identity_ai.gd")
const Session := preload("res://application/match_session.gd")
const Arena := preload("res://presentation/original_pc/table/arena.tscn")

var k: K
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> bool:
	if ok: print("PASS ", label)
	else:
		failures += 1
		push_error("PC_JINFAN_110: " + label)
	return ok

func decision() -> Dictionary:
	var a := k.waiting_seat()
	return k.view_for(a).decision if a >= 0 else {}

func offer(action: String, id := -1) -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == action and (id < 0 or op.card == id): return op
	return {}

func submit(wire: String) -> Dictionary:
	var d := decision()
	return k.submit(d.actor, d.request_id, d.revision, wire)

func play(action: String, id := -1) -> bool:
	var o := offer(action, id)
	return check(not o.is_empty() and submit(o.id).ok, "legal %s/%d" % [action, id])

func reach(a: int, kind: String, stage := "") -> bool:
	for _i in 160:
		var d := decision()
		if d.get("actor") == a and d.get("kind") == kind and (stage.is_empty() or d.get("stage") == stage): return true
		var o := offer("end")
		if o.is_empty(): o = offer("pass")
		if o.is_empty(): o = offer("discard")
		if o.is_empty() or not submit(o.id).ok: break
	return check(false, "reach %d %s/%s, got %s" % [a, kind, stage, str(decision().get("kind", "none"))])

func setup(legacy := false) -> bool:
	k = K.new()
	if legacy: k._military_form_revision = "native-military-forms-44"
	var heroes := [523, 3, 9, 10, 14, 19, 25, 26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for i in 120:
		var suit: String = {0:"heart", 1:"heart", 2:"diamond", 3:"club", 32:"spade"}.get(i, "heart")
		deck.append([suit, i%13+1, "sha" if i==4 else "shan"])
	return (check(k.start_military_hero_batch(110523, heroes[0], Army.EIGHT,
		{"roles":Army.roles(Army.EIGHT), "heroes":heroes, "deck":deck}, H.REVISION_B5_V1), "open 星甘宁 in real military-eight")
		and reach(0, "play") and play("end") and reach(0, B.ASK, "store")
		and check(k._phase == "discard" and k._players[0].hand == [0,1,2,3,32,33] and decision().effect == B.JIN,
			"regular draw and End produce genuine 锦帆 decision with every suit and duplicate hearts"))

func old_store() -> bool:
	return (play("b10_bell_card", 0) and check(offer("b10_bell_card", 1).is_empty() and offer("b10_bell_card", 0).is_empty(),
		"old selector claims one heart immediately and does not offer undo")
		and play("b10_bell_card", 2) and play("b10_bell_store")
		and check(L.pile(k, 0, B.PILE) == [0,2] and k._players[0].hand.size() == 4, "old separate replies still park two physical bells"))

func strict(revision: String) -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape.form_rules == revision and Replay.validate_replay(tape,true).ok and k.audit_zones().is_empty(),
		"strict " + revision + " replay and physical zones")

func record(path: String) -> bool:
	if not (setup(true) and old_store() and strict("native-military-forms-44")): return false
	if not path.is_absolute_path() or FileAccess.file_exists(path): return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(k.replay_record(), "  "))
	file.close()
	return true

func click(control: Control) -> bool:
	if not check(control != null and control.is_visible_in_tree(), "visible production control"): return false
	var at := control.get_global_transform_with_canvas() * (control.size*0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion,true)
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed = down
		root.push_input(e,true)
	for _i in 4: await process_frame
	return true

func arena_commit(wire: String, count: int) -> bool:
	root.size = Vector2i(1334,750)
	var table := Arena.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	root.add_child(host)
	var sent: Array[String] = []
	host.local_pc_play_seconds = 60
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(req: int, rev: int, id: String) -> void:
		if host.local_choice(req,rev,id): sent.append(id)
		host._timer.stop())
	host._begin_live(k,Army.EIGHT)
	host._timer.stop()
	for _i in 100:
		if table._opening == null and table._auto_input_clear(): break
		await create_timer(0.06).timeout
	var tile := func(id: int) -> Control: return table._row.get_node_or_null("Hand_%d" % id) as Control
	var confirm := func() -> Button: return table.find_child("ConfirmAction",true,false) as Button
	var ok := (check(table._skill_input.mode == "material_edit" and table._skill_input.spell == 11196 and confirm.call().disabled,
		"production arena binds 锦帆, empty draft cannot confirm")
		and await click(tile.call(0))
		and check(not table._skill_input.has_card(1) and table._skill_input.picked == [0], "same-suit alternative is unavailable")
		and await click(tile.call(0))
		and check(table._skill_input.has_card(1) and table._skill_input.picked.is_empty(), "real second click undoes the card without choosing")
		and await click(tile.call(1)) and await click(tile.call(2))
		and check(sent.is_empty() and k.replay_record().commands.size() == count and L.pile(k,0,B.PILE).is_empty(),
			"all hand clicks are local before confirmation")
		and await click(confirm.call())
		and check(sent == [wire], "existing Confirm sends exactly one selected-bells receipt"))
	host.stop()
	host.queue_free()
	table.queue_free()
	return ok

func modern(table_smoke: bool) -> bool:
	if not setup(): return false
	var d := decision()
	var spec: Dictionary = d.get("pc_material_edit", {})
	var hand: Array = k._players[0].hand.duplicate()
	var count: int = k.replay_record().commands.size()
	if not check(spec.get("min") == 1 and spec.get("max") == 4 and spec.get("targets") == []
		and spec.get("cards") == hand and k.view_for(1).decision.is_empty() and offer("b10_bell_card").is_empty(),
		"only seat 0 receives own hand projection; one to four and no target or legacy per-card option"):
		return false
	var invalid: Array[String] = [Edit.option_id([], -1), Edit.option_id([0,1], -1), Edit.option_id([0,0], -1),
		Edit.option_id([0,2,3,32,33], -1), Edit.option_id([4], -1), Edit.option_id([0], 0)]
	if not check(invalid.all(func(id: String) -> bool: return submit(id).get("reason") == "not_offered")
		and not k.submit(1,d.request_id,d.revision,Edit.option_id([0],-1)).ok
		and k.replay_record().commands.size() == count and k._players[0].hand == hand,
		"empty, duplicate suit/entity, five, other hand, target and wrong actor cannot move any card"):
		return false
	var picked := AI.pick(k.view_for(0))
	if not check(not Edit.checked_choice(spec, picked.get("id", "")).is_empty(), "AI submits a valid group-aware declaration"): return false
	var wire := Edit.option_id([1,2], -1)
	var accepted: bool = await arena_commit(wire,count) if table_smoke else submit(wire).ok
	var outside: Dictionary = k.view_for(1).players[0].get("general_piles", {}).get(B.PILE, {})
	if not check(accepted and k.replay_record().commands.size() == count+1 and L.pile(k,0,B.PILE) == [1,2]
		and k._players[0].hand.size() == 4 and outside.get("faces",[]).map(func(o: Dictionary) -> int: return o.id) == [1,2]
		and not k.submit(0,d.request_id,d.revision,wire).ok,
		"confirmed cards enter public bell zone, cease being hand, and stale declaration cannot repeat"):
		return false
	if not (reach(0,"play") and play("end") and reach(0,B.ASK,"store")): return false
	d = decision()
	spec = d.get("pc_material_edit", {})
	if not check(0 in k._players[0].hand and 33 in k._players[0].hand and spec.get("cards",[]) == [3,32]
		and submit(Edit.option_id([0],-1)).get("reason") == "not_offered", "later discard excludes the already stored hearts and diamonds"):
		return false
	var again: Array = k._players[0].hand.duplicate()
	return (play("pass") and check(L.pile(k,0,B.PILE) == [1,2] and k._players[0].hand == again,
		"declining additional bells does not move any cards") and strict("native-military-forms-45"))

func full_store() -> bool:
	if not setup(): return false
	return (check(submit(Edit.option_id([0,2,3,32],-1)).ok and L.pile(k,0,B.PILE)==[0,2,3,32]
		and k._players[0].hand==[1,33], "one confirmation supports the maximum four distinct suits")
		and strict("native-military-forms-45"))

func _run() -> void:
	var old_out := ""
	var old_in := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="): old_out = arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="): old_in = arg.trim_prefix("--verify-legacy=")
	var ok := false
	if not old_out.is_empty(): ok = record(old_out)
	else:
		ok = await modern("--table-smoke" in OS.get_cmdline_user_args())
		ok = full_store() and ok
		if not old_in.is_empty():
			var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(old_in))
			ok = check(tape is Dictionary and tape.get("form_rules") == "native-military-forms-44" and Replay.validate_replay(tape,true).ok,
				"forms44 original sequence still validates") and ok
	print("PC_JINFAN_110_" + ("LEGACY_" if not old_out.is_empty() else "RULES_") + ("PASS" if ok and failures==0 else "FAIL"))
	quit(int(not ok or failures>0))
