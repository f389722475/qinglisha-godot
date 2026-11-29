extends "res://tests/test_native_pc_country_routes_live.gd"
## Exercises the real country route, viewer-only notes, public reveal, and replay.
const TrialReplay := preload("res://rules/replay_codec.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args and "--seed=23" in args
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(), "fresh isolated real window"): return
	create_timer(55).timeout.connect(func() -> void: ck(false, "country exclusion fixture deadline"))
	root.size = Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") 			or not await signin("country-notebook-030",PASS_A): return
	Prefs.live().choose_motion("off")
	if not await tap("Classic") or not await tap("Entry_14") or not await tap("Section_country_local") or not await tap("StartGame"): return
	var host := app._board as Control
	var picker := host._screen as Control
	if not await _choose_country(picker,"gz_32030") or not await _choose_country(picker,"gz_32033") or not await tap("CountryStart"): return
	await frames(6)
	var session: Node = host._session
	session._timer.stop()
	session.changed.connect(func(_new: Dictionary) -> void: session._timer.stop.call_deferred())
	session.country_replay_root = out
	var board: Control = host._table
	var kernel: RefCounted = session._kernel
	if not ck(host._rule_mode==Country.ID and session.current_view().players.size()==6 and _neutral_seats(board), "actual national table; dark peers redacted"): return
	var faces: Node2D = board._layout_seats[1].country_faces
	var notes: Control = faces.faction_marks
	var own: Control = board._layout_seats[0].country_faces.faction_marks
	var third: Control = board._layout_seats[2].country_faces.faction_marks
	var before: String = kernel.fingerprint()
	var prior_record: String = JSON.stringify(kernel.replay_record())
	if not ck(not own._opener.visible and notes._opener.visible and not notes._panel.visible
			and board._layout_seats[1]._badge.position==Vector2(-1,-10)
			and notes._opener.position==Vector2(0,-10) and notes._opener.size==Vector2(43,47),
			"only dark peers have an independent hotspot on the original left badge"): return
	await _hit_note(notes._opener)
	if not ck(notes._panel.visible and notes._panel.position==Vector2(4,4) and notes._panel.size==Vector2(167,225)
			and not third._panel.visible,"stock panel resides only over the chosen avatar"): return
	await _draw("01-country-faction-choices.png")
	if not await _choose_note(notes,"wei") or not await _choose_note(notes,"wu"): return
	if not ck(notes._bits==5 and notes._crosses[0].visible and notes._crosses[2].visible
			and not notes._crosses[1].visible and notes._strips[0].visible and notes._strips[2].visible
			and notes._icons[0].material.get_shader_parameter("defeated") and not notes._icons[1].material.get_shader_parameter("defeated")
			and notes._panel.visible and third._bits==0, "two excludes stay independently gray/red-crossed and overlay only one unknown badge"): return
	await _draw("02-two-private-notes.png")
	if not await _choose_note(notes,"wei") or not ck(notes._bits==4 and not notes._strips[0].visible and not notes._crosses[0].visible,
			"clicking a marked country again removes only that note"): return
	var outside := Vector2(680,450)
	await click_here(outside)
	if not ck(not notes._panel.visible and notes._strips[2].visible and notes._bits==4, "outside click closes panel, not its annotation"): return
	root.size = Vector2i(1024,768)
	await frames(6)
	await _hit_note(notes._opener)
	if not ck(notes._panel.visible and notes._crosses[2].visible and notes._panel.get_global_rect().size.x > 1,
			"selection is retained when reopening the resized 4:3 panel"): return
	await _draw("03-reopen-4x3.png")
	# The record, both viewer projections and battle state are byte-identical.
	if not ck(before==kernel.fingerprint() and prior_record==JSON.stringify(kernel.replay_record())
			and session.current_view().players[1].role.is_empty()
			and session.current_view().players[1].gz_main.is_empty() and session.current_view().players[1].gz_vice.is_empty()
			and not _has_notebook_key(kernel.view_for(0)) and not _has_notebook_key(kernel.view_for(1)),
			"no annotation crossed the command, public view, or other-viewer boundary"): return
	var vp := SubViewport.new()
	vp.size = Vector2i(1334,750)
	root.add_child(vp)
	var observer := (load('res://presentation/original_pc/table/arena.tscn') as PackedScene).instantiate() as Control
	observer.assemble(6)
	vp.add_child(observer)
	observer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var other: Dictionary = kernel.view_for(1)
	other.merge({"replay":false,"playing":false,"fast":true},true)
	observer.apply_view(other)
	await frames(4)
	if not ck(notes._bits==4 and observer._layout_seats[1].country_faces.faction_marks._bits==0
			and observer._layout_seats[1].country_faces.faction_marks._strips.all(func(node: TextureRect) -> bool: return not node.visible),
			"independent table using the other view renders none of the first table's handwritten notes"): return
	vp.queue_free()
	if not _advance(kernel, 1, 240): return
	session._publish()
	await frames(4)
	var seat: Dictionary = session.current_view().players[1]
	if not ck(not seat.role.is_empty() and seat.gz_revealed>0 and not notes._panel.visible and not notes._opener.visible
			and notes._bits==0 and notes._strips.all(func(node: TextureRect) -> bool: return not node.visible)
			and board._layout_seats[1]._badge.texture.resource_path.get_file().begins_with("cntryGz_"),
			"first legal public reveal clears notes and shows authoritative camp art"): return
	await _draw("04-true-camp-clears-annotation.png")
	var second_peer := -1
	for i in range(2,6):
		if board._layout_seats[i].country_faces.faction_marks._opener.visible:
			second_peer = i
			break
	if not ck(second_peer>=2,"another dark seat remains markable"): return
	var late: Control = board._layout_seats[second_peer].country_faces.faction_marks
	await _hit_note(late._opener)
	if not await _choose_note(late,"qun") or not ck(late._bits==8,"another note is present before the match ends"): return
	if not _advance(kernel,-1,900): return
	session._publish()
	var record: Dictionary = kernel.replay_record()
	if not ck(TrialReplay.validate_replay(record,false).ok and not _has_notebook_key(record) and not record.commands.is_empty()
			and late._bits==0 and not late._panel.visible and not late._opener.visible,"completed match drops all notebook state outside replay encoding"): return
	if not ck(host.open_archived_replay(record,Country.QUN).is_empty(),"normal validated replay reopens at the real initial room"): return
	await frames(5)
	board = host._table
	var replay: Dictionary = session.current_view()
	if not ck(replay.replay and replay.replay_index==0 and board._layout_seats[1]._badge.texture.resource_path.ends_with("player_gz_cntry.png")
			and board._layout_seats[1].country_faces.faction_marks._bits==0
			and not board._layout_seats[1].country_faces.faction_marks._opener.visible,
			"paused replay revives the genuine hidden camp without showing or accepting notes"): return
	await _draw("05-replay-dark-without-private-notes.png")
	_write()
	print("PC_COUNTRY_FACTION_MARKS_PASS checks=",proofs.filter(func(row: Dictionary) -> bool: return row.has("check")).size()," commands=",record.commands.size())
	app.queue_free()
	await frames(20)
	quit()


func _hit_note(control: Control) -> void:
	await click_here(control.get_global_transform_with_canvas() * (control.size / 2))


func _choose_note(notes: Control, camp: String) -> bool:
	var control := notes._panel.get_node_or_null("Exclude_"+camp) as Control
	if not ck(control != null and control.is_visible_in_tree(), "reachable "+camp+" choice"): return false
	await _hit_note(control)
	return true


func _has_notebook_key(data: Variant) -> bool:
	if data is Dictionary:
		for key in data:
			if str(key) in ["country_faction_marks","country_notebook","faction_exclusions","figure_marks"] 					or _has_notebook_key(data[key]): return true
	if data is Array:
		return data.any(_has_notebook_key)
	return false


func _advance(kernel: RefCounted, reveal_peer: int, max_steps: int) -> bool:
	# Drive only accepted match commands. No writing player masks or hero/pile state.
	for step in max_steps:
		if reveal_peer >= 0 and not kernel.view_for(0).players[reveal_peer].role.is_empty(): return true
		if not kernel.view_for(0).winner.is_empty(): return reveal_peer<0 or ck(false,"match ended before expected reveal")
		var actor: int = kernel.waiting_seat()
		if not ck(actor>=0, "kernel has a legal waiting seat"): return false
		var projection: Dictionary = kernel.view_for(actor)
		var d: Dictionary = projection.decision
		var choice: Dictionary = KernelAI.pick(projection)
		if actor==reveal_peer and d.kind=="gz_reveal":
			for op: Dictionary in d.options:
				if op.action=="gz_main":
					choice=op
					break
		if not ck(not choice.is_empty() and kernel.submit(actor,int(d.request_id),int(d.revision),choice.id).ok,
				"kernel accepts offered command for seat %d" % actor): return false
	return ck(false,"deterministic legal progression hit its bound")
