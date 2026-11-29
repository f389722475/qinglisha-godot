extends RefCounted
## 复用现有军争卡牌结算：单目标、群体、借刀的第二个座位、属性杀和真实材料走同一条路径。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const V := preload("res://rules/pc_native_mougong_deck_rules.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const Gear := preload("res://rules/military_equipment.gd")
const BASIC := ["sha","tao","jiu","shan"]

static func names(sim,kind:String)->Array:
	var out:Array=[]
	for c:Dictionary in sim._cards:
		var k:=String(c.type)
		if k not in out and F.C.definition(k).get("kind","")==kind:out.append(k)
	return out

static func permitted(sim,a:int,k:String,ids:Array,targets:Array,skill:String)->bool:
	if targets.is_empty() or sim._native_no_more_uses(a):return false
	var op:Dictionary=sim._opt("use",int(ids[0]) if ids.size()==1 else -1,int(targets[0]),k,skill)
	op.materials=ids;op.targets=targets
	return ids.all(func(id:int)->bool:return id in L.he(sim,a) and sim._native_material_allowed(a,id)) and sim._native_play_allowed(a,op)

static func options(sim,a:int,skill:String,k:String,ids:Array,free:=false,max_targets:=99,nature_filter:="*")->Array[Dictionary]:
	var raw:Array[Dictionary]=[]
	var out:Array[Dictionary]=[]
	if max_targets<1 or not sim._present(a) or sim._native_no_more_uses(a):return out
	var frame:={"effect":skill}
	match k:
		"sha":
			if sim._native_sha_forbidden(a):return out
			var weapon:String=sim._equipment(a,"weapon")
			for t:int in L.seats(sim,a,false):
				if sim._native_blocked_target(t,k) or not sim._sha_in_range(a,t,weapon):continue
				if a==sim._active and sim._phase=="play" and not free and not sim._native_free_sha(a,t,weapon):continue
				for nature:String in ["","fire","thunder"]:
					if nature_filter!="*" and nature!=nature_filter:continue
					if not nature.is_empty() and sim._native_sha_nature(a,nature)!=nature:continue
					var o:=V._trick_opt(sim,frame,k,[t]);o.nature=nature;o.id+=":"+nature;o.label=F.C.card_name(k,nature)+" → "+String(sim._hero_profile(sim._players[t].hero).name);raw.append(o)
		"tao","jiu":
			if (k=="tao" and sim._can_recover(a) and sim._native_peach_usable(a)) or (k=="jiu" and sim._pc_wine and (free or a!=sim._active or not sim._wine_used)):
				raw.append(V._trick_opt(sim,frame,k,[a]))
		"shandian":
			if ids.size()==1 and sim._can_place_judgment(a,sim._players[a],k):raw.append(V._trick_opt(sim,frame,k,[a]))
		"shan","wuxie":return out # Only own an offer in the matching native response window.
		_:
			raw=V._trick_options(sim,frame,a,k)
	for o:Dictionary in raw:
		if o.targets.size()>max_targets or not permitted(sim,a,k,ids,o.targets,skill):continue
		if k=="huogong" and a in o.targets and sim._players[a].hand.all(func(id:int)->bool:return id in ids):continue
		o.action="b4_cast";o.id+=":b4_cast";out.append(o)
	return out

static func cast(sim,a:int,skill:String,op:Dictionary,ids:Array,free:=false,fields:Dictionary={})->void:
	var k:=String(op.effective)
	var targets:Array=op.targets
	var t:=int(targets[0])
	var frame:=fields.duplicate()
	if k=="sha":
		frame.sp4_virtual_sha=true;frame.b4_cast_nature=true
		Gear.begin_sha(sim,a,t,ids,skill,not free and sim._phase=="play" and sim._active==a,targets,false,0,String(op.get("nature","")),-1,frame)
	elif k in ["tao","jiu"]:
		var faces:Array=[]
		var hand: bool = fields.has("b5_declared_form") and not ids.is_empty() and ids.all(func(id:int)->bool:return sim._native_is_real_use_hand(a,id))
		var lion:=false
		sim._native_move_begin()
		for id:int in ids:
			faces.append(G.Wu.face(sim,a,id))
			if sim._take(a,id,true):lion=true
			sim._ordering.append(id)
		sim._native_move_end()
		frame.merge({"source":a,"target":t,"effect":k,"material":int(ids[0]) if ids.size()==1 else -1,"materials":ids.duplicate(),"hero_played_skill":skill,"b7_no_count":free or a!=sim._active},true)
		if hand:frame.b6_from_hand=true
		sim._new_frame("card",frame)
		var event := {"actor":a,"target":t,"card":k,"targets":targets.duplicate(),"virtual":true,"skill_form":skill,"materials":faces}
		if fields.has("j16_effective_face"):event.j16_effective_face=fields.j16_effective_face;event.shown=fields.j16_effective_face
		if fields.has("b5_directed_owner"):event.skill_owner=int(fields.b5_directed_owner)
		if hand:event.native_hand=true
		sim._emit("use",event)
		if lion:sim._heal(a,a,"baiyin")
	else:
		sim._native_virtual_trick(a,k,targets,ids,skill,int(op.get("collateral_victim",-1)),0,a,frame)
