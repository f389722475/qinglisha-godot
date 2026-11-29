extends SceneTree
## The same fixed military setup probes one real playable decision for every
## contract rather than mocking engine offers. --capture-dir also checks two
## real Windows short clicks through the game's mounted table.
const K := preload("res://rules/match_kernel.gd")
const R := preload("res://content/pc_hero_batch01.gd")
const A := preload("res://content/pc_military_identity.gd")
const AI := preload("res://rules/identity_ai.gd")
const InputFlow := preload("res://presentation/original_pc/table/native_skill_input.gd")
const Contracts := preload("res://content/pc_skill_input_contracts.gd")
const Session := preload("res://application/match_session.gd")
const Board := preload("res://presentation/original_pc/table/arena.tscn")
const SEED := 27
const CASES := {
	41: 102, 438: 11072, 694: 1147, # 乱击 (ordinary, 界, 谋)
	105: 282, 365: 291, 370: 360, 455: 812, # 决死、资援、抚蛮、断发
	119: 223, 126: 2104, 484: 11122, 660: 1463, # 咒缚、奋迅、武缘、谋制衡
	329: 489, 600: 869, 156: 236, 184: 750, 170: 433, # 慎行、界慎行、散谣、灭计、弓骑
	755: 1179, 578: 890, # 苦谏、破降
	380: 762, 908: 1631, # 矫诏、秉德
}
const LIVE := [41, 370]
var _out := ""
var _submitted := 0
var _rejected := 0
var _errors: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> bool:
	if not ok:
		_errors.append(message)
		printerr("NATIVE_MATERIAL_OPENERS_FAIL ", message)
	return ok


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _check("--isolated-prefs" in args, "runner must use isolated preferences"):
		quit(2)
		return
	var live := not _out.is_empty()
	if not _check(not live or (_out.is_absolute_path() and DisplayServer.get_name() == "Windows"), "absolute capture path and Windows renderer"):
		quit(2)
		return
	_check(CASES.size() == Contracts.MATERIAL_OPENERS.size() and CASES.values().all(
			func(spell: int) -> bool: return Contracts.MATERIAL_OPENERS.has(spell)), "one distinct real profile per contract")
	var ran := 0
	for id: int in LIVE if live else CASES.keys():
		if await _trial(id, live):
			ran += 1
	_check(ran == (LIVE.size() if live else CASES.size()), "all requested fixtures verified")
	if _errors.is_empty():
		print("NATIVE_MATERIAL_OPENERS_PASS ", ran, " actual military windows; mode=", "Windows clicks" if live else "seeded rules+classifier+clock")
	quit(int(not _errors.is_empty()))


func _trial(id: int, live: bool) -> bool:
	var k := K.new()
	var heroes := [id, 1, 2, 3, 4, 5, 7, 9].map(func(n: int) -> String: return R.key(n))
	if not _check(k.start_military_hero_batch(SEED, heroes[0], A.EIGHT,
			{"heroes": heroes, "roles": A.roles(A.EIGHT)}, R.REVISION_B5_V1), "%d military setup" % id):
		return false
	for _n in 160:
		var seat := k.waiting_seat()
		if seat < 0:
			break
		var v := k.view_for(seat)
		var d: Dictionary = v.decision
		if seat == 0 and d.kind == "play":
			break
		var pick := AI.pick(v)
		if pick.is_empty() or not k.submit(seat, d.request_id, d.revision, pick.id).ok:
			break
	var v := k.view_for(0)
	var before: Dictionary = v.decision
	var spell: int = CASES[id]
	var contract: Array = Contracts.MATERIAL_OPENERS[spell]
	var binding: Array = v.players[0].get("native_skill_buttons", []).filter(
		func(b: Dictionary) -> bool: return int(b.spell) == spell and b.key == contract[1])
	if not _check(before.get("kind") == "play" and binding.size() == 1, "%d opening and active binding" % id):
		return false
	var plan := InputFlow.classify(binding[0], before, v.hand)
	if not _check(plan.get("mode") == "open" and plan.get("ops", []).size() == 1, "%d opens on short click, no preliminary confirm" % id):
		return false
	var first: Dictionary = plan.ops[0]
	_check(first.action == contract[0] and first.skill == contract[1] and int(first.card) == -1
		and int(first.target) == -1, "%d pure opener payload" % id)
	_negative_cases(v, before, binding[0], first, id)
	var hands_and_zones := k._players.duplicate(true)
	var deck := k._deck.duplicate()
	var discard := k._discard.duplicate()
	var events: Array = v.events.duplicate(true)
	var host := Session.new()
	host.local_pc_play_seconds = Session.DEMO_PLAY_SECONDS
	root.add_child(host)
	var table
	_submitted = 0
	_rejected = 0
	if live:
		table = Board.instantiate()
		table.assemble(8)
		root.add_child(table)
		table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		host.changed.connect(table.apply_view)
		table.choice_requested.connect(func(request: int, revision: int, key: String) -> void:
			_submitted += 1
			if not host.local_choice(request, revision, key):
				_rejected += 1)
	host._begin_live(k, A.EIGHT)
	var deadline: int = int(host.current_view().decision_clock.deadline_ms)
	if live:
		await create_timer(2.5).timeout
		var button_index: int = v.players[0].native_skill_buttons.find(binding[0])
		await _press(table._standard_skills[button_index])
		_check(_submitted == 1 and _rejected == 0, "%d one short-click request at UI" % id)
	else:
		_check(host.local_choice(int(before.request_id), int(before.revision), first.id), "%d engine accepts opener" % id)
	var opened: Dictionary = host.current_view().decision
	var available: Array = opened.get("options", [])
	var held_ids: Array = v.hand.map(func(card: Dictionary) -> int: return int(card.id))
	var source_cards: Array = available.filter(func(op: Dictionary) -> bool: return op.action != "pass")
	var optional: Array = available.filter(func(op: Dictionary) -> bool: return op.action == "pass")
	var kind_ok := _check(opened.get("kind") == contract[2] and opened.get("stage") == contract[3]
		and opened.get("effect") == contract[1] and opened.get("request_id") != before.request_id,
		"%d first native material stage directly" % id)
	_check(optional.size() == 1 and not source_cards.is_empty() and source_cards.all(
		func(op: Dictionary) -> bool: return int(op.card) in held_ids and int(op.target) < 0),
		"%d optional own-card picker" % id)
	_check(k.view_for(1).decision.is_empty(), "%d private selection" % id)
	_check(k._players == hands_and_zones and k._deck == deck and k._discard == discard and k.view_for(0).events == events,
		"%d opener moves no card, spends no mark, emits no skill event" % id)
	_check(int(host.current_view().get("decision_clock", {}).get("deadline_ms", -1)) == deadline,
		"%d opening preserves play countdown" % id)
	if optional.size() == 1:
		_check(host._expired_option(host.current_view(), opened).id == optional[0].id,
			"%d timeout rejects unconfirmed selection" % id)
		if live and kind_ok:
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png(_out.path_join("%d-first-material.png" % id)) == OK,
				"%d capture live selection" % id)
			var cancel: BaseButton = table._flow.get_node_or_null("SkillCancel") if opened.has("pc_material_edit") else table._flow.get_node_or_null("Action_pass")
			await _press(cancel)
			_check(_submitted == 2 and _rejected == 0, "%d real cancel click" % id)
		else:
			_check(host.local_choice(int(opened.request_id), int(opened.revision), optional[0].id), "%d engine accepts cancel" % id)
	var closed: Dictionary = host.current_view().decision
	_check(closed.get("kind") == "play" and k._players == hands_and_zones and k._deck == deck and k._discard == discard
		and k.view_for(0).events == events, "%d cancel resumes same play without game effects" % id)
	_check(int(host.current_view().get("decision_clock", {}).get("deadline_ms", -1)) == deadline,
		"%d cancel does not grant more time" % id)
	host.stop()
	host.queue_free()
	if live:
		table.queue_free()
	await process_frame
	print("NATIVE_MATERIAL_OPENER ", id, " ", spell, " ", contract[2], "/", contract[3])
	return kind_ok


func _negative_cases(view: Dictionary, before: Dictionary, binding: Dictionary, op: Dictionary, id: int) -> void:
	var untrusted := before.duplicate()
	var wrong := op.duplicate()
	wrong.action = "not_this_contract"
	untrusted.options = [wrong]
	_check(InputFlow.classify(binding, untrusted, view.hand).get("mode") == "confirm", "%d same spell, unknown verb fails closed" % id)
	wrong = op.duplicate()
	wrong.materials = [99]
	untrusted.options = [wrong]
	_check(InputFlow.classify(binding, untrusted, view.hand).get("mode") != "open", "%d preselected physical material does not bypass confirm" % id)
	for pair: Array in [[227, "sp_qiangwu"], [752, "yj_fencheng"]]:
		for other: Dictionary in view.players[0].native_skill_buttons:
			if int(other.spell) == int(pair[0]) and other.key == pair[1]:
				_check(InputFlow.classify(other, before, view.hand).get("mode") == "confirm",
					"%d same-verb immediate/limited skill still needs confirm" % id)


func _press(button: BaseButton) -> void:
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "enabled real table control"):
		return
	var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)
	for _i in 4:
		await process_frame
