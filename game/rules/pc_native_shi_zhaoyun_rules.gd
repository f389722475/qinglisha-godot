extends RefCounted
## PC 4.6.1.0: 武翊 1673 / 摧锋 1674. Source indices in ShiWuYi.lua:
## effect 2 is the range exemption (three names), effect 3 the quota (two).
## A played-out Sha and a Sha use are explicitly not interchangeable.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_native_shi_zhaoyun"
const ASK := "pc_native_shi_zhaoyun_choice"
const WU := "shi_wuyi"
const CUI := "shi_cuifeng"
const CUI_ROUND_CAP := 2
const BASIC := ["sha", "shan", "tao", "jiu"]
const LIMIT_BATCH := "b9_wuyi_limit_batch"


static func observe(sim, kind: String, ev: Dictionary) -> void:
	if kind not in ["use", "respond"]:
		return
	var effect := String(ev.get("card", ""))
	if kind == "respond" and effect == "sha":
		sim._hero_turn.b9_sha_plays = int(sim._hero_turn.get("b9_sha_plays", 0)) + 1
	if not ev.get("native_hand", false) or effect not in BASIC:
		return
	var actor := int(ev.actor)
	if not sim._has_skill(actor, WU):
		return
	var p: Dictionary = sim._players[actor]
	var names: Array = p.get("b9_wu_names", [])
	if not names.has(effect):
		names.append(effect)
		p.b9_wu_names = names
		sim._emit("skill_progress", {"actor": actor, "skill": WU, "amount": names.size(), "card": effect})


static func names(sim, actor: int) -> int:
	return sim._players[actor].get("b9_wu_names", []).size()


static func has_native_presentation(sim, actor: int) -> bool:
	# ShiWuYi.lua:431–437: these authored assets belong to character 925,
	# not to temporary copies of 1673.
	return sim._present(actor) and sim._players[actor].hero == Heroes.key(925) and sim._has_skill(actor, WU)


static func unlimited(sim, actor: int) -> bool:
	return names(sim, actor) >= 2 and sim._has_skill(actor, WU)


static func ranged(sim, actor: int) -> bool:
	return names(sim, actor) >= 3 and sim._has_skill(actor, WU)


static func _ready(sim, actor: int) -> bool:
	return (sim._present(actor) and names(sim, actor) > 0 and sim._has_skill(actor, WU)
		and sim._players[actor].get("b9_wu_spent", -1) != sim._round)


# Effective CardsExtype/ModeCfg keep the same three Sha faces in group 1 (military).
const SHA_FORMS := ["", "fire", "thunder"]


static func _virtual_options(sim, action: String, effect: String, target: int, opts: Array[Dictionary]) -> void:
	for nature: String in SHA_FORMS if effect == "sha" else [""]:
		var op: Dictionary = sim._opt(action, -1, target, effect, WU)
		op.pc_wuyi = true
		if not nature.is_empty():
			op.nature = nature
			op.id += ":" + nature
		opts.append(op)


static func append_reply(sim, actor: int, effect: String, opts: Array[Dictionary], using_card: bool) -> void:
	if effect not in ["sha", "shan"] or not _ready(sim, actor) or (effect == "sha" and sim._native_sha_forbidden(actor)):
		return
	if not sim._native_079_skill_cast_rules():
		opts.append(sim._opt("respond", -1, -1, effect, WU))
	elif using_card and not sim._native_no_more_uses(actor):
		# ShiWuYi:157–180 requires USETYPE_USE, never USETYPE_PLAY (duel/AOE).
		_virtual_options(sim, "respond", effect, -1, opts)


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not _ready(sim, actor) or sim._native_sha_forbidden(actor):
		return
	var weapon: String = sim._equipment(actor, "weapon")
	for peer: int in Ledger.seats(sim, actor, false):
		if sim._native_free_sha(actor, peer, weapon) and sim._sha_in_range(actor, peer, weapon):
			if sim._native_079_skill_cast_rules():
				_virtual_options(sim, "use", "sha", peer, opts)
			else:
				opts.append(sim._opt("use", -1, peer, "sha", WU))


static func spend(sim, actor: int) -> void:
	sim._players[actor].b9_wu_spent = sim._round


# GameTableController:8685-8692 fixes TYPE_DISCARD.cardCnt on entry;
# 3621-3627 collects selectedCards into discards. The fixed-four draw is
# a consequence of that loss, not a new hand-limit request for every draw.
static func prepare_limit_options(sim, excess: int, options: Array[Dictionary]) -> void:
	if not sim._hero_turn.has(LIMIT_BATCH):
		sim._hero_turn[LIMIT_BATCH] = {"count": mini(excess, options.size()), "picked": []}
	var batch: Dictionary = sim._hero_turn[LIMIT_BATCH]
	for i in range(options.size() - 1, -1, -1):
		if options[i].card in batch.picked:
			options.remove_at(i)


static func limit_paid(sim) -> bool:
	if not sim._hero_turn.has(LIMIT_BATCH):
		return false
	var batch: Dictionary = sim._hero_turn[LIMIT_BATCH]
	return batch.picked.size() >= int(batch.count)


static func take_limit_card(sim, actor: int, id: int) -> void:
	var batch: Dictionary = sim._hero_turn[LIMIT_BATCH]
	batch.picked.append(id)
	if limit_paid(sim):
		for selected: int in batch.picked:
			if selected in sim._players[actor].hand:
				sim._discard_held(actor, selected, "limit")


static func respond(sim, actor: int, target: int, effect: String) -> void:
	spend(sim, actor)
	var cue := {"actor": actor, "skill": WU}
	if effect == "shan" and sim._native_079_skill_cast_rules():
		cue.pc_wuyi_cast = {"effect": "shan", "nature": ""}
	sim._emit("skill", cue)
	sim._emit("respond", {"actor": actor, "target": target, "card": effect,
		"materials": [], "virtual": true, "skill_form": WU})


static func normalize(sim) -> bool:
	if sim._hero_turn.get("turn", -1) != sim._turn or (not sim._frames.is_empty() and sim._frames.back().kind == FRAME):
		return false
	for actor: int in Ledger.seats(sim, sim._active):
		if names(sim, actor) < 4 or not sim._has_skill(actor, WU):
			continue
		var hand: Array = sim._players[actor].hand
		if hand.size() < 4 and (not sim._deck.is_empty() or not sim._discard.is_empty()):
			Ledger.skill(sim, actor, WU)
			sim._draw(actor, 4 - hand.size())
			return true
		if hand.size() > 4:
			sim._new_frame(FRAME, {"source": actor, "target": actor, "effect": WU, "step": "wu_fix"})
			return true
	return false


static func _cui_count(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	return int(p.get("b9_cui_count", 0)) if p.get("b9_cui_round", -1) == sim._round else 0


static func cui_remaining(sim, actor: int) -> int:
	return maxi(0, CUI_ROUND_CAP - _cui_count(sim, actor))


static func turn_end(sim, active: int) -> bool:
	if not sim._present(active) or sim._hero_turn.get("turned_skip", false):
		return false
	for actor: int in Ledger.seats(sim, active, false):
		var key := "%s:%d" % [CUI, actor]
		if (sim._has_skill(actor, CUI) and cui_remaining(sim, actor) > 0 and not sim._hero_turn.asked.has(key)
			and not sim._native_no_more_uses(actor) and not sim._native_blocked_target(active, "juedou")
			and sim._native_target_allowed(actor, active, "juedou")):
			sim._hero_turn.asked[key] = true
			sim._new_frame(FRAME, {"source": actor, "target": active, "effect": CUI, "step": "cui_offer",
				"bonus": int(sim._hero_turn.get("b9_sha_plays", 0))})
			return true
	return false


static func is_fix(d: Dictionary) -> bool:
	return d.get("kind") == ASK and d.get("stage") == "wu_fix" and d.get("effect") == WU


static func forced_material(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("kind") != FRAME or f.get("step") != "wu_fix" or not is_fix(d):
		return {}
	var count := int(d.get("amount", 0))
	if count < 1:
		return {}
	var spec := MaterialEdit.make(MaterialEdit.cards(d, "discard"), count, count)
	if not spec.is_empty():
		spec.can_cancel = false
		spec.hint = "你已触发【武翊】，请弃置手牌至4张"
	return spec


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	if f.step == "wu_fix":
		if sim._players[actor].hand.size() <= 4:
			sim._frames.pop_back()
			return
		for id: int in sim._players[actor].hand:
			opts.append(Ledger.op(sim, f, "discard", id, actor))
		Ledger.ask(sim, f, actor, opts, false, ASK)
		sim._choice.amount = sim._players[actor].hand.size() - 4
	elif f.step == "cui_offer":
		var op := Ledger.op(sim, f, "invoke", -1, int(f.target))
		op.amount = int(f.bonus)
		opts.append(op)
		Ledger.ask(sim, f, actor, opts, true, ASK)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if f.step == "wu_fix":
		if op.action == MaterialEdit.COMMIT:
			# One checked confirmation containing the exact physical hand IDs.
			# Keep the normal loss/discard hooks for each card.
			for id: int in op.materials:
				if id in sim._players[actor].hand:
					sim._discard_held(actor, id, WU)
		else:
			sim._discard_held(actor, int(op.card), WU) # Previously recorded rulesets.
		return
	sim._frames.pop_back()
	if op.action == "invoke":
		var p: Dictionary = sim._players[actor]
		p.b9_cui_count = _cui_count(sim, actor) + 1
		p.b9_cui_round = sim._round
		sim._native_virtual_trick(actor, "juedou", [int(f.target)], [], CUI, -1, int(f.bonus))
