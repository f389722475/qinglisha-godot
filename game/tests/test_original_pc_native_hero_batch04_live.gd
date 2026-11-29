extends "res://tests/test_original_pc_native_hero_batch02_minigames_live.gd"
## Native table, real window/pointer, real match decisions; no timer/score injection.
## Revision is explicit: the normal launch menu and user settings remain undisturbed.


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and _out.is_absolute_path()
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "fresh landscape render"):
		return
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music", 0)
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_app._battle_audio.set_enabled(false)
	_session.military_identity_replay_root = _out
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	if not await _gold_room() or not await _seal_room() or not await _shared_deck_cards():
		return
	if not _ok(_errors.is_empty() and DirAccess.get_files_at(_out).size() == _frames.size(), "no existing saves or prefs touched"):
		return
	var file := FileAccess.open(_out.path_join("capture.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":_checks,"frames":_frames,"landscape":_capture_sizes,"renderer":RenderingServer.get_current_rendering_method(),"version":Engine.get_version_info().string}, "  "))
	file.close()
	_session.stop()
	print("PHASE04_LIVE_PASS checks=", _checks, " shots=", _frames.size(), " ", _capture_sizes)
	quit()


func _fresh_room(id: int, mode: String, dimensions: Vector2i) -> bool:
	_session.stop()
	root.size = dimensions
	var ids := [id, 9, 45, 429, 3] if mode == Army.FIVE else [id, 9, 10, 45, 3, 5, 7, 223]
	var roles := ["zhu", "zhong", "fan", "nei", "fan"] if mode == Army.FIVE else ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"]
	var cards: Array = []
	for i in range(72):
		cards.append(["club", i % 13 + 1, "chitu"])
	var sim := Session.Kernel.new()
	var hero := Heroes.key(id)
	var setup := {"roles": roles, "heroes": ids.map(func(slot: int) -> String: return Heroes.key(slot)), "deck": cards}
	if not _ok(sim.start_military_hero_batch(27, hero, mode, setup, Heroes.REVISION_B4_V1), "opens authorized local stage fixture"):
		return false
	_app._rule_mode = mode
	_app._new_table()
	_session._begin_live(sim, mode)
	await _settle()
	return _ok(_app._table is Table and _view().players[0].hero == hero and _view().players.size() == roles.size(),
		"actual native table shows the fixture's mode, hero and player count")


func _gold_room() -> bool:
	if not await _fresh_room(616,Army.FIVE,WIDE):return false
	if not _ok(_view().decision.kind=="pc_native_sp4_gold_ask" and _view().decision.options.size()==6, "five seats: six PC gold choices are visible to the active seat"):return false
	if not await _capture("01-five-gold.png") or not await _pick_action("sp4_gold_token"):return false
	var op:Dictionary=_view().decision.options[0]
	if not await _pick_action("sp4_gold_gain"):return false
	var public_state:Dictionary=_view().players[op.target]
	if not _ok(public_state.has("gold_token") and _view().players[0].gold_stock.size()==5,"pointer click transferred an actual gold token"):return false
	return await _capture("02-five-gold-granted.png")

func _seal_room() -> bool:
	if not await _fresh_room(30014,Army.EIGHT,WIDER):return false
	if not _ok(_view().decision.kind=="pc_native_sp4_seals_ask","eight seats: local first-round Jianjie grant"):return false
	var d:Dictionary=_view().decision
	var a:int=d.options[0].target
	if not await _pick_action("seal_give"):return false
	d=_view().decision
	if not _ok(not d.options.any(func(o:Dictionary)->bool:return int(o.target)==a),"the UI cannot give both opening seals to one target"):return false
	var b:int=d.options[0].target
	if not await _pick_action("seal_give"):return false
	if not _ok("sp4_seal_huoji" in _view().players[a].gained_skills and "sp4_seal_lianhuan" in _view().players[b].gained_skills,"native table shows projected distinct grants, no editing of battle state"):return false
	return await _capture("03-eight-seals-granted.png")

func _shared_deck_cards()->bool:
	_session.stop()
	root.size=WIDE
	var ids:=[30014,3,384,10,214]
	var cards:Array=[]
	for i in 72:
		cards.append(["club",i%13+1,"chitu"])
	cards[4]=["club",6,"tiesuo"]
	cards[5]=["heart",4,"sha","fire"]
	var hero:=Heroes.key(30014)
	var sim:=Session.Kernel.new()
	if not _ok(sim.start_military_hero_batch(27,hero,Army.FIVE,{"roles":["zhu","zhong","fan","nei","fan"],"heroes":ids.map(func(id:int)->String:return Heroes.key(id)),"deck":cards},Heroes.REVISION_B4_V1),"start a real Chenghao fixture"):return false
	_app._rule_mode=Army.FIVE;_app._new_table();_session._begin_live(sim,Army.FIVE)
	await _settle()
	if not await _pick_action("seal_give") or not await _pick_action("seal_give"):return false
	for i in 25:
		var a:=sim.waiting_seat()
		if a<0:return _ok(false,"no decision before Chenghao")
		var d:Dictionary=sim.view_for(a).decision
		if d.get("kind")=="pc_native_sp4_seals_ask" and d.get("stage")=="look":break
		var targets:Array=[]
		if d.kind=="play" and a==1:
			var id:int=4 if 4 in sim._players[1].hand else 5
			targets=d.options.filter(func(o:Dictionary)->bool:return o.action=="use" and o.card==id and o.target==2)
		else:
			for key:String in ["pass","discard","end"]:
				targets=d.options.filter(func(o:Dictionary)->bool:return o.action==key)
				if not targets.is_empty():break
		if not _ok(not targets.is_empty() and sim.submit(a,d.request_id,d.revision,targets[0].id).ok and sim.audit_zones().is_empty(),"legal setup transition for public equipment and private distribution"):return false
	_session._publish()
	await _settle()
	if not await _pick_action("seal_look"):return false
	var op:Dictionary=_view().decision.options[0]
	if not _ok(op.action=="seal_select" and not op.card in sim._players[0].hand and sim.view_for(2).decision.is_empty(),"the selected deck card is not a local hand tile and is hidden from other seats"):return false
	var widget:=_button("Action_seal_select_%d"%String(op.id).hash())
	if not _ok(widget!=null and String(widget.text).contains(C.SUITS[op.shown.suit]) and not String(widget.text).contains(op.shown.suit),"rendered private choice uses the native suit glyph, never the internal suit key"):return false
	if not await _capture("04-private-deck-material.png") or not await _pick_action("seal_select") or not await _pick_action("seal_commit"):return false
	var receiver:int=_view().decision.options[0].target
	if not await _pick_action("seal_peer"):return false
	return _ok(op.card in sim._players[receiver].hand and sim.audit_zones().is_empty(),"clicked non-hand deck material was delivered as that same physical card")
