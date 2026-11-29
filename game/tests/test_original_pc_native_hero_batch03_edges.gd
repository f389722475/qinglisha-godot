extends "res://tests/test_original_pc_native_hero_batch03_attendants.gd"
## Rare/optional effects forced through legal deck composition and normal choices.


func _run() -> void:
	_ai_cancel()
	_duwu()
	_biluan()
	_limu()
	_wings()
	_pin()
	_letters()
	_shade()
	_inactive_partners()
	print("PHASE03_EDGES ", "PASS" if _failures == 0 else "FAIL", " checks=", _checks, " verified=", _proof)
	quit(int(_failures > 0))


func _ai_cancel() -> void:
	var s := _fixture([118,3,9,10,214])
	if not _until(s,"play",0): return
	var root := _opt_at(s,"pc_native_sp_grant_play",-1,-1,"sp_duwu")
	if not _send(s,root) or not _go(s,"pass"):return
	var offer := _d(s)
	_ok(root.id in offer.get("recently_canceled_openers",[]) and AI.pick(s.view_for(0)).id != root.id,"a bot will not immediately re-open its canceled root")
	_ok(s.view_for(1).decision.is_empty() and not s.view_for(1).has("recently_canceled_openers"),"no cross-seat canceled-option leak")
	if not _send(s,root) or not _go(s,"pass"):return
	if not _go(s,"use",0,0,"","chitu") or not _until(s,"play",0):return
	_ok(not _d(s).has("recently_canceled_openers"),"real play clears advice; canceled action always remained legal to a human")
	_verify(s,"optional_ai_does_not_change_human_rules")


func _duwu() -> void:
	var s := _fixture([118,3,9,10,214],{1:[["heart",8,"tao"]]},[],[3,1,4,4,6])
	if not _until(s,"play",0) or not _go(s,"pc_native_sp_grant_play",-1,-1,"sp_duwu"):return
	if not _go(s,"sp_grant_peer",-1,1) or not _go(s,"sp_grant_du_pick",0) or not _go(s,"sp_grant_du_hit"):return
	if not _until(s,"rescue",1) or not _go(s,"respond",4,-1,"","tao") or not _until(s,"play",0):return
	_ok(s._players[0].hp==2 and s._players[1].hp==1 and 0 in s._discard and 4 in s._discard,"黩武 pays target HP, dying was reached even though victim rescued")
	_ok(_opt_at(s,"pc_native_sp_grant_play",-1,-1,"sp_duwu").is_empty(),"黩武 locked for this turn")
	_verify(s,"duwu")


func _biluan() -> void:
	var s := _fixture([345,3,9,10,214])
	if not _until(s,"pc_native_sp_stock_choice",0) or not _go(s,"sp_p_bi") or not _until(s,"play",0):return
	_ok(s._players[0].hand.size()==4 and s._distance(1,0)==4 and s._distance(0,1)==1,"避乱 replaces actual draws and adds three distinct live factions to inbound distance only")
	_verify(s,"biluan")


func _limu() -> void:
	var s := _fixture([406,3,9,10,214],{0:[["diamond",5,"chitu"],["spade",2,"sha"],["heart",3,"sha"]]},[],[2,4,4,4,6])
	if not _until(s,"play",0) or not _go(s,"use",0,0,"sp_limu","lebu") or not _until(s,"play",0):return
	_ok(s._players[0].judgment.size()==1 and s._players[0].hp==3,"立牧 puts an actual diamond in the judgment zone and recovers one")
	if not _go(s,"use",1,1,"","sha") or not _until(s,"play",0) or not _go(s,"use",2,1,"","sha") or not _until(s,"play",0):return
	_ok(s._players[1].hp==2,"立牧 permits a second Sha against an in-range target")
	_verify(s,"limu")


func _wings() -> void:
	var s := _fixture([117,3,9,10,214])
	if not _until(s,"play",0):return
	_ok(not s._has_skill(0,"liuli") and not s._has_skill(0,"tianxiang"),"落雁 inactive without a 舞 card")
	if not _go(s,"end") or not _until(s,"pc_native_sp_ward_choice",0) or not _go(s,"sp_ward_open",0):return
	_ok(s._has_skill(0,"liuli") and s._has_skill(0,"tianxiang") and 0 not in s._players[0].hand,"落雁 gains both actual abilities after banking one physical card")
	_verify(s,"xingwu_luoyan")


func _pin() -> void:
	var s := _fixture([368,3,9,10,214],{0:[["heart",5,"sha"]]})
	if not _until(s,"pc_native_sp_ward_choice",0) or not _go(s,"sp_ward_open",0) or not _go(s,"sp_ward_target",-1,1) or not _go(s,"sp_ward_pin",-1,1):return
	if not _go(s,"sp_ward_done") or not _until(s,"play",0):return
	_ok(s._players[1].hand.size()==3 and 0 in s._discard,"闪袭 spends red basic and sets aside one real opposing card")
	if not _go(s,"end") or not _until(s,"play",1):return
	_ok(s._players[1].hand.size()==6,"闪袭 returns the same card by the turn tail before next draw")
	_verify(s,"shanxi")


func _letters() -> void:
	var s := _fixture([486,3,9,10,214])
	if not _until(s,"play",0) or not _go(s,"pc_native_sp_posts_play",-1,-1,"sp_qianxin_letter") or not _go(s,"sp_posts_card",0):return
	if not _go(s,"sp_posts_mail_target",-1,1) or not _go(s,"sp_posts_send") or not _until(s,"play",0):return
	_ok(0 in s._players[1].hand and 0 not in s._players[0].hand,"遣信 transfers exact selected card to target")
	if not _go(s,"end") or not _until(s,"pc_native_sp_posts_choice",1):return
	if not _go(s,"sp_posts_cap") or not _until(s,"play",1):return
	_ok(s._native_hand_limit(1,4)==2,"recipient holding the letter can take -2 cap for own turn")
	_verify(s,"qianxin")


func _shade() -> void:
	var s := _fixture([366,3,9,10,214],{0:[["club",5,"chitu"],["heart",6,"tao"]]})
	if not _until(s,"play",0):return
	_ok(s._native_hand_limit(0,s._players[0].hp)==s._players[0].hp+s._players[0].hand.size()-1,"黠慧: only black hand cards are exempt")
	if not _go(s,"pc_native_sp_links_play",-1,-1,"sp_lianzhu"):return
	if not _go(s,"sp_link_card",0) or not _go(s,"sp_link_peer",-1,1):return
	if not _go(s,"sp_link_lian_draw"):return
	if not _until(s,"play",0):return
	_ok(0 in s._players[1].hand and not s._native_material_allowed(1,0) and not s._native_sp_discard_allowed(1,0),"received black card cannot be used or discarded before HP loss")
	_verify(s,"xiahui_lianzhu")


func _inactive_partners() -> void:
	var groups := [[822,823,824,3,214], [873,874,875,3,214]]
	for ids: Array in groups:
		var s := _fixture(ids)
		for frame in 75:
			if s.finished():break
			var d := _d(s)
			for op: Dictionary in d.options:
				if "gongli" in String(op.skill) or "heyu" in String(op.skill):
					_ok(false,"mode-inactive partner skill should never be an action")
					return
			if int(s._turn)>=5:break
			if not _quiet(s):return
		_ok(int(s._turn)>=5,"all three actual partners on the military table do not activate mode-only partner windows")
		_verify(s,"no_mode_bond_%s"%ids[0])
