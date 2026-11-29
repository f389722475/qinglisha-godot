extends SceneTree
## Legal military-eight declarations; no direct mutation of hands, zones or HP.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Rule := preload("res://rules/pc_native_batch04_sha_windows.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Session := preload("res://application/match_session.gd")

var k: K

func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> bool:
	if not ok:
		push_error(label)
	else:
		print("PASS ", label)
	return ok


func decision() -> Dictionary:
	var seat := k.waiting_seat()
	return k.view_for(seat).decision if seat >= 0 else {}


func offer(action: String, card := -1, target := -1) -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == action and (card < 0 or int(op.card) == card) and (target < 0 or int(op.target) == target):
			return op
	return {}


func submit(wire: String) -> Dictionary:
	var d := decision()
	return k.submit(d.actor,d.request_id,d.revision,wire)


func play(action: String, card := -1, target := -1) -> bool:
	var op := offer(action,card,target)
	return check(not op.is_empty() and submit(op.id).ok,"legal %s %d -> %d" % [action,card,target])


func reach(seat: int, kind: String) -> bool:
	for _i in 45:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind:
			return true
		var op := offer("end")
		if op.is_empty(): op=offer("pass")
		if op.is_empty(): op=offer("discard")
		if op.is_empty() or not submit(op.id).ok: break
	return check(false,"cannot reach seat %d %s from %s" % [seat,kind,decision()])


func launch(cards: Dictionary, lord := 0, black_ids: Array = []) -> bool:
	k=K.new()
	var heroes := [847,3,9,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var roles := Army.roles(Army.EIGHT)
	if lord != 0:
		roles[0]=roles[lord]
		roles[lord]="zhu"
	var deck: Array = []
	for id: int in 120:
		deck.append(["spade" if id in black_ids else "heart",id % 13+1,String(cards.get(id,"tao"))])
	return check(k.start_military_hero_batch(81,heroes[0],Army.EIGHT,{"roles":roles,"heroes":heroes,"deck":deck},H.REVISION_B5_V1),
		"army fixture from normal deck initialization")


func offered_cuijin() -> bool:
	var d:=decision()
	return d.get("kind")==Rule.ASK and d.get("stage")=="discard" and d.get("effect")==Rule.CUI and d.get("actor")==0


func record_ok() -> bool:
	var tape: Variant=JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and k.audit_zones().is_empty() and Replay.validate_replay(tape,true).ok,
		"physical cards have a unique zone and independently recreated battle strictly replays")


func emit_count(kind: String, actor: int) -> int:
	return k.view_for(0).events.filter(func(e: Dictionary)->bool:
		return e.kind==kind and e.get("skill")==Rule.CUI and e.get("actor")==actor).size()


func owner_to_caster_range() -> bool:
	if not (launch({0:"qinggang",9:"sha",12:"shan"}) and reach(0,"play") and play("use",0,0) and play("end") and reach(2,"play")): return false
	var lord_hand: Array=k._players[0].hand.duplicate()
	var caster_hp:=int(k._players[2].hp)
	var target_hp:=int(k._players[3].hp)
	if not (play("use",9,3) and check(offered_cuijin() and int(decision().get("actor",-1))==0
		and k.view_for(2).decision.is_empty(),"Luo Jiu reaches seat 2 with Qinggang; only Luo Jiu can pay")): return false
	var d:=decision()
	var pay:=offer("sp4_sha_pay",int(lord_hand[0]))
	var host:=Session.new()
	root.add_child(host)
	host._begin_live(k,Army.EIGHT)
	host._timer.stop()
	var wrong:=k.submit(2,d.request_id,d.revision,pay.id)
	var n: int=k.replay_record().commands.size()
	var local_ok:=host.local_choice(d.request_id,d.revision,pay.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	if not check(not wrong.ok and local_ok and k.replay_record().commands.size()==n+1 and int(lord_hand[0]) in k._discard,
		"local MatchSession uses one real payment receipt; wrong seat cannot charge it"): return false
	return reach(3,"dodge") and play("pass") and check(k._players[3].hp==target_hp-2 and k._players[2].hp==caster_hp
		and k._players[0].hand.size()==lord_hand.size()-1 and emit_count("skill",0)==1,
		"ordinary hit gains exactly +1, never gets a miss draw/recoil") and record_ok()


func reverse_only() -> bool:
	if not (launch({8:"qinggang",9:"sha",12:"shan"}) and reach(2,"play") and play("use",8,2)): return false
	var lord_hand: Array=k._players[0].hand.duplicate()
	var target_hp:=int(k._players[3].hp)
	if not (play("use",9,3) and check(not offered_cuijin() and decision().get("kind")=="dodge",
		"caster reaches Luo Jiu, but reverse range alone never opens CuiJin")): return false
	return play("pass") and check(k._players[0].hand==lord_hand and k._players[3].hp==target_hp-1 and emit_count("skill",0)==0,
		"outside owner range no private payment/no bonus") and record_ok()


func self_miss() -> bool:
	if not (launch({0:"sha",1:"qinggang",4:"shan"}) and reach(0,"play") and play("use",1,0)): return false
	var hand_n: int=k._players[0].hand.size()
	var hp:=int(k._players[0].hp)
	var victim_hp:=int(k._players[1].hp)
	if not (play("use",0,1) and check(offered_cuijin(),"own Sha can trigger itself without a range query")
		and play("sp4_sha_pay",1) and reach(1,"dodge") and play("respond",4)): return false
	return check(k._players[0].hp==hp-1 and k._players[1].hp==victim_hp and k._players[0].hand.size()==hand_n
		and k._players[0].weapon==-1 and 1 in k._discard and emit_count("skill",0)==1,
		"equipped weapon is legal cost; a real dodge gives one replacement draw and one self recoil") and record_ok()


func armor_miss() -> bool:
	# Seat 7 starts, equips armor and ends. Seat 0 uses black Sha at distance 1.
	if not (launch({0:"renwang",4:"sha"},7,[4]) and reach(7,"play") and play("use",0,7)
		and play("end") and reach(0,"play")): return false
	var lord_hand: Array=k._players[0].hand.duplicate()
	var owner_hp:=int(k._players[0].hp)
	var armor_hp:=int(k._players[7].hp)
	if not (play("use",4,7) and check(offered_cuijin(),"black Sha legitimately reaches equipped Renwang")
		and play("sp4_sha_pay",5)): return false
	return check(not offered_cuijin() and decision().get("actor")==0 and decision().get("kind")=="play"
		and k._players[7].hp==armor_hp and k._players[0].hp==owner_hp-1
		and k._players[0].hand.size()==lord_hand.size()-1 and k._players[7].armor==0,
		"armor prevention without a dodge still counts as no damage and triggers one draw plus recoil") and record_ok()


func _run() -> void:
	var ok:=owner_to_caster_range() and reverse_only() and self_miss() and armor_miss()
	print("PC_CUIJIN_104_RULES_" + ("PASS" if ok else "FAIL"))
	quit(int(not ok))
