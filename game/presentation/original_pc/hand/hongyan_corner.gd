extends RefCounted
## The printed point ink and the active flag are independent in PlayCardUI.
## Server-effective suit is never altered by this local hand presentation.

const ACTIVE_REQUESTS := ["play", "discard", "dodge", "duel", "aoe_sha", "aoe_shan",
	"rescue", "counter", "collateral_sha", "fire_pay"]
const OWN_MATERIAL_ACTIONS := ["use", "use_sha", "respond", "discard", "give", "give_card", "pc_rende_gift"]


static func allow_heart(decision: Dictionary, viewer: int, held: Dictionary) -> bool:
	# GameTableController.isHongYanActionType: USE, PLAY, DISCARD, GIVE.
	# Read/show/other-hand browsing are not material-consuming actions.
	if int(decision.get("actor", -1)) != viewer:
		return false
	if decision.get("kind") in ACTIVE_REQUESTS:
		return true
	for op: Dictionary in decision.get("options", []):
		if op.get("action") in OWN_MATERIAL_ACTIONS and held.has(int(op.get("card", -1))):
			return true
	return false


static func paint(card: Dictionary, enabled: bool) -> Dictionary:
	if not card.get("pc_hongyan_hand", false):
		return card
	var face := card.duplicate()
	face.pc_corner = {"suit": "heart" if enabled else "spade", "ink_suit": "spade"}
	return face
