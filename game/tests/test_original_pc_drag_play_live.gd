extends SceneTree
## Native Windows viewport input -> PC table -> real local command and replay.
const Front := preload("res://presentation/original_pc/front/front_shell.gd")
const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Table := preload("res://presentation/original_pc/table/table.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Seat := preload("res://presentation/original_pc/table/seat.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Replay := preload("res://rules/replay_codec.gd")
var _app: App
var _table: Table
var _session: Session
var _checks: Array[Dictionary] = []
var _sent: Array[Array] = []
var _capture := ""


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String, data := {}) -> bool:
	_checks.append({"ok": ok, "check": description, "data": data})
	if not ok: printerr("PC_DRAG FAIL ", description, " ", data)
	return ok


func _frames() -> void:
	for i in 4:
		await process_frame


func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _move(at: Vector2, down := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)


func _button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event, true)


func _tap(control: Control) -> void:
	var at := _center(control)
	_move(at)
	_button(at, true)
	_button(at, false)
	await _frames()


func _begin(from: Vector2, towards: Vector2) -> void:
	_move(from)
	_button(from, true)
	_move(towards, true)
	await _frames()


func _screenshot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty() and image.save_png(_capture.path_join(name + ".png")) == OK,
		"framebuffer " + name)
	return image


func _distance_mask(seat: int) -> Sprite2D:
	return _table._layout_seats[seat].find_child("SourceShaDistanceMask", true, false) as Sprite2D


func _distance_visible(seat: int) -> bool:
	var mask := _distance_mask(seat)
	return mask != null and mask.is_visible_in_tree()


func _fixture() -> Session.Kernel:
	var heroes := [802, 3, 5, 10, 1, 4, 6, 12]
	var cards: Array = [["spade", 7, "sha"], ["diamond", 6, "qinggang"]]
	for i in 82: cards.append(["club", 5, "chitu"])
	var setup := {"heroes": heroes.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"], "deck": cards}
	var state := Session.Kernel.new()
	if not state.start_military_hero_batch(278, Heroes.key(heroes[0]), Army.EIGHT, setup, Heroes.REVISION_B5_V1):
		return null
	for i in 32:
		var seat := state.waiting_seat()
		var d: Dictionary = state.view_for(seat).decision
		if seat == 0 and d.kind == "play":
			return state
		var choice: Dictionary = d.options[0]
		for op: Dictionary in d.options:
			if op.action == "pass":
				choice = op
				break
		if not state.submit(seat, d.request_id, d.revision, choice.id).ok:
			return null
	return null


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
		and _capture.is_absolute_path() and DirAccess.dir_exists_absolute(_capture), "isolated Windows render"):
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	var prefs := Prefs.live()
	_check(prefs.card_slide, "default slide on")
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 0)
	prefs.choose_audio_level("effects", 0)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_table = _app._table as Table
	_table.choice_requested.connect(func(id: int, rev: int, choice: String) -> void: _sent.append([id, rev, choice]))
	var state := _fixture()
	if not _check(state != null, "real military deck reaches local play"):
		_finish()
		return
	_session._begin_live(state, Army.EIGHT)
	await _frames()
	var enter_deadline := Time.get_ticks_msec() + 5000
	while _table._opening != null and Time.get_ticks_msec() < enter_deadline:
		await process_frame
	_check(_table._opening == null, "opening effect naturally clears before drag visual sample")
	var d: Dictionary = _session.current_view().decision
	var choices := _table._drag_target_choices(d, 0)
	var hand := _table.find_child("Hand_0", true, false) as Tile
	var gear := _table.find_child("Hand_1", true, false) as Tile
	if not _check(hand != null and gear != null and choices.has(1) and not choices.has(4), "local physical Slash and legal/illegal seats", choices):
		_finish()
		return
	var from := _center(hand)
	var legal := _center(_table._layout_seats[1].face_hit)
	var illegal := _center(_table._layout_seats[4].face_hit)
	var face: Control = _table._layout_seats[1].face_hit
	var legal_edge := face.get_global_transform_with_canvas() * Vector2(-10.0, face.size.y * 0.5)
	prefs.choose_hand_style("1011")
	await _frames()
	_check(hand._style_motion!=null and hand._style_motion._idle.duration==0
		and hand._style_motion._idle._pages.size()==2,"black-gold opens the original two-page resting clip")
	await _tap(hand)
	_check(hand.visually_selected() and hand._style_motion._idle.duration>4.29 and hand._style_motion.is_processing(),
		"native black-gold selection starts authored play2")
	await create_timer(0.35).timeout
	await _screenshot("00a-black-gold-live")
	await _tap(hand)
	_check(not hand.visually_selected() and hand._style_motion._idle.duration==0,
		"cancel restores the authored empty resting clip")
	prefs.choose_hand_style("1001")
	await _frames()
	_check(hand._style_motion!=null and hand._style_motion._idle.duration>0
		and hand._style_motion.is_processing(),"gold card idle is advancing")
	# The previous deliberate black-gold click leaves a real lift tween.
	# Baseline the geometry only once that deselection tween has landed.
	var drop_limit := Time.get_ticks_msec()+1000
	while hand._lift_tween!=null and hand._lift_tween.is_running() and Time.get_ticks_msec()<drop_limit:
		await process_frame
	var before := state.fingerprint()
	await _verify_visual_draft(hand, gear, legal, state)
	var before_click := await _screenshot("00c-before-click")
	from = _center(hand)
	var short := from + Vector2(6, 0)
	_move(from)
	_button(from, true)
	_move(short, true)
	_check(_table._card_drag != null and not _table._card_drag.visible, "below source threshold does not render")
	_button(short, false)
	await _frames()
	_check(_table._selected_id == 0 and _sent.is_empty() and state.fingerprint() == before, "ordinary near-still release selects but never submits")
	_check(hand._style_motion!=null and is_instance_valid(hand._style_motion._marked)
		and hand._style_motion._marked.visible,"real clicked gold card starts the selected track")
	await _screenshot("00e-gold-selected")
	var shaft_option: Dictionary = d.options.filter(func(op: Dictionary) -> bool: return op.id == choices[1])[0]
	var mask := _distance_mask(4)
	var tip := mask.get_node_or_null("SourceShaDistanceTip") as Label if mask != null else null
	_check(4 in shaft_option.get("pc_sha_distance_rejections", []) and not (1 in shaft_option.get("pc_sha_distance_rejections", []))
		and not (0 in shaft_option.get("pc_sha_distance_rejections", []))
		and state.view_for(4).decision.is_empty()
		and not state._choice.options.any(func(op: Dictionary) -> bool: return op.has("pc_sha_distance_rejections")),
		"reason belongs only to the viewing player's projected physical Slash options, not the replay fingerprint")
	_check(_distance_visible(4) and tip != null and tip.text.replace("\n", "") == "距离不够"
		and not _distance_visible(0) and not _distance_visible(1) and _table._layout_seats[1]._target_swords.visible,
		"click-armed Slash shows retail range veil/tip and leaves the legal swords and source unshaded")
	var click_frame := await _screenshot("00d-click-range")
	var changed_range := 0
	if before_click != null and click_frame != null:
		for y in range(int(illegal.y) - 36, int(illegal.y) + 36):
			for x in range(int(illegal.x) - 26, int(illegal.x) + 26):
				if before_click.get_pixel(x, y) != click_frame.get_pixel(x, y):
					changed_range += 1
	_check(changed_range > 500, "framebuffer changed on the actual distant portrait", {"pixels": changed_range})
	_table.set_exit_dialog_open(true)
	_check(not _distance_visible(4), "modal hides the ordinary aim veil")
	_table.set_exit_dialog_open(false)
	await _frames()
	_check(_distance_visible(4) and _sent.is_empty() and state.fingerprint() == before,
		"closing a modal restores the still-current click draft, without a command")
	await _tap(_table._layout_seats[1].face_hit)
	var confirm := _table.find_child("ConfirmAction", true, false) as BaseButton
	_check(confirm != null and confirm.is_visible_in_tree() and not confirm.disabled, "manual target retains usable Confirm")
	from = _center(hand)
	await _begin(from, illegal)
	_check(_table._card_drag.visible and _table._card_drag.hovered_seat == -1, "out-of-range seat is never authorized")
	_check(not _distance_visible(4) and _table._layout_seats[4]._drag_unavailable.visible,
		"drag uses its temporary veil without stacking the click veil")
	_button(illegal, false)
	await _frames()
	_check(not _table._card_drag.visible and _sent.is_empty() and state.fingerprint() == before
		and _table._selected_id == 0 and _table._target == 1, "invalid release preserves prior card/target draft and rules")
	await _tap(hand)
	_check(_table._selected_id == -1 and not _distance_visible(4), "ordinary second tap clears old draft and range veil")
	from = _center(hand)
	await _begin(from, legal)
	_table.set_exit_dialog_open(true)
	_check(not _table._card_drag.visible, "production modal guard removes the preview immediately")
	_button(legal, false)
	_table.set_exit_dialog_open(false)
	await _frames()
	_check(_sent.is_empty() and state.fingerprint() == before, "opening/closing a modal does not leak old mouse up")
	await _begin(from, legal)
	var equip: Dictionary = d.options.filter(func(o: Dictionary) -> bool: return o.action == "use" and o.card == 1)[0]
	var progress := _session.local_choice(d.request_id, d.revision, equip.id)
	await _frames()
	var after_equip := state.fingerprint()
	_button(legal, false)
	await _frames()
	_check(progress and after_equip != before and not _table._card_drag.visible and _sent.is_empty()
		and state.fingerprint() == after_equip, "real newer equip choice cancels stale preview and release")
	from = _center(hand)
	d = _session.current_view().decision
	choices = _table._drag_target_choices(d, 0)
	await _tap(hand)
	_check(choices.has(2) and not _distance_visible(2) and _distance_visible(4)
		and _table._layout_seats[2]._target_swords.visible and state.fingerprint() == after_equip,
		"the real newly-equipped Qinggang extends reach to seat 2; farther seats still show the reason",
		{"legal_seats": choices.keys(), "fingerprint": after_equip})
	await _tap(hand)
	from = _center(hand)
	prefs.choose_card_slide(false)
	await _begin(from, legal)
	_check(_table._card_drag.card == -1 and not _table._card_drag.visible, "slide-off blocks native drag")
	_button(legal, false)
	await _frames()
	_check(_sent.is_empty() and state.fingerprint() == after_equip, "slide-off drag span never submits")
	var conf := ConfigFile.new()
	_check(conf.load(prefs.path) == OK and conf.get_value("match", "card_slide", true) == false, "slide-off saved independently of response assist")
	prefs.choose_card_slide(true)
	from = _center(hand)
	_move(from)
	var quiet := await _screenshot("01-before-drag")
	await _begin(from, legal)
	var preview := _table._card_drag
	_check(preview.visible and preview.hovered_seat == 1 and preview._head != null and preview._head.duration > 0.0,
		"legal aim shows retail animated arrow head plus tail without submitting", {"duration": preview._head.duration if preview._head != null else -1.0})
	var hit_before := preview.target_rect(legal)
	prefs.choose_drag_line(false)
	var hit_after := preview.target_rect(legal)
	_check(preview.dragging and preview.hovered_seat==1 and not preview._head.visible
		and hit_before.is_equal_approx(hit_after) and _sent.is_empty(),
		"hiding drag line leaves its public target geometry and draft unchanged",
		{"dragging":preview.dragging,"target":preview.hovered_seat,"head":preview._head.visible,
		 "hit_before":str(hit_before),"hit_after":str(hit_after),"sent":_sent.size()})
	await _screenshot("02a-disabled-drag-line")
	prefs.choose_drag_line(true)
	await _frames()
	_check(preview._head.visible,"on restores only the active pointer art")
	var image := await _screenshot("02-drag-aim")
	var a := (_center(hand).lerp(legal, 0.4)).round()
	var changed := 0
	if quiet != null and image != null:
		for y in range(int(a.y) - 14, int(a.y) + 14):
			for x in range(int(a.x) - 14, int(a.x) + 14):
				if quiet.get_pixel(x, y) != image.get_pixel(x, y): changed += 1
	_check(changed > 20 and _sent.is_empty() and state.fingerprint() == after_equip, "actual shaft pixels change but the preview cannot alter rules", {"differing_pixels": changed})
	_move(legal_edge, true)
	_check(not _table._drag_hits(legal_edge, face) and preview.hovered_seat == 1,
		"source 40×40 arrow-tip collision reaches legal portrait even just beyond pointer hit")
	_button(legal_edge, false)
	await _frames()
	var final_view := _session.current_view()
	var cast: Array = final_view.events.filter(func(e: Dictionary) -> bool:
		return e.kind == "use" and e.actor == 0 and e.get("card") == "sha")
	_check(_sent == [[d.request_id, d.revision, choices[1]]] and cast.size() == 1 and state.fingerprint() != after_equip
		and not preview.visible and not final_view.hand.any(func(card: Dictionary) -> bool: return card.id == 0),
		"legal release sends one existing request-bound choice and accounts for the hand card",
		{"sent": _sent, "cast_events": cast.size()})
	var public_style := false
	for row in _table._played._entries:
		if row.id == 0:
			public_style = row.tile.match_hand_style and is_instance_valid(row.tile._style_motion)
	_check(public_style, "the real local Slash preserves its style on the public table flight")
	_button(legal, false)
	await _frames()
	_check(_sent.size() == 1 and state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		"no duplicate release, zone or replay corruption")
	await _screenshot("03-after-release")
	await _verify_manual_confirm()
	await _verify_settings_control()
	_finish()


func _verify_visual_draft(hand: Tile, gear: Tile, legal: Vector2, state: Session.Kernel) -> void:
	var safe := _table.get_global_transform_with_canvas() * (_table.size * Vector2(0.49, 0.50))
	var first := _table._layout_seats[1] as Seat
	var other := _table._layout_seats[4] as Seat
	var fingerprint := state.fingerprint()
	var resting := hand.position
	await _tap(gear)
	_check(_table._selected_id == 1 and gear.selected and gear.visually_selected(), "a prior real click draft exists")
	_move(_center(hand))
	_button(_center(hand), true)
	_move(_center(hand) + Vector2(6, 0), true)
	_check(not hand.visually_selected() and gear.visually_selected() and first._drag_target == Seat.DragTarget.NONE,
		"an armed pointer below 50 retains the pre-existing visuals")
	_move(safe, true)
	await create_timer(0.25).timeout
	_check(hand.visually_selected() and not hand.selected and gear.selected and not gear.visually_selected()
		and _table._selected_id == 1 and _table._target == -1,
		"drag pick overrides only how tiles are drawn; real equipment draft is unchanged")
	var lift := resting.y - hand.position.y
	_check(absf(lift - Tile.LIFT * _table._row.unit) < 0.4 and is_equal_approx(hand.position.x, resting.x)
		and hand.get_parent() == _table._row,
		"the original hand tile rises 12 design units and stays in its hand row", {"pixels_on_table": lift})
	var arrow := _table._card_drag
	var world_anchor := arrow.get_global_transform_with_canvas() * arrow.anchor
	_check(world_anchor.distance_to(hand.drag_face_center()) < 0.5,
		"shaft updates from the lifted real card center during the slot tween")
	_check(first._drag_target == Seat.DragTarget.ELIGIBLE and first._target_swords.visible
		and other._drag_target == Seat.DragTarget.UNAVAILABLE and other._drag_unavailable.visible,
		"unhit legal seat shows native swords; out-of-range living seat shows original gray mask")
	await _screenshot("00a-drag-eligible")
	_move(legal, true)
	await _frames()
	_check(first._drag_target == Seat.DragTarget.HIT and first._picked_flame.visible and not first._target_swords.visible
		and not first._use_red.visible and not first._use_violet.visible,
		"arrow enters a seat: existing selected glow replaces swords, not a committed use mask")
	_check(hand.position.distance_to(resting - Vector2(0, Tile.LIFT * _table._row.unit)) < 0.5,
		"moving the arrow to a remote seat does not move the selected card into the table")
	await _screenshot("00b-drag-hit")
	_move(safe, true)
	await _frames()
	_check(first._drag_target == Seat.DragTarget.ELIGIBLE and first._target_swords.visible and not first._picked_flame.visible,
		"leaving the seat restores eligibility and clears its selected animation")
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	root.push_input(cancel, true)
	_button(legal, false)
	await _frames()
	_check(not arrow.visible and first._drag_target == Seat.DragTarget.NONE and _table._selected_id == 1
		and _sent.is_empty() and state.fingerprint() == fingerprint,
		"Escape cancels the preview while absorbing the old mouse release")
	await _begin(_center(hand), safe)
	# A built-in modal can take focus during capture. The old release must be
	# consumed and may neither touch the popup nor commit the prior selection.
	_table._help.show()
	_check(not arrow.visible and first._drag_target == Seat.DragTarget.NONE and not other._drag_unavailable.visible,
		"the help overlay synchronously cancels all temporary drag cues")
	_button(legal, false)
	_table._help.hide()
	await create_timer(0.25).timeout
	_check(not hand.visually_selected() and gear.visually_selected() and hand.position.distance_to(resting) < 0.5
		and _table._selected_id == 1 and _sent.is_empty() and state.fingerprint() == fingerprint,
		"old mouse release cannot leak through a modal; prior hand draft and positions are restored")
	await _tap(gear)


func _verify_manual_confirm() -> void:
	var manual := _fixture()
	if not _check(manual != null, "independent manual-confirm request"):
		return
	_session._begin_live(manual, Army.EIGHT)
	_sent.clear()
	await _frames()
	var d: Dictionary = _session.current_view().decision
	var choices := _table._drag_target_choices(d, 0)
	var hand := _table.find_child("Hand_0", true, false) as Button
	_check(hand != null and choices.has(1), "manual retry has same ordinary Slash option")
	if hand == null or not choices.has(1):
		return
	await _tap(hand)
	await _tap(_table._layout_seats[1].face_hit)
	var confirm := _table.find_child("ConfirmAction", true, false) as BaseButton
	if not _check(confirm != null and confirm.is_visible_in_tree() and not confirm.disabled and _sent.is_empty(),
		"click path waits for explicit confirmation"):
		return
	await _tap(confirm)
	_check(_sent == [[d.request_id, d.revision, choices[1]]] and manual.audit_zones().is_empty()
		and not _distance_visible(4),
		"normal hand/portrait/Confirm commits the identical legal option through GUI and clears the range veil")


func _verify_settings_control() -> void:
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var front := Front.new()
	front.accounts.base = _capture.path_join("isolated-accounts")
	root.add_child(front)
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var deadline := Time.get_ticks_msec() + 5000
	while front.state != "welcome" and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _check(front.state == "welcome" and front.accounts.login("drag-test", "unused local test input"),
		"settings use an isolated demo account"):
		return
	var prefs := Prefs.live()
	prefs.bind_demo_account(front.accounts)
	front._battle_settings()
	await _frames()
	var toggle := front._overlay.find_child("CardSlide",true,false) as BaseButton
	if not _check(toggle != null and toggle.is_visible_in_tree() and prefs.card_slide,
		"native match settings displays independent default-on drag toggle"):
		return
	await _tap(toggle)
	_check(not prefs.card_slide and prefs.response_preselection
		and String(front.accounts.current.prefs).contains("card_slide=false"),
		"clicking native drag toggle persists account opt-out without changing response setting")
	await _screenshot("04-settings-toggle-off")
	toggle = front._overlay.find_child("CardSlide",true,false) as BaseButton
	await _tap(toggle)
	_check(prefs.card_slide and String(front.accounts.current.prefs).contains("card_slide=true"),
		"a second click persists the enabled state")
	prefs.bind_demo_account()
	root.remove_child(front)
	front.queue_free()
	await _frames()


func _finish() -> void:
	var errors := _checks.filter(func(item: Dictionary) -> bool: return not item.ok).size()
	var file := FileAccess.open(_capture.path_join("receipt.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"display": DisplayServer.get_name(), "checks": _checks, "errors": errors}, "  "))
		file.close()
	else:
		errors += 1
	if is_instance_valid(_session): _session.stop()
	print("PC_DRAG_WIN checks=%d failures=%d" % [_checks.size(), errors])
	quit(0 if errors == 0 else 1)
