extends RefCounted
## Original PC Sun HanHua 588: SpellData 1060 / 907 / 908, complementing the physical card engine.
const Game := preload("res://rules/pc_native_chongxu_game.gd")
const Gear := preload("res://rules/military_equipment.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const CHONG := "sp_chongxu"
const MIAO := "sp_miaojian"
const LIAN := "sp_lianhua"
const Pindian := preload("res://rules/pc_native_pindian.gd")
const FRAME := "b87_sunhanhua"
const PLAY := "pc_native_sunhanhua_play"
const ASK := "pc_native_sunhanhua_choice"
const BOARD := "pc_native_chongxu_control"
const JUDGE := "pc_native_lianhua_judge"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _available(sim, seat: int, key: String) -> bool:
	return sim._has_skill(seat, key) and int(sim._hero_turn.get("b87_" + key, -1)) != _epoch(sim)


static func _level(sim, actor: int, key: String) -> int:
	return int(sim._players[actor].get("b87_" + key, 1))


static func project(sim, actor: int, state: Dictionary) -> void:
	if sim._has_skill(actor, MIAO) or sim._has_skill(actor, LIAN):
		state.sunhanhua_levels = {MIAO: _level(sim, actor, MIAO), LIAN: _level(sim, actor, LIAN)}


static func forms(sim, actor: int, id: int, variants: Array) -> void:
	if not _available(sim, actor, MIAO) or id not in Ledger.he(sim, actor):
		return
	var level := _level(sim, actor, MIAO)
	if level >= 3:
		return
	var kind := String(sim._cards[id].type)
	var cat := Recon.category(kind)
	if kind == "sha" or (level == 2 and cat == 0):
		variants.append(["sha", MIAO])
	elif cat == 1 or (level == 2 and cat == 2):
		variants.append(["wuzhong", MIAO])


static func virtual_options(sim, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	var w: String = sim._equipment(actor, "weapon")
	var quota: bool = (sim._sha_used >= sim._standard_sha_limit(actor, w) and w not in ["zhuge", "ma_yuanrong"]
			and not sim._native_unlimited_sha(actor) and not sim._native_shi_free_count(actor))
	if not sim._native_sha_forbidden(actor):
		# No physical suit or rank. Do not call paid-material helpers with card ID -1.
		var targets: Array[int] = []
		for seat: int in Ledger.seats(sim, actor, false):
			if (not quota or sim._native_sha_over_quota(actor, seat)) and (Wu.tianyi(sim, actor) or sim._sha_in_range(actor, seat, w)):
				targets.append(seat)
				opts.append(sim._sha_option("use", -1, seat, MIAO, actor))
		# Same no-material extra target allowances as physical Sha (no last-card halberd).
		if Wu.tianyi(sim, actor) or Pindian.extra_sha(sim, actor) > 0:
			for i in targets.size():
				for j in range(i + 1, targets.size()):
					var multi: Dictionary = sim._sha_option("use", -1, targets[i], MIAO, actor)
					multi.targets = [targets[i], targets[j]]
					multi.id += ":%d" % targets[j]
					opts.append(multi)
	opts.append(sim._opt("use", -1, actor, "wuzhong", MIAO))
	return opts.filter(func(op: Dictionary) -> bool: return sim._native_play_allowed(actor, op))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if _available(sim, actor, CHONG):
		opts.append(sim._opt(PLAY, -1, -1, CHONG, CHONG))
	if _available(sim, actor, MIAO) and _level(sim, actor, MIAO) >= 3:
		opts.append_array(virtual_options(sim, actor))


static func use_miao(sim, actor: int, target: int, id: int, effect: String, counted: bool, targets: Array) -> void:
	sim._hero_turn["b87_" + MIAO] = _epoch(sim)
	var cards := [] if id < 0 else [id]
	if effect == "sha":
		Gear.begin_sha(sim, actor, target, cards, MIAO, counted, targets, false, 0, "stab")
	else:
		sim._native_virtual_trick(actor, "wuzhong", [actor], cards, MIAO)


static func begin(sim, actor: int) -> void:
	sim._hero_turn["b87_" + CHONG] = _epoch(sim)
	Ledger.skill(sim, actor, CHONG)
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": CHONG, "step": "play_board", "points": 0})


static func input_option(f: Dictionary, value: String) -> Dictionary:
	if f.kind != FRAME or f.step != "play_board":
		return {}
	if value == String(f.skip_id):
		return {"action": "pass", "card": -1}
	var points := Game.score(value)
	return {} if points < 0 else {"action": "cx_score", "points": points, "card": -1}


static func on_target(sim, card: Dictionary, target: int) -> bool:
	if target == int(card.source) or not sim._present(target) or not sim._has_skill(target, LIAN):
		return false
	var occurrence := int(card.declare_index)
	var seen: Array = card.get("b87_lian_seen", [])
	if occurrence in seen:
		return false
	seen.append(occurrence)
	card.b87_lian_seen = seen
	sim._new_frame(FRAME, {"source": target, "target": int(card.source), "effect": LIAN, "step": "draw", "level": _level(sim, target, LIAN), "occurrence": occurrence, "card_frame": card})
	return true


static func _cancel(sim, f: Dictionary) -> void:
	var canceled: Array = f.card_frame.get("b87_lian_cancel", [])
	if f.occurrence not in canceled:
		canceled.append(f.occurrence)
		f.card_frame.b87_lian_cancel = canceled
		sim._emit("target_canceled", {"actor": int(f.source), "source": int(f.target), "target": int(f.source), "skill": LIAN, "effect": "sha"})


static func judged(sim, f: Dictionary, actor: int, id: int, taken: bool) -> void:
	if id >= 0:
		var face := Wu.face(sim, actor, id, true)
		sim._emit("judge", {"actor": actor, "effect": LIAN, "shown": face})
		if face.suit == "spade":
			_cancel(sim, f)
		if not taken:
			sim._to_discard(id, String(face.suit), true)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match f.step:
		"play_board":
			var skip: Dictionary = sim._opt("pass")
			f.skip_id = skip.id
			opts.append(skip)
			sim._open(BOARD, actor, opts, f)
			sim._choice.minigame = {"type": "chongxu", "skip_id": skip.id}
			sim._choice.decision_seconds = 28
			sim._choice.hint = "冲虚 · 集灵"
		"reward":
			if int(f.points) >= 3:
				for key: String in [MIAO, LIAN]:
					if _level(sim, actor, key) < 3 and sim._has_skill(actor, key):
						var op: Dictionary = sim._opt("cx_up", -1, actor, key, CHONG)
						op.label = "%s升至%d级（3分）" % ["妙剑" if key == MIAO else "莲华", _level(sim, actor, key) + 1]
						opts.append(op)
			if int(f.points) >= 2:
				var draw_op := Ledger.op(sim, f, "cx_draw")
				draw_op.label = "摸一张牌（2分）"
				opts.append(draw_op)
			if opts.is_empty():
				sim._frames.pop_back()
				return
			Ledger.ask(sim, f, actor, opts, true, ASK)
			sim._choice.hint = "冲虚 · 剩余%d分" % int(f.points)
		"draw":
			f.step = "lian_cost"
			Ledger.skill(sim, actor, LIAN)
			sim._draw(actor, 1)
		"lian_cost":
			f.step = "done"
			if int(f.level) == 2:
				sim._begin_variant_judge(actor, JUDGE)
			elif int(f.level) == 3:
				var source := int(f.target)
				if sim._present(source):
					for id: int in Ledger.he(sim, source):
						if AE.payable(sim, source, id) and sim._native_sp_discard_allowed(source, id):
							opts.append(sim._opt("cx_lian_pay", id, actor, "sha", LIAN))
				if opts.is_empty():
					_cancel(sim, f)
				else:
					Ledger.ask(sim, f, source, opts, true, ASK)
					sim._choice.hint = "莲华 · 弃置一张牌，否则此目标取消"
		_:
			sim._frames.pop_back()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match String(op.action):
		"cx_score":
			f.points = int(op.points)
			f.step = "reward"
			sim._emit("skill_result", {"actor": actor, "skill": CHONG, "score": f.points})
		"cx_up":
			var key := String(op.effective)
			f.points -= 3
			sim._players[actor]["b87_" + key] = _level(sim, actor, key) + 1
			sim._emit("skill_level", {"actor": actor, "skill": key, "level": _level(sim, actor, key)})
		"cx_draw":
			f.points -= 2
			sim._draw(actor, 1)
		"cx_lian_pay":
			sim._discard_held(actor, int(op.card), LIAN)
		_:
			if String(f.effect) == LIAN:
				_cancel(sim, f)
			sim._frames.pop_back()
