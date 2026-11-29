extends RefCounted
## Native PC model 30 section 4 only. Single-seat replacements are not identity deaths.
const L := preload("res://rules/pc_native_1v1_lineup.gd")
const P := preload("res://content/pc_native_1v1_profiles.gd")
const T := preload("res://content/pc_native_1v1_table.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const RNG := preload("res://rules/match_rng.gd")
const ID := T.ID
const RULESET := "original-pc-supreme-1v1-v1"
const TOKEN := T.TOKEN
const ASK := T.SELECT
const FRAME := "pc_duel30_replacement"
const PICK := "duel30_pick"
const DEPLOY := "duel30_deploy"
const FIRST := T.FIRST
const SECOND := T.SECOND

static func profiles()->Array:
	return T.ELIGIBLE.filter(func(i:int)->bool:return not P.UNTRANSLATED_VARIANTS.has(i) and not H.profile(H.key(i)).is_empty())

static func coerce_list(raw:Variant,n:int,lo:int,hi:int)->Array:
	if not raw is Array or raw.size()!=n:return []
	var v:Array=[]
	for id in raw:
		if not (id is float or id is int) or not is_finite(float(id)) or int(id)!=id or id<lo or id>hi:return []
		v.append(int(id))
	return v

static func start(sim,seed_value:int,config:Dictionary)->bool:
	if sim._one!=null or not sim._players.is_empty() or seed_value<1 or seed_value>RNG.STATE_COUNT:return false
	for k in config:
		if k not in ["first","private","market","print_order","ordinary_deal"]:return false
	var rng:=RNG.new(seed_value)
	var first:int=rng.pick(2)
	if config.has("first"):
		var specified:=coerce_list([config.first],1,0,1)
		if specified.is_empty():return false
		first=specified[0]
	var R:=L.new()
	var usable:=profiles()
	if usable.size()<12:return false
	var deal:Array=[]
	var public_offer:Array=[]
	if config.has("private") or config.has("market"):
		var hs:Variant=config.get("private")
		if not hs is Array or hs.size()!=2:return false
		deal=[coerce_list(hs[0],3,1,99999),coerce_list(hs[1],3,1,99999)]
		public_offer=coerce_list(config.get("market"),6,1,99999)
		for arr:Array in [deal[0],deal[1],public_offer]:
			if not arr.all(func(i:int)->bool:return i in usable):return false
	else:
		var shuffled:=usable.duplicate();rng.shuffle(shuffled)
		deal=[shuffled.slice(0,3),shuffled.slice(3,6)]
		public_offer=shuffled.slice(6,12)
	if not R.open_draft(deal,public_offer):return false
	var print_order:Array=[]
	if config.has("print_order"):
		print_order=coerce_list(config.print_order,T.PRINTS.size(),2001,2105)
		var sorted:=print_order.duplicate();sorted.sort()
		var expected:=T.PRINTS.keys();expected.sort()
		if sorted!=expected:return false
	# First/second/replacement ordinary deal counts are separately replay-pinned.
	# Offline fallback is the documented secondary "normal" host, NOT dianjiang;
	# a recorded PC deal may override them. Cuorui does not use this policy.
	var ordinary:=coerce_list(config.get("ordinary_deal",[3,4,4]),3,1,12)
	if ordinary.is_empty():return false
	# Keep exactly the caller-specified keys: omitting a pool/deck must still
	# consume the seed normally on replay. Persist validated integers, not
	# JSON's floats, or loading the same .json changes the state fingerprint.
	var normalized:Dictionary={}
	if config.has("first"):normalized.first=first
	if config.has("private"):normalized.private=deal.duplicate(true)
	if config.has("market"):normalized.market=public_offer.duplicate()
	if config.has("print_order"):normalized.print_order=print_order.duplicate()
	if config.has("ordinary_deal"):normalized.ordinary_deal=ordinary.duplicate()
	sim._one=R;sim._one_input=normalized
	sim._one_state={"first":first,"pick_count":0,"ordinary":ordinary,"print_order":print_order,"pending":{},"left_turn":false}
	sim._seed=seed_value;sim._hero=TOKEN;sim._rng=rng;sim._phase="duel30_draft"
	open_next(sim)
	return true

static func draft_view(sim,viewer:int)->Dictionary:
	var r:Dictionary=sim._one.view_for(viewer)
	# Separate the two uncommitted opening choices. Do not reveal the first
	# private choice to the other player before they have chosen their own.
	if sim._one.phase=="deployment":
		for side:Dictionary in r.seats:
			if side.seat!=viewer:side.active=0;side.deployed=[]
	var d:Dictionary=sim._choice.duplicate(true)
	if d.get("actor",-1)!=viewer:d.erase("options")
	var players:Array=[]
	for s in 2:
		players.append({"id":s,"hero":"","name":"先手" if s==sim._one_state.first else "后手","role":FIRST if s==sim._one_state.first else SECOND,"alive":true,"hp":0,"max_hp":0,"hand_count":0,"weapon":{},"armor":{}})
	return {"viewer":viewer,"mode_id":ID,"duel_lineup":r,"decision":d,"players":players,"hand":[],
		"events":[],"active":sim._one_state.first,"waiting_for":sim.waiting_seat(),"phase":sim._phase,"turn":0,"round":0,
		"winner":"","deck_count":0,"discard_count":0,"seed":sim._seed,"revision":sim._revision,"lord":-1}

static func choose_options(sim,seat:int,ids:Array,action:String,frame:Dictionary={})->void:
	var options:Array[Dictionary]=[]
	for hero:int in ids:
		var op:Dictionary=sim._opt(action,-1,-1,str(hero))
		op.native_hero=hero
		op.label=("明选：" if action==PICK else "登场：")+String(P.ROWS[hero][0])
		options.append(op)
	sim._open(ASK,seat,options,frame)

static func open_next(sim)->void:
	var r=sim._one
	if r.phase=="draft":
		# Both clients ask by seat. The mobile publisher guide supplies the
		# schedule: second, first twice, second twice, first.
		var first:=int(sim._one_state.first)
		var s:int=[1-first,first,first,1-first,1-first,first][int(sim._one_state.pick_count)]
		if not r.request_pick(s):return
		var v:Dictionary=r.view_for(s)
		var ids:Array=v.public_offer.filter(func(i:int)->bool:return i not in v.seats[0].public_picks and i not in v.seats[1].public_picks)
		choose_options(sim,s,ids,PICK)
	elif r.phase=="deployment":
		for s:int in [int(sim._one_state.first),1-int(sim._one_state.first)]:
			if r.can_deploy(s):
				choose_options(sim,s,r.available(s),DEPLOY)
				return

static func input(sim,seat:int,op:Dictionary)->void:
	var id:=int(op.native_hero)
	if not sim._players.is_empty():
		if sim._frames.is_empty() or sim._frames.back().kind!=FRAME:return
		var f:Dictionary=sim._frames.back()
		if f.target!=seat or not sim._one.can_deploy(seat) or id not in sim._one.available(seat):return
		sim._one_state.pending[str(seat)]=id
		sim._frames.pop_back()
		return
	if op.action==PICK:
		if not sim._one.take_public(seat,id):return
		sim._one_state.pick_count+=1
	elif op.action==DEPLOY:
		if not sim._one.deploy(seat,id):return
	if sim._one.phase=="battle":
		var roles:Array=[SECOND,SECOND];roles[int(sim._one_state.first)]=FIRST
		var heroes:Array=[H.key(sim._one.active(0)),H.key(sim._one.active(1))]
		var ok:bool=sim._start(sim._seed,heroes[0],{"roles":roles,"heroes":heroes},"disabled",
			true,true,true,true,true,true,true,true,true,true,true,true,true,true,true,null,"",false,false,false,false,false,
			sim.PracticeData.RULESET,"",H.REVISION_B5_V1)
		if not ok:push_error("Mode 30 validated opening line-up did not start")
	else:open_next(sim)

static func book_death(sim,seat:int)->void:
	var id:=int(sim._hero_profile(sim._players[seat].hero).native_id)
	if not sim._one.defeat(seat,id):return
	if sim._one.winner!=-1:
		sim._finish("duel30_seat_%d"%sim._one.winner)
		return
	if sim._active==seat:sim._one_state.left_turn=true
	sim._new_frame(FRAME,{"source":seat,"target":seat,"effect":"duel30_departure"})

static func commit_ready(sim)->bool:
	if not sim._frames.is_empty() or sim._one_state.pending.is_empty() or sim._one.winner!=-1:return false
	var q:Dictionary=sim._one_state.pending
	for s in 2:
		if sim._one.can_deploy(s) and not q.has(str(s)):return false
	var replaced:Array=[]
	for s in 2:
		if not q.has(str(s)):continue
		var id:=int(q[str(s)])
		if not sim._one.deploy(s,id):return false
		var profile:=H.profile(H.key(id))
		var h:Array[int]=[]
		var p:Dictionary={"id":s,"hero":H.key(id),"role":sim._players[s].role,"hp":profile.hp,"max_hp":profile.hp,"alive":true,"hand":h,
			"weapon":-1,"armor":-1,"judgment":[],"threat":0,"wine_ready":false,"linked":false}
		for slot:String in sim._equip_slots():p[slot]=-1
		# Do not inherit former general's limited marks, skill state or turned/link flags.
		sim._players[s]=p;replaced.append(s)
	q.clear()
	for s:int in replaced:
		sim._emit("duel30_deploy",{"actor":s,"native_owner_id":sim._one.active(s),"reserve_count":sim._one.available(s).size()})
		sim._draw(s,sim.DSkills.deal(sim,s,false))
	if sim._one_state.left_turn:
		sim._one_state.left_turn=false
		sim._hero_turn.b33_extra_done=true
		sim._advance_phase("end")
	return not replaced.is_empty()

static func battle_view(sim,view:Dictionary,seat:int)->void:
	view.mode_id=ID;view.duel_lineup=sim._one.view_for(seat);view.lord=-1
	view.native_hero_batch=H.REVISION_B5_V1;view.native_1v1_ruleset=RULESET
