extends SceneTree
## A native Army table, legal seeded requests and actual GUI clicks.

const Demo := preload("res://presentation/original_pc/front/demo_match.gd")
const Front := preload("res://presentation/original_pc/front/front_shell.gd")
const Board := preload("res://presentation/original_pc/table/table.gd")
const Assist := preload("res://presentation/original_pc/table/response_preselection.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Ai := preload("res://rules/identity_ai.gd")
const BASE := Vector2i(1334, 750)

var _out := ""
var _checks: Array[String] = []
var _sent: Array[String] = []
var _demo: Demo
var _table: Board


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=94" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty() and DirAccess.get_directories_at(_out).is_empty(),
			"actual Windows client and fresh isolated output"):
		return
	root.size = BASE
	var prefs := Prefs.live()
	prefs.path = _out.path_join("prefs.cfg")
	prefs.choose_motion("off")
	prefs.choose_audio_level("music", 0)
	if not _ok(prefs.response_preselection and _projection_checks(), "default on with a narrowly scoped visible projection"):
		return
	_demo = Demo.new()
	root.add_child(_demo)
	_demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _ok(_demo.open_mode(Army.EIGHT, _out.path_join("profile")), "open production Army mode"):
		return

	var fixture := _start_round("dodge", "shan")
	if not _ok(not fixture.is_empty(), "reach a real Army dodge request with an ordinary Flash"):
		return
	await _frames()
	var card := int(fixture.card)
	var ask: Dictionary = fixture.decision
	var tape: Array = _demo._session._kernel.replay_record().commands
	if not _ok(_sent.is_empty() and _table._selected_id == card and _table._selected_effect == "shan"
			and _table._selected_skill.is_empty() and not _button("ConfirmAction").disabled
			and _view().decision == ask and tape.size() == fixture.commands,
			"entering the request raises the physical card and enables Confirm without issuing a choice"):
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _ok(frame.get_size() == BASE and frame.save_png(_out.path_join("01-ordinary-dodge.png")) == OK, "capture preselection in actual Army window"):
		return
	if not await _click("ClearSelection"):
		return
	_demo._session._publish()
	root.size = Vector2i(1680, 720)
	await _frames()
	if not _ok(_table._selected_id == -1 and _button("ConfirmAction").disabled and _sent.is_empty()
			and _view().decision == ask, "manual clear survives same-request refresh and window resize"):
		return
	if not await _click("Hand_%d" % card) or not _ok(_table._selected_id == card and _sent.is_empty(),
			"manual selection still raises the card without submitting"):
		return
	if not await _click("ConfirmAction"):
		return
	var responded: bool = _view().events.any(func(e: Dictionary) -> bool:
		return e.kind == "respond" and e.actor == 0 and e.card == "shan" and int(e.get("seq", -1)) > fixture.event_tail)
	if not _ok(_sent == [fixture.option] and _view().revision > ask.revision and responded,
			"actual confirm submitted the same offered option and played Flash"):
		return

	prefs.choose_response_preselection(false)
	var on_disk := ConfigFile.new()
	if not _ok(on_disk.load(prefs.path) == OK and not bool(on_disk.get_value("match", "response_preselection")),
			"the opt-out persists to the isolated profile preferences"):
		return
	_demo._show_picker()
	fixture = _start_round("dodge", "shan")
	await _frames()
	if not _ok(not fixture.is_empty() and _table._selected_id == -1 and _button("ConfirmAction").disabled,
			"opt-out preserves manual input on the next real response"):
		return
	prefs.choose_response_preselection(true)
	_demo._session._publish()
	await _frames()
	if not _ok(_table._selected_id == -1 and _button("ConfirmAction").disabled and _sent.size() == 1,
			"enabling during the same pending request never reselects it"):
		return
	if not await _click("Action_pass") or not _ok(_sent.size() == 2 and _sent[1].begins_with("pass:"),
			"an explicit pass still submits only the pass option"):
		return

	_demo._show_picker()
	_demo._seed = 2 # Deterministic legal Duel from the standard AI path.
	fixture = _start_round("duel", "sha")
	await _frames()
	if not _ok(not fixture.is_empty() and _table._selected_id == fixture.card
			and _table._selected_effect == "sha" and not _button("ConfirmAction").disabled and _sent.size() == 2,
			"ordinary Duel also raises legal physical Slash without auto-submitting"):
		return
	if not await _click("ConfirmAction") or not _ok(_sent.size() == 3 and _sent[2] == fixture.option,
			"one actual Confirm click answers Duel with the chosen physical card"):
		return
	_demo._show_picker()
	fixture = _start_round("aoe_sha", "sha")
	await _frames()
	if not _ok(not fixture.is_empty() and _table._selected_id == fixture.card and _sent.size() == 3
			and not _button("ConfirmAction").disabled, "ordinary Savage Assault asks for a preselected physical Slash"):
		return
	if not await _click("ConfirmAction") or not _ok(_sent.size() == 4 and _sent[3] == fixture.option,
			"actual confirm answers Savage Assault"):
		return
	_demo._show_picker()
	_demo._seed = 1
	fixture = _start_round("rescue", "tao", 3)
	await _frames()
	if not _ok(not fixture.is_empty() and _view().players[0].role == "zhong" and _view().players[3].role == "zhu",
			"real rescue request for the publicly revealed lord"):
		return
	var hp: int = _view().players[3].hp
	if not _ok(hp <= 0 and _table._selected_id == fixture.card and _sent.size() == 4
			and not _button("ConfirmAction").disabled, "Peach is only preselected for the bound same-side rescue target"):
		return
	if not await _click("ConfirmAction") or not _ok(_sent.size() == 5 and _sent[4] == fixture.option
			and int(_view().players[3].hp) == hp + 1, "actual confirm spends the Peach on that same target"):
		return
	_demo._session.stop()
	root.remove_child(_demo)
	_demo.queue_free()
	await _frames()
	if not await _settings_roundtrip():
		return
	var receipt := FileAccess.open(_out.path_join("response-preselection-live.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({
		"status": "PASS", "checks": _checks, "gui_commands": _sent, "seeds": {"dodge": 94, "duel": 2, "aoe_sha": 2, "rescue": 1},
		"screenshots": ["01-ordinary-dodge.png", "02-match-settings.png"],
	}, "\t") + "\n")
	print("PC_RESPONSE_PRESELECTION_LIVE PASS: %d checks" % _checks.size())
	quit()


func _start_round(kind: String, printed: String, fixed_target := -1) -> Dictionary:
	_demo._start_army("guanyu")
	_table = _demo._table as Board
	if _table == null:
		return {}
	var session := _demo._session
	session._timer.stop()
	_table.choice_requested.connect(func(_id: int, _rev: int, option: String) -> void: _sent.append(option))
	var sim = session._kernel
	for step in 1800:
		if sim.finished():
			break
		var actor: int = sim.waiting_seat()
		var view: Dictionary = sim.view_for(actor)
		var d: Dictionary = view.decision
		if actor == 0 and d.kind == kind and not d.has("remaining") and (fixed_target < 0 or d.target == fixed_target):
			for card: Dictionary in view.hand:
				if card.type != printed:
					continue
				for option: Dictionary in d.options:
					if option.card == card.id and option.effective == printed and option.action == "respond" and option.skill == "":
						session._publish()
						session._timer.stop()
						return {"card": card.id, "option": option.id, "decision": d,
							"commands": sim.replay_record().commands.size(), "event_tail": view.events.back().seq}
		var choice := Ai.pick(view)
		if choice.is_empty() or not sim.submit(actor, d.request_id, d.revision, choice.id).ok:
			break
	return {}


func _projection_checks() -> bool:
	var view := {"hand": [{"id": 2, "type": "shan"}, {"id": 1, "type": "shan"}],
		"decision": {"kind": "dodge", "actor": 0, "effect": "sha", "options": [
			{"card": 1, "action": "respond", "effective": "shan", "skill": ""},
			{"card": 2, "action": "respond", "effective": "shan", "skill": ""},
		]}}
	if not _ok(Assist.pick(view).card == 2, "first owned legal physical card, not option order"):
		return false
	view.decision.options[1].borrowed_from = 2
	if not _ok(Assist.pick(view).card == 1, "borrowed offers are not selected"):
		return false
	view.decision.remaining = 2
	if not _ok(Assist.pick(view).is_empty(), "multi-stage responses remain manual"):
		return false
	view.decision.erase("remaining")
	view.decision.kind = "play"
	if not _ok(Assist.pick(view).is_empty(), "no automatic card selection on own turn"):
		return false
	view.decision = {"kind": "rescue", "actor": 0, "target": 1, "options": [
		{"card": 3, "action": "respond", "effective": "tao", "skill": ""},
	]}
	view.hand = [{"id": 3, "type": "tao"}]
	view.players = [{"alive": true, "role": "zhong"}, {"alive": true, "role": ""}]
	if not _ok(Assist.pick(view).is_empty(), "never infer a hidden teammate for Peach"):
		return false
	view.players[1].role = "zhu"
	if not _ok(Assist.pick(view).card == 3, "Peach may be selected for the revealed same-side lord"):
		return false
	view.replay = true
	return _ok(Assist.pick(view).is_empty(), "replay never selects a hand card")


func _settings_roundtrip() -> bool:
	root.size = BASE
	var front := Front.new()
	front.accounts.base = _out.path_join("test-accounts")
	root.add_child(front)
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var limit := Time.get_ticks_msec() + 5000
	while front.state != "welcome" and Time.get_ticks_msec() < limit:
		await process_frame
	if not _ok(front.state == "welcome" and front.accounts.login("response-test", "unused local test input"),
			"settings roundtrip uses a real isolated local account"):
		return false
	Prefs.live().bind_demo_account(front.accounts)
	front._battle_settings()
	await _frames()
	var toggle := front._overlay.find_child("ResponsePreselection",true,false) as BaseButton
	if not _ok(toggle != null and toggle.is_visible_in_tree() and Prefs.live().response_preselection,
			"native match settings shows the response control"):
		return false
	await _point(toggle.get_global_rect().get_center())
	if not _ok(not Prefs.live().response_preselection and String(front.accounts.current.prefs).contains("response_preselection=false"),
			"clicking native setting persists the opt-out on this account"):
		return false
	await RenderingServer.frame_post_draw
	if not _ok(root.get_texture().get_image().save_png(_out.path_join("02-match-settings.png")) == OK, "capture match setting"):
		return false
	toggle = front._overlay.find_child("ResponsePreselection",true,false) as BaseButton
	await _point(toggle.get_global_rect().get_center())
	var saved := _ok(Prefs.live().response_preselection and String(front.accounts.current.prefs).contains("response_preselection=true"),
		"clicking again restores default-on assistance")
	Prefs.live().bind_demo_account()
	root.remove_child(front)
	front.queue_free()
	await _frames()
	return saved


func _view() -> Dictionary:
	return _demo._session.current_view()


func _button(id: String) -> Button:
	return _table.find_child(id, true, false) as Button


func _click(id: String) -> bool:
	var button := _button(id)
	if not _ok(button != null and button.is_visible_in_tree() and not button.disabled, "click enabled " + id):
		return false
	var point := button.get_global_rect().get_center()
	if id.begins_with("Hand_"):
		point.x = button.get_global_rect().position.x + 12.0
	await _point(point)
	return true


func _point(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await _frames()


func _frames() -> void:
	for i in 4:
		await process_frame


func _ok(value: bool, label: String) -> bool:
	if value:
		_checks.append(label)
	else:
		push_error("PC_RESPONSE_PRESELECTION_LIVE FAIL [%d] %s" % [_checks.size() + 1, label])
		quit(1)
	return value
