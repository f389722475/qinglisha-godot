extends RefCounted
## Resource access shared by the independent appearance providers.

static func path_for(relative: String) -> String:
	if relative.is_empty():return ""
	# The native project also runs from development trees with archived packs present.
	# Enforce the same boundary there as in the clean distribution.
	if ProjectSettings.get_setting("qingli/pc_presentation_only",false):
		if not relative.begins_with("original_pc/") or "\\" in relative or ".." in relative.split("/"):return ""
	return "res://assets/local/" + relative


static func get_local(relative: String) -> Resource:
	var path := path_for(relative)
	return load(path) if not path.is_empty() and ResourceLoader.exists(path) else null
