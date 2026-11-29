extends SceneTree
## Render the actual local PackedScenes in the same 1:1 pixel viewport as the PC CSLoader.
const CONFIG := {
	"swords":["interaction/swords",60], "red":["interaction/red",60], "start":["interaction/opening_3",110],
	"select":["cuifu_dialog/XuanZeWuJiang1",30], "sure":["cuifu_dialog/QueRenAnNiu1",30]}
const Glow:=preload("res://presentation/original_pc/table/cuifu_glow.gd")
func _initialize()->void:call_deferred("_run")
func _run()->void:
	var out:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if not out.is_absolute_path() or DisplayServer.get_name()!="Windows":quit(1);return
	var render:=SubViewport.new();render.size=Vector2i(512,512);render.disable_3d=true;render.transparent_bg=false;render.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(render)
	var back:=ColorRect.new();back.size=render.size;back.color=Color8(32,32,32);render.add_child(back)
	for k:String in CONFIG:
		var pkg=load("res://assets/local/original_pc/"+String(CONFIG[k][0])+".tscn") as PackedScene
		if pkg==null:quit(1);return
		var scene:=pkg.instantiate() as Node2D;render.add_child(scene);scene.position=Vector2(256,256)
		var a:=scene.get_node("AnimationPlayer") as AnimationPlayer;a.play(&"native");a.pause()
		for f in range(int(CONFIG[k][1])+1):
			a.seek((f+0.001)/60.0,true)
			await RenderingServer.frame_post_draw
			var im:=render.get_texture().get_image()
			if im.is_empty() or im.save_png(out.path_join("%s-%03d.png"%[k,f]))!=OK:quit(1);return
		scene.free()
	var glow:=Glow.new();render.add_child(glow);glow.set_process(false);glow.position=Vector2(256,256)
	for f in 43:
		glow.tick=f;await RenderingServer.frame_post_draw
		if render.get_texture().get_image().save_png(out.path_join("dynamic-%03d.png"%f))!=OK:quit(1);return
	render.queue_free();await process_frame
	print("GODOT_PC_FX_FRAMESET 338");quit()
