extends SceneTree
## Instrument newly audited INPUT only: one real opening per military-eligible version. Not a rerun of rules acceptance.
const K := preload("res://rules/match_kernel.gd")
const R := preload("res://content/pc_hero_batch01.gd")
const A := preload("res://content/pc_military_identity.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Style := preload("res://presentation/original_pc/hud/skill_button.gd")
func _initialize() -> void: call_deferred("_run")
func _run() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not out.is_absolute_path() or "--isolated-prefs" not in OS.get_cmdline_user_args(): quit(2); return
	var rows := [];var witnessed := 0
	for hero: String in R.roster(R.REVISION_B5_V1):
		var generals: Array = [hero]
		for id in [1,2,3,4,5,7,9,10]:
			if generals.size()<8 and R.key(id)!=hero:generals.append(R.key(id))
		var k:=K.new()
		var row:Dictionary={"general":int(hero.trim_prefix("pc_hero_")),"phase":"no_own_play","inputs":[]}
		rows.append(row)
		if not k.start_military_hero_batch(27,hero,A.EIGHT,{"heroes":generals,"roles":A.roles(A.EIGHT)},R.REVISION_B5_V1):
			row.phase="not_started";continue
		for n in 160:
			var seat:=k.waiting_seat()
			if seat<0:break
			var v:=k.view_for(seat);var d:Dictionary=v.decision
			if seat==0 and d.kind=="play":
				row.phase="play"; row.request=int(d.request_id)
				for b:Dictionary in v.players[0].get("native_skill_buttons",[]):
					if not b.enabled:continue
					var flags:=Style.style_flags(int(b.spell))
					if flags.is_empty() or int(flags[0])!=1:continue
					var opts:Array=d.options.filter(func(op:Dictionary)->bool:return op.skill==b.key)
					if opts.is_empty():continue
					var shapes:={}
					for op:Dictionary in opts:
						var shape:="%s|%s|%s|%s"%[op.action,op.effective,"card" if int(op.card)>=0 else "-","seat" if int(op.target)>=0 else "-"]
						shapes[shape]=int(shapes.get(shape,0))+1
					row.inputs.append({"spell":int(b.spell),"key":b.key,"name":b.name,"shapes":shapes})
				if not row.inputs.is_empty():witnessed+=1
				break
			var op:=Ai.pick(v)
			if op.is_empty() or not k.submit(seat,d.request_id,d.revision,op.id).ok:break
	var f:=FileAccess.open(out.path_join("first-play-inputs.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(rows,"\t"));f.close()
	print("NATIVE_SKILL_INPUT_SCAN ",rows.size()," military profiles; ",witnessed," had lit positive spells with actual offers at first own play; not a visual pass")
	quit()
