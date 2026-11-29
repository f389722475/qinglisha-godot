extends RefCounted
## PlayerView:updateBrandSprite L11849–11873 and Utils:getBrandSprite L5797–5838.
## Visual config by the general's own retail id, never by portrait/skin aliases.
const ROOT := "res://assets/local/original_pc/player/brands/"
const SkinCatalog := preload("res://appearance/pc_skin_catalog.gd")
static var _loaded := false
static var _ids: Dictionary = {}
static var _art: Dictionary[String, Texture2D] = {}

static func texture(hero: String) -> Texture2D:
	var id := SkinCatalog.native_id(hero)
	if id <= 0:
		return null
	if not _loaded:
		_loaded = true
		var source := ROOT + "brands.json"
		if FileAccess.file_exists(source):
			var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
			if value is Dictionary:
				_ids = value
	var brand := str(_ids.get(str(id), ""))
	if not brand.is_valid_identifier():
		return null
	if not _art.has(brand):
		var path := ROOT + brand + ".png"
		_art[brand] = load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
	return _art[brand]
