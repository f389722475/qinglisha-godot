extends SceneTree
## Actual compact zone widgets, not a native authority or a Windows click test.
const Picker := preload("res://presentation/original_pc/tricks/zone_picker.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Zone := preload("res://content/pc_skill_zone.gd")
const BOARD := Vector2(1334, 750)
const QING := "shi_qingshi"
const KAI := "sp_kaigong"
const CANCEL := "pass:-1:-1::"
const ONE := "sp_ji_kai_hidden:-1:-1:sp_kaigong:sp_kaigong:1"
const TWO := "sp_ji_kai_hidden:-1:-1:sp_kaigong:sp_kaigong:2"
var _picker: Picker
var _signals: Array[Array] = []
var _clock: Dictionary
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not "--isolated-prefs" in OS.get_cmdline_user_args():
		quit(2)
		return
	_picker = Picker.new()
	root.add_child(_picker)
	_picker.chosen.connect(func(receipt: String, req: int, rev: int) -> void:
		_signals.append([receipt, req, rev]))
	_clock = {"deadline_ms": Time.get_ticks_msec() + 30000, "duration_ms": 30000}
	var target := {"hand_count": 4,
		"weapon": {"id": 0, "name": "青釭剑", "type": "qinggang", "suit": "spade", "rank": 6},
		"judgment": [{"card": {"id": 6, "name": "乐不思蜀", "type": "lebu", "suit": "heart", "rank": 6}}]}
	_qing(target)
	_kai(target)
	_picker.free()
	print("PC_087_ZONE_WIDGETS_", "PASS" if _failures == 0 else "FAIL", " issues=", _failures)
	quit(int(_failures > 0))


func _qing(target: Dictionary) -> void:
	var req := {"request_id": 87, "revision": 27, "effect": QING,
		"kind": "pc_native_shi_xinxianying_choice", "stage": "qing_strip", "target": 1, "actor": 0,
		"options": [
			{"id": "hidden:qing", "action": "hidden", "card": -1, "target": 1, "skill": QING},
			{"id": "remove_weapon:0:qing", "action": "remove_weapon", "card": 0, "target": 1, "skill": QING},
		]}
	var route := [1455, req.kind, req.stage, "", Zone.HAND | Zone.EQUIP]
	var zone := Zone.project(req, [{}, target], {}, route)
	_check(not zone.is_empty(), "清识 can reuse stock hand/equip region projection")
	if zone.is_empty(): return
	var forged := req.duplicate(true)
	forged.options.append({"id": "bad_judge", "action": "remove_judgment", "card": 6, "target": 1})
	_check(Zone.project(forged, [{}, target], {}, route).is_empty(), "清识 rejects actual judgment even if present")
	zone.merge({"clock": true, "tip": "请弃置其中的1张牌", "equip_order": [0, 1, 3, 2, 4]})
	req.pc_skill_zone = zone
	_show(req, target)
	var rows := _picker._groups
	_check(rows.size() == 2 and _picker._skill_cancel == null and _picker._multi_confirm == null
		and _picker._caption.text == "请弃置其中的1张牌", "清识 only stock two groups, no extra close/confirm")
	if rows.size() != 2: return
	_check(rows[0].label.text == "手\n牌" and rows[1].label.text == "装\n备\n牌"
		and rows[0].root.position.y < rows[1].root.position.y
		and rows[0].tiles.size() == 4 and rows[1].tiles.size() == 5,
		"清识 existing rail geometry draws hand above equip with four unselectable wells")
	_check(_picker.find_child("ZoneFace_6", true, false) == null, "清识 never draws the publicly active judgment")
	_signals.clear()
	rows[0].tiles[3].pressed.emit()
	_check(_signals == [["hidden:qing", 87, 27]], "清识 one opaque slot directly emits the legal anonymous receipt")
	_signals.clear()
	rows[1].tiles[0].pressed.emit()
	_check(_signals == [["remove_weapon:0:qing", 87, 27]], "清识 direct equipment click preserves id 0")


func _kai(target: Dictionary) -> void:
	var hand := []
	for i in int(target.hand_count):
		hand.append({"id": "h%d" % i, "back": i})
	var req := {"request_id": 88, "revision": 28, "effect": KAI,
		"pc_skill_zone": {"spell": 1522, "target": 1, "flags": Zone.HAND, "hand": hand, "equip": {}, "judge": [],
			"clock": true, "tip": "请选择至多2张手牌展示并与牌堆底交换", "pass": CANCEL,
			"group": {"min": 1, "max": 2}, "receipts_by_count": {1: ONE, 2: TWO}}}
	_signals.clear()
	_show(req, target)
	var rows := _picker._groups
	_check(rows.size() == 1 and _picker._skill_cancel != null and _picker._multi_confirm != null,
		"慨公 only one hand region with native confirm and cancel")
	if rows.size() != 1 or _picker._skill_cancel == null or _picker._multi_confirm == null: return
	var backs: Array = rows[0].tiles
	_check(rows[0].label.text == "手\n牌" and backs.size() == 4 and backs.all(
		func(tile: Control) -> bool: return tile is Tile and tile._back)
		and _picker.find_child("ZoneFace_0", true, false) == null
		and _picker.find_child("ZoneFace_6", true, false) == null and _picker._multi_confirm.disabled,
		"慨公 no public fields projected and zero selected cannot confirm")
	if backs.size() != 4: return
	var confirm := _picker._multi_confirm
	var cancel := _picker._skill_cancel
	_check(absf(confirm.get_rect().get_center().x - BOARD.x * 0.5) <= 1.0
		and absf(cancel.get_rect().get_center().x - BOARD.x * 0.5 - 200.0) <= 1.0,
		"UISelCardDlg center confirm and right-side cancel")
	backs[0].pressed.emit()
	_show(req.duplicate(true), target)
	_check(_signals.is_empty() and backs[0].selected and confirm == _picker._multi_confirm
		and _picker._multi_option() == ONE and not confirm.disabled,
		"慨公 one selected locally, equal refresh preserves selection and stamp")
	confirm.pressed.emit()
	_check(_signals == [[ONE, 88, 28]], "one card sends single count receipt, not local back position")
	_signals.clear()
	backs[2].pressed.emit()
	backs[3].pressed.emit()
	_check(_signals.is_empty() and not backs[0].selected and backs[2].selected and backs[3].selected,
		"慨公 selection cap uses stock UISelCardDlg oldest-slot eviction, still local")
	confirm.pressed.emit()
	_check(_signals == [[TWO, 88, 28]], "two arbitrary anonymous slots mean exactly the two-card receipt")
	_signals.clear()
	cancel.pressed.emit()
	_check(_signals == [[CANCEL, 88, 28]], "慨公 closes via exact authority pass, not a zero-count cast")
	_signals.clear()
	_picker.clear()
	_check(not _picker._yin_clock.visible and not _picker.cancel_skill()
		and _signals.is_empty(), "former opaque group cannot use a stale confirm/cancel after clear")


func _show(d: Dictionary, target: Dictionary) -> void:
	_picker.present_skill(d, target, "座位二", true)
	_picker.bind_source_clock(_clock)
	_picker.arrange(Rect2(Vector2.ZERO, BOARD), 1.0, BOARD)
	_check(_picker._yin_clock != null and _picker._yin_clock.visible
		and _picker._yin_clock.deadline_ms == _clock.deadline_ms, "same authority deadline in the source-zone widget")


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr(what)
