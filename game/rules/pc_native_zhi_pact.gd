extends RefCounted
## PC 4.6.1.0, 陈震 12043 歃盟. Choose first; canceling never spends cards or the phase quota.
const Choice := preload("res://rules/pc_native_batch04_choices.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const C := preload("res://content/identity_catalog.gd")
const SKILL := "zhi_shameng"
const FRAME := "native_zhi_pact"
const PLAY := "pc_native_zhi5_pact_play"
const ASK := "pc_native_zhi5_pact_choice"


static func _cards(sim, owner: int) -> Array[int]:
	return sim._native_sp_discard_cards(owner, sim._players[owner].hand)


static func _red(sim, owner: int, card: int) -> bool:
	return C.is_red(Wu.suit(sim, owner, card))


static func _partners(sim, owner: int, available: Array[int], first: int) -> Array[int]:
	var partners: Array[int] = []
	for card in available:
		if card != first and _red(sim, owner, card) == _red(sim, owner, first):
			partners.append(card)
	return partners


static func append_play(sim, owner: int, options: Array[Dictionary]) -> void:
	if not sim._has_skill(owner, SKILL) or sim._players[owner].get("b5_pact_epoch", -1) == Choice.epoch(sim):
		return
	if Ledger.seats(sim, owner, false).is_empty():
		return
	var cards := _cards(sim, owner)
	for first in cards:
		if not _partners(sim, owner, cards, first).is_empty():
			options.append(Choice.root(sim, PLAY, SKILL, "歃盟：弃置两张同色手牌，与另一名角色摸牌"))
			return


static func open(sim, owner: int) -> void:
	Choice.start(sim, FRAME, owner, SKILL, "first")


static func step(sim, frame: Dictionary) -> void:
	var owner := int(frame.source)
	if not sim._present(owner):
		Choice.close(sim)
		return
	var options: Array[Dictionary] = []
	var cards := _cards(sim, owner)
	var hint := ""
	match String(frame.step):
		"first":
			hint = "歃盟：选择第一张手牌"
			for id in cards:
				if not _partners(sim, owner, cards, id).is_empty():
					options.append(Choice.card_option(sim, frame, "zhi5_pact_card", id))
		"second":
			hint = "歃盟：选择第二张同色手牌"
			if int(frame.first) in cards:
				for id in _partners(sim, owner, cards, int(frame.first)):
					options.append(Choice.card_option(sim, frame, "zhi5_pact_card", id))
		"target":
			hint = "歃盟：选择一名其他角色，令其摸两张，然后你摸三张"
			for seat in Ledger.seats(sim, owner, false):
				options.append(Choice.peer_option(sim, frame, "zhi5_pact_peer", seat))
	Choice.ask(sim, frame, owner, options, true, ASK, hint)


static func apply(sim, owner: int, op: Dictionary, frame: Dictionary) -> void:
	if op.action == "pass":
		Choice.close(sim)
		return
	if frame.step == "first":
		frame.first = int(op.card)
		frame.step = "second"
		return
	if frame.step == "second":
		frame.second = int(op.card)
		frame.step = "target"
		return
	var other := int(op.target)
	var first := int(frame.first)
	var second := int(frame.second)
	Choice.close(sim)
	var remaining := _cards(sim, owner)
	if (other < 0 or other >= sim._seat_count or other == owner or not sim._present(other) or not sim._has_skill(owner, SKILL)
			or first not in remaining or second not in _partners(sim, owner, remaining, first)):
		return
	sim._players[owner].b5_pact_epoch = Choice.epoch(sim)
	Ledger.skill(sim, owner, SKILL)
	sim._native_move_begin()
	# _discard_held returns a deferred Silver Lion heal, not payment success.
	sim._discard_held(owner, first, SKILL)
	var paid_first: bool = first not in sim._players[owner].hand
	if paid_first:sim._discard_held(owner, second, SKILL)
	var paid_second: bool = paid_first and second not in sim._players[owner].hand
	sim._native_move_end()
	if paid_second:
		sim._draw(other, 2, [], SKILL)
		sim._draw(owner, 3, [], SKILL)
