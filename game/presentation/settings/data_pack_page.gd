extends VBoxContainer
## This page manages local data packs, not UI or skin extensions.

const W := preload("res://presentation/settings/menu_widgets.gd")
const Repo := preload("res://application/data_pack_repository.gd")
var repository: Repo
var _status: Label
var _items: VBoxContainer
var _pick: FileDialog


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	W.heading(self, "武将数据包")
	W.hint(self, "只读取 API v1 的武将、声明式技能及可选静态画像。不会运行包中的脚本，也不修改动皮、静皮或界面主题。")
	W.action(self, "导入本地数据包", "PackImport", "选择 ZIP", _open_file)
	W.hint(self, "新导入的包默认停用。重新进入选将时应用，正在进行的对局不变。")
	_status = W.hint(self, repository.notice)
	_status.name = "PackStatus"
	_status.visible = not _status.text.is_empty()
	_items = VBoxContainer.new()
	_items.name = "PackItems"
	_items.add_theme_constant_override("separation", 15)
	add_child(_items)
	_refresh()


func _open_file() -> void:
	if _pick == null:
		_pick = FileDialog.new()
		_pick.name = "PackZipDialog"
		_pick.title = "选择武将数据包"
		_pick.mode_overrides_title = false
		_pick.access = FileDialog.ACCESS_FILESYSTEM
		_pick.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_pick.use_native_dialog = false
		_pick.deleting_enabled = false
		_pick.folder_creation_enabled = false
		_pick.recent_list_enabled = false
		_pick.favorites_enabled = false
		_pick.add_filter("*.zip", "武将数据包")
		_pick.file_selected.connect(_import)
		add_child(_pick)
	_pick.popup_centered_clamped(Vector2i(720, 460), 0.86)


func _import(path: String) -> void:
	_display(repository.import_zip(path))


func _toggle(digest: String, value: bool) -> void:
	_display(repository.set_enabled(digest, value))


func _display(result: Dictionary) -> void:
	_status.text = result.message
	_status.visible = true
	_status.add_theme_color_override("font_color", W.INK if result.ok else Color("#ffb5aa"))
	_refresh()


func _refresh() -> void:
	for child in _items.get_children():
		_items.remove_child(child)
		child.queue_free()
	var rows := repository.listings()
	if rows.is_empty():
		W.hint(_items, "还没有导入可用的武将包。")
	for row: Dictionary in rows:
		var sub := VBoxContainer.new()
		sub.add_theme_constant_override("separation", 5)
		_items.add_child(sub)
		var key := "PackToggle_%s_%s" % [row.ref.id, String(row.ref.version).replace(".", "_")]
		W.action(sub, "%s   ·   %d 名武将" % [row.label, row.hero_count], key,
			"停用" if row.enabled else "启用", _toggle.bind(row.ref.sha256, not row.enabled))
		W.hint(sub, "%s  v%s  ·  %s" % [row.ref.id, row.ref.version, "已启用" if row.enabled else "未启用"])
		W.hint(sub, "作者声明：%s · %s" % [row.license, row.provenance])
