extends RefCounted
## Replay schemas are mode-bound; v1 identity records retain their original fingerprints.

const Kernel := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Duel := preload("res://rules/dianjiang_rules.gd")
const Army := preload("res://content/pc_military_identity.gd")
const LordFirst := preload("res://rules/army_lord_first.gd")
const Gz := preload("res://content/pc_guozhan.gd")
const Practice := preload("res://content/pc_country_practice.gd")
const Packs := preload("res://content/data_pack_format.gd")
const Rng := preload("res://rules/match_rng.gd")
const REPLAY_LIMIT := Kernel.REPLAY_LIMIT
const GZ_DECKS := {Gz.RULESET: Gz.DECK_SHA, Practice.RULESET: Practice.DECK_SHA,
	Practice.FIERCE_RULESET: Practice.DECK_SHA, Practice.WEI_RULESET: Practice.DECK_SHA,
	Practice.WEI_COMPLETE_RULESET: Practice.DECK_SHA, Practice.SHU_RULESET: Practice.DECK_SHA, Practice.WU_RULESET: Practice.DECK_SHA,
	Practice.QUN_RULESET: Practice.DECK_SHA,
	C.Shibei.RULESET: C.Shibei.DECK_SHA,
	C.Relics.RULESET: C.Relics.DECK_SHA, C.Factions.RULESET: C.Factions.DECK_SHA, C.Buchen.RULESET: C.Buchen.DECK_SHA,
	C.Junwei.RULESET_V1: C.Junwei.DECK_SHA, C.Junwei.RULESET: C.Junwei.DECK_SHA}
const IDENTITY_V2_SCHEMAS := [C.OPENING_RULESET, C.PC_AOE_RULESET, C.PC_HARVEST_RULESET,
	C.PC_TAOYUAN_RULESET, C.PC_DELAY_RULESET, C.PC_SUPPLY_RULESET, C.PC_LIGHTNING_RULESET,
	C.PC_SNATCH_RULESET, C.PC_COLLATERAL_RULESET, C.PC_FIRE_ATTACK_RULESET, C.PC_CHAIN_RULESET,
	C.PC_ELEMENTAL_SHA_RULESET, C.PC_WINE_RULESET, C.PC_MILITARY_RULESET, C.PC_SKILLS_RULESET, C.PC_CARD_RULES, C.PC_PACKS_RULESET]


static func mode_id(record: Dictionary) -> String:
	var mode: Variant = record.get("mode")
	if mode==Kernel.Sup.ID:
		return mode if record.get("schema")==2 and record.get("ruleset")==Kernel.Sup.RULESET and record.get("print_sha256")==Kernel.Sup.T.PRINT_SHA256 and record.get("hero")==Kernel.Sup.TOKEN else ""
	if mode is String and Army.MODES.has(mode):
		return mode if (record.get("schema") == 2 and record.get("deck_sha256") == Army.Prints.SHA256
			and (record.get("ruleset") == Army.MODES[mode].ruleset
				or not Kernel.native_hero_revision(mode, record.get("ruleset")).is_empty())) else ""
	if record.get("schema") == 1 and record.get("ruleset") == C.RULESET:
		return "identity"
	if record.get("schema") == 2 and record.get("ruleset") == Duel.RULESET and record.get("mode") == Duel.ID:
		return Duel.ID
	var country: Variant = record.get("ruleset")
	if (record.get("schema") == 2 and record.get("mode") == Gz.ID and GZ_DECKS.has(country)
			and record.get("deck_sha256") == GZ_DECKS[country]):
		return Gz.ID
	if (record.get("schema") == 2 and record.get("ruleset") in IDENTITY_V2_SCHEMAS
			and record.get("mode") == "identity"):
		return "identity"
	if record.get("schema") == 2 and C.is_card_lab(str(record.get("ruleset", ""))):
		var rule: String = record.ruleset
		var expected := C.card_lab_mode(rule)
		if record.get("mode") == expected:
			if C.Events.is_yuanshou(rule) and record.get("deck_sha256") != C.Events.DECK_SHA[rule]:
				return ""
			if rule in C.Midautumn.RULESETS and record.get("deck_sha256") != C.Midautumn.deck_pin(rule):
				return ""
			return expected
	return ""


static func start_record(record: Dictionary, allow_identity_fixture: bool, catalog: Variant = null) -> Kernel:
	var mode := mode_id(record)
	if mode.is_empty() or not Kernel._whole(record.get("seed"), 1, Rng.STATE_COUNT) or not record.get("hero") is String:
		return null
	if not record.get("setup") is Dictionary:
		return null
	var config: Dictionary = record.setup
	if record.ruleset == C.PC_PACKS_RULESET:
		var refs: Variant = record.get("packs")
		if not Packs.valid_refs(refs):
			return null
		if catalog == null and refs.is_empty():
			catalog = Packs.EMPTY
		if not catalog is Dictionary or catalog.get("packages") != refs:
			return null
	elif record.has("packs") or catalog != null:
		return null
	var sim := Kernel.new()
	if record.has("form_rules"):
		if not record.form_rules is String or record.form_rules not in [Kernel.NATIVE_115_EQUIP_MATERIAL_RULES,Kernel.NATIVE_114_PHASE_DISCARD_RULES,Kernel.NATIVE_113_HAND_EXCHANGE_RULES,Kernel.NATIVE_112_SHIDI_RULES,Kernel.NATIVE_111_CAST_RULES,Kernel.NATIVE_110_CAST_RULES,Kernel.NATIVE_109_CAST_RULES,Kernel.NATIVE_108_CAST_RULES,Kernel.NATIVE_107_CAST_RULES,Kernel.NATIVE_106_CAST_RULES,Kernel.NATIVE_105_CAST_RULES,Kernel.NATIVE_104_CAST_RULES,Kernel.NATIVE_102_CAST_RULES,Kernel.NATIVE_101_CAST_RULES,Kernel.NATIVE_100_CAST_RULES,Kernel.NATIVE_099_CAST_RULES,Kernel.NATIVE_097_CAST_RULES,Kernel.NATIVE_095_CAST_RULES,Kernel.NATIVE_092_CAST_RULES,Kernel.NATIVE_091_CAST_RULES,Kernel.NATIVE_090_CAST_RULES,Kernel.NATIVE_089_CAST_RULES,Kernel.NATIVE_088_CAST_RULES,Kernel.NATIVE_087_CAST_RULES,Kernel.NATIVE_086_CAST_RULES,Kernel.NATIVE_084_CAST_RULES,Kernel.NATIVE_083_CAST_RULES,Kernel.NATIVE_082_CAST_RULES,Kernel.NATIVE_081_CAST_RULES,Kernel.NATIVE_079_CAST_RULES,Kernel.NATIVE_078_CAST_RULES,Kernel.NATIVE_077_CAST_RULES,Kernel.NATIVE_076_CAST_RULES,Kernel.MOU_LUOSHEN_ANCHOR_RULES,Kernel.CUIFU_XIUGE_FORM_RULES,Kernel.STUPA_JIEBIAN_FORM_RULES,Kernel.SHI_ZHANLIE_FORM_RULES,Kernel.SHI_TAISHICI_FORM_RULES,Kernel.SHI_WEIYAN_FORM_RULES,Kernel.SHI_ZHOUYU_FORM_RULES,Kernel.MOU_DECLARATION_RULES,Kernel.PAIRED_DECLARATION_RULES,Kernel.COMMITTED_PASSIVE_RULES,Kernel.FORM_RULES,Kernel.SUCCESSION_RULES,Kernel.REACTION_RULES,Kernel.CONTESTED_RULES,Kernel.ARMOR_RETRIAL_RULES,Kernel.LIVE_TRAIT_RULES,Kernel.HISTORIC_FORM_RULES] or not Army.MODES.has(mode):
			return null
		if Kernel.native_hero_revision(mode, record.ruleset) != Kernel.HeroBatch.REVISION_B5_V1:
			return null
	sim._military_form_revision = record.get("form_rules","")
	if mode==Kernel.Sup.ID:
		if not allow_identity_fixture and config.keys().any(func(k:Variant)->bool:return k not in ["first"]):return null
		if not sim.start_native_1v1(int(record.seed),config):return null
	elif Army.MODES.has(mode):
		# A published single policy token is a real local option, not authorization for a custom deck / seat / server pool.
		var revision := Kernel.native_hero_revision(mode, record.ruleset)
		var opening_redraw := "disabled"
		if config.has("opening_redraw"):
			if mode != Army.EIGHT or revision != Kernel.HeroBatch.REVISION_B5_V1 or config.opening_redraw != Army.LOCAL_OPENING_REDRAW:
				return null
			opening_redraw = Army.LOCAL_OPENING_REDRAW
			config = config.duplicate()
			config.erase("opening_redraw")
		var published: bool = config.size()==1 and config.has("avatar_policy") and record.hero in [Kernel.HeroBatch.key(56), Kernel.HeroBatch.key(480)]
		var drafted := LordFirst.declared(config,mode,revision,record.hero)
		if not (allow_identity_fixture or config.is_empty() or published or drafted):
			return null
		if not revision.is_empty():
			if not sim.start_military_hero_batch(int(record.seed), record.hero, mode, config, revision, opening_redraw):
				return null
		elif published or not sim.start_military_identity(int(record.seed), record.hero, mode, config):
			return null
	elif mode == Duel.ID:
		if config.size() != 2 or not config.get("opponent") is String or not config.get("goes_first") is bool:
			return null
		if not sim.start_dianjiang(int(record.seed), record.hero, config.opponent, config.goes_first):
			return null
	elif mode == Gz.ID:
		if record.ruleset in Practice.RULESETS:
			if not config.get("gz_deputy") is String or (not allow_identity_fixture and config.size() != 1):
				return null
			if not sim.start_country_practice(int(record.seed), record.hero, config.gz_deputy, config, record.ruleset):
				return null
			return sim
		if not (allow_identity_fixture or config.is_empty()):
			return null
		if record.ruleset in C.Junwei.RULESETS:
			if not sim.start_junwei(int(record.seed), record.hero, config, record.ruleset):
				return null
		elif record.ruleset == C.Buchen.RULESET:
			if not sim.start_buchen(int(record.seed), record.hero, config):
				return null
		elif record.ruleset == C.Factions.RULESET:
			if not sim.start_guozhan_factions(int(record.seed), record.hero, config):
				return null
		elif record.ruleset == C.Relics.RULESET:
			if not sim.start_shibei_relics(int(record.seed), record.hero, config):
				return null
		elif record.ruleset == C.Shibei.RULESET:
			if not sim.start_shibei(int(record.seed), record.hero, config):
				return null
		elif not sim.start_guozhan(int(record.seed), record.hero, config):
			return null
	elif C.is_card_lab(record.ruleset):
		if config.get("opening_redraw") != "disabled":
			return null
		config = config.duplicate()
		config.erase("opening_redraw")
		if not (allow_identity_fixture or config.is_empty()) or not sim.start_card_lab(int(record.seed), record.hero, record.ruleset, config):
			return null
	elif record.ruleset in IDENTITY_V2_SCHEMAS:
		var policy: Variant = config.get("opening_redraw")
		var pc_aoe: bool = record.ruleset != C.OPENING_RULESET
		if not policy is String or (policy == "disabled" and not pc_aoe) or not C.OPENING_REDRAW_LIMITS.has(policy):
			return null
		config = config.duplicate()
		config.erase("opening_redraw")
		if not (allow_identity_fixture or config.is_empty()) or not sim.start_match(int(record.seed), record.hero,
				config, policy, pc_aoe, record.ruleset == C.PC_HARVEST_RULESET, record.ruleset == C.PC_TAOYUAN_RULESET,
				record.ruleset == C.PC_DELAY_RULESET, record.ruleset == C.PC_SUPPLY_RULESET,
				record.ruleset == C.PC_LIGHTNING_RULESET, record.ruleset == C.PC_SNATCH_RULESET,
				record.ruleset == C.PC_COLLATERAL_RULESET, record.ruleset == C.PC_FIRE_ATTACK_RULESET,
				record.ruleset == C.PC_CHAIN_RULESET, record.ruleset == C.PC_ELEMENTAL_SHA_RULESET,
				record.ruleset == C.PC_WINE_RULESET, record.ruleset == C.PC_MILITARY_RULESET, record.ruleset == C.PC_SKILLS_RULESET,
				record.ruleset == C.PC_CARD_RULES, catalog):
			return null
	elif not (allow_identity_fixture or config.is_empty()) or not sim.start_match(int(record.seed), record.hero, config):
		return null
	return sim


static func validate_replay(record: Dictionary, allow_identity_fixture := true, catalog: Variant = null) -> Dictionary:
	if mode_id(record).is_empty():
		return {"ok": false, "reason": "录像格式或规则版本不匹配。"}
	if not record.get("commands") is Array or record.commands.size() > REPLAY_LIMIT:
		return {"ok": false, "reason": "录像数据不完整或超出限制。"}
	var sim := start_record(record, allow_identity_fixture, catalog)
	if sim == null:
		return {"ok": false, "reason": "无法恢复录像的初始牌局。"}
	var seats: int = sim.view_for(0).players.size()
	for cmd in record.commands:
		if not cmd is Dictionary or not cmd.get("option") is String:
			return {"ok": false, "reason": "录像含有无效指令。"}
		if not Kernel._whole(cmd.get("actor"), 0, seats - 1) or not Kernel._whole(cmd.get("request_id"), 1, REPLAY_LIMIT + 1) or not Kernel._whole(cmd.get("revision"), 0, REPLAY_LIMIT):
			return {"ok": false, "reason": "录像含有无效座位或请求编号。"}
		if not sim.submit(int(cmd.actor), int(cmd.request_id), int(cmd.revision), cmd.option).ok:
			return {"ok": false, "reason": "录像指令和重算的合法选项不一致。"}
	var digest := sim.fingerprint()
	if digest != record.get("hash"):
		return {"ok": false, "reason": "录像终态校验不一致。"}
	return {"ok": true, "hash": digest, "winner": sim.view_for(0).winner}
