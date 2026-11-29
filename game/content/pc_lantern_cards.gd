extends RefCounted
## 4.6.1.0 Cards ID 5233/5234 (spell 4002). Use a validated local
## question bank; the retail question text is not a source dependency.

const RULESET := "identity-native-lantern-cards-lab-0.1"
const MODE := "lantern_cards_lab"
const RIDDLE := "ec_dengmi"
const PRINTS := [["heart", 3, RIDDLE], ["heart", 4, RIDDLE]]
const CARDS := {RIDDLE: {"name": "灯谜", "kind": "basic",
	"desc": "其他在场角色同时作答。第一个答对者得三点灵力，其他答对者得一点。答错或不答者随机弃一张牌，无牌则受一点伤害。答错不少于答对时，你得一点灵力并摸一张。可重铸。"}}


static func _number(n: Variant, low: int, high: int) -> bool:
	return (n is int or n is float) and n >= low and n <= high and float(int(n)) == float(n)


static func normalize_bank(value: Variant) -> Array:
	if not value is Array or value.is_empty() or value.size() > 128:
		return []
	var clean: Array[Dictionary] = []
	var seen := {}
	for row in value:
		if (not row is Dictionary or row.size() != 4 or not _number(row.get("id"), 1, 10000)
				or not _number(row.get("correct"), 1, 3) or not row.get("text") is String
				or row.text.strip_edges().is_empty() or row.text.length() > 512
				or not row.get("options") is Array or row.options.size() != 3
				or seen.has(int(row.id))):
			return []
		var choices: Array[String] = []
		for opt in row.options:
			if not opt is String or opt.strip_edges().is_empty() or opt.length() > 64 or choices.has(opt.strip_edges()):
				return []
			choices.append(opt.strip_edges())
		seen[int(row.id)] = true
		clean.append({"id": int(row.id), "text": row.text.strip_edges(), "options": choices, "correct": int(row.correct)})
	clean.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
	return clean
