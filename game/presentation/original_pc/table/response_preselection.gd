extends RefCounted
## Original GameTableController.checkAutoPlay L8889–8943 and
## SelfPlayView.autoSelectCard L1882–1897. Only returns a local selection;
## an enabled Confirm button still owns the eventual ChoiceRequest.

const ORDINARY := {
	"dodge": {"sha": "shan", "wanjian": "shan"},
	"duel": {"juedou": "sha"},
	"aoe_sha": {"nanman": "sha"},
}


static func pick(view: Dictionary) -> Dictionary:
	var decision: Dictionary = view.get("decision", {})
	if view.get("replay", false) or not String(view.get("winner", "")).is_empty() \
			or int(decision.get("actor", -1)) != 0 or decision.has("remaining"):
		return {}
	var kind := String(decision.get("kind", ""))
	var effect := String(decision.get("effect", ""))
	var response := String(ORDINARY.get(kind, {}).get(effect, ""))
	if kind == "rescue" and _own_rescue(view, int(decision.get("target", -1))):
		response = "tao"
	if response.is_empty():
		return {}

	var eligible := {}
	for choice: Dictionary in decision.get("options", []):
		if choice.get("action") == "respond" and choice.get("effective") == response \
				and choice.get("skill") == "" and not choice.has("borrowed_from"):
			eligible[int(choice.get("card", -1))] = choice
	# The server/kernel offered these choices. Intersect them with real,
	# naturally matching cards in our own hand, in the visible hand's order.
	for card: Dictionary in view.get("hand", []):
		var id := int(card.get("id", -1))
		if id >= 0 and card.get("type") == response and eligible.has(id):
			return eligible[id]
	return {}


static func _own_rescue(view: Dictionary, target: int) -> bool:
	var players: Array = view.get("players", [])
	if target < 0 or target >= players.size() or not bool(players[target].get("alive", false)):
		return false
	if target == 0:
		return true
	# GameTableController.isOwnSide L15269–15314 uses revealed roles
	# in identity play; never infer an unknown role or inspect authority state.
	var own := String(players[0].get("role", ""))
	var known := String(players[target].get("role", ""))
	return (own in ["zhu", "zhong"] and known in ["zhu", "zhong"]) or (own == "fan" and known == "fan")
