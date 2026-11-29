extends RefCounted
## ZhengJingNew, SpellData 954. Book targets and hand gains always move
## the original physical cards, not minigame sprite identifiers.
const Slice := preload("res://rules/pc_native_zhengjing_slice.gd")
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Phases := preload("res://rules/pc_native_mougong_phase_rules.gd")
const FRAME := "pc_native_zhengjing"
const PLAY := "pc_native_zhengjing_play"
const BOARD := "pc_native_zhengjing_slice_choice"
const ASK := "pc_native_zhengjing_choice"
const JING := "mobile_zhengjing"
const PILE := "zhengjing"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, JING) and sim._players[actor].get("b47_slice_epoch", -1) != _epoch(sim)
			and sim._deck.size() + sim._discard.size() > 0):
		opts.append(sim._opt(PLAY, -1, -1, JING, JING))


static func play(sim, actor: int) -> void:
	sim._players[actor].b47_slice_epoch = _epoch(sim)
	Ledger.skill(sim, actor, JING)
	# The original online server sends (cardId,maxCount). For an offline
	# game use its five-group, four-copies trial envelope with live deck IDs.
	var ids: Array[int] = []
	for i in 5:
		var id: int = sim._pop_draw()
		if id < 0:
			break
		ids.append(id)
	if ids.is_empty():
		return
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": JING, "step": "slice",
		"hero_private": ids, "seed": sim._rng.pick(2147483646) + 1})


static func input_option(f: Dictionary, value: String) -> Dictionary:
	if f.kind != FRAME or f.step != "slice":
		return {}
	var result := Slice.resolve(int(f.seed), f.hero_private.size(), value)
	return {} if result.is_empty() else {"action": "slice_resolve", "card": -1, "result": result}


static func _op(sim, f: Dictionary, action: String, target := -1, id := -1) -> Dictionary:
	return sim._opt(action, id, target, JING, JING)


static func _ask(sim, f: Dictionary, opts: Array[Dictionary], hint: String) -> void:
	sim._open(ASK, int(f.source), opts, f)
	sim._choice.hint = hint
	sim._choice.stage = f.step


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match f.step:
		"slice":
			opts.append(_op(sim, f, "slice_input"))
			sim._open(BOARD, actor, opts, f)
			sim._choice.stage = f.step
			sim._choice.hint = "整经 · 滑动切书，集齐四卷获得该牌，避开爆竹"
			var books: Array[Dictionary] = []
			for id: int in f.hero_private:
				books.append(sim._public_card(id))
			sim._choice.minigame = {"type": "zhengjing", "seed": int(f.seed), "books": books}
		"assign":
			for id: int in f.hero_private:
				var op := _op(sim, f, "book_toggle", -1, id)
				var face: Dictionary = sim._public_card(id)
				var caption := "%s%s 【%s】" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]
				op.label = ("已选为经 " if id in f.chosen else "置为经 ") + caption
				op.direct_material = true
				opts.append(op)
			if not f.chosen.is_empty():
				var done := _op(sim, f, "book_targets")
				done.label = "确定将 %d 张牌置为“经”" % f.chosen.size()
				opts.append(done)
			_ask(sim, f, opts, "整经 · 选择至少一张作为“经”，其余收入手牌")
		"target":
			for peer: int in Ledger.seats(sim, actor):
				opts.append(_op(sim, f, "choose_peer", peer))
			var back := _op(sim, f, "book_back")
			back.label = "返回选牌"
			opts.append(back)
			_ask(sim, f, opts, "整经 · 选择一名角色放置“经”")


static func _assign(sim, actor: int, target: int, f: Dictionary) -> void:
	var target_pile := Ledger.pile(sim, target, PILE)
	var received: Array[int] = []
	var sealed: Array[int] = []
	for id: int in f.hero_private:
		if id in f.chosen:
			sealed.append(id)
			target_pile.append(id)
		else:
			received.append(id)
	f.hero_private.clear()
	sim._frames.pop_back()
	Ledger._assign(sim, target, PILE, target_pile)
	Ledger.pile_changed(sim, false)
	var public: Array[Dictionary] = []
	for id: int in sealed:
		public.append(sim._public_card(id))
	sim._emit("general_store", {"actor": target, "source": actor, "pile": PILE,
		"amount": sealed.size(), "materials": public, "skill": JING})
	sim._gain_hand_many(actor, received, JING)


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var pile := Ledger.pile(sim, actor, PILE)
	if pile.is_empty():
		return false
	var material: Array[int] = []
	material.assign(pile)
	pile.clear()
	Ledger.skill(sim, actor, JING)
	Ledger.pile_changed(sim, true)
	sim._gain_hand_many(actor, material, JING)
	Phases._add_skips(sim, ["judge", "draw"], JING)
	return true


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match f.step:
		"slice":
			var result: Dictionary = op.result
			var original: Array = f.hero_private
			var earned: Array[int] = []
			for i in range(original.size() - 1, -1, -1):
				if i not in result.groups:
					sim._deck.push_front(int(original[i]))
			for group: int in result.groups:
				earned.append(int(original[group]))
			f.hero_private = earned
			sim._emit("minigame_result", {"actor": actor, "skill": JING, "score": earned.size(),
				"finish": result.finish, "ticks": result.ticks})
			if earned.is_empty():
				sim._frames.pop_back()
			else:
				f.chosen = []
				f.step = "assign"
		"assign":
			if op.action == "book_targets":
				f.step = "target"
			elif int(op.card) in f.chosen:
				f.chosen.erase(int(op.card))
			else:
				f.chosen.append(int(op.card))
		"target":
			if op.action == "book_back":
				f.step = "assign"
			else:
				_assign(sim, actor, int(op.target), f)
