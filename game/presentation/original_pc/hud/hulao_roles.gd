extends RefCounted
## Presentation of the four public roles already produced by the Hulao card lab.
## No rearrangement of actual seat IDs, rewards, hero lineup or combat rules.
const Variant := preload("res://content/pc_card_variants.gd")
const Assets := preload("res://appearance/local_resources.gd")
const ART := "original_pc/front/activity_hulao/"
const MODE := Variant.HULAO_MODE
const LABELS := {"hulao_lead":"大将","hulao_ally":"先锋","hulao_boss":"首领"}
const BADGES := {"hulao_lead":"hlg_blue_dajiang","hulao_ally":"hlg_blue_xianfeng","hulao_boss":"hlg_red_lv"}
const DEAD := {"hulao_lead":"dead_dajiang","hulao_ally":"dead_xianfeng","hulao_boss":"dead_lvbu"}
# Table positions are right, centre, left. Original Section 4, viewer 大将:
# SgsConfig 757–761, 775–860 + HulaoController 337–353. Adapt role slots,
# not the original online raw seat indices nor the simulator's turn order.
const DISPLAY_ORDER := [0, 2, 3, 1]

static func role_label(role: String, fallback := "") -> String:
	return str(LABELS.get(role, fallback))

static func art_for(role: String, defeated := false) -> Texture2D:
	var key := str((DEAD if defeated else BADGES).get(role,""))
	return Assets.get_local(ART+key+".png") as Texture2D if not key.is_empty() else null

static func counts(players: Array) -> String:
	var coalition := 0
	for p: Dictionary in players:
		if p.get("alive", false) and p.get("role") in ["hulao_lead","hulao_ally"]:
			coalition += 1
	# TableInfo L2532–2555: count surviving coalition, but show one boss.
	return "联军×%d　首领×1" % coalition

static func goal(role: String) -> String:
	return "击败大将获胜" if role=="hulao_boss" else "击败首领获胜"

static func outcome(role: String, winner: String) -> String:
	if winner=="draw":return "draw"
	return "victory" if (winner=="boss" and role=="hulao_boss") or (winner=="coalition" and role in ["hulao_lead","hulao_ally"]) else "fail"

static func winner_label(winner: String) -> String:
	return str({"boss":"首领方","coalition":"联军"}.get(winner,""))
