extends Control

const S := preload("res://presentation/liuli/skin.gd")


func _ready() -> void:
	S.bind(self)
	resized.connect(_arrange)
	_arrange()


func _arrange() -> void:
	if size.y <= 0:
		return
	var ratio := size.x / size.y
	var compact := ratio < 1.43
	var unit := clampf(minf(size.y / 720.0, size.x / 1150.0), 0.78, 1.25)
	var gap := 8.0 * unit
	var corner := Vector2(578, 193) * unit
	var step := 92.0 * unit
	S.rect($CornerPlate, Rect2(Vector2(size.x - corner.x, 0), corner))
	var offline_w := 177.0 * unit
	S.rect($OfflineArt, Rect2(Vector2(size.x - offline_w, 0), Vector2(offline_w, offline_w / $OfflineArt.texture.get_size().aspect())))
	var copyright_h: float = size.x / $CopyrightPlate.texture.get_size().aspect()
	S.rect($CopyrightPlate, Rect2(0.0, size.y - copyright_h, size.x, copyright_h))
	S.rect($OfflineMode, Rect2(Vector2(size.x - 159 * unit, gap * 0.75), Vector2(101, 107) * unit))
	var item_size := Vector2(83, 83) * unit
	var near := size.x - 248 * unit
	for item in [$CommunityArt, $SupportArt, $AnnouncementsArt]:
		S.rect(item, Rect2(Vector2(near, gap * 0.70), item_size))
		near -= step
	$CommunityArt.pivot_offset = item_size * 0.5
	$CommunityArt.rotation = -PI * 0.5
	var btn := Vector2.ONE * minf(size.x * (0.34 if compact else 0.31), size.y * 0.55)
	var center := Vector2(size.x * (0.62 if compact else 0.75), size.y * (0.64 if compact else 0.51))
	S.rect($StartArt, Rect2(center - btn * 0.5, btn))
	S.rect($StartOffline, Rect2(center - btn * 0.39, btn * 0.78))
	$ZonePlate.visible = not compact
	var zone_w := minf(size.x * 0.34, 385.0 * unit)
	var zone_h: float = zone_w / $ZonePlate.texture.get_size().aspect()
	var zone_y := size.y - maxf(copyright_h * 0.83, size.y * 0.11) - zone_h
	S.rect($ZonePlate, Rect2(size.x * 0.75 - zone_w * 0.5, zone_y, zone_w, zone_h))
	S.rect($AgeRating, Rect2(Vector2(size.x * 0.046, size.y * 0.726), Vector2(64, 81) * unit))
	S.rect($Version, Rect2(Vector2(size.x * 0.074, gap * 3.4), Vector2(187, 43) * unit))
