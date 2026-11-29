extends Node2D
## PlayerView.lua:3103,3137–3139,3350–3368,3437–3445.
## The ordinary table uses two centered 69×253 slices, not two resized full faces.
const Assets := preload("res://appearance/local_resources.gd")
const CROP := Rect2(34.5, 0.0, 69.0, 253.0)
var _slots: Array[Sprite2D] = []
var _cache: Dictionary[int, AtlasTexture] = {}


func _ready() -> void:
	for i in 2:
		var slot := Sprite2D.new()
		slot.name = "Main" if i == 0 else "Deputy"
		slot.centered = false
		slot.position.x = float(i) * CROP.size.x
		slot.use_parent_material = true
		add_child(slot)
		_slots.append(slot)
	use_parent_material = true
	hide()


func present(faces: Array, prefer_skin: bool) -> void:
	hide()
	if faces.size() != 2 or prefer_skin:
		return
	for i in 2:
		var native_id := int(faces[i])
		if native_id < 731 or native_id > 750:
			return
		if not _cache.has(native_id):
			var file := "original_pc/attendants/portrait_%d.png" % native_id
			var pic := Assets.get_local(file) as Texture2D
			# Local-only development overlays may be mounted before editor import.
			if pic == null and FileAccess.file_exists(Assets.path_for(file)):
				var raw := Image.load_from_file(Assets.path_for(file))
				if raw != null and not raw.is_empty():
					pic = ImageTexture.create_from_image(raw)
			if pic == null or pic.get_size() != Vector2(138, 253):
				return
			var cropped := AtlasTexture.new()
			cropped.atlas = pic
			cropped.region = CROP
			cropped.filter_clip = true
			_cache[native_id] = cropped
		_slots[i].texture = _cache[native_id]
	show()
