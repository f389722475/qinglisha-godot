
extends RefCounted
## Shared native compare: two private choices, then a single public, atomic
## reveal. A tie is not a win for the initiator, even when the initiator is AI.
const MouElite := preload("res://rules/pc_native_mougong_sunce_zhurong_rules.gd")
const MouMartial := preload("res://rules/pc_native_mougong_martial_rules.gd")
const FRAME := "pc_native_pindian"
const ASK := "pc_native_compare_choice"
const PLAY := "pc_native_compare_start"


static func _eligible(sim, source: int, target: int) -> bool:
	return (source != target and sim._present(source) and sim._present(target)
		and not sim._players[source].hand.is_empty() and not sim._players[target].hand.is_empty()
		and not sim._has_skill(target, "qianjie"))


static func _owns_faction(sim, seat: int, faction: String) -> bool:
	return sim._effective_faction(seat) == faction


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._players[actor].hand.is_empty():
		return
	for skill: String in ["quhu", "tianyi", "zhiba"]:
		if sim._hero_turn.used.has(skill):
			continue
		if skill == "zhiba":
			if not _owns_faction(sim, actor, "吴"):
				continue
		elif not sim._has_skill(actor, skill):
			continue
		for peer: Dictionary in sim._players:
			var target := int(peer.id)
			if not _eligible(sim, actor, target):
				continue
			if skill == "quhu" and int(peer.hp) <= int(sim._players[actor].hp):
				continue
			if skill == "zhiba" and not sim._native_lord_eligible(target, "zhiba"):
				continue
			opts.append(sim._opt(PLAY, -1, target, skill, skill))


static func begin_play(sim, actor: int, op: Dictionary) -> void:
	var skill := String(op.skill)
	sim._hero_turn.used[skill] = true
	_start(sim, actor, int(op.target), skill,
		"consent" if skill == "zhiba" and sim._players[int(op.target)].get("hero_hunzi", false) else "first")


static func _start(sim, source: int, target: int, skill: String, stage: String, extra := {}) -> void:
	var frame := {"source": source, "target": target, "effect": skill, "step": stage}
	frame.merge(extra)
	sim._new_frame(FRAME, frame)


static func offer_after_sha(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var target := int(f.target)
	if (f.get("hero_lieren_asked", false) or not f.get("direct_sha", false) or source < 0
			or f.has("chain_from") or f.get("hero_damage_transfer", false) or not sim._has_skill(source, "lieren") or not _eligible(sim, source, target)):
		return false
	f.hero_lieren_asked = true
	_start(sim, source, target, "lieren", "offer")
	return true


static func offer_sha_target(sim, f: Dictionary, target: int) -> bool:
	var source := int(f.source)
	var index := int(f.declare_index)
	if (int(f.get("hero_jie_lieren_index", -1)) == index or not sim._has_skill(source, "jie_lieren")
			or not _eligible(sim, source, target)):
		return false
	f.hero_jie_lieren_index = index
	_start(sim, source, target, "jie_lieren", "offer")
	return true


static func offer_mou_xianzhen(sim, f: Dictionary, target: int) -> bool:
	var source := int(f.source)
	var index := int(f.declare_index)
	if (MouMartial.xianzhen_target(sim, source) != target or int(f.get("b26_xian_index", -1)) == index
			or not sim._has_skill(source, MouMartial.XIAN) or not _eligible(sim, source, target)):
		return false
	f.b26_xian_index = index
	_start(sim, source, target, MouMartial.XIAN, "offer")
	return true


static func offer_mou_lieren(sim, f: Dictionary, target: int) -> bool:
	var actor := int(f.source)
	if (f.get("b28_lieren_asked", false) or f.sha_targets.size() != 1
			or not sim._has_skill(actor, MouElite.LIE) or not _eligible(sim, actor, target)):
		return false
	f.b28_lieren_asked = true
	_start(sim, actor, target, MouElite.LIE, "offer")
	return true


static func extra_sha(sim, actor: int) -> int:
	return int(sim._native_hero_rules and actor == sim._active and sim._phase == "play"
		and sim._hero_turn.get("tianyi", 0) == 1)


static func sha_blocked(sim, actor: int) -> bool:
	return (sim._native_hero_rules and actor == sim._active and sim._phase == "play"
		and sim._hero_turn.get("tianyi", 0) == -1)


static func step(sim, f: Dictionary) -> void:
	var source := int(f.source)
	var target := int(f.target)
	var key := String(f.effect)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"b11_compare_locked":
			_lock_and_reveal(sim,f)
		"xian_claim":
			sim._frames.pop_back()
			MouMartial.xian_claim(sim, source, int(f.right))
		"offer", "consent", "take":
			var actor := source if f.step == "offer" else target
			var action := "compare_begin" if f.step == "offer" else ("compare_accept" if f.step == "consent" else "compare_gain")
			opts.append(sim._opt(action, -1, target, key, key))
			opts.append(sim._opt("pass"))
			sim._open(ASK, actor, opts, f)
			if key in [MouMartial.XIAN, MouElite.LIE]:
				sim._choice.stage = "xian_compare_offer" if key == MouMartial.XIAN else "lieren_compare_offer"
		"first", "second":
			var actor := source if f.step == "first" else target
			var restricted:bool=f.step=="second" and f.has("m22_shown")
			for id: int in sim._players[actor].hand:
				if restricted and id not in f.m22_shown:continue
				opts.append(sim._opt("lock_compare", id, -1, key, key))
			if not restricted and sim._native_batch05() and sim.Debate5.top_legal(sim,f,actor):
				var o: Dictionary=sim._opt("compare_native_top",-1,-1,key,sim.Debate5.TIAN)
				o.label="天辩：用未知的牌堆顶牌拼点"
				opts.append(o)
			if opts.is_empty():
				sim._frames.pop_back()
				if f.has("m22_shown") and sim._present(source):sim.Sima22.D.reveal(sim,source,key,sim._players[source].hand)
				return
			sim._open(ASK, actor, opts, f)
			if key in [MouMartial.XIAN, MouElite.LIE]:
				sim._choice.stage = "xian_compare_card"
		"quhu_hit":
			for p: Dictionary in sim._players:
				var victim := int(p.id)
				if victim != target and p.alive and sim._native_attack_contains(target,victim,sim._distance(target, victim) <= sim._attack_reach(target, sim._equipment(target, "weapon"))):
					opts.append(sim._opt("compare_hit", -1, victim, key, key))
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				sim._open(ASK, source, opts, f)
		"lieren_take":
			opts = sim._zone_choices(target, false)
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				sim._open(ASK, source, opts, f)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var source := int(f.source)
	var target := int(f.target)
	var key := String(f.effect)
	match String(f.step):
		"offer", "consent":
			if op.action == "pass":
				sim._frames.pop_back()
			else:
				f.step = "first"
		"first":
			# Still in the source's hand, with no public card ID/event.
			if op.action=="compare_native_top":f.b5_left_top=true
			f.first = int(op.card)
			f.step = "second"
		"second":
			if sim._native_batch05():
				f.b11_second=int(op.card)
				if op.action=="compare_native_top":f.b5_right_top=true
				f.step="b11_compare_locked"
				_lock_and_reveal(sim,f)
			else:
				var left:=int(f.first)
				var right:=int(op.card)
				if f.get("b5_left_top",false):left=sim._pop_draw()
				if op.action=="compare_native_top":f.b5_right_top=true;right=sim._pop_draw()
				_resolve(sim,f,left,right)
		"quhu_hit":
			sim._frames.pop_back()
			sim._new_frame("damage", {"source": target, "target": int(op.target), "material": -1, "effect": key})
		"lieren_take":
			sim._frames.pop_back()
			sim._snatch_card(source, target, op, key)
		"take":
			sim._frames.pop_back()
			if sim._native_batch05():sim.Dong11.movement(sim,true)
			for id: int in f.hero_private:
				if op.action == "compare_gain":
					sim._gain_hand(actor, id)
				else:
					sim._to_discard(id)
			if sim._native_batch05():sim.Dong11.movement(sim,false)
			if op.action == "compare_gain":
				sim._emit("gain", {"actor": actor, "amount": f.hero_private.size(), "skill": key})


static func _lock_and_reveal(sim,f:Dictionary)->void:
	var a:=int(f.source);var t:=int(f.target);var left:=int(f.first);var right:=int(f.b11_second)
	if sim._native_batch05() and sim.Wang11.bets(sim,f,[a,t],[left,right]):return
	if f.get("b5_left_top",false):left=sim._pop_draw()
	if f.get("b5_right_top",false):right=sim._pop_draw()
	f.erase("b11_second");f.step="second"
	_resolve(sim,f,left,right)


static func public_result(sim, source: int, target: int, left: int, right: int, key: String, extra := {}, bonus := 0, capture: Variant = null) -> int:
	var lhs: Dictionary = sim._public_card(left)
	var rhs: Dictionary = sim._public_card(right)
	if sim._native_batch02_tactics():
		lhs = MouMartial.compare_face(sim, target, lhs)
		rhs = MouMartial.compare_face(sim, source, rhs)
	if sim._native_batch05():
		lhs=sim.Debate5.effective_rank(sim,source,lhs)
		rhs=sim.Debate5.effective_rank(sim,target,rhs)
		lhs=sim.Appraise8.effective_rank(sim,source,lhs)
		rhs=sim.Appraise8.effective_rank(sim,target,rhs)
	if bonus != 0:
		lhs.rank = mini(13, int(lhs.rank) + bonus)
	if capture is Dictionary:capture.b8_compare_rank=int(lhs.rank)
	var diff := int(lhs.rank) - int(rhs.rank)
	var winner := source if diff > 0 else (target if diff < 0 else -1)
	var event := {"actor": source, "target": target, "skill": key, "winner": winner, "cards": [lhs, rhs]}
	event.merge(extra)
	sim._emit("pindian", event)
	return winner


static func _resolve(sim, f: Dictionary, left: int, right: int) -> void:
	var source := int(f.source)
	var target := int(f.target)
	var key := String(f.effect)
	if sim._native_batch05() and key==sim.Council19.ZHUI:f.j19_right=right
	if sim._native_batch05() and key==sim.Contest4.JX:f.j18_compared_sha=String(sim._cards[left].type)=="sha"
	if f.get("b5_left_top",false) and sim._cards[left].suit!="heart":sim.Ledger.skill(sim,source,sim.Debate5.TIAN)
	if f.get("b5_right_top",false) and sim._cards[right].suit!="heart":sim.Ledger.skill(sim,target,sim.Debate5.TIAN)
	if sim._native_batch03() and f.has("b53_invoker"):
		sim._native_move_begin()
		var lion:bool=not f.get("b5_left_top",false) and sim._take(source,left,true)
		if not f.get("b5_right_top",false):sim._take(target, right, true)
		if sim._native_batch05():sim.Dong11.movement(sim,true)
		sim._to_discard(left)
		sim._to_discard(right)
		if sim._native_batch05():sim.Dong11.movement(sim,false)
		sim._native_move_end()
		var capture:Variant=null
		var extra_rank:=0
		if sim._native_batch05() and key in [sim.Appraise8.MING,sim.Appraise8.YA,sim.Mission8.CHU]:
			f.b8_left=left;f.b8_right=right;capture=f
			if key==sim.Mission8.CHU:extra_rank=sim.Mission8.bonus(sim,source)
		if sim._native_batch05():sim.Wang11.pay(sim,f)
		var resolved := public_result(sim,source,target,left,right,key,{"skill_owner":f.b53_invoker},extra_rank,capture)
		sim._frames.pop_back()
		if sim._native_batch05():sim.Wang11.won(sim,f,[resolved])
		sim._native_sp_compare_resolved(f, resolved)
		if lion:sim._heal(source,source,"baiyin")
		return
	if not f.get("b5_left_top",false):sim._take(source, left, true)
	if not f.get("b5_right_top",false):sim._take(target, right, true)
	sim._emit("skill", {"actor": target if key == "zhiba" else source, "skill": key})
	if sim._native_batch05():sim.Wang11.pay(sim,f)
	var winner := public_result(sim, source, target, left, right, key)
	if sim._native_batch05():sim.Wang11.won(sim,f,[winner])
	var diff := 1 if winner == source else (-1 if winner == target else 0)
	if sim._native_batch02_tactics() and key == MouMartial.XIAN:
		if sim._native_batch05():sim.Dong11.movement(sim,true)
		sim._to_discard(left)
		sim._to_discard(right)
		if sim._native_batch05():sim.Dong11.movement(sim,false)
		f.right = right
		f.step = "xian_claim"
		if winner == source:
			MouMartial.xian_won(sim, sim._frames[-2], target)
		return
	if key == "zhiba" and diff <= 0:
		f.hero_private = [left, right]
		f.step = "take"
		return
	if key == "jie_lieren" and diff <= 0:
		sim._gain_hand(source, right)
		sim._gain_hand(target, left)
		sim._emit("swap_pindian", {"actor": source, "target": target, "skill": key})
	else:
		if sim._native_batch05():sim.Dong11.movement(sim,true)
		sim._to_discard(left)
		sim._to_discard(right)
		if sim._native_batch05():sim.Dong11.movement(sim,false)
	match key:
		"tianyi":
			sim._hero_turn.tianyi = 1 if diff > 0 else -1
		"quhu":
			if diff > 0:
				f.step = "quhu_hit"
				return
			sim._frames.pop_back()
			sim._new_frame("damage", {"source": target, "target": source, "material": -1, "effect": key})
			return
		MouElite.LIE:
			if diff > 0:
				sim._frames[-2].b28_lieren_hit = target
		"lieren", "jie_lieren":
			if diff > 0:
				f.step = "lieren_take"
				return
	sim._frames.pop_back()
