extends ResourceFormatLoader
## Optional media overrides, independent of the unmodified Godot import cache.
## Only these non-executable media types are read from assets/overrides.

const PREFIX := "res://assets/local/"
const FORMATS := ["png", "jpg", "jpeg", "webp", "ogg", "mp3", "wav"]
var directory: String

func _resolve(path: String) -> String:
	if directory.is_empty() or not path.begins_with(PREFIX):
		return ""
	var relative := path.trim_prefix(PREFIX)
	var parts := relative.split("/")
	if relative.is_absolute_path() or ".." in parts or "." in parts or "\\" in relative or ":" in relative:
		return ""
	return directory.path_join(relative)


func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray(FORMATS)


func _handles_type(type: StringName) -> bool:
	return type in [&"Resource", &"Texture", &"Texture2D", &"ImageTexture", &"AudioStream", &"AudioStreamMP3", &"AudioStreamOggVorbis", &"AudioStreamWAV"]


func _recognize_path(path: String, type: StringName) -> bool:
	return (type.is_empty() or _handles_type(type)) and not _get_resource_type(path).is_empty()


func _get_resource_type(path: String) -> String:
	var disk := _resolve(path)
	if disk.is_empty() or not FileAccess.file_exists(disk):
		return ""
	match disk.get_extension().to_lower():
		"png", "jpg", "jpeg", "webp": return "ImageTexture"
		"ogg": return "AudioStreamOggVorbis"
		"mp3": return "AudioStreamMP3"
		"wav": return "AudioStreamWAV"
	return ""


func _load(path: String, _original_path: String, _use_sub_threads: bool, _cache_mode: int) -> Variant:
	var disk := _resolve(path)
	match _get_resource_type(path):
		"ImageTexture":
			var image := Image.load_from_file(disk)
			if image != null and not image.is_empty():
				return ImageTexture.create_from_image(image)
		"AudioStreamOggVorbis":
			var ogg := AudioStreamOggVorbis.load_from_file(disk)
			if ogg != null:
				return ogg
		"AudioStreamMP3":
			var mp3 := AudioStreamMP3.load_from_file(disk)
			if mp3 != null:
				return mp3
		"AudioStreamWAV":
			var wav := AudioStreamWAV.load_from_file(disk)
			if wav != null:
				return wav
	return ERR_FILE_CORRUPT
