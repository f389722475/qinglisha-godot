extends RefCounted
## Selection/deployment controller of PC 4.6.1.0, model 30/section 4.
## The match host supplies each observed ask-seat. A pick schedule or a
## market shuffle must not be inferred from the six slots in the dialog.
const Table := preload("res://content/pc_native_1v1_table.gd")
const PRIVATE_COUNT := 3
const FACE_UP_PICKS := 3
const DEPLOY_LIMIT := 3

var phase := "new"
var winner := -1
var asked_seat := -1
var _field_started := false
var _private := [[],[]]
var _market:Array=[]
var _picks := [[],[]]
var _deployed := [[],[]]
var _fallen := [[],[]]
var _current := [0,0]

static func _seat(value:int)->bool:
	return value==0 or value==1

# Inputs are native IDs already offered for this match, never ID1v1
# aliases from the standard general catalog. A failed offer is atomic.
func open_draft(private_hands:Array,market:Array)->bool:
	if phase!="new" or private_hands.size()!=2 or market.size()<2*FACE_UP_PICKS:return false
	var seen:Dictionary={}
	for seat in 2:
		if not private_hands[seat] is Array or private_hands[seat].size()!=PRIVATE_COUNT:return false
	for pool:Array in [private_hands[0],private_hands[1],market]:
		for id in pool:
			if typeof(id)!=TYPE_INT or id not in Table.ELIGIBLE or seen.has(id):return false
			seen[id]=true
	_private=private_hands.duplicate(true)
	_market=market.duplicate()
	phase="draft"
	return true

func request_pick(seat:int)->bool:
	if not _seat(seat) or phase!="draft" or asked_seat!=-1 or _picks[seat].size()>=FACE_UP_PICKS:return false
	asked_seat=seat
	return true

func take_public(seat:int,id:int)->bool:
	if not _seat(seat) or phase!="draft" or asked_seat!=seat or id not in _market:return false
	if id in _picks[0] or id in _picks[1]:return false
	_picks[seat].append(id)
	asked_seat=-1
	if _picks[0].size()==FACE_UP_PICKS and _picks[1].size()==FACE_UP_PICKS:phase="deployment"
	return true

# New1v1SelectCharacterDlg:54–74 joins three private slots and three
# public picks. New1v1Controller:319–329 and 354–367 exclude every general
# who has already appeared, not merely the currently active general.
func available(seat:int)->Array:
	if not _seat(seat):return []
	var reserve:Array=_private[seat].duplicate()
	reserve.append_array(_picks[seat])
	return reserve.filter(func(id:int)->bool:return id not in _deployed[seat])

func active(seat:int)->int:
	return int(_current[seat]) if _seat(seat) else 0

func can_deploy(seat:int)->bool:
	return _seat(seat) and phase=="deployment" and active(seat)==0 and _deployed[seat].size()<DEPLOY_LIMIT

func deploy(seat:int,id:int)->bool:
	if not can_deploy(seat) or id not in available(seat):return false
	_deployed[seat].append(id)
	_current[seat]=id
	if _current[0]!=0 and _current[1]!=0:
		phase="battle"
		_field_started=true
	return true

# Require the original field ID, so a stale death packet cannot remove
# a successor. Eliminating a general is not automatically a match win.
func defeat(seat:int,id:int)->bool:
	if not _field_started or winner!=-1 or not _seat(seat) or id==0 or active(seat)!=id:return false
	_fallen[seat].append(id)
	_current[seat]=0
	if _fallen[seat].size()>=DEPLOY_LIMIT:
		winner=1-seat
		phase="finished"
	else:
		phase="deployment"
	return true

func view_for(viewer:int)->Dictionary:
	var seats:Array=[]
	for seat in 2:
		var side:Dictionary={"seat":seat,"public_picks":_picks[seat].duplicate(),"active":active(seat),
			"deployed":_deployed[seat].duplicate(),"fallen":_fallen[seat].duplicate()}
		if viewer==seat:
			side.private_ids=_private[seat].duplicate()
			side.available_ids=available(seat)
		seats.append(side)
	return {"model":Table.MODE,"section":Table.SECTION,"phase":phase,"ask_seat":asked_seat,
		"public_offer":_market.duplicate(),"seats":seats,"winner_seat":winner}

static func stock(rng)->Array[Dictionary]:
	# The kernel will assign transient zone IDs; keep the PC physical ID
	# alongside the effective face, even when multiple cards share a face.
	var result:Array[Dictionary]=[]
	for id:int in Table.shuffled_prints(rng):
		result.append({"print_id":id,"face":Table.face(id)})
	return result
