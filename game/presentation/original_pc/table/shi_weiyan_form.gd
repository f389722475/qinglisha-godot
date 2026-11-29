extends Control
## HaoKua keeps both edits on the client, then replies once on the same request.
## KuangGu uses the original SelectedAct row, not the generic choice buttons.
signal edited
signal submitted(option: String, request: int, revision: int)

const Rules := preload("res://rules/pc_native_shi_weiyan_rules.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const SelectedAct := preload("res://presentation/original_pc/table/selected_act.gd")
const Stepper := preload("res://presentation/original_pc/table/operate_number_stepper.gd")
const ROOT := "res://assets/local/original_pc/shi_weiyan/"
const CANVAS := Vector2(1334, 750)
const DISCARD := "hao_cards"
const VITALITY := "hao_life"
const PAY := "gu_pay"
const OPTIONS := "gu_choice"
const TEXT := {
	DISCARD: "你可以弃置任意张手牌，令本回合使用对应数量的牌无视距离且不可响应",
	VITALITY: "你可以失去任意点体力，令本回合使用对应数量的牌不计次数",
	OPTIONS: "你可以发动狂骨，选择并执行一项：",
	PAY: "请弃置1张牌",
}
const GU_LABELS := {"recover": "回复1点体力", "draw": "摸一张牌", "beishui": "背水", "pass": "取消"}

var stage := ""
var picked: Array[int] = []
var legal: Array[int] = []
var amount := 0
var request := -1
var revision := -1
var cap := 0
var _sent := false
var _decision: Dictionary
var _confirm: Action
var _cancel: Action
var _stepper: Stepper
var _gu := {}


static func matches(d: Dictionary) -> bool:
	return d.get("kind") == Rules.ASK and d.has("weiyan_form") and d.stage in [Rules.HAO_OFFER, OPTIONS, PAY]


static func art(name: String) -> Texture2D:
	var path := ROOT + name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null


func _ready() -> void:
	name = "NativeWeiYanControls"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 4
	size = CANVAS
	hide()
	_confirm = Stepper.make_action("HaoConfirm", true)
	_cancel = Stepper.make_action("HaoCancel", false)
	add_child(_confirm)
	add_child(_cancel)
	_confirm.pressed.connect(confirm)
	_cancel.pressed.connect(cancel)

	_stepper = Stepper.new()
	_stepper.name = "HaoHpStepper"
	_stepper.decrease_name = "DecreaseHp"
	_stepper.increase_name = "IncreaseHp"
	_stepper.number_name = "HpAmount"
	_stepper.quantity_name = "失去体力"
	add_child(_stepper)
	_stepper.nudge.connect(_amount_by)

	for key in GU_LABELS:
		var b := SelectedAct.make_button(GU_LABELS[key], key == "beishui")
		b.name = "KuangGu_" + key
		_gu[key] = b
		add_child(b)
		b.pressed.connect(_send_offered.bind(key))


func bind(d: Dictionary) -> void:
	if not matches(d):
		request = -1
		_decision = {}
		stage = ""
		hide()
		return
	_decision = d
	if request != int(d.request_id) or revision != int(d.revision):
		request = int(d.request_id)
		revision = int(d.revision)
		picked.clear()
		legal.clear()
		amount = 0
		_sent = false
		cap = int(d.weiyan_form.get("max_hp", 0))
		for op: Dictionary in d.options:
			if (d.stage == Rules.HAO_OFFER and op.action == "hao_pay" or d.stage == PAY and op.action == "discard") and int(op.card) >= 0:
				legal.append(int(op.card))
		stage = d.stage if d.stage != Rules.HAO_OFFER else (VITALITY if legal.is_empty() else DISCARD)
	_update_controls()


func arrange(board: Vector2, allowed: bool) -> float:
	var fit := minf(board.x / CANVAS.x, board.y / CANVAS.y)
	scale = Vector2.ONE * fit
	position = Vector2((board.x - CANVAS.x * fit) * 0.5, board.y - CANVAS.y * fit)
	visible = allowed and request >= 0
	var top := CANVAS.y
	for child: Control in get_children():
		if child.visible:
			top = minf(top, child.position.y)
	return position.y + fit * top


func can_pick(id: int) -> bool:
	return not _sent and stage in [DISCARD, PAY] and id in legal


func is_picked(id: int) -> bool:
	return stage in [DISCARD, PAY] and id in picked


func toggle(id: int) -> void:
	if not visible or not can_pick(id): return
	if id in picked:
		picked.erase(id)
	else:
		if stage == PAY: picked.clear()
		picked.append(id)
	_update_controls()
	edited.emit()


func confirm() -> void:
	if not visible or _sent or _confirm.disabled: return
	match stage:
		DISCARD: _next(true)
		VITALITY: _send(Rules.hao_id(amount, picked))
		PAY:
			for op: Dictionary in _decision.options:
				if op.action == "discard" and int(op.card) in picked:
					_send(op.id)
					return


func cancel() -> bool:
	if not visible or _sent or not stage in [DISCARD, VITALITY, OPTIONS]: return false
	match stage:
		DISCARD: _next(false)
		VITALITY:
			if picked.is_empty(): _send_offered("pass")
			else: _send(Rules.hao_id(0, picked))
		OPTIONS: _send_offered("pass")
	return true


func _next(keep_cards: bool) -> void:
	if not keep_cards: picked.clear()
	if cap == 0:
		if picked.is_empty(): _send_offered("pass")
		else: _send(Rules.hao_id(0, picked))
		return
	stage = VITALITY
	_update_controls()
	edited.emit()


func _amount_by(step: int) -> void:
	if not visible or stage != VITALITY or _sent: return
	amount = clampi(amount + step, 0, cap)
	_update_controls()


func _send_offered(action: String) -> void:
	if not visible or _sent: return
	for op: Dictionary in _decision.options:
		if op.action == action:
			_send(op.id)
			return


func _send(option: String) -> void:
	_sent = true
	submitted.emit(option, request, revision)


func _update_controls() -> void:
	_confirm.visible = stage != OPTIONS
	_confirm.disabled = _sent or (amount == 0 if stage == VITALITY else picked.is_empty())
	_cancel.visible = stage in [DISCARD, VITALITY]
	_cancel.disabled = _sent
	_stepper.visible = stage == VITALITY
	_stepper.display_value(amount, 0, cap, _sent)
	for b: Button in _gu.values(): b.hide()
	if stage != OPTIONS: return
	var keys := ["recover", "draw"]
	if int(_decision.weiyan_form.gu_level) >= 2: keys.append("beishui")
	keys.append("pass")
	var span: float = SelectedAct.GAP * (keys.size() - 1)
	for key in keys: span += _gu[key].custom_minimum_size.x
	var x := (CANVAS.x - span) * 0.5
	for key: String in keys:
		var b: Button = _gu[key]
		b.size = b.custom_minimum_size
		# SelectedAct.lua:634 uses each button's own height for its Cocos y.
		b.position = Vector2(x, CANVAS.y - 187.0 - b.size.y * 1.5)
		b.disabled = _sent or not _decision.options.any(func(op: Dictionary) -> bool: return op.action == key)
		b.show()
		x += b.size.x + SelectedAct.GAP
