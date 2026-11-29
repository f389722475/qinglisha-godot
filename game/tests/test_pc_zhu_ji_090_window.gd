extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Real military-8 input and presentation against pinned original-rule fixtures.
const Zhu := preload("res://rules/pc_native_sp_chargeback_rules.gd")
const SWEEP := preload("res://presentation/original_pc/table/static_skin_sweep.gdshader")
var gold := ""
var displayed: Array[Dictionary] = []


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--forms29="): gold = arg.trim_prefix("--forms29=")
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and gold.is_absolute_path() and capture.is_absolute_path()
			and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750),
			"isolated 1334x750 Windows viewport"):
		quit(2)
		return
	var ok := await live_switch()
	if is_instance_valid(host): await end_table()
	if ok: ok = await live_recast()
	if is_instance_valid(host): await end_table()
	print("PC_ZHU_JI_090_WINDOW_", "PASS" if ok and failures == 0 else "FAIL")
	quit(int(not ok or failures > 0))


func from_gold(file: String) -> bool:
	var snapshot: Variant = JSON.parse_string(FileAccess.get_file_as_string(gold.path_join(file)))
	if not check(snapshot is Dictionary and snapshot.form_rules == K.NATIVE_089_CAST_RULES,
			"existing forms29 natural play snapshot " + file): return false
	snapshot.form_rules = K.NATIVE_090_CAST_RULES
	k = REPLAY.start_record(snapshot, true)
	if not check(k != null, "legal fixture reopens with stock forms30 rule gate"): return false
	for command: Dictionary in snapshot.commands:
		if not check(k.submit(int(command.actor), int(command.request_id), int(command.revision), command.option).ok,
				"submit legal fixture prefix " + String(command.option)): return false
	return true


func skill_button(spell: int) -> Button:
	var rows: Array = host.current_view().players[0].get("native_skill_buttons", [])
	for i in rows.size():
		if int(rows[i].spell) == spell:
			return table._standard_skills[i]
	return null


func live_switch() -> bool:
	if not from_gold("15-local-before-mission-dodge.json"): return false
	if not check(decision().kind == "dodge" and decision().actor == 0, "real incoming Sha awaits my Dodge"): return false
	await begin_table()
	host.presentation_events.connect(func(batch: Array[Dictionary], view: Dictionary) -> void:
		displayed.append_array(batch)
		table.show_battle_events(batch, view.fast))
	var seat = table._layout_seats[0]
	var base: Texture2D = seat._portrait.texture
	if not check(base != null and not base.resource_path.ends_with("89001#1.png")
			and seat._huanshi_sign == null and seat._static_skin_switch == null,
			"ordinary portrait before mission, no fake sign or visual"): return false
	await take_photo("01-zhuji-before-damage")
	if not await click(button("Action_pass")): return false
	var missions := displayed.filter(func(e: Dictionary) -> bool: return e.kind == "mission" and e.get("skill") == Zhu.HUAN)
	var damage := displayed.filter(func(e: Dictionary) -> bool: return e.kind == "damage" and e.target == 0)
	var face: Texture2D = seat._portrait.texture
	var fx: Node2D = seat._static_skin_switch
	var declaration := table.get_node_or_null("HuanshiDeclaration_0") as Node2D
	var wipe := seat._portrait.material as ShaderMaterial
	if not check(sends == 1 and accepted and missions.size() == 1 and damage.size() == 1
			and missions[0].seq > damage[0].seq and damage[0].amount == 2
			and face != base and face.resource_path.ends_with("/89001#1.png") and seat._huanshi_sign.visible
			and seat._huanshi_sign.texture.resource_path.ends_with("/state_1571.png")
			and seat._huanshi_sign.position == Vector2(132, 45) and is_instance_valid(fx)
			and declaration != null and declaration.spell_id == 1571 and declaration._timeline != null
			and wipe != null and wipe.shader == SWEEP and skill_button(1572) != null,
			"real damage publishes one original portrait sweep, status image and acquired JianLv"): return false
	await create_timer(0.51).timeout
	var reveal: float = wipe.get_shader_parameter("reveal")
	if not check(reveal > 0.12 and reveal < 0.7 and is_instance_valid(fx), "one active sweep clock reveals part of the new portrait"): return false
	await take_photo("02-zhuji-native-fire-sweep")
	table.show_battle_events(missions, false)
	if not check(seat._static_skin_switch == fx and table.get_node_or_null("HuanshiDeclaration_0") == declaration,
			"same event cannot restart the sweep/declaration"): return false
	await create_timer(0.72).timeout
	if not check(is_instance_valid(fx) and float(wipe.get_shader_parameter("reveal")) > reveal,
			"next loop frame advances the same sweep without replaying damage"): return false
	await take_photo("06-zhuji-sweep-near-top")
	await create_timer(0.88).timeout
	if not check(not is_instance_valid(fx) and not is_instance_valid(declaration)
			and seat._static_skin_switch == null and seat._portrait.material == seat._origin.material
			and seat._portrait.texture == face and seat.accessibility_name.begins_with("施绩")
			and host.current_view().players[0].hero == H.key(890),
			"sweep cleans transient state and shows the source replacement name without replacing the hero"): return false
	await take_photo("03-zhuji-completed-face-and-sign")
	if not check(REPLAY.validate_replay(k.replay_record(), true).ok, "committed damage is strict-replayable"): return false
	await end_table()
	await begin_table()
	seat = table._layout_seats[0]
	return check(seat._portrait.texture == face and seat._huanshi_sign.visible and seat._static_skin_switch == null,
		"restored snapshot renders completed form/sign without replaying the live transition")


func live_recast() -> bool:
	if not from_gold("08-self-seat-old-two-wine-offers.json"): return false
	await begin_table()
	var d := decision()
	if not await click(skill_button(1571)): return false
	var one := hand(28)
	var two := hand(30)
	var confirm := button("ConfirmAction")
	if not check(sends == 0 and d.request_id == decision().request_id and one != null and two != null
			and confirm != null and confirm.disabled, "skill opens the native same-request editor before any commit"): return false
	await take_photo("04-zhuji-open-wine-editor")
	if not (await click(one) and await click(two) and await click(two)): return false
	if not check(sends == 0 and one.selected and not two.selected,
			"two real Wines can be independently toggled, no authority move during edit"): return false
	if not await click(button("SkillCancel")): return false
	if not check(sends == 0 and not one.selected and not two.selected and d.request_id == decision().request_id,
			"cancel discards the local draft, no card move and no new request"): return false
	if not (await click(skill_button(1571)) and await click(one) and await click(two)): return false
	await take_photo("05-zhuji-two-wine-confirm")
	if not await click(button("ConfirmAction")): return false
	return check(sends == 1 and accepted and hand(28) == null and hand(30) == null
		and 28 in k._discard and 30 in k._discard and not decision().get("pc_material_play", {}).has(Zhu.HUAN)
		and REPLAY.validate_replay(k.replay_record(), true).ok, "one confirm recasts both Wines, clears the draft and preserves strict replay")
