extends RefCounted
## One deterministic local lord selection, sampled before the human offers.
## No faction/hero information of other dark seats enters the front projection.
const Army := preload("res://content/pc_military_identity.gd")
const Rng := preload("res://rules/match_rng.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const SCHEME := "pc_lord_first_v1"
const GOD_FACTIONS := ["魏", "蜀", "吴", "群"]
# Stable offline bot menu: base versions with implemented lord skills.
# This is not a claim about the service's owned-general draw probabilities.
const LORD_BOT_MENU := ["pc_hero_1","pc_hero_8","pc_hero_15"]


static func public_opening(seed_value: int) -> Dictionary:
	if seed_value < 1 or seed_value > Rng.STATE_COUNT: return {}
	var rng := Rng.new(seed_value)
	var roles := Army.roles(Army.EIGHT)
	rng.shuffle(roles)
	var lord := roles.find("zhu")
	return {"self_role":roles[0], "lord_seat":lord,
		"lord_hero":"" if lord == 0 else LORD_BOT_MENU[rng.pick(LORD_BOT_MENU.size())]}


static func can_choose_faction(hero: String) -> bool:
	var profile := Heroes.profile(hero)
	return (profile.get("faction") == "神" and not profile.has("faction_choices")
		and not profile.has("faction_forms"))


static func declared(setup: Dictionary, mode: String, revision: String, hero: String) -> bool:
	if (mode != Army.EIGHT or revision != Heroes.REVISION_B5_V1 or setup.get("pregame") != SCHEME
			or setup.keys().any(func(k: Variant) -> bool: return k not in ["pregame","avatar_policy","god_faction"])):
		return false
	# The key is absent on older recordings. A chosen faction is a real pre-deal
	# input for the local god, not a fixture override or a hero rules revision.
	if setup.has("god_faction"):
		return (not setup.has("avatar_policy") and can_choose_faction(hero)
			and setup.god_faction is String and setup.god_faction in GOD_FACTIONS)
	return true
