extends SceneTree

const K := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
var _errors := 0
var _cases := 0
var _choices := {}


func _initialize() -> void:
	_versions()
	_guose_and_guicai()
	_bagua()
	_lightning()
	_liuli_cost_and_range()
	_halberd_and_feedback()
	_swords_and_hidden_feedback()
	_sweep()
	_check(_choices.size() == 4, "observed all four new decision kinds")
	print("SKILL_WINDOWS %s: %d rule groups, %d decision kinds" % ["PASS" if _errors == 0 else "FAIL", _cases, _choices.size()])
	quit(int(_errors != 0))


func _versions() -> void:
	_cases += 1
	_check(not K.new().start_match(1,"simayi") and not K.new().start_dianjiang(1,"guanyu","daqiao", true),
		"old and duel rosters reject new heroes")
	_check(C.identity_deck(C.PC_SKILLS_RULESET) == C.identity_deck(C.PC_MILITARY_RULESET)
		and C.identity_heroes(true).size() == 8, "no new or lost physical cards")


func _guose_and_guicai() -> void:
	_cases += 1
	var s := _make({0:_r("sha","diamond"), 1:_r("zhuge","diamond"), 4:_r("shan","heart"), 18:_r("sha")},
		["daqiao","simayi","zhaoyun","ganning"])
	if s == null or not _act(s,0,"use",0,1,"lebu") or not _act(s,0,"use",1,0,"zhuge"):
		return
	_check(_find(s,0,"use",1,1,"lebu").is_empty() and _find(s,0,"use",1,0,"lebu").is_empty(),
		"Guose cannot duplicate or attach to its user")
	if not _act(s,0,"use",1,2,"lebu"):
		return
	_check(s.view_for(0).players[0].weapon.is_empty() and s.view_for(0).players[1].judgment[0].card.type == "lebu"
		and s.view_for(0).players[2].judgment[0].card.type == "lebu" and s._public_card(0).type == "sha"
		and s._public_card(1).type == "zhuge", "transformed materials keep their printed identity")
	if not _close(s,0):
		return
	var notice := s.view_for(0)
	var response := s.view_for(1).decision as Dictionary
	if not _check(notice.decision.is_empty() and notice.judge_check.shown.id == 18 and response.kind == "guicai"
			and _events(s,"judge").is_empty(), "flipped but not finalized; only Sima sees costs"):
		return
	_audit(s)
	var before := s.fingerprint()
	var opt := _find(s,1,"replace",4,1)
	_check(not opt.is_empty() and not s.submit(0,response.request_id,response.revision,opt.id).ok
		and not s.submit(1,response.request_id,response.revision,"replace:0:1:lebu:guicai").ok
		and s.fingerprint() == before, "non-owner and materials out of hand cannot alter the open judgment")
	if not _act(s,1,"replace",4,1):
		return
	var judges := _events(s,"judge")
	_check(judges.size() == 1 and judges[0].shown.id == 4 and not judges[0].effective
		and s.view_for(1).phase == "play" and s._discard.has(18) and s._discard.has(4) and s._discard.has(0),
		"heart replacement frees play; both result cards and the trick have settled")
	_check(not s.submit(1,response.request_id,response.revision,opt.id).ok, "cannot submit Guicai twice")
	_audit(s)


func _bagua() -> void:
	_cases += 1
	var s := _make({0:_r("sha"), 4:_r("bagua"), 8:_r("shan","diamond"), 9:_r("chitu")},
		["zhangfei","guanyu","simayi","ganning"])
	if s == null or not _equip_lap(s, [[1,4],[2,9]]) or not _act(s,0,"use",0,1) or not _act(s,1,"armor"):
		return
	_check(not _offered(s,2,"replace",9) and s.view_for(0).judge_check.effect == "bagua", "already-equipped card is not GuiCai material")
	if not _act(s,2,"replace",8,1):
		return
	var result := _events(s,"judge").back() as Dictionary
	var flash := _events(s,"respond").back() as Dictionary
	_check(result.effect == "bagua" and result.shown.id == 8 and result.red and flash.virtual and flash.actor == 1
		and s.view_for(0).players[1].hp == 4 and _events(s,"damage").is_empty(), "final color, not the old one, determines Bagua")
	_audit(s)


func _lightning() -> void:
	_cases += 1
	var s := _make({0:_r("shandian","spade"), 24:["spade",5,"sha"]}, ["simayi","daqiao","zhaoyun","ganning"])
	if s == null or not _act(s,0,"use",0,0):
		return
	for seat in range(4):
		if not _close(s,seat):
			return
	if not _check(s.view_for(0).decision.kind == "guicai", "source-less delayed Lightning has a GuiCai window") or not _act(s,0,"pass"):
		return
	var hit := _events(s,"damage").back() as Dictionary
	_check(hit.actor == -1 and int(hit.amount) == 3 and s.finished() and _events(s,"judge_replaced").is_empty(),
		"pass is legal; unchanged judgment hits, no damage-source feedback")
	_audit(s)


func _liuli_cost_and_range() -> void:
	_cases += 1
	var s := _make({0:_r("sha"), 4:_r("guanshi"), 5:_r("chitu","heart"), 6:_r("shan")},
		["zhangfei","daqiao","guanyu","ganning"])
	if s == null or not _equip_lap(s, [[1,4],[1,5]]) or not _act(s,0,"use",0,1):
		return
	var d := s.view_for(1).decision as Dictionary
	_check(d.kind == "liuli" and _offered(s,1,"redirect",6,3) and not _offered(s,1,"redirect",6,0)
		and not _offered(s,1,"redirect",6,1) and s._distance(0,2) == 2,
		"defender chooses own range, not source range, source or self")
	# This natural setup retains both weapons. Removing the weapon still
	# leaves range 1 + the offensive mount, which reaches the opposite seat.
	_check(_offered(s,1,"redirect",4,3), "still in range with the remaining mount")
	if not _act(s,1,"redirect",6,2):
		return
	var hit := _events(s,"damage").back() as Dictionary
	_check(hit.actor == 0 and hit.target == 2 and s._sha_used == 1 and s.view_for(0).players[1].hp == 3
		and s._discard.has(6), "paid once; same Sha and source hit a new target outside original range")
	_audit(s)
	var one := _make({0:_r("sha"),4:_r("chitu"),5:_r("shan")}, ["zhangfei","daqiao","guanyu","ganning"])
	if one == null or not _equip_lap(one, [[1,4]]) or not _act(one,0,"use",0,1):
		return
	_check(_offered(one,1,"redirect",5,3) and not _offered(one,1,"redirect",4,3), "dropping the -1 mount excludes its benefit")
	if _act(one,1,"pass") and _act(one,1,"respond",5):
		_check(_events(one,"target_redirect").is_empty(), "decline keeps the original dodge window")
		_audit(one)


func _halberd_and_feedback() -> void:
	_cases += 1
	var s := _make({0:_r("fangtian"),1:_r("sha"),2:_r("chitu"),3:_r("bagua"),16:_r("dilu"),17:_r("muniu")},
		["zhangfei","daqiao","simayi","ganning"])
	if s == null:
		return
	for id in [0,2,3,16,17]:
		if not _act(s,0,"use",id,0):
			return
	if not _act(s,0,"use",1,-1,"sha",[1,2]) or not _act(s,1,"redirect",4,2) or not _act(s,2,"pass"):
		return
	if not _act(s,2,"invoke") or not _act(s,2,"remove_weapon",-1,0):
		return
	var hits := _events(s,"damage")
	_check(hits.size() == 2 and hits[0].target == 2 and hits[1].target == 2 and s._sha_used == 1
		and s.view_for(0).players[1].hp == 3 and s.view_for(0).players[0].weapon.is_empty() and _has(s,2,0)
		and _events(s,"skill_taken")[0].shown.id == 0, "repeated original Halberd target resolves twice; equipment gained visibly")
	_audit(s)


func _swords_and_hidden_feedback() -> void:
	_cases += 1
	var s := _make({0:_r("cixiong"), 1:_r("sha"), 2:_r("jiu")}, ["zhangfei","daqiao","simayi","huangyueying"])
	if s == null or not _act(s,0,"use",0,0) or not _act(s,0,"use",2,0) or not _act(s,0,"use",1,1):
		return
	_check(s.view_for(1).decision.kind == "liuli", "target changes before Double Sword skill can appear")
	if not _act(s,1,"redirect",4,2):
		return
	_check(s.view_for(2).decision.kind == "fankui_offer", "same-sex final target did not get Double Sword prompt")
	if not _act(s,2,"invoke"):
		return
	var op := _find(s,2,"hidden",-1,0)
	_check(op.card == -1 and not op.has("shown"), "feedback has anonymous hand route")
	if not _act(s,2,"hidden",-1,0):
		return
	var gain := _events(s,"skill_taken").back() as Dictionary
	_check(_events(s,"damage")[0].amount == 2 and _events(s,"skill_taken").size() == 1
		and gain.zone == "hand" and not gain.has("shown") and s.view_for(0).decision.kind == "play", "one feedback per 2-HP hit, no public identity")
	_audit(s)


func _sweep() -> void:
	_cases += 1
	for seed in range(1, 33):
		var s := K.new()
		var roster := C.identity_heroes(true)
		if not _check(s.start_match(seed * 973, roster[seed % roster.size()], {}, "disabled",
				false,false,false,false,false,false,false,false,false,false,false,false,false,true), "start shuffled v16"):
			return
		for i in 1900:
			if s.finished():
				break
			var seat := s.waiting_seat()
			var view := s.view_for(seat)
			var d := view.decision as Dictionary
			var op := Ai.pick(view)
			if not _check(not op.is_empty() and s.submit(seat,d.request_id,d.revision,op.id).ok
					and s.audit_zones().is_empty(), "legal, conserved AI step"):
				return
		if not _check(s.finished(), "complete seed %d" % seed):
			return
		if seed % 8 == 0:
			_check(Replay.validate_replay(s.replay_record(), false).ok, "real v16 replay verifies")
	print("SKILL_AI_SWEEP 32 seeds, 4 replay validations")


func _r(card: String, suit := "club", nature := "") -> Array:
	return [suit, 5, card] if nature.is_empty() else [suit, 5, card, nature]


func _make(rows: Dictionary, heroes := [], hp := [4,4,4,4]) -> K:
	var deck := []
	for i in 88:
		deck.append(rows.get(i, ["spade", (i % 10) + 1, "bagua"]))
	var roster := heroes if not heroes.is_empty() else ["zhangfei","guanyu","zhaoyun","ganning"]
	var data := {"deck": deck, "heroes": roster, "hp": hp, "roles":["zhu","fan","nei","zhong"]}
	var s := K.new()
	if not _check(s.start_match(15, roster[0], data, "disabled",
			false,false,false,false,false,false,false,false,false,false,false,false,false,true), "start v16 fixture"):
		return null
	return s


func _events(s: K, kind: String) -> Array:
	return s.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _has(s: K, seat: int, id: int) -> bool:
	return s.view_for(seat).hand.any(func(c: Dictionary) -> bool: return c.id == id)


func _find(s: K, seat: int, action: String, id: int, target: int, effective := "", targets := []) -> Dictionary:
	for o: Dictionary in s.view_for(seat).decision.get("options", []):
		if (o.action == action and (id < 0 or o.card == id) and (target < 0 or o.target == target)
				and (effective.is_empty() or o.effective == effective) and (targets.is_empty() or o.get("targets", []) == targets)):
			return o
	return {}


func _offered(s: K, seat: int, action: String, id: int, target := -1) -> bool:
	return not _find(s, seat, action, id, target).is_empty()


func _act(s: K, seat: int, action: String, id := -1, target := -1, effective := "", targets := []) -> bool:
	var d: Dictionary = s.view_for(seat).decision
	var op := _find(s, seat, action, id, target, effective, targets)
	if not _check(not op.is_empty(), "group %d: expected %s card %d target %d on seat %d in %s (waiting %d)" %
		[_cases,action,id,target,seat,d.get("kind", ""),s.waiting_seat()]):
		return false
	if d.kind in K.Skills.OPTIONS:
		_choices[d.kind] = true
	return _check(s.submit(seat,d.request_id,d.revision,op.id).ok, op.id)


func _close(s: K, at: int) -> bool:
	if not _act(s, at, "end"):
		return false
	while s.waiting_seat() == at:
		var d: Dictionary = s.view_for(at).decision
		if not _check(d.kind == "discard", "expected discard after ending turn") or not _act(s, at, "discard", int(d.options.back().card)):
			return false
	return true


func _equip_lap(s: K, equips: Array) -> bool:
	for at in [0,1,2,3]:
		for row: Array in equips:
			if int(row[0]) == at and not _act(s, at, "use", int(row[1]), at):
				return false
		if not _close(s, at):
			return false
	return true


func _audit(s: K) -> void:
	_check(s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok, "card conservation and deterministic fixture")


func _check(result: bool, label: String) -> bool:
	if not result:
		_errors += 1
		push_error("SKILL WINDOWS: " + label)
	return result
