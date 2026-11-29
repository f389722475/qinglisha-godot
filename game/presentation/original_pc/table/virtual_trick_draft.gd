extends RefCounted
## Picks only
## legal variants from the original card-rule options. It invents neither
## eligibility nor final option IDs. Supports no, unordered 1–2, and ordered
## borrowed-sword portrait selections used by ordinary military trick cards.
var key := ""
var mode := ""
var options: Array[Dictionary] = []
var picked: Array[int] = []


func arm(trick: String, authoritative: Array, automatic: bool) -> bool:
	clear()
	if trick.is_empty(): return false
	for op: Dictionary in authoritative:
		if op.get("effective","") == trick and op.get("action","") == "b4_cast":
			if not op.get("targets",[]) is Array or op.targets.is_empty(): return false
			options.append(op)
	if options.is_empty(): return false
	key = trick
	if automatic and options.size()==1:
		mode = "auto"
	elif trick=="jiedao":
		if options.any(func(op: Dictionary) -> bool: return op.targets.size()!=1 or int(op.get("collateral_victim",-1))<0):
			clear()
			return false
		mode = "ordered"
	else:
		if options.any(func(op: Dictionary) -> bool: return op.targets.size()>2 or int(op.get("collateral_victim",-1))>=0):
			clear()
			return false
		mode = "set"
	return true


func clear() -> void:
	key = ""
	mode = ""
	options.clear()
	picked.clear()


func can_pick(seat: int) -> bool:
	if seat in picked: return true
	if mode in ["","auto"] or seat<0: return false
	if mode=="ordered":
		if picked.is_empty():
			return options.any(func(op: Dictionary) -> bool: return seat==int(op.targets[0]))
		return options.any(func(op: Dictionary) -> bool:
			return int(picked[0])==int(op.targets[0]) and seat==int(op.collateral_victim))
	var next := picked.duplicate()
	next.append(seat)
	return options.any(func(op: Dictionary) -> bool:
		return next.all(func(id: int) -> bool: return id in op.targets))


func toggle(seat: int) -> bool:
	if not can_pick(seat): return false
	if mode=="ordered":
		var at := picked.find(seat)
		if at>=0: picked.resize(at)
		elif picked.size()==2: picked[1]=seat
		else: picked.append(seat)
	elif seat in picked: picked.erase(seat)
	else: picked.append(seat)
	return true


func selected() -> Dictionary:
	if mode=="auto": return options.front()
	for op: Dictionary in options:
		if mode=="ordered":
			if picked.size()==2 and picked[0]==int(op.targets[0]) and picked[1]==int(op.collateral_victim):
				return op
		elif (mode=="set" and op.targets.size()==picked.size()
			and picked.all(func(id: int) -> bool: return id in op.targets)):
			return op
	return {}