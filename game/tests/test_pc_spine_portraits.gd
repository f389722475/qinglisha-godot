extends SceneTree
## Render actual Godot/GL at the same 2x native mask as the independent Cocos oracle.
const Portrait := preload("res://appearance/pc_cuifu_portrait.gd")
var portraits: Array[Portrait]=[]
var output:=""
func _initialize()->void:run.call_deferred()
func fail(message:String)->void:printerr("PC_LIVE_SPINE_FAIL ",message);quit(1)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if not output.is_absolute_path() or DisplayServer.get_name()!="Windows":fail("real framebuffer required");return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(1056,544)
	for i in range(1,4):
		var p:=Portrait.new();root.add_child(p)
		if not p.configure(i,true):fail("load "+str(i));return
		# 2x native, with space left of and above the stencil for the real 172x50 frame.
		p.position=Vector2((i-1)*352+61,32);p.scale=Vector2.ONE*2;portraits.append(p)
		if not is_equal_approx(p.rig.duration,[10.0,3.0,10.0][i-1]):fail("original duration");return
		if not p.head_frame.visible or p.head_frame.texture.get_size()!=Vector2(172,50) or p.head_frame.texture.resource_path.get_file()!="skin_dynamic_tittle1.png":fail("native Wei frame");return
		p.head_frame.hide()
	for j in 3:await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(output.path_join("godot-no-frame.png"))!=OK:fail("frame control capture");return
	for p in portraits:p.head_frame.show()
	var base: Array=[]
	for t in range(601):
		if t>0:
			for p in portraits:
				if not p.tick(1./60.):fail("empty live mesh");return
		if t%15==0 or t in [179,181,599]:
			for j in 3:await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			if img.get_size()!=Vector2i(1056,544) or img.save_png(output.path_join("godot-%03d.png"%t))!=OK:fail("capture size");return
			for i in 3:
				# Interior only: no names, selection glow, or mask edge to produce a false pass.
				var part:=img.get_region(Rect2i(i*352+61+50,32+100,160,260)).get_data()
				if t==0:base.append(part)
				elif t==30 and base[i]==part:fail("static interior "+str(i+1));return
	if portraits[0].rig.state.call("set_attachment","missing-slot","C"):fail("unknown slot accepted");return
	var state:=portraits[0].rig.state
	var before:Array=state.call("advance_pose",0.0)
	if not state.call("set_attachment","001_1",""):fail("could not detach authored part");return
	var without:Array=state.call("advance_pose",0.0)
	if not state.call("set_attachment","001_1","C"):fail("could not restore authored C part");return
	var restored:Array=state.call("advance_pose",0.0)
	if before.hash()==without.hash() or before.hash()!=restored.hash():fail("live slot change not reversible at a fixed pose");return
	if float(portraits[0].rig.state.call("play_track","missing-action",true))!=0:fail("unknown action accepted");return
	print("PC_LIVE_SPINE_PASS independent_3_rigs real_gl original_durations 100_parts interior_motion rejected_missing_slot_and_track")
	quit()
