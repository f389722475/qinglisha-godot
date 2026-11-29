extends RefCounted
## Public-event predicates shared by the PC picture and sound. No renderer or assets.
const Cards := preload("res://content/identity_catalog.gd")
const GROUP_DAMAGE := ["nanman", "wanjian"]
const WUYI_KEY := "shi_wuyi"
const WUYI_HERO := "pc_hero_925"
const WUYI_SPELL := 1673
const WUYI_VIRTUAL_INDEX := 5
const WUYI_PROGRESS := [1, 3, 2, 4] # No limit (3) precedes distance (2).

static func has_ordinary_committed_ray(event: Dictionary) -> bool:
	var card: String = event.get("card", "")
	if (event.get("kind") != "use" or card not in ["sha", "juedou", "guohe"]
			or event.get("virtual", false) or event.has("source_skill")
			or not String(event.get("skill_form", "")).is_empty()):
		return false
	var shown: Variant = event.get("shown")
	return shown is Dictionary and shown.get("type") == card and int(shown.get("id", -1)) >= 0


static func is_plain_sha_damage(event: Dictionary) -> bool:
	return (event.get("kind") == "damage" and event.get("card") == "sha"
		and not event.has("nature") and (int(event.get("amount", 0)) == 1 or event.get("military", false)))


static func absorbed_shield(event: Dictionary) -> int:
	return maxi(0, int(event.get("shield_absorbed", 0))) if event.get("kind") == "damage" and not event.get("virtual_damage", false) else 0


# Zone/rule effects without actual HP loss never consume an HP pip.
static func hp_lost(event: Dictionary) -> int:
	return 0 if event.get("virtual_damage", false) else maxi(0, int(event.get("hp_loss", event.get("amount", 0))))


static func hp_recipient(event: Dictionary) -> int:
	return int(event.get("target", event.get("actor", -1) if event.get("kind") == "hp_loss" else -1))


# GameTableController 15910/15976/16020–16021 and GamePlaytime.lua.
# Normal, elemental and direct Lightning reports use different native HP
# cues. A displayed special-group hit bypasses the NORMAL branch; use the
# existing local presentation beat for an offline group batch only.
static func card_hp_cue_ms(event: Dictionary) -> int:
	if (event.get("kind") != "damage" or (hp_lost(event) <= 0 and absorbed_shield(event) <= 0)
			or int(event.get("native_animation_spell_id", 0)) > 0):
		return 0
	var card: String = event.get("card", "")
	var nature: String = event.get("nature", "")
	var lead := 100 if uses_damage_blast(event) else 0
	if card in GROUP_DAMAGE:
		return 150 + lead if nature in ["", "normal"] else 0
	match nature:
		"", "normal": return 150 + lead
		"fire": return 200 + lead
		"thunder": return (200 if is_direct_lightning(event) else 100) + lead
	return 0


static func is_direct_lightning(event: Dictionary) -> bool:
	return event.get("card") == "shandian" and event.get("nature") == "thunder" and not event.has("chain_from")


static func is_card_hp_hit(event: Dictionary) -> bool:
	return event.get("kind") == "damage" and hp_lost(event) > 0 \
		and not Cards.definition(String(event.get("card", ""))).is_empty()


## GameTableController L15992-L15998: a real 2+ sourced hit is not
## restricted to Wine or Sha. Tagged special effects keep their own path.
static func uses_damage_blast(event: Dictionary) -> bool:
	return (event.get("kind") == "damage" and int(event.get("amount", 0)) >= 2
		and int(event.get("actor", -1)) >= 0 and int(event.get("target", -1)) >= 0
		and int(event.get("native_animation_spell_id", 0)) <= 0
		and (hp_lost(event) > 0 or absorbed_shield(event) > 0))


static func is_wine_strike(event: Dictionary) -> bool:
	return (event.get("kind") == "damage" and event.get("card") == "sha"
		and int(event.get("amount", 0)) == 2 and (event.has("wine_boost") or event.has("chain_from")))


static func wuyi_progress_index(count: int) -> int:
	return WUYI_PROGRESS[count - 1] if count >= 1 and count <= WUYI_PROGRESS.size() else 0


static func is_wuyi_virtual(event: Dictionary, seats: int) -> bool:
	var actor := int(event.get("actor", -1))
	var card := String(event.get("card", ""))
	var genuine: bool = (event.get("kind") == "use" and card == "sha" and event.get("nature", "") in ["", "fire", "thunder"]
		or event.get("kind") == "respond" and card == "shan" and event.get("nature", "") == "")
	return (actor >= 0 and actor < seats and genuine and event.get("skill_form") == WUYI_KEY
		and event.get("virtual", false) and event.get("materials") == [] and not event.has("shown"))


static func _wuyi_owner(actor: int, players: Array) -> bool:
	return actor >= 0 and actor < players.size() and players[actor].get("hero") == WUYI_HERO


static func is_wuyi_cast(event: Dictionary, players: Array) -> bool:
	return is_wuyi_virtual(event, players.size()) and _wuyi_owner(int(event.actor), players)


## The declaration is authoritative even across a separate Zhuque request.
## Unlike is_wuyi_cast (played-card lane), this keeps the originally chosen subtype.
static func wuyi_declaration(event: Dictionary, players: Array) -> Dictionary:
	if (event.get("kind") != "skill" or event.get("skill") != WUYI_KEY
		or event.get("native_spell_id") != WUYI_SPELL or not _wuyi_owner(int(event.get("actor", -1)), players)):
		return {}
	var declaration: Variant = event.get("pc_wuyi_cast")
	if not declaration is Dictionary or not declaration.has("nature"):
		return {}
	var nature: Variant = declaration.nature
	if (declaration.get("effect") == "sha" and nature in ["", "fire", "thunder"]
		or declaration.get("effect") == "shan" and nature == ""):
		return declaration
	return {}


## Mapping of published, accepted events only. No event or command is inserted
## into the rules stream. Retail ShiWuYi:521-523 / GameAnimLogic:1641-1652.
static func wuyi_voice_cues(events: Array[Dictionary], players: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in events.size():
		var event := events[i]
		var actor := int(event.get("actor", -1))
		if not _wuyi_owner(actor, players):
			continue
		var index := 0
		if event.kind == "skill_progress" and event.get("skill") == WUYI_KEY:
			index = wuyi_progress_index(int(event.get("amount", 0)))
		elif not wuyi_declaration(event, players).is_empty():
			index = WUYI_VIRTUAL_INDEX
		if index > 0:
			if result.is_empty(): result = events.duplicate()
			var cue := event.duplicate()
			cue.kind = "skill"
			cue.native_spell_id = WUYI_SPELL
			cue.native_sound_time = index
			result[i] = cue
	return events if result.is_empty() else result


## A public gain, mark or form transition can carry a native announcement.
## Project only that event for the two presentation consumers; never mutate
## the log or append another rules activation. Untagged streams are unchanged.
static func original_pc_cues(events: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in events.size():
		var e := events[i]
		if e.kind!="native_form_cue" and (e.kind not in ["gain", "skill_mark", "general_store"] or not e.get("native_skill_cue", false)):
			continue
		if result.is_empty():
			result = events.duplicate()
		result[i] = e.duplicate()
		result[i].kind = "skill"
	return events if result.is_empty() else result
