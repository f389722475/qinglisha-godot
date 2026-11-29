extends Control
## Numeric draft from GAMEBUTTON_CHOOSE; only Confirm/Cancel submits.
signal submitted(option: String, request: int, revision: int)

const Stepper := preload("res://presentation/original_pc/table/operate_number_stepper.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")

var request := -1
var revision := -1
var amount := 1
var _offers: Array = []
var _pass := ""
var _sent := false
var _stepper: Stepper
var _confirm: Action
var _cancel: Action


func _ready() -> void:
	name = "NativeChargeAmount"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 4
	size = Stepper.DESIGN
	hide()
	_stepper = Stepper.new()
	_stepper.name = "ChargeAmountStepper"
	add_child(_stepper)
	_stepper.nudge.connect(_nudge)
	_confirm = Stepper.make_action("ChargeConfirm", true)
	_cancel = Stepper.make_action("ChargeCancel", false)
	add_child(_confirm)
	add_child(_cancel)
	_confirm.pressed.connect(confirm)
	_cancel.pressed.connect(cancel)


func bind(d: Dictionary) -> void:
	var spec: Dictionary = d.get("pc_charge_amount", {})
	if spec.is_empty():
		request = -1
		_offers.clear()
		hide()
		return
	if request != int(d.request_id) or revision != int(d.revision):
		request = int(d.request_id)
		revision = int(d.revision)
		amount = 1 # formId=1 / chooseNext on entry, not an empty draft.
		_sent = false
	_offers = spec.offers.duplicate()
	_pass = spec.cancel
	_stepper.set_quantity_name(String(spec.get("quantity_name", "蓄力点")))
	_update_buttons()


func arrange(board: Vector2, allowed: bool) -> float:
	var fit := minf(board.x / Stepper.DESIGN.x, board.y / Stepper.DESIGN.y)
	scale = Vector2.ONE * fit
	position = Vector2((board.x - Stepper.DESIGN.x * fit) * 0.5, board.y - Stepper.DESIGN.y * fit)
	visible = allowed and request >= 0
	return position.y + fit * minf(_stepper.position.y, _confirm.position.y)


func _nudge(delta: int) -> void:
	if not visible or _sent or _offers.is_empty(): return
	amount = clampi(amount + delta, 1, _offers.size())
	_update_buttons()


func _update_buttons() -> void:
	_stepper.display_value(amount, 1, _offers.size(), _sent)
	# The configured numeric range need not equal the available receipts.
	# An exhausted amount stays visible; only its confirmation is disabled.
	_confirm.disabled = _sent or _offered_amount().is_empty()
	_cancel.visible = not _pass.is_empty()
	_cancel.disabled = _sent


func _offered_amount() -> String:
	return String(_offers[amount - 1]) if amount >= 1 and amount <= _offers.size() else ""


func confirm() -> void:
	if visible and not _confirm.disabled:
		_send(_offered_amount())


func cancel() -> bool:
	if visible and _cancel.visible and not _cancel.disabled:
		_send(_pass)
		return true
	return false


func _send(option: String) -> void:
	_sent = true
	_update_buttons()
	submitted.emit(option, request, revision)
