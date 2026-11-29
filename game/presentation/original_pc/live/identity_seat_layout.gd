extends RefCounted
## Native default identity seat topologies. Only maps geometry, not turn order.

const REFERENCE := Vector2(1334, 750)
const BODY := Vector2(175, 233)


## SgsConfig.lua:391–406,879–881 and GamePlayerLogic.lua:334–368,710–716.
## input is the usable table rect; result is frame centers in Godot's top-down coordinates.
static func reference_centers(table: Rect2, unit: float) -> PackedVector2Array:
	var right_x := table.end.x - (BODY.x / 2.0 + 10.0) * unit
	var gap := (table.size.x - (7.0 * BODY.x + 20.0) * unit) / 6.0
	var step := BODY.x * unit + gap
	var side_y := table.position.y + (BODY.y / 2.0 + 165.0) * unit
	var top_y := table.position.y + (BODY.y / 2.0 + 20.0) * unit
	# Ordinary PlayerPos[3] is [2, 5, 8], in cyclic order after the viewer.
	return PackedVector2Array([
		Vector2(right_x, side_y), Vector2(right_x - 3.0 * step, top_y), Vector2(right_x - 6.0 * step, side_y),
	])


## Keep the original topology and art proportions. In narrow windows, fit the
## whole head/frame/caption, not only the center point. Side seats start below
## the header and the corner button's hit rectangle; the top seat may be higher.
static func fit_remote(surface: Rect2, panel_size: Vector2, pivot: Vector2, scale_value: float,
		margin: float, side_top: float) -> PackedVector2Array:
	var u := minf(surface.size.x / REFERENCE.x, surface.size.y / REFERENCE.y)
	var centers := reference_centers(surface, u)
	var before := pivot * scale_value
	var after := (panel_size - pivot) * scale_value
	var safe_left := surface.position.x + margin
	var safe_right := surface.end.x - margin
	var safe_bottom := surface.end.y - margin
	for index in range(centers.size()):
		var center := centers[index]
		var safe_top := surface.position.y + (margin if index == 1 else maxf(margin, side_top))
		center.x = clampf(center.x, safe_left + before.x, safe_right - after.x)
		center.y = clampf(center.y, safe_top + before.y, safe_bottom - after.y)
		centers[index] = center
	return centers


## SgsConfig PlayerPos[5] = [2, 3, 5, 7, 8]. Preserve the two flanks and
## raised center; grow the gaps or shrink the full faces on smaller canvases.
static func fit_six_seats(surface: Rect2, panel_size: Vector2, pivot: Vector2, panel_scale: float,
		margin: float, side_top: float) -> PackedVector2Array:
	var unit := minf(surface.size.x / REFERENCE.x, surface.size.y / REFERENCE.y)
	var before := pivot * panel_scale
	var after := (panel_size - pivot) * panel_scale
	var right := surface.end.x - margin - after.x
	var left := surface.position.x + margin + before.x
	var step := clampf((right - left) / 6.0, panel_size.x * panel_scale + margin * 0.65, (right - left) * 0.25)
	var mid := (right + left) * 0.5
	var x := [right, right - step, mid, left + step, left]
	var offsets := [165.0, 70.0, 20.0, 70.0, 165.0]
	var points := PackedVector2Array()
	for i in x.size():
		var top := maxf(margin, side_top) if i in [0, 4] else margin
		var baseline := surface.position.y + (BODY.y * 0.5 + float(offsets[i])) * unit
		points.append(Vector2(x[i], maxf(surface.position.y + top + before.y, baseline)))
	return points


## SgsConfig PlayerPos[4] and [7]: [2, 4, 6, 8] and [2, 3, 4, 5, 6, 7, 8].
## Fit the seven source columns between the edges. Where a narrower window
## overlaps a HUD button, raise the minimum top inset without reordering seats.
static func fit_military(surface: Rect2, panel_size: Vector2, pivot: Vector2, panel_scale: float,
		margin: float, side_top: float, count: int, left_hud: Rect2, right_hud: Rect2) -> PackedVector2Array:
	var unit := minf(surface.size.x / REFERENCE.x, surface.size.y / REFERENCE.y)
	var before := pivot * panel_scale
	var after := (panel_size - pivot) * panel_scale
	var left := surface.position.x + margin + before.x
	var right := surface.end.x - margin - after.x
	var columns := [0, 1, 2, 3, 4, 5, 6] if count == 8 else [0, 2, 4, 6]
	var offsets := [165.0, 70.0, 20.0, 20.0, 20.0, 70.0, 165.0]
	var points := PackedVector2Array()
	for column: int in columns:
		var x := lerpf(right, left, float(column) / 6.0)
		var minimum_top := surface.position.y + (maxf(margin, side_top) if column in [0, 6] else margin)
		for hud: Rect2 in [left_hud, right_hud]:
			if hud.has_area() and x + after.x > hud.position.x and x - before.x < hud.end.x:
				minimum_top = maxf(minimum_top, hud.end.y + margin * 0.5)
		var y := surface.position.y + (BODY.y * 0.5 + float(offsets[column])) * unit
		points.append(Vector2(x, maxf(minimum_top + before.y, y)))
	return points
