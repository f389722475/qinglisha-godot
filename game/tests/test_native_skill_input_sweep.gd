extends SceneTree
## Replay the controlled first-own-play input census through an OS-rendered Godot window. Do not count passive/absent offers as passes.
const K=preload("res://rules/match_kernel.gd")
const R=preload("res://content/pc_hero_batch01.gd")
const A=preload("res://content/pc_military_identity.gd")
const Ai=preload("res://rules/identity_ai.gd")
const Hud=preload("res://presentation/original_pc/table/arena.tscn")
const Pc=preload("res://presentation/original_pc/table/table.gd")
var session
var table
var out:=""
var receipt:={}
var current:={}
var stats:={}
var failures:Array=[]
var evidence:Array=[]
func _initialize()->void:call_deferred("_run")
func render()->void:
	var v:Dictionary=session.view_for(0);v.merge({"replay":false,"playing":true,"fast":false},true);table.apply_view(v)
func command(req:int,rev:int,id:String)->void:
	var accepted:Dictionary=session.submit(0,req,rev,id)
	receipt={"id":id,"ok":accepted.ok,"req":req,"rev":rev}
	render.call_deferred()
func frames(n:int)->void:
	for i in n:await process_frame
func click(b:BaseButton)->bool:
	if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:return false
	var at:=b.get_global_transform_with_canvas()*(b.size*0.5)
	var mv:=InputEventMouseMotion.new();mv.position=at;mv.global_position=at;root.push_input(mv,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;e.position=at;e.global_position=at;root.push_input(e,true)
	await frames(2)
	return true
func bad(reason:String)->String:
	failures.append({"id":current.general,"spell":current.spell,"why":reason})
	return "failed"
func run_one(owner:int,spell:int)->String:
	current={"general":owner,"spell":spell}
	session=K.new()
	var hero:=R.key(owner);var generals:Array=[hero]
	for id in [1,2,3,4,5,7,9,10]:
		if generals.size()<8 and R.key(id)!=hero:generals.append(R.key(id))
	if not session.start_military_hero_batch(27,hero,A.EIGHT,{"heroes":generals,"roles":A.roles(A.EIGHT)},R.REVISION_B5_V1):return bad("setup")
	var d:Dictionary
	for n in 160:
		var seat:int=session.waiting_seat()
		if seat<0:return bad("ended early")
		var view:Dictionary=session.view_for(seat);d=view.decision
		if seat==0 and d.kind=="play":break
		var op:=Ai.pick(view)
		if op.is_empty() or not session.submit(seat,d.request_id,d.revision,op.id).ok:return bad("opening")
	var before:int=d.request_id
	table=Hud.instantiate();table.assemble(8);root.add_child(table);table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	table.choice_requested.connect(command);receipt={};render();await frames(2)
	var rows:Array=session.view_for(0).players[0].native_skill_buttons;var which:=-1
	for i in rows.size():
		if int(rows[i].spell)==spell:which=i;break
	if which<0:return bad("not the owner's button")
	var b:Dictionary=rows[which];var plan:Dictionary=table._play_plans.get(b.key,{})
	if plan.is_empty():return "dedicated_or_unmapped"
	if not await click(table._standard_skills[which]):return bad("rail not clickable")
	var mode:String=plan.mode
	if mode in ["open","gift"]:
		if not receipt.get("ok",false) or receipt.id!=plan.ops[0].id or receipt.req!=before:return bad("rail did not open actual skill")
		return mode
	if not receipt.is_empty() or table._skill_input.key!=b.key:return bad("effect before confirmation or no rail action")
	var first:Dictionary=plan.ops[0]
	if mode=="portrait":
		if not table._flow.get_node("ConfirmAction").disabled:return bad("no target confirm enabled")
		first=plan.ops.back()
		if not await click(table._layout_seats[int(first.target)]):return bad("destination not clickable")
	elif mode=="material":
		if not table._flow.get_node("ConfirmAction").disabled:return bad("material not required")
		if not await click(table._row.get_node("Hand_%d"%int(first.card))):return bad("hand not clickable")
		if not table._skill_input.implicit_self():
			if not table._flow.get_node("ConfirmAction").disabled:return bad("no destination confirm enabled")
			if not await click(table._layout_seats[int(first.target)]):return bad("material destination not clickable")
	if not receipt.is_empty() or table._flow.get_node("ConfirmAction").disabled:return bad("changed before confirm or cannot confirm")
	if not await click(table._flow.get_node("ConfirmAction")):return bad("confirm")
	if not receipt.get("ok",false) or receipt.id!=first.id or receipt.req!=before:return bad("wrong physical operation")
	return mode
func _run()->void:
	var source:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--input-census="):source=arg.trim_prefix("--input-census=")
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()!="Windows" or not source.is_absolute_path() or not out.is_absolute_path() or "--isolated-prefs" not in OS.get_cmdline_user_args():quit(2);return
	var census=JSON.parse_string(FileAccess.get_file_as_string(source))
	for row in census:
		for binding in row.inputs:
			var result:=await run_one(int(row.general),int(binding.spell))
			evidence.append({"hero":int(row.general),"spell":int(binding.spell),"result":result,"command":receipt})
			stats[result]=int(stats.get(result,0))+1
			if is_instance_valid(table):table.queue_free();await frames(1)
		if evidence.size()%40==1:print("sweep ",evidence.size())
	var file:=FileAccess.open(out.path_join("rail-mouse-results.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"tally":stats,"failures":failures,"cases":evidence},"\t"));file.close()
	print("NATIVE_SKILL_MOUSE_SWEEP ",stats," bad=",failures.slice(0,10))
	quit(1 if not failures.is_empty() else 0)
