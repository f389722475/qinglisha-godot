extends RefCounted
## The official panel consumes an already-projected notice; it does not
## recompute the server's MVP or accept packet/asset paths from a data pack.
## The offline report has a different title and only counts public events.

const C := preload("res://content/identity_catalog.gd")
const Emblem := preload("res://presentation/original_pc/rank_emblem.gd")
const SIDE := ["lord", "fan", "nei", "draw"]
const DETAIL := ["攻击分数", "治疗分数", "辅助分数", "局势分数", "惩罚扣分"]
const LOCAL_DETAIL := ["造成伤害", "受到伤害", "回复体力", "击败角色", "使用牌数"]


static func _identity_end(view: Dictionary) -> bool:
	return view.get("mode_id", "") == "identity" and view.get("winner", "") in SIDE and (
		view.get("pc_identity_ruleset", "") in [C.PC_CARD_RULES, C.PC_PACKS_RULESET]
		and String(view.get("variant_ruleset", "")).is_empty())


static func _seat(view: Dictionary, id: int) -> Dictionary:
	for entry: Dictionary in view.get("players", []):
		if int(entry.get("id", -1)) == id and not String(entry.get("hero", "")).is_empty():
			return entry
	return {}


static func _base(view: Dictionary, p: Dictionary, retail: bool) -> Dictionary:
	var id := int(p.id)
	var own := id == int(view.get("viewer", 0))
	return {
		"seat": id, "retail": retail, "own": own, "hero": String(p.hero),
		"hero_name": C.player_name(p), "camp": String(C.player_profile(p).get("faction", "")),
		"name": "本地玩家" if own else "席位 %d" % (id + 1),
		"stars": 0, "max_stars": 0,
	}


static func from_notice(view: Dictionary) -> Dictionary:
	# This result-lane contract is opt-in. A future protocol adapter must
	# apply mode/region delay or skip before setting "show". Unsupported
	# result modes stay on their own path even with a stray notice.
	if not _identity_end(view) or view.get("replay", false):
		return {}
	var value: Variant = view.get("pc_mvp_notice")
	if not value is Dictionary:
		return {}
	var notice: Dictionary = value
	if notice.get("show") != true or not notice.get("seatid") is int:
		return {}
	var id := int(notice.seatid)
	if id < 0:
		return {}
	var p := _seat(view, id)
	if p.is_empty():
		return {}
	var profile := _base(view, p, true)
	var name: Variant = notice.get("display_name")
	if name is String and not name.strip_edges().is_empty():
		profile.name = name.strip_edges().replace("\n", " ").left(40)
	if notice.get("stars") is int and notice.get("max_stars") is int:
		profile.max_stars = clampi(int(notice.max_stars), 0, 5)
		profile.stars = clampi(int(notice.stars), 0, profile.max_stars)
	# GameMvpView L42/318 and SgsConfig.OFFICAL_LEVEL_CONFIG. The
	# 9+ legendary bits select separate Spine art, never an ordinary badge.
	var level: Variant = notice.get("officallevel")
	var flag: Variant = notice.get("officalrank")
	if level is int and 0 <= level and level < 100:
		var tier := floori(float(level) / 10.0)
		var kind := Emblem.kind(tier, flag)
		if kind != &"":
			profile.rank_kind = kind
		elif tier < 9 or (flag is int and flag >= 0):
			profile.rank_icon = tier + 1
	if notice.get("mvp_score") is int:
		profile.score = int(notice.mvp_score)
	var src: Variant = notice.get("scoreDetails")
	var rows: Array[Dictionary] = []
	if src is Array:
		for i in mini(src.size(), DETAIL.size()):
			var row: Variant = src[i]
			if row is Dictionary and row.get("score") is int:
				rows.append({"label": DETAIL[i], "value": int(row.score), "best": row.get("isBest", false) == true})
	profile.rows = rows
	return profile


static func from_local_events(view: Dictionary) -> Dictionary:
	# No fake official "attack score", no ranking formula, no account data.
	# Persisting the existing public replay is still the session's job.
	if not _identity_end(view) or view.get("replay", false):
		return {}
	var id := int(view.get("viewer", 0))
	var own := _seat(view, id)
	if own.is_empty() or view.get("events", []).is_empty():
		return {}
	var counts: Array[int] = [0, 0, 0, 0, 0]
	for event: Dictionary in view.events:
		var amount := maxi(0, int(event.get("amount", 0)))
		var actor := int(event.get("actor", -1))
		var target := int(event.get("target", -1))
		match event.get("kind", ""):
			"damage":
				if actor == id and target >= 0 and target != id:
					counts[0] += amount
				if target == id:
					counts[1] += amount
			"heal":
				if actor == id and target >= 0:
					counts[2] += amount
			"death":
				if int(event.get("source", -1)) == id and actor >= 0 and actor != id:
					counts[3] += 1
			"use":
				if actor == id:
					counts[4] += 1
	var rows: Array[Dictionary] = []
	for i in counts.size():
		rows.append({"label": LOCAL_DETAIL[i], "value": counts[i]})
	var profile := _base(view, own, false)
	profile.rows = rows
	return profile
