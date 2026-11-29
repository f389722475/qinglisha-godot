extends "res://tests/test_original_pc_native_hero_batch01.gd"
## Real match submissions for all ten grants, death/reentry, private decisions and replay.
const Court := preload("res://rules/pc_native_ten_attendants.gd")
const R := preload("res://rules/pc_native_danggu_roster.gd")
const Att := preload("res://rules/pc_native_attendant_skills.gd")
const Form := preload("res://rules/pc_native_attendant_forms.gd")
const CLUB := ["club", 5, "chitu"]
const NOISE := [3, 9, 10, 214]
var _seeds := {}
var _life_seq := {}
var _trace_life := false
var _proof: Dictionary = {}


func _run() -> void:
	_inputs()
	_lives()
	_tao()
	_yan()
	_zi()
	_pi()
	_yao(true)
	_yao(false)
	_xiao(true)
	_xiao(false)
	_kui()
	_he()
	_ni()
	_miao()
	print("PHASE03_ATTENDANTS ", "PASS" if _failures == 0 else "FAIL", " checks=", _checks, " proofs=", _proof)
	quit(int(_failures > 0))


func _inputs() -> void:
	var pile := R.fresh()
	var native := {"param":731,"param2":3,"datas":[734,735,740,734]}
	_ok(R.read_dialog(pile, native) == {"main":731,"shown":[734,735,740],"veto":[734]}, "native suffix is a veto list, not more seats")
	_ok(R.select_pair(pile,native,734).is_empty() and R.select_pair(pile,native,739).is_empty(), "veto and stale ID cannot commit")
	var choice := R.select_pair(pile,native,740)
	_ok(choice.skill_ids == [1161,1187] and choice.remaining.size() == 8 and pile.size() == 10 and 734 in choice.remaining, "immutable pile and actual skills")
	_ok(R.read_dialog(pile, {"param":731,"param2":2,"datas":[731,732]}).is_empty(), "main cannot be its own deputy")


func _new(seed_value: int, slot: int, hands: Dictionary, tail: Array, hp: Array) -> K:
	var heroes: Array = NOISE.duplicate()
	heroes.insert(slot,730)
	var deck := []
	for seat in 5:
		var hand: Array = hands.get(seat, [])
		for i in 4:
			deck.append(hand[i] if i < hand.size() else CLUB)
	deck.append_array(tail)
	for i in 56:
		deck.append(CLUB)
	var setup := {"roles": ["zhu","zhong","fan","nei","fan"], "heroes": heroes.map(func(id: int) -> String: return Roster.key(id)), "deck":deck}
	if not hp.is_empty():
		setup.hp = hp
	var s := K.new()
	if not s.start_military_hero_batch(seed_value, setup.heroes[0], Army.FIVE, setup):
		push_error("invalid test setup")
	return s


func _room(char_id: int, hands := {}, tail := [], slot := 0, hp := []) -> K:
	# Real seeded offers only. Never force-grant or mutate a seat to manufacture coverage.
	var key := "%d:%d" % [slot,char_id]
	var trial: Array = [_seeds[key]] if _seeds.has(key) else range(41,141)
	for value: int in trial:
		var s := _new(value,slot,hands,tail,hp)
		var d := _d(s)
		if d.get("kind") != Court.ASK or int(d.actor) != slot:
			continue
		var chosen := {}
		for op: Dictionary in d.options:
			# Avoid other mandatory/reaction skills touching the isolated case when possible.
			var other := int(d.main_attendant) if int(op.effective) == char_id else int(op.effective)
			if char_id not in [int(d.main_attendant),int(op.effective)] or (other in [732,738] and char_id not in [732,738]):
				continue
			if char_id in [732,738] and other in [732,738]:
				continue
			chosen = op
			break
		if chosen.is_empty():
			continue
		_seeds[key] = value
		var illegal := "danggu_pair:-1:-1:0:scs_danggu"
		_ok(not s.submit(slot,d.request_id,d.revision,illegal).ok, "unoffered deputy is rejected")
		if not _send(s,chosen):
			return s
		_ok(s._has_skill(slot,Court.KEYS[R.IDS.find(char_id)]) and s.view_for(slot).players[slot].attendant_remaining.size()==8, "pair actually grants native skill")
		return s
	_ok(false,"no real offer for "+key)
	return null


func _send(s: K, op: Dictionary) -> bool:
	var d := _d(s)
	if not _ok(not op.is_empty() and not d.is_empty(), "missing option at %s/%s/%s" % [d.get("kind"),d.get("stage"),d.get("effect")]):
		return false
	var ret := s.submit(d.actor,d.request_id,d.revision,op.id)
	if _trace_life:
		for e: Dictionary in s._events:
			if e.kind in ["attendant_rest", "attendant_return"]:
				_life_seq[e.seq] = e.kind
	return _ok(ret.ok and s.audit_zones().is_empty(), "valid command %s: %s, zones=%s" % [op.id,ret.get("reason"),s.audit_zones()])


func _opt_at(s: K, a: String, card := -1, target := -1, key := "", eff := "", materials := []) -> Dictionary:
	for o: Dictionary in _d(s).get("options", []):
		if o.action == a and (card < 0 or card == int(o.card)) and (target < 0 or target == int(o.target)) and (key.is_empty() or key == o.skill) and (eff.is_empty() or eff == o.effective) and (materials.is_empty() or o.get("materials",[]) == materials):
			return o
	return {}


func _go(s: K, a: String, card := -1, target := -1, key := "", eff := "", materials := []) -> bool:
	return _send(s,_opt_at(s,a,card,target,key,eff,materials))


func _quiet(s: K) -> bool:
	var d := _d(s)
	if d.is_empty():
		return false
	for a: String in ["end","pass","discard"]:
		var o := _opt_at(s,a)
		if not o.is_empty():
			return _send(s,o)
	return _send(s,d.options[0])


func _until(s: K, kind: String, slot := -1, max_steps := 90) -> bool:
	for i in max_steps:
		var d := _d(s)
		if d.get("kind") == kind and (slot < 0 or int(d.actor) == slot):
			return true
		if s.finished() or not _quiet(s):
			break
	return _ok(false,"never reached %s/%d (%s)" % [kind,slot,_d(s).get("kind")])


func _verify(s: K, title: String) -> void:
	var v := Replay.validate_replay(s.replay_record())
	_ok(v.ok and v.get("hash") == s.fingerprint() and s.audit_zones().is_empty(), title + ": public commands replay into the same state")
	if v.ok: _proof[title] = true


func _lives() -> void:
	_trace_life = true
	var s := _room(739)
	if s == null: return
	var observed: Array = []
	for cycle in 5:
		if not _until(s,"play",0): return
		var pub: Dictionary = s.view_for(2).players[0]
		_ok(pub.alive and pub.attendant_remaining.size()==8-2*cycle and pub.attendant_pair.size()==2, "new life has exactly one unused pair")
		for id: int in pub.attendant_pair:
			_ok(not observed.has(id), "no attendant reused")
			observed.append(id)
		if not _go(s,"end"): return
		for k in 64:
			if s.finished() or Court.waiting(s._players[0]): break
			if not _quiet(s): return
		if cycle == 4: break
		_ok(not s.finished() and not s._present(0) and Court.waiting(s._players[0]), "departing lord does not prematurely award a faction win")
		_ok(s._players[0].hand.is_empty() and s.view_for(1).players[0].attendant_resting, "rest discards cards and is projected distinctly")
		for i in 75:
			if not Court.waiting(s._players[0]): break
			if not _quiet(s): return
		_ok(int(s._active)==0 and s._players[0].alive and s._players[0].hp==s._players[0].max_hp, "returns only before own normal seat, at full HP")
	_ok(observed.size()==10 and s.finished() and not Court.waiting(s._players[0]) and not s._players[0].alive, "fifth death is real and ends this lord fixture")
	_ok(_life_seq.values().count("attendant_rest")==4 and _life_seq.values().count("attendant_return")==4, "four rests and four returns, not five")
	_verify(s,"five_lives")
	_trace_life = false


func _tao() -> void:
	var s := _room(731)
	if s == null: return
	_ok(not _opt_at(s,"use",0,-1,Form.TAO,"wugu").is_empty() and _opt_at(s,"use",0,-1,Form.TAO,"lebu").is_empty(), "ordinary trick offered, delayed trick rejected")
	if not _go(s,"use",0,0,Form.TAO,"wuzhong"): return
	if not _until(s,"play",0): return
	_ok(s._players[0].hand.size()==7 and _opt_at(s,"use",-1,-1,Form.TAO).is_empty(), "one real material, two drawn, no second Taoluan")
	_verify(s,"taoluan")


func _yan() -> void:
	var s := _room(732,{0:[["spade",9,"sha"]]})
	if s==null or not _go(s,"use",0,1,"","sha"): return
	if not _go(s,"att_park"): return
	_ok(s._players[1].hand.size()==3 and not s.view_for(2).players[1].general_piles.b89_chiyan.has("cards"),"opponent cannot see parked hand face")
	if not _until(s,"play",0): return
	_ok(s._players[1].hp==2,"Sha checks both hand and equipment counts and deals an extra point")
	if not _go(s,"end") or not _until(s,"play",1): return
	_ok(s._players[1].hand.size()==6,"parked physical card returned before the next actor's draw")
	_verify(s,"chiyan")


func _zi() -> void:
	var s := _room(733,{},[CLUB,CLUB,["spade",4,"jiu"],["spade",7,"sha"],["diamond",4,"juedou"]])
	if s==null: return
	for id: int in [0,1,2,3,20,21]:
		if not _go(s,"use",id,0,"","chitu"): return
		if not _until(s,"play",0): return
	_ok(_events(s,"gain").filter(func(e: Dictionary)->bool:return e.get("skill")==Att.ZI).size()==3 and s._players[0].hand.has(22) and s._players[0].hand.has(23) and s._players[0].hand.has(24),"second/fourth/sixth uses take actual wine/Sha/duel from deck")
	_verify(s,"zimou")


func _pi() -> void:
	var s := _room(734,{},[CLUB,CLUB,["spade",3,"sha"],["heart",5,"tao"],["spade",7,"sha"]])
	if s==null or not _go(s,Att.PLAY,-1,-1,Att.PI): return
	if not _go(s,"att_repeat") or not _go(s,"att_repeat"): return
	_ok(_opt_at(s,"att_repeat").is_empty(),"repeated judgment suit ends loop")
	if not _go(s,"att_gift_judges",-1,1): return
	_ok(s._players[1].hand.has(22) and s._players[1].hand.has(23) and s._players[1].hand.has(24),"three actual final judgments go to selected recipient")
	_verify(s,"picai")


func _yao(wins: bool) -> void:
	var s := _room(735,{0:[["spade",13 if wins else 1,"chitu"]],1:[["club",5,"chitu"]]})
	if s==null or not _go(s,Att.PLAY,-1,1,Att.YAO): return
	if not _go(s,"lock_compare",0) or not _go(s,"lock_compare",4): return
	if wins:
		if not _go(s,"end") or not _until(s,"play",1): return
		_ok(s._players[1].hand.size()==3 and _events(s,"phase_skipped").any(func(e: Dictionary)->bool:return e.get("skill")==Att.YAO),"skip target's draw even after caster rests and loses skill")
	else:
		if not _go(s,"att_discard",1) or not _go(s,"att_discard",2): return
		_ok(s._players[0].hand.size()==3 and 1 in s._discard and 2 in s._discard, "loser pays two")
	_verify(s,"yaozhuo_"+str(wins))


func _xiao(give: bool) -> void:
	var s := _room(736)
	if s==null or not _go(s,Att.PLAY,-1,-1,Att.XIAO): return
	if not (_go(s,"att_x_give",-1,1) if give else _go(s,"att_x_drop")): return
	if not _go(s,"att_x_card",0) or not _go(s,"att_x_card",1): return
	_ok(s._players[0].hand.size()==6 and ((0 in s._players[1].hand and 1 in s._players[1].hand) if give else (0 in s._discard and 1 in s._discard)), "draw two and move both selected hand cards to one destination")
	_verify(s,"xiaolu_"+str(give))


func _kui() -> void:
	var s := _room(737,{0:[["heart",9,"chitu"],["spade",4,"chitu"]],1:[["club",2,"chitu"],["diamond",9,"chitu"]]})
	if s==null or not _go(s,Att.PLAY,-1,1,Att.KUI): return
	_ok(_d(s).inspected_hand.size()==4 and not s.view_for(2).get("decision",{}).has("inspected_hand"), "peek only visible to skill owner")
	if not _go(s,"att_k_card",0,0) or not _go(s,"att_k_card",1,0) or not _go(s,"att_k_card",4,1) or not _go(s,"att_k_card",5,1): return
	_ok([0,1,4,5].all(func(id:int)->bool:return id in s._discard), "exactly four different suits across two hands are discarded")
	_verify(s,"kuiji")


func _he() -> void:
	var s := _room(738,{0:[["spade",8,"sha"]],1:[["spade",2,"shan"],["club",7,"shan"]]},[CLUB,CLUB,["spade",4,"sha"],["heart",7,"tao"]])
	if s==null or not _go(s,"use",0,1,"","sha") or not _go(s,"att_show_two"): return
	if not _until(s,"dodge",1): return
	_ok(_opt_at(s,"respond",4).is_empty() and not _opt_at(s,"respond",5).is_empty(), "revealed spade/heart ban does not block clubs")
	if not _go(s,"pass") or not _until(s,"play",0): return
	_ok(s._players[1].hp==2 and 22 in s._discard and 23 in s._discard, "one matching exposed top card adds one damage; both leave deck")
	_verify(s,"chihe")


func _ni() -> void:
	var s := _room(739)
	if s==null or not _go(s,Att.PLAY,-1,2,Att.NI): return
	_ok(s._players[2].hp==3 and _events(s,"damage").any(func(e:Dictionary)->bool:return e.get("nature")=="fire"),"fire damage at seat distance two")
	_verify(s,"niqu")


func _miao() -> void:
	var s := _room(740,{0:[["diamond",7,"chitu"],["diamond",9,"chitu"],["heart",2,"chitu"],["heart",9,"chitu"]]},[],0,[1,4,4,4,6])
	if s==null: return
	_ok(_opt_at(s,"use",-1,-1,Form.MIAO,"sha",[0,2]).is_empty(),"mixed suits never offered")
	if not _go(s,"use",2,0,Form.MIAO,"tao",[2,3]): return
	if not _until(s,"play",0) or not _go(s,"use",0,1,Form.MIAO,"sha",[0,1]): return
	if not _until(s,"play",0): return
	_ok(s._players[1].hp==2 and _events(s,"damage").any(func(e:Dictionary)->bool:return e.get("nature")=="fire"),"double diamonds fire Sha +1")
	_verify(s,"miaoyu_red")
	s=_room(740,{0:[["spade",5,"sha"]],1:[["club",2,"chitu"],["club",5,"chitu"]]},[],1)
	if s==null or not _go(s,"use",0,1,"","sha"):return
	if not _until(s,"dodge",1) or not _go(s,"respond",4,-1,Form.MIAO,"shan",[4,5]):return
	if not _until(s,Att.ASK,1) or not _go(s,"att_black"):return
	_ok(s._players[1].hp==1 and s._players[0].hand.size()==4,"double clubs dodge then discard from active player")
	_verify(s,"miaoyu_club")
	s=_room(740,{0:[["club",6,"wuzhong"]],1:[["spade",3,"chitu"],["spade",8,"chitu"]]},[],1)
	if s==null or not _go(s,"use",0,0,"","wuzhong"):return
	if not _until(s,"counter",1) or not _go(s,"respond",4,-1,Form.MIAO,"wuxie",[4,5]):return
	if not _until(s,Att.ASK,1) or not _go(s,"att_black") or not _until(s,"play",0):return
	_ok(4 in s._discard and 5 in s._discard and s._players[0].hand.size()==4,"both counter materials leave ordering, negated draw is not gained")
	_verify(s,"miaoyu_spade")
