extends SceneTree
## Headless widget contract only. The Table fixture exercises real in-match clicks.
const Picker := preload("res://presentation/original_pc/tricks/zone_picker.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Zones := preload("res://content/pc_skill_zone.gd")
const QingDraft := preload("res://presentation/original_pc/table/qingdao_draft.gd")
const BOARD := Vector2(1334, 750)
const REQUEST := 86
const REVISION := 26
var _picker: Picker
var _signals: Array[Array] = []
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not "--isolated-prefs" in OS.get_cmdline_user_args():
		quit(2)
		return
	_picker = Picker.new()
	root.add_child(_picker)
	_picker.chosen.connect(func(receipt: String, request: int, revision: int) -> void:
		_signals.append([receipt, request, revision]))
	var weapon := {"id": 0, "name": "青釭剑", "type": "qinggang", "suit": "spade", "rank": 6}
	var armor := {"id": 4, "name": "白银狮子", "type": "baiyin", "suit": "club", "rank": 1}
	var judgment := {"id": 6, "name": "乐不思蜀", "type": "lebu", "suit": "heart", "rank": 6}
	var target := {"hand_count": 3, "weapon": weapon, "armor": armor, "judgment": [{"card": judgment}]}
	var hand := []
	for i in 3:
		hand.append({"id": "anonymous", "back": i})
	var equip := {"armor": {"id": "select_armor", "face": armor}, "weapon": {"id": "select_weapon", "face": weapon}}
	var judge := [{"id": "select_judgment", "face": judgment}]
	var clock := {"deadline_ms": Time.get_ticks_msec() + 30000, "duration_ms": 30000}
	var cases := [
		[Zones.HAND, "手牌", "手\n牌", ["ZoneBack_0", "ZoneBack_1", "ZoneBack_2"], "anonymous"],
		[Zones.EQUIP, "装备牌", "装\n备\n牌", ["ZoneFace_4", "ZoneFace_0"], "select_armor"],
		[Zones.JUDGE, "判定牌", "判\n定\n牌", ["ZoneFace_6"], "select_judgment"],
	]
	for case: Array in cases:
		var flags: int = case[0]
		var pick := {"spell": 1507, "target": 1, "flags": flags, "single_row": case[1],
			"hand": hand if flags == Zones.HAND else [], "equip": equip if flags == Zones.EQUIP else {},
			"judge": judge if flags == Zones.JUDGE else [], "pass": "", "clock": true, "tip": "请弃置其中的1张牌"}
		_show(pick, target, clock)
		_check(_picker._groups.size() == 1, "%s is exactly one rendered group" % case[1])
		if _picker._groups.size() != 1:
			continue
		var rail: Dictionary = _picker._groups[0]
		var cards: Array = rail.tiles
		_check(rail.index == 0 and rail.label.text == case[2] and rail.bg.visible
			and rail.root.position.x > 0 and rail.root.position.y == 50.0,
			"%s uses centered hand-style rail, not ordinary equipment or judgment row" % case[1])
		_check(cards.map(func(card: Control) -> String: return String(card.name)) == case[3]
			and cards.all(func(card: Control) -> bool: return card is Tile),
			"%s shows only offered tiles, ordered, with no empty wells" % case[1])
		_check(_picker._skill_cancel == null and _picker._multi_confirm == null and not _picker.cancel_skill()
			and _picker._caption.text == "请弃置其中的1张牌", "%s no confirm/close with native tip" % case[1])
		if not cards.is_empty() and cards[0] is Tile:
			_signals.clear()
			cards[0].pressed.emit()
			_check(_signals == [[case[4], REQUEST, REVISION]], "%s one receipt from one tile" % case[1])

	var qing := {"spell": 1417, "target": 1, "flags": 7, "hand": hand, "equip": equip, "judge": judge,
		"pass": "", "clock": true, "tip": "请弃置一张牌", "equip_order": [0, 1, 3, 2, 4]}
	var d := {"request_id": REQUEST, "revision": REVISION, "effect": "shi_qingdao",
		"pc_qingdao": {"targets": [{"seat": 1, "zone": qing}]}}
	var draft := QingDraft.new()
	if not (draft.select_strip(d) and draft.toggle(d, 1) and draft.enter_zone(d)):
		_picker.free()
		printerr("清蹈 local portrait draft did not open its projected zone")
		quit(1)
		return
	_show(draft.zone_decision(d).pc_skill_zone, target, clock)
	_check(_picker._groups.size() == 3 and _picker._skill_cancel != null and _picker._multi_confirm == null,
		"清蹈 keeps three source regions, native close and no confirm")
	if _picker._groups.size() == 3:
		var rows: Array[Dictionary] = _picker._groups
		_check(rows[0].label.text == "手\n牌" and rows[1].label.text == "装\n备\n牌"
			and rows[2].label.text == "延\n时\n锦\n囊"
			and rows[0].root.position.y < rows[1].root.position.y
			and rows[1].root.position.y == rows[2].root.position.y
			and rows[1].root.position.x < rows[2].root.position.x
			and rows[1].tiles.size() == 5 and rows[2].tiles.size() == 3,
			"清蹈 hand above two adjacent pools; original empty wells preserved")
		_signals.clear()
		rows[1].tiles[0].pressed.emit()
		_check(_signals == [["select_weapon", REQUEST, REVISION]], "清蹈 equipment accepts physical card id 0")
	_signals.clear()
	if _picker._skill_cancel != null:
		_picker._skill_cancel.pressed.emit()
		_check(_signals == [[QingDraft.BACK, REQUEST, REVISION]] and String(qing.pass).is_empty(),
			"清蹈 close emits one local-back token and does not mutate authority metadata")
		_picker.clear()
		_check(not _picker.cancel_skill() and not _picker.visible and not _picker._yin_clock.visible,
			"removed local picker cannot cancel again or display a leftover timer")
	_picker.free()
	print("PC_086_ZONE_WIDGETS_", "PASS" if _failures == 0 else "FAIL", " issues=", _failures)
	quit(int(_failures > 0))


func _show(spec: Dictionary, target: Dictionary, clock: Dictionary) -> void:
	# All specs deliberately share the request stamp, as the QingDao
	# local target picker does on switching/re-entering a source region.
	var effect := "shi_qingdao" if spec.spell == 1417 else "shen_tiantao"
	var d := {"request_id": REQUEST, "revision": REVISION, "effect": effect, "pc_skill_zone": spec}
	_picker.present_skill(d, target, "座位二", true)
	_picker.bind_source_clock(clock)
	_picker.arrange(Rect2(Vector2.ZERO, BOARD), 1.0, BOARD)
	_check(_picker._yin_clock != null and _picker._yin_clock.visible
		and _picker._yin_clock.deadline_ms == clock.deadline_ms, "%d reuses one source deadline" % int(spec.spell))


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		printerr(label)
