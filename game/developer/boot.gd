extends Control
## The source checkout can run without local media. In a Windows release the
## sparse index and optional loose media loader are ready before the front scene is parsed.

const FRONT := "res://presentation/original_pc/front/front_shell.tscn"
const REQUIRED_MEDIA := "res://assets/local/original_pc/front/lobby/t186-hall.jpg"
const ASSET_PACK := "assets/resource-index.pck"
const LooseMedia := preload("res://developer/loose_media.gd")
const WINDOWS_SPINE := "bin/native/pc_spine36.gdextension"

func _ready() -> void:
	_launch.call_deferred()


func _launch() -> void:
	if OS.has_feature("template"):
		var root := OS.get_executable_path().get_base_dir()
		var pack := root.path_join(ASSET_PACK)
		if not FileAccess.file_exists(pack) or not ProjectSettings.load_resource_pack(pack, false):
			_unavailable("无法读取散文件索引。请用运行目录根部的「青璃杀Godot.exe」启动，不要直接运行 qingli-runtime.exe。")
			return
		var media := LooseMedia.new()
		media.directory = root.path_join("assets/overrides")
		ResourceLoader.add_resource_format_loader(media, true)
		if OS.get_name() == "Windows" and not ClassDB.class_exists(&"PCSpine36"):
			# OS DLL loaders need a real, absolute filename, not a packed res:// URI.
			var extension := root.path_join(WINDOWS_SPINE)
			if not FileAccess.file_exists(extension):
				_unavailable("缺少 bin/native 原生动画组件，请保持完整发行目录。")
				return
			GDExtensionManager.load_extension(extension)
			if not ClassDB.class_exists(&"PCSpine36"):
				_unavailable("动画组件无法加载。请检查 bin/native 和 Microsoft Visual C++ x64 运行库。")
				return
	if not ResourceLoader.exists(REQUIRED_MEDIA):
		_unavailable("这是不附带本机素材的源码包。可直接开发规则、投影和录像；运行完整界面所需的资源目录见 docs/开发指南.md。")
		return
	var result := get_tree().change_scene_to_file(FRONT)
	if result != OK:
		_unavailable("前端未能加载。请核对素材是否完整、与此版本匹配。")


func _unavailable(message: String) -> void:
	$Center/Message.text = "青璃杀Godot\n\n" + message
	$Center.show()
	print("QINGLI_DEVELOPER_BOOT: " + message)
