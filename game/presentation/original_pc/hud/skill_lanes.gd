extends RefCounted
## PlayerViewDataExtend.getSpellRowCnt (779–798); SelfPlayView.drawSkillBtn
## (1004–1104, 1503–1519). Modal variants/special panels are not ordinary skills.
## Input order is ownership order. Rects retain those indices for mouse/replay routing.

static func row_budget(passive: int, active: int) -> Vector2i:
	var active_max := 2 if passive > 2 or active <= 4 else 3
	var active_rows := mini(active, active_max)
	var passive_rows := mini(ceili(passive / 2.0), 4 - active_rows)
	if active >= 3: passive_rows = 1
	return Vector2i(passive_rows if passive > 0 else 0, active_rows)

## The ordinary adjustment to the bottom of the judgment row, in source pixels
## from the portrait foot, not the visual bounding box of the fitted buttons.
static func judgment_lift(passive: int, active: int, passive_height: float, active_height: float) -> float:
	# SelfPlayView:890,1574: adjustY starts at 35; the dock is at adjustY+22.
	# The 233px portrait is centered at y=126.5 (:3083), so its foot is at y=10.
	var lift := 35.0 + 22.0 - 10.0
	var rows := row_budget(passive, active)
	if passive > 0:
		var columns := ceili(float(passive) / rows.x)
		lift += ceili(float(passive) / columns) * (passive_height - 5.0) # :1088
	if active > 0:
		if passive > 0:
			lift -= 10.0 # :1102–1103,1535; overlap only between the two groups.
		var columns := ceili(float(active) / rows.y)
		var counted_rows := ceili(float(active) / columns) if active > 4 else mini(active, 2)
		lift += counted_rows * (active_height - 14.0) # :1503–1506,1531–1535
	return lift


static func pack(extents: Array[Vector2], actions: Array[bool]) -> Dictionary:
	assert(extents.size() == actions.size())
	var passive: Array[int] = []
	var active: Array[int] = []
	for i in extents.size():
		if actions[i]: active.append(i)
		else: passive.append(i)
	var rows := row_budget(passive.size(), active.size())
	var boxes: Array[Rect2] = []
	boxes.resize(extents.size())
	var passive_height := _group(passive, extents, boxes, rows.x, Vector2.ZERO, false)
	# Original coordinates are RIGHT_BOTTOM, positive y upwards. Godot y grows downwards.
	_group(active, extents, boxes, rows.y, Vector2(5.0, -passive_height + (10.0 if not passive.is_empty() else 0.0)), true)
	var bounds := Rect2()
	if not boxes.is_empty():
		bounds = boxes[0]
		for box in boxes: bounds = bounds.merge(box)
		for i in boxes.size(): boxes[i].position -= bounds.position
	return {"size": bounds.size, "boxes": boxes}

static func _group(indices: Array[int], sizes: Array[Vector2], boxes: Array[Rect2],
		rows: int, origin: Vector2, active: bool) -> float:
	if indices.is_empty(): return 0.0
	var columns := ceili(float(indices.size()) / rows)
	var corner := origin
	for i in indices.size():
		var span := sizes[indices[i]]
		if i > 0:
			if i % columns == 0:
				corner.x = origin.x
				corner.y -= span.y - (14.0 if active else 5.0)
			else:
				corner.x -= sizes[indices[i - 1]].x - (14.0 if active else 2.0)
		boxes[indices[i]] = Rect2(corner - span, span)
	return ceili(float(indices.size()) / columns) * (sizes[indices.back()].y - (14.0 if active else 5.0))
