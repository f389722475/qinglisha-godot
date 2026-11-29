extends SceneTree
## Focused production widgets test: only view data, no match actions or hidden IDs.
const Dialog := preload("res://presentation/original_pc/table/daozhuan_material_dialog.gd")
const Basic := preload("res://presentation/original_pc/table/magic_basic_dialog.gd")

var emitted: Array = []
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> bool:
	if not ok:
		push_error(label)
		failures += 1
	else:
		print("PASS ", label)
	return ok


func front(payer: int, id: int, card_type: String, zone: String) -> Dictionary:
	return {"key": "%d:c%d" % [payer, id], "payer": payer, "token": "c%d" % id, "zone": zone,
		"card": id, "face": {"id": id, "type": card_type, "suit": "heart", "rank": 1},
		"offers": [{"form": "shan", "nature": "", "target": 0, "id": "legal-but-not-a-view-action"}]}


func _run() -> void:
	root.size = Vector2i(1334, 750)
	var chooser := Dialog.new()
	root.add_child(chooser)
	var basic := Basic.new()
	root.add_child(basic)
	chooser.confirmed.connect(func(key: String, stamp: Vector2i) -> void:
		emitted.append(["confirm", key, stamp]))
	chooser.canceled.connect(func(stamp: Vector2i) -> void:
		emitted.append(["cancel", stamp]))
	var key := Vector2i(81, 5)
	var names := {0: "势于吉", 1: "界张飞"}
	var nick := "北窗"
	var text := "你可以将你与%s的共1张牌置入弃牌堆，视为使用基本牌" % nick
	var spec := {"actor": 0, "turn_seat": 1, "amount": 1, "hidden_count": 3, "sources": [
		{"key": "1:h", "payer": 1, "token": "h", "zone": "hidden", "offers": [{"form": "shan"}]},
		front(1, 7, "qinggang", "equip"), front(0, 0, "sha", "hand"), front(0, 3, "tao", "hand")]}
	var now := Time.get_ticks_msec()
	var window := {"start_ms": now, "deadline_ms": now + 20000, "duration_ms": 20000}
	chooser.present(spec, names, text, key, window)
	var upper := chooser.find_child("DaoCurrentRow", true, false) as Control
	var lower := chooser.find_child("DaoOwnRow", true, false) as Control
	var ok := chooser.find_child("DaoPaymentConfirm", true, false) as Button
	var hidden_a := chooser.find_child("DaoHidden_0", true, false) as Button
	var hidden_b := chooser.find_child("DaoHidden_1", true, false) as Button
	var hidden_c := chooser.find_child("DaoHidden_2", true, false) as Button
	var public_equip := upper.get_node_or_null(^"DaoFace_1_7") as Button
	var own_card := lower.get_node_or_null(^"DaoFace_0_0") as Button
	var user_names_distinct: bool = str(upper.get_node(^"PlayerNamePlate/PlayerName").text).remove_chars("\n") == names[1]
	check(chooser.visible and upper.position.y + 182.0 == lower.position.y and upper.size.y == 162.0
		and upper.size.x == 4.0 * 136.0 and lower.size.x == upper.size.x
		and user_names_distinct and chooser.accessibility_name.contains(nick), "exact two rows, stock plate sizes, separate character name and nickname")
	if not check(hidden_a != null and hidden_b != null and hidden_c != null and public_equip != null and own_card != null
		and hidden_a.get_meta(&"dao_source_key") == "1:h" and hidden_b.get_meta(&"dao_source_key") == "1:h"
		and hidden_c.get_meta(&"dao_source_key") == "1:h" and upper.get_node_or_null(^"DaoFace_1_8") == null,
		"three visual backs share one anonymous key; only public remote equipment is a real face"):
		quit(1)
		return
	check(ok.disabled and emitted.is_empty(), "opening does not confirm or emit")
	hidden_b.pressed.emit()
	check(not ok.disabled and hidden_a.disabled and hidden_c.disabled and own_card.disabled and not hidden_b.disabled
		and emitted.is_empty(), "one whole-panel selection disables all other tiles without submitting")
	chooser.present(spec, names, text, key, window)
	check(chooser.find_child("DaoHidden_1", true, false) == hidden_b and not hidden_b.disabled and not ok.disabled,
		"same request and same clock rebind preserve the selected tile")
	hidden_b.pressed.emit()
	check(ok.disabled and not own_card.disabled and emitted.is_empty(), "click again to deselect and restore all valid payments")
	hidden_a.pressed.emit()
	ok.pressed.emit()
	ok.pressed.emit()
	check(emitted == [["confirm", "1:h", key]], "confirm emits exactly one anonymous key, never slot, face or final wire")
	chooser.dismiss()
	chooser.present(spec, names, text, Vector2i(82, 6), window)
	check(ok.disabled and chooser.cancel(), "new request begins with no pending material; Escape can cancel")
	check(emitted.back() == ["cancel", Vector2i(82, 6)], "cancel emits only its current request stamp")
	chooser.dismiss()
	var title := Dialog.title_art()
	check(title != null and title.get_size() == Vector2(103, 45), "original Daozhuan-specific title art")
	var named: Array[String] = []
	basic.chosen.connect(func(form: String, _stamp: Vector2i, _material: int) -> void: named.append(form))
	basic.present(title, ["shan"], key, -1, window, {"hint": "选择视为使用的牌"})
	var dodge := basic.find_child("Magic_2_0", true, false) as TextureButton
	var fire := basic.find_child("Magic_1_6", true, false) as TextureButton
	check(basic.visible and dodge.visible and not dodge.disabled and fire.visible and fire.disabled,
		"shared Basic-only MagicSkill shows native shapes while disabling unauthorised forms")
	fire.pressed.emit()
	dodge.pressed.emit()
	check(named == ["shan"], "shape chooser emits only the permitted shape, no separate final confirm")
	basic.dismiss()
	chooser.queue_free()
	basic.queue_free()
	await process_frame
	print("PC_DAO_1375_WIDGETS_" + ("PASS" if failures == 0 else "FAIL"))
	quit(int(failures != 0))
