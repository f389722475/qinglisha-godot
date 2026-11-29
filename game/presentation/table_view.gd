extends Control
## Hand-Sha arena: geometry and artwork are authored in table_view.tscn.

signal choice_requested(request_id: int, revision: int, option_id: String)
signal leave_requested
signal sound_requested
signal speed_requested
signal replay_toggle_requested
signal replay_step_requested
signal restart_requested(seed_value: int, hero: String)

const C := preload("res://content/identity_catalog.gd")
const U := preload("res://presentation/ui_kit.gd")
const CARD := preload("res://presentation/card_tile.tscn")
const HeroTile := preload("res://presentation/hero_tile.gd")

const GOALS := {
	"zhu": "消灭所有反贼和内奸",
	"zhong": "保护主公，消灭反贼和内奸",
	"fan": "击败主公",
	"nei": "成为最后一名存活的角色",
}
const PHASE_ART := {"prepare": 1, "judge": 2, "draw": 3, "play": 4, "discard": 5, "end": 6}

@export var confirm_glyph: Texture2D
@export var end_glyph: Texture2D
@export var cancel_glyph: Texture2D

var _view: Dictionary = {}
var _selected_id := -1
var _selected_effect := ""
var _target := -1
var _sequence := -1
var _sorted := false
var _started_at := 0
var _final_time := -1

@onready var _seat_nodes: Array[HeroTile] = [$Seat_0, $Seat_1, $Seat_2, $Seat_3]
@onready var _round_clock: Label = $RoundClock
@onready var _phase: TextureRect = $PhaseArt
@onready var _prompt: Label = $Prompt
@onready var _detail: Label = $Detail
@onready var _response_band: TextureRect = $ResponseBand
@onready var _hand: Control = $HandStrip
@onready var _variants: VBoxContainer = $SkillArea/SkillVariants
@onready var _skill: Button = $SkillArea/SkillCaption
@onready var _buttons: HBoxContainer = $MatchControls
@onready var _recent: HBoxContainer = $PlayedCards
@onready var _played_label: Label = $PlayedLabel
@onready var _history_panel: Panel = $HistoryPopup
@onready var _history: RichTextLabel = $HistoryPopup/History
@onready var _menu: Panel = $MenuPopup
@onready var _speed: Button = $MenuPopup/MatchSpeed
@onready var _sound: Button = $MenuPopup/MatchSound
@onready var _help: Panel = $HelpPopup
@onready var _deck: Control = $DeckDrawer


func _ready() -> void:
	for i in range(_seat_nodes.size()):
		_seat_nodes[i].pressed.connect(_pick_target.bind(i))
	$MatchMenu.pressed.connect(_toggle_popup.bind(_menu))
	$MatchHistory.pressed.connect(_toggle_popup.bind(_history_panel))
	$MatchHelp.pressed.connect(_toggle_popup.bind(_help))
	$DeckView.pressed.connect(_open_deck)
	$SortHand.pressed.connect(_toggle_sort)
	$MenuPopup/LeaveMatch.pressed.connect(func() -> void: leave_requested.emit())
	_sound.pressed.connect(func() -> void: sound_requested.emit())
	_speed.pressed.connect(func() -> void: speed_requested.emit())
	_skill.pressed.connect(func() -> void: _detail.text = _skill.tooltip_text)
	var clock := Timer.new()
	add_child(clock)
	clock.timeout.connect(_update_clock)
	clock.start(1.0)


func apply_view(view: Dictionary) -> void:
	var prev: Dictionary = _view.get("decision", {})
	var next: Dictionary = view.get("decision", {})
	if prev.get("request_id", -1) != next.get("request_id", -1):
		_selected_id = -1
		_selected_effect = ""
		_target = -1
	if _view.is_empty():
		_started_at = Time.get_ticks_msec()
	_view = view
	if not view.winner.is_empty() and _final_time < 0:
		_final_time = Time.get_ticks_msec() - _started_at
	_update_clock()

	var own: Dictionary = view.players[0]
	$Goal.text = GOALS.get(own.role, "身份对局")
	$HelpPopup/Text.text = "%s：%s。\n此处仅显示当前玩家的身份目标。" % [C.ROLE_LABEL[own.role], $Goal.text]
	$OwnCardCount/Number.text = "%d/%d" % [own.hand_count, maxi(0, int(own.hp))]
	$DeckView/Remaining.text = str(view.deck_count)
	_deck.refresh_counts(int(view.deck_count), int(view.discard_count))
	var phase_id := int(PHASE_ART.get(view.phase, 0))
	_phase.visible = phase_id > 0
	if phase_id > 0:
		_phase.texture = U.asset("shousha/state%d.png" % phase_id) as Texture2D
	_speed.text = "加速：开" if view.fast else "加速：关"
	_refresh_recent()
	if _history_panel.visible:
		_refresh_history()
	_refresh_interaction()


func set_sound_enabled(enabled: bool) -> void:
	_sound.text = "音效：开" if enabled else "音效：关"


func show_error(message: String) -> void:
	_detail.text = message
	_detail.add_theme_color_override("font_color", U.ERROR)


func _update_clock() -> void:
	if _view.is_empty():
		return
	var t := maxi(0, (_final_time if _final_time >= 0 else Time.get_ticks_msec() - _started_at)) / 1000.0
	var clock := "%02d:%02d" % [floori(t / 60.0), int(t) % 60]
	_round_clock.text = "%s  第%d轮" % ["录像" if _view.replay else clock, _view.round]


func _toggle_popup(panel: Control) -> void:
	var open := not panel.visible
	for popup in [_help, _menu, _history_panel]:
		popup.visible = open and popup == panel
	if _history_panel.visible and not _view.is_empty():
		_refresh_history()


func _open_deck() -> void:
	if _view.is_empty():
		return
	_help.hide()
	_menu.hide()
	_history_panel.hide()
	_deck.open(int(_view.deck_count), int(_view.discard_count))


func _toggle_sort() -> void:
	if _view.is_empty():
		return
	_sorted = not _sorted
	$SortHand.text = "已排序" if _sorted else "整理"
	_refresh_interaction()


func _refresh_interaction() -> void:
	var d: Dictionary = _view.get("decision", {})
	var opts: Array = d.get("options", [])
	var shown: Array[Dictionary] = []
	for item: Dictionary in _view.hand:
		shown.append(item)
	var self_player: Dictionary = _view.players[0]
	if _sorted:
		shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var left := C.CARDS.keys().find(a.type)
			var right := C.CARDS.keys().find(b.type)
			return left < right if left != right else int(a.id) < int(b.id))
	for slot in ["weapon", "armor"]:
		var gear: Dictionary = self_player[slot]
		if not gear.is_empty() and opts.any(func(o: Dictionary) -> bool: return int(o.card) == int(gear.id)):
			shown.append(gear)

	var choices: Array[Dictionary] = []
	for o: Dictionary in opts:
		if int(o.card) >= 0 and int(o.card) == _selected_id and o.effective == _selected_effect:
			choices.append(o)

	for i in range(4):
		var targetable := choices.any(func(o: Dictionary) -> bool: return o.action == "use" and int(o.target) == i and i > 0)
		_seat_nodes[i].show_player(_view.players[i], int(_view.active) == i, targetable, _target == i, i == 0,
			C.phase_caption(_view.phase))

	var profile: Dictionary = C.HEROES[self_player.hero]
	_skill.text = profile.skill_name
	_skill.tooltip_text = profile.desc
	_skill.theme_type_variation = &"BattleSkillLit" if opts.any(
		func(o: Dictionary) -> bool: return String(o.skill) == String(profile.skill)
	) else &"BattleSkill"
	_skill.visible = true
	U.clear(_hand)
	for card in shown:
		var id := int(card.id)
		var allowed := opts.any(func(o: Dictionary) -> bool: return int(o.card) == id)
		var node := CARD.instantiate()
		_hand.add_child(node)
		var equipment: bool = _view.hand.all(func(h: Dictionary) -> bool: return int(h.id) != id)
		node.setup(card, allowed, _selected_id == id, equipment)
		if allowed:
			node.pressed.connect(_pick_card.bind(id))
	_hand.arrange()

	U.clear(_buttons)
	U.clear(_variants)
	_prompt.text = _make_prompt(d)
	_response_band.visible = String(d.get("kind", "")) in ["counter", "dodge", "duel", "rescue"]
	_detail.add_theme_color_override("font_color", Color("#f2dbab"))
	_detail.text = "请选择响应牌，或点击取消" if _response_band.visible else ""

	if _view.replay:
		var replay_remaining := int(_view.replay_index) < int(_view.replay_size)
		if replay_remaining:
			_control("暂停" if _view.playing else "播放", "ReplayToggle", func() -> void: replay_toggle_requested.emit(), true)
			_control("下一步", "ReplayStep", func() -> void: replay_step_requested.emit())
		return

	if not _view.winner.is_empty():
		_control("同种子重开", "RestartMatch", func() -> void: restart_requested.emit(int(_view.seed), _view.players[0].hero), true)
		_control("返回选将", "FinishedLeave", func() -> void: leave_requested.emit())
		_detail.text = "结算后自动记录；回到选将可打开最近录像。"
		return
	if d.is_empty():
		return

	if _selected_id >= 0:
		var labels := {}
		for o: Dictionary in opts:
			if int(o.card) == _selected_id and not labels.has(o.effective):
				labels[o.effective] = String(o.skill)
		if labels.size() > 1:
			for key in labels:
				var label := C.card_name(key) if labels[key].is_empty() else _skill_name(labels[key]) + "·" + C.card_name(key)
				var b := U.handkill_button(label, "As_" + String(key), Vector2(112, 42),
					&"BattleSkillLit" if key == _selected_effect else &"BattleSkill")
				b.add_theme_font_size_override("font_size", 17)
				_variants.add_child(b)
				b.pressed.connect(_pick_variant.bind(String(key)))
		_skill.visible = _variants.get_child_count() == 0
		if not _selected_effect.is_empty() and C.CARDS.has(_selected_effect):
			_detail.text = C.CARDS[_selected_effect].desc
		if choices.any(func(o: Dictionary) -> bool: return int(o.target) > 0 and o.action == "use"):
			_prompt.text = "请选择高亮的目标" if _target < 0 else "对 %s 使用【%s】" % [_name(_target), C.card_name(_selected_effect)]

	var confirmed: Dictionary = {}
	for o in choices:
		if o.action == "discard" or o.action == "respond" or (o.action == "use" and int(o.target) == maxi(0, _target)):
			confirmed = o
			break
	if d.kind in ["play", "discard", "dodge", "duel", "rescue", "counter"] or opts.any(
		func(o: Dictionary) -> bool: return int(o.card) >= 0
	):
		var b := U.handkill_button("确定", "ConfirmAction", Vector2(221, 55), &"BattleConfirm", confirm_glyph, 110)
		b.disabled = confirmed.is_empty()
		_buttons.add_child(b)
		if not confirmed.is_empty():
			b.pressed.connect(_send.bind(confirmed.id, int(d.request_id), int(d.revision)))
	for o: Dictionary in opts:
		if int(o.card) >= 0:
			continue
		var text := _action_name(String(o.action), d, o)
		_control(text, "Action_" + String(o.action), _send.bind(o.id, int(d.request_id), int(d.revision)), o.action == "invoke")


func _control(label: String, key: String, callback: Callable, primary: bool = false) -> Button:
	var glyph: Texture2D = null
	var width := 143.0
	var glyph_width := 98
	if key == "Action_end":
		glyph = end_glyph
		width = 182
		glyph_width = 149
	elif key == "Action_pass":
		glyph = cancel_glyph
		width = 132
		glyph_width = 83
	var b := U.handkill_button(label, key, Vector2(width, 50),
		&"BattleConfirm" if primary else &"BattleSecondary", glyph, glyph_width)
	_buttons.add_child(b)
	b.pressed.connect(callback)
	return b


func _pick_card(id: int) -> void:
	if _selected_id == id:
		_selected_id = -1
		_selected_effect = ""
	else:
		_selected_id = id
		_selected_effect = ""
		var first := true
		for o: Dictionary in _view.decision.options:
			if int(o.card) != id:
				continue
			if first or o.skill.is_empty():
				_selected_effect = o.effective
				first = false
			if o.skill.is_empty():
				break
	_target = -1
	_refresh_interaction()


func _pick_variant(effect: String) -> void:
	_selected_effect = effect
	_target = -1
	_refresh_interaction()


func _pick_target(seat: int) -> void:
	if _view.is_empty():
		return
	_target = -1 if _target == seat else seat
	_refresh_interaction()


func _send(id: String, request_id: int, revision: int) -> void:
	choice_requested.emit(request_id, revision, id)


func _action_name(action: String, d: Dictionary, op: Dictionary) -> String:
	match action:
		"end": return "结束出牌"
		"pass": return "取消"
		"invoke": return "发动" + _skill_name(d.kind)
		"armor": return "发动八卦阵"
		"hidden": return "暗手牌"
		"remove_weapon", "remove_armor": return "弃置 " + C.card_name(op.effective)
	return action



func _make_prompt(d: Dictionary) -> String:
	if not _view.winner.is_empty():
		return _result_text()
	if _view.replay:
		return "录像回放  %d / %d" % [_view.replay_index, _view.replay_size]
	if d.is_empty():
		return "%s 思考中…" % _name(int(_view.waiting_for))
	match d.kind:
		"play": return "请出牌"
		"discard": return "请选择要弃置的手牌（手牌上限 %d）" % maxi(0, int(_view.players[0].hp))
		"dodge": return "%s 对你使用杀，请出闪" % _name(int(d.source))
		"duel": return "决斗：请打出一张杀"
		"rescue": return "%s 濒死，是否使用桃救援？" % _name(int(d.target))
		"counter": return "是否使用无懈可击，使【%s】%s？" % [C.card_name(d.effect), "重新生效" if d.negated else "失效"]
		"dismantle": return "请选择 %s 的一张牌弃置" % _name(int(d.target))
		"jianxiong": return "是否发动奸雄，获得伤害牌？"
		"jizhi": return "是否发动集智，摸一张牌？"
	return "请选择"


func _result_text() -> String:
	var winner: String = _view.winner
	var role: String = _view.players[0].role
	if winner == "draw":
		return "平局"
	var side: String = {"lord": "主忠方", "fan": "反贼", "nei": "内奸"}.get(winner, winner)
	var won := (winner == "lord" and role in ["zhu", "zhong"]) or winner == role
	return "%s胜利 · 你%s" % [side, "获胜" if won else "落败"]


func _name(seat: int) -> String:
	if seat < 0 or seat >= _view.players.size():
		return "系统"
	return C.hero_name(_view.players[seat].hero)


func _skill_name(skill: String) -> String:
	if skill == "bagua":
		return "八卦阵"
	for hero in C.HERO_ORDER:
		if C.HEROES[hero].skill == skill:
			return C.HEROES[hero].skill_name
	return skill


func _refresh_recent() -> void:
	if _view.events.is_empty():
		return
	var newest := int(_view.events.back().seq)
	if _sequence == newest:
		return
	_sequence = newest
	U.clear(_recent)
	var events: Array[Dictionary] = []
	for e: Dictionary in _view.events:
		if int(e.turn) == int(_view.turn) and e.kind in ["use", "respond", "judge"] and e.has("shown"):
			events.append(e)
	var last: Array = events.slice(maxi(0, events.size() - 1))
	for e: Dictionary in last:
		var card: Dictionary = e.shown.duplicate()
		if e.has("card"):
			card.type = e.card
		var tile := CARD.instantiate()
		tile.custom_minimum_size = Vector2(101, 134)
		_recent.add_child(tile)
		tile.setup(card, false, false, false, true)
		tile.name = "Played_%d" % int(e.seq)
	if last.is_empty():
		_played_label.text = ""
	else:
		var event: Dictionary = last.back()
		var action: String = {"use": "使用", "respond": "打出", "judge": "判定"}.get(event.kind, "")
		_played_label.text = "%s  %s" % [_name(int(event.get("actor", -1))), action]
		_recent.modulate.a = 0.70
		var tween := create_tween()
		tween.tween_property(_recent, "modulate:a", 1.0, 0.16)


func _refresh_history() -> void:
	_history.clear()
	for event: Dictionary in _view.events:
		var text := _event_text(event)
		if text.is_empty():
			continue
		var color := U.SUB
		if event.kind in ["damage", "death"]:
			color = U.ERROR
		elif event.kind in ["use", "respond", "skill", "match_end"]:
			color = U.GOLD
		_history.push_color(color)
		_history.add_text(text + "\n")
		_history.pop()
	_history.scroll_to_line(maxi(0, _history.get_line_count() - 1))


func _event_text(e: Dictionary) -> String:
	var actor := _name(int(e.get("actor", -1)))
	var target := _name(int(e.get("target", -1)))
	var card := C.card_name(e.get("card", ""))
	match e.kind:
		"match_start": return "%s为主公，身份局开始" % actor
		"phase":
			return "%s的回合开始" % actor if e.phase == "prepare" else ""
		"draw": return "%s摸了 %d 张牌" % [actor, e.amount]
		"shuffle": return "弃牌堆洗切后成为牌堆"
		"use":
			if actor == target:
				return "%s使用【%s】" % [actor, card]
			return "%s对%s使用【%s】" % [actor, target, card]
		"respond": return "%s打出【%s】" % [actor, card]
		"judge": return "%s的八卦阵判定：%s%s" % [actor, C.SUITS[e.shown.suit], C.RANKS[e.shown.rank]]
		"nullified": return "【%s】被无懈可击抵消" % card
		"equip": return "%s装备【%s】" % [actor, card]
		"discard": return "%s失去【%s】" % [actor, card]
		"skill": return "%s发动【%s】" % [actor, _skill_name(e.skill)]
		"damage": return "%s受到%s造成的 %d 点伤害" % [target, actor, e.amount]
		"heal": return "%s回复 %d 点体力" % [target, e.amount]
		"dying": return "%s进入濒死状态" % actor
		"death": return "%s阵亡，身份为%s" % [actor, C.ROLE_LABEL[e.role]]
		"reward": return "%s击杀反贼，获得摸牌奖励" % actor
		"penalty": return "主公误杀忠臣，弃置手牌和装备"
		"match_end": return "对局结束"
	return ""
