extends RefCounted
## Offline terminal mapping for the actual country rule projection, not the
## paid/progression scoreboard or an invented native server response.

const C := preload("res://content/identity_catalog.gd")
const ART := "original_pc/mode_results/"
const MODE := "guozhan"
const NAMES := {
	C.Guozhan.RULESET: "经典国战", C.Shibei.RULESET: "国战势备", C.Relics.RULESET: "国战势备",
	C.Factions.RULESET: "国战势力锦囊", C.Buchen.RULESET: "国战不臣篇",
}
const CAMPS := {"wei": "魏", "shu": "蜀", "wu": "吴", "qun": "群"}


static func mode_name(view: Dictionary) -> String:
	var id := String(view.get("country_ruleset", C.Guozhan.RULESET))
	if id in C.Junwei.RULESETS:
		return "国战君威"
	return String(NAMES.get(id, "国战"))


static func outcome_for(camp: String, winner: String) -> String:
	if winner == "draw":
		return "draw"
	# An independent wild camp is unique to its seat. The common wild glyph
	# is not a team ID and a concealed empty camp can never match.
	return "victory" if not camp.is_empty() and camp == winner else "fail"


static func label_for(camp: String) -> String:
	if camp.begins_with("wild_") and camp.trim_prefix("wild_").is_valid_int():
		return "野心家"
	return String(CAMPS.get(camp, "未确定"))


static func winner_label(winner: String) -> String:
	if winner.begins_with("wild_"):
		var seat := winner.trim_prefix("wild_")
		if seat.is_valid_int():
			return "野心家（%d号位）" % (int(seat) + 1)
	return label_for(winner)


static func crest(camp: String) -> String:
	if CAMPS.has(camp):
		return ART + "game_fig_gz_%s.png" % camp
	if label_for(camp) == "野心家":
		return ART + "game_fig_gz_ye.png"
	return ""


static func pair_name(seat: Dictionary, key: String) -> String:
	var id := String(seat.get(key, ""))
	if id.is_empty():
		return "未明置"
	for roster: Dictionary in [C.Junwei.HEROES, C.Buchen.HEROES, C.Factions.HEROES, C.HEROES]:
		if roster.has(id):
			return String(roster[id].name)
	return "未知武将"


static func generals(seat: Dictionary) -> String:
	return "%s\n%s" % [pair_name(seat, "gz_main"), pair_name(seat, "gz_vice")]
