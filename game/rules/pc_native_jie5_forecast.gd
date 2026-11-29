extends RefCounted
## 957 JieSiDiNew: each caster privately predicts one subject's next use, not their next response target UI element.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const X := preload("res://rules/pc_native_yj4_designations.gd")
const FRAME := "jie5_forecast"
const ASK := "pc_native_jie5_forecast_choice"
const SI := "jie5_sidi"

static func subjects(sim,a:int)->Array:
	var book:Dictionary=sim._players[a].get("j20_sidi",{})
	return F.L.seats(sim,a,false).filter(func(t:int)->bool:return not book.has(str(t)))

static func collect(sim,actor:int)->Array:
	var pending:Array=[]
	for a:int in F.L.seats(sim,actor,false):
		var p:Dictionary=sim._players[a]
		var book:Dictionary=p.get("j20_sidi",{})
		var index:=str(actor)
		if not book.has(index):continue
		var guess:=int(book[index])
		book.erase(index)
		if book.is_empty():p.erase("j20_sidi")
		if X.has(sim,a,SI):pending.append([a,guess])
	return pending

static func after_use(sim,actor:int)->void:
	if not X.has(sim,actor,SI) or subjects(sim,actor).is_empty():return
	var jobs:Array=sim._v5_state.get("j20_sidi_jobs",[])
	jobs.append(actor);sim._v5_state.j20_sidi_jobs=jobs

static func flush(sim)->bool:
	var jobs:Array=sim._v5_state.get("j20_sidi_jobs",[])
	if jobs.is_empty():return false
	for f:Dictionary in sim._frames:
		if f.kind==FRAME or f.has("b22_response"):return false
	if not sim._frames.is_empty() and sim._frames.back().kind not in ["card","rescue"]:return false
	while not jobs.is_empty():
		var a:=int(jobs.pop_front())
		if X.has(sim,a,SI) and not subjects(sim,a).is_empty():
			F.start(sim,FRAME,a,SI,"subject")
			return true
	return false

static func observe(sim,kind:String,e:Dictionary)->void:
	if kind=="card_user_changed" and X.has(sim,int(e.get("target",-1)),SI):
		for i in range(sim._frames.size()-1,-1,-1):
			var card:Dictionary=sim._frames[i]
			if card.kind=="card" and card.effect==e.get("card") and card.source==e.target and F.C.definition(card.effect).get("kind","")!="delayed":
				card.j20_declared=true
				break
		return
	if not F.is_use(kind,e):return
	var a:=int(e.get("actor",-1))
	var k:=String(e.get("card",""))
	if not X.live(sim,a) or k.is_empty() or F.C.definition(k).get("kind","")=="delayed":return
	if not X.has(sim,a,SI) and not sim._players.any(func(p:Dictionary)->bool:return p.get("j20_sidi",{}).has(str(a))):return
	if kind=="use":
		for i in range(sim._frames.size()-1,-1,-1):
			var c:Dictionary=sim._frames[i]
			if c.kind!="card" or c.get("effect")!=k or c.get("source")!=a or c.get("delay_resolution",false) or c.get("j20_declared",false):continue
			var offers:=collect(sim,a)
			if not offers.is_empty():c.j20_predictions=offers;c.j20_sidi_user=a
			c.j20_declared=true
			return
		return
	# A dodge/counter uses a card but does not designate its UI opponent as a character target.
	var offers:=collect(sim,a)
	if k=="tao":
		for i in range(sim._frames.size()-1,-1,-1):
			var rescue:Dictionary=sim._frames[i]
			if rescue.kind!="rescue" or int(rescue.target)!=int(e.get("target",-1)):continue
			var eligible:=offers.filter(func(v:Array)->bool:return int(v[1])==int(rescue.target))
			if not eligible.is_empty() or X.has(sim,a,SI):
				rescue.j20_peach={"actor":a,"matches":eligible,"target":int(rescue.target)}
			return
	after_use(sim,a)

static func designated(sim,c:Dictionary)->bool:
	if not c.has("j20_predictions"):return false
	var pending:Array=c.j20_predictions;c.erase("j20_predictions")
	var rows:Array=sim._native_declared_targets(c)
	# Equipping is self-targeted even if its shared UI action has no explicit seat.
	if rows.is_empty() and String(F.C.definition(c.effect).get("kind","")) in sim._equip_slots():rows=[int(c.source)]
	if rows.size()!=1:return false
	var t:=int(rows[0])
	var matches:=pending.filter(func(v:Array)->bool:return int(v[1])==t)
	if matches.is_empty():return false
	F.start(sim,FRAME,int(matches[0][0]),SI,"evaluate",{"ref":c.id,"who_used":int(c.get("j20_sidi_user",c.source)),"actual":t,"matches":matches,"peach":false})
	return true

static func finish(sim,c:Dictionary)->void:
	if c.get("j20_declared",false):after_use(sim,int(c.source))

static func rescue(sim,f:Dictionary,a:int,fuyu_resolved:bool)->bool:
	if not f.has("j20_peach") or f.j20_peach.actor!=a:return false
	var j:Dictionary=f.j20_peach;f.erase("j20_peach")
	if j.matches.is_empty():
		if X.has(sim,a,SI):after_use(sim,a)
		return false
	F.start(sim,FRAME,int(j.matches[0][0]),SI,"evaluate",{"ref":f.id,"who_used":a,"actual":int(j.target),"matches":j.matches,"peach":true,"fuyu_resolved":fuyu_resolved})
	return true

static func canceled_response(sim,f:Dictionary,a:int)->void:
	if f.has("j20_peach") and f.j20_peach.actor==a:
		f.erase("j20_peach")
		after_use(sim,a)

static func clear(sim,t:int)->void:
	# Death must not resurrect an old prediction; do not consume an unrelated owner's book.
	sim._players[t].erase("j20_sidi")
	for p:Dictionary in sim._players:
		var book:Dictionary=p.get("j20_sidi",{})
		book.erase(str(t))
		if book.is_empty():p.erase("j20_sidi")

static func project(sim,a:int,viewer:int,state:Dictionary)->void:
	var book:Dictionary=sim._players[a].get("j20_sidi",{})
	if a==viewer and not book.is_empty():state.sidi_predictions=book.duplicate()
	# The subject can have multiple marks; only the caster can inspect the guess (JieSiDiNew:228–237).
	for p:Dictionary in sim._players:
		if p.get("j20_sidi",{}).has(str(a)):
			state.sidi_marked=true
			break

static func step(sim,f:Dictionary)->void:
	var a:=int(f.source)
	var opts:Array[Dictionary]=[]
	var optional:=false
	var hint:=""
	match String(f.step):
		"subject":
			if not X.has(sim,a,SI):F.close(sim);return
			for t:int in subjects(sim,a):opts.append(F.peer_option(sim,f,"j20_subject",t))
			optional=true;hint="司敌：选择一名其他角色，预测其下次用牌"
		"predict":
			if not X.has(sim,a,SI) or int(f.subject) not in subjects(sim,a):F.close(sim);return
			for t:int in F.L.seats(sim,a):opts.append(F.peer_option(sim,f,"j20_predict",t))
			optional=true;hint="司敌：秘密预测此人下一张非延时牌的唯一目标"
		"evaluate":
			if f.matches.is_empty() or f.get("canceled",false):
				var parent:=X._parent(sim,f)
				var heal:bool=f.peach and not f.get("canceled",false) and not parent.is_empty()
				F.close(sim)
				if f.peach:
					if heal:sim._finish_rescue_peach(parent,int(f.who_used),bool(f.fuyu_resolved))
					elif not parent.is_empty():
						for flag:String in ["b38_peach","b77_rescue_bonus","b89_peach","b88_peach"]:parent.erase(flag)
					after_use(sim,int(f.who_used))
				return
			a=int(f.matches.pop_front()[0]);f.source=a
			if not X.has(sim,a,SI):return
			if a==int(f.actual):
				F.L.skill(sim,a,SI)
				sim._draw(a,1,[],SI)
				return
			f.step="decide"
			return
		"decide":
			opts.append(F.choice(sim,f,"j20_draw","摸两张牌"))
			opts.append(F.choice(sim,f,"j20_veto","取消整张牌；无人濒死则对使用者造成1点伤害"))
			hint="司敌：预测命中"
	F.ask(sim,f,a,opts,optional,ASK,hint)
	if f.step=="predict" and not sim._choice.is_empty():sim._choice.sidi_subject=int(f.subject)

static func apply(sim,a:int,o:Dictionary,f:Dictionary)->void:
	var t:=int(o.target)
	match String(o.action):
		"pass":F.close(sim)
		"j20_subject":f.subject=t;f.step="predict"
		"j20_predict":
			var book:Dictionary=sim._players[a].get("j20_sidi",{})
			book[str(int(f.subject))]=t;sim._players[a].j20_sidi=book
			# Only the subject is public, never the predicted seat or the hidden hand of either player.
			F.close(sim);F.L.skill(sim,a,SI)
			sim._emit("skill_mark",{"actor":a,"target":int(f.subject),"skill":SI})
		"j20_draw":
			f.step="evaluate";F.L.skill(sim,a,SI);sim._draw(a,2,[],SI)
		"j20_veto":
			f.step="evaluate";f.canceled=true
			var p:=X._parent(sim,f)
			if p.is_empty():return
			F.L.skill(sim,a,SI)
			if not f.peach:p.b73_all_canceled=SI
			sim._emit("card_canceled",{"actor":a,"target":int(f.who_used),"skill":SI,"card":"tao" if f.peach else p.effect})
			if X.live(sim,int(f.who_used)) and not sim._players.any(func(row:Dictionary)->bool:return row.alive and int(row.hp)<=0):
				F.damage(sim,a,int(f.who_used),SI)
