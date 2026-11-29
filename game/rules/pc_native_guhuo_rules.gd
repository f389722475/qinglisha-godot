extends RefCounted
## PC 4.6.1.0 SpellData 81, 469, 470 and the feng GuHuo/XinGuHuo client
## choice stages. A facedown payment is a real card in a private frame, not
## a copied card, and never appears in anyone else's decision or log.

const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "pc_hero_guhuo"
const ASK := "pc_hero_guhuo_choice"
const BEGIN := "pc_hero_guhuo_begin"
const RESPONSE := "pc_hero_guhuo_reply"
const FORMS := ["sha", "tao", "jiu", "juedou", "guohe", "shunshou", "jiedao", "huogong",
	"tiesuo", "wuzhong", "nanman", "wanjian", "wugu", "taoyuan"]
const RESPONSES := ["sha", "shan", "tao", "jiu", "wuxie"]


static func skill(sim, actor: int) -> String:
	if not sim._native_v5() or not sim._present(actor):
		return ""
	if sim._has_skill(actor, "jie_guhuo") and sim._players[actor].get("v5_guhuo_turn", -1) != sim._turn:
		return "jie_guhuo"
	return "guhuo" if sim._has_skill(actor, "guhuo") else ""


static func hands(sim, actor: int, using_card := true) -> Array[int]:
	var held: Array[int] = sim._native_shared_cards(actor, sim._players[actor].hand.duplicate())
	return held.filter(func(id: int) -> bool: return sim._native_material_allowed(actor, id, using_card))


static func append_play(sim, options: Array[Dictionary], actor: int) -> void:
	var ability := skill(sim, actor)
	if ability.is_empty() or sim._native_no_more_uses(actor):
		return
	for id: int in hands(sim, actor):
		if not sim._play_options(actor, id, ability).is_empty():
			options.append(sim._opt(BEGIN, -1, -1, "", ability))
			return


static func append_response(sim, options: Array[Dictionary], actor: int, effect: String, target := -1, using_card := true) -> void:
	if effect not in RESPONSES:
		return
	var ability := skill(sim, actor)
	var palette: Array = sim._native_reply_colors(actor)
	if not ability.is_empty() and hands(sim, actor, using_card).any(func(id: int) -> bool: return sim._native_reply_materials(actor, [id], palette)):
		options.append(sim._opt(RESPONSE, -1, target, effect, ability))


static func begin(sim, actor: int, original: String, option: Dictionary) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": int(option.target), "effect": option.skill,
		"original": original, "declared": String(option.effective), "step": "choose_material",
		"approvers": [], "questioners": [], "hero_private": []})


static func _ask(sim, f: Dictionary, actor: int, options: Array[Dictionary]) -> void:
	sim._open(ASK, actor, options, f)
	sim._choice.bluff_stage = f.step
	if not String(f.declared).is_empty():
		sim._choice.declared = f.declared
		sim._choice.nature = f.get("nature", "")


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"choose_material":
			var palette: Array = sim._native_reply_colors(actor) if f.original != "play" else []
			for id: int in hands(sim, actor, not f.original in ["duel", "aoe_sha", "sp_respond"]):
				if (f.original != "play" and sim._native_reply_materials(actor, [id], palette)) \
						or (f.original == "play" and not sim._play_options(actor, id, f.effect).is_empty()):
					opts.append(sim._opt("bluff_pay", id, -1, f.declared, f.effect))
			opts.append(sim._opt("pass"))
			_ask(sim, f, actor, opts)
		"choose_form":
			var forms: Array[Dictionary] = sim._play_options(actor, int(f.proposed), f.effect)
			for form: Dictionary in forms:
				form.action = "bluff_declare"
				form.id = "bluff:" + String(form.id)
				opts.append(form)
			opts.append(sim._opt("pass"))
			_ask(sim, f, actor, opts)
		"reply_nature":
			for nature: String in ["", "fire", "thunder"]:
				var form: Dictionary = sim._opt("bluff_declare", int(f.proposed), int(f.target), "sha", f.effect)
				form.nature = nature
				form.id += ":" + nature
				opts.append(form)
			opts.append(sim._opt("pass"))
			_ask(sim, f, actor, opts)
		"ask_doubt":
			while not f.approvers.is_empty():
				var peer := int(f.approvers.pop_front())
				if not _can_question(sim, peer):
					continue
				_ask(sim, f, peer, [sim._opt("doubt", -1, actor, f.declared, f.effect), sim._opt("pass")])
				return
			_judge(sim, f)
		"consequence":
			if f.questioners.is_empty():
				_finish(sim, f)
				return
			var peer := int(f.questioners.pop_front())
			if not sim._present(peer):
				return
			if f.effect == "guhuo":
				if f.truth:
					CV.lose_hp(sim, peer, 1, f.effect)
				else:
					sim._draw(peer, 1)
			elif f.truth:
				Turn.add_skill(sim, peer, "chanyuan", f.effect)


static func _can_question(sim, peer: int) -> bool:
	return sim._present(peer) and not sim._has_skill(peer, "chanyuan") and not sim._frames.any(func(f: Dictionary) -> bool:
		return f.kind == "rescue" and int(f.target) == peer)


static func _declare(sim, f: Dictionary, chosen: Dictionary) -> void:
	var actor := int(f.source)
	var id := int(chosen.card)
	f.original_option = chosen.duplicate(true)
	f.original_option.action = "use" if f.original == "play" else (
		"use_sha" if f.original in ["collateral_sha", "blade_retry"] else "respond")
	f.declared = String(chosen.effective)
	f.nature = String(chosen.get("nature", ""))
	f.target = int(chosen.target)
	if f.effect == "jie_guhuo":
		sim._players[actor].v5_guhuo_turn = sim._turn
	sim._native_take_for_use(actor, id, false)
	f.hero_private.append(id)
	for offset in range(1, sim._seat_count):
		var seat: int = sim._seat_offset(actor, offset)
		if _can_question(sim, seat):
			f.approvers.append(seat)
	f.step = "ask_doubt"
	var event := {"actor": actor, "target": f.target, "skill": f.effect, "card": f.declared}
	if not String(f.nature).is_empty():
		event.nature = f.nature
	if chosen.has("targets"):
		event.targets = chosen.targets.duplicate()
	sim._emit("bluff_declared", event)


static func _judge(sim, f: Dictionary) -> void:
	f.contested = not f.questioners.is_empty()
	var actor := int(f.source)
	var id := int(f.hero_private[0])
	var face: Dictionary = Wu.face(sim, actor, id)
	f.truth = face.type == f.declared and (f.declared != "sha" or face.get("nature", "") == f.nature)
	f.accepted = (not f.contested or (f.truth and (f.effect == "jie_guhuo" or face.suit == "heart")))
	if f.contested:
		sim._emit("bluff_reveal", {"actor": actor, "skill": f.effect, "card": f.declared, "shown": face,
			"truth": f.truth, "accepted": f.accepted, "challengers": f.questioners.duplicate()})
	f.step = "consequence"


static func _finish(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var id := int(f.hero_private.pop_back())
	sim._frames.pop_back()
	if not f.accepted or not sim._present(actor):
		sim._to_discard(id)
		sim._emit("bluff_void", {"actor": actor, "skill": f.effect, "card": f.declared})
		if f.original == "blade_retry" and sim._present(actor):
			# The retry decision is outside the usual card frame re-open loop.
			sim._native_bluff_retry(actor, int(f.target))
		return
	sim._native_commit_bluff(actor, id, f)


static func apply(sim, actor: int, choice: Dictionary, f: Dictionary) -> void:
	var action := String(choice.action)
	match String(f.step):
		"choose_material":
			if action == "pass":
				sim._frames.pop_back()
			elif f.original == "play":
				f.proposed = int(choice.card)
				f.step = "choose_form"
			else:
				var paid := choice.duplicate()
				paid.effective = f.declared
				paid.target = f.target
				# A demand for a Slash accepts any of the three elemental forms.
				if f.declared == "sha":
					f.proposed = int(choice.card)
					f.step = "reply_nature"
				else:
					_declare(sim, f, paid)
		"choose_form":
			if action == "pass":
				f.step = "choose_material"
			else:
				_declare(sim, f, choice)
		"reply_nature":
			if action == "pass":
				f.step = "choose_material"
			else:
				_declare(sim, f, choice)
		"ask_doubt":
			if action == "doubt":
				f.questioners.append(actor)
				if f.effect == "jie_guhuo":
					f.approvers.clear()
