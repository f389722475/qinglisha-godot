extends RefCounted
## UI selection only. Every result is an opaque option already offered by the current request.

var decision: Dictionary = {}
var material := -1
var variant := ""
var target := -1
var _materials: Dictionary = {}


func apply(next: Dictionary) -> void:
	if decision.get("request_id") == next.get("request_id") and decision.get("revision") == next.get("revision"):
		return
	decision = next
	_materials.clear()
	for op: Dictionary in options():
		var id := int(op.card)
		if id >= 0:
			if not _materials.has(id):
				_materials[id] = []
			_materials[id].append(op)
	clear_selection()


func options() -> Array:
	return decision.get("options", [])


func can_pick(id: int) -> bool:
	return _materials.has(id)


func pick_material(id: int) -> void:
	if not can_pick(id):
		return
	if material == id:
		clear_selection()
		return
	material = id
	variant = ""
	target = -1
	var available := variants()
	pick_variant(available.keys()[0])
	# Prefer unconverted use. The other uses stay individually selectable.
	for key: String in available:
		if String(available[key].skill).is_empty():
			pick_variant(key)
			break


func variants() -> Dictionary:
	var result := {}
	for op: Dictionary in _materials.get(material, []):
		result[_key(op)] = op
	return result


func pick_variant(key: String) -> void:
	if key != variant and variants().has(key):
		variant = key
		target = -1


func can_target(seat: int) -> bool:
	return _selected().any(func(op: Dictionary) -> bool: return op.action == "use" and int(op.target) == seat)


func needs_target() -> bool:
	return _selected().any(func(op: Dictionary) -> bool: return op.action == "use" and int(op.target) != int(decision.actor))


func pick_target(seat: int) -> void:
	if can_target(seat):
		target = -1 if target == seat else seat


func confirm_option() -> String:
	for op: Dictionary in _selected():
		# "use" with self as target needs no portrait click.
		var exact := int(op.target) == target or (target < 0 and int(op.target) == int(decision.actor))
		if op.action in ["respond", "discard"] or (op.action == "use" and exact):
			return String(op.id)
	return ""


func clear_selection() -> void:
	material = -1
	variant = ""
	target = -1


func _selected() -> Array:
	return (_materials.get(material, []) as Array).filter(func(op: Dictionary) -> bool: return _key(op) == variant)


func _key(op: Dictionary) -> String:
	return "%s:%s:%s" % [op.action, op.effective, op.skill]
