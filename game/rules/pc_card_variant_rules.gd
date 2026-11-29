extends RefCounted
## Opt-in card rules. All continuation frames and physical cards stay in MatchKernel.

const V := preload("res://content/pc_card_variants.gd")
const BOOK_DURABILITY := 3
const DECISIONS := ["cv_fangtian", "cv_crown", "cv_armor", "cv_halberd_hit", "cv_clash"]
const CARD_STEPS := ["cv_clash_round", "cv_clash_answer", "cv_clash_damage"]


static func project_player(sim, seat: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[seat]
	if sim._variant == V.TREASURES:
		state.hand_limit = int(p.hp) + int(p.get("cv_seal_bonus", 0))
		state.seal_hand_bonus = int(p.get("cv_seal_bonus", 0))
	if sim._variant in [V.TREASURES, V.HULAO] and sim._equipment(seat, "treasure") == "pc_qingnangshu":
		state.book_durability = int(sim._cards[int(p.treasure)].get("cv_durability", BOOK_DURABILITY))
	if sim._variant == V.MIAOHUI:
		state.miaohui = {"bonus_draw": int(p.get("pc_jinshangtianhua", 0)),
			"hp_loss": int(p.get("pc_luojingxiashi", 0))}


static func add_trick_options(sim, result: Array[Dictionary], actor: int, id: int, effect: String) -> void:
	for target in range(sim._seat_count):
		if sim._present(target) and (effect != "pc_zhenqianjiaofeng" or not V.same_camp(actor, target)):
			result.append(sim._opt("use", id, target, effect))


static func prepare(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if not p.alive:
		return
	match sim._equipment(actor, "treasure"):
		"pc_qingnangshu":
			# Durability lives on the physical card, not on the current wearer.
			var id := int(p.treasure)
			var physical: Dictionary = sim._cards[id]
			var left := int(physical.get("cv_durability", BOOK_DURABILITY)) - 1
			physical.cv_durability = left
			sim._emit("skill", {"actor": actor, "skill": "pc_qingnangshu"})
			p.max_hp += 1
			sim._emit("max_hp", {"actor": actor, "target": actor, "amount": 1, "card": "pc_qingnangshu"})
			sim._heal(actor, actor, "pc_qingnangshu")
			if left == 0:
				sim._take(actor, id, true)
				sim._removed.append(id)
				sim._settle_shown_material(id, &"removed")
				sim._emit("card_destroyed", {"actor": actor, "card": "pc_qingnangshu", "shown": sim._public_card(id)})
		"pc_shufazijinguan":
			var opts: Array[Dictionary] = []
			for seat in range(sim._seat_count):
				if seat != actor and sim._present(seat):
					opts.append(sim._opt("strike", -1, seat, "pc_shufazijinguan", "pc_shufazijinguan"))
			if not opts.is_empty():
				opts.append(sim._opt("pass"))
				var ctx := {"source": actor, "effect": "pc_shufazijinguan"}
				sim._new_frame("cv_crown", ctx)
				sim._open("cv_crown", actor, opts, ctx)


static func discard_begin(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if not p.alive or sim._equipment(actor, "treasure") != "pc_chuanguoyuxi":
		return
	sim._emit("skill", {"actor": actor, "skill": "pc_chuanguoyuxi"})
	sim._draw(actor, 1)
	p.cv_seal_bonus = int(p.get("cv_seal_bonus", 0)) + 2
	sim._emit("hand_limit_changed", {"actor": actor, "amount": 2, "card": "pc_chuanguoyuxi"})
	if actor != sim._lord:
		lose_hp(sim, actor, 1, "pc_chuanguoyuxi")


static func lose_hp(sim, target: int, amount: int, effect: String) -> void:
	sim._players[target].hp -= amount
	sim._emit("hp_loss", {"actor": target, "target": target, "amount": amount, "card": effect})
	sim._native_stage_hp_loss(target, amount)
	if int(sim._players[target].hp) <= 0:
		sim._emit("dying", {"actor": target, "source": -1})
		sim._new_frame("rescue", {"source": -1, "target": target, "cursor": 0, "origin": sim._active})


static func after_gain(sim, actor: int, count: int) -> void:
	if sim._variant != V.MIAOHUI or count <= 0:
		return
	var p: Dictionary = sim._players[actor]
	var marks := int(p.get("pc_jinshangtianhua", 0))
	if marks <= 0:
		return
	# Consume the stack before bonus cards enter the same gain path.
	p.erase("pc_jinshangtianhua")
	var extra := mini(count, 5) * marks
	sim._emit("cv_mark_consumed", {"actor": actor, "card": "pc_jinshangtianhua", "stacks": marks, "amount": extra})
	sim._draw(actor, extra)


static func resolve_trick(sim, f: Dictionary) -> void:
	if f.effect == "pc_zhenqianjiaofeng":
		f.cv_primary = int(f.target)
		f.cv_opposing = int(f.source)
		f.cv_contributors = []
		f.step = "cv_clash_round"
	else:
		var p: Dictionary = sim._players[int(f.target)]
		p[f.effect] = int(p.get(f.effect, 0)) + 1
		sim._emit("cv_mark_added", {"actor": int(f.source), "target": int(f.target), "card": f.effect, "stacks": p[f.effect]})
		f.step = "finish"


static func offer_fangtian(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var targets: Array[int] = []
	for offset in range(1, sim._seat_count):
		var seat: int = (actor + offset) % sim._seat_count
		if not f.sha_targets.has(seat) and sim._sha_in_range(actor, seat, "fangtian"):
			targets.append(seat)
	if targets.is_empty():
		return
	var opts: Array[Dictionary] = []
	for i in targets.size():
		var alone: Dictionary = sim._opt("add", -1, targets[i], "sha", "fangtian")
		alone.targets = [targets[i]]
		opts.append(alone)
		for j in range(i + 1, targets.size()):
			var pair := alone.duplicate()
			pair.targets = [targets[i], targets[j]]
			pair.id += ":%d" % targets[j]
			opts.append(pair)
	opts.append(sim._opt("pass"))
	sim._open("cv_fangtian", actor, opts, f)


static func offer_armor(sim, f: Dictionary, sole: bool) -> bool:
	var target := int(f.target)
	if (sim._variant != V.HULAO or not sole or target == int(f.source) or not sim._present(target)
			or f.get("cv_armor_seen", false) or f.get("ignore_armor", false)
			or sim._effect_armor(target) != "pc_linglongshimandai"):
		return false
	f.cv_armor_seen = true
	var opts: Array[Dictionary] = [sim._opt("invoke", -1, target, f.effect, "pc_linglongshimandai"), sim._opt("pass")]
	sim._open("cv_armor", target, opts, f)
	return true


static func armor_judged(sim, f: Dictionary, target: int, face: int) -> void:
	var judged: Dictionary = sim._public_card(face)
	var heart: bool = judged.get("suit") == "heart"
	if face >= 0:
		sim._discard.append(face)
		sim._settle_shown_material(face, &"discard")
	sim._emit("judge_result", {"actor": target, "target": target, "card": "pc_linglongshimandai", "shown": judged, "success": heart})
	if heart:
		sim._emit("card_ineffective", {"actor": int(f.source), "target": target, "card": f.effect, "skill": "pc_linglongshimandai"})
		f.step = sim._after_card_target(f)


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var target := int(f.target)
	if sim._variant == V.MIAOHUI and sim._present(target):
		var p: Dictionary = sim._players[target]
		var count := int(p.get("pc_luojingxiashi", 0))
		if count > 0:
			p.erase("pc_luojingxiashi")
			lose_hp(sim, target, int(f.get("amount", 1)) * count, "pc_luojingxiashi")
			return true
	if (sim._variant == V.HULAO and f.get("direct_sha", false) and not f.has("chain_from")
			and actor >= 0 and sim._present(actor) and sim._equipment(actor, "weapon") == "pc_wushuangfangtianji"):
		var opts: Array[Dictionary] = [sim._opt("draw", -1, actor, "pc_wushuangfangtianji")]
		if sim._present(target):
			opts.append_array(sim._zone_choices(target, true))
		opts.append(sim._opt("pass"))
		sim._open("cv_halberd_hit", actor, opts, f)
		return true
	return false


static func clash_step(sim, f: Dictionary) -> void:
	var principal := int(f.cv_primary)
	var opponent := int(f.cv_opposing)
	match f.step:
		"cv_clash_round":
			if not sim._present(principal) or not sim._present(opponent):
				f.step = "finish"
				return
			var helpers: Array[int] = []
			for offset in range(1, sim._seat_count):
				var seat: int = (principal + offset) % sim._seat_count
				if sim._present(seat) and V.same_camp(principal, seat):
					helpers.append(seat)
			f.cv_remaining = helpers.size() + 1
			helpers.append(principal)
			f.cv_responders = helpers
			f.cv_index = 0
			f.step = "cv_clash_answer"
			sim._emit("cv_clash_round", {"actor": principal, "target": opponent, "required": int(f.cv_remaining), "card": f.effect})
		"cv_clash_answer":
			if int(f.cv_remaining) == 0:
				f.cv_primary = opponent
				f.cv_opposing = principal
				f.step = "cv_clash_round"
				return
			if int(f.cv_index) == f.cv_responders.size():
				var winners: Array[int] = []
				for seat: int in f.cv_contributors:
					if V.same_camp(opponent, seat):
						winners.append(seat)
				f.cv_dealers = winners
				f.cv_index = 0
				f.step = "cv_clash_damage"
				return
			var seat := int(f.cv_responders[int(f.cv_index)])
			var opts: Array[Dictionary] = sim._responses(seat, "sha") if sim._present(seat) else []
			if opts.is_empty():
				f.cv_index += 1
				return
			opts.append(sim._opt("pass"))
			sim._open("cv_clash", seat, opts, {"source": opponent, "target": principal, "effect": f.effect})
			sim._choice.remaining_sha = int(f.cv_remaining)
		"cv_clash_damage":
			if not sim._present(principal) or int(f.cv_index) >= f.cv_dealers.size():
				f.step = "finish"
				return
			var dealer := int(f.cv_dealers[int(f.cv_index)])
			f.cv_index += 1
			sim._new_frame("damage", {"source": dealer, "target": principal, "material": f.material, "effect": f.effect})


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	var accept: bool = op.action != "pass"
	match kind:
		"cv_fangtian":
			if accept:
				if not f.sha_targets.has(sim._lord) and op.targets.has(sim._lord):
					sim._players[actor].threat += 1
				f.sha_targets.append_array(op.targets)
				sim._emit("skill", {"actor": actor, "skill": "fangtian"})
				sim._emit("targets_added", {"actor": actor, "card": "sha", "skill": "fangtian", "targets": op.targets})
		"cv_crown":
			sim._frames.pop_back()
			if accept:
				sim._emit("skill", {"actor": actor, "skill": "pc_shufazijinguan"})
				sim._new_frame("damage", {"source": actor, "target": int(op.target), "material": -1, "effect": "pc_shufazijinguan"})
		"cv_armor":
			if accept:
				sim._emit("skill", {"actor": actor, "skill": "pc_linglongshimandai"})
				sim._begin_variant_judge(actor, "pc_linglongshimandai")
		"cv_halberd_hit":
			if accept:
				sim._emit("skill", {"actor": actor, "skill": "pc_wushuangfangtianji"})
				if op.action == "draw":
					sim._draw(actor, 1)
				else:
					sim._remove_zone_card(int(f.target), op, "pc_wushuangfangtianji")
			sim._complete_damage(f)
		"cv_clash":
			if accept:
				sim._respond_option(actor, op, int(f.cv_opposing), false, "sha")
				if not f.cv_contributors.has(actor):
					f.cv_contributors.append(actor)
				f.cv_remaining -= 1
			# Helpers supply one; the principal may supply the whole remainder.
			if not accept or actor != int(f.cv_primary):
				f.cv_index += 1
