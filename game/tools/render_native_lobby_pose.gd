extends SceneTree
## Import tool only: sample an official local rig to a clean viewport, no account, widgets or reference screenshot.
const Slot:=preload("res://presentation/original_pc/tricks/group_trick_effect.gd").Slot
const THEMES:=["SS_dt_caopibg","shixiaoqiao","ss_dt_sch_shizhouyiyixingtai","ss_dt_sch_shizhouyuerxingtai"]
func _initialize()->void:call_deferred("_run")
func _run()->void:
	var src:=""
	var out:=""
	var seq:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--poses="):src=a.trim_prefix("--poses=")
		elif a.begins_with("--posters="):out=a.trim_prefix("--posters=")
		elif a.begins_with("--sequence="):seq=a.trim_prefix("--sequence=")
	if not src.is_absolute_path() or not out.is_absolute_path() or DirAccess.dir_exists_absolute(out) or DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	var vp:=SubViewport.new();vp.size=Vector2i(1600,900);vp.transparent_bg=true;vp.disable_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(vp)
	var add:=CanvasItemMaterial.new();add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	var names:=["Ss_szy_yy_loop","SS_dt_JiLiDian"] if "--retail-updates" in OS.get_cmdline_user_args() else THEMES
	if not seq.is_empty():
		if seq not in names:quit(2);return
		names=[seq];vp.size=Vector2i(1920,864)
	for nm:String in names:
		var dir:=src.path_join(nm);var pages:Array=[]
		for l in FileAccess.get_file_as_string(dir.path_join("pages.txt")).strip_edges().split("\n"):
			var name1:String=l.strip_edges().get_slice(" ",0)
			if name1!=name1.get_file():quit(3);return
			var img:=Image.load_from_file(dir.path_join(name1))
			pages.append(ImageTexture.create_from_image(img))
		var f:=FileAccess.open(dir.path_join("poster.poses" if seq.is_empty() else "sequence.poses"),FileAccess.READ)
		if f==null or f.get_buffer(8).get_string_from_ascii()!="PCAOEPOS":quit(4);return
		var ticks:=f.get_32();if (seq.is_empty() and ticks!=0) or ticks>720:quit(4);return
		for tick in range(maxi(1,ticks)):
			var parent:=Node2D.new();vp.add_child(parent);parent.position=Vector2(vp.size)/2;parent.scale=Vector2.ONE*(vp.size.y/750.0)
			for j in f.get_32():
				var mat:=f.get_32();var n:=f.get_32();var ni:=f.get_32()
				var v:=f.get_buffer(n*32).to_float32_array();var idx:=f.get_buffer(ni*4).to_int32_array()
				var pix:=PackedVector2Array();var uv:=PackedVector2Array();var ink:=PackedColorArray()
				for i in n:
					var a:=8*i;pix.append(Vector2(v[a],v[a+1]));uv.append(Vector2(v[a+2],v[a+3]));ink.append(Color(v[a+4],v[a+5],v[a+6],v[a+7]))
				var node:=Slot.new();node.page=pages[mat>>1];node.pose={"xy":pix,"index":idx,"uv":uv,"ink":ink};node.material=add if mat%2 else null;parent.add_child(node)

			await process_frame;await RenderingServer.frame_post_draw
			var frame:=vp.get_texture().get_image()
			if seq.is_empty():
				if frame.save_png(out.path_join(nm+".png"))!=OK:quit(6);return
			elif frame.save_jpg(out.path_join("%04d.jpg"%tick),0.94)!=OK:quit(6);return
			vp.remove_child(parent);parent.free()
	print("LOCAL_PC_LOBBY_POSTERS ",names.size());quit()
