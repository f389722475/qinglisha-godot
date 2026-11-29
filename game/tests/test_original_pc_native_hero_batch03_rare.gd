extends "res://tests/test_original_pc_native_hero_batch03_attendants.gd"
## Independent acceptance harness for branching native characters; no state injection.
const Dress := preload("res://rules/pc_native_cuifu_rules.gd")


func _run() -> void:
	_costumes()
	_bao()
	_ji()
	print("PHASE03_RARE ", "PASS" if _failures==0 else "FAIL", " checks=",_checks," verified=",_proof)
	quit(int(_failures>0))


func _reach(s: K, kind: String, stage: String, actor: int) -> bool:
	for i in 100:
		var d := _d(s)
		if d.get("kind","")==kind and (stage.is_empty() or d.get("stage","")==stage) and int(d.actor)==actor:
			return true
		if d.is_empty():break
		var op:Dictionary = {}
		for a in ["cx_done","pass","end","discard"]:
			op=_opt_at(s,a)
			if not op.is_empty():break
		if op.is_empty():op=d.options[0]
		if not _send(s,op):return false
	return _ok(false,"did not reach "+kind+"/"+stage)


func _costumes() -> void:
	for i in 3:
		var key:String=Dress.STYLES[i]
		var s:=_fixture([860,3,9,10,214],{0:[["spade",8,"sha"],["heart",4,"wuzhong"],["club",5,"chitu"],["diamond",3,"zhuge"]]})
		if not _reach(s,Dress.ASK,"dress",0) or not _go(s,"cx_dress",-1,-1,Dress.XI,key) or not _reach(s,Dress.ASK,"pick",0):return
		if not _send(s,_d(s).options[0]) or not _go(s,"cx_done") or not _reach(s,"play","",0):return
		_ok(s.view_for(1).players[0].get("faceup_count",0)>0,"裁裘 actually supplied revealed cards to 袭裳")
		var public:Dictionary=s.view_for(1).players[0]
		_ok(public.xishang_scene==i+1 and s._has_skill(0,key) and not s._has_skill(0,Dress.STYLES[(i+1)%3]),"exactly the chosen outfit/skill is active, not all three")
		if i==0:
			if not _go(s,"end") or not _reach(s,Dress.ASK,"lower",0):return
			var before:int=Dress.stat(s,0,2)
			if not _go(s,"cx_stat",-1,-1,Dress.GUI,"2"):return
			_ok(Dress.stat(s,0,2)==before-1 and _d(s).get("stage","")=="pick" and s.view_for(1).decision.is_empty(),"桂殿 exchanges an actual hand-limit point for a private 裁裘 look")
			if not _go(s,"cx_done"):return
		elif i==1:
			if not _go(s,"use",0,1,"","sha") or not _reach(s,"play","",0):return
			_ok(s._players[1].hp==2,"东郊 original basic Sha deals one extra with revealed hand")
		else:
			var found:=false
			for choice:Dictionary in _d(s).options:
				if choice.skill==Dress.XIU and choice.effective=="sha" and int(choice.card)==3:
					found=true
			_ok(found,"绣阁 converts actual weapon 材料 into Sha, not any arbitrary card")
		_verify(s,["guidian","dongjiao","xiuge"][i])


func _bao() -> void:
	var s:=_fixture([448,3,9,10,214],{1:[["heart",5,"tao"],["spade",2,"sha"]]},[],[1,4,4,4,6])
	if not _reach(s,"play","",0) or not _go(s,"pc_native_sp_kinship_play",-1,-1,"sp_xushen"):return
	if not _go(s,"sp_kin_xu_begin") or not _reach(s,"rescue","",1) or not _go(s,"respond",4,-1,"","tao"):return
	if not _reach(s,"pc_native_sp_kinship_choice","xu_award",0):return
	var selected:Dictionary={}
	for op:Dictionary in _d(s).options:
		if op.action=="sp_kin_xu_gift" and int(op.target)==1 and "制蛮" in op.label:selected=op
	if not _send(s,selected) or not _reach(s,"play","",0):return
	_ok(s._has_skill(1,"sp_zhiman") and s._players[0].hp==1 and _opt_at(s,"pc_native_sp_kinship_play",-1,-1,"sp_xushen").is_empty(),"许身: qualifying healer receives skill; the dying character survives and limited use stays spent")
	if not _go(s,"end") or not _reach(s,"play","",1) or not _go(s,"use",5,2,"","sha") or not _reach(s,"pc_native_sp_legacy_choice","mercy",1):return
	if not _go(s,"sp_leg_mercy") or not _reach(s,"play","",1):return
	_ok(s._players[2].hp==4,"newly acquired 制蛮 prevents real incoming damage even without equipment to take")
	_verify(s,"xushen_zhiman")


func _ji() -> void:
	var s:=_fixture([412,3,9,10,214])
	if not _reach(s,"play","",0) or not _go(s,"pc_native_sp_tactics_play",-1,-1,"sp_jixu"):return
	if not _go(s,"sp_tac_ji_peer",-1,1) or not _go(s,"sp_tac_ji_start") or not _go(s,"sp_tac_ji_no"):return
	_ok(not (_d(s).get("kind","")=="play" and int(_d(s).get("actor",-1))==0) and _events(s,"sp_jixu_reveal").size()==1,"击虚 participants guessed correctly; actor's play phase actually ends")
	_verify(s,"jixu_all_correct")
