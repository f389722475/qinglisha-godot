extends RefCounted
## Mode 47 combat and pile rules shared by the standard Wu roster.
## Decisions attach to a real card or damage frame; observations never decide damage.
const D := preload("res://content/pc_country_practice.gd")
const C := preload("res://content/identity_catalog.gd")
const Shu := preload("res://rules/pc_country_shu_battle.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "wu_battle"
const DECISIONS := ["wu_qianxun", "wu_dushi", "wu_duanbing", "wu_buqu", "wu_hongyan",
	"wu_tianxiang_pay", "wu_tianxiang_peer", "wu_tianxiang_effect"]


static func enabled(sim) -> bool:
	return D.has_wu(sim._practice_ruleset)


static func suit(sim, seat: int, id: int, allow_unrevealed := false, judgment := false) -> String:
	var print_suit: String = sim._cards[id].suit
	if sim._native_batch02_board():
		if judgment:
			var override: String = sim._native_judgment_override(id)
			if not override.is_empty():
				return override
		if print_suit == "spade" and sim._has_skill(seat, "jie_hongyan") and (judgment or sim._native_is_real_use_hand(seat, id)):
			return "heart"
	if (print_suit == "spade" and sim._native_v3() and sim._has_skill(seat, "hongyan")
			and (judgment or sim._native_is_real_use_hand(seat, id))):
		return "heart"
	if print_suit == "spade" and enabled(sim) and sim._has_skill(seat, "hongyan") and (allow_unrevealed or Shu.known(sim, seat, "hongyan")):
		return "heart"
	return print_suit


## Merely looking at or showing a hand card is not one of #1200's four
## hand operations. Other rulesets and the distinct #1199 keep their own faces.
static func revealed_face(sim,actor:int,id:int)->Dictionary:
	if sim._native_condition_hero_rules() and sim._has_skill(actor,"hongyan"):
		return sim._public_card(id)
	return face(sim,actor,id)


static func face(sim, actor: int, id: int, judgment := false) -> Dictionary:
	var printed: Dictionary = sim._public_card(id)
	if (enabled(sim) or sim._native_v3()) and not printed.is_empty():
		var effective := suit(sim, actor, id, false, judgment)
		if effective != printed.suit:
			printed.printed_suit = printed.suit
			printed.suit = effective
		if judgment and sim._native_batch03():
			var rank: int = sim._native_judgment_rank(id)
			if rank > 0 and rank != int(printed.rank):
				printed.printed_rank = int(printed.rank)
				printed.rank = rank
	return printed


static func _open(sim, kind: String, seat: int, opts: Array[Dictionary], f: Dictionary, optional := true) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open(kind, seat, opts, f)


static func _invoke(sim, skill: String) -> Dictionary:
	return sim._opt("invoke", -1, -1, skill, skill)


static func _new(sim, step: String, actor: int, skill: String, fields: Dictionary = {}) -> void:
	var f := {"source": actor, "target": -1, "step": step, "effect": skill}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _owned_pile(sim, actor: int, pile: String) -> Array:
	return sim._players[actor].get(pile, [])


static func offer_hongyan(sim, f: Dictionary, actor: int, id: int) -> bool:
	if f.get("wu_hongyan_seen", false) or sim._cards[id].suit != "spade" or not sim._has_skill(actor, "hongyan") or Shu.known(sim, actor, "hongyan"):
		return false
	f.wu_hongyan_seen = true
	_open(sim, "wu_hongyan", actor, [_invoke(sim, "hongyan")], f)
	sim._choice.shown = sim._public_card(id)
	return true


static func qianxun_target(sim, f: Dictionary) -> int:
	var id := int(f.material)
	var actor := int(f.source)
	var eligible_kind: String = C.definition(f.effect).get("kind", "")
	var targets: Array = f.get("targets", [int(f.target)])
	if f.get("wu_qian_checked", false) or eligible_kind not in ["trick", "delayed"] or targets.size() != 1 or not sim._ordering.has(id):
		return -1
	var peer := int(targets[0])
	if peer == actor or not sim._has_skill(peer, "qianxun") or _owned_pile(sim, peer, "wu_jie").size() >= 3:
		return -1
	return peer


static func offer_qianxun(sim, f: Dictionary) -> bool:
	var peer := qianxun_target(sim, f)
	if peer < 0:
		return false
	f.wu_qian_checked = true
	if Shu.known(sim, peer, "qianxun"):
		_capture_jie(sim, f, peer)
	else:
		_open(sim, "wu_qianxun", peer, [_invoke(sim, "qianxun")], f)
	return true


static func _capture_jie(sim, f: Dictionary, actor: int) -> void:
	var id := int(f.material)
	sim._practice_trigger(actor, "qianxun")
	sim._ordering.erase(id)
	var marks: Array = sim._players[actor].get("wu_jie", [])
	marks.append(id)
	sim._players[actor].wu_jie = marks
	sim._settle_shown_material(id, &"take", actor)
	sim._emit("wu_pile_add", {"actor": actor, "skill": "qianxun", "shown": sim._public_card(id), "amount": marks.size()})
	sim._emit("card_ineffective", {"actor": f.source, "target": actor, "card": f.effect, "skill": "qianxun"})
	f.step = "finish"


static func append_conversion(sim, variants: Array, actor: int, id: int) -> void:
	if (not sim._wu.turn.get("dushi", false) and sim._has_skill(actor, "dushi") and sim._players[actor].hand.has(id)
			and C.is_red(suit(sim, actor, id)) and sim._cards[id].type != "gz_yiyi"):
		variants.append(["gz_yiyi", "dushi"])


static func _dushi_targets(sim, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	var weapon: String = sim._equipment(actor, "weapon")
	var can_sha: bool = sim._sha_used < sim._standard_sha_limit(actor, weapon) or sim._has_skill(actor, "paoxiao") or weapon == "zhuge"
	for peer in sim._seat_count:
		if not sim._present(peer):
			continue
		if can_sha and sim._sha_in_range(actor, peer, weapon):
			var op: Dictionary = sim._opt("wu_basic", -1, peer, "sha", "dushi")
			op.nature = "fire"
			opts.append(op)
		if not sim._players[peer].hand.is_empty():
			opts.append(sim._opt("wu_basic", -1, peer, "huogong", "dushi"))
	return opts


static func append_play(sim, opts: Array[Dictionary], actor: int) -> void:
	if (not sim._wu.turn.get("dushi", false) and sim._has_skill(actor, "dushi") and _owned_pile(sim, actor, "wu_jie").size() >= 3
			and not _dushi_targets(sim, actor).is_empty()):
		opts.append(sim._opt("wu_dushi_fire", -1, -1, "dushi", "dushi"))


static func start_dushi(sim, actor: int) -> void:
	_new(sim, "dushi", actor, "dushi")


static func no_sha(sim, actor: int) -> bool:
	return enabled(sim) and actor == sim._active and sim._phase == "play" and int(sim._wu.turn.get("tianyi_result", 0)) < 0


static func tianyi(sim, actor: int) -> bool:
	return enabled(sim) and actor == sim._active and sim._phase == "play" and int(sim._wu.turn.get("tianyi_result", 0)) > 0


static func distance_one(sim, actor: int, peer: int) -> bool:
	return enabled(sim) and actor == sim._active and int(sim._wu.turn.get("fenxun", -1)) == peer


static func offer_duanbing(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if f.get("wu_duanbing_seen", false) or not sim._has_skill(actor, "duanbing"):
		return false
	f.wu_duanbing_seen = true
	var opts: Array[Dictionary] = []
	for peer in sim._seat_count:
		if peer == actor or peer in f.sha_targets or not sim._present(peer) or sim._distance(actor, peer) != 1:
			continue
		if sim._players[peer].hand.is_empty() and sim._has_skill(peer, "kongcheng") and Shu.known(sim, peer, "kongcheng"):
			continue
		opts.append(sim._opt("wu_target", -1, peer, "duanbing", "duanbing"))
	if opts.is_empty():
		return false
	_open(sim, "wu_duanbing", actor, opts, f)
	return true


static func offer_buqu(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	if f.get("wu_buqu_seen", false) or not sim._has_skill(actor, "buqu") or sim._deck.is_empty() and sim._discard.is_empty():
		return false
	f.wu_buqu_seen = true
	if Shu.known(sim, actor, "buqu"):
		_buqu(sim, actor)
	else:
		_open(sim, "wu_buqu", actor, [_invoke(sim, "buqu")], f)
	return true


static func _buqu(sim, actor: int) -> void:
	var id: int = sim._pop_draw()
	if id < 0:
		return
	sim._practice_trigger(actor, "buqu")
	var marks := _owned_pile(sim, actor, "wu_chuang")
	var rank := int(sim._cards[id].rank)
	var unique := not marks.any(func(old: int) -> bool: return int(sim._cards[old].rank) == rank)
	sim._emit("wu_buqu_check", {"actor": actor, "skill": "buqu", "shown": sim._public_card(id), "unique": unique})
	if not unique:
		sim._discard.append(id)
		return
	marks.append(id)
	var p: Dictionary = sim._players[actor]
	p.wu_chuang = marks
	var amount := 1 - int(p.hp)
	p.hp = 1
	sim._emit("heal", {"actor": actor, "target": actor, "amount": amount, "card": "buqu"})


static func restore_as_general(sim, actor: int) -> void:
	for key in ["wu_jie", "wu_chuang"]:
		for id: int in _owned_pile(sim, actor, key):
			sim._discard.append(id)
			sim._emit("discard", {"actor": actor, "shown": sim._public_card(id), "card": sim._cards[id].type, "reason": "wu_pile"})
		sim._players[actor].erase(key)


static func offer_tianxiang(sim, damage: Dictionary) -> bool:
	var actor := int(damage.target)
	if damage.get("wu_tian_checked", false) or not sim._has_skill(actor, "tianxiang"):
		return false
	damage.wu_tian_checked = true
	var costs: Array[int] = []
	for id: int in sim._players[actor].hand:
		if suit(sim, actor, id, true) == "heart":
			costs.append(id)
	if costs.is_empty():
		return false
	_new(sim, "tianxiang_pay", actor, "tianxiang", {"eligible": costs, "original": damage.source})
	return true


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"dushi":
			_open(sim, "wu_dushi", actor, _dushi_targets(sim, actor), f)
		"tianxiang_pay":
			for id: int in f.eligible:
				opts.append(sim._opt("select", id, -1, "tianxiang", "tianxiang"))
			_open(sim, "wu_tianxiang_pay", actor, opts, f)
		"tianxiang_peer":
			for seat in sim._seat_count:
				if seat != actor and sim._present(seat):
					opts.append(sim._opt("wu_target", -1, seat, "tianxiang", "tianxiang"))
			_open(sim, "wu_tianxiang_peer", actor, opts, f)
		"tianxiang_effect":
			_open(sim, "wu_tianxiang_effect", actor, [sim._opt("wu_tian_hurt", -1, peer, "tianxiang", "tianxiang"),
				sim._opt("wu_tian_lose", -1, peer, "tianxiang", "tianxiang")], f)
		"tianxiang_after":
			sim._frames.pop_back()
			if sim._present(peer):
				if int(f.get("gift", -1)) >= 0:
					var id := int(f.gift)
					if sim._discard.has(id):
						sim._discard.erase(id)
						sim._players[peer].hand.append(id)
						sim._emit("skill_taken", {"actor": peer, "target": actor, "skill": "tianxiang", "shown": sim._public_card(id), "amount": 1})
				else:
					var p: Dictionary = sim._players[peer]
					sim._draw(peer, mini(5, int(p.max_hp) - int(p.hp)))


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	var used: bool = op.action != "pass"
	var id := int(op.card)
	match kind:
		"wu_hongyan":
			if used:
				sim._practice_trigger(actor, "hongyan")
		"wu_qianxun":
			if used:
				_capture_jie(sim, f, actor)
		"wu_dushi":
			sim._frames.pop_back()
			if used:
				sim._wu.turn.dushi = true
				sim._practice_trigger(actor, "dushi")
				for card: int in _owned_pile(sim, actor, "wu_jie"):
					sim._discard.append(card)
					sim._emit("discard", {"actor": actor, "card": sim._cards[card].type, "shown": sim._public_card(card), "reason": "dushi"})
				sim._players[actor].erase("wu_jie")
				sim._wu_virtual_fire(actor, int(op.target), String(op.effective))
		"wu_duanbing":
			if used:
				sim._practice_trigger(actor, "duanbing")
				f.sha_targets.append(int(op.target))
				sim._emit("wu_sha_extra", {"actor": actor, "target": op.target, "card": "sha", "skill": "duanbing"})
		"wu_buqu":
			if used:
				_buqu(sim, actor)
		"wu_tianxiang_pay", "wu_tianxiang_peer":
			if not used:
				sim._frames.pop_back()
			elif kind == "wu_tianxiang_pay":
				f.cost = id
				f.step = "tianxiang_peer"
			else:
				f.target = op.target
				f.step = "tianxiang_effect"
		"wu_tianxiang_effect":
			sim._frames.pop_back()
			if not used:
				return
			# Prevent the original packet (including its chain branch). The
			# destination's one-point operation is a new, non-elemental packet.
			sim._frames.pop_back()
			var peer := int(f.target)
			sim._practice_trigger(actor, "tianxiang")
			sim._discard_held(actor, int(f.cost), "tianxiang")
			var losing: bool = op.action == "wu_tian_lose"
			sim._emit("wu_damage_shift", {"actor": actor, "source": f.original, "target": peer, "skill": "tianxiang", "lose_hp": losing})
			_new(sim, "tianxiang_after", actor, "tianxiang", {"target": peer, "gift": int(f.cost) if losing else -1})
			if losing:
				CV.lose_hp(sim, peer, 1, "tianxiang")
			else:
				sim._new_frame("damage", {"source": f.original, "target": peer, "effect": "tianxiang", "material": -1})
