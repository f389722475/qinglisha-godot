extends SceneTree
## Native Windows Army8 record surface, driven by actual viewport pointer input.
const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Table := preload("res://presentation/original_pc/table/table.gd")
const History := preload("res://presentation/original_pc/hud/board_history.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Inks := preload("res://presentation/original_pc/hud/board_hud_art.gd")
var _app: App
var _table: Table
var _session: Session
var _history: History
var _state: Session.Kernel
var _checks: Array[Dictionary] = []
var _sends := 0
var _finished := false
var _output := ""


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String, ev: Dictionary = {}) -> bool:
	_checks.append({"check":label,"ok":ok,"evidence":ev})
	print("PC_HISTORY ", "PASS " if ok else "FAIL ", label, " ", ev)
	return ok


func _frames() -> void:
	for i in 5:
		await process_frame


func _rect(node: Control) -> Rect2:
	return node.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,node.size)


func _point(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position=at
	move.global_position=at
	root.push_input(move,true)
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.position=at
		e.global_position=at
		e.button_index=MOUSE_BUTTON_LEFT
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed=down
		root.push_input(e,true)


func _click(name: String) -> bool:
	var control := _app.find_child(name,true,false) as BaseButton
	if not _check(control != null and control.is_visible_in_tree() and not control.disabled, "visible button " + name):
		return false
	_point(_rect(control).get_center())
	await _frames()
	return true


func _capture(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png(_output.path_join(name+".png"))==OK,"frame "+name)
	return image


func _fixture() -> Session.Kernel:
	var heroes := [802,3,5,10,1,4,6,12]
	var materials: Array = [["spade",7,"sha"],["diamond",6,"qinggang"]]
	for i in 82: materials.append(["club",5,"chitu"])
	var setup: Dictionary = {"heroes":heroes.map(func(n: int) -> String: return Heroes.key(n)),
		"roles":["zhu","zhong","fan","nei","fan","fan","zhong","fan"],"deck":materials}
	var game := Session.Kernel.new()
	if not game.start_military_hero_batch(278,Heroes.key(heroes[0]),Army.EIGHT,setup,Heroes.REVISION_B5_V1):
		return null
	for i in 32:
		var actor := game.waiting_seat()
		var d: Dictionary = game.view_for(actor).decision
		if actor == 0 and d.kind == "play":
			return game
		if not game.submit(actor,d.request_id,d.revision,d.options.back().id).ok:
			return null
	return null


func _geometry() -> bool:
	var canvas := _rect(_table)
	var paper := _rect(_history._paper)
	var native_scale := minf(canvas.size.x/1334.0,canvas.size.y/750.0)
	var expected := canvas.get_center() + Vector2(88,6)*native_scale
	return (_history.native_layout and paper.get_center().is_equal_approx(expected)
		and paper.size.is_equal_approx(Vector2(675,747)*native_scale)
		and _rect(_history.history).size.is_equal_approx(Vector2(597,667)*native_scale))


func _exercise() -> void:
	var seed := _fixture()
	if not _check(seed != null,"real Army8 deck reaches local play"):
		return
	_state=seed
	_session._begin_live(seed,Army.EIGHT)
	await _frames()
	if not await _click("Hand_0"):return
	var fingerprint := _state.fingerprint()
	var unshaded := await _capture("01-live-before-record")
	if not await _click("MatchHistory"):return
	if not _check(_history.visible and _history.seat == -1 and _geometry()
			and _history.history.get_theme_font_size(&"normal_font_size") == 24,
			"native paper and 597×667 text follow retail proportions at 16:9",
			{"paper":str(_rect(_history._paper)),"list":str(_rect(_history.history))}):
		return
	var all := _history.history.get_parsed_text()
	_check(not all.is_empty() and "赤兔" not in all and "青釭剑" not in all
		and not _state.view_for(1).hand.is_empty(), "draw and phase rows only use visible log fields despite hidden cards")
	var shaded := await _capture("02-native-paper-and-shade")
	var point := Vector2i(158,400)
	var old := unshaded.get_pixelv(point)
	var dim := shaded.get_pixelv(point)
	var attenuation := 1.0 - 120.0/255.0
	_check(old.r > 0.15 and absf(dim.r - old.r*attenuation) < 0.016
		and absf(dim.g - old.g*attenuation) < 0.016 and absf(dim.b - old.b*attenuation) < 0.016,
		"framebuffer confirms 120/255 black outside paper",{"before":str(old),"after":str(dim)})
	if not await _click("RecordSeat_1"):return
	var filtered := _history.history.get_parsed_text()
	_check(_history.visible and _history.seat == 1 and not filtered.is_empty() and filtered.length() < all.length(),
		"portrait restricts public log to that seat")
	if not await _click("RecordSeat_1"):return
	_check(_history.visible and _history.seat == -1 and _history.history.get_parsed_text() == all,
		"second click on the same portrait restores all without closing")
	if not await _click("RecordSeat_2"):return
	_check(_history.seat == 2 and not (_history.find_child("RecordSeat_1",true,false) as Button).button_pressed,
		"only the other portrait appears selected")
	if not await _click("RecordAll"):return
	_check(_history.seat == -1 and _history.visible and _sends == 0 and _state.fingerprint() == fingerprint,
		"explicit local all and every history button are non-game commands")
	root.size = Vector2i(1600,720)
	await _frames()
	_check(_geometry() and _history.visible,"wide window repositions both source rectangles from table center")
	await _capture("03-native-paper-wide")
	# A genuine accepted command from a fixture driver models a publication
	# while the popup is open; pointer clicks are still blocked by the modal.
	var req: Dictionary = _session.current_view().decision
	var attack: Dictionary = {}
	var visible_sha := int(_session.current_view().hand[0].id)
	for op: Dictionary in req.options:
		if op.get("action") == "use" and op.get("card") == visible_sha:
			attack = op
			break
	if not _check(not attack.is_empty(),"active fixture exposes a valid use of the initial attack"):
		return
	var accepted := _session.local_choice(req.request_id,req.revision,attack.id)
	await _frames()
	var updated := _history.history.get_parsed_text()
	_check(accepted and _history.visible and updated != all and "【杀】" in updated
		and "赤兔" not in updated and "青釭剑" not in updated,
		"real session publication adds the now-public attack but not held faces",
		{"accepted":accepted,"before_rows":all.count("\n"),"after_rows":updated.count("\n")})
	root.size = Vector2i(800,450)
	await _frames()
	_check(not _history.native_layout and _history.visible and (_history.find_child("RecordAll",true,false) as Control).get_parent() == _history._tabs,
		"small screen preserves compact fallback and both filter paths")
	if not await _click("RecordSeat_2"):return
	if not await _click("RecordSeat_2"):return
	_check(_history.seat == -1 and _history.visible,"compact still cancels same-seat filter")
	await _capture("04-compact-readable")
	_point(Vector2(12,120))
	await _frames()
	var opener := _app.find_child("MatchHistory",true,false) as BaseButton
	_check(not _history.visible and not _table._pc_history_blocker.visible and opener.has_focus() and _sends == 0,
		"outside release closes, restores focus, and cannot click through")
	if not await _click("MatchHistory"):return
	if not await _click("ClosePCRecord"):return
	_check(not _history.visible and opener.has_focus(),"retained explicit close still uses the existing dismissal path")
	_finished = true


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): _output=arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name() != "Windows" or "--isolated-prefs" not in args or not _output.is_absolute_path():
		quit(2)
		return
	root.size=Vector2i(1334,750)
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("effects",0)
	_app=Scene.instantiate() as App
	root.add_child(_app)
	_app._rule_mode=Army.EIGHT
	_app._new_table()
	_table=_app._table as Table
	_session=_app._session
	_history=_table._board_history
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_table.choice_requested.connect(func(_r: int,_v: int,_id: String) -> void: _sends+=1)
	await _exercise()
	_app.queue_free()
	await _frames()
	var file := FileAccess.open(_output.path_join("receipt.json"),FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"completed":_finished,"checks":_checks,"engine":Engine.get_version_info()},"\t"))
		file.close()
	quit(0 if _finished and _checks.all(func(t: Dictionary) -> bool: return t.ok) else 1)
