extends "res://appearance/pc_spine36.gd"
## Fixed, Hulao-only loader around the existing multi-page pose renderer.
## No generic path admission to the shared (weapon/hero) effect registry.
const ROOT := "res://assets/local/original_pc/front/activity_hulao_motion/"
const TITLE := "Ss_hlg_dr_text"
const SINGLE := "Ss_hlg_button_effect"

func setup(key: String) -> bool:
	if state!=null or key not in [TITLE,SINGLE]:return false
	var stem:=ROOT+key
	if not FileAccess.file_exists(stem+".atlas") or not FileAccess.file_exists(stem+".skel"):
		return false
	var atlas:=FileAccess.get_file_as_bytes(stem+".atlas")
	var rows:=_atlas_rows(atlas.get_string_from_utf8())
	var sizes:=PackedInt32Array()
	var textures:Array[Texture2D]=[]
	if rows.size()!=2:return false
	for i in 2:
		var row:=rows[i]
		var expected:=key+("" if i==0 else "2")+".png"
		if row.get_string(1)!=expected:return false
		var path:=ROOT+expected
		var tex:=load(path) as Texture2D if ResourceLoader.exists(path,"Texture2D") else null
		if tex==null or tex.get_width()!=row.get_string(2).to_int() or tex.get_height()!=row.get_string(3).to_int():
			return false
		textures.append(tex)
		sizes.append(tex.get_width())
		sizes.append(tex.get_height())
	var runtime:=_runtime()
	if runtime==null or not runtime.has_method(&"configure_pages") or not runtime.call(&"configure_pages",
			FileAccess.get_file_as_bytes(stem+".skel"),atlas,sizes):
		return false
	_pages=textures
	return _bind_track(runtime,"play",true,{})

func _process(delta: float) -> void:
	if is_visible_in_tree():
		advance(delta)
